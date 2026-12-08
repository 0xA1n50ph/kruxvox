; Instalador do KRUXVOX (Inno Setup 6).
; Compilado pelo workflow .github/workflows/build.yml:
;   ISCC /DAppVersion=0.1.0 /DSourceDir=..\build\windows /DOutputDir=..\build\installer installer\kruxvox.iss
; Caminhos relativos são resolvidos a partir desta pasta (installer/).

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\build\windows"
#endif
#ifndef OutputDir
  #define OutputDir "..\build\installer"
#endif

#define AppName "KRUXVOX"
#define AppExe "KRUXVOX.exe"

[Setup]
; AppId identifica a aplicação para upgrades/desinstalação: não altere.
AppId={{6F1D2C3A-8B4E-4C7A-9E21-5A0F3D7B9C41}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppName}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
SetupIconFile=..\icon.ico
UninstallDisplayIcon={app}\{#AppExe}
OutputDir={#OutputDir}
OutputBaseFilename=KRUXVOX-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; Permite escolher entre instalar para todos (admin) ou só para o usuário atual.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
CloseApplications=yes

[Languages]
Name: "brazilianportuguese"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\{#AppExe}"; DestDir: "{app}"; Flags: ignoreversion
; Helper de captura de loopback (procurado em loopback\ ao lado do executável).
Source: "{#SourceDir}\loopback\*"; DestDir: "{app}\loopback"; Flags: ignoreversion recursesubdirs createallsubdirs
; ffmpeg (LGPL) para "Renderizar vídeo" (procurado em ffmpeg\ ao lado do executável).
Source: "{#SourceDir}\ffmpeg\*"; DestDir: "{app}\ffmpeg"; Flags: ignoreversion recursesubdirs createallsubdirs
; Licenças (copiadas para o build pelo workflow)
Source: "{#SourceDir}\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\THIRD-PARTY-NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\OFL-Geist.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autoprograms}\{#AppName} (loopback do sistema)"; Filename: "{app}\{#AppExe}"; Parameters: "-- --loopback"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; Garante que o helper não fique preso em execução durante a desinstalação.
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM LoopbackCapture.exe"; Flags: runhidden; RunOnceId: "KillLoopbackHelper"
