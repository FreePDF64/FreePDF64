unit uFreePDFFileConflict;
interface
uses Vcl.Forms, System.Classes, System.SysUtils, System.Generics.Collections;
function TransferUIActive: Boolean;
procedure BeginSearchShellGuard;
procedure EndSearchShellGuard;
function SearchShellGuardActive: Boolean;
function DeferSearchShellMessage(AMessage: Cardinal): Boolean;
type TTransferPrepare = reference to function(const Source: string): string;
  TTransferFinishUI = reference to procedure(Targets: TStrings);
  TTransferPrepareEntry = reference to procedure(const Source: string);
  TTransferListChildren = reference to procedure(const Source: string; Names: TStrings);
  TTransferSize = record
    Files, Folders: Int64;
    Bytes: UInt64;
    Complete: Boolean;
  end;
  // Der Bestätigungsdialog liefert die bereits gelesenen Größen. Nur
  // Verzeichnisaggregate speichern, damit auch atomare F6-Moves ohne
  // erneutes Durchlaufen der Unterverzeichnisse angezeigt werden können.
  TTransferTotals = class
  public
    Summary: TTransferSize;
    Subtrees: TDictionary<string, TTransferSize>;
    constructor Create;
    destructor Destroy; override;
  end;
procedure RunNetworkDeleteBatch(AOwner: TForm; Paths: TStrings;
  out Removed: TArray<Boolean>; out Cancelled: Boolean; out Failure: string);
procedure RunArchiveProgress(AOwner: TForm; const Action: string; const Work: TProc);
procedure ReportArchiveProgress(const Name: string; Index, Total: Integer);
procedure ReportArchiveFileProgress(const Name: string; BytesRead, FileSize: Int64);
procedure ReportZipTransferPreparation(BytesRead, FileSize: Int64);
function TransferPreparationCancelled: Boolean;
function TransferPathSupported(const Path: string; Attr: Cardinal): Boolean;
procedure TransferBatch(AOwner: TForm; Paths: TStrings; const Dest, ActionName: string;
  AMove, AutoRename: Boolean; out MovedItems: TArray<Boolean>;
  out DoneCount, ConflictCount, FailedCount: Integer; out Cancelled: Boolean;
  const Prepare: TTransferPrepare = nil; const Finish: TProc = nil;
  const FinishUI: TTransferFinishUI = nil; HasChanges: PBoolean = nil;
  Totals: TTransferTotals = nil;
  const PrepareEntry: TTransferPrepareEntry = nil;
  const ListChildren: TTransferListChildren = nil);
procedure TransferOne(AOwner: TForm; const S, Dest, ActionName: string;
  AMove, AutoRename: Boolean; var SkipAll, SkipConflicts, ReplaceAll, Cancelled: Boolean;
  var DoneCount, ConflictCount, FailedCount: Integer; out Moved: Boolean;
  const Touched: TStrings = nil; HasChanges: PBoolean = nil;
  const PrepareEntry: TTransferPrepareEntry = nil;
  const ListChildren: TTransferListChildren = nil);
implementation
uses Winapi.Windows, System.Math,
  Winapi.Messages, Vcl.Controls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.StdCtrls, Vcl.Dialogs, Vcl.Graphics, FreePDF64_Unit;
type
  TTransferProgress = class(TForm)
  public
    Bar, TotalBar: TProgressBar;
    Info, TotalInfo, ByteInfo: TLabel;
    Timer: TTimer;
    Worker: TThread;
    StopFlag, FinishedFlag, ItemPercent, ItemIndex, CleanupFlag: Integer;
    StopButton: TButton;
    CompleteUI: TProc;
    CompletingUI: Boolean;
    Total: Integer;
    ArchiveMode, DeleteMode: Boolean;
    PreviousOnMessage: TMessageEvent;
    ShellWnd1, ShellWnd2: HWND;
    CurrentFile: string;
    DirectoryMode: Boolean;
    Totals: TTransferTotals;
    CompletedFiles, CompletedFolders: Int64;
    CompletedBytes, CurrentBytes, CurrentSize: UInt64;
    CurrentSizeKnown, CountsExact: Boolean;
    procedure NoteFileSuccess(const Target: string);
    procedure NoteFolderSuccess(const Source: string; FastMove: Boolean);
    procedure ResetFileProgress;
    procedure UpdateTransferDisplay;
    procedure CollectShellMessages;
    procedure ObserveMessage(var Msg: TMsg; var Handled: Boolean);
    procedure SetCurrent(const AFile: string; ADirectory: Boolean);
    procedure Tick(Sender: TObject);
    procedure StopClick(Sender: TObject);
    procedure CheckClose(Sender: TObject; var CanClose: Boolean);
  end;
var
  TransferUIDepth: Integer;
  SearchShellGuard: Boolean;

threadvar
  ActiveProgress: TTransferProgress;

constructor TTransferTotals.Create;
begin
  inherited Create;
  Subtrees := TDictionary<string, TTransferSize>.Create;
end;

destructor TTransferTotals.Destroy;
begin
  Subtrees.Free;
  inherited;
end;

function TransferUIActive: Boolean;
begin
  Result := TransferUIDepth > 0;
end;

function TransferCallback(TotalFileSize, TotalBytesTransferred, StreamSize,
  StreamBytesTransferred: Int64; StreamNumber, CallbackReason: DWORD;
  SourceFile, DestinationFile: THandle; Data: Pointer): DWORD; stdcall;
var P: TTransferProgress;
begin
  P := TTransferProgress(Data);
  // Windows liefert den kumulierten Stand der aktuellen Datei. Der
  // bestätigte Gesamtstand wird erst nach erfolgreicher Übertragung erhöht.
  System.TMonitor.Enter(P);
  try
    if TotalFileSize >= 0 then
    begin
      P.CurrentSize := UInt64(TotalFileSize);
      P.CurrentSizeKnown := True;
    end;
    if TotalBytesTransferred >= 0 then P.CurrentBytes := UInt64(TotalBytesTransferred);
    if TotalFileSize > 0 then
      P.ItemPercent := EnsureRange(Trunc(100.0 * TotalBytesTransferred / TotalFileSize), 0, 100);
  finally System.TMonitor.Exit(P); end;
  if InterlockedCompareExchange(P.StopFlag, 0, 0) <> 0 then
    Result := PROGRESS_CANCEL
  else Result := PROGRESS_CONTINUE;
end;

procedure TTransferProgress.StopClick(Sender: TObject);
begin
  if CompletingUI or (InterlockedCompareExchange(CleanupFlag, 0, 0) <> 0) then Exit;
  InterlockedExchange(StopFlag, 1);
  if DeleteMode then
  begin
    StopButton.Enabled := False;
    Info.Caption := 'Abbruch angefordert – warte auf Netzlaufwerk ...';
  end
  else Info.Caption := 'Abbruch wird durchgeführt ...';
end;

procedure TTransferProgress.CheckClose(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not CompletingUI and not Assigned(CompleteUI) and
    (InterlockedCompareExchange(FinishedFlag, 0, 0) <> 0) and
    (WaitForSingleObject(Worker.Handle, 0) = WAIT_OBJECT_0);
  if not CanClose then StopClick(Sender);
end;

procedure TTransferProgress.SetCurrent(const AFile: string; ADirectory: Boolean);
begin
  System.TMonitor.Enter(Self);
  try
    CurrentFile := AFile;
    DirectoryMode := ADirectory;
    CurrentBytes := 0;
    CurrentSize := 0;
    CurrentSizeKnown := False;
    InterlockedExchange(ItemPercent, 0);
  finally System.TMonitor.Exit(Self); end;
end;

procedure TTransferProgress.ResetFileProgress;
begin
  System.TMonitor.Enter(Self);
  try
    CurrentBytes := 0;
    CurrentSize := 0;
    CurrentSizeKnown := False;
    ItemPercent := 0;
  finally System.TMonitor.Exit(Self); end;
end;

procedure TTransferProgress.NoteFileSuccess(const Target: string);
var Data: WIN32_FILE_ATTRIBUTE_DATA; Size: UInt64; Known: Boolean;
begin
  // Bei CopyFileEx steht die Größe aus dem Callback bereit. Ein direktes
  // Umbenennen/Bewegen kann ohne Callback enden; nur dann Metadaten lesen.
  Size := CurrentSize;
  Known := CurrentSizeKnown;
  if not Known then
  begin
    Known := GetFileAttributesEx(PChar(Target), GetFileExInfoStandard, @Data);
    if Known then Size := (UInt64(Data.nFileSizeHigh) shl 32) + Data.nFileSizeLow;
  end;
  System.TMonitor.Enter(Self);
  try
    Inc(CompletedFiles);
    Inc(CompletedBytes, Size);
    if not Known then CountsExact := False;
    CurrentBytes := 0;
    CurrentSize := 0;
    CurrentSizeKnown := False;
    ItemPercent := 100;
  finally System.TMonitor.Exit(Self); end;
end;

procedure TTransferProgress.NoteFolderSuccess(const Source: string; FastMove: Boolean);
var Stats: TTransferSize; Known: Boolean;
begin
  Stats := Default(TTransferSize);
  Known := not FastMove;
  if FastMove and Assigned(Totals) then
    Known := Totals.Subtrees.TryGetValue(LowerCase(ExcludeTrailingPathDelimiter(Source)), Stats);
  System.TMonitor.Enter(Self);
  try
    if FastMove and Known then
    begin
      Inc(CompletedFiles, Stats.Files);
      Inc(CompletedFolders, Stats.Folders);
      Inc(CompletedBytes, Stats.Bytes);
      if not Stats.Complete then CountsExact := False;
    end
    else
    begin
      Inc(CompletedFolders);
      if FastMove then CountsExact := False;
    end;
  finally System.TMonitor.Exit(Self); end;
end;

function ProgressByteText(Bytes: UInt64): string;
begin
  if Bytes < 1024 then Result := Format('%d Bytes', [Bytes])
  else if Bytes < UInt64(1024)*1024 then Result := Format('%.2n KB', [Bytes / 1024.0])
  else if Bytes < UInt64(1024)*1024*1024 then Result := Format('%.2n MB', [Bytes / 1048576.0])
  else if Bytes < UInt64(1024)*1024*1024*1024 then Result := Format('%.2n GB', [Bytes / 1073741824.0])
  else Result := Format('%.2n TB', [Bytes / 1099511627776.0]);
end;

procedure TTransferProgress.UpdateTransferDisplay;
var
  P, NewPosition: Integer;
  F, NewCaption, Prefix: string;
  IsDir, Exact, Known: Boolean;
  Files, Folders, Entries: Int64;
  Bytes: UInt64;
begin
  if not System.TMonitor.TryEnter(Self) then Exit;
  try
    F := CurrentFile;
    IsDir := DirectoryMode;
    P := ItemPercent;
    Files := CompletedFiles;
    Folders := CompletedFolders;
    Bytes := CompletedBytes + CurrentBytes;
    Exact := CountsExact;
  finally System.TMonitor.Exit(Self); end;
  if DeleteMode then
  begin
    // Keine rekursive Vorabzaehlung auf dem Netzwerk. Der obere Balken
    // zeigt Aktivitaet, der untere nur nachweislich entfernte Hauptobjekte.
    NewPosition := EnsureRange(InterlockedCompareExchange(ItemIndex, 0, 0), 0, Total);
    TotalInfo.Caption := Format('Auswahl: %d von %d abgeschlossen', [NewPosition, Total]);
    if Total > 0 then TotalBar.Position := Trunc(Int64(NewPosition) * 1000 / Total);
    ByteInfo.Caption := Format('Gelöscht: %d Dateien, %d Verzeichnisse', [Files, Folders]);
    if (F <> '') and (InterlockedCompareExchange(StopFlag, 0, 0) = 0) then
      Info.Caption := ExtractFileName(ExcludeTrailingPathDelimiter(F));
    Exit;
  end;
  if IsDir then P := 0;
  P := EnsureRange(P, 0, 100);
  if Bar.Position <> P * 10 then Bar.Position := P * 10;
  Known := Assigned(Totals) and Totals.Summary.Complete and Exact;
  if Known then
    Known := (Files <= Totals.Summary.Files) and
      (Folders <= Totals.Summary.Folders) and (Bytes <= Totals.Summary.Bytes);
  if Known then
  begin
    if TotalBar.Style <> pbstNormal then TotalBar.Style := pbstNormal;
    NewCaption := Format('Dateien: %d von %d  |  Verzeichnisse: %d von %d',
      [Files, Totals.Summary.Files, Folders, Totals.Summary.Folders]);
    if TotalInfo.Caption <> NewCaption then TotalInfo.Caption := NewCaption;
    NewCaption := 'Daten: ' + ProgressByteText(Bytes) + ' von ' +
      ProgressByteText(Totals.Summary.Bytes);
    if ByteInfo.Caption <> NewCaption then ByteInfo.Caption := NewCaption;
    // Bei leeren Dateien/Ordnern gibt es keine Bytes; dann sind erledigte
    // Einträge die sinnvolle Gesamtfortschrittsbasis.
    if Totals.Summary.Bytes > 0 then
      NewPosition := EnsureRange(Trunc((Bytes / Totals.Summary.Bytes) * 1000), 0, 1000)
    else
    begin
      Entries := Totals.Summary.Files + Totals.Summary.Folders;
      if Entries > 0 then
        NewPosition := EnsureRange(Trunc(((Files + Folders) / Entries) * 1000), 0, 1000)
      else NewPosition := 0;
    end;
    if TotalBar.Position <> NewPosition then TotalBar.Position := NewPosition;
  end
  else
  begin
    // Keine erfundenen Summen bei unvollständiger Vorabzählung oder Aufrufen
    // ohne Bestätigungsdialog (z. B. Suchtreffer).
    if TotalBar.Style <> pbstMarquee then TotalBar.Style := pbstMarquee;
    if Exact then Prefix := '' else Prefix := 'mind. ';
    NewCaption := Format('Dateien: %s%d  |  Verzeichnisse: %s%d', [Prefix, Files, Prefix, Folders]);
    if TotalInfo.Caption <> NewCaption then TotalInfo.Caption := NewCaption;
    NewCaption := 'Daten: ' + Prefix + ProgressByteText(Bytes);
    if ByteInfo.Caption <> NewCaption then ByteInfo.Caption := NewCaption;
  end;
  // Keine Indexnummer der äußeren Auswahl vor den Dateinamen setzen.
  if Copy(F, 1, 5) = 'ZIP: ' then NewCaption := F
  else NewCaption := ExtractFileName(ExcludeTrailingPathDelimiter(F));
  if (NewCaption <> '') and (InterlockedCompareExchange(StopFlag, 0, 0) = 0) and
     (InterlockedCompareExchange(CleanupFlag, 0, 0) = 0) and
     (Info.Caption <> NewCaption) then Info.Caption := NewCaption;
end;

// Nur die gepostete LMD-Transfernachricht buendeln.
// Andere Fenster und Nachrichten bleiben unveraendert.
const LMDTransferNotification = $289E;

function SearchShellGuardActive: Boolean;
begin
  Result := SearchShellGuard;
end;

procedure BeginSearchShellGuard;
begin
  if SearchShellGuard then Exit;

  SearchShellGuard := True;

end;

function DeferSearchShellMessage(AMessage: Cardinal): Boolean;
begin
  Result := SearchShellGuard and (AMessage = LMDTransferNotification);
end;

procedure EndSearchShellGuard;
var M: TMsg;
  procedure Drain(W: HWND);
  begin
    while PeekMessage(M, W, LMDTransferNotification,
      LMDTransferNotification, PM_REMOVE) do begin end;
  end;
begin
  if not SearchShellGuard then Exit;
  try
    if Assigned(FreePDF64_Form) then
    begin
      if FreePDF64_Form.LMDShellList1.HandleAllocated then
        Drain(FreePDF64_Form.LMDShellList1.Handle);
      if FreePDF64_Form.LMDShellList2.HandleAllocated then
        Drain(FreePDF64_Form.LMDShellList2.Handle);
    end;

    // Keine erzwungene Vollaktualisierung: diese blockiert den GUI-Thread.
    // Bei Bedarf kann der Anwender im Hauptfenster aktualisieren.
  finally
    SearchShellGuard := False;

  end;
end;

procedure TTransferProgress.CollectShellMessages;
var M: TMsg;
begin
  if ShellWnd1 <> 0 then
    while PeekMessage(M, ShellWnd1, LMDTransferNotification,
      LMDTransferNotification, PM_REMOVE) do begin end;
  if ShellWnd2 <> 0 then
    while PeekMessage(M, ShellWnd2, LMDTransferNotification,
      LMDTransferNotification, PM_REMOVE) do begin end;
end;

procedure TTransferProgress.ObserveMessage(var Msg: TMsg; var Handled: Boolean);
begin
  if Msg.message = LMDTransferNotification then
  begin
    if (ShellWnd1 <> 0) and (Msg.hwnd = ShellWnd1) then
    begin Handled := True; Exit; end;
    if (ShellWnd2 <> 0) and (Msg.hwnd = ShellWnd2) then
    begin Handled := True; Exit; end;
  end;
  if Assigned(PreviousOnMessage) then PreviousOnMessage(Msg, Handled);
end;

function TransferPreparationCancelled: Boolean;
begin
  Result := Assigned(ActiveProgress) and
    (InterlockedCompareExchange(ActiveProgress.StopFlag, 0, 0) <> 0);
end;

procedure TTransferProgress.Tick(Sender: TObject);
var I, P, TotalPosition: Integer; F: string;
begin
  if (InterlockedCompareExchange(FinishedFlag, 0, 0) <> 0) and
    (WaitForSingleObject(Worker.Handle, 0) = WAIT_OBJECT_0) then
  begin
    Timer.Enabled := False;
    if not ArchiveMode then UpdateTransferDisplay;
    if Assigned(CompleteUI) then
    begin
      CompletingUI := True;
      StopButton.Enabled := False;
      Info.Caption := 'Zielverzeichnis wird aktualisiert ...';
      Info.Update;
      try
        CollectShellMessages;
        CompleteUI();
      finally
        CompleteUI := nil;
        CompletingUI := False;
      end;
    end;
    ModalResult := mrOk;
    Exit;
  end;
  if InterlockedCompareExchange(CleanupFlag, 0, 0) <> 0 then
  begin
    StopButton.Enabled := False;
    Info.Caption := 'Temporäre Dateien werden entfernt ...';
    if not ArchiveMode then UpdateTransferDisplay;
    Exit;
  end;
  if not ArchiveMode then
  begin
    UpdateTransferDisplay;
    Exit;
  end;
  if not System.TMonitor.TryEnter(Self) then Exit;
  try
    I := InterlockedCompareExchange(ItemIndex, 0, 0);
    F := CurrentFile;
    P := InterlockedCompareExchange(ItemPercent, 0, 0);
  finally System.TMonitor.Exit(Self); end;

  P := EnsureRange(P, 0, 100);
  if Bar.Position <> P * 10 then Bar.Position := P * 10;
  if Total > 0 then
  begin
    TotalPosition := EnsureRange(Trunc(Int64(I) * 1000 / Total), 0, 1000);
    if TotalBar.Position <> TotalPosition then TotalBar.Position := TotalPosition;
    TotalInfo.Caption := Format('Einträge: %d von %d', [Min(I, Total), Total]);
  end
  else
  begin
    TotalBar.Position := 0;
    TotalInfo.Caption := 'Einträge werden vorbereitet ...';
  end;
  if InterlockedCompareExchange(StopFlag, 0, 0) = 0 then
    Info.Caption := F;

end;

// Cloud-Dateien sind Reparse-Points, aber keine Verzeichnisumleitungen.
// Ausschliesslich die dokumentierten CLOUD-Tags (CLOUD bis CLOUD_F) zulassen.
function TransferPathSupported(const Path: string; Attr: Cardinal): Boolean;
var Data: TWin32FindData; H: THandle;
begin
  Result := False;
  if Attr = INVALID_FILE_ATTRIBUTES then Exit;
  if (Attr and FILE_ATTRIBUTE_REPARSE_POINT) = 0 then Exit(True);
  H := FindFirstFile(PChar(ExcludeTrailingPathDelimiter(Path)), Data);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    Result := (Data.dwReserved0 and Cardinal($FFFF0FFF)) = Cardinal($9000001A);
  finally
    Winapi.Windows.FindClose(H);
  end;
end;

// Eine Quelle und ein Ziel duerfen auch ueber alternative Pfade nicht
// auf denselben Ordner bzw. ineinander verschachtelte Ordner zeigen.
function FreePDFGetFinalPathNameByHandle(FileHandle: THandle; FilePath: PWideChar;
  FilePathSize, Flags: DWORD): DWORD; stdcall;
  external 'kernel32.dll' name 'GetFinalPathNameByHandleW';

function TransferFinalPath(const Path: string): string;
var H: THandle; N: DWORD;
begin
  Result := '';
  H := CreateFile(PChar(Path), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or
    FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    SetLength(Result, 32768);
    N := FreePDFGetFinalPathNameByHandle(H, PWideChar(Result), Length(Result), 0);
    if (N = 0) or (N >= DWORD(Length(Result))) then Result := ''
    else SetLength(Result, N);
  finally
    CloseHandle(H);
  end;
end;

function TransferPathsOverlap(const Source, Target: string; IsDirectory: Boolean;
  TargetAttr: DWORD; ResolveAliases: Boolean): Boolean;
var A, B, Parent: string;
  function Overlap(const X, Y: string): Boolean;
  var L, R: string;
  begin
    L := IncludeTrailingPathDelimiter(X);
    R := IncludeTrailingPathDelimiter(Y);
    Result := SameText(L, R) or (IsDirectory and
      (SameText(Copy(R, 1, Length(L)), L) or
       SameText(Copy(L, 1, Length(R)), R)));
  end;
begin
  Result := Overlap(ExpandFileName(Source), ExpandFileName(Target));
  if Result or not ResolveAliases or
     (not IsDirectory and (TargetAttr = INVALID_FILE_ATTRIBUTES)) then Exit;
  A := TransferFinalPath(Source);
  if A = '' then Exit;
  if TargetAttr <> INVALID_FILE_ATTRIBUTES then B := TransferFinalPath(Target)
  else
  begin
    Parent := TransferFinalPath(ExtractFileDir(Target));
    if Parent <> '' then B := IncludeTrailingPathDelimiter(Parent) + ExtractFileName(Target);
  end;
  if B <> '' then Result := Overlap(A, B);
end;

// Vorhandene Zieldateien erst nach erfolgreicher Kopie ersetzen.
function CopyReplacingSafely(const ASource, ADest: string): Integer;
var
  TempName: string;
  ID: TGUID;
  Attr, CleanAttr, TempAttr: DWORD;
  OK, ChangedAttr, Committed, OwnTemp: Boolean;
  function Stopped: Boolean;
  begin
    Result := False;
    if ActiveProgress <> nil then
      Result := InterlockedCompareExchange(ActiveProgress.StopFlag, 0, 0) <> 0;
  end;
begin
  if Stopped then Exit(ERROR_CANCELLED);
  if CreateGUID(ID) <> 0 then Exit(ERROR_GEN_FAILURE);
  TempName := IncludeTrailingPathDelimiter(ExtractFilePath(ADest)) +
    '.FreePDF64-' + GUIDToString(ID) + '.tmp';
  Committed := False;
  OwnTemp := False;
  try
    if ActiveProgress <> nil then
      OK := CopyFileEx(PChar(ASource), PChar(TempName), @TransferCallback,
        ActiveProgress, nil, COPY_FILE_FAIL_IF_EXISTS)
    else
      OK := CopyFile(PChar(ASource), PChar(TempName), True);
    if not OK then
    begin
      Result := GetLastError;
      OwnTemp := (Result <> ERROR_FILE_EXISTS) and (Result <> ERROR_ALREADY_EXISTS);
      Exit;
    end;
    OwnTemp := True;
    if Stopped then Exit(ERROR_CANCELLED);
    Attr := GetFileAttributes(PChar(ADest));
    if Attr <> INVALID_FILE_ATTRIBUTES then
      if ((Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0) or
        not TransferPathSupported(ADest, Attr) then Exit(ERROR_NOT_SUPPORTED);
    // Kein COPY_ALLOWED: die temporaere Datei liegt im selben Verzeichnis.
    if MoveFileEx(PChar(TempName), PChar(ADest), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    begin
      Committed := True;
      Exit(0);
    end;
    Result := GetLastError;
    if (Result <> ERROR_ACCESS_DENIED) or Stopped then Exit;
    Attr := GetFileAttributes(PChar(ADest));
    if Attr = INVALID_FILE_ATTRIBUTES then Exit;
    if ((Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0) or
      not TransferPathSupported(ADest, Attr) then Exit;
    if (Attr and (FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_HIDDEN)) = 0 then Exit;
    CleanAttr := Attr and (FILE_ATTRIBUTE_ARCHIVE or FILE_ATTRIBUTE_SYSTEM or
      FILE_ATTRIBUTE_TEMPORARY or FILE_ATTRIBUTE_OFFLINE or FILE_ATTRIBUTE_NOT_CONTENT_INDEXED);
    if CleanAttr = 0 then CleanAttr := FILE_ATTRIBUTE_NORMAL;
    ChangedAttr := SetFileAttributes(PChar(ADest), CleanAttr);
    if not ChangedAttr then Exit(GetLastError);
    try
      if Stopped then Exit(ERROR_CANCELLED);
      if not MoveFileEx(PChar(TempName), PChar(ADest),
        MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then Exit(GetLastError);
      Committed := True;
      Result := 0;
    finally
      if not Committed then
        SetFileAttributes(PChar(ADest), (CleanAttr and not FILE_ATTRIBUTE_NORMAL) or
          (Attr and (FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_HIDDEN)));
    end;
  finally
    if OwnTemp and not Committed then
    begin
      TempAttr := GetFileAttributes(PChar(TempName));
      if TempAttr <> INVALID_FILE_ATTRIBUTES then
      begin
        if (TempAttr and FILE_ATTRIBUTE_READONLY) <> 0 then
          SetFileAttributes(PChar(TempName), FILE_ATTRIBUTE_NORMAL);
        Winapi.Windows.DeleteFile(PChar(TempName));
      end;
    end;
  end;
end;

function TransferSearchItem(const ASource, ADest: string;
  AMove, AReplace, TopLevel: Boolean): Integer;
var
  Attr, Flags, DestAttr, CleanAttr: DWORD;
  ErrorCode: Integer;
  OK: BOOL;
  function ExecuteFileTransfer: Integer;
  begin
    if AMove then
    begin
      if AReplace then Flags := MOVEFILE_REPLACE_EXISTING
      else Flags := MOVEFILE_COPY_ALLOWED;
      if ActiveProgress <> nil then
        OK := MoveFileWithProgress(PChar(ASource), PChar(ADest), @TransferCallback, ActiveProgress, Flags)
      else OK := Winapi.Windows.MoveFileEx(PChar(ASource), PChar(ADest), Flags);
    end
    else
      if ActiveProgress <> nil then
    begin
      Flags := 0;
      if not AReplace then Flags := COPY_FILE_FAIL_IF_EXISTS;
      OK := CopyFileEx(PChar(ASource), PChar(ADest), @TransferCallback, ActiveProgress, nil, Flags);
    end
    else OK := CopyFile(PChar(ASource), PChar(ADest), not AReplace);
    if OK then Exit(0);
    Exit(GetLastError);
  end;
begin
  Attr := Winapi.Windows.GetFileAttributes(PChar(ASource));
  if Attr = INVALID_FILE_ATTRIBUTES then Exit(GetLastError);
  // Einzelne Dateien wie bisher der Windows-API ueberlassen; beim
  // rekursiven Transfer keine unbekannten Reparse-Points verfolgen.
  if not TopLevel and not TransferPathSupported(ASource, Attr) then Exit(ERROR_NOT_SUPPORTED);
  DestAttr := Winapi.Windows.GetFileAttributes(PChar(ADest));
  if (DestAttr <> INVALID_FILE_ATTRIBUTES) and
     (((DestAttr and FILE_ATTRIBUTE_DIRECTORY) <> 0) or
      not TransferPathSupported(ADest, DestAttr)) then Exit(ERROR_NOT_SUPPORTED);
  if (Attr and FILE_ATTRIBUTE_DIRECTORY) = 0 then
  begin
    if AReplace and not AMove then
      Exit(CopyReplacingSafely(ASource, ADest));
    ErrorCode := ExecuteFileTransfer;
    // Nur bei ausdruecklicher Freigabe und Zugriff verweigert erneut versuchen.
    if AReplace and (ErrorCode = ERROR_ACCESS_DENIED) and
      not SameText(ExpandFileName(ASource), ExpandFileName(ADest)) then
    begin
      DestAttr := Winapi.Windows.GetFileAttributes(PChar(ADest));
      if (DestAttr <> INVALID_FILE_ATTRIBUTES) and
        ((DestAttr and FILE_ATTRIBUTE_DIRECTORY) = 0) and
        TransferPathSupported(ADest, DestAttr) and
        ((DestAttr and (FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_HIDDEN)) <> 0) and
        ((ActiveProgress = nil) or
          (InterlockedCompareExchange(ActiveProgress.StopFlag, 0, 0) = 0)) then
      begin
        // Nur die mit SetFileAttributes aenderbaren Attribute uebergeben.
        CleanAttr := DestAttr and (FILE_ATTRIBUTE_ARCHIVE or FILE_ATTRIBUTE_SYSTEM or
          FILE_ATTRIBUTE_TEMPORARY or FILE_ATTRIBUTE_OFFLINE or FILE_ATTRIBUTE_NOT_CONTENT_INDEXED);
        if CleanAttr = 0 then CleanAttr := FILE_ATTRIBUTE_NORMAL;
        if Winapi.Windows.SetFileAttributes(PChar(ADest), CleanAttr) then
        begin
          try
            ErrorCode := ExecuteFileTransfer;
          finally
            if ErrorCode <> 0 then
              Winapi.Windows.SetFileAttributes(PChar(ADest),
                (CleanAttr and not FILE_ATTRIBUTE_NORMAL) or
                (DestAttr and (FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_HIDDEN)));
          end;
        end
        else ErrorCode := GetLastError;
      end;
    end;
    // Volumenuebergreifend erst sicher kopieren, dann Quelle entfernen.
    if AMove and AReplace and (ErrorCode = ERROR_NOT_SAME_DEVICE) then
    begin
      ErrorCode := CopyReplacingSafely(ASource, ADest);
      if ErrorCode <> 0 then Exit(ErrorCode);
      if not Winapi.Windows.DeleteFile(PChar(ASource)) then Exit(GetLastError);
      Exit(0);
    end;
    Exit(ErrorCode);
  end;
  Result := ERROR_NOT_SUPPORTED;
end;

function SearchTransferConflict(AOwner: TForm; const ASource, APath: string;
  ACanReplace: Boolean): Integer;
var
  D: TForm;
  PPI: Integer;
  function S(V: Integer): Integer;
  begin Result := MulDiv(V, PPI, 96); end;
  procedure AddFile(const Heading, Path: string; Y: Integer);
  var G: TGroupBox; E: TEdit; L: TLabel; R: TSearchRec; Info: string;
  begin
    G := TGroupBox.Create(D); G.Parent := D; G.Caption := Heading;
    G.SetBounds(S(12), S(Y), S(456), S(88));
    E := TEdit.Create(D); E.Parent := G; E.ReadOnly := True;
    E.SetBounds(S(12), S(23), S(432), S(25)); E.Text := Path;
    E.Hint := Path; E.ShowHint := True;
    Info := 'Dateiinformationen nicht verfügbar';
    if FindFirst(Path, faAnyFile, R) = 0 then
    try
      if (R.Attr and faDirectory) <> 0 then Info := 'Verzeichnis'
      else Info := FormatFloat('#,##0', R.Size) + ' Bytes';
      Info := Info + '  |  ' + DateTimeToStr(R.TimeStamp);
    finally System.SysUtils.FindClose(R); end;
    L := TLabel.Create(D); L.Parent := G; L.Left := S(12); L.Top := S(56);
    L.Caption := Info;
  end;
  procedure Btn(const Caption: string; X,Y,Code: Integer; Enabled: Boolean = True);
  var B: TButton;
  begin
    B := TButton.Create(D); B.Parent := D; B.Caption := Caption;
    B.SetBounds(S(20+X*148), S(Y), S(144), S(28));
    B.WordWrap := True;
    if Code = mrRetry then
    begin
      B.Hint := 'Eintrag automatisch umbenennen';
      B.ShowHint := True;
    end;
    if (Code in [mrYes, mrYesToAll]) and DirectoryExists(ASource) and DirectoryExists(APath) then
    begin
      B.Hint := 'Verzeichnisse zusammenführen; nur im Ziel vorhandene Dateien bleiben erhalten.';
      B.ShowHint := True;
    end;
    B.ModalResult := Code; B.Enabled := Enabled;
    B.Cancel := Code = mrCancel;
    if ((Code = mrYes) and ACanReplace) or
       ((Code = mrIgnore) and not ACanReplace) then
    begin B.Default := True; D.ActiveControl := B; end;
  end;
begin
  D := TForm.CreateNew(AOwner);
  try
    if DirectoryExists(ASource) and DirectoryExists(APath) then
      D.Caption := 'FreePDF64 – Verzeichnis bereits vorhanden'
    else D.Caption := 'FreePDF64 – Datei bereits vorhanden';
    D.BorderStyle := bsDialog; D.Position := poOwnerFormCenter;
    D.PopupMode := pmExplicit; D.PopupParent := AOwner;
    D.Scaled := True; D.HandleNeeded; PPI := D.CurrentPPI;
    if PPI <= 0 then PPI := 96;
    // Gleiche Schrift wie im Kopieren-/Bewegen-Bestätigungsdialog.
    if Assigned(FreePDF64_Form) then
    begin
      D.Font.Assign(FreePDF64_Form.LMDShellList1.Font);
      if FreePDF64_Form.LMDShellList1.CurrentPPI > 0 then
        D.Font.Height := MulDiv(FreePDF64_Form.LMDShellList1.Font.Height,
          PPI, FreePDF64_Form.LMDShellList1.CurrentPPI);
    end
    else if Assigned(AOwner) then
    begin
      D.Font.Assign(AOwner.Font);
      if AOwner.CurrentPPI > 0 then
        D.Font.Height := MulDiv(AOwner.Font.Height, PPI, AOwner.CurrentPPI);
    end;
    D.ClientWidth := S(480); D.ClientHeight := S(274);
    AddFile('Quelle', ASource, 10);
    AddFile('Vorhandenes Ziel', APath, 105);
    Btn('Überschreiben',0,204,mrYes,ACanReplace);
    Btn('Alle überschreiben',1,204,mrYesToAll,ACanReplace);
    Btn('Umbenennen',2,204,mrRetry);
    Btn('Überspringen',0,236,mrIgnore);
    Btn('Alle überspringen',1,236,mrAll);
    Btn('Abbruch',2,236,mrCancel);
    Result := D.ShowModal;
  finally D.Free; end;
end;

function SearchTransferError(AOwner: TForm; const APath, ADest, AAction: string;
  AError: Integer): Integer;
var
  D: TTaskDialog;
  B: TTaskDialogButtonItem;
begin
  D := TTaskDialog.Create(AOwner);
  try
    D.Caption := 'FreePDF64';
    D.Title := 'Fehler beim ' + AAction;
    if (AError = ERROR_CANCELLED) or (AError = $75) then
      D.Text := 'Quelle: ' + APath + sLineBreak + 'Ziel: ' + ADest + sLineBreak + sLineBreak +
        'Windows hat den Vorgang nicht abgeschlossen.'
    else
      D.Text := 'Quelle: ' + APath + sLineBreak + 'Ziel: ' + ADest + sLineBreak + sLineBreak +
        'Fehlerursache: ' + SysErrorMessage(AError) + sLineBreak +
        Format('Fehlercode: 0x%.8x', [AError]);
    D.MainIcon := tdiWarning;
    D.CommonButtons := [tcbCancel];
    D.Flags := [tfAllowDialogCancellation, tfPositionRelativeToWindow];
    B := D.Buttons.Add as TTaskDialogButtonItem;
    B.Caption := 'Wiederholen';
    B.ModalResult := mrRetry;
    B := D.Buttons.Add as TTaskDialogButtonItem;
    B.Caption := 'Überspringen';
    B.ModalResult := mrIgnore;
    B := D.Buttons.Add as TTaskDialogButtonItem;
    B.Caption := 'Alle Fehler überspringen';
    B.ModalResult := mrAll;
    Result := mrCancel;
    if D.Execute(AOwner.Handle) then
      Result := D.ModalResult;
  finally
    D.Free;
  end;
end;

type TTransferItemResult = (tirDone, tirConflict, tirFailed, tirCancelled);

procedure TransferOne(AOwner: TForm; const S, Dest, ActionName: string;
  AMove, AutoRename: Boolean; var SkipAll, SkipConflicts, ReplaceAll, Cancelled: Boolean;
  var DoneCount, ConflictCount, FailedCount: Integer; out Moved: Boolean;
  const Touched: TStrings; HasChanges: PBoolean;
  const PrepareEntry: TTransferPrepareEntry; const ListChildren: TTransferListChildren);
var
  Progress: TTransferProgress;
  ItemResult: TTransferItemResult;

  function Stopped: Boolean;
  begin
    Result := (Progress <> nil) and
      (InterlockedCompareExchange(Progress.StopFlag, 0, 0) <> 0);
  end;

  procedure MarkChanged;
  begin
    if Assigned(HasChanges) then HasChanges^ := True;
  end;

  function AskConflict(Src, Dst: string; CanReplace: Boolean): Integer;
  var Choice: Integer; DialogProc: TThreadProcedure;
  begin
    if AutoRename then Exit(mrRetry);
    if SkipConflicts then Exit(mrIgnore);
    if ReplaceAll and CanReplace then Exit(mrYes);
    if Progress <> nil then
    begin
      DialogProc := procedure
        begin Choice := SearchTransferConflict(Progress, Src, Dst, CanReplace); end;
      TThread.Synchronize(Progress.Worker, DialogProc);
    end
    else Choice := SearchTransferConflict(AOwner, Src, Dst, CanReplace);
    Result := Choice;
  end;

  function AskError(Src, Dst: string; ErrorCode: Integer): Integer;
  var Choice: Integer; Action: string; DialogProc: TThreadProcedure;
  begin
    if SkipAll then Exit(mrIgnore);
    Action := ActionName;
    if Progress <> nil then
    begin
      DialogProc := procedure
        begin Choice := SearchTransferError(Progress, Src, Dst, Action, ErrorCode); end;
      TThread.Synchronize(Progress.Worker, DialogProc);
    end
    else Choice := SearchTransferError(AOwner, Src, Dst, Action, ErrorCode);
    Result := Choice;
  end;

  function ProcessItem(const Src, InitialTarget: string; TopLevel: Boolean): TTransferItemResult;
  var
    Target, Base, Ext: string;
    SourceAttr, TargetAttr: DWORD;
    N, Choice, ErrorCode: Integer;
    ReplaceOne, CanReplace, IsDir, FastMoved, Prepared: Boolean;

    function DoDirectory(out Outcome: TTransferItemResult): Integer;
    var R: TSearchRec; Code: Integer; Names: TStringList; Name: string;
      ChildResult: TTransferItemResult;
    begin
      Outcome := tirDone;
      FastMoved := False;
      if Stopped then Exit(ERROR_CANCELLED);
      // Ein vorhandener Ordner wird niemals geloescht: nur zusammenfuehren.
      if TargetAttr <> INVALID_FILE_ATTRIBUTES then
      begin
        if not ReplaceOne or ((TargetAttr and FILE_ATTRIBUTE_DIRECTORY) = 0) or
           not TransferPathSupported(Target, TargetAttr) then Exit(ERROR_ALREADY_EXISTS);
      end
      else
      begin
        if AMove then
        begin
          if MoveFileEx(PChar(Src), PChar(Target), 0) then
          begin FastMoved := True; MarkChanged; Exit(0); end;
          Result := GetLastError;
          if Result <> ERROR_NOT_SAME_DEVICE then Exit;
        end;
        if not CreateDirectory(PChar(Target), nil) then Exit(GetLastError);
        MarkChanged;
      end;
      // Namen vor dem Verschieben erfassen; die Enumeration soll nicht durch
      // das Entfernen gerade verschobener Eintraege beeinflusst werden.
      Names := TStringList.Create;
      try
        if Assigned(ListChildren) then
          ListChildren(Src, Names)
        else
        begin
          Code := FindFirst(IncludeTrailingPathDelimiter(Src) + '*', faAnyFile, R);
          if Code = 0 then
          try
            repeat
              if Stopped then Exit(ERROR_CANCELLED);
              if (R.Name <> '.') and (R.Name <> '..') then Names.Add(R.Name);
              Code := FindNext(R);
            until Code <> 0;
          finally System.SysUtils.FindClose(R); end;
          if (Code <> ERROR_NO_MORE_FILES) and (Code <> ERROR_FILE_NOT_FOUND) then Exit(Code);
        end;
        for Name in Names do
        begin
          if Stopped then Exit(ERROR_CANCELLED);
          ChildResult := ProcessItem(IncludeTrailingPathDelimiter(Src) + Name,
            IncludeTrailingPathDelimiter(Target) + Name, False);
          if Ord(ChildResult) > Ord(Outcome) then Outcome := ChildResult;
          if ChildResult = tirCancelled then Exit(0);
        end;
      finally Names.Free; end;
      // Bei einem Teilresultat verbleiben die nicht uebertragenen Quellen.
      if AMove and (Outcome = tirDone) then
      begin
        if Stopped then Exit(ERROR_CANCELLED);
        if not RemoveDirectory(PChar(Src)) then Exit(GetLastError);
      end;
      Result := 0;
    end;

  begin
    Target := InitialTarget;
    Prepared := False;
    repeat
      if Stopped then Exit(tirCancelled);
      ReplaceOne := False;
      TargetAttr := GetFileAttributes(PChar(Target));
      if SkipConflicts and not AutoRename and (TargetAttr <> INVALID_FILE_ATTRIBUTES) then
        Exit(tirConflict);
      // ZIP-Datei erst jetzt bereitstellen; bei Wiederholung bleibt sie verfügbar.
      if Assigned(PrepareEntry) and not Prepared then
      begin
        if Assigned(Progress) then Progress.SetCurrent('ZIP: ' + ExtractFileName(Src), True);
        PrepareEntry(Src);
        Prepared := True;
        if Stopped then Exit(tirCancelled);
      end;
      SourceAttr := GetFileAttributes(PChar(Src));
      if SourceAttr = INVALID_FILE_ATTRIBUTES then ErrorCode := GetLastError
      else if (not TopLevel or ((SourceAttr and FILE_ATTRIBUTE_DIRECTORY) <> 0)) and
        not TransferPathSupported(Src, SourceAttr) then ErrorCode := ERROR_NOT_SUPPORTED
      else
      begin
        IsDir := (SourceAttr and FILE_ATTRIBUTE_DIRECTORY) <> 0;
        if TargetAttr <> INVALID_FILE_ATTRIBUTES then
        begin
          CanReplace := ((TargetAttr and FILE_ATTRIBUTE_DIRECTORY) =
            (SourceAttr and FILE_ATTRIBUTE_DIRECTORY)) and
            TransferPathSupported(Target, TargetAttr) and
            not TransferPathsOverlap(Src, Target, IsDir, TargetAttr, TopLevel);
          Choice := AskConflict(Src, Target, CanReplace);
          case Choice of
            mrAll, mrIgnore:
              begin
                if Choice = mrAll then SkipConflicts := True;
                Exit(tirConflict);
              end;
            mrYes, mrYesToAll:
              begin
                if not CanReplace then Exit(tirConflict);
                ReplaceOne := True;
                if Choice = mrYesToAll then ReplaceAll := True;
              end;
            mrRetry:
              begin
                Ext := ExtractFileExt(Target);
                if IsDir then Ext := '';
                Base := Copy(Target, 1, Length(Target) - Length(Ext));
                N := 2;
                repeat
                  Target := Format('%s (%d)%s', [Base, N, Ext]);
                  Inc(N);
                  TargetAttr := GetFileAttributes(PChar(Target));
                  if Stopped then Exit(tirCancelled);
                until TargetAttr = INVALID_FILE_ATTRIBUTES;
              end;
          else Exit(tirCancelled);
          end;
        end;
        if Stopped then Exit(tirCancelled);
        if TransferPathsOverlap(Src, Target, IsDir, TargetAttr, TopLevel) then
          ErrorCode := ERROR_ACCESS_DENIED
        else
        begin
          // Nach dem Dialog koennen Cloud-Client oder Explorer das Ziel
          // geaendert haben. Nicht freigegebene Konflikte bleiben geschuetzt.
          if ReplaceOne then TargetAttr := GetFileAttributes(PChar(Target));
          if (TargetAttr <> INVALID_FILE_ATTRIBUTES) and
             (not ReplaceOne or not TransferPathSupported(Target, TargetAttr) or
              ((TargetAttr and FILE_ATTRIBUTE_DIRECTORY) <>
               (SourceAttr and FILE_ATTRIBUTE_DIRECTORY))) then
            ErrorCode := ERROR_ALREADY_EXISTS
          else
          begin
            if TopLevel and Assigned(Touched) then Touched.Add(Target);
            if Progress <> nil then Progress.SetCurrent(Src, IsDir);
            if IsDir then
            begin
              ErrorCode := DoDirectory(Result);
              if ErrorCode = 0 then
              begin
                if (Result = tirDone) and Assigned(Progress) then
                  Progress.NoteFolderSuccess(Src, FastMoved);
                Exit;
              end;
            end
            else
            begin
              ErrorCode := TransferSearchItem(Src, Target, AMove, ReplaceOne, TopLevel);
              if ErrorCode = 0 then
              begin
                MarkChanged;
                if Assigned(Progress) then Progress.NoteFileSuccess(Target);
                Exit(tirDone);
              end;
              if Assigned(Progress) then Progress.ResetFileProgress;
            end;
          end;
        end;
      end;
      if Stopped then Exit(tirCancelled);
      Choice := AskError(Src, Target, ErrorCode);
      if Choice = mrRetry then Continue;
      if Choice = mrAll then SkipAll := True;
      if Choice in [mrIgnore, mrAll] then Exit(tirFailed);
      Exit(tirCancelled);
    until False;
  end;

begin
  Progress := ActiveProgress;
  Moved := False;
  ItemResult := ProcessItem(S, Dest + ExtractFileName(S), True);
  case ItemResult of
    tirDone:
      begin
        Inc(DoneCount);
        Moved := AMove and (GetFileAttributes(PChar(S)) = INVALID_FILE_ATTRIBUTES) and
          (GetLastError in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND]);
      end;
    tirConflict: Inc(ConflictCount);
    tirFailed: Inc(FailedCount);
    tirCancelled: Cancelled := True;
  end;
end;

procedure BuildProgressControls(D: TTransferProgress; AOwner: TForm; const Action: string;
  PPI: Integer);
var B: TButton;
  function S(V: Integer): Integer;
  begin Result := MulDiv(V, PPI, 96); end;
begin
  D.Caption := Action;
  D.BorderStyle := bsDialog;
  D.Position := poOwnerFormCenter;
  D.PopupMode := pmExplicit;
  D.PopupParent := AOwner;
  D.HandleNeeded;
  if Assigned(FreePDF64_Form) then
  begin
    D.Font.Assign(FreePDF64_Form.LMDShellList1.Font);
    if FreePDF64_Form.LMDShellList1.CurrentPPI > 0 then
      D.Font.Height := MulDiv(D.Font.Height, D.CurrentPPI, FreePDF64_Form.LMDShellList1.CurrentPPI);
  end
  else if Assigned(AOwner) then
  begin
    D.Font.Assign(AOwner.Font);
    if AOwner.CurrentPPI > 0 then
      D.Font.Height := MulDiv(D.Font.Height, D.CurrentPPI, AOwner.CurrentPPI);
  end;
  D.ClientWidth := S(520);
  D.ClientHeight := S(194);

  D.Info := TLabel.Create(D);
  D.Info.Parent := D;
  D.Info.AutoSize := False;
  D.Info.SetBounds(S(16), S(14), S(488), S(22));
  D.Info.Caption := 'Vorbereitung ...';

  D.Bar := TProgressBar.Create(D);
  D.Bar.Parent := D;
  D.Bar.SetBounds(S(16), S(39), S(488), S(18));
  D.Bar.Min := 0;
  D.Bar.Max := 1000;
  D.Bar.Position := 0;

  D.TotalInfo := TLabel.Create(D);
  D.TotalInfo.Parent := D;
  D.TotalInfo.AutoSize := False;
  D.TotalInfo.SetBounds(S(16), S(68), S(488), S(20));
  D.TotalInfo.Caption := 'Gesamtfortschritt';

  D.TotalBar := TProgressBar.Create(D);
  D.TotalBar.Parent := D;
  D.TotalBar.SetBounds(S(16), S(91), S(488), S(18));
  D.TotalBar.Min := 0;
  D.TotalBar.Max := 1000;
  D.TotalBar.Position := 0;

  if not D.ArchiveMode then
  begin
    D.ByteInfo := TLabel.Create(D);
    D.ByteInfo.Parent := D;
    D.ByteInfo.AutoSize := False;
    D.ByteInfo.SetBounds(S(16), S(116), S(488), S(22));
    D.ByteInfo.Caption := 'Daten: 0 Bytes';
  end;

  B := TButton.Create(D);
  D.StopButton := B;
  B.Parent := D;
  B.Caption := 'Abbruch';
  B.SetBounds(S(360), S(145), S(144), S(30));
  B.Cancel := True;
  B.OnClick := D.StopClick;
  D.OnCloseQuery := D.CheckClose;
  D.Timer := TTimer.Create(D);
  D.Timer.Interval := 120;
  D.Timer.OnTimer := D.Tick;
end;


procedure TransferBatch(AOwner: TForm; Paths: TStrings; const Dest, ActionName: string;
  AMove, AutoRename: Boolean; out MovedItems: TArray<Boolean>;
  out DoneCount, ConflictCount, FailedCount: Integer; out Cancelled: Boolean;
  const Prepare: TTransferPrepare; const Finish: TProc; const FinishUI: TTransferFinishUI;
  HasChanges: PBoolean; Totals: TTransferTotals;
  const PrepareEntry: TTransferPrepareEntry; const ListChildren: TTransferListChildren);
var
  D: TTransferProgress;
  PPI: Integer;
  DC, CC, FC: Integer;
  C: Boolean;
  Results: TArray<Boolean>;
  Destination, Action, Failure: string;
  Snapshot, Touched: TStringList;
begin
  DC := 0; CC := 0; FC := 0; C := False;
  if Assigned(HasChanges) then HasChanges^ := False;
  Destination := Dest; Action := ActionName;
  SetLength(Results, Paths.Count);
  D := TTransferProgress.CreateNew(AOwner);
  Snapshot := nil;
  Touched := nil;

  Inc(TransferUIDepth);
  try
    Snapshot := TStringList.Create;
    Snapshot.Assign(Paths);
    if Assigned(FinishUI) then
    begin
      Touched := TStringList.Create;
      Touched.Sorted := True;
      Touched.CaseSensitive := False;
      Touched.Duplicates := dupIgnore;
    end;
    D.Totals := Totals;
    D.CountsExact := True;
    D.HandleNeeded; PPI := D.CurrentPPI; if PPI <= 0 then PPI := 96;
    BuildProgressControls(D, AOwner, ActionName, PPI);
    if Assigned(FinishUI) then
      D.CompleteUI := procedure
        begin
          if (DC = 0) and (CC = 0) and (FC = 0) and not C then Exit;
          try
            FinishUI(Touched);
          except
            on E: Exception do
            begin
              if Failure <> '' then Failure := Failure + sLineBreak;
              Failure := Failure + 'Zielansicht: ' + E.Message;
            end;
          end;
        end;
    D.Worker := TThread.CreateAnonymousThread(procedure
      var I, BeforeDone: Integer; SA, SC, RA, M: Boolean; Source: string;
      begin
        ActiveProgress := D;
        SA := False; SC := False; RA := False;
        try
          try
            for I := 0 to Snapshot.Count - 1 do
            begin
              if InterlockedCompareExchange(D.StopFlag, 0, 0) <> 0 then begin C := True; Break; end;
              D.SetCurrent(Snapshot[I], False);
              Source := Snapshot[I];
              if Assigned(Prepare) then
              begin
                D.SetCurrent('ZIP: ' + ExtractFileName(Source), True);
                try
                  Source := Prepare(Source);
                except
                  on E: EAbort do begin C := True; Break; end;
                end;
                if TransferPreparationCancelled then begin C := True; Break; end;
                D.SetCurrent(Source, False);
              end;
              BeforeDone := DC;
              TransferOne(D, Source, Destination, Action, AMove, AutoRename,
                SA, SC, RA, C, DC, CC, FC, M, Touched, HasChanges,
                PrepareEntry, ListChildren);
              if AMove then Results[I] := M
              else Results[I] := DC > BeforeDone;
              if C then Break;
            end;
          except
            on E: EAbort do C := True;
            on E: Exception do begin Failure := E.Message; C := True; end;
          end;
        finally
          // Der Abschluss gehoert zum Worker, nicht zum VCL-Hauptthread.
          // Auch nach Abbruch/Fehler bleibt der Dialog bis zur Bereinigung aktiv.
          try
            if Assigned(Finish) then
            begin
              InterlockedExchange(D.CleanupFlag, 1);
              try
                Finish();
              except
                on E: Exception do
                begin
                  if Failure <> '' then Failure := Failure + sLineBreak;
                  Failure := Failure + E.Message;
                  C := True;
                end;
              end;
            end;
          finally
            ActiveProgress := nil;
            InterlockedExchange(D.FinishedFlag, 1);
          end;
        end;
      end);
    D.Worker.FreeOnTerminate := False;
    try
      if Assigned(FreePDF64_Form) then
      begin
        if FreePDF64_Form.LMDShellList1.HandleAllocated then
          D.ShellWnd1 := FreePDF64_Form.LMDShellList1.Handle;
        if FreePDF64_Form.LMDShellList2.HandleAllocated then
          D.ShellWnd2 := FreePDF64_Form.LMDShellList2.Handle;
      end;
      D.PreviousOnMessage := Application.OnMessage;
      Application.OnMessage := D.ObserveMessage;
      try
        D.Worker.Start;
        D.ShowModal;
        D.CollectShellMessages;
      finally
        Application.OnMessage := D.PreviousOnMessage;
      end;
    finally
      InterlockedExchange(D.StopFlag, 1);
      D.Worker.WaitFor;
      D.Worker.Free;
    end;
    MovedItems := Results; DoneCount := DC; ConflictCount := CC; FailedCount := FC; Cancelled := C;
    if Failure <> '' then MessageDlg(Failure, mtError, [mbOK], 0);
  finally
    if D.Timer <> nil then D.Timer.Enabled := False;
    Snapshot.Free;
    Touched.Free;

    D.Free;

    Dec(TransferUIDepth);
    if not TransferUIActive and Assigned(FreePDF64_Form) then
      PostMessage(FreePDF64_Form.Handle, WM_APP + 175, 0, 0);

  end;
end;

procedure ReportArchiveProgress(const Name: string; Index, Total: Integer);
var D: TTransferProgress;
begin
  D := ActiveProgress;
  if (D = nil) or not D.ArchiveMode then Exit;
  if TransferPreparationCancelled then Abort;
  System.TMonitor.Enter(D);
  try
    if (Name <> '') and SameText(Name, D.CurrentFile) and (Index > D.ItemIndex) then
      D.ItemPercent := 100
    else
      D.ItemPercent := 0;
    D.CurrentFile := Name;
    D.Total := Total;
    D.ItemIndex := Index;
    D.DirectoryMode := False;
  finally System.TMonitor.Exit(D); end;
end;

procedure ReportArchiveFileProgress(const Name: string; BytesRead, FileSize: Int64);
var D: TTransferProgress; P: Integer;
begin
  D := ActiveProgress;
  if (D = nil) or not D.ArchiveMode then Exit;
  if TransferPreparationCancelled then Abort;
  if FileSize > 0 then P := EnsureRange(Trunc(BytesRead * 100.0 / FileSize), 0, 100)
  else P := 100;
  System.TMonitor.Enter(D);
  try
    if SameText(Name, D.CurrentFile) then D.ItemPercent := P;
  finally System.TMonitor.Exit(D); end;
end;

// Entpackfortschritt nur im Einzelbalken zeigen. Die Gesamtbytes werden
// weiterhin erst beim tatsächlichen Kopieren gezählt, nicht doppelt.
procedure ReportZipTransferPreparation(BytesRead, FileSize: Int64);
var D: TTransferProgress; P: Integer;
begin
  if TransferPreparationCancelled then Abort;
  D := ActiveProgress;
  if (D = nil) or D.ArchiveMode then Exit;
  if FileSize > 0 then P := EnsureRange(Trunc(BytesRead * 100.0 / FileSize), 0, 100)
  else P := 100;
  System.TMonitor.Enter(D);
  try
    D.DirectoryMode := False;
    D.ItemPercent := P;
  finally System.TMonitor.Exit(D); end;
end;


// Netzwerkloeschung: exakte Dateisystempfade, kein Vorab-Durchlauf und
// keine Shell-/VCL-Objekte im Worker. Reparse-Verzeichnisse nicht verfolgen.
// Bei einem Fehler anhalten; bereits entfernte Eintraege bleiben entfernt.
function NetworkDeleteExtendedPath(const P: string): string;
begin
  if Copy(P, 1, 4) = '\\?\' then Exit(P);
  if Copy(P, 1, 2) = '\\' then Exit('\\?\UNC\' + Copy(P, 3, MaxInt));
  Result := '\\?\' + P;
end;

procedure CheckNetworkDeleteStop(D: TTransferProgress);
begin
  if InterlockedCompareExchange(D.StopFlag, 0, 0) <> 0 then Abort;
end;

procedure NetworkDeleteError(const P: string; Code: DWORD);
begin
  raise Exception.CreateFmt('Löschen fehlgeschlagen: %s%s%s (Windows-Fehler %d)',
    [P, sLineBreak, SysErrorMessage(Code), Code]);
end;

type
  TNetworkDeleteChild = record
    Name: string;
    Attributes: DWORD;
  end;

procedure DeleteNetworkEntry(D: TTransferProgress; const P: string; Attr: DWORD; Depth: Integer);
var
  DirHandle, FindHandle: THandle;
  Data: TWin32FindData;
  FileInfo: TByHandleFileInformation;
  Code: DWORD;
  E, Name: string;
  Children: TList<TNetworkDeleteChild>;
  Child: TNetworkDeleteChild;
begin
  CheckNetworkDeleteStop(D);
  E := NetworkDeleteExtendedPath(P);
  D.SetCurrent(P, (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0);
  if (Attr and FILE_ATTRIBUTE_DIRECTORY) = 0 then
  begin
    if not Winapi.Windows.DeleteFile(PChar(E)) then NetworkDeleteError(P, GetLastError);
    System.TMonitor.Enter(D);
    try Inc(D.CompletedFiles); finally System.TMonitor.Exit(D); end;
    Exit;
  end;

  if Depth > 256 then
    raise Exception.Create('Zu tief verschachteltes Verzeichnis: ' + P);
  if (Attr and FILE_ATTRIBUTE_REPARSE_POINT) = 0 then
  begin
    // Nur ein echtes Verzeichnis durchlaufen. Handle ohne FILE_SHARE_DELETE
    // verhindert dessen Austausch/Umbenennung waehrend des Durchlaufs.
    DirHandle := Winapi.Windows.CreateFile(PChar(E), FILE_READ_ATTRIBUTES,
      FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING,
      FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OPEN_REPARSE_POINT, 0);
    if DirHandle = INVALID_HANDLE_VALUE then NetworkDeleteError(P, GetLastError);
    try
      if not GetFileInformationByHandle(DirHandle, FileInfo) then
        NetworkDeleteError(P, GetLastError);
      if (FileInfo.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) = 0 then
        NetworkDeleteError(P, ERROR_DIRECTORY);
      if (FileInfo.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) = 0 then
      begin
        // Je Verzeichnis nur dessen direkte Eintraege lesen und den
        // Suchhandle schliessen, bevor geloescht wird. So kann die eigene
        // Loeschung die SMB-Aufzaehlung nicht durcheinanderbringen.
        // Keine rekursive Vorabzaehlung und keine Dateiinhalte lesen.
        Children := TList<TNetworkDeleteChild>.Create;
        try
          CheckNetworkDeleteStop(D);
          FindHandle := Winapi.Windows.FindFirstFile(PChar(IncludeTrailingPathDelimiter(E) + '*'), Data);
          if FindHandle = INVALID_HANDLE_VALUE then
          begin
            Code := GetLastError;
            if not (Code in [ERROR_FILE_NOT_FOUND, ERROR_NO_MORE_FILES]) then NetworkDeleteError(P, Code);
          end
          else
          try
            repeat
              CheckNetworkDeleteStop(D);
              Name := string(PChar(@Data.cFileName[0]));
              if (Name <> '.') and (Name <> '..') then
              begin
                Child.Name := Name;
                Child.Attributes := Data.dwFileAttributes;
                Children.Add(Child);
              end;
              CheckNetworkDeleteStop(D);
              if not Winapi.Windows.FindNextFile(FindHandle, Data) then
              begin
                Code := GetLastError;
                if Code <> ERROR_NO_MORE_FILES then NetworkDeleteError(P, Code);
                Break;
              end;
            until False;
          finally
            Winapi.Windows.FindClose(FindHandle);
          end;
          for Child in Children do
            DeleteNetworkEntry(D, IncludeTrailingPathDelimiter(P) + Child.Name,
              Child.Attributes, Depth + 1);
        finally
          Children.Free;
        end;
      end;
    finally
      CloseHandle(DirHandle);
    end;
  end;

  // RemoveDirectory entfernt nur das Verzeichnis bzw. den Link selbst.
  // Es wird niemals ein Reparse-Ziel rekursiv geloescht.
  CheckNetworkDeleteStop(D);
  D.SetCurrent(P, True);
  if not Winapi.Windows.RemoveDirectory(PChar(E)) then NetworkDeleteError(P, GetLastError);
  System.TMonitor.Enter(D);
  try Inc(D.CompletedFolders); finally System.TMonitor.Exit(D); end;
end;

procedure RunNetworkDeleteBatch(AOwner: TForm; Paths: TStrings;
  out Removed: TArray<Boolean>; out Cancelled: Boolean; out Failure: string);
var
  D: TTransferProgress;
  Snapshot: TStringList;
  Results: TArray<Boolean>;
  C: Boolean;
  ErrorText: string;
  PPI: Integer;
begin
  Removed := nil;
  Cancelled := False;
  Failure := '';
  C := False;
  ErrorText := '';
  SetLength(Results, Paths.Count);
  Snapshot := TStringList.Create;
  try
    Snapshot.Assign(Paths);
    D := TTransferProgress.CreateNew(AOwner);
    Inc(TransferUIDepth);
    try
      D.DeleteMode := True;
      D.Total := Snapshot.Count;
      D.HandleNeeded;
      PPI := D.CurrentPPI;
      if PPI <= 0 then PPI := 96;
      BuildProgressControls(D, AOwner, 'Netzlaufwerk – Löschen', PPI);
      D.Timer.Enabled := False;
      D.Bar.Style := pbstMarquee;
      D.Info.Caption := 'Löschvorgang wird vorbereitet ...';
      D.TotalInfo.Caption := Format('Auswahl: 0 von %d abgeschlossen', [D.Total]);
      D.ByteInfo.Caption := 'Gelöscht: 0 Dateien, 0 Verzeichnisse';
      D.Worker := TThread.CreateAnonymousThread(procedure
        var
          I: Integer;
          P: string;
          Attr: DWORD;
        begin
          try
            try
              for I := 0 to Snapshot.Count - 1 do
              begin
                CheckNetworkDeleteStop(D);
                P := ExcludeTrailingPathDelimiter(Snapshot[I]);
                D.SetCurrent(P, False);
                Attr := GetFileAttributes(PChar(NetworkDeleteExtendedPath(P)));
                if Attr = INVALID_FILE_ATTRIBUTES then NetworkDeleteError(P, GetLastError);
                DeleteNetworkEntry(D, P, Attr, 0);
                Results[I] := True;
                InterlockedIncrement(D.ItemIndex);
              end;
            except
              on E: EAbort do C := True;
              on E: Exception do ErrorText := E.Message;
            end;
          finally
            InterlockedExchange(D.FinishedFlag, 1);
          end;
        end);
      D.Worker.FreeOnTerminate := False;
      try
        if Assigned(FreePDF64_Form) then
        begin
          if FreePDF64_Form.LMDShellList1.HandleAllocated then D.ShellWnd1 := FreePDF64_Form.LMDShellList1.Handle;
          if FreePDF64_Form.LMDShellList2.HandleAllocated then D.ShellWnd2 := FreePDF64_Form.LMDShellList2.Handle;
        end;
        D.PreviousOnMessage := Application.OnMessage;
        Application.OnMessage := D.ObserveMessage;
        try
          D.Worker.Start;
          D.Timer.Enabled := True;
          D.ShowModal;
          D.CollectShellMessages;
        finally
          Application.OnMessage := D.PreviousOnMessage;
        end;
      finally
        D.Timer.Enabled := False;
        InterlockedExchange(D.StopFlag, 1);
        D.Worker.WaitFor;
        D.Worker.Free;
      end;
      Removed := Results;
      Cancelled := C;
      Failure := ErrorText;
    finally
      D.Free;
      Dec(TransferUIDepth);
    end;
  finally
    Snapshot.Free;
  end;
end;

procedure RunArchiveProgress(AOwner: TForm; const Action: string; const Work: TProc);
var D: TTransferProgress; PPI: Integer;
  Failure: string; Cancelled: Boolean;
begin
  D := TTransferProgress.CreateNew(AOwner);
  Cancelled := False;
  Inc(TransferUIDepth);
  try
    D.ArchiveMode := True;
    D.DirectoryMode := False;
    D.CurrentFile := 'Vorbereitung ...';
    D.HandleNeeded; PPI := D.CurrentPPI; if PPI <= 0 then PPI := 96;
    BuildProgressControls(D, AOwner, Action, PPI);
    D.Worker := TThread.CreateAnonymousThread(procedure
      begin
        ActiveProgress := D;
        try
          try
            Work();
          except
            on E: EAbort do Cancelled := True;
            on E: Exception do Failure := E.Message;
          end;
        finally
          ActiveProgress := nil;
          InterlockedExchange(D.FinishedFlag, 1);
        end;
      end);
    D.Worker.FreeOnTerminate := False;
    try
      if Assigned(FreePDF64_Form) then
      begin
        if FreePDF64_Form.LMDShellList1.HandleAllocated then D.ShellWnd1 := FreePDF64_Form.LMDShellList1.Handle;
        if FreePDF64_Form.LMDShellList2.HandleAllocated then D.ShellWnd2 := FreePDF64_Form.LMDShellList2.Handle;
      end;
      D.PreviousOnMessage := Application.OnMessage;
      Application.OnMessage := D.ObserveMessage;
      try
        D.Worker.Start;
        D.ShowModal;
        D.CollectShellMessages;
      finally Application.OnMessage := D.PreviousOnMessage; end;
    finally
      InterlockedExchange(D.StopFlag, 1);
      D.Worker.WaitFor;
      D.Timer.Enabled := False;
      D.Worker.Free;
    end;
    if Failure <> '' then raise Exception.Create(Failure);
    if Cancelled then Abort;
  finally
    D.Free;
    Dec(TransferUIDepth);
    if not TransferUIActive and Assigned(FreePDF64_Form) then
      PostMessage(FreePDF64_Form.Handle, WM_APP + 175, 0, 0);
  end;
end;

end.
