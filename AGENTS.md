# 问记 项目约定

## 版本号必须同步的四处
- lib/models.dart:16 kAppVersion
- tools/setup.iss:5 AppVersion、:6 AppVerName、:14 OutputBaseFilename
- windows/runner/Runner.rc FileVersion 与 ProductVersion

## 禁止改动的标识符
- 轮播：_tipsTimer、_onTipsTick、_tipInterval、_resetTipsTimer、滑块回调
- 异常捕获三路接线：FlutterError.onError、PlatformDispatcher.onError、runZonedGuarded
- crash_reporter 的抑制逻辑与 crash_state.json 结构

## 构建
flutter build windows --release
& "$env:LOCALAPPDATA\InnoSetup6\ISCC.exe" /Q tools\setup.iss

setup.iss 中字面量大括号须写成 {{，否则被当作未定义常量。

## 发布流程（GitHub）
1. 版本号四处同步（见上），kAppVersion 是主版本来源
2. flutter analyze 必须 No issues found!
3. git commit（消息列明新功能与修复）→ git tag -a vX.Y.Z → push main 与 tag
4. 用维护者本机的 GitHub 凭据调 REST API 建 Release，上传 dist/wenji_vX.Y.Z_setup.exe
5. 核验：draft=false、prerelease=false、附件 size 与本地文件一致

凭据只存维护者本机，不写入仓库、不写进提交。

## 报告格式
只写：改动前后各一行、落点行号、i18n 新增键数、analyze 输出。
不跑自测脚本、不抓图、不阻塞等待。
