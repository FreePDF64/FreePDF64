unit uFreePDFFileConflict;
interface
uses Vcl.Forms, System.Classes, System.SysUtils, System.Generics.Collections, Winapi.Windows;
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
// Modellose, serielle Aufträge aus den normalen Dateifenstern.
function BackgroundTransferActive: Boolean;
// Ausschliesslich fuer Windows-Sitzungsende; normale X-/Tray-Logik bleibt unveraendert.
function TransferSessionPending: Boolean;
function TransferSessionMayEnd(AWnd: HWND): Boolean;
procedure ClearTransferSessionBlockReason(AWnd: HWND);
function BackgroundTransferStatus: string;
procedure ShowBackgroundTransfer;
procedure ShutdownBackgroundTransfers;
procedure EnqueueBackgroundTransfer(AOwner: TForm; Paths: TStrings;
  const Dest, ActionName: string; AMove: Boolean; var Totals: TTransferTotals);

procedure TransferOne(AOwner: TForm; const S, Dest, ActionName: string;
  AMove, AutoRename: Boolean; var SkipAll, SkipConflicts, ReplaceAll, Cancelled: Boolean;
  var DoneCount, ConflictCount, FailedCount: Integer; out Moved: Boolean;
  const Touched: TStrings = nil; HasChanges: PBoolean = nil;
  const PrepareEntry: TTransferPrepareEntry = nil;
  const ListChildren: TTransferListChildren = nil);
implementation
uses uFreePDFDialogFonts, Winapi.MMSystem, System.Math, System.Types,
  Winapi.Messages, Winapi.CommCtrl, Vcl.Controls, Vcl.ComCtrls, Vcl.ExtCtrls,
  Vcl.StdCtrls, Vcl.Dialogs, Vcl.Graphics, FreePDF64_Unit;
type
  TTransferReservationPaths = array[0..3] of string;
  TTransferReservation = class
    // Vollständige Quell-/Zielpfade und, soweit auflösbar, ihre Windows-Aliase.
    Paths: TTransferReservationPaths;
  end;

  TTransferProgress = class(TForm)
  private
    procedure WMQueryEndSession(var Msg: TMessage); message WM_QUERYENDSESSION;
    procedure WMEndSession(var Msg: TMessage); message WM_ENDSESSION;
  public
    Bar, TotalBar: TProgressBar;
    Info, TotalInfo, ByteInfo: TLabel;
    Timer: TTimer;
    Worker: TThread;
    StopFlag, FinishedFlag, ItemPercent, ItemIndex, CleanupFlag: Integer;
    PauseFlag, PauseReachedFlag, WaitingFlag, PathWaitFlag: Integer;
    BackgroundMode: Boolean;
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
    function WaitUntilRunning: Boolean;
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

  // Der native Mini-Dialog ist kein TForm. Die Rückfrage kann trotzdem
  // direkt diesem HWND gehören, auch wenn das Hauptfenster im Tray ist.
  TTransferConflictDialog = class(TForm)
  private
    FUseNativeOwner: Boolean;
    FNativeOwner: HWND;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  end;

  TBackgroundJob = class
  public
    Paths: TStringList;
    Destination, Action, Failure: string;
    MoveFiles, Cancelled, Changed: Boolean;
    DoneCount, ConflictCount, FailedCount: Integer;
    Totals: TTransferTotals;
    constructor Create;
    destructor Destroy; override;
  end;

  TBackgroundProgress = class;

  TMiniCommand = (mcNone, mcOpen, mcPause, mcStop, mcHide);

  // Eigenes natives Toolfenster: kein VCL-Fokuswechsel und kein Taskleisten-
  // Eintrag. Alle HWND-/Zeichenoperationen laufen ausschließlich im GUI-Thread.
  TBackgroundMiniWindow = class
  private
    FOwner: TBackgroundProgress;
    FWindow, FProgressWindow: HWND;
    FClassRegistered: Boolean;
    FPPI: Integer;
    FBounds: TRect;
    FFont, FBoldFont: HFONT;
    FTitle, FFileName, FStatus, FRate, FPauseText: string;
    FProgress: Integer;
    FPauseEnabled, FStopEnabled, FPromptActive: Boolean;
    FPressed: TMiniCommand;
    function S(Value: Integer): Integer;
    procedure CreateFonts;
    procedure Place;
    function ButtonRect(Command: TMiniCommand): TRect;
    function HitTest(X, Y: Integer): TMiniCommand;
    procedure Paint;
    function ProcessMessage(Msg: UINT; WParam: WPARAM; LParam: LPARAM): LRESULT;
  public
    constructor Create(AOwner: TBackgroundProgress);
    destructor Destroy; override;
    procedure Refresh;
    procedure Hide;
  end;

  TBackgroundProgress = class(TTransferProgress)
  private
    FJobs: TObjectList<TBackgroundJob>;
    FJob: TBackgroundJob;
    FTickBusy, FShuttingDown, FMiniRequested, FPromptActive: Boolean;
    FMini: TBackgroundMiniWindow;
    FPauseButton, FHideButton, FClearButton: TButton;
    FQueueInfo, FSourceInfo, FTargetInfo, FRateInfo: TLabel;
    FLastStatus: string;
    FLastStatusUntil, FRateTick, FRateBytes: UInt64;
    FBytesPerSecond: Double;
    procedure StartNext;
    procedure ExecuteJob;
    procedure UpdateBackgroundDisplay;
    procedure UpdateRate;
    procedure UpdateMini;
    procedure DismissMini;
    procedure PresentPrompt(const DialogProc: TThreadProcedure);
    function PromptWindow: HWND;
    procedure BackgroundTick(Sender: TObject);
    procedure PauseClick(Sender: TObject);
    procedure HideClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure BackgroundClose(Sender: TObject; var CanClose: Boolean);
    procedure FinishJob;
  public
    procedure Initialize(AOwner: TForm);
    procedure ShowDetails;
    procedure AddJob(Paths: TStrings; const Dest, Action: string;
      AMove: Boolean; var ATotal: TTransferTotals);
    function Busy: Boolean;
    function SessionTransferPending: Boolean;
    function StatusText: string;
    procedure Shutdown;
    destructor Destroy; override;
  end;
var
  BackgroundProgress: TBackgroundProgress;
  TransferReservations: TList<TTransferReservation>;
  TransferReservationVersion: UInt64;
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

function TTransferProgress.WaitUntilRunning: Boolean;
begin
  // Nur der Worker wartet. Der Hauptthread und der Abbruch bleiben bedienbar.
  if BackgroundMode and (InterlockedCompareExchange(PauseFlag, 0, 0) <> 0) then
  begin
    InterlockedExchange(PauseReachedFlag, 1);
    try
      while (InterlockedCompareExchange(PauseFlag, 0, 0) <> 0) and
        (InterlockedCompareExchange(StopFlag, 0, 0) = 0) do Sleep(50);
    finally
      InterlockedExchange(PauseReachedFlag, 0);
    end;
  end;
  Result := InterlockedCompareExchange(StopFlag, 0, 0) = 0;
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
  if not P.WaitUntilRunning then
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

procedure TTransferProgress.WMQueryEndSession(var Msg: TMessage);
begin
  // OnCloseQuery dient der Bedienung des Fortschrittsfensters. Insbesondere
  // BackgroundClose liefert auch bei einem leeren Auftragsfenster FALSE.
  // Windows darf dadurch weder abgewiesen noch ein laufender Job abgebrochen werden.
  Msg.Result := Ord(TransferSessionMayEnd(Handle));
end;

procedure TTransferProgress.WMEndSession(var Msg: TMessage);
begin
  ClearTransferSessionBlockReason(Handle);
  Msg.Result := 0;
  // Falls das Fortschrittsfenster die Bestaetigung zuerst erhaelt,
  // die Sicherung an das Hauptfenster weiterleiten (gleicher GUI-Thread).
  if Assigned(FreePDF64_Form) and FreePDF64_Form.HandleAllocated then
    SendMessage(FreePDF64_Form.Handle, WM_ENDSESSION, Msg.WParam, Msg.LParam);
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

// Reservierungen gelten jeweils für einen vollständigen Eintrag (einschließlich
// seiner Untereinträge). Nur die Liste wird gesperrt, nie Dateisystem-I/O oder
// Rückfragen. Nicht überlappende Aufträge arbeiten gleichzeitig.
function ReservationAlias(const Path: string): string;
var Parent: string;
begin
  Result := TransferFinalPath(Path);
  if Result = '' then
  begin
    Parent := TransferFinalPath(ExtractFileDir(Path));
    if Parent <> '' then
      Result := IncludeTrailingPathDelimiter(Parent) + ExtractFileName(Path);
  end;
end;

function ReservationsOverlap(const A, B: TTransferReservationPaths): Boolean;
var X, Y, L, R: string;
begin
  for X in A do
    if X <> '' then
    begin
      L := IncludeTrailingPathDelimiter(X);
      for Y in B do
        if Y <> '' then
        begin
          R := IncludeTrailingPathDelimiter(Y);
          if SameText(Copy(L, 1, Length(R)), R) or
             SameText(Copy(R, 1, Length(L)), L) then Exit(True);
        end;
    end;
  Result := False;
end;

procedure ReleaseTransferReservation(var Reservation: TTransferReservation);
begin
  if not Assigned(Reservation) then Exit;
  System.TMonitor.Enter(TransferReservations);
  try
    TransferReservations.Remove(Reservation);
    Inc(TransferReservationVersion);
  finally
    System.TMonitor.Exit(TransferReservations);
  end;
  FreeAndNil(Reservation);
end;

function AcquireTransferReservation(var Reservation: TTransferReservation;
  const Source, Target: string; Progress: TTransferProgress): Boolean;
var Candidate: TTransferReservation; Snapshot: TArray<TTransferReservationPaths>;
  I: Integer; Version: UInt64; Overlaps, AliasesResolved: Boolean;
  procedure RegisterCandidate;
  begin
    TransferReservations.Add(Candidate);
    Inc(TransferReservationVersion);
    Reservation := Candidate;
    Candidate := nil;
  end;
begin
  if Assigned(Reservation) then Exit(True);
  Candidate := TTransferReservation.Create;
  try
    Candidate.Paths[0] := ExcludeTrailingPathDelimiter(ExpandFileName(Source));
    Candidate.Paths[1] := ExcludeTrailingPathDelimiter(ExpandFileName(Target));
    AliasesResolved := False;
    repeat
      if Assigned(Progress) and not Progress.WaitUntilRunning then Exit(False);
      System.TMonitor.Enter(TransferReservations);
      try
        // Einzelne Transfers bleiben schnell: keine zusätzlichen Dateisystem-
        // Abfragen, solange kein zweiter Eintrag gleichzeitig verarbeitet wird.
        if TransferReservations.Count = 0 then
        begin
          RegisterCandidate;
          Exit(True);
        end;
        Version := TransferReservationVersion;
        SetLength(Snapshot, TransferReservations.Count);
        for I := 0 to High(Snapshot) do
          Snapshot[I] := TransferReservations[I].Paths;
      finally
        System.TMonitor.Exit(TransferReservations);
      end;

      Overlaps := False;
      for I := 0 to High(Snapshot) do
        if ReservationsOverlap(Candidate.Paths, Snapshot[I]) then
        begin Overlaps := True; Break; end;
      if not Overlaps then
      begin
        // Aliase erst bei tatsächlicher Parallelität ermitteln; keine
        // Dateisystem-Abfrage unter dem Monitor-Lock (auch nicht auf Shares).
        if not AliasesResolved then
        begin
          Candidate.Paths[2] := ReservationAlias(Candidate.Paths[0]);
          Candidate.Paths[3] := ReservationAlias(Candidate.Paths[1]);
          AliasesResolved := True;
        end;
        for I := 0 to High(Snapshot) do
        begin
          if Snapshot[I][2] = '' then Snapshot[I][2] := ReservationAlias(Snapshot[I][0]);
          if Snapshot[I][3] = '' then Snapshot[I][3] := ReservationAlias(Snapshot[I][1]);
          if ReservationsOverlap(Candidate.Paths, Snapshot[I]) then
          begin Overlaps := True; Break; end;
        end;
      end;

      System.TMonitor.Enter(TransferReservations);
      try
        // Der andere Worker kann inzwischen fertig sein oder einen neuen
        // Eintrag bearbeiten. In diesem Fall den aktuellen Zustand prüfen.
        if Version <> TransferReservationVersion then Continue;
        if not Overlaps then
        begin
          RegisterCandidate;
          Exit(True);
        end;
      finally
        System.TMonitor.Exit(TransferReservations);
      end;
      // Ein normaler Auftrag darf nicht auf einen Hintergrundauftrag warten,
      // dessen Rückfrage wegen des modalen Fortschrittsdialogs blockiert wäre.
      // Stattdessen erhält er eine Wiederholen/Überspringen/Abbruch-Rückfrage.
      if not Assigned(Progress) or not Progress.BackgroundMode then Exit(False);
      // Ein Hintergrundauftrag wartet im Worker, bis der normale Auftrag
      // den benötigten Pfad freigibt. Pause und Abbruch bleiben möglich.
      InterlockedExchange(Progress.PathWaitFlag, 1);
      Sleep(50);
    until False;
  finally
    if Assigned(Progress) and Progress.BackgroundMode and
       (InterlockedCompareExchange(Progress.PathWaitFlag, 0, 0) <> 0) then
      InterlockedExchange(Progress.PathWaitFlag, 0);
    Candidate.Free;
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

procedure TTransferConflictDialog.CreateParams(var Params: TCreateParams);
begin
  inherited;
  if FUseNativeOwner then Params.WndParent := FNativeOwner;
end;

function HiddenBackgroundProgress(AOwner: TForm): Boolean;
begin
  Result := (AOwner is TBackgroundProgress) and not AOwner.Visible;
end;

function SearchTransferConflict(AOwner: TForm; const ASource, APath: string;
  ACanReplace: Boolean): Integer;
var
  D: TTransferConflictDialog;
  PPI: Integer;
  MiniMode: Boolean;
  Mon: Vcl.Forms.TMonitor;
  Work: TRect;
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
  MiniMode := HiddenBackgroundProgress(AOwner);
  D := TTransferConflictDialog.CreateNew(AOwner);
  try
    if DirectoryExists(ASource) and DirectoryExists(APath) then
      D.Caption := 'FreePDF64 – Verzeichnis bereits vorhanden'
    else D.Caption := 'FreePDF64 – Datei bereits vorhanden';
    D.BorderStyle := bsDialog;
    D.PopupMode := pmExplicit;
    if MiniMode then
    begin
      // Keinen unsichtbaren grossen Fortschrittsdialog als PopupParent.
      // Auf dem Monitor der Mini-Anzeige zentrieren, nicht darüber.
      D.FUseNativeOwner := True;
      D.FNativeOwner := TBackgroundProgress(AOwner).PromptWindow;
      D.Position := poDesigned;
      if D.FNativeOwner <> 0 then
        Mon := Screen.MonitorFromWindow(D.FNativeOwner)
      else
        Mon := AOwner.Monitor;
      if not Assigned(Mon) then Mon := Screen.PrimaryMonitor;
      Work := Mon.WorkareaRect;
      // Bereits das erste HWND auf dem Zielmonitor anlegen (Per-Monitor-DPI).
      D.Left := Work.Left + (Work.Right - Work.Left - D.Width) div 2;
      D.Top := Work.Top + (Work.Bottom - Work.Top - D.Height) div 2;
    end
    else
    begin
      D.Position := poOwnerFormCenter;
      D.PopupParent := AOwner;
    end;
    D.Scaled := True; D.HandleNeeded; PPI := D.CurrentPPI;
    if PPI <= 0 then PPI := 96;
    ApplyFreePDFDialogFont(D);
    D.ClientWidth := S(480); D.ClientHeight := S(274);
    AddFile('Quelle', ASource, 10);
    AddFile('Vorhandenes Ziel', APath, 105);
    Btn('Überschreiben',0,204,mrYes,ACanReplace);
    Btn('Alle überschreiben',1,204,mrYesToAll,ACanReplace);
    Btn('Umbenennen',2,204,mrRetry);
    Btn('Überspringen',0,236,mrIgnore);
    Btn('Alle überspringen',1,236,mrAll);
    Btn('Abbruch',2,236,mrCancel);
    if MiniMode then
      D.SetBounds(Work.Left + (Work.Right - Work.Left - D.Width) div 2,
        Work.Top + (Work.Bottom - Work.Top - D.Height) div 2, D.Width, D.Height);
    Result := D.ShowModal;
  finally D.Free; end;
end;

function SearchTransferError(AOwner: TForm; const APath, ADest, AAction: string;
  AError: Integer): Integer;
var
  D: TTaskDialog;
  B: TTaskDialogButtonItem;
  PromptWnd: HWND;
  MiniMode: Boolean;
begin
  MiniMode := HiddenBackgroundProgress(AOwner);
  if MiniMode then PromptWnd := TBackgroundProgress(AOwner).PromptWindow
  else PromptWnd := AOwner.Handle;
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
    D.Flags := [tfAllowDialogCancellation];
    if not MiniMode then D.Flags := D.Flags + [tfPositionRelativeToWindow];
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
    if D.Execute(PromptWnd) then
      Result := D.ModalResult;
  finally
    D.Free;
  end;
end;

type TTransferItemResult = (tirDone, tirConflict, tirFailed, tirCancelled);

// Der Worker darf im Hintergrund keine fremden modalen Dialoge überlagern.
function RunTransferPrompt(Progress: TTransferProgress;
  const DialogProc: TThreadProcedure): Boolean;
var Presented: Boolean;
begin
  if not Progress.BackgroundMode then
  begin
    TThread.Synchronize(Progress.Worker, DialogProc);
    Exit(True);
  end;
  InterlockedExchange(Progress.WaitingFlag, 1);
  try
    repeat
      if not Progress.WaitUntilRunning then Exit(False);
      Presented := False;
      TThread.Synchronize(Progress.Worker,
        procedure
        begin
          if Application.Terminated or
             (InterlockedCompareExchange(Progress.StopFlag, 0, 0) <> 0) or
             (InterlockedCompareExchange(Progress.PauseFlag, 0, 0) <> 0) or
             (Application.ModalLevel <> 0) or TransferUIActive or
             SearchShellGuardActive or
             (Assigned(FreePDF64_Form) and
              not FreePDF64_Form.BackgroundTransferCanFinish) then Exit;
          // Hintergrundmodus beibehalten: nur die eigentliche Rückfrage
          // zeigen. Die grosse Ansicht bleibt ausschliesslich manuell oeffnbar.
          if Progress is TBackgroundProgress then
            TBackgroundProgress(Progress).PresentPrompt(DialogProc)
          else
          begin
            if not Progress.Visible then Progress.Show;
            DialogProc();
          end;
          Presented := True;
        end);
      if Presented then Exit(True);
      if InterlockedCompareExchange(Progress.StopFlag, 0, 0) <> 0 then Exit(False);
      Sleep(100);
    until False;
  finally
    InterlockedExchange(Progress.WaitingFlag, 0);
  end;
end;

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
    if Progress = nil then Exit(False);
    Result := not Progress.WaitUntilRunning;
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
      if not RunTransferPrompt(Progress, DialogProc) then Choice := mrCancel;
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
      if not RunTransferPrompt(Progress, DialogProc) then Choice := mrCancel;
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
    Reservation: TTransferReservation;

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
    Reservation := nil;
    try
    repeat
      if Stopped then Exit(tirCancelled);
      if TopLevel and not AcquireTransferReservation(Reservation, Src, Target, Progress) then
      begin
        if Stopped then Exit(tirCancelled);
        Choice := AskError(Src, Target, ERROR_SHARING_VIOLATION);
        if Choice = mrRetry then Continue;
        if Choice = mrAll then SkipAll := True;
        if Choice in [mrIgnore, mrAll] then Exit(tirFailed);
        Exit(tirCancelled);
      end;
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
                if TopLevel then
                begin
                  // Der neue Name muss ebenfalls exklusiv reserviert und
                  // erneut auf bereits vorhandene Dateien geprüft werden.
                  ReleaseTransferReservation(Reservation);
                  Continue;
                end;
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
    finally
      ReleaseTransferReservation(Reservation);
    end;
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
  ApplyFreePDFDialogFont(D);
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


{ TBackgroundJob }

constructor TBackgroundJob.Create;
begin
  inherited Create;
  Paths := TStringList.Create;
end;

destructor TBackgroundJob.Destroy;
begin
  Totals.Free;
  Paths.Free;
  inherited;
end;

const
  BackgroundMiniClassName = 'FreePDF64.BackgroundTransferMini';
  MiniWidth = 324;
  MiniHeight = 140;

function BackgroundMiniWndProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  LParam: LPARAM): LRESULT; stdcall;
var Mini: TBackgroundMiniWindow;
begin
  if Msg = WM_NCCREATE then
  begin
    Mini := TBackgroundMiniWindow(PCreateStruct(Pointer(LParam))^.lpCreateParams);
    if not Assigned(Mini) then Exit(0);
    Mini.FWindow := Wnd;
    SetWindowLongPtr(Wnd, GWLP_USERDATA, NativeInt(Pointer(Mini)));
    Exit(DefWindowProc(Wnd, Msg, WParam, LParam));
  end;
  Mini := TBackgroundMiniWindow(Pointer(GetWindowLongPtr(Wnd, GWLP_USERDATA)));
  if Msg = WM_NCDESTROY then
  begin
    SetWindowLongPtr(Wnd, GWLP_USERDATA, 0);
    if Assigned(Mini) then
    begin
      Mini.FWindow := 0;
      Mini.FProgressWindow := 0;
    end;
    Exit(DefWindowProc(Wnd, Msg, WParam, LParam));
  end;
  if not Assigned(Mini) then Exit(DefWindowProc(Wnd, Msg, WParam, LParam));
  try
    Result := Mini.ProcessMessage(Msg, WParam, LParam);
  except
    on E: Exception do
    begin
      // Keine Ausnahme über die native Windows-Callback-Grenze weiterreichen.
      OutputDebugString(PChar('FreePDF64 Hintergrund-Mini: ' + E.Message));
      Result := DefWindowProc(Wnd, Msg, WParam, LParam);
    end;
  end;
end;

constructor TBackgroundMiniWindow.Create(AOwner: TBackgroundProgress);
var WC: TWndClass; ICC: TInitCommonControlsEx;
begin
  inherited Create;
  FOwner := AOwner;
  FPPI := 96;
  FProgress := 0;
  WC := Default(TWndClass);
  WC.lpfnWndProc := @BackgroundMiniWndProc;
  WC.hInstance := HInstance;
  WC.hCursor := LoadCursor(0, IDC_ARROW);
  WC.lpszClassName := PChar(BackgroundMiniClassName);
  FClassRegistered := Winapi.Windows.RegisterClass(WC) <> 0;
  if not FClassRegistered and (GetLastError <> ERROR_CLASS_ALREADY_EXISTS) then
    RaiseLastOSError;
  // Kein Owner-HWND: beim Minimieren/Tray des Hauptfensters bleibt die
  // Anzeige sichtbar. WS_EX_TOOLWINDOW verhindert einen Taskleisteneintrag.
  FWindow := CreateWindowEx(WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE,
    PChar(BackgroundMiniClassName), PChar('FreePDF64 – Hintergrundübertragung'),
    WS_POPUP or WS_CLIPCHILDREN, 0, 0, MiniWidth, MiniHeight, 0, 0,
    HInstance, Pointer(Self));
  if FWindow = 0 then RaiseLastOSError;
  // Derselbe native Windows-Common-Control-Fortschrittsbalken wie TProgressBar
  // im normalen Transferdialog. Keine festgelegte Vorder-/Hintergrundfarbe.
  ICC := Default(TInitCommonControlsEx);
  ICC.dwSize := SizeOf(ICC);
  ICC.dwICC := ICC_PROGRESS_CLASS;
  if InitCommonControlsEx(ICC) then
  begin
    FProgressWindow := CreateWindowEx(0, PChar('msctls_progress32'), nil,
      WS_CHILD or WS_VISIBLE, 0, 0, 0, 0, FWindow, 0, HInstance, nil);
    if FProgressWindow <> 0 then
    begin
      SendMessage(FProgressWindow, PBM_SETRANGE32, 0, 1000);
      SendMessage(FProgressWindow, PBM_SETPOS, 0, 0);
    end;
  end;
end;

destructor TBackgroundMiniWindow.Destroy;
begin
  if FWindow <> 0 then DestroyWindow(FWindow);
  if FFont <> 0 then DeleteObject(FFont);
  if FBoldFont <> 0 then DeleteObject(FBoldFont);
  if FClassRegistered then Winapi.Windows.UnregisterClass(PChar(BackgroundMiniClassName), HInstance);
  inherited;
end;

function TBackgroundMiniWindow.S(Value: Integer): Integer;
begin
  Result := MulDiv(Value, FPPI, 96);
end;

procedure TBackgroundMiniWindow.CreateFonts;
var LF: TLogFont;
begin
  if FFont <> 0 then DeleteObject(FFont);
  if FBoldFont <> 0 then DeleteObject(FBoldFont);
  FFont := 0;
  FBoldFont := 0;
  LF := Default(TLogFont);
  LF.lfHeight := -S(13);
  LF.lfCharSet := DEFAULT_CHARSET;
  LF.lfWeight := FW_NORMAL;
  StrPLCopy(PChar(@LF.lfFaceName[0]), FOwner.Font.Name, LF_FACESIZE - 1);
  FFont := CreateFontIndirect(LF);
  LF.lfWeight := FW_BOLD;
  FBoldFont := CreateFontIndirect(LF);
end;

procedure TBackgroundMiniWindow.Place;
var MainWnd: HWND; Mon: Vcl.Forms.TMonitor;
  R, Work: TRect; DPI: Integer; Changed: Boolean;
  PositionFlags: UINT;
begin
  if FWindow = 0 then Exit;
  MainWnd := FOwner.Handle;
  Mon := FOwner.Monitor;
  if Assigned(FreePDF64_Form) and FreePDF64_Form.HandleAllocated then
  begin
    MainWnd := FreePDF64_Form.Handle;
    Mon := FreePDF64_Form.Monitor;
  end;
  // VCL-Monitor-Eigenschaft wie in den anderen FreePDF64-Fenstern.
  // Keine separaten Winapi.MultiMon-Deklarationen erforderlich.
  if not Assigned(Mon) then Exit;
  Work := Mon.WorkareaRect;
  DPI := GetDpiForWindow(MainWnd);
  if DPI <= 0 then DPI := 96;
  Changed := DPI <> FPPI;
  FPPI := DPI;
  if Changed or (FFont = 0) then CreateFonts;
  // Arbeitsbereich statt Monitor-Gesamtfläche: auch eine oben/links
  // befindliche Taskleiste bleibt frei. Negative Monitor-Koordinaten erlaubt.
  R.Left := Work.Left + S(4);
  R.Top := Work.Top + S(4);
  R.Right := R.Left + S(MiniWidth);
  R.Bottom := R.Top + S(MiniHeight);
  if Changed or not IsWindowVisible(FWindow) or
     (R.Left <> FBounds.Left) or (R.Top <> FBounds.Top) or
     (R.Right <> FBounds.Right) or (R.Bottom <> FBounds.Bottom) then
  begin
    FBounds := R;
    if FProgressWindow <> 0 then
      SetWindowPos(FProgressWindow, 0, S(8), S(48), S(308), S(12),
        SWP_NOZORDER or SWP_NOACTIVATE);
    // Nur beim Einblenden in der normalen Z-Reihenfolge nach oben setzen.
    // Bei DPI-/Monitorwechseln und Fortschrittsupdates die Z-Reihenfolge
    // beibehalten, damit andere Fenster nicht verdeckt werden.
    PositionFlags := SWP_NOACTIVATE or SWP_SHOWWINDOW;
    if IsWindowVisible(FWindow) then
      PositionFlags := PositionFlags or SWP_NOZORDER;
    SetWindowPos(FWindow, HWND_TOP, R.Left, R.Top,
      R.Right - R.Left, R.Bottom - R.Top, PositionFlags);
    InvalidateRect(FWindow, nil, False);
  end;
end;

function TBackgroundMiniWindow.ButtonRect(Command: TMiniCommand): TRect;
begin
  case Command of
    mcOpen:  Result := Rect(S(8), S(107), S(108), S(132));
    mcPause: Result := Rect(S(112), S(107), S(212), S(132));
    mcStop:  Result := Rect(S(216), S(107), S(316), S(132));
    mcHide:  Result := Rect(S(294), S(6), S(316), S(27));
  else Result := Rect(0, 0, 0, 0);
  end;
end;

function TBackgroundMiniWindow.HitTest(X, Y: Integer): TMiniCommand;
var P: TPoint; C: TMiniCommand;
begin
  if FOwner.FPromptActive then Exit(mcNone);
  P := Point(X, Y);
  for C in [mcHide, mcOpen, mcPause, mcStop] do
    if PtInRect(ButtonRect(C), P) then
    begin
      if ((C = mcPause) and not FPauseEnabled) or
         ((C = mcStop) and not FStopEnabled) then Exit(mcNone);
      Exit(C);
    end;
  // Nur die Schaltfläche Öffnen zeigt den großen Fortschrittsdialog.
  // Titel, Dateiname und Fortschritt sind reine Anzeigeflächen.
  Result := mcNone;
end;

procedure TBackgroundMiniWindow.Paint;
var PS: TPaintStruct; DC, BufferDC, CanvasDC: HDC;
  Bitmap: HBITMAP; OldBitmap, OldFont: HGDIOBJ;
  R, Track, Fill: TRect; W, H: Integer;
  procedure TextLine(const Text: string; ARect: TRect; Bold, Center, Enabled: Boolean);
  var Font: HFONT; Flags: UINT; Prev: HGDIOBJ;
  begin
    if Text = '' then Exit;
    if Bold then Font := FBoldFont else Font := FFont;
    if Font = 0 then Font := HFONT(GetStockObject(DEFAULT_GUI_FONT));
    Prev := SelectObject(CanvasDC, Font);
    try
      SetBkMode(CanvasDC, TRANSPARENT);
      if Enabled then SetTextColor(CanvasDC, GetSysColor(COLOR_BTNTEXT))
      else SetTextColor(CanvasDC, GetSysColor(COLOR_GRAYTEXT));
      Flags := DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX;
      if Center then Flags := Flags or DT_CENTER;
      Winapi.Windows.DrawText(CanvasDC, PChar(Text), Length(Text), ARect, Flags);
    finally
      SelectObject(CanvasDC, Prev);
    end;
  end;
  procedure Button(Command: TMiniCommand; const Text: string; Enabled: Boolean);
  var B: TRect; State: UINT;
  begin
    B := ButtonRect(Command);
    State := DFCS_BUTTONPUSH;
    if not Enabled then State := State or DFCS_INACTIVE;
    if FPressed = Command then State := State or DFCS_PUSHED;
    DrawFrameControl(CanvasDC, B, DFC_BUTTON, State);
    InflateRect(B, -S(2), -S(2));
    TextLine(Text, B, False, True, Enabled);
  end;
begin
  DC := BeginPaint(FWindow, PS);
  if DC = 0 then Exit;
  BufferDC := 0;
  Bitmap := 0;
  OldBitmap := 0;
  try
    GetClientRect(FWindow, R);
    W := R.Right; H := R.Bottom;
    if (W <= 0) or (H <= 0) then Exit;
    // Kleiner Speicherpuffer: kein sichtbares Flackern bei 120-ms-Fortschritt.
    CanvasDC := DC;
    BufferDC := CreateCompatibleDC(DC);
    if BufferDC <> 0 then
    begin
      Bitmap := CreateCompatibleBitmap(DC, W, H);
      if Bitmap <> 0 then
      begin
        OldBitmap := SelectObject(BufferDC, Bitmap);
        if (OldBitmap <> 0) and (NativeInt(OldBitmap) <> -1) then CanvasDC := BufferDC;
      end;
    end;
    OldFont := GetCurrentObject(CanvasDC, OBJ_FONT);
    Winapi.Windows.FillRect(CanvasDC, R, GetSysColorBrush(COLOR_BTNFACE));
    Winapi.Windows.FrameRect(CanvasDC, R, GetSysColorBrush(COLOR_3DSHADOW));
    TextLine(FTitle, Rect(S(8), S(6), S(287), S(27)), True, False, True);
    TextLine(FFileName, Rect(S(8), S(28), S(316), S(45)), False, False, True);
    if FProgressWindow = 0 then
    begin
      // Nur bei nicht verfügbarem Common Control: klassische Systemfarben.
      Track := Rect(S(8), S(48), S(316), S(60));
      Winapi.Windows.FillRect(CanvasDC, Track, GetSysColorBrush(COLOR_WINDOW));
      Winapi.Windows.FrameRect(CanvasDC, Track, GetSysColorBrush(COLOR_3DSHADOW));
      InflateRect(Track, -S(1), -S(1));
      Fill := Track;
      Fill.Right := Fill.Left + MulDiv(Track.Right - Track.Left, FProgress, 1000);
      if Fill.Right > Fill.Left then
        Winapi.Windows.FillRect(CanvasDC, Fill, GetSysColorBrush(COLOR_HIGHLIGHT));
    end;
    TextLine(FStatus, Rect(S(8), S(64), S(316), S(82)), False, False, True);
    TextLine(FRate, Rect(S(8), S(83), S(316), S(101)), False, False, True);
    Button(mcOpen, 'Öffnen', not FPromptActive);
    Button(mcPause, FPauseText, FPauseEnabled);
    Button(mcStop, 'Abbruch', FStopEnabled);
    Button(mcHide, '×', not FPromptActive);
    if OldFont <> 0 then SelectObject(CanvasDC, OldFont);
    if CanvasDC = BufferDC then BitBlt(DC, 0, 0, W, H, BufferDC, 0, 0, SRCCOPY);
  finally
    if (BufferDC <> 0) and (OldBitmap <> 0) and
       (NativeInt(OldBitmap) <> -1) then SelectObject(BufferDC, OldBitmap);
    if Bitmap <> 0 then DeleteObject(Bitmap);
    if BufferDC <> 0 then DeleteDC(BufferDC);
    EndPaint(FWindow, PS);
  end;
end;

function TBackgroundMiniWindow.ProcessMessage(Msg: UINT; WParam: WPARAM;
  LParam: LPARAM): LRESULT;
var Command: TMiniCommand; P: TPoint; Tracking: TTrackMouseEvent;
begin
  case Msg of
    WM_MOUSEACTIVATE: Exit(MA_NOACTIVATE);
    WM_ERASEBKGND: Exit(1);
    WM_PAINT:
      begin Paint; Exit(0); end;
    WM_SETCURSOR:
      begin
        GetCursorPos(P);
        ScreenToClient(FWindow, P);
        if HitTest(P.X, P.Y) <> mcNone then SetCursor(LoadCursor(0, IDC_HAND))
        else SetCursor(LoadCursor(0, IDC_ARROW));
        Exit(1);
      end;
    WM_LBUTTONDOWN:
      begin
        FPressed := HitTest(SmallInt(LoWord(LParam)), SmallInt(HiWord(LParam)));
        // Kein SetFocus/SetCapture: das bisher aktive Fenster bleibt aktiv.
        Tracking := Default(TTrackMouseEvent);
        Tracking.cbSize := SizeOf(Tracking);
        Tracking.dwFlags := TME_LEAVE;
        Tracking.hwndTrack := FWindow;
        TrackMouseEvent(Tracking);
        InvalidateRect(FWindow, nil, False);
        Exit(0);
      end;
    WM_MOUSELEAVE, WM_CANCELMODE:
      begin
        if FPressed <> mcNone then
        begin FPressed := mcNone; InvalidateRect(FWindow, nil, False); end;
        Exit(0);
      end;
    WM_LBUTTONUP:
      begin
        Command := HitTest(SmallInt(LoWord(LParam)), SmallInt(HiWord(LParam)));
        if Command <> FPressed then Command := mcNone;
        FPressed := mcNone;
        InvalidateRect(FWindow, nil, False);
        if Assigned(FOwner) and FOwner.Busy and not FOwner.FShuttingDown then
          case Command of
            mcOpen:
              if (Application.ModalLevel = 0) and not TransferUIActive and
                 not SearchShellGuardActive then FOwner.ShowDetails;
            mcPause:
              if FPauseEnabled then FOwner.PauseClick(FOwner.FPauseButton);
            mcStop:
              if FStopEnabled then
              begin
                FOwner.StopClick(FOwner.StopButton);
                FOwner.UpdateBackgroundDisplay;
              end;
            mcHide: FOwner.DismissMini;
          end;
        Exit(0);
      end;
    WM_CLOSE:
      begin
        if not FOwner.FPromptActive then FOwner.DismissMini;
        Exit(0);
      end;
  end;
  Result := DefWindowProc(FWindow, Msg, WParam, LParam);
end;

procedure TBackgroundMiniWindow.Refresh;
var Title, FileName, Status, Rate, PauseText: string;
  Progress: Integer; PauseEnabled, StopEnabled, Changed: Boolean;
begin
  if FWindow = 0 then Exit;
  // Nur Kopien der schon vom GUI-Timer aufbereiteten Anzeigedaten lesen.
  Title := 'Hintergrundübertragungen';
  FileName := FOwner.Info.Caption;
  Status := FOwner.StatusText;
  Rate := FOwner.FRateInfo.Caption;
  if Rate = '' then Rate := FOwner.ByteInfo.Caption
  else
  begin
    Rate := StringReplace(Rate, 'Geschwindigkeit: ', '', []);
    Rate := StringReplace(Rate, 'Restzeit ca. ', 'ca. ', []);
  end;
  Progress := 0;
  if Assigned(FOwner.FJob) then
  begin
    Title := FOwner.FJob.Action + ' im Hintergrund';
    if FOwner.TotalBar.Style = pbstNormal then Progress := FOwner.TotalBar.Position
    else
    begin
      // Ohne bekannte Gesamtsumme den Dateifortschritt explizit kennzeichnen.
      Progress := FOwner.Bar.Position;
      Status := Status + Format(' | Datei %d %%', [Progress div 10]);
    end;
  end
  else if FOwner.FJobs.Count > 0 then
    // Bereits während der Vorbereitung den passenden Titel anzeigen.
    Title := FOwner.FJobs[0].Action + ' im Hintergrund';
  Progress := EnsureRange(Progress, 0, 1000);
  PauseText := FOwner.FPauseButton.Caption;
  // Während einer modalen Rückfrage entscheidet der Anwender im Dialog.
  // Die Fortschrittsanzeige bleibt sichtbar und zeigt den Status "Rückfrage".
  PauseEnabled := FOwner.FPauseButton.Enabled and not FOwner.FPromptActive;
  StopEnabled := FOwner.StopButton.Enabled and not FOwner.FPromptActive;
  Changed := (FTitle <> Title) or (FFileName <> FileName) or
    (FStatus <> Status) or (FRate <> Rate) or (FProgress <> Progress) or
    (FPauseText <> PauseText) or (FPauseEnabled <> PauseEnabled) or
    (FStopEnabled <> StopEnabled) or (FPromptActive <> FOwner.FPromptActive);
  FTitle := Title;
  FFileName := FileName;
  FStatus := Status;
  FRate := Rate;
  if (FProgressWindow <> 0) and (FProgress <> Progress) then
    SendMessage(FProgressWindow, PBM_SETPOS, Progress, 0);
  FProgress := Progress;
  FPauseText := PauseText;
  FPauseEnabled := PauseEnabled;
  FStopEnabled := StopEnabled;
  FPromptActive := FOwner.FPromptActive;
  if FPromptActive then FPressed := mcNone;
  Place;
  if Changed then InvalidateRect(FWindow, nil, False);
end;

procedure TBackgroundMiniWindow.Hide;
begin
  FPressed := mcNone;
  if (FWindow <> 0) and IsWindowVisible(FWindow) then
    ShowWindow(FWindow, SW_HIDE);
end;

{ TBackgroundProgress – alle Bedienung und Lebensdauer im VCL-Hauptthread }

procedure TBackgroundProgress.Initialize(AOwner: TForm);
var PPI: Integer;
  function S(V: Integer): Integer;
  begin Result := MulDiv(V, PPI, 96); end;
  function AddButton(const ACaption: string; X, W: Integer;
    Handler: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.Caption := ACaption;
    Result.SetBounds(S(X), S(239), S(W), S(30));
    Result.OnClick := Handler;
  end;
  function AddLine(Y: Integer): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := Self;
    Result.AutoSize := False;
    Result.ShowAccelChar := False;
    Result.EllipsisPosition := epEndEllipsis;
    Result.SetBounds(S(16), S(Y), S(488), S(20));
  end;
begin
  BackgroundMode := True;
  FJobs := TObjectList<TBackgroundJob>.Create(True);
  Scaled := True;
  HandleNeeded;
  PPI := CurrentPPI;
  if PPI <= 0 then PPI := 96;
  BuildProgressControls(Self, AOwner, 'Hintergrundübertragungen', PPI);
  Timer.Enabled := False;
  Timer.OnTimer := BackgroundTick;
  ClientHeight := S(283);
  OnCloseQuery := BackgroundClose;
  FSourceInfo := AddLine(143);
  FTargetInfo := AddLine(165);
  FRateInfo := AddLine(187);
  FQueueInfo := AddLine(209);
  FSourceInfo.ShowHint := True;
  FTargetInfo.ShowHint := True;
  Info.EllipsisPosition := epEndEllipsis;
  Info.ShowAccelChar := False;
  FHideButton := AddButton('Hintergrund', 16, 110, HideClick);
  FPauseButton := AddButton('Pause', 132, 110, PauseClick);
  FClearButton := AddButton('Wartende löschen', 248, 136, ClearClick);
  FClearButton.WordWrap := True;
  StopButton.SetBounds(S(390), S(239), S(114), S(30));
  StopButton.Cancel := False;
  StopButton.Hint := 'Nur den aktuellen Auftrag abbrechen';
  StopButton.ShowHint := True;
  UpdateBackgroundDisplay;
end;

function TBackgroundProgress.Busy: Boolean;
begin
  Result := Assigned(FJob) or (Assigned(FJobs) and (FJobs.Count > 0));
end;

function TBackgroundProgress.SessionTransferPending: Boolean;
begin
  // Ein beendeter Worker kann noch auf die GUI-Auswertung warten, z.B.
  // waehrend eines Dialogs. Das allein ist keine laufende Dateioperation.
  Result := Assigned(FJobs) and (FJobs.Count > 0);
  if Result then Exit;
  if not Assigned(FJob) then Exit;
  if Assigned(Worker) then
    Result := WaitForSingleObject(Worker.Handle, 0) <> WAIT_OBJECT_0
  else
    Result := InterlockedCompareExchange(FinishedFlag, 0, 0) = 0;
end;

function TBackgroundProgress.StatusText: string;
begin
  Result := '';
  if not Busy then
  begin
    if GetTickCount64 < FLastStatusUntil then Result := FLastStatus;
    Exit;
  end;
  if not Assigned(FJob) then Result := 'Übertragung wartet'
  else if InterlockedCompareExchange(StopFlag, 0, 0) <> 0 then
    Result := FJob.Action + ': Abbruch ...'
  else if InterlockedCompareExchange(PauseReachedFlag, 0, 0) <> 0 then
    Result := FJob.Action + ': pausiert'
  else if InterlockedCompareExchange(PauseFlag, 0, 0) <> 0 then
    Result := FJob.Action + ': Pause angefordert'
  else if InterlockedCompareExchange(WaitingFlag, 0, 0) <> 0 then
    Result := FJob.Action + ': Rückfrage'
  else if InterlockedCompareExchange(PathWaitFlag, 0, 0) <> 0 then
    Result := FJob.Action + ': Pfad belegt'
  else if (TotalBar.Style = pbstNormal) and Assigned(Totals) and
    Totals.Summary.Complete then
    Result := Format('%s: %d %%', [FJob.Action, TotalBar.Position div 10])
  else Result := FJob.Action + ' läuft';
  if FJobs.Count > 0 then Result := Result + Format(' (+%d wartend)', [FJobs.Count]);
end;

procedure TBackgroundProgress.UpdateBackgroundDisplay;
begin
  FQueueInfo.Caption := StatusText;
  if FJobs.Count > 0 then
    FClearButton.Hint := Format('%d wartende Aufträge entfernen', [FJobs.Count]);
  FClearButton.ShowHint := FJobs.Count > 0;
  FClearButton.Enabled := FJobs.Count > 0;
  FPauseButton.Enabled := Assigned(FJob) and
    (InterlockedCompareExchange(FinishedFlag, 0, 0) = 0) and
    (InterlockedCompareExchange(StopFlag, 0, 0) = 0);
  StopButton.Enabled := Assigned(FJob) and
    (InterlockedCompareExchange(FinishedFlag, 0, 0) = 0) and
    (InterlockedCompareExchange(StopFlag, 0, 0) = 0);
  if InterlockedCompareExchange(PauseFlag, 0, 0) <> 0 then
    FPauseButton.Caption := 'Fortsetzen'
  else FPauseButton.Caption := 'Pause';
  UpdateMini;
end;

procedure TBackgroundProgress.UpdateMini;
begin
  if not FMiniRequested or FShuttingDown or Visible or not Busy then
  begin
    if Assigned(FMini) then FMini.Hide;
    Exit;
  end;
  try
    if not Assigned(FMini) then FMini := TBackgroundMiniWindow.Create(Self);
    FMini.Refresh;
  except
    on E: Exception do
    begin
      // Die Zusatzanzeige darf den eigentlichen Dateitransfer nicht stören.
      FMiniRequested := False;
      FreeAndNil(FMini);
      OutputDebugString(PChar('FreePDF64 Hintergrund-Mini: ' + E.Message));
    end;
  end;
end;

procedure TBackgroundProgress.DismissMini;
begin
  FMiniRequested := False;
  if Assigned(FMini) then FMini.Hide;
end;

function TBackgroundProgress.PromptWindow: HWND;
begin
  // GUI-Thread: aktuelles natives Mini-HWND verwenden, ohne es zu aktivieren
  // oder das Hauptfenster bzw. die grosse Ansicht sichtbar zu machen.
  if Assigned(FMini) and (FMini.FWindow <> 0) and
     IsWindowVisible(FMini.FWindow) then Exit(FMini.FWindow);
  // Bei bewusst geschlossener/nicht verfügbarer Mini-Anzeige nur den
  // Dialog zeigen. Ein minimiertes Hauptfenster nicht als Owner verwenden.
  if Assigned(FreePDF64_Form) and FreePDF64_Form.HandleAllocated and
     FreePDF64_Form.Visible and not IsIconic(FreePDF64_Form.Handle) then
    Exit(FreePDF64_Form.Handle);
  Result := Application.Handle;
end;

procedure TBackgroundProgress.PresentPrompt(const DialogProc: TThreadProcedure);
begin
  FPromptActive := True;
  try
    UpdateBackgroundDisplay;
    DialogProc();
  finally
    FPromptActive := False;
    UpdateBackgroundDisplay;
  end;
end;

procedure TBackgroundProgress.ShowDetails;
begin
  if FPromptActive or FShuttingDown or not Busy then Exit;
  DismissMini;
  // Das Mini-Fenster bleibt auch beim Minimieren/Tray sichtbar. Ein
  // ausdrückliches Öffnen der Details stellt dann das Hauptfenster wieder her.
  if Assigned(FreePDF64_Form) and FreePDF64_Form.FormLoaded and
     (not FreePDF64_Form.Visible or IsIconic(FreePDF64_Form.Handle)) then
    SendMessage(FreePDF64_Form.Handle, WM_ACTIVATE_FREEPDF_MAIN, 0, 0);
  if FShuttingDown or not Busy then Exit;
  Show;
  BringToFront;
  SetForegroundWindow(Handle);
end;

procedure TBackgroundProgress.AddJob(Paths: TStrings; const Dest, Action: string;
  AMove: Boolean; var ATotal: TTransferTotals);
var Job: TBackgroundJob; I: Integer; WasBusy: Boolean; P: string;
begin
  if FShuttingDown or (Paths.Count = 0) then Exit;
  WasBusy := Busy;
  Job := TBackgroundJob.Create;
  try
    // Nur vollständige Pfade und Metadaten. Keine LMD-Objekte, Zeilenindizes,
    // Referenzen auf lokale Variablen oder den aktuellen Tab übernehmen.
    for I := 0 to Paths.Count - 1 do
    begin
      P := ExcludeTrailingPathDelimiter(ExpandFileName(Paths[I]));
      // Kein C: (laufwerksrelativer Pfad) aus C:\ erzeugen; auch reine
      // Freigabewurzeln oder virtuelle Shell-Einträge nicht übertragen.
      if (P = '') or SameText(P, ExtractFileDrive(P)) or
         (ExtractFileName(P) = '') or (Pos('::{', Paths[I]) = 1) then
        raise Exception.Create('Bitte normale Dateien oder Ordner auswählen, keine Laufwerks- oder Freigabewurzeln.');
      Job.Paths.Add(P);
    end;
    Job.Destination := IncludeTrailingPathDelimiter(ExpandFileName(Dest));
    Job.Action := Action;
    Job.MoveFiles := AMove;
    Job.Totals := ATotal;
    ATotal := nil;
    FJobs.Add(Job);
    Job := nil;
  finally
    Job.Free;
  end;
  Timer.Enabled := True;
  if not WasBusy then
  begin
    FSourceInfo.Caption := '';
    FTargetInfo.Caption := '';
    FRateInfo.Caption := '';
    Info.Caption := 'Vorbereitung ...';
    Bar.Position := 0;
    TotalBar.Position := 0;
    TotalInfo.Caption := 'Gesamtfortschritt';
    ByteInfo.Caption := 'Daten: 0 Bytes';
  end;
  // Ein Hintergrundstart öffnet unmittelbar die kleine Anzeige; auch
  // ein weiterer Auftrag bleibt in der vorhandenen Warteschlange.
  FMiniRequested := True;
  if Visible then Hide;
  UpdateBackgroundDisplay;
end;

procedure TBackgroundProgress.StartNext;
var J: Integer; SourceDir: string;
begin
  if FShuttingDown or Assigned(FJob) or (FJobs.Count = 0) then Exit;
  FJob := FJobs.Extract(FJobs[0]);
  Totals := FJob.Totals;
  CountsExact := True;
  StopFlag := 0;
  FinishedFlag := 0;
  CleanupFlag := 0;
  PauseFlag := 0;
  PauseReachedFlag := 0;
  WaitingFlag := 0;
  PathWaitFlag := 0;
  CompletedFiles := 0;
  CompletedFolders := 0;
  CompletedBytes := 0;
  SetCurrent('', False);
  Bar.Position := 0;
  TotalBar.Style := pbstNormal;
  TotalBar.Position := 0;
  Info.Caption := 'Vorbereitung ...';
  SourceDir := ExtractFileDir(FJob.Paths[0]);
  for J := 1 to FJob.Paths.Count - 1 do
    if not SameText(SourceDir, ExtractFileDir(FJob.Paths[J])) then
    begin SourceDir := 'Mehrere Quellverzeichnisse'; Break; end;
  FSourceInfo.Caption := 'Quelle: ' + SourceDir;
  FSourceInfo.Hint := SourceDir;
  FTargetInfo.Caption := 'Ziel: ' + FJob.Destination;
  FTargetInfo.Hint := FJob.Destination;
  FRateTick := GetTickCount64;
  FRateBytes := 0;
  FBytesPerSecond := 0;
  FRateInfo.Caption := '';
  TotalInfo.Caption := 'Gesamtfortschritt';
  ByteInfo.Caption := 'Daten: 0 Bytes';
  Caption := FJob.Action + ' im Hintergrund';
  try
    Worker := TThread.CreateAnonymousThread(procedure begin ExecuteJob; end);
    Worker.FreeOnTerminate := False;
    Worker.Start;
  except
    on E: Exception do
    begin
      // Auch bei einem Startfehler weder Auftrag noch Totals verlieren.
      FJob.Failure := 'Hintergrundthread konnte nicht gestartet werden: ' + E.Message;
      FJob.Cancelled := True;
      InterlockedExchange(StopFlag, 1);
      FreeAndNil(Worker);
      InterlockedExchange(FinishedFlag, 1);
    end;
  end;
end;

procedure TBackgroundProgress.ExecuteJob;
var I: Integer; SkipAll, SkipConflicts, ReplaceAll, Moved: Boolean;
begin
  // Ausschließlich der Worker greift bis zur Terminierung schreibend
  // auf das Auftragsergebnis zu. Fortschritt: Monitor / Interlocked.
  ActiveProgress := Self;
  SkipAll := False; SkipConflicts := False; ReplaceAll := False;
  try
    try
      for I := 0 to FJob.Paths.Count - 1 do
      begin
        if not WaitUntilRunning then
        begin FJob.Cancelled := True; Break; end;
        SetCurrent(FJob.Paths[I], False);
        TransferOne(Self, FJob.Paths[I], FJob.Destination, FJob.Action,
          FJob.MoveFiles, False, SkipAll, SkipConflicts, ReplaceAll,
          FJob.Cancelled, FJob.DoneCount, FJob.ConflictCount,
          FJob.FailedCount, Moved, nil, @FJob.Changed);
        if FJob.Cancelled then Break;
      end;
    except
      on E: EAbort do FJob.Cancelled := True;
      on E: Exception do
      begin FJob.Failure := E.Message; FJob.Cancelled := True; end;
    end;
  finally
    ActiveProgress := nil;
    InterlockedExchange(FinishedFlag, 1);
  end;
end;

procedure TBackgroundProgress.FinishJob;
var Job: TBackgroundJob; Summary: string;
begin
  // Nur aufrufen, nachdem das Thread-Handle signalisiert wurde.
  FreeAndNil(Worker);
  Job := FJob;
  try
    if Assigned(FreePDF64_Form) and FreePDF64_Form.FormLoaded and
       (Job.Changed or (Job.DoneCount > 0) or (Job.FailedCount > 0) or
        Job.Cancelled) then
      try
        // Immer aktuelle sichtbare Pfade prüfen, nie alte Zeilen/Tab-Fokus.
        FreePDF64_Form.RefreshBackgroundTransfer(Job.Destination, Job.Paths,
          Job.MoveFiles);
      except
        on E: Exception do
          Job.Failure := Job.Failure + sLineBreak + 'Ansicht: ' + E.Message;
      end;
    FLastStatus := Job.Action + ': abgeschlossen';
    if Job.Cancelled or (Job.ConflictCount > 0) or (Job.FailedCount > 0) or
       (Job.Failure <> '') then
    begin
      if Job.Cancelled then FLastStatus := Job.Action + ': abgebrochen'
      else FLastStatus := Job.Action + ': Hinweise';
      Summary := Job.Action + ': ';
      if Job.Cancelled then Summary := Summary + 'Auftrag abgebrochen.'
      else Summary := Summary + 'Auftrag mit Hinweisen beendet.';
      Summary := Summary + sLineBreak +
        Format('Erledigt: %d  |  Konflikte: %d  |  Fehler: %d',
          [Job.DoneCount, Job.ConflictCount, Job.FailedCount]);
      if Job.Failure <> '' then Summary := Summary + sLineBreak + Trim(Job.Failure);
      if FJobs.Count > 0 then Summary := Summary + sLineBreak +
        Format('Wartende Aufträge: %d (werden anschließend gestartet).', [FJobs.Count]);
      // Die Zusatzanzeige für die Rückfrage/das Ergebnis ausblenden.
      if Assigned(FMini) then FMini.Hide;
      MessageDlg(Summary, mtWarning, [mbOK], 0);
    end
    else if (Job.DoneCount > 0) and (Job.DoneCount = Job.Paths.Count) then
    begin
      // Genau einmal pro vollstaendig erfolgreichem Hintergrundauftrag.
      // Nicht auf die Soundwiedergabe warten; bei fehlender WAV-Datei
      // den Windows-Systemton verwenden. Kein zusaetzlicher Timer.
      if not Winapi.MMSystem.PlaySound(
        PChar(ExtractFilePath(Application.ExeName) + 'sounds\confirmation.wav'),
        0, SND_ASYNC or SND_FILENAME or SND_NODEFAULT) then
        Winapi.Windows.MessageBeep(MB_OK);
    end;
    FLastStatusUntil := GetTickCount64 + 5000;
  finally
    Totals := nil;
    FJob := nil;
    Job.Free;
  end;
  if FJobs.Count = 0 then
  begin
    DismissMini;
    Timer.Enabled := False;
    Hide;
  end;
end;

procedure TBackgroundProgress.UpdateRate;
var Bytes, NowTick, Seconds: UInt64; Sample: Double; S: string;
begin
  if not Assigned(FJob) or not System.TMonitor.TryEnter(Self) then Exit;
  try Bytes := CompletedBytes + CurrentBytes;
  finally System.TMonitor.Exit(Self); end;
  NowTick := GetTickCount64;
  if FJob.MoveFiles or (InterlockedCompareExchange(PauseFlag, 0, 0) <> 0) or
     (InterlockedCompareExchange(StopFlag, 0, 0) <> 0) or
     (InterlockedCompareExchange(WaitingFlag, 0, 0) <> 0) or
     (InterlockedCompareExchange(PathWaitFlag, 0, 0) <> 0) then
  begin
    FRateTick := NowTick; FRateBytes := Bytes; FBytesPerSecond := 0;
    FRateInfo.Caption := '';
    Exit;
  end;
  if Bytes < FRateBytes then
  begin
    // Ein Wiederholungsversuch kann den aktuellen Bytezähler zurücksetzen.
    FRateTick := NowTick; FRateBytes := Bytes; FBytesPerSecond := 0;
    FRateInfo.Caption := '';
    Exit;
  end;
  if NowTick - FRateTick < 1000 then Exit;
  Sample := (Bytes - FRateBytes) * 1000.0 / (NowTick - FRateTick);
  FRateTick := NowTick; FRateBytes := Bytes;
  if (FBytesPerSecond = 0) or (Sample = 0) then FBytesPerSecond := Sample
  else FBytesPerSecond := FBytesPerSecond * 0.65 + Sample * 0.35;
  S := 'Geschwindigkeit: ' + ProgressByteText(UInt64(Trunc(FBytesPerSecond))) + '/s';
  if Assigned(Totals) and Totals.Summary.Complete and
     (FBytesPerSecond > 0) and (Bytes < Totals.Summary.Bytes) then
  begin
    // Anzeige auf eine Schätzung beschränken, keine Garantie der Restzeit.
    Seconds := UInt64(Trunc(Min((Totals.Summary.Bytes - Bytes) / FBytesPerSecond,
      365.0 * 24 * 3600))) + 1;
    if Seconds >= 3600 then S := S + Format('  |  Restzeit ca. %d h %d min',
      [Seconds div 3600, (Seconds mod 3600) div 60])
    else if Seconds >= 60 then S := S + Format('  |  Restzeit ca. %d min %d s',
      [Seconds div 60, Seconds mod 60])
    else S := S + Format('  |  Restzeit ca. %d s', [Seconds]);
  end;
  FRateInfo.Caption := S;
end;

procedure TBackgroundProgress.BackgroundTick(Sender: TObject);
begin
  if FTickBusy or FShuttingDown then Exit;
  FTickBusy := True;
  try
    if Assigned(FJob) then
    begin
      UpdateTransferDisplay;
      UpdateRate;
      if (InterlockedCompareExchange(FinishedFlag, 0, 0) <> 0) and
         ((Worker = nil) or (WaitForSingleObject(Worker.Handle, 0) = WAIT_OBJECT_0)) and
         (Application.ModalLevel = 0) and not TransferUIActive and
         not SearchShellGuardActive and
         (not Assigned(FreePDF64_Form) or FreePDF64_Form.BackgroundTransferCanFinish) then
        FinishJob;
    end;
    if not Assigned(FJob) and (FJobs.Count > 0) and
       (Application.ModalLevel = 0) and not TransferUIActive and
       not SearchShellGuardActive then StartNext;
    UpdateBackgroundDisplay;
    if not Busy then
    begin
      DismissMini;
      Timer.Enabled := False;
      Hide;
    end;
  finally FTickBusy := False; end;
end;

procedure TBackgroundProgress.PauseClick(Sender: TObject);
begin
  if not Assigned(FJob) or not FPauseButton.Enabled then Exit;
  if InterlockedCompareExchange(PauseFlag, 0, 0) = 0 then
    InterlockedExchange(PauseFlag, 1)
  else InterlockedExchange(PauseFlag, 0);
  UpdateBackgroundDisplay;
end;

procedure TBackgroundProgress.HideClick(Sender: TObject);
begin
  FMiniRequested := Busy;
  Hide;
  UpdateMini;
end;

procedure TBackgroundProgress.ClearClick(Sender: TObject);
begin
  if FJobs.Count = 0 then Exit;
  if MessageDlg('Alle wartenden Aufträge entfernen? Der aktuelle Auftrag bleibt aktiv.',
    mtConfirmation, [mbYes, mbNo], 0) = mrYes then FJobs.Clear;
  UpdateBackgroundDisplay;
end;

procedure TBackgroundProgress.BackgroundClose(Sender: TObject; var CanClose: Boolean);
begin
  // X der großen Ansicht hat dieselbe Wirkung wie Hintergrund.
  CanClose := False;
  HideClick(Sender);
end;

procedure TBackgroundProgress.Shutdown;
begin
  FShuttingDown := True;
  if Assigned(Timer) then Timer.Enabled := False;
  DismissMini;
  FreeAndNil(FMini);
  if Assigned(FJobs) then FJobs.Clear;
  if Assigned(Worker) then
  begin
    InterlockedExchange(StopFlag, 1);
    InterlockedExchange(PauseFlag, 0);
    // Notfallpfad beim Zerstören (beim regulären Beenden wird vorher
    // abgefragt). Synchronize kann die gestoppten Rückfragen abschließen.
    Worker.WaitFor;
    FreeAndNil(Worker);
  end;
  Totals := nil;
  FreeAndNil(FJob);
end;

destructor TBackgroundProgress.Destroy;
begin
  Shutdown;
  FJobs.Free;
  inherited;
end;

function BackgroundTransferActive: Boolean;
begin
  Result := False;
  if Assigned(BackgroundProgress) then Result := BackgroundProgress.Busy;
end;

// Eigene Importnamen vermeiden Abhaengigkeiten von Delphi-Header-Versionen.
function FPSessionBlockReasonCreate(Wnd: HWND; Reason: PWideChar): BOOL; stdcall;
  external 'user32.dll' name 'ShutdownBlockReasonCreate';
function FPSessionBlockReasonDestroy(Wnd: HWND): BOOL; stdcall;
  external 'user32.dll' name 'ShutdownBlockReasonDestroy';

function TransferSessionPending: Boolean;
begin
  Result := TransferUIActive;
  if not Result and Assigned(BackgroundProgress) then
    Result := BackgroundProgress.SessionTransferPending;
end;

procedure ClearTransferSessionBlockReason(AWnd: HWND);
begin
  if AWnd <> 0 then FPSessionBlockReasonDestroy(AWnd);
end;

function TransferSessionMayEnd(AWnd: HWND): Boolean;
begin
  Result := not TransferSessionPending;
  if Result then
    ClearTransferSessionBlockReason(AWnd)
  else if AWnd <> 0 then
    FPSessionBlockReasonCreate(AWnd,
      PWideChar('FreePDF64: Dateioperationen laufen noch oder warten auf Ausführung.'));
end;

function BackgroundTransferStatus: string;
begin
  if Assigned(BackgroundProgress) then Result := BackgroundProgress.StatusText
  else Result := '';
end;

procedure ShowBackgroundTransfer;
begin
  if not BackgroundTransferActive then Exit;
  BackgroundProgress.ShowDetails;
end;

procedure EnqueueBackgroundTransfer(AOwner: TForm; Paths: TStrings;
  const Dest, ActionName: string; AMove: Boolean; var Totals: TTransferTotals);
begin
  if Paths.Count = 0 then Exit;
  if not Assigned(BackgroundProgress) then
  begin
    BackgroundProgress := TBackgroundProgress.CreateNew(AOwner);
    try
      BackgroundProgress.Initialize(AOwner);
    except
      FreeAndNil(BackgroundProgress);
      raise;
    end;
  end;
  BackgroundProgress.AddJob(Paths, Dest, ActionName, AMove, Totals);
end;

procedure ShutdownBackgroundTransfers;
begin
  FreeAndNil(BackgroundProgress);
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

initialization
  TransferReservations := TList<TTransferReservation>.Create;

finalization
  TransferReservations.Free;

end.
