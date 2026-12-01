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
4. 打包：flutter build windows --release + ISCC，产物 dist/wenji_vX.Y.Z_setup.exe
5. 发布：`bash tools/release.sh X.Y.Z [更新说明.md]`
   脚本会校验版本号/tag/安装包一致性，建 Release 并上传附件，最后打印下载地址
6. 凭据只存维护者本机（默认 ~/.wenji-release/github.token），不写入仓库、不写进提交

脚本查到同名 Release 会直接中止，属正常保护；要改已发布版本的正文请到网页编辑。

## 外观与布局（v2.4 起）
- 皮肤枚举 `AppSkin`（aurora/rose/starry/pureBlack/pureWhite）与布局枚举 `AppLayout`（landscape/portrait）都在 lib/models.dart
- 具体配色与装饰图案集中在 lib/ui/app_theme.dart：`AppPalette.forSkin()` 给色值，`SkinPainter` 画装饰，`SkinChoiceCard` / `LayoutChoiceChip` 是设置页缩略图
- 新增一套皮肤要同时改三处：`AppPalette.forSkin()`、i18n 的 `skinXxx` 标签与 `skinLabel()`、引导页第 8 页的卡片列表
- 主界面卡片只构造一次，横版分左右两栏、竖版按顺序单栏，新增卡片必须走 `addCard()` 才能保证两种布局和彩蛋触发点都在

## AI 娘与桌宠（v2.5 起，v2.6 换内置立绘）

- `lib/services/ai_companions.dart`：纯 Dart，角色参数（22 个内置 appKey + 问记娘 `wenji`）、亲密度、排位、心情、台词 key。不依赖 Flutter / 文件 / 网络。
- `lib/ui/companion_painter.dart`：`CompanionPainter` 同一骨架支持 Q 版与正常比例两版，靠 `CompanionSpec` 换发色/瞳色/服装/发型/头饰；`CompanionMotif` 画模型特点的抽象小点缀（**不复制任何官方 logo**）。`CompanionPortrait` / `CompanionAvatar` / `SpokenTip` 也在此。
- `lib/ui/companion_card.dart`：台词卡片、形象管理页、问记娘吃醋彩蛋（第 8 号彩蛋）。
- `lib/ui/companion_pet.dart`：桌宠只显示内置形象，**不读 companions/ 里的自定义图片**。
- 小贴士正文仍来自 `usage_tips.dart`（三语齐全），`SpokenTip` 只补说话者；候选池门槛是「有记录即入池」。
- 自定义形象目录 `companions/` 由 `record_store.dart` 统一管理（项目铁律：全工程唯一碰文件的地方），文件命名 `companionFileName(appKey, style)`；问记娘 `kCompanionHostId` 永远返回 null，不可替换。
- **版权底线**：仓库与安装包内不得出现任何第三方 / 用户图片；用户图只存本机、不上传、不分发。`assets/companions/` 下 12 张内置立绘是本项目自行生成的原创资源，随 MIT 授权开源；新增/替换内置形象必须同样是原创生成图，不得引入画师稿、官方角色或用户图。`CompanionPainter` 仅作资源缺失兜底。
- 桌宠是主窗口的迷你模式：`WindowService.enterPetMode/exitPetMode` 用 `window_manager` 的可逆 API（frameless ↔ `setTitleBarStyle(TitleBarStyle.normal)`），零新依赖、不改 `windows/` 原生侧。托盘菜单「切换桌宠」由 `main.dart` 的 `togglePet()` 驱动。

## 报告格式
只写：改动前后各一行、落点行号、i18n 新增键数、analyze 输出。
不跑自测脚本、不抓图、不阻塞等待。
