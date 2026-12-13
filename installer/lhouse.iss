; Installateur Windows de L House : un seul fichier qui installe l'application
; et l'agent (contrôle du PC à distance), crée les raccourcis et ouvre le pare-feu.
#define AppVersion GetEnv("LHOUSE_VERSION")
#if AppVersion == ""
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{7B6E2C1A-4F3D-4B8E-9A61-2D5C8E0F1A73}
AppName=L House
AppVersion={#AppVersion}
AppPublisher=Alexis
DefaultDirName={autopf}\L House
DefaultGroupName=L House
DisableProgramGroupPage=yes
DisableDirPage=yes
DisableReadyPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=L House pour Windows
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\L House.exe
UninstallDisplayName=L House
WizardStyle=modern
Compression=lzma2/max
SolidCompression=yes
CloseApplications=force

[Languages]
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer un raccourci sur le Bureau"

[Files]
Source: "..\build\windows\x64\runner\Release\maison.exe"; DestDir: "{app}"; DestName: "L House.exe"; Flags: ignoreversion
Source: "..\build\windows\x64\runner\Release\*"; Excludes: "maison.exe"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\MaisonAgent.exe"; DestDir: "{app}"; DestName: "L House Agent.exe"; Flags: ignoreversion
Source: "..\lhcapture.dll"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist

[Icons]
Name: "{autoprograms}\L House"; Filename: "{app}\L House.exe"
Name: "{autodesktop}\L House"; Filename: "{app}\L House.exe"; Tasks: desktopicon

[Run]
; Arrête l'ancien agent puis installe le nouveau (démarrage automatique + pare-feu).
Filename: "{sys}\schtasks.exe"; Parameters: "/end /tn MaisonAgent"; Flags: runhidden; StatusMsg: "Installation de l'agent…"
Filename: "{sys}\taskkill.exe"; Parameters: "/f /im ""L House Agent.exe"""; Flags: runhidden
Filename: "{app}\L House Agent.exe"; Parameters: "--install"; Flags: runhidden waituntilterminated
Filename: "{app}\L House.exe"; Description: "Ouvrir L House"; Flags: nowait postinstall skipifsilent runasoriginaluser
; Mise à jour depuis l'app (installation silencieuse) : relance L House.
Filename: "{app}\L House.exe"; Flags: nowait runasoriginaluser; Check: WizardSilent

[UninstallRun]
Filename: "{sys}\schtasks.exe"; Parameters: "/end /tn MaisonAgent"; Flags: runhidden; RunOnceId: "StopAgent"
Filename: "{sys}\taskkill.exe"; Parameters: "/f /im ""L House Agent.exe"""; Flags: runhidden; RunOnceId: "KillAgent"
Filename: "{app}\L House Agent.exe"; Parameters: "--uninstall"; Flags: runhidden; RunOnceId: "UninstallAgent"
; Plus de démarrage avec Windows une fois désinstallée.
Filename: "{sys}\reg.exe"; Parameters: "delete ""HKCU\Software\Microsoft\Windows\CurrentVersion\Run"" /v ""L House"" /f"; Flags: runhidden; RunOnceId: "RemoveRun"
