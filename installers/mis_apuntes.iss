; Windows installer of "Mis apuntes". Installs for the current user only,
; so that updates don't ask for an administrator.
#ifndef MyAppVersion
  #define MyAppVersion "1.38.0"
#endif
#define MyAppName "Mis apuntes"
#define MyAppExeName "misapuntes.exe"

[Setup]
; identifies the app: never change it, or updates install a second copy
AppId={{21DB5645-4E90-4AA4-B605-2E0D68510B88}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
DefaultDirName={localappdata}\Programs\{#MyAppName}
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir={#SourcePath}
OutputBaseFilename=MisApuntesSetup
SetupIconFile={#SourcePath}\..\windows\runner\resources\app_icon.ico
Compression=lzma
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=yes

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourcePath}\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
; after installing by hand
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall skipifsilent
; after an update started from inside the app
Filename: "{app}\{#MyAppExeName}"; Flags: nowait; Check: WizardSilent
