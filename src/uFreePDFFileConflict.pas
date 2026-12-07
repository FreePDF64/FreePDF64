unit uFreePDFFileConflict;
interface
uses Vcl.Forms;
procedure TransferOne(AOwner: TForm; const S, Dest, ActionName: string;
  AMove, AutoRename: Boolean; var SkipAll, SkipConflicts, ReplaceAll, Cancelled: Boolean;
  var DoneCount, ConflictCount, FailedCount: Integer; out Moved: Boolean);
implementation
uses Winapi.Windows, Winapi.ShellAPI, System.SysUtils, System.Classes,
  Vcl.Controls, Vcl.StdCtrls, Vcl.Dialogs, Vcl.Graphics, FreePDF64_Unit;
function TransferSearchItem(AOwner: HWND; const ASource, ADest: string;
  AMove, AReplace: Boolean; out AAborted: Boolean): Integer;
var
  Op: TSHFileOpStruct;
  SourceList, DestList: string;
  Attr, Flags: DWORD;
  OK: BOOL;
begin
  AAborted := False;
  Attr := Winapi.Windows.GetFileAttributes(PChar(ASource));
  if Attr = INVALID_FILE_ATTRIBUTES then Exit(GetLastError);
  if (Attr and FILE_ATTRIBUTE_DIRECTORY) = 0 then
  begin
    if AMove then
    begin
      Flags := MOVEFILE_COPY_ALLOWED;
      if AReplace then Flags := Flags or MOVEFILE_REPLACE_EXISTING;
      OK := Winapi.Windows.MoveFileEx(PChar(ASource), PChar(ADest), Flags);
    end
    else
      OK := CopyFile(PChar(ASource), PChar(ADest), not AReplace);
    if OK then Exit(0);
    Exit(GetLastError);
  end;
  // Verzeichnisse nicht mit vorhandenen Zielverzeichnissen zusammenführen.
  if Winapi.Windows.GetFileAttributes(PChar(ADest)) <> INVALID_FILE_ATTRIBUTES then
    Exit(ERROR_ALREADY_EXISTS);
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
    finally FindClose(R); end;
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
    if Code = mrIgnore then begin B.Default := True; D.ActiveControl := B; end;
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

function SearchTransferError(AOwner: TForm; const APath, AAction: string;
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
      D.Text := APath + sLineBreak + sLineBreak +
        'Windows hat den Vorgang nicht abgeschlossen.'
    else
      D.Text := APath + sLineBreak + sLineBreak +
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
begin
  Moved := False;
    repeat
      Target := Dest + ExtractFileName(S);
      ReplaceOne := False;
      SourceAttr := Winapi.Windows.GetFileAttributes(PChar(S));
      TargetAttr := Winapi.Windows.GetFileAttributes(PChar(Target));
      if TargetAttr <> INVALID_FILE_ATTRIBUTES then
      begin
        CanReplace := (SourceAttr <> INVALID_FILE_ATTRIBUTES) and
          ((SourceAttr and FILE_ATTRIBUTE_DIRECTORY) = 0) and
          ((TargetAttr and FILE_ATTRIBUTE_DIRECTORY) = 0) and
          not SameText(ExpandFileName(S), ExpandFileName(Target));
        if AutoRename then Choice := mrRetry
        else if SkipConflicts then Choice := mrIgnore
        else if ReplaceAll and CanReplace then Choice := mrYes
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
      if SameText(ExpandFileName(S), ExpandFileName(Target)) or
        (((SourceAttr and FILE_ATTRIBUTE_DIRECTORY) <> 0) and
         SameText(Copy(IncludeTrailingPathDelimiter(ExpandFileName(Target)), 1,
           Length(IncludeTrailingPathDelimiter(ExpandFileName(S)))),
           IncludeTrailingPathDelimiter(ExpandFileName(S)))) then
      begin ErrorCode := ERROR_ACCESS_DENIED; Aborted := False; end
      else
      ErrorCode := TransferSearchItem(AOwner.Handle, S, Target,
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
      if SkipAll then
        Choice := mrIgnore
      else
        Choice := SearchTransferError(AOwner, S, ActionName, ErrorCode);
      if Choice = mrRetry then Continue;
      if Choice = mrAll then SkipAll := True;
      if Choice in [mrIgnore, mrAll] then
        Inc(FailedCount)
      else
        Cancelled := True;
      Break;
    until False;
end;
end.
