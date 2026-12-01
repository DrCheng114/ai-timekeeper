import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../models.dart';

// ---------------------------------------------------------------------------
// Win32 声明
//
// 只声明本项目用到的入口。IntPtr 在 Dart 里就是 int，句柄 0 表示失败或无效。
// ---------------------------------------------------------------------------

typedef _MessageBoxWNative = IntPtr Function(
  IntPtr hWnd,
  Pointer<Utf16> lpText,
  Pointer<Utf16> lpCaption,
  Uint32 uType,
);

typedef _MessageBoxWDart = int Function(
  int hWnd,
  Pointer<Utf16> lpText,
  Pointer<Utf16> lpCaption,
  int uType,
);

typedef _GetForegroundWindowNative = IntPtr Function();
typedef _GetForegroundWindowDart = int Function();

typedef _GetWindowThreadProcessIdNative = Uint32 Function(
  IntPtr hWnd,
  Pointer<Uint32> lpdwProcessId,
);
typedef _GetWindowThreadProcessIdDart = int Function(
  int hWnd,
  Pointer<Uint32> lpdwProcessId,
);

typedef _OpenProcessNative = IntPtr Function(
  Uint32 dwDesiredAccess,
  Int32 bInheritHandle,
  Uint32 dwProcessId,
);
typedef _OpenProcessDart = int Function(
  int dwDesiredAccess,
  int bInheritHandle,
  int dwProcessId,
);

typedef _QueryFullProcessImageNameWNative = Int32 Function(
  IntPtr hProcess,
  Uint32 dwFlags,
  Pointer<Utf16> lpExeName,
  Pointer<Uint32> lpdwSize,
);
typedef _QueryFullProcessImageNameWDart = int Function(
  int hProcess,
  int dwFlags,
  Pointer<Utf16> lpExeName,
  Pointer<Uint32> lpdwSize,
);

typedef _CloseHandleNative = Int32 Function(IntPtr hObject);
typedef _CloseHandleDart = int Function(int hObject);

typedef _GetLastInputInfoNative = Int32 Function(Pointer<_LastInputInfo> plii);
typedef _GetLastInputInfoDart = int Function(Pointer<_LastInputInfo> plii);

typedef _GetWindowTextWNative = Int32 Function(
  IntPtr hWnd,
  Pointer<Utf16> lpString,
  Int32 nMaxCount,
);
typedef _GetWindowTextWDart = int Function(
  int hWnd,
  Pointer<Utf16> lpString,
  int nMaxCount,
);

/// GetClassNameW：读窗口类名，用来判定 Chromium / Gecko 浏览器外壳。
typedef _GetClassNameWNative = Int32 Function(
  IntPtr hWnd,
  Pointer<Utf16> lpClassName,
  Int32 nMaxCount,
);
typedef _GetClassNameWDart = int Function(
  int hWnd,
  Pointer<Utf16> lpClassName,
  int nMaxCount,
);

/// 给窗口显式设置任务栏图标用的一组入口。
typedef _GetModuleHandleWNative = IntPtr Function(Pointer<Utf16> lpModuleName);
typedef _GetModuleHandleWDart = int Function(Pointer<Utf16> lpModuleName);
typedef _LoadImageWNative = IntPtr Function(
  IntPtr hInst,
  Pointer<Utf16> name,
  Uint32 type,
  Int32 cx,
  Int32 cy,
  Uint32 fuLoad,
);
typedef _LoadImageWDart = int Function(
  int hInst,
  Pointer<Utf16> name,
  int type,
  int cx,
  int cy,
  int fuLoad,
);
typedef _SendMessageWNative = IntPtr Function(
  IntPtr hWnd,
  Uint32 msg,
  IntPtr wParam,
  IntPtr lParam,
);
typedef _SendMessageWDart = int Function(int hWnd, int msg, int wParam, int lParam);

typedef _GetTickCount64Native = Uint64 Function();
typedef _GetTickCount64Dart = int Function();

typedef _GetAsyncKeyStateNative = Int16 Function(Int32 vKey);
typedef _GetAsyncKeyStateDart = int Function(int vKey);

typedef _GetCursorPosNative = Int32 Function(Pointer<_Point> lpPoint);
typedef _GetCursorPosDart = int Function(Pointer<_Point> lpPoint);

typedef _RegOpenKeyExWNative = Int32 Function(
  IntPtr hKey,
  Pointer<Utf16> lpSubKey,
  Uint32 ulOptions,
  Uint32 samDesired,
  Pointer<IntPtr> phkResult,
);
typedef _RegOpenKeyExWDart = int Function(
  int hKey,
  Pointer<Utf16> lpSubKey,
  int ulOptions,
  int samDesired,
  Pointer<IntPtr> phkResult,
);

typedef _RegQueryValueExWNative = Int32 Function(
  IntPtr hKey,
  Pointer<Utf16> lpValueName,
  Pointer<Uint32> lpReserved,
  Pointer<Uint32> lpType,
  Pointer<Uint8> lpData,
  Pointer<Uint32> lpcbData,
);
typedef _RegQueryValueExWDart = int Function(
  int hKey,
  Pointer<Utf16> lpValueName,
  Pointer<Uint32> lpReserved,
  Pointer<Uint32> lpType,
  Pointer<Uint8> lpData,
  Pointer<Uint32> lpcbData,
);

typedef _RegSetValueExWNative = Int32 Function(
  IntPtr hKey,
  Pointer<Utf16> lpValueName,
  Uint32 reserved,
  Uint32 dwType,
  Pointer<Uint8> lpData,
  Uint32 cbData,
);
typedef _RegSetValueExWDart = int Function(
  int hKey,
  Pointer<Utf16> lpValueName,
  int reserved,
  int dwType,
  Pointer<Uint8> lpData,
  int cbData,
);

typedef _RegDeleteValueWNative = Int32 Function(
  IntPtr hKey,
  Pointer<Utf16> lpValueName,
);
typedef _RegDeleteValueWDart = int Function(int hKey, Pointer<Utf16> lpValueName);

typedef _RegCloseKeyNative = Int32 Function(IntPtr hKey);
typedef _RegCloseKeyDart = int Function(int hKey);

/// `RECT`：左上右下四个 Int32。
final class _Rect extends Struct {
  @Int32() external int left;
  @Int32() external int top;
  @Int32() external int right;
  @Int32() external int bottom;
}

/// `PAINTSTRUCT`：WM_PAINT 必须用 BeginPaint/EndPaint 取 DC。
final class _PaintStruct extends Struct {
  external Pointer<Void> hdc;
  @Int32() external int fErase;
  external _Rect rcPaint;
  @Int32() external int fRestore;
  @Int32() external int fIncUpdate;
  @Array(32) external Array<Uint8> rgbReserved;
}


/// `POINT`：光标屏幕坐标，两个 Int32。
final class _Point extends Struct {
  @Int32()
  external int x;

  @Int32()
  external int y;
}

/// EnumWindows 的回调：BOOL CALLBACK(HWND, LPARAM)。
typedef _EnumWindowsProcNative = Int32 Function(IntPtr, IntPtr);

/// 卸载目录反查。
typedef _RegEnumKeyExWNative = Int32 Function(
  IntPtr, Uint32, Pointer<Utf16>, Pointer<Uint32>, Pointer<Uint32>,
  Pointer<Utf16>, Pointer<Uint32>, IntPtr,
);
typedef _RegEnumKeyExWDart = int Function(
  int, int, Pointer<Utf16>, Pointer<Uint32>, Pointer<Uint32>,
  Pointer<Utf16>, Pointer<Uint32>, int,
);

/// 卸载器启动与命名事件。
typedef _ShellExecuteWNative = IntPtr Function(
  IntPtr, Pointer<Utf16>, Pointer<Utf16>, Pointer<Utf16>, Pointer<Utf16>, Int32,
);
typedef _ShellExecuteWDart = int Function(
  int, Pointer<Utf16>, Pointer<Utf16>, Pointer<Utf16>, Pointer<Utf16>, int,
);
typedef _CreateEventWNative = IntPtr Function(
  Pointer<Void>, Int32, Int32, Pointer<Utf16>,
);
typedef _CreateEventWDart = int Function(
  Pointer<Void>, int, int, Pointer<Utf16>,
);
typedef _OpenEventWNative = IntPtr Function(Uint32, Int32, Pointer<Utf16>);
typedef _OpenEventWDart = int Function(int, int, Pointer<Utf16>);

/// 命名互斥量：协调两个实例之间实际监听端口的发布与读取。
typedef _CreateMutexWNative = IntPtr Function(
  Pointer<Void>,
  Int32,
  Pointer<Utf16>,
);
typedef _CreateMutexWDart = int Function(
  Pointer<Void>,
  int,
  Pointer<Utf16>,
);

/// 重新唤起主窗口所需的最小原生窗口操作。
typedef _FindWindowWNative = IntPtr Function(Pointer<Utf16>, Pointer<Utf16>);
typedef _FindWindowWDart = int Function(Pointer<Utf16>, Pointer<Utf16>);
typedef _ShowWindowNative = Int32 Function(IntPtr, Int32);
typedef _ShowWindowDart = int Function(int, int);
typedef _SetWindowPosNative = Int32 Function(
  IntPtr,
  IntPtr,
  Int32,
  Int32,
  Int32,
  Int32,
  Uint32,
);
typedef _SetWindowPosDart = int Function(
  int,
  int,
  int,
  int,
  int,
  int,
  int,
);
typedef _SetForegroundWindowNative = Int32 Function(IntPtr);
typedef _SetForegroundWindowDart = int Function(int);

/// `LASTINPUTINFO`：两个 Uint32，顺序不能颠倒，整体固定 8 字节。
final class _LastInputInfo extends Struct {
  @Uint32()
  external int cbSize;

  @Uint32()
  external int dwTime;
}

/// 枚举到的一个可见顶层窗口。
class VisibleWindow {
  const VisibleWindow({
    required this.hwnd,
    required this.pid,
    required this.exeBase,
    required this.title,
  });

  final int hwnd;
  final int pid;

  /// 小写 exe 基名，去掉 `.exe`；取不到时为空串。
  final String exeBase;

  /// 原始窗口标题；只在用户主动打开绑定对话框时读取并展示。
  final String title;
}

/// The small Win32 surface the app needs: a message box for the second
/// instance, plus read-only foreground-window and idle-time probing.
///
/// 所有读取都返回 0 或 null 表示失败，不把异常抛给调用方；每次采样临时分配、
/// 当次释放，不跨 tick 保存任何指针或句柄。
class Win32Ffi {
  Win32Ffi._();

  static final DynamicLibrary _user32 = DynamicLibrary.open('user32.dll');
  static final DynamicLibrary _kernel32 = DynamicLibrary.open('kernel32.dll');
  static final DynamicLibrary _advapi32 = DynamicLibrary.open('advapi32.dll');
  static final DynamicLibrary _gdi32 = DynamicLibrary.open('gdi32.dll');

  static const int _mbOk = 0x00000000;
  static const int _mbIconInformation = 0x00000040;
  static const int _mbSetForeground = 0x00010000;
  static const int _mbTopmost = 0x00040000;

  /// OpenProcess 只申请查询信息的最低权限，不继承句柄。
  static const int _processQueryLimitedInformation = 0x00001000;

  /// QueryFullProcessImageNameW 的长度上限，单位是 UTF-16 字符。
  static const int _maxPathChars = 32768;

  /// 窗口标题缓冲区长度，单位是 UTF-16 字符。
  static const int _maxTitleChars = 512;

  /// 窗口类名缓冲区长度，单位是 UTF-16 字符。
  static const int _maxClassChars = 256;

  /// 任务栏图标修复用的常量：资源 ID 来自 windows/runner/resource.h。
  static const int _idiAppIcon = 101;
  static const int _imageIcon = 1; // IMAGE_ICON
  static const int _wmSetIcon = 0x0080;
  static const int _iconSmall = 0; // ICON_SMALL
  static const int _iconBig = 1; // ICON_BIG

  // cbSize 直接用 sizeOf<...>() 取结构体真实大小（实测 8）：加字段会立刻变成
  // 12 并让 GetLastInputInfo 返回 0，从而走失败分支，不会静默算错。

  static final _MessageBoxWDart _messageBoxW = _user32
      .lookupFunction<_MessageBoxWNative, _MessageBoxWDart>('MessageBoxW');

  static final _GetForegroundWindowDart _getForegroundWindow = _user32
      .lookupFunction<_GetForegroundWindowNative, _GetForegroundWindowDart>(
        'GetForegroundWindow',
      );

  static final _GetWindowThreadProcessIdDart _getWindowThreadProcessId = _user32
      .lookupFunction<
        _GetWindowThreadProcessIdNative,
        _GetWindowThreadProcessIdDart
      >('GetWindowThreadProcessId');

  static final _GetLastInputInfoDart _getLastInputInfo = _user32
      .lookupFunction<_GetLastInputInfoNative, _GetLastInputInfoDart>(
        'GetLastInputInfo',
      );

  static final _GetWindowTextWDart _getWindowTextW = _user32
      .lookupFunction<_GetWindowTextWNative, _GetWindowTextWDart>(
        'GetWindowTextW',
      );

  static final _GetClassNameWDart _getClassNameW = _user32
      .lookupFunction<_GetClassNameWNative, _GetClassNameWDart>(
        'GetClassNameW',
      );

  static final _GetModuleHandleWDart _getModuleHandleW = _kernel32
      .lookupFunction<_GetModuleHandleWNative, _GetModuleHandleWDart>(
        'GetModuleHandleW',
      );

  static final _LoadImageWDart _loadImageW = _user32
      .lookupFunction<_LoadImageWNative, _LoadImageWDart>('LoadImageW');

  static final _SendMessageWDart _sendMessageW = _user32
      .lookupFunction<_SendMessageWNative, _SendMessageWDart>('SendMessageW');

  static final _OpenProcessDart _openProcessW = _kernel32
      .lookupFunction<_OpenProcessNative, _OpenProcessDart>('OpenProcess');

  static final _QueryFullProcessImageNameWDart _queryFullProcessImageNameW =
      _kernel32
          .lookupFunction<
            _QueryFullProcessImageNameWNative,
            _QueryFullProcessImageNameWDart
          >('QueryFullProcessImageNameW');

  static final _CloseHandleDart _closeHandleW = _kernel32
      .lookupFunction<_CloseHandleNative, _CloseHandleDart>('CloseHandle');

  static final _GetTickCount64Dart _getTickCount64 = _kernel32
      .lookupFunction<_GetTickCount64Native, _GetTickCount64Dart>(
        'GetTickCount64',
      );

  static final _GetAsyncKeyStateDart _getAsyncKeyState = _user32
      .lookupFunction<_GetAsyncKeyStateNative, _GetAsyncKeyStateDart>(
        'GetAsyncKeyState',
      );

  static final _GetCursorPosDart _getCursorPos = _user32
      .lookupFunction<_GetCursorPosNative, _GetCursorPosDart>(
        'GetCursorPos',
      );

  static final _RegOpenKeyExWDart _regOpenKeyExW = _advapi32
      .lookupFunction<_RegOpenKeyExWNative, _RegOpenKeyExWDart>(
        'RegOpenKeyExW',
      );

  static final _RegQueryValueExWDart _regQueryValueExW = _advapi32
      .lookupFunction<_RegQueryValueExWNative, _RegQueryValueExWDart>(
        'RegQueryValueExW',
      );

  static final _RegSetValueExWDart _regSetValueExW = _advapi32
      .lookupFunction<_RegSetValueExWNative, _RegSetValueExWDart>(
        'RegSetValueExW',
      );

  static final _RegDeleteValueWDart _regDeleteValueW = _advapi32
      .lookupFunction<_RegDeleteValueWNative, _RegDeleteValueWDart>(
        'RegDeleteValueW',
      );

  static final _RegCloseKeyDart _regCloseKey = _advapi32
      .lookupFunction<_RegCloseKeyNative, _RegCloseKeyDart>('RegCloseKey');





  static final int Function(int) _isWindow = _user32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('IsWindow');




  static final int Function(int, Pointer<_PaintStruct>) _beginPaint = _user32
      .lookupFunction<
        IntPtr Function(IntPtr, Pointer<_PaintStruct>),
        int Function(int, Pointer<_PaintStruct>)
      >('BeginPaint');
  static final int Function(int, Pointer<_PaintStruct>) _endPaint = _user32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<_PaintStruct>),
        int Function(int, Pointer<_PaintStruct>)
      >('EndPaint');

  static final int Function(int) _getDC = _user32
      .lookupFunction<IntPtr Function(IntPtr), int Function(int)>('GetDC');

  static final int Function(int, int) _releaseDC = _user32
      .lookupFunction<Int32 Function(IntPtr, IntPtr), int Function(int, int)>(
        'ReleaseDC',
      );

  static final int Function(int, int) _selectObject = _gdi32
      .lookupFunction<IntPtr Function(IntPtr, IntPtr), int Function(int, int)>(
        'SelectObject',
      );






  static final int Function(int) _deleteObject = _gdi32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('DeleteObject');









  static final int Function(int) _isWindowVisible = _user32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>(
        'IsWindowVisible',
      );

  static final int Function(int, int) _getWindowLongPtr = _user32
      .lookupFunction<
        IntPtr Function(IntPtr, Int32),
        int Function(int, int)
      >('GetWindowLongPtrW');

  static final int Function(
    Pointer<NativeFunction<_EnumWindowsProcNative>>,
    int,
  ) _enumWindows = _user32
      .lookupFunction<
        Int32 Function(Pointer<NativeFunction<_EnumWindowsProcNative>>, IntPtr),
        int Function(Pointer<NativeFunction<_EnumWindowsProcNative>>, int)
      >('EnumWindows');


  /// 卸载、命名事件与弹窗抓图自测所需的少量额外入口。
  static final DynamicLibrary _shell32 = DynamicLibrary.open('shell32.dll');

  static final _RegEnumKeyExWDart _regEnumKeyExW = _advapi32
      .lookupFunction<_RegEnumKeyExWNative, _RegEnumKeyExWDart>(
        'RegEnumKeyExW',
      );

  static final _ShellExecuteWDart _shellExecuteW = _shell32
      .lookupFunction<_ShellExecuteWNative, _ShellExecuteWDart>(
        'ShellExecuteW',
      );

  static final void Function(int) _exitProcess = _kernel32
      .lookupFunction<Void Function(Uint32), void Function(int)>('ExitProcess');

  static final _CreateEventWDart _createEventW = _kernel32
      .lookupFunction<_CreateEventWNative, _CreateEventWDart>('CreateEventW');

  static final _OpenEventWDart _openEventW = _kernel32
      .lookupFunction<_OpenEventWNative, _OpenEventWDart>('OpenEventW');

  static final _CreateMutexWDart _createMutexW = _kernel32
      .lookupFunction<_CreateMutexWNative, _CreateMutexWDart>('CreateMutexW');
  static final _FindWindowWDart _findWindowW = _user32
      .lookupFunction<_FindWindowWNative, _FindWindowWDart>('FindWindowW');
  static final _ShowWindowDart _showWindow = _user32
      .lookupFunction<_ShowWindowNative, _ShowWindowDart>('ShowWindow');
  static final _SetWindowPosDart _setWindowPos = _user32
      .lookupFunction<_SetWindowPosNative, _SetWindowPosDart>('SetWindowPos');
  static final _SetForegroundWindowDart _setForegroundWindow = _user32
      .lookupFunction<
        _SetForegroundWindowNative,
        _SetForegroundWindowDart
      >('SetForegroundWindow');



  /// 响应性探测：SendMessageTimeoutW(WM_NULL, SMTO_ABORTIFHUNG, 1000)。
  static final int Function(int, int, int, int, int, int, Pointer<IntPtr>)
      _sendMessageTimeoutW = _user32.lookupFunction<
        IntPtr Function(IntPtr, Uint32, IntPtr, IntPtr, Uint32, Uint32, Pointer<IntPtr>),
        int Function(int, int, int, int, int, int, Pointer<IntPtr>)
      >('SendMessageTimeoutW');


  static final int Function(int) _setEvent = _kernel32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('SetEvent');
  static final int Function(int) _resetEvent = _kernel32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('ResetEvent');
  static final int Function(int, int) _waitForSingleObject = _kernel32
      .lookupFunction<Uint32 Function(IntPtr, Uint32), int Function(int, int)>(
        'WaitForSingleObject',
      );

  static final int Function(int) _createCompatibleDC = _gdi32
      .lookupFunction<IntPtr Function(IntPtr), int Function(int)>(
        'CreateCompatibleDC',
      );
  static final int Function(int, int, int) _createCompatibleBitmap = _gdi32
      .lookupFunction<IntPtr Function(IntPtr, Int32, Int32), int Function(int, int, int)>(
        'CreateCompatibleBitmap',
      );
  static final int Function(int) _deleteDC = _gdi32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('DeleteDC');
  static final int Function(int, int, int, int, int, int, int, int, int) _bitBlt =
      _gdi32.lookupFunction<
        Int32 Function(
          IntPtr, Int32, Int32, Int32, Int32, IntPtr, Int32, Int32, Uint32,
        ),
        int Function(int, int, int, int, int, int, int, int, int)
      >('BitBlt');
  static final int Function(int, int, int) _getPixel = _gdi32.lookupFunction<
    Uint32 Function(IntPtr, Int32, Int32),
    int Function(int, int, int)
  >('GetPixel');

  /// 诊断用：SetLayeredWindowAttributes 失败时读最后一次错误码。
  static final int Function() _getLastError = _kernel32
      .lookupFunction<Uint32 Function(), int Function()>('GetLastError');

  /// 窗口在屏幕上的矩形（虚拟屏幕坐标）。
  static final int Function(int, Pointer<_Rect>) _getWindowRect = _user32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<_Rect>),
        int Function(int, Pointer<_Rect>)
      >('GetWindowRect');

  static const int _hkcu = 0x80000001;
  static const int _hklm = 0x80000002;
  static const int _keyRead = 0x20019;
  static const int _keyWrite = 0x20006;
  static const int _regSz = 1;

  /// 命名事件：手动重置，初始无信号；SetEvent 唤醒常驻实例。
  static const int _eventSynchronize = 0x00100000;
  static const int _waitObject0 = 0;

  /// CreateMutexW 已存在时 GetLastError 的返回值。
  static const int _errorAlreadyExists = 183;

  /// 本程序窗口类名，来自 windows/runner/win32_window.cpp。
  static const String _appWindowClass = 'FLUTTER_RUNNER_WIN32_WINDOW';
  static const int _swShow = 5;
  static const int _swRestore = 9;
  static const int _hwndTopmost = -1;
  static const int _hwndNotopmost = -2;
  static const int _swpNoMove = 0x0001;
  static const int _swpNoSize = 0x0002;

  /// 卸载器启动参数：SW_HIDE。
  static const int _swHide = 0;

  static const String _uninstallKey =
      r'Software\Microsoft\Windows\CurrentVersion\Uninstall';

  static const int _gwlExStyle = -20;
  static const int _wsExToolWindow = 0x00000080;


  static const String _runKey =
      r'Software\Microsoft\Windows\CurrentVersion\Run';

  /// 鼠标左中右、X1、X2 键，指针活动由 [cursorPosition] 负责，这里排除。
  static const Set<int> _mouseVks = <int>{0x01, 0x02, 0x04, 0x05, 0x06};

  /// 需要轮询的按键 VK 列表，建表时就把鼠标键剔掉。
  static final List<int> _keyVks = _buildKeyVks();

  /// Shows a native information box. Used by a second instance before exit,
  /// when Flutter has not been started and a Flutter dialog is unavailable.
  static void showInfoMessage(String message, {String caption = kAppName}) {
    final messagePointer = message.toNativeUtf16(allocator: calloc);
    final captionPointer = caption.toNativeUtf16(allocator: calloc);
    try {
      _messageBoxW(
        0,
        messagePointer,
        captionPointer,
        _mbOk | _mbIconInformation | _mbSetForeground | _mbTopmost,
      );
    } finally {
      calloc.free(messagePointer);
      calloc.free(captionPointer);
    }
  }

  /// 最后一次 Win32 错误码，仅用于诊断日志。
  static int lastError() {
    try {
      return _getLastError();
    } catch (_) {
      return 0;
    }
  }

  /// 用 SendMessageTimeoutW(WM_NULL, SMTO_ABORTIFHUNG, 1000) 探测窗口响应性。
  /// 返回 (retval, lpdwResult)；retval 为 0 表示超时或无响应。
  static (int retval, int result) probeResponsive(int hwnd) {
    final result = calloc<IntPtr>();
    try {
      final retval = _sendMessageTimeoutW(
        hwnd,
        0x0000, // WM_NULL
        0,
        0,
        0x0002, // SMTO_ABORTIFHUNG
        1000,
        result,
      );
      return (retval, result.value);
    } catch (_) {
      return (0, 0);
    } finally {
      calloc.free(result);
    }
  }

  static final int Function(int, Pointer<_Rect>) _getClientRect = _user32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<_Rect>),
        int Function(int, Pointer<_Rect>)
      >('GetClientRect');

  /// 诊断：IsWindow / IsWindowVisible 原始返回值。
  static int isWindowRaw(int hwnd) => _isWindow(hwnd);

  static int isWindowVisibleRaw(int hwnd) => _isWindowVisible(hwnd);

  /// 客户端矩形 [left, top, width, height]；失败返回 null。
  static List<int>? clientRect(int hwnd) {
    if (hwnd == 0) return null;
    final rect = calloc<_Rect>();
    try {
      if (_getClientRect(hwnd, rect) == 0) return null;
      return <int>[
        rect.ref.left,
        rect.ref.top,
        rect.ref.right - rect.ref.left,
        rect.ref.bottom - rect.ref.top,
      ];
    } catch (_) {
      return null;
    } finally {
      calloc.free(rect);
    }
  }

  /// 诊断：BeginPaint 返回值与随后的 GetLastError。
  static (int hdc, int error) beginPaintProbe(int hwnd) {
    final ps = calloc<_PaintStruct>();
    try {
      final hdc = _beginPaint(hwnd, ps);
      final error = hdc == 0 ? _getLastError() : 0;
      if (hdc != 0) _endPaint(hwnd, ps);
      return (hdc, error);
    } finally {
      calloc.free(ps);
    }
  }

  /// 诊断：PAINTSTRUCT 的 size 与各字段偏移（通过写入唯一字节模式反查）。
  static Map<String, int> diagnosePaintStructLayout() {
    final p = calloc<_PaintStruct>();
    try {
      final size = sizeOf<_PaintStruct>();
      final raw = Pointer<Uint8>.fromAddress(p.address).asTypedList(size);
      p.ref.hdc = Pointer<Void>.fromAddress(0x0807060504030201);
      p.ref.fErase = 0x0C0B0A09;
      p.ref.rcPaint.left = 0x11141710;
      p.ref.rcPaint.top = 0x22242720;
      p.ref.rcPaint.right = 0x33343730;
      p.ref.rcPaint.bottom = 0x44474740;
      p.ref.fRestore = 0x54575050;
      p.ref.fIncUpdate = 0x65676060;
      for (var i = 0; i < 32; i++) {
        p.ref.rgbReserved[i] = 0x70 + (i & 0x0F);
      }
      int find(List<int> pattern) {
        for (var i = 0; i + pattern.length <= size; i++) {
          var matched = true;
          for (var j = 0; j < pattern.length; j++) {
            if (raw[i + j] != pattern[j]) {
              matched = false;
              break;
            }
          }
          if (matched) return i;
        }
        return -1;
      }

      return <String, int>{
        'size': size,
        'hdc': find(<int>[1, 2, 3, 4, 5, 6, 7, 8]),
        'fErase': find(<int>[9, 10, 11, 12]),
        'rcPaint.left': find(<int>[0x10, 0x17, 0x14, 0x11]),
        'rcPaint.top': find(<int>[0x20, 0x27, 0x24, 0x22]),
        'rcPaint.right': find(<int>[0x30, 0x37, 0x34, 0x33]),
        'rcPaint.bottom': find(<int>[0x40, 0x47, 0x47, 0x44]),
        'fRestore': find(<int>[0x50, 0x50, 0x57, 0x54]),
        'fIncUpdate': find(<int>[0x60, 0x60, 0x67, 0x65]),
        'rgbReserved': find(<int>[0x70, 0x71, 0x72, 0x73]),
      };
    } finally {
      calloc.free(p);
    }
  }

  /// 窗口矩形 [left, top, width, height]；失败返回 null。
  static List<int>? windowRect(int hwnd) {
    if (hwnd == 0) return null;
    final rect = calloc<_Rect>();
    try {
      if (_getWindowRect(hwnd, rect) == 0) return null;
      return <int>[
        rect.ref.left,
        rect.ref.top,
        rect.ref.right - rect.ref.left,
        rect.ref.bottom - rect.ref.top,
      ];
    } catch (_) {
      return null;
    } finally {
      calloc.free(rect);
    }
  }

  /// 用 GetDC(NULL) 抓屏幕指定区域，返回行优先的 RGB 字节。
  ///
  /// 只在速览弹窗自测里调用，不进入正常运行路径。
  static Uint8List? captureScreenRgb(int left, int top, int width, int height) {
    if (width <= 0 || height <= 0) return null;
    final screenDc = _getDC(0); // NULL = 整个屏幕
    if (screenDc == 0) return null;
    final memDc = _createCompatibleDC(screenDc);
    var bitmap = 0;
    try {
      if (memDc == 0) return null;
      bitmap = _createCompatibleBitmap(screenDc, width, height);
      if (bitmap == 0) return null;
      final oldBitmap = _selectObject(memDc, bitmap);
      // SRCCOPY = 0x00CC0020；源是屏幕 DC，坐标即虚拟屏幕坐标。
      if (_bitBlt(
            memDc,
            0,
            0,
            width,
            height,
            screenDc,
            left,
            top,
            0x00CC0020 | 0x40000000, // SRCCOPY | CAPTUREBLT（包含分层窗口）
          ) ==
          0) {
        if (oldBitmap != 0) _selectObject(memDc, oldBitmap);
        return null;
      }
      final pixels = Uint8List(width * height * 3);
      var offset = 0;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final color = _getPixel(memDc, x, y);
          pixels[offset++] = color & 0xFF;
          pixels[offset++] = (color >> 8) & 0xFF;
          pixels[offset++] = (color >> 16) & 0xFF;
        }
      }
      if (oldBitmap != 0) _selectObject(memDc, oldBitmap);
      return pixels;
    } catch (_) {
      return null;
    } finally {
      if (bitmap != 0) _deleteObject(bitmap);
      if (memDc != 0) _deleteDC(memDc);
      _releaseDC(0, screenDc);
    }
  }

  /// 前台窗口句柄；0 表示当前没有前台窗口。
  static int foregroundWindow() {
    try {
      return _getForegroundWindow();
    } catch (_) {
      return 0;
    }
  }

  /// 句柄所属进程的 PID；0 表示进程未知。
  static int windowProcessId(int hwnd) {
    if (hwnd == 0) return 0;

    final pidPointer = calloc<Uint32>();
    try {
      // 返回值是线程 ID，0 表示调用失败，此时 PID 也不可信。
      if (_getWindowThreadProcessId(hwnd, pidPointer) == 0) return 0;
      return pidPointer.value;
    } catch (_) {
      return 0;
    } finally {
      calloc.free(pidPointer);
    }
  }

  /// 窗口标题；读不到或标题为空时返回 null。
  ///
  /// 只在本程序拿到焦点的那一刻对上一个前台窗口调一次，不放进每秒采样。
  static String? windowTitle(int hwnd) {
    if (hwnd == 0) return null;

    final buffer = calloc<Uint16>(_maxTitleChars);
    try {
      final length = _getWindowTextW(hwnd, buffer.cast<Utf16>(), _maxTitleChars);
      if (length <= 0 || length > _maxTitleChars) return null;
      final title = buffer.cast<Utf16>().toDartString(length: length).trim();
      return title.isEmpty ? null : title;
    } catch (_) {
      return null;
    } finally {
      calloc.free(buffer);
    }
  }

  /// 窗口类名；读不到或为空时返回 null。
  ///
  /// 类名只是窗口类型标识（例如 `Chrome_WidgetWin_1`），不含页面内容，
  /// 用来把「读标题」的范围压到浏览器窗口，任何 Chromium 分支都覆盖。
  static String? windowClassName(int hwnd) {
    if (hwnd == 0) return null;
    final buffer = calloc<Uint16>(_maxClassChars);
    try {
      final length =
          _getClassNameW(hwnd, buffer.cast<Utf16>(), _maxClassChars);
      if (length <= 0 || length > _maxClassChars) return null;
      final name = buffer.cast<Utf16>().toDartString(length: length).trim();
      return name.isEmpty ? null : name;
    } catch (_) {
      return null;
    } finally {
      calloc.free(buffer);
    }
  }

  /// 给主窗口显式设置大/小图标，修任务栏图标显示为空白方块的问题。
  ///
  /// 窗口类只注册了 hIcon（大图标），没注册 hIconSm；任务栏取的是小图标。
  /// 这里用 LoadImageW 按 16/32 尺寸从 exe 资源里取图标，再分别用
  /// WM_SETICON 设 ICON_SMALL / ICON_BIG。要求 app_icon.ico 是标准 DIB
  /// 格式（PNG 压缩条目 LoadImage/LoadIcon 读不出来）。
  static bool applyWindowIcon() {
    var hwnd = appWindowHandle();
    if (hwnd == 0) {
      // 类名查找失败时退回前台窗口，但必须确认属于本进程，
      // 否则会误把图标设到别的程序窗口上。
      final foreground = _getForegroundWindow();
      if (foreground != 0 && windowProcessId(foreground) == pid) {
        hwnd = foreground;
      }
    }
    if (hwnd == 0) {
      Logger.warn('icon', '未找到主窗口，跳过 WM_SETICON');
      return false;
    }
    final module = _getModuleHandleW(nullptr);
    if (module == 0) return false;
    final resource = Pointer<Utf16>.fromAddress(_idiAppIcon);
    var applied = 0;
    for (final entry in <(int, int)>[
      (_iconSmall, 16),
      (_iconBig, 32),
    ]) {
      final icon = _loadImageW(
        module,
        resource,
        _imageIcon,
        entry.$2,
        entry.$2,
        0, // LR_DEFAULTCOLOR
      );
      if (icon == 0) {
        Logger.warn('icon', 'LoadImageW 取 ${entry.$2}px 图标失败');
        continue;
      }
      _sendMessageW(hwnd, _wmSetIcon, entry.$1, icon);
      applied++;
    }
    Logger.warn('icon', 'WM_SETICON hwnd=$hwnd 成功 $applied/2');
    return applied > 0;
  }

  /// 枚举当前所有可见的顶层窗口。
  ///
  /// 过滤：IsWindowVisible 为真、标题非空、不带 toolwindow 扩展样式、
  /// PID 不等于 [excludePid]（本程序自己的窗口）。
  ///
  /// 只在用户主动点击「绑定窗口」时调用，不进入每秒采样。
  static List<VisibleWindow> listVisibleWindows({int excludePid = 0}) {
    final handles = <int>[];
    NativeCallable<_EnumWindowsProcNative>? callable;
    try {
      callable = NativeCallable<_EnumWindowsProcNative>.isolateLocal(
        (int hwnd, int unusedLParam) {
          handles.add(hwnd);
          return 1;
        },
        exceptionalReturn: 0,
      );
      _enumWindows(callable.nativeFunction, 0);
    } catch (_) {
      return const <VisibleWindow>[];
    } finally {
      callable?.close();
    }

    final windows = <VisibleWindow>[];
    for (final hwnd in handles) {
      try {
        if (_isWindowVisible(hwnd) == 0) continue;
        final exStyle = _getWindowLongPtr(hwnd, _gwlExStyle);
        if ((exStyle & _wsExToolWindow) != 0) continue;
        final windowPid = windowProcessId(hwnd);
        if (windowPid == 0) continue;
        if (excludePid != 0 && windowPid == excludePid) continue;
        final title = windowTitle(hwnd);
        if (title == null || title.trim().isEmpty) continue;
        windows.add(
          VisibleWindow(
            hwnd: hwnd,
            pid: windowPid,
            exeBase: processKey(windowPid) ?? '',
            title: title,
          ),
        );
      } catch (_) {
        // 单个窗口读失败不影响其它窗口。
      }
    }
    return windows;
  }

  /// 进程名：小写 exe 基名去掉 `.exe`；失败返回 null。
  ///
  /// 调用方拿到 null 就按“未知进程”处理，不判定、不读窗口标题。
  static String? processKey(int pid) {
    if (pid == 0) return null;

    final handle = _openProcess(pid);
    if (handle == 0) {
      // 打不开就到此为止：不 CloseHandle(0)，也不再去查路径。
      return null;
    }

    final sizePointer = calloc<Uint32>();
    final buffer = calloc<Uint16>(_maxPathChars);
    String? path;
    try {
      sizePointer.value = _maxPathChars;
      final ok = _queryFullProcessImageNameW(
        handle,
        0,
        buffer.cast<Utf16>(),
        sizePointer,
      );
      final length = sizePointer.value;
      if (ok != 0 && length > 0 && length <= _maxPathChars) {
        path = buffer.cast<Utf16>().toDartString(length: length);
      }
    } catch (_) {
      path = null;
    } finally {
      // 句柄一拿到路径就关，不等到函数返回；指针同样当次释放。
      _closeProcessHandle(handle);
      calloc.free(buffer);
      calloc.free(sizePointer);
    }

    return path == null ? null : processNameFromPath(path);
  }

  /// 进程是否还活着：能拿到查询句柄就算活着，用完立刻关掉。
  ///
  /// pid <= 0 直接返回 false，绝不对 0 调 OpenProcess/CloseHandle。
  static bool isAlive(int pid) {
    if (pid <= 0) return false;
    final handle = _openProcess(pid);
    if (handle == 0) return false;
    _closeProcessHandle(handle);
    return true;
  }

  /// 当前是否有被追踪的按键处于按下状态。
  ///
  /// 只调 GetAsyncKeyState 看最高位 0x8000，**不取键值、不安装钩子、不记录
  /// 任何按键内容**，因此与“只按软件名识别、不读取输入内容”的承诺不冲突。
  /// 鼠标键 0x01/0x02/0x04/0x05/0x06 一律排除，指针改由 [cursorPosition] 统计。
  /// 任何异常都按“没有按键”处理。
  static bool isAnyKeyDown() {
    try {
      for (final vk in _keyVks) {
        if ((_getAsyncKeyState(vk) & 0x8000) != 0) return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// 与 [isAnyKeyDown] 同一套规则，但把命中的 VK 和原始返回值带出来。
  ///
  /// 只给定位日志用，不进采样热路径。
  static (int vk, int ret)? anyKeyDownHit() {
    try {
      for (final vk in _keyVks) {
        final ret = _getAsyncKeyState(vk);
        if ((ret & 0x8000) != 0) return (vk, ret);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 读 HKCU\...\Run 下的字符串值，不存在或读失败返回 null。
  static String? readUserRunValue(String name) {
    final subKey = _runKey.toNativeUtf16(allocator: calloc);
    final valueName = name.toNativeUtf16(allocator: calloc);
    final key = calloc<IntPtr>();
    final size = calloc<Uint32>();
    final type = calloc<Uint32>();
    try {
      if (_regOpenKeyExW(_hkcu, subKey, 0, _keyRead, key) != 0) return null;
      if (key.value == 0) return null;

      var result = _regQueryValueExW(
        key.value,
        valueName,
        nullptr,
        type,
        nullptr,
        size,
      );
      if (result != 0 || size.value < 2) return null;

      final buffer = calloc<Uint8>(size.value);
      try {
        result = _regQueryValueExW(
          key.value,
          valueName,
          nullptr,
          type,
          buffer,
          size,
        );
        if (result != 0) return null;
        final chars = size.value ~/ 2;
        return buffer
            .cast<Utf16>()
            .toDartString(length: chars > 0 ? chars - 1 : 0);
      } finally {
        calloc.free(buffer);
      }
    } catch (_) {
      return null;
    } finally {
      if (key.value != 0) _regCloseKey(key.value);
      calloc.free(key);
      calloc.free(size);
      calloc.free(type);
      calloc.free(subKey);
      calloc.free(valueName);
    }
  }

  /// 写 HKCU\...\Run 下的字符串值。
  static bool writeUserRunValue(String name, String value) {
    final subKey = _runKey.toNativeUtf16(allocator: calloc);
    final valueName = name.toNativeUtf16(allocator: calloc);
    final data = value.toNativeUtf16(allocator: calloc);
    final key = calloc<IntPtr>();
    try {
      if (_regOpenKeyExW(_hkcu, subKey, 0, _keyWrite, key) != 0) return false;
      if (key.value == 0) return false;
      final bytes = (value.length + 1) * 2;
      return _regSetValueExW(
            key.value,
            valueName,
            0,
            _regSz,
            data.cast<Uint8>(),
            bytes,
          ) ==
          0;
    } catch (_) {
      return false;
    } finally {
      if (key.value != 0) _regCloseKey(key.value);
      calloc.free(key);
      calloc.free(subKey);
      calloc.free(valueName);
      calloc.free(data);
    }
  }

  /// 删除 HKCU\...\Run 下的值；本来就不存在也算成功。
  static bool deleteUserRunValue(String name) {
    final subKey = _runKey.toNativeUtf16(allocator: calloc);
    final valueName = name.toNativeUtf16(allocator: calloc);
    final key = calloc<IntPtr>();
    try {
      if (_regOpenKeyExW(_hkcu, subKey, 0, _keyWrite, key) != 0) return false;
      if (key.value == 0) return false;
      final result = _regDeleteValueW(key.value, valueName);
      return result == 0 || result == 2; // 0=成功，2=本来就没有
    } catch (_) {
      return false;
    } finally {
      if (key.value != 0) _regCloseKey(key.value);
      calloc.free(key);
      calloc.free(subKey);
      calloc.free(valueName);
    }
  }

  /// 从 HKLM / HKCU 的 Uninstall 子键里按 AppId 反查 InstallLocation。
  ///
  /// 只读，不修改注册表；两处都没写或值为空时返回 null，调用方回退到 exe 目录。
  static String? uninstallLocation(String appId) {
    for (final root in <int>[_hklm, _hkcu]) {
      final found = _uninstallLocationIn(root, appId);
      if (found != null && found.isNotEmpty) return found;
    }
    return null;
  }

  static String? _uninstallLocationIn(int root, String appId) {
    final subKey = _uninstallKey.toNativeUtf16(allocator: calloc);
    final key = calloc<IntPtr>();
    final name = calloc<Uint16>(256);
    final nameLen = calloc<Uint32>();
    final data = calloc<Uint8>(8192);
    final dataLen = calloc<Uint32>();
    final type = calloc<Uint32>();
    try {
      if (_regOpenKeyExW(root, subKey, 0, _keyRead, key) != 0) return null;
      if (key.value == 0) return null;

      var index = 0;
      while (true) {
        nameLen.value = 255;
        if (_regEnumKeyExW(
              key.value,
              index,
              name.cast<Utf16>(),
              nameLen,
              nullptr,
              nullptr,
              nullptr,
              0,
            ) !=
            0) {
          break;
        }
        index++;
        final keyName = name.cast<Utf16>().toDartString(length: nameLen.value);
        if (!keyName.toLowerCase().contains(appId.toLowerCase())) continue;

        dataLen.value = 8192;
        final valueName = 'InstallLocation'.toNativeUtf16(allocator: calloc);
        try {
          if (_regQueryValueExW(
                key.value,
                valueName,
                nullptr,
                type,
                data,
                dataLen,
              ) !=
              0) {
            continue;
          }
          final chars = dataLen.value ~/ 2;
          if (chars < 1) continue;
          final location = data
              .cast<Utf16>()
              .toDartString(length: chars > 0 ? chars - 1 : 0)
              .trim();
          if (location.isNotEmpty) return location;
        } finally {
          calloc.free(valueName);
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (key.value != 0) _regCloseKey(key.value);
      calloc.free(key);
      calloc.free(subKey);
      calloc.free(name);
      calloc.free(nameLen);
      calloc.free(data);
      calloc.free(dataLen);
      calloc.free(type);
    }
  }

  /// 用 ShellExecuteW 隐藏启动一个文件；返回值 >32 才算成功。
  static bool shellExecuteOpen(String path) {
    final verb = 'open'.toNativeUtf16(allocator: calloc);
    final file = path.toNativeUtf16(allocator: calloc);
    try {
      return _shellExecuteW(0, verb, file, nullptr, nullptr, _swHide) > 32;
    } catch (_) {
      return false;
    } finally {
      calloc.free(verb);
      calloc.free(file);
    }
  }

  /// 立即结束本进程，不运行任何 Dart 收尾逻辑（卸载器已接管后续清理）。
  static void exitNow() => _exitProcess(0);

  /// 创建/打开「显示主窗口」命名事件；句柄 0 表示失败。
  static int createShowEvent(String name) {
    final namePtr = name.toNativeUtf16(allocator: calloc);
    try {
      // bManualReset=1, bInitialState=0：需要显式 ResetEvent 才会再次触发。
      return _createEventW(nullptr, 1, 0, namePtr);
    } catch (_) {
      return 0;
    } finally {
      calloc.free(namePtr);
    }
  }

  static int openShowEvent(String name) {
    final namePtr = name.toNativeUtf16(allocator: calloc);
    try {
      return _openEventW(_eventSynchronize, 0, namePtr);
    } catch (_) {
      return 0;
    } finally {
      calloc.free(namePtr);
    }
  }

  static bool setShowEvent(int handle) =>
      handle != 0 && _setEvent(handle) != 0;

  static bool resetShowEvent(int handle) =>
      handle != 0 && _resetEvent(handle) != 0;

  static bool isShowEventSignaled(int handle) =>
      handle != 0 && _waitForSingleObject(handle, 0) == _waitObject0;

  static void closeEvent(int handle) {
    if (handle == 0) return;
    try {
      _closeHandleW(handle);
    } catch (_) {
      // 关闭失败没有补救动作。
    }
  }

  /// 首个实例创建并独占命名互斥量；返回值 (句柄, GetLastError)。
  ///
  /// 句柄故意不主动关闭：进程退出时系统回收，整个生命周期内互斥量都归
  /// 首个实例所有，第二实例据此确认端口发布者仍在运行。
  static (int handle, int error) createPortMutex(String name) {
    final namePtr = name.toNativeUtf16(allocator: calloc);
    try {
      // 先绑定读取函数，避免 lookup 本身改动 CreateMutexW 写下的 LastError。
      final getLastError = _getLastError;
      final handle = _createMutexW(nullptr, 1, namePtr);
      return (handle, getLastError());
    } catch (_) {
      return (0, 0);
    } finally {
      calloc.free(namePtr);
    }
  }

  /// 第二实例打开同一个互斥量，仅用来确认已有实例。
  static (int handle, int error) openPortMutex(String name) {
    final namePtr = name.toNativeUtf16(allocator: calloc);
    try {
      final getLastError = _getLastError;
      final handle = _createMutexW(nullptr, 0, namePtr);
      return (handle, getLastError());
    } catch (_) {
      return (0, 0);
    } finally {
      calloc.free(namePtr);
    }
  }

  static bool portMutexAlreadyExists(int error) =>
      error == _errorAlreadyExists;

  /// 找到本进程的主窗口；找不到或不属于本进程返回 0。
  static int appWindowHandle() {
    final className = _appWindowClass.toNativeUtf16(allocator: calloc);
    try {
      final hwnd = _findWindowW(className, nullptr);
      if (hwnd == 0) return 0;
      if (windowProcessId(hwnd) != pid) return 0;
      return hwnd;
    } catch (_) {
      return 0;
    } finally {
      calloc.free(className);
    }
  }

  /// 隐藏/最小化则显示，短暂置顶后取消置顶，再前置聚焦。
  ///
  /// 不读托盘状态：托盘图标是否存在都不影响这条路径。
  static void bringWindowToFront(int hwnd) {
    if (hwnd == 0) return;
    try {
      if (_isWindowVisible(hwnd) == 0) {
        _showWindow(hwnd, _swShow);
      } else {
        _showWindow(hwnd, _swRestore);
      }
      const flags = _swpNoMove | _swpNoSize;
      _setWindowPos(hwnd, _hwndTopmost, 0, 0, 0, 0, flags);
      _setWindowPos(hwnd, _hwndNotopmost, 0, 0, 0, 0, flags);
      _setForegroundWindow(hwnd);
    } catch (_) {
      // 原生调用失败只影响聚焦效果，不影响窗口已经显示。
    }
  }

  /// 当前光标屏幕坐标；取不到返回 null。
  static (int dx, int dy)? cursorPosition() {
    final point = calloc<_Point>();
    try {
      if (_getCursorPos(point) == 0) return null;
      return (point.ref.x, point.ref.y);
    } catch (_) {
      return null;
    } finally {
      calloc.free(point);
    }
  }

  /// 最近一次键鼠输入到现在的毫秒数；读不到一律返回 null。
  ///
  /// 已被 [isAnyKeyDown] + [cursorPosition] 两个独立信号取代，Recorder 不再调用，
  /// 保留只用于排查“系统到底有没有收到输入”。
  ///
  /// 失败绝不兜底成 0：0 的含义是“刚好有输入”，会把故障伪装成用户在打字。
  static int? idleMillis() {
    final info = calloc<_LastInputInfo>();
    try {
      // 不设 cbSize 或设错，GetLastInputInfo 直接返回 0。
      info.ref.cbSize = sizeOf<_LastInputInfo>();
      if (_getLastInputInfo(info) == 0) return null;

      // GetTickCount64 是 64 位，dwTime 只有 32 位：先各取低 32 位，
      // 再按无符号回绕相减。不能用有符号减法，也不能混入墙钟时间。
      final now64 = _getTickCount64();
      if (now64 <= 0) return null;
      final now32 = now64 & 0xFFFFFFFF;
      final last32 = info.ref.dwTime & 0xFFFFFFFF;
      return (now32 - last32) & 0xFFFFFFFF;
    } catch (_) {
      return null;
    } finally {
      calloc.free(info);
    }
  }

  static int _openProcess(int pid) {
    try {
      return _openProcessW(_processQueryLimitedInformation, 0, pid);
    } catch (_) {
      return 0;
    }
  }

  static void _closeProcessHandle(int handle) {
    if (handle == 0) return;
    try {
      _closeHandleW(handle);
    } catch (_) {
      // 关闭失败没有补救动作。
    }
  }

  static List<int> _buildKeyVks() {
    final vks = <int>[];
    void addRange(int from, int to) {
      for (var vk = from; vk <= to; vk++) {
        if (!_mouseVks.contains(vk)) vks.add(vk);
      }
    }

    addRange(0x08, 0x08);
    addRange(0x09, 0x09);
    addRange(0x0D, 0x0D);
    addRange(0x10, 0x12);
    addRange(0x13, 0x13); // VK_PAUSE
    addRange(0x14, 0x14);
    addRange(0x1B, 0x1B);
    addRange(0x20, 0x28);
    addRange(0x2C, 0x2E);
    addRange(0x30, 0x39);
    addRange(0x41, 0x5A);
    addRange(0x5B, 0x5D);
    addRange(0x5F, 0x5F);
    addRange(0x60, 0x6F);
    addRange(0x70, 0x87);
    addRange(0x90, 0x91);
    addRange(0xA0, 0xA5);
    addRange(0xBA, 0xE2);
    return List<int>.unmodifiable(vks);
  }
}
/// 开机自启：直接读写 HKCU\Software\Microsoft\Windows\CurrentVersion\Run。
///
/// 不写 HKLM、不需要管理员权限、不做任何缓存——每次判定都实读注册表。
class Autostart {
  Autostart._();

  /// 注册表里记的目标路径（已去掉可能的引号）；没有配置返回 null。
  static String? target() {
    final raw = Win32Ffi.readUserRunValue(kAutostartValueName);
    if (raw == null || raw.isEmpty) return null;
    return _unquote(raw);
  }

  /// 是否已开启：有值且指向的 exe 确实存在。
  static bool isEnabled() {
    final path = target();
    if (path == null || path.isEmpty) return false;
    return File(path).existsSync();
  }

  /// 开启：写入当前 exe 的完整路径，含空格时整体加双引号。
  static bool enable() {
    final exe = Platform.resolvedExecutable;
    final value = exe.contains(' ') ? '"$exe"' : exe;
    final ok = Win32Ffi.writeUserRunValue(kAutostartValueName, value);
    Logger.info('autostart', 'enable value=$value ok=$ok');
    return ok;
  }

  /// 关闭：新旧两个值名都删，避免旧版残留继续触发自启。
  static bool disable() {
    final had = target() != null;
    final okCurrent = Win32Ffi.deleteUserRunValue(kAutostartValueName);
    final okLegacy = Win32Ffi.deleteUserRunValue(kLegacyAutostartValueName);
    Logger.info(
      'autostart',
      'disable had=$had current=$okCurrent legacy=$okLegacy',
    );
    return (okCurrent && okLegacy) || !had;
  }

  /// 把旧值名 `AI Timekeeper` 迁到新值名 `问记`：先写新值，成功后再删旧值。
  ///
  /// 启动早期调用一次。新值已存在时只删旧值，不覆盖现有配置。
  /// 任何失败只记 WARN，不抛异常、不阻断启动。
  static bool migrateLegacy() {
    try {
      final legacy = Win32Ffi.readUserRunValue(kLegacyAutostartValueName);
      if (legacy == null || legacy.isEmpty) return false;
      final current = Win32Ffi.readUserRunValue(kAutostartValueName);
      if (current == null || current.isEmpty) {
        if (!Win32Ffi.writeUserRunValue(kAutostartValueName, legacy)) {
          Logger.warn(
            'autostart',
            '迁移自启值名失败：写入 $kAutostartValueName 未成功 value=$legacy',
          );
          return false;
        }
        Logger.info(
          'autostart',
          '自启值名已迁移 $kLegacyAutostartValueName -> $kAutostartValueName value=$legacy',
        );
      } else {
        Logger.info(
          'autostart',
          '自启新值名已存在，直接删除旧值名 current=$current legacy=$legacy',
        );
      }
      if (!Win32Ffi.deleteUserRunValue(kLegacyAutostartValueName)) {
        Logger.warn('autostart', '删除旧自启值名 $kLegacyAutostartValueName 失败');
        return false;
      }
      return true;
    } catch (e, st) {
      Logger.warn('autostart', '迁移自启值名异常 ${e.runtimeType}: $e | $st');
      return false;
    }
  }

  /// 注册表指向的 exe 已不存在时删掉该项，返回是否真的删了。
  static bool clearStale() {
    final path = target();
    if (path == null || path.isEmpty) return false;
    if (File(path).existsSync()) return false;
    final ok = disable();
    Logger.warn('autostart', '清理失效自启项 target=$path removed=$ok');
    return ok;
  }

  static String _unquote(String raw) {
    final value = raw.trim();
    if (value.length >= 2 && value.startsWith('"') && value.endsWith('"')) {
      return value.substring(1, value.length - 1);
    }
    return value;
  }
}
