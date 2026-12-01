[Setup]
SourceDir=..
AppId={{8F3C1A72-5B4E-4D21-9C7A-6E2B8D4F1A03}
AppName=问记
AppVersion=2.6.0
AppVerName=问记 2.6.0
VersionInfoVersion=2.6.0.0
AppPublisher=DrCheng114
AppCopyright=Copyright (C) 2026 DrCheng114
DefaultDirName={autopf}\AITimekeeper
DefaultGroupName=问记
DisableProgramGroupPage=yes
OutputDir=dist
OutputBaseFilename=wenji_v2.6.0_setup
SetupIconFile=tools\app.ico
UninstallDisplayIcon={app}\ai_timekeeper.exe
UninstallDisplayName=问记
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "chs"; MessagesFile: "tools\ChineseSimplified.isl"
Name: "cht"; MessagesFile: "tools\ChineseTraditional.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
chs.DesktopShortcut=创建桌面快捷方式
cht.DesktopShortcut=建立桌面捷徑
en.DesktopShortcut=Create a desktop shortcut
chs.StartMenuEntry=开始菜单项
cht.StartMenuEntry=開始功能表項目
en.StartMenuEntry=Start menu entry
chs.InstallComplete=安装完成，问记已就绪。
cht.InstallComplete=安裝完成，問記已就緒。
en.InstallComplete=Setup is complete. Wenji is ready.
chs.UninstallKeepData=是否同时删除本机的计时记录与配置？
cht.UninstallKeepData=是否同時刪除本機的計時記錄與設定？
en.UninstallKeepData=Do you also want to delete the local records and settings?

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加快捷方式:"

[InstallDelete]
Type: files; Name: "{app}\onboarding.pending"
Type: files; Name: "{commondesktop}\AI 时间记录.lnk"
Type: files; Name: "{autodesktop}\AI 时间记录.lnk"
Type: files; Name: "{commonprograms}\AI 时间记录.lnk"
Type: files; Name: "{autoprograms}\AI 时间记录.lnk"

[Files]
Source: "C:\Users\hp\dev\ai_timekeeper\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "tools\refresh_icon.cmd"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\问记"; Filename: "{app}\ai_timekeeper.exe"; IconFilename: "{app}\ai_timekeeper.exe"; IconIndex: 0; AppUserModelID: "{{C1F3A2E7-5B6D-4A8F-9E21-7D4C0B9A6F13}"
Name: "{autodesktop}\问记"; Filename: "{app}\ai_timekeeper.exe"; Tasks: desktopicon; IconFilename: "{app}\ai_timekeeper.exe"; IconIndex: 0; AppUserModelID: "{{C1F3A2E7-5B6D-4A8F-9E21-7D4C0B9A6F13}"

[Run]
Filename: "{app}\ai_timekeeper.exe"; Description: "立即启动问记"; Flags: nowait postinstall skipifsilent
Filename: "{app}\refresh_icon.cmd"; Flags: runhidden nowait skipifdoesntexist

[Code]
const
  RunKey = 'Software\Microsoft\Windows\CurrentVersion\Run';
  LnkNameNew = '问记.lnk';
  LnkNameOld = 'AI 时间记录.lnk';

procedure DeleteRunValue(const ValueName: String);
begin
  try
    if RegDeleteValue(HKEY_CURRENT_USER, RunKey, ValueName) then
      Log('卸载清理：已删除自启值 ' + ValueName)
    else
      Log('卸载清理：自启值不存在或删除失败 ' + ValueName);
  except
    Log('卸载清理：删除自启值异常 ' + ValueName);
  end;
end;

procedure DeleteShortcut(const DirConst, FileName: String);
var
  Path: String;
begin
  try
    Path := AddBackslash(ExpandConstant(DirConst)) + FileName;
    if not FileExists(Path) then
    begin
      Log('卸载清理：快捷方式不存在 ' + Path);
      Exit;
    end;
    if DeleteFile(Path) then
      Log('卸载清理：已删除快捷方式 ' + Path)
    else
      Log('卸载清理：删除快捷方式失败 ' + Path);
  except
    Log('卸载清理：删除快捷方式异常 ' + Path);
  end;
end;

procedure DeleteDataFileIfExists(const Path: String);
begin
  try
    if not FileExists(Path) then
    begin
      Log('卸载清理：文件不存在 ' + Path);
      Exit;
    end;
    if DeleteFile(Path) then
      Log('卸载清理：已删除 ' + Path)
    else
      Log('卸载清理：删除失败 ' + Path);
  except
    Log('卸载清理：删除文件异常 ' + Path);
  end;
end;

procedure DeleteEmptyDir(const DirConst: String);
var
  Path: String;
begin
  try
    Path := ExpandConstant(DirConst);
    if not DirExists(Path) then
    begin
      Log('卸载清理：目录不存在 ' + Path);
      Exit;
    end;
    if RemoveDir(Path) then
      Log('卸载清理：已删除空目录 ' + Path)
    else
      Log('卸载清理：目录非空或无法删除，保留 ' + Path);
  except
    Log('卸载清理：删除目录异常 ' + Path);
  end;
end;

procedure CleanupResidue();
begin
  // 1. 自启注册表值：新名先删，旧名兜底再删一次。
  DeleteRunValue('问记');
  DeleteRunValue('AI Timekeeper');

  // 2. 桌面与开始菜单里的新旧快捷方式（公共 + 当前用户）。
  DeleteShortcut('{commondesktop}', LnkNameNew);
  DeleteShortcut('{autodesktop}', LnkNameNew);
  DeleteShortcut('{commonprograms}', LnkNameNew);
  DeleteShortcut('{autoprograms}', LnkNameNew);
  DeleteShortcut('{commondesktop}', LnkNameOld);
  DeleteShortcut('{autodesktop}', LnkNameOld);
  DeleteShortcut('{commonprograms}', LnkNameOld);
  DeleteShortcut('{autoprograms}', LnkNameOld);

  // 3. %ProgramData% 下的同名空目录，非空则保留。
  DeleteEmptyDir('{commonappdata}\问记');
  DeleteEmptyDir('{commonappdata}\AI 时间记录');
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataDir: String;
begin
  if CurUninstallStep = usPostUninstall then
  begin
    // 残留清理先做，且无论成败都不影响后面的数据目录询问与卸载结果。
    CleanupResidue();

    DataDir := ExpandConstant('{userappdata}\DrCheng114\ai_timekeeper');
    if not DirExists(DataDir) then Exit;
    if UninstallSilent() then
    begin
      Log('静默卸载：保留数据目录 ' + DataDir);
      Exit;
    end;
    if MsgBox('是否同时删除本机的配置与引导标记？' + #13#10 + DataDir,
              mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
    begin
      // 只删配置与引导标记，保留 records、avatars、crash_reports、exports。
      DeleteDataFileIfExists(DataDir + '\config.json');
      DeleteDataFileIfExists(DataDir + '\onboarding.pending');
    end
    else
      Log('保留数据目录 ' + DataDir);
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  PendingDir, PendingPath: String;
begin
  if CurStep <> ssPostInstall then Exit;
  PendingDir := ExpandConstant('{userappdata}\DrCheng114\ai_timekeeper');
  PendingPath := PendingDir + '\onboarding.pending';
  try
    if not ForceDirectories(PendingDir) then
    begin
      Log('首启引导标记目录创建失败 ' + PendingDir);
      Exit;
    end;
    SaveStringToFile(PendingPath, '', False);
    Log('首启引导标记已写入 ' + PendingPath);
  except
    Log('首启引导标记写入失败 ' + PendingPath);
  end;
end;




