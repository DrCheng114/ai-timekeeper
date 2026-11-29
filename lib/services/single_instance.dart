import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models.dart';
import 'win32_ffi.dart';

/// A process-lifetime lock that keeps the app single-instance.
///
/// The OS releases the lock when the process exits or crashes, so a stale file
/// never blocks a later launch. File existence is deliberately not used as the
/// lock signal.
class SingleInstance {
  SingleInstance._(this._lockFile);

  static SingleInstance? _held;

  /// 为 null 表示锁文件两次都打不开；此时不挡启动，继续以空数据运行。
  final RandomAccessFile? _lockFile;
  bool _released = false;

  /// 回环监听：收到一行 show 就唤醒首个实例的窗口。
  ServerSocket? _showServer;
  StreamSubscription<Socket>? _connections;

  /// Returns the held lock, or null when another instance owns it.
  ///
  /// [onShow] 只在首个实例收到第二实例的 show 命令后回调。
  static Future<SingleInstance?> acquire({void Function()? onShow}) async {
    if (_held != null) return _held;

    try {
      final directory = await _supportDirectory();
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final lockFile = File(
        '${directory.path}${Platform.pathSeparator}$kLockFileName',
      );

      // 旧内容只用于日志描述，不参与任何判定。
      final existing = await _readText(lockFile);

      // Append mode keeps the file writable for the lock without truncating
      // it while another instance still holds the lock.
      final handle = await _openWithRetry(lockFile);
      if (handle == null) {
        Logger.error('lock', '锁文件两次打开均失败，跳过单实例锁继续启动（空数据）');
        return SingleInstance._(null);
      }
      try {
        // 判定唯一依据：能否拿到整文件独占锁。拿不到就是已有实例在跑。
        await handle.lock(FileLock.exclusive);
      } on FileSystemException {
        await _releaseHandle(handle);
        Logger.info('lock', '独占锁被占用，判定已有实例在运行，退出本次启动');
        return null;
      } catch (error, stackTrace) {
        await _releaseHandle(handle);
        Logger.error('lock', '加锁失败', error, stackTrace);
        return null;
      }

      final instance = SingleInstance._(handle);
      _held = instance;

      _reportExisting(existing);
      await _writeOwnership(handle, lockFile);
      await instance._startShowServer(onShow);
      return instance;
    } catch (_) {
      // If the lock file cannot be opened at all, fail closed rather than
      // risking two recorders writing the same data.
      return null;
    }
  }

  /// 打开锁文件失败时重试一次；仍失败记 ERROR 并返回 null。
  static Future<RandomAccessFile?> _openWithRetry(File file) async {
    for (var attempt = 1; attempt <= 2; attempt++) {
      try {
        return await file.open(mode: FileMode.append);
      } catch (error, stackTrace) {
        Logger.error('lock', '打开锁文件第 $attempt 次失败 ${file.path}', error, stackTrace);
      }
    }
    return null;
  }

  static Future<String?> _readText(File file) async {
    try {
      if (!await file.exists()) return null;
      final text = await file.readAsString();
      return text.isEmpty ? null : text;
    } on PathAccessException {
      // 另一个实例正持有整文件锁，读不了是正常现象，不算错误。
      Logger.info('lock', '锁文件被占用，说明已有实例在运行');
      return null;
    } catch (error, stackTrace) {
      Logger.error('lock', '读取锁文件失败', error, stackTrace);
      return null;
    }
  }

  /// 锁能拿到说明没有活着的实例，这里只负责把陈旧情况打出来。
  static void _reportExisting(String? existing) {
    if (existing == null) return;
    int? oldPid;
    try {
      final decoded = jsonDecode(existing);
      if (decoded is Map && decoded['pid'] is int) {
        oldPid = decoded['pid'] as int;
      }
    } catch (error, stackTrace) {
      Logger.warn('lock', '旧锁文件不是合法 JSON，已覆盖（内容仅供描述）');
      Logger.debug('lock', '解析失败 $error\n$stackTrace');
      return;
    }
    if (oldPid == null) {
      Logger.warn('lock', '旧锁文件缺 pid 字段，已覆盖');
      return;
    }
    // 已经拿到独占锁，旧 pid 是否存活只作描述，不参与判定。
    Logger.warn(
      'lock',
      '已取得独占锁，覆盖旧记录 pid=$oldPid'
      '（isAlive=${Win32Ffi.isAlive(oldPid)}，仅供描述）',
    );
  }

  /// 覆盖写入 {"pid":..,"startedAt":".."}；失败不影响本次运行。
  static Future<void> _writeOwnership(
    RandomAccessFile handle,
    File file,
  ) async {
    final payload = jsonEncode(<String, dynamic>{
      'pid': pid,
      'startedAt': DateTime.now().toIso8601String(),
    });
    try {
      await handle.truncate(0);
      await handle.setPosition(0);
      await handle.writeString(payload);
    } catch (error, stackTrace) {
      Logger.error('lock', '写入锁文件失败 ${file.path}', error, stackTrace);
    }
  }

  /// 绑定回环端口并向第二实例发布实际端口。
  ///
  /// 命名互斥量由首个实例全程持有：它既是“已有实例”的信号，也界定端口
  /// 文件的发布窗口。端口 47615 起，被占用就顺延。
  Future<void> _startShowServer(void Function()? onShow) async {
    final mutex = Win32Ffi.createPortMutex(kPortMutexName);
    if (mutex.$1 == 0) {
      Logger.error('lock', '创建端口命名互斥量失败，仍继续发布端口');
    } else if (Win32Ffi.portMutexAlreadyExists(mutex.$2)) {
      Logger.warn('lock', '端口互斥量已存在，说明已有实例在发布端口');
    }

    ServerSocket? server;
    var boundPort = kShowServerBasePort;
    for (var offset = 0; offset < kShowServerPortScan; offset++) {
      final port = kShowServerBasePort + offset;
      try {
        server = await ServerSocket.bind(InternetAddress.loopbackIPv4, port);
        boundPort = port;
        break;
      } on SocketException {
        Logger.debug('lock', '回环端口 $port 被占用，顺延');
      } catch (error, stackTrace) {
        Logger.error('lock', '绑定回环端口 $port 失败', error, stackTrace);
        break;
      }
    }
    if (server == null) {
      Logger.error('lock', '没有可用回环端口，无法接收重新打开请求');
      return;
    }
    _showServer = server;
    _connections = server.listen(
      (socket) {
        final buffer = StringBuffer();
        socket.listen(
          (data) {
            buffer.write(String.fromCharCodes(data));
            final parts = buffer.toString().split('\n');
            for (var i = 0; i < parts.length - 1; i++) {
              if (parts[i].trim() != kShowCommand) continue;
              Logger.info('lock', '收到 show 命令，唤醒主窗口');
              onShow?.call();
            }
            buffer
              ..clear()
              ..write(parts.last);
          },
          onError: (Object error, StackTrace stackTrace) {
            Logger.warn('lock', '唤醒连接出错 $error');
            socket.destroy();
          },
          onDone: () {
            try {
              socket.destroy();
            } catch (_) {
              // 连接已经断开。
            }
          },
        );
      },
      onError: (Object error, StackTrace stackTrace) {
        Logger.error('lock', '唤醒端口监听出错', error, stackTrace);
      },
    );

    try {
      final directory = await _supportDirectory();
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final portFile = File(
        '${directory.path}${Platform.pathSeparator}$kPortFileName',
      );
      await portFile.writeAsString('$boundPort\n', flush: true);
      Logger.info('lock', '唤醒端口已发布 port=$boundPort');
    } catch (error, stackTrace) {
      Logger.error('lock', '发布唤醒端口失败', error, stackTrace);
    }
  }

  /// 第二实例调用：打开同名互斥量确认已有实例，再向它发布的实际端口发 show。
  ///
  /// 端口文件读不到时顺延扫描 47615 起的一段端口，保证同机第二次启动一定
  /// 能连上首个实例。任何失败都只返回 false，不弹窗、不抛异常。
  static Future<bool> notifyFirstInstance(Directory supportDir) async {
    final mutex = Win32Ffi.openPortMutex(kPortMutexName);
    final published = Win32Ffi.portMutexAlreadyExists(mutex.$2);
    final ports = <int>{};

    if (published) {
      try {
        final portFile = File(
          '${supportDir.path}${Platform.pathSeparator}$kPortFileName',
        );
        if (await portFile.exists()) {
          final value = int.tryParse((await portFile.readAsString()).trim());
          if (value != null &&
              value >= kShowServerBasePort &&
              value < kShowServerBasePort + kShowServerPortScan) {
            ports.add(value);
          }
        }
      } catch (error, stackTrace) {
        Logger.error('lock', '读取唤醒端口失败', error, stackTrace);
      }
    }
    for (var offset = 0; offset < kShowServerPortScan; offset++) {
      ports.add(kShowServerBasePort + offset);
    }

    for (final port in ports) {
      Socket? socket;
      try {
        socket = await Socket.connect(
          InternetAddress.loopbackIPv4,
          port,
          timeout: const Duration(milliseconds: 500),
        );
        socket.write('$kShowCommand\n');
        await socket.close();
        Logger.info('lock', '已向首个实例发送 show port=$port');
        return true;
      } catch (_) {
        try {
          socket?.destroy();
        } catch (_) {
          // 连接没建起来，继续试下一个端口。
        }
      }
    }
    Logger.warn('lock', '未能连上首个实例的唤醒端口');
    return false;
  }

  /// Releases the lock explicitly. The OS does this on exit anyway.
  Future<void> release() async {
    if (_released) return;
    _released = true;
    if (identical(_held, this)) _held = null;
    await _connections?.cancel();
    _connections = null;
    try {
      await _showServer?.close();
    } catch (_) {
      // 退出过程中监听关闭失败不影响退出。
    }
    _showServer = null;
    final handle = _lockFile;
    if (handle != null) await _releaseHandle(handle);
  }

  /// 解锁并关闭句柄的唯一出口：成功、失败、异常路径都从这里走。
  ///
  /// 先 unlock 再 close；unlock 失败不算问题（close 会一并释放），close 失败
  /// 记一条错误但绝不外抛，避免退出流程被卡住。
  static Future<void> _releaseHandle(RandomAccessFile handle) async {
    try {
      // 加锁与解锁都用默认整文件范围（0..-1）。
      await handle.unlock();
    } catch (_) {
      // 句柄没锁上或已释放；close 兜底。
    }
    try {
      await handle.close();
    } catch (error, stackTrace) {
      Logger.error('lock', '关闭锁句柄失败', error, stackTrace);
    }
  }

  static Future<Directory> _supportDirectory() async {
    try {
      return await getApplicationSupportDirectory();
    } catch (_) {
      // A fallback keeps a first launch usable if the platform directory
      // lookup fails; two instances still share this path.
      return Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}ai_timekeeper',
      );
    }
  }
}
