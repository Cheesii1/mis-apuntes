; Windows installer of "Borrón" (before: "Mis apuntes"). Installs for the current user only,
; so that updates don't ask for an administrator.
#ifndef MyAppVersion
  #define MyAppVersion "1.38.0"
#endif
#define MyAppName "Borrón"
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
ChangesAssociations=yes

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourcePath}\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

; the shortcuts of the old name
[InstallDelete]
Type: files; Name: "{autoprograms}\Mis apuntes.lnk"
Type: files; Name: "{autodesktop}\Mis apuntes.lnk"

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

; opening files with the app: in "Open with" and in the Windows default apps
[Registry]
Root: HKA; Subkey: "Software\Classes\MisApuntes.Document"; ValueType: string; ValueData: "Nota de {#MyAppName}"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\MisApuntes.Document\DefaultIcon"; ValueType: string; ValueData: "{app}\{#MyAppExeName},0"
Root: HKA; Subkey: "Software\Classes\MisApuntes.Document\shell\open\command"; ValueType: string; ValueData: """{app}\{#MyAppExeName}"" ""%1"""
Root: HKA; Subkey: "Software\Classes\MisApuntes.Pdf"; ValueType: string; ValueData: "Documento PDF"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\MisApuntes.Pdf\DefaultIcon"; ValueType: string; ValueData: "{app}\{#MyAppExeName},0"
Root: HKA; Subkey: "Software\Classes\MisApuntes.Pdf\shell\open\command"; ValueType: string; ValueData: """{app}\{#MyAppExeName}"" ""%1"""
Root: HKA; Subkey: "Software\Classes\.sbn2"; ValueType: string; ValueData: "MisApuntes.Document"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.sba"; ValueType: string; ValueData: "MisApuntes.Document"; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.sbn2\OpenWithProgids"; ValueType: string; ValueName: "MisApuntes.Document"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.sba\OpenWithProgids"; ValueType: string; ValueName: "MisApuntes.Document"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.sbn\OpenWithProgids"; ValueType: string; ValueName: "MisApuntes.Document"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\Classes\.pdf\OpenWithProgids"; ValueType: string; ValueName: "MisApuntes.Pdf"; ValueData: ""; Flags: uninsdeletevalue
Root: HKA; Subkey: "Software\MisApuntes"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\MisApuntes\Capabilities"; ValueType: string; ValueName: "ApplicationName"; ValueData: "{#MyAppName}"
Root: HKA; Subkey: "Software\MisApuntes\Capabilities"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "Apuntes a mano y PDF"
Root: HKA; Subkey: "Software\MisApuntes\Capabilities\FileAssociations"; ValueType: string; ValueName: ".pdf"; ValueData: "MisApuntes.Pdf"
Root: HKA; Subkey: "Software\MisApuntes\Capabilities\FileAssociations"; ValueType: string; ValueName: ".sbn2"; ValueData: "MisApuntes.Document"
Root: HKA; Subkey: "Software\MisApuntes\Capabilities\FileAssociations"; ValueType: string; ValueName: ".sba"; ValueData: "MisApuntes.Document"
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: string; ValueName: "{#MyAppName}"; ValueData: "Software\MisApuntes\Capabilities"; Flags: uninsdeletevalue

[Run]
; after installing by hand
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#MyAppName}}"; Flags: nowait postinstall skipifsilent
; after an update started from inside the app
Filename: "{app}\{#MyAppExeName}"; Flags: nowait; Check: WizardSilent
