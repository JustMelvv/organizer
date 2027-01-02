; Inno Setup 6 script for Organizer (personal_os) Windows x64 installer
#ifndef MyAppVersion
  #define MyAppVersion "1.7.3"
#endif
#define MyAppName "Organizer"
#define MyAppExeName "personal_os.exe"
; Must match kAppUserModelId in windows/runner/app_identity.h
#define MyAppUserModelID "dev.personal.Organizer"
#define MyAppToastActivatorCLSID "d49b0314-ee7a-4626-bf79-97cdb8a991bb"
#define MyAppToastActivatorSubkey "Software\Classes\CLSID\{{" + MyAppToastActivatorCLSID + "}\LocalServer32"
; Must match kAutostartRunRegSubkey / kAutostartRunValueName / kStartMinimizedFlag in windows/runner/app_identity.h
#define MyAppRunRegSubkey "Software\Microsoft\Windows\CurrentVersion\Run"
#define MyAppStartMinimizedFlag "--minimized"

[Setup]
AppId={{B7E4F3D2-8F6A-4B1C-9E3A-2D5F8A7C1E90}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppName}
DefaultDirName={localappdata}\Programs\{#MyAppName}
DefaultGroupName={#MyAppName}
PrivilegesRequired=lowest
CloseApplications=force
RestartApplications=yes
OutputDir=..\build\windows\installer
OutputBaseFilename=OrganizerSetup-{#MyAppVersion}
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[CustomMessages]
russian.AutoStartMinimized=Запускать {#MyAppName} при входе в Windows (свёрнутым в трей)
english.AutoStartMinimized=Launch {#MyAppName} at Windows startup (minimized to tray)

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"
Name: "autostart"; Description: "{cm:AutoStartMinimized}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "*.zip"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; WorkingDir: "{app}"; IconFilename: "{app}\{#MyAppExeName}"; AppUserModelID: "{#MyAppUserModelID}"; AppUserModelToastActivatorCLSID: "{#MyAppToastActivatorCLSID}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; WorkingDir: "{app}"; IconFilename: "{app}\{#MyAppExeName}"; AppUserModelID: "{#MyAppUserModelID}"; AppUserModelToastActivatorCLSID: "{#MyAppToastActivatorCLSID}"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "{#MyAppToastActivatorSubkey}"; ValueType: string; ValueData: """{app}\{#MyAppExeName}"" -ToastActivated"; Flags: uninsdeletekey
Root: HKCU; Subkey: "{#MyAppRunRegSubkey}"; ValueType: string; ValueName: "{#MyAppName}"; ValueData: """{app}\{#MyAppExeName}"" {#MyAppStartMinimizedFlag}"; Flags: uninsdeletevalue; Tasks: autostart

[Run]
Filename: "{app}\{#MyAppExeName}"; Parameters: "--sync-taskbar-pin"; Flags: runhidden waituntilterminated
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\{#MyAppExeName}"; Flags: nowait skipifnotsilent

[Code]
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    { Remove autostart entry even if it was enabled later from app Settings }
    RegDeleteValue(HKCU, '{#MyAppRunRegSubkey}', '{#MyAppName}');
  end;
end;
