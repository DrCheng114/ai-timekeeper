[Setup]
SourceDir=..
AppId={{8F3C1A72-5B4E-4D21-9C7A-6E2B8D4F1A03}
AppName=问记
AppVersion=1.6.1
AppVerName=问记 1.6.1
VersionInfoVersion=1.6.1.0
AppPublisher=DrCheng114
AppCopyright=Copyright (C) 2026 DrCheng114
DefaultDirName={autopf}\AITimekeeper
DefaultGroupName=问记
DisableProgramGroupPage=yes
OutputDir=dist
OutputBaseFilename=wenji_v1.6.1_setup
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

[Tasks]
Name: "desktopicon"; Description: "创建桌面快捷方式"; GroupDescription: "附加快捷方式:"

[InstallDelete]
Type: files; Name: "{commondesktop}\AI 时间记录.lnk"
Type: files; Name: "{autodesktop}\AI 时间记录.lnk"
Type: files; Name: "{commonprograms}\AI 时间记录.lnk"
Type: files; Name: "{autoprograms}\AI 时间记录.lnk"

[Files]
Source: "C:\Users\hp\dev\ai_timekeeper\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "tools\refresh_icon.cmd"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\问记"; Filename: "{app}\ai_timekeeper.exe"; IconFilename: "{app}\ai_timekeeper.exe"; IconIndex: 0
Name: "{autodesktop}\问记"; Filename: "{app}\ai_timekeeper.exe"; Tasks: desktopicon; IconFilename: "{app}\ai_timekeeper.exe"; IconIndex: 0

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

    DataDir := ExpandConstant('{userappdata}\com.example\ai_timekeeper');
    if not DirExists(DataDir) then Exit;
    if UninstallSilent() then
    begin
      Log('静默卸载：保留数据目录 ' + DataDir);
      Exit;
    end;
    if MsgBox('是否同时删除本机的计时记录与配置？' + #13#10 + DataDir,
              mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      DelTree(DataDir, True, True, True)
    else
      Log('保留数据目录 ' + DataDir);
  end;
end;

