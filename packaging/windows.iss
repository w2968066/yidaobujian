#define AppName "Yidaobujian"
#ifndef AppVersion
  #define AppVersion "4.0.1"
#endif

[Setup]
AppId=Yidaobujian.Desktop
AppName={#AppName}
AppVersion={#AppVersion}
DefaultDirName={localappdata}\Programs\Yidaobujian
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\release-assets
OutputBaseFilename=Yidaobujian-{#AppVersion}-windows-x64-setup
SetupIconFile=..\assets\app-icon.ico
UninstallDisplayIcon={app}\Yidaobujian.exe
Compression=lzma2
SolidCompression=yes

[Files]
Source: "..\dist\Yidaobujian.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\THIRD_PARTY_NOTICES.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\Yidaobujian.exe"

[Run]
Filename: "{app}\Yidaobujian.exe"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent
