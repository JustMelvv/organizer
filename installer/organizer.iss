; Inno Setup 6 script for Organizer (personal_os) Windows x64 installer
#ifndef MyAppVersion
  #define MyAppVersion "1.5.3"
#endif

[Setup]
AppId={{B7E4F3D2-8F6A-4B1C-9E3A-2D5F8A7C1E90}
AppName=Organizer
AppVersion={#MyAppVersion}
AppPublisher=Organizer
DefaultDirName={localappdata}\Programs\Organizer
DefaultGroupName=Organizer
PrivilegesRequired=lowest
CloseApplications=force
RestartApplications=yes
OutputDir=..\build\windows\installer
OutputBaseFilename=OrganizerSetup-{#MyAppVersion}
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\personal_os.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "russian"; MessagesFile: "compiler:Languages\Russian.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "*.zip"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Organizer"; Filename: "{app}\personal_os.exe"; AppUserModelID: "dev.personal.Organizer"; AppUserModelToastActivatorCLSID: "d49b0314-ee7a-4626-bf79-97cdb8a991bb"
Name: "{autodesktop}\Organizer"; Filename: "{app}\personal_os.exe"; AppUserModelID: "dev.personal.Organizer"; AppUserModelToastActivatorCLSID: "d49b0314-ee7a-4626-bf79-97cdb8a991bb"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\Classes\CLSID\{{d49b0314-ee7a-4626-bf79-97cdb8a991bb}\LocalServer32"; ValueType: string; ValueData: """{app}\personal_os.exe"" -ToastActivated"; Flags: uninsdeletekey

[Run]
Filename: "{app}\personal_os.exe"; Description: "{cm:LaunchProgram,Organizer}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\personal_os.exe"; Flags: nowait skipifnotsilent
