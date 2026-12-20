#define AppName "Yidaobujian"
#ifndef AppVersion
  #error AppVersion must be supplied from VERSION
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
Source: "..\bin\ffmpeg.exe"; DestDir: "{app}\bin"; Flags: ignoreversion
Source: "..\bin\ffprobe.exe"; DestDir: "{app}\bin"; Flags: ignoreversion
Source: "..\build\FFMPEG-LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\WebView2-x64.exe"; Flags: dontcopy

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\Yidaobujian.exe"

[Run]
Filename: "{app}\Yidaobujian.exe"; Description: "Launch {#AppName}"; Flags: nowait postinstall skipifsilent

[Code]
const
  WebViewKey = 'SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';

function HasWebView(Root: Integer): Boolean;
var
  Version: String;
begin
  Result := RegQueryStringValue(Root, WebViewKey, 'pv', Version) and
    (Version <> '') and (Version <> '0.0.0.0');
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ExitCode: Integer;
begin
  Result := '';
  if HasWebView(HKCU32) or HasWebView(HKLM32) then
    exit;

  ExtractTemporaryFile('WebView2-x64.exe');
  if not Exec(ExpandConstant('{tmp}\WebView2-x64.exe'), '/silent /install', '',
    SW_HIDE, ewWaitUntilTerminated, ExitCode) then
    Result := 'Could not start the offline Microsoft WebView2 installer.'
  else if not (HasWebView(HKCU32) or HasWebView(HKLM32)) then
    Result := 'Could not install Microsoft WebView2. Exit code: ' + IntToStr(ExitCode);
end;
