; Script Inno Setup 6 pour KALIX (Windows x64).
;
; Construction :
;   1. flutter build windows --release --build-name=1.0.0 --build-number=1
;   2. iscc installer\windows\tena_budget.iss
;
; Le script ne signe rien. Sans certificat de code-signing, Windows SmartScreen
; affichera un avertissement lors de l'exécution du programme d'installation.
; Voir docs/WINDOWS_BUILD.md.

#define MyAppName "KALIX"
#define MyAppVersion "1.0.0"
#define MyAppPublisher "KALIX"
#define MyAppExeName "tena_budget.exe"
#define MyAppId "{{8E9C2B3A-5D7F-4C21-9A0E-7F6B2D4C1E88}"
#ifndef BuildReleaseDir
#define BuildReleaseDir "..\..\tena_app\build\windows\x64\runner\Release"
#endif

[Setup]
AppId={#MyAppId}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
OutputDir=..\..\release\windows
OutputBaseFilename=KALIX-{#MyAppVersion}-x64-setup
SetupIconFile=..\..\tena_app\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
CloseApplications=yes
RestartApplications=no
DisableWelcomePage=no
; Aucune donnée utilisateur n'est supprimée à la désinstallation : la base
; chiffrée et les sauvegardes restent dans le profil de l'utilisateur.
UninstallDisplayName={#MyAppName}

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#BuildReleaseDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall skipifsilent

[Code]
function InitializeSetup(): Boolean;
begin
  Result := True;
  if not FileExists(ExpandConstant('{#BuildReleaseDir}\{#MyAppExeName}')) then
  begin
    MsgBox('Le build Windows est introuvable :' + #13#10 +
           ExpandConstant('{#BuildReleaseDir}\{#MyAppExeName}') + #13#10#13#10 +
           'Exécutez d''abord : flutter build windows --release',
           mbError, MB_OK);
    Result := False;
  end;
end;
