unit uPortableViewerLauncher;

interface

uses System.Classes;

procedure OpenPDFPortable(const AFileName: string);
procedure OpenPDFsPortable(const AFiles: TStrings);
function OpenTemporaryPDFPortable(const AFileName: string): Boolean;
procedure OpenPortableViewer;
function PortableViewerExe: string;

implementation

uses Winapi.Windows, Winapi.ShellAPI, System.SysUtils, Vcl.Dialogs;

function PortableViewerExe: string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
    'FreePDF64ViewerPortable.exe';
end;

procedure LaunchPortable(const AArgument: string); forward;

// PDFs wie beim Explorer ausschliesslich ueber die Windows-Dateizuordnung oeffnen.
// Dem zugeordneten Viewer die Vordergrundaktivierung erlauben, ohne
// eine bestimmte Viewer-EXE zu erzwingen oder TOPMOST zu setzen.
procedure OpenPDFPortable(const AFileName: string);
var
  PDF, Ext: string;
  ExecInfo: TShellExecuteInfo;
begin
  PDF := ExpandFileName(AFileName);
  if not FileExists(PDF) then
    Exit;

  Ext := LowerCase(ExtractFileExt(PDF));
  // Bilder direkt im portablen Viewer öffnen, unabhängig von der Dateizuordnung.
  if (Ext = '.bmp') or (Ext = '.jpg') or (Ext = '.jpeg') or
     (Ext = '.png') or (Ext = '.tif') or (Ext = '.tiff') then
  begin
    LaunchPortable('"' + PDF + '"');
    Exit;
  end;
  if Ext <> '.pdf' then
    Exit;

  ZeroMemory(@ExecInfo, SizeOf(ExecInfo));
  ExecInfo.cbSize := SizeOf(ExecInfo);
  ExecInfo.Wnd := 0;
  ExecInfo.lpVerb := 'open';
  ExecInfo.lpFile := PChar(PDF); // Dateizuordnung, wie Explorer-Doppelklick
  ExecInfo.lpParameters := nil;
  ExecInfo.lpDirectory := PChar(ExtractFilePath(PDF));
  ExecInfo.nShow := SW_SHOWNORMAL;
  // ASFW_ANY = DWORD(-1); kompatibel mit aelteren Delphi-Versionen.
  AllowSetForegroundWindow(DWORD(-1));
  if not ShellExecuteEx(@ExecInfo) then
    MessageDlg('Die PDF-Datei konnte ueber die Windows-Dateizuordnung nicht geoeffnet werden:' +
      sLineBreak + PDF + sLineBreak + SysErrorMessage(GetLastError),
      mtError, [mbOK], 0);
end;

procedure OpenPDFsPortable(const AFiles: TStrings);
var
  I: Integer;
begin
  if AFiles = nil then Exit;
  // PDFs und Bilder einzeln übergeben.
  for I := 0 to AFiles.Count - 1 do
    OpenPDFPortable(AFiles[I]);
end;

procedure LaunchPortable(const AArgument: string);
var
  Exe: string;
  ExecInfo: TShellExecuteInfo;
begin
  Exe := PortableViewerExe;
  if not FileExists(Exe) then
  begin
    MessageDlg('Der portable PDF-Viewer fehlt:' + sLineBreak + Exe,
      mtError, [mbOK], 0);
    Exit;
  end;
  ZeroMemory(@ExecInfo, SizeOf(ExecInfo));
  ExecInfo.cbSize := SizeOf(ExecInfo);
  ExecInfo.lpVerb := 'open';
  ExecInfo.lpFile := PChar(Exe);
  ExecInfo.lpParameters := PChar(AArgument);
  ExecInfo.lpDirectory := PChar(ExtractFilePath(Exe));
  ExecInfo.nShow := SW_SHOWNORMAL;
  AllowSetForegroundWindow(DWORD(-1));
  if not ShellExecuteEx(@ExecInfo) then
    MessageDlg('Der portable PDF-Viewer konnte nicht gestartet werden: ' + Exe,
      mtError, [mbOK], 0);
end;

// Nur ausdrücklich freigegebene ZIP-Vorschauen direkt an den eigenen Viewer.
function OpenTemporaryPDFPortable(const AFileName: string): Boolean;
var
  Exe, Args, WorkDir: string;
  Info: TShellExecuteInfo;
begin
  Result := False;
  Exe := PortableViewerExe;
  if not FileExists(Exe) then
  begin
    MessageDlg('Der portable PDF-Viewer fehlt: ' + Exe, mtError, [mbOK], 0);
    Exit;
  end;
  Args := '"' + AFileName + '"';
  ZeroMemory(@Info, SizeOf(Info));
  Info.cbSize := SizeOf(Info);
  Info.lpVerb := 'open';
  Info.lpFile := PChar(Exe);
  Info.lpParameters := PChar(Args);
  WorkDir := ExtractFilePath(Exe);
  Info.lpDirectory := PChar(WorkDir);
  Info.nShow := SW_SHOWNORMAL;
  AllowSetForegroundWindow(DWORD(-1));
  Result := ShellExecuteEx(@Info);
  if not Result then
    MessageDlg('Der portable PDF-Viewer konnte nicht gestartet werden: ' + Exe,
      mtError, [mbOK], 0);
end;

procedure OpenPortableViewer;
begin
  LaunchPortable('');
end;

end.
