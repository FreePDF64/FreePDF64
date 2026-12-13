unit uFreePDFFileConflict;
interface
uses Vcl.Forms, System.Classes, System.SysUtils;
procedure BeginTransferDiagnosis;
procedure EndTransferDiagnosis;
procedure TransferDiagnosisMark(const Msg: string);
function TransferUIActive: Boolean;
procedure BeginSearchShellGuard;
procedure EndSearchShellGuard;
function SearchShellGuardActive: Boolean;
function DeferSearchShellMessage(AMessage: Cardinal): Boolean;
type TTransferPrepare = reference to function(const Source: string): string;
procedure RunArchiveProgress(AOwner: TForm; const Action: string; const Work: TProc);
procedure ReportArchiveProgress(const Name: string; Index, Total: Integer);
procedure ReportArchiveFileProgress(const Name: string; BytesRead, FileSize: Int64);
function TransferPreparationCancelled: Boolean;
procedure TransferBatch(AOwner: TForm; Paths: TStrings; const Dest, ActionName: string;
  AMove, AutoRename: Boolean; out MovedItems: TArray<Boolean>;
  out DoneCount, ConflictCount, FailedCount: Integer; out Cancelled: Boolean;
  const Prepare: TTransferPrepare = nil);
procedure TransferOne(AOwner: TForm; const S, Dest, ActionName: string;
  AMove, AutoRename: Boolean; var SkipAll, SkipConflicts, ReplaceAll, Cancelled: Boolean;
  var DoneCount, ConflictCount, FailedCount: Integer; out Moved: Boolean);
implementation
uses Winapi.Windows, Winapi.ShellAPI, System.Math,
  Winapi.Messages, Vcl.Controls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.StdCtrls, Vcl.Dialogs, Vcl.Graphics, FreePDF64_Unit;
type
  TTransferProgress = class(TForm)
  public
    Bar, TotalBar: TProgressBar;
    Info, TotalInfo: TLabel;
    Timer: TTimer;
    Worker: TThread;
    StopFlag, FinishedFlag, ItemPercent, ItemIndex: Integer;
    Total: Integer;
    ArchiveMode: Boolean;
    Paths: TStrings;
    WorkerLog, UILog: TFileStream;
    LastUITrace: UInt64;
    LastMessageTime: UInt64;
    LastMessage: TMsg;
    PreviousOnMessage: TMessageEvent;
    ShellWnd1, ShellWnd2: HWND;
    DeferredShell1, DeferredShell2: Integer;
    CurrentFile: string;
    DirectoryMode: Boolean;
    procedure CollectShellMessages;
    procedure FinishDeferredShell;
    procedure ObserveMessage(var Msg: TMsg; var Handled: Boolean);
    procedure SetCurrent(const AFile: string; ADirectory: Boolean);
    procedure Tick(Sender: TObject);
    procedure StopClick(Sender: TObject);
    procedure CheckClose(Sender: TObject; var CanClose: Boolean);
  end;
var
  TransferUIDepth: Integer;
  SearchShellGuard: Boolean;
  SearchShellDeferred: Integer;

threadvar
  ActiveProgress: TTransferProgress;

function TransferUIActive: Boolean;
begin
  Result := TransferUIDepth > 0;
end;

// Die Transferdiagnose ist deaktiviert; Aufrufe bleiben kompatibel.
procedure Trace(Stream: TFileStream; const Msg: string);
begin
end;

procedure TransferDiagnosisMark(const Msg: string);
begin
end;

procedure BeginTransferDiagnosis;
begin
end;

procedure EndTransferDiagnosis;
begin
end;

function TransferCallback(TotalFileSize, TotalBytesTransferred, StreamSize,
  StreamBytesTransferred: Int64; StreamNumber, CallbackReason: DWORD;
  SourceFile, DestinationFile: THandle; Data: Pointer): DWORD; stdcall;
var P: TTransferProgress;
begin
  P := TTransferProgress(Data);
  if TotalFileSize > 0 then
    InterlockedExchange(P.ItemPercent, Trunc(100.0 * TotalBytesTransferred / TotalFileSize));
  if InterlockedCompareExchange(P.StopFlag, 0, 0) <> 0 then
    Result := PROGRESS_CANCEL
  else Result := PROGRESS_CONTINUE;
end;

procedure TTransferProgress.StopClick(Sender: TObject);
begin
  InterlockedExchange(StopFlag, 1);
  Info.Caption := 'Abbruch wird durchgeführt ...';
end;

procedure TTransferProgress.CheckClose(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := (InterlockedCompareExchange(FinishedFlag, 0, 0) <> 0) and
    (WaitForSingleObject(Worker.Handle, 0) = WAIT_OBJECT_0);
  if not CanClose then StopClick(Sender);
end;

procedure TTransferProgress.SetCurrent(const AFile: string; ADirectory: Boolean);
begin
  System.TMonitor.Enter(Self);
  try
    CurrentFile := AFile;
    DirectoryMode := ADirectory;
    InterlockedExchange(ItemPercent, 0);
  finally System.TMonitor.Exit(Self); end;
end;

// Nur die in der Diagnose auffaellige, gepostete LMD-Nachricht buendeln.
// Andere Fenster und Nachrichten bleiben unveraendert.
const LMDTransferNotification = $289E;

function SearchShellGuardActive: Boolean;
begin
  Result := SearchShellGuard;
end;

procedure BeginSearchShellGuard;
begin
  if SearchShellGuard then Exit;
  BeginTransferDiagnosis;
  SearchShellDeferred := 0;
  SearchShellGuard := True;
  TransferDiagnosisMark('Suche: Shell-Schutz BEGIN');
end;

function DeferSearchShellMessage(AMessage: Cardinal): Boolean;
begin
  Result := SearchShellGuard and (AMessage = LMDTransferNotification);
  if Result then
  begin
    Inc(SearchShellDeferred);
    if SearchShellDeferred = 1 then
      TransferDiagnosisMark('Suche: erste nachgelagerte LMD-Nachricht unterdrueckt');
  end;
end;

procedure EndSearchShellGuard;
var M: TMsg;
  procedure Drain(W: HWND);
  begin
    while PeekMessage(M, W, LMDTransferNotification,
      LMDTransferNotification, PM_REMOVE) do Inc(SearchShellDeferred);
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
    TransferDiagnosisMark(Format('Suche: Shell-Schutz END, Nachrichten=%d',
      [SearchShellDeferred]));
    // Keine erzwungene Vollaktualisierung: diese blockiert den GUI-Thread.
    // Bei Bedarf kann der Anwender im Hauptfenster aktualisieren.
  finally
    SearchShellGuard := False;
    EndTransferDiagnosis;
  end;
end;

procedure TTransferProgress.CollectShellMessages;
var M: TMsg;
begin
  if ShellWnd1 <> 0 then
    while PeekMessage(M, ShellWnd1, LMDTransferNotification,
      LMDTransferNotification, PM_REMOVE) do Inc(DeferredShell1);
  if ShellWnd2 <> 0 then
    while PeekMessage(M, ShellWnd2, LMDTransferNotification,
      LMDTransferNotification, PM_REMOVE) do Inc(DeferredShell2);
end;

procedure TTransferProgress.FinishDeferredShell;
begin
  TransferDiagnosisMark(Format('LMD gebuendelt: links=%d rechts=%d',
    [DeferredShell1, DeferredShell2]));
  // Keine synchrone Vollaktualisierung aus dem Suchfenster.
  // Der Hauptfenster-Aufrufer aktualisiert betroffene Listen selbst.
  // Im Suchfenster bleibt die manuelle Aktualisierung im Hauptfenster moeglich.
  TransferDiagnosisMark('LMD: keine erzwungene Aktualisierung im Transferdialog');
end;

procedure TTransferProgress.ObserveMessage(var Msg: TMsg; var Handled: Boolean);
var T: UInt64;
begin
  if Msg.message = LMDTransferNotification then
  begin
    if (ShellWnd1 <> 0) and (Msg.hwnd = ShellWnd1) then
    begin Inc(DeferredShell1); Handled := True; Exit; end;
    if (ShellWnd2 <> 0) and (Msg.hwnd = ShellWnd2) then
    begin Inc(DeferredShell2); Handled := True; Exit; end;
  end;
  T := GetTickCount64;
  if (LastMessageTime <> 0) and (T - LastMessageTime >= 2000) then
    Trace(UILog, Format('Nachrichtenpause %d ms; vorher HWND=%s MSG=%s; danach HWND=%s MSG=%s',
      [T - LastMessageTime, IntToHex(NativeUInt(LastMessage.hwnd), 1),
       IntToHex(LastMessage.message, 4), IntToHex(NativeUInt(Msg.hwnd), 1),
       IntToHex(Msg.message, 4)]));
  LastMessageTime := T;
  LastMessage := Msg;
  if Assigned(PreviousOnMessage) then PreviousOnMessage(Msg, Handled);
end;

function TransferPreparationCancelled: Boolean;
begin
  Result := Assigned(ActiveProgress) and
    (InterlockedCompareExchange(ActiveProgress.StopFlag, 0, 0) <> 0);
end;

procedure TTransferProgress.Tick(Sender: TObject);
var I, P, NewPosition, TotalPosition: Integer; F, NewCaption: string; IsDir: Boolean;
begin
  if GetTickCount64 - LastUITrace >= 1000 then
  begin
    LastUITrace := GetTickCount64;
    Trace(UILog, 'Timer: Index=' + IntToStr(InterlockedCompareExchange(ItemIndex, 0, 0)));
  end;
  if (InterlockedCompareExchange(FinishedFlag, 0, 0) <> 0) and
    (WaitForSingleObject(Worker.Handle, 0) = WAIT_OBJECT_0) then
  begin Timer.Enabled := False; ModalResult := mrOk; Exit; end;
  if not System.TMonitor.TryEnter(Self) then Exit;
  try
    I := InterlockedCompareExchange(ItemIndex, 0, 0);
    F := CurrentFile;
    IsDir := DirectoryMode;
    P := InterlockedCompareExchange(ItemPercent, 0, 0);
  finally System.TMonitor.Exit(Self); end;

  if ArchiveMode then
  begin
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
    Exit;
  end;

  if (Total <= 0) then Exit;
  if IsDir then P := 0;
  P := EnsureRange(P, 0, 100);
  if Bar.Position <> P * 10 then Bar.Position := P * 10;
  NewPosition := EnsureRange(Trunc((I + P / 100.0) * 1000 / Total), 0, 1000);
  if TotalBar.Position <> NewPosition then TotalBar.Position := NewPosition;
  TotalInfo.Caption := Format('Dateien: %d von %d', [Min(I + Ord(P = 100), Total), Total]);
  NewCaption := Format('%d / %d: %s', [I + 1, Total, ExtractFileName(F)]);
  if (InterlockedCompareExchange(StopFlag, 0, 0) = 0) and
    (Info.Caption <> NewCaption) then Info.Caption := NewCaption;
end;

function TransferDirectory(const ASource, ADest: string; AMove: Boolean): Integer;
var R: TSearchRec; Code: Integer; Src, Dst: string; Attr: DWORD;
begin
  if InterlockedCompareExchange(ActiveProgress.StopFlag, 0, 0) <> 0 then
    Exit(ERROR_CANCELLED);
  Attr := GetFileAttributes(PChar(ASource));
  if Attr = INVALID_FILE_ATTRIBUTES then Exit(GetLastError);
  // Verzeichnisverknüpfungen nicht rekursiv verfolgen.
  if (Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then Exit(ERROR_NOT_SUPPORTED);
  if AMove then
  begin
    if MoveFileEx(PChar(ASource), PChar(ADest), 0) then Exit(0);
    Result := GetLastError;
    if Result <> ERROR_NOT_SAME_DEVICE then Exit;
  end;
  if not CreateDirectory(PChar(ADest), nil) then Exit(GetLastError);
  Code := FindFirst(IncludeTrailingPathDelimiter(ASource) + '*', faAnyFile, R);
  if Code = 0 then
  try
    repeat
      if InterlockedCompareExchange(ActiveProgress.StopFlag, 0, 0) <> 0 then
        Exit(ERROR_CANCELLED);
      if (R.Name <> '.') and (R.Name <> '..') then
      begin
        Src := IncludeTrailingPathDelimiter(ASource) + R.Name;
        Dst := IncludeTrailingPathDelimiter(ADest) + R.Name;
        Attr := GetFileAttributes(PChar(Src));
        if Attr = INVALID_FILE_ATTRIBUTES then Exit(GetLastError);
        if (Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then Exit(ERROR_NOT_SUPPORTED);
        ActiveProgress.SetCurrent(Src, (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0);
        if (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
          Result := TransferDirectory(Src, Dst, AMove)
        else
        begin
          if not CopyFileEx(PChar(Src), PChar(Dst), @TransferCallback,
            ActiveProgress, nil, COPY_FILE_FAIL_IF_EXISTS) then Exit(GetLastError);
          if AMove and not Winapi.Windows.DeleteFile(PChar(Src)) then Exit(GetLastError);
          Result := 0;
        end;
        if Result <> 0 then Exit;
      end;
      Code := FindNext(R);
    until Code <> 0;
  finally System.SysUtils.FindClose(R); end;
  if (Code <> ERROR_NO_MORE_FILES) and (Code <> ERROR_FILE_NOT_FOUND) then Exit(Code);
  if AMove and not RemoveDirectory(PChar(ASource)) then Exit(GetLastError);
  Result := 0;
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
      if (Attr and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) <> 0 then
        Exit(ERROR_NOT_SUPPORTED);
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
    if (Attr and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) <> 0 then Exit;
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

function TransferSearchItem(AOwner: HWND; const ASource, ADest: string;
  AMove, AReplace: Boolean; out AAborted: Boolean): Integer;
var
  Op: TSHFileOpStruct;
  SourceList, DestList: string;
  Attr, Flags, DestAttr, CleanAttr: DWORD;
  ErrorCode: Integer;
  OK: BOOL;
  function ExecuteFileTransfer: Integer;
  begin
    if AMove then
    begin
      Flags := MOVEFILE_COPY_ALLOWED;
      if AReplace then Flags := Flags or MOVEFILE_REPLACE_EXISTING;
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
  AAborted := False;
  Attr := Winapi.Windows.GetFileAttributes(PChar(ASource));
  if Attr = INVALID_FILE_ATTRIBUTES then Exit(GetLastError);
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
        ((DestAttr and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) = 0) and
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
    Exit(ErrorCode);
  end;
  // Verzeichnisse nicht mit vorhandenen Zielverzeichnissen zusammenführen.
  if Winapi.Windows.GetFileAttributes(PChar(ADest)) <> INVALID_FILE_ATTRIBUTES then
    Exit(ERROR_ALREADY_EXISTS);
  if ActiveProgress <> nil then
  begin
    ActiveProgress.SetCurrent(ASource, True);
    Exit(TransferDirectory(ASource, ADest, AMove));
  end;
  ZeroMemory(@Op, SizeOf(Op));
  SourceList := ASource + #0#0;
  DestList := ADest + #0#0;
  Op.Wnd := AOwner;
  if AMove then Op.wFunc := FO_MOVE else Op.wFunc := FO_COPY;
  Op.pFrom := PChar(SourceList);
  Op.pTo := PChar(DestList);
  Op.fFlags := FOF_MULTIDESTFILES or FOF_NOERRORUI or FOF_NOCONFIRMATION or FOF_SILENT;
  Result := SHFileOperation(Op);
  AAborted := Op.fAnyOperationsAborted;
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
      B.Hint := 'Datei automatisch umbenennen';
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
    D.Caption := 'FreePDF64 – Datei bereits vorhanden';
    D.BorderStyle := bsDialog; D.Position := poOwnerFormCenter;
    D.PopupMode := pmExplicit; D.PopupParent := AOwner;
    D.Scaled := True; D.HandleNeeded; PPI := D.CurrentPPI;
    if PPI <= 0 then PPI := 96;
    // Gleiche Schrift wie im Kopieren-/Bewegen-Bestätigungsdialog.
    D.Font.Assign(FreePDF64_Form.LMDShellList1.Font);
    if FreePDF64_Form.LMDShellList1.CurrentPPI > 0 then
      D.Font.Height := MulDiv(FreePDF64_Form.LMDShellList1.Font.Height,
        PPI, FreePDF64_Form.LMDShellList1.CurrentPPI);
    D.ClientWidth := S(480); D.ClientHeight := S(274);
    AddFile('Vorhandenes Ziel', APath, 10);
    AddFile('Neue Quelle', ASource, 105);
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

procedure TransferOne(AOwner: TForm; const S, Dest, ActionName: string;
  AMove, AutoRename: Boolean; var SkipAll, SkipConflicts, ReplaceAll, Cancelled: Boolean;
  var DoneCount, ConflictCount, FailedCount: Integer; out Moved: Boolean);
var Target, Base, Ext: string;
  N, Choice, ErrorCode: Integer;
  SourceAttr, TargetAttr: DWORD;
  ReplaceOne, CanReplace, Aborted: Boolean;
  Progress: TTransferProgress;
  DialogProc: TThreadProcedure;
  Started: UInt64;
begin
  Progress := ActiveProgress;
  Moved := False;
    repeat
      Target := Dest + ExtractFileName(S);
      ReplaceOne := False;
      Started := GetTickCount64;
      // Nach Alle überspringen zuerst nur das Ziel prüfen.
      TargetAttr := Winapi.Windows.GetFileAttributes(PChar(Target));
      if SkipConflicts and not AutoRename and (TargetAttr <> INVALID_FILE_ATTRIBUTES) then
      begin
        Inc(ConflictCount);
        if (Progress <> nil) and (GetTickCount64 - Started >= 250) then
          Trace(Progress.WorkerLog, 'Langsame Zielprüfung: ' + Target);
        Break;
      end;
      SourceAttr := Winapi.Windows.GetFileAttributes(PChar(S));
      if TargetAttr <> INVALID_FILE_ATTRIBUTES then
      begin
        CanReplace := (SourceAttr <> INVALID_FILE_ATTRIBUTES) and
          ((SourceAttr and FILE_ATTRIBUTE_DIRECTORY) = 0) and
          ((TargetAttr and FILE_ATTRIBUTE_DIRECTORY) = 0) and
          not SameText(ExpandFileName(S), ExpandFileName(Target));
        if AutoRename then Choice := mrRetry
        else if SkipConflicts then Choice := mrIgnore
        else if ReplaceAll and CanReplace then Choice := mrYes
        else if ActiveProgress <> nil then
          begin
          DialogProc := procedure begin
            Choice := SearchTransferConflict(Progress, S, Target, CanReplace);
          end;
          Trace(Progress.WorkerLog, 'Dialog Synchronize BEGIN: ' + S);
          TThread.Synchronize(Progress.Worker, DialogProc);
          Trace(Progress.WorkerLog, 'Dialog Synchronize END: ' + IntToStr(Choice));
          end
        else Choice := SearchTransferConflict(AOwner, S, Target, CanReplace);
        case Choice of
          mrAll, mrIgnore:
            begin
              if Choice = mrAll then SkipConflicts := True;
              Inc(ConflictCount);
              Break;
            end;
          mrYes, mrYesToAll:
            begin
              ReplaceOne := CanReplace;
              if Choice = mrYesToAll then ReplaceAll := True;
            end;
          mrRetry:
            begin
              Ext := ExtractFileExt(Target);
              if (SourceAttr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then Ext := '';
              Base := Copy(Target, 1, Length(Target) - Length(Ext));
              N := 2;
              repeat
                Target := Format('%s (%d)%s', [Base, N, Ext]);
                Inc(N);
              until Winapi.Windows.GetFileAttributes(PChar(Target)) = INVALID_FILE_ATTRIBUTES;
            end;
        else
          Cancelled := True;
          Break;
        end;
      end;
      if (ActiveProgress <> nil) and (InterlockedCompareExchange(ActiveProgress.StopFlag, 0, 0) <> 0) then
      begin Cancelled := True; Break; end;
      if SameText(ExpandFileName(S), ExpandFileName(Target)) or
        (((SourceAttr and FILE_ATTRIBUTE_DIRECTORY) <> 0) and
         SameText(Copy(IncludeTrailingPathDelimiter(ExpandFileName(Target)), 1,
           Length(IncludeTrailingPathDelimiter(ExpandFileName(S)))),
           IncludeTrailingPathDelimiter(ExpandFileName(S)))) then
      begin ErrorCode := ERROR_ACCESS_DENIED; Aborted := False; end
      else
      ErrorCode := TransferSearchItem(0, S, Target,
        AMove, ReplaceOne, Aborted);
      if (ErrorCode = 0) and not Aborted then
      begin
        Inc(DoneCount);
        // Nur tatsächlich verschwundene Quellen aus der Trefferliste entfernen.
        Moved := AMove and (Winapi.Windows.GetFileAttributes(PChar(S)) = INVALID_FILE_ATTRIBUTES) and
          (GetLastError in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND]);
        Break;
      end;
      // Die Shell meldet auch unterdrückte Fehler als abgebrochene Operation.
      // Deshalb jeden nicht erfolgreichen Vorgang zur Fehlerbehandlung leiten.
      // Ein Abbruch des gesamten Auftrags erfolgt erst im eigenen Dialog.
      if (ErrorCode = 0) and Aborted then
        ErrorCode := ERROR_CANCELLED;
      if (ActiveProgress <> nil) and (InterlockedCompareExchange(ActiveProgress.StopFlag, 0, 0) <> 0) then
      begin Cancelled := True; Break; end;
      if SkipAll then
        Choice := mrIgnore
      else
        if ActiveProgress <> nil then
          begin
          DialogProc := procedure begin
            Choice := SearchTransferError(Progress, S, Target, ActionName, ErrorCode);
          end;
          Trace(Progress.WorkerLog, 'Dialog Synchronize BEGIN: ' + S);
          TThread.Synchronize(Progress.Worker, DialogProc);
          Trace(Progress.WorkerLog, 'Dialog Synchronize END: ' + IntToStr(Choice));
          end
        else Choice := SearchTransferError(AOwner, S, Target, ActionName, ErrorCode);
      if Choice = mrRetry then Continue;
      if Choice = mrAll then SkipAll := True;
      if Choice in [mrIgnore, mrAll] then
        Inc(FailedCount)
      else
        Cancelled := True;
      Break;
    until False;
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
  D.Font.Assign(FreePDF64_Form.LMDShellList1.Font);
  D.Font.Height := MulDiv(D.Font.Height, D.CurrentPPI, FreePDF64_Form.LMDShellList1.CurrentPPI);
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

  B := TButton.Create(D);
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
  const Prepare: TTransferPrepare);
var
  D: TTransferProgress;
  PPI: Integer;
  DC, CC, FC: Integer;
  C: Boolean;
  Results: TArray<Boolean>;
  Destination, Action, Failure: string;
  Snapshot: TStringList;
begin
  DC := 0; CC := 0; FC := 0; C := False;
  Destination := Dest; Action := ActionName;
  SetLength(Results, Paths.Count);
  D := TTransferProgress.CreateNew(AOwner);
  Snapshot := nil;
  BeginTransferDiagnosis;
  Inc(TransferUIDepth);
  try
    Snapshot := TStringList.Create;
    Snapshot.Assign(Paths);
    Trace(D.UILog, 'Transfer BEGIN');
    D.Paths := Snapshot; D.Total := Snapshot.Count;
    D.HandleNeeded; PPI := D.CurrentPPI; if PPI <= 0 then PPI := 96;
    BuildProgressControls(D, AOwner, ActionName, PPI);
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
              if (I mod 50 = 0) then Trace(D.WorkerLog, 'Index=' + IntToStr(I) + ' ' + Snapshot[I]);
              D.SetCurrent(Snapshot[I], False);
              InterlockedExchange(D.ItemIndex, I);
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
                SA, SC, RA, C, DC, CC, FC, M);
              if AMove then Results[I] := M
              else Results[I] := DC > BeforeDone;
              if C then Break;
            end;
          except on E: Exception do begin Failure := E.Message; C := True; end; end;
        finally
          Trace(D.WorkerLog, 'Worker END');
          ActiveProgress := nil;
          InterlockedExchange(D.FinishedFlag, 1);
        end;
      end);
    D.Worker.FreeOnTerminate := False;
    try
      if FreePDF64_Form.LMDShellList1.HandleAllocated then
        D.ShellWnd1 := FreePDF64_Form.LMDShellList1.Handle;
      if FreePDF64_Form.LMDShellList2.HandleAllocated then
        D.ShellWnd2 := FreePDF64_Form.LMDShellList2.Handle;
      D.PreviousOnMessage := Application.OnMessage;
      Application.OnMessage := D.ObserveMessage;
      try
        D.Worker.Start;
        D.ShowModal;
        D.CollectShellMessages;
      finally
        Application.OnMessage := D.PreviousOnMessage;
      end;
      Trace(D.UILog, 'ShowModal END');
    finally
      InterlockedExchange(D.StopFlag, 1);
      Trace(D.UILog, 'WaitFor BEGIN');
      D.Worker.WaitFor;
      Trace(D.UILog, 'WaitFor END');
      D.Worker.Free;
    end;
    D.FinishDeferredShell;
    MovedItems := Results; DoneCount := DC; ConflictCount := CC; FailedCount := FC; Cancelled := C;
    if Failure <> '' then MessageDlg(Failure, mtError, [mbOK], 0);
  finally
    if D.Timer <> nil then D.Timer.Enabled := False;
    Trace(D.UILog, 'Transfer END');
    D.UILog.Free;
    D.WorkerLog.Free;
    Snapshot.Free;
    TransferDiagnosisMark('Dialog Free BEGIN');
    D.Free;
    TransferDiagnosisMark('Dialog Free END');
    Dec(TransferUIDepth);
    if not TransferUIActive and Assigned(FreePDF64_Form) then
      PostMessage(FreePDF64_Form.Handle, WM_APP + 175, 0, 0);
    EndTransferDiagnosis;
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
      if FreePDF64_Form.LMDShellList1.HandleAllocated then D.ShellWnd1 := FreePDF64_Form.LMDShellList1.Handle;
      if FreePDF64_Form.LMDShellList2.HandleAllocated then D.ShellWnd2 := FreePDF64_Form.LMDShellList2.Handle;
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
    D.FinishDeferredShell;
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
