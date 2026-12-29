; Built by windows/installer/build.sh. Installs for the current user, so no administrator is needed.
#ifndef AppVersion
  #error Pass /DAppVersion=x.y.z
#endif

[Setup]
; Never change AppId: updates find the installed copy by it.
AppId={{6F0E6A0B-6B0E-4B53-9C7B-7D3B0E5B1C52}
AppName=Mousumi HRM
AppVersion={#AppVersion}
AppPublisher=Mousumi
AppPublisherURL=https://hrm.mousumibd.org
VersionInfoVersion={#AppVersion}
DefaultDirName={autopf}\Mousumi HRM
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#OutputDir}
OutputBaseFilename=Mousumi-HRM-Setup
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\MousumiHRM.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"

[InstallDelete]
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Mousumi HRM"; Filename: "{app}\MousumiHRM.exe"
Name: "{autodesktop}\Mousumi HRM"; Filename: "{app}\MousumiHRM.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\MousumiHRM.exe"; Description: "Open Mousumi HRM"; Flags: nowait postinstall skipifsilent
