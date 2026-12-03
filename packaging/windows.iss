[Setup]
AppId={{AFC81D63-22EB-4D90-A65E-83E4368F2C14}
AppName=留白 Liubai
AppVersion=1.0.1
AppPublisher=Liubai
DefaultDirName={localappdata}\Programs\Liubai
DefaultGroupName=留白
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=Liubai-1.0.1-windows-x64-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\liubai.exe
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: checkedonce

[Files]
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\target\release\liubai.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\RELEASE.md"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\留白"; Filename: "{app}\liubai.exe"
Name: "{autodesktop}\留白"; Filename: "{app}\liubai.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\liubai.exe"; Description: "Launch Liubai"; Flags: nowait postinstall skipifsilent

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "Liubai"; Flags: uninsdeletevalue dontcreatekey
