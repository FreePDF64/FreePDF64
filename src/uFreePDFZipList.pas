unit uFreePDFZipList;
interface
uses System.SysUtils, System.Classes, System.Zip, System.Generics.Collections,
  System.Generics.Defaults, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls,
  Vcl.Dialogs, Vcl.ExtCtrls, Vcl.ImgList, Winapi.Windows, Winapi.Shlwapi, Winapi.ShellAPI, Winapi.CommCtrl, Winapi.Messages;
type
  TZipSelectionList = class(TListView)
  private
    FSelectionCheckPending: Boolean;
    procedure CheckParentSelection;
  protected
    procedure WndProc(var Message: TMessage); override;
  end;
  TEntry = record
    Name, Kind: string;
    Folder, IsParent: Boolean;
    Size: UInt64;
    Modified: TDateTime;
  end;
  TFreePDFZipList = class(TPanel)
  private
    List: TListView;
    Entries: TList<TEntry>;
    ArchiveEntries: TList<TEntry>;
    CurrentPath, ArchiveName: string;
    Images: TImageList;
    IconCache: TDictionary<string,Integer>;
    SortIndex: Integer;
    Ascending: Boolean;
    FCloseAtRoot: Boolean;
    FOnExitArchive: TNotifyEvent;
    FOnPathChanged: TNotifyEvent;
    FOnOpenFile: TNotifyEvent;
    procedure Rebuild(const FocusName: string);
    procedure ListDblClick(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    function IconFor(const E: TEntry): Integer;
    procedure SupplyData(Sender: TObject; Item: TListItem);
    procedure ColumnClick(Sender: TObject; Column: TListColumn);
    procedure SortEntries;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure OpenArchive(const AFileName: string);
    procedure ReloadArchive(const FocusName: string = '');
    procedure ActivateItem;
    procedure NavigateUp;
    procedure NavigateRoot;
    procedure SelectArchiveItems;
    function FindName(const Query: string; Direction: Integer): string;
    procedure SelectedFilePaths(Paths: TStrings);
    procedure SelectedTransferPaths(Paths: TStrings);
    function FocusedFilePath: string;
    function StatusText: string;
    property OnOpenFile: TNotifyEvent read FOnOpenFile write FOnOpenFile;
    property OnPathChanged: TNotifyEvent read FOnPathChanged write FOnPathChanged;
    property OnExitArchive: TNotifyEvent read FOnExitArchive write FOnExitArchive;
    property CloseAtRoot: Boolean read FCloseAtRoot write FCloseAtRoot;
    property ArchivePath: string read ArchiveName;
    property InnerPath: string read CurrentPath;
    function IsParentItem(AIndex: Integer): Boolean;
    property ListView: TListView read List;
  end;
implementation
const WM_ZIP_CHECK_SELECTION = WM_APP + 73;

procedure TZipSelectionList.CheckParentSelection;
begin
  // Der Navigationseintrag steht stets an Index 0.
  if HandleAllocated and (Items.Count > 0) and (SelCount > 1) then
    if (ListView_GetItemState(Handle, 0, LVIS_SELECTED) and LVIS_SELECTED) <> 0 then
      ListView_SetItemState(Handle, 0, 0, LVIS_SELECTED);
end;

procedure TZipSelectionList.WndProc(var Message: TMessage);
var SelectionChanged: Boolean;
begin
  // Strg+A direkt am nativen Listenfenster behandeln, auch bei gesperrtem Menue.
  if (Message.Msg = WM_KEYDOWN) and (Message.WParam = Ord('A')) and
     ((GetKeyState(VK_MENU) and $8000) = 0) and
     ((GetKeyState(VK_CONTROL) and $8000) <> 0) and
     ((GetKeyState(VK_SHIFT) and $8000) = 0) and
     (Owner is TFreePDFZipList) then
  begin
    TFreePDFZipList(Owner).SelectArchiveItems;
    Message.Result := 0;
    Exit;
  end;
  if Message.Msg = WM_ZIP_CHECK_SELECTION then
  begin
    FSelectionCheckPending := False;
    CheckParentSelection;
    Message.Result := 0;
    Exit;
  end;
  SelectionChanged := False;
  if (Message.Msg = CN_NOTIFY) and (Message.LParam <> 0) then
    SelectionChanged := (PNMHdr(Message.LParam)^.code = LVN_ITEMCHANGED) or
      (PNMHdr(Message.LParam)^.code = LVN_ODSTATECHANGED);
  inherited WndProc(Message);
  // Erst nach Abschluss der nativen Bereichsauswahl korrigieren.
  if SelectionChanged and not FSelectionCheckPending and HandleAllocated and
     not (csDestroying in ComponentState) then
    FSelectionCheckPending := PostMessage(Handle, WM_ZIP_CHECK_SELECTION, 0, 0);
end;

function ZipSizeText(Bytes: UInt64): string;
begin
  if Bytes < 1024 then
    Result := Format('%d Byte', [Bytes])
  else if Bytes < 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / 1024.0) + ' KB'
  else if Bytes < UInt64(1024) * 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0)) + ' MB'
  else if Bytes < UInt64(1024) * 1024 * 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0 * 1024.0)) + ' GB'
  else
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0 * 1024.0 * 1024.0)) + ' TB';
end;
constructor TFreePDFZipList.Create(AOwner: TComponent);
var S: string; C: TListColumn;
begin
  inherited Create(AOwner);
  if AOwner is TWinControl then Parent := TWinControl(AOwner);
  BevelOuter := bvNone; Caption := '';
  Width := 850; Height := 520;
  Entries := TList<TEntry>.Create;
  ArchiveEntries := TList<TEntry>.Create;
  IconCache := TDictionary<string,Integer>.Create;
  Images := TImageList.Create(Self);
  Images.Width := MulDiv(16, CurrentPPI, 96);
  Images.Height := Images.Width;
  Ascending := True;
  List := TZipSelectionList.Create(Self); List.Parent := Self; List.Align := alClient;
  List.ViewStyle := vsReport; List.OwnerData := True; List.ReadOnly := True;
  List.RowSelect := True; List.MultiSelect := True; List.HideSelection := False;
  List.SmallImages := Images;
  List.DoubleBuffered := True;
  List.OnDblClick := ListDblClick; List.OnKeyDown := ListKeyDown;
  List.OnData := SupplyData; List.OnColumnClick := ColumnClick;
  for S in TArray<string>.Create('Name','Größe','Typ','Änderungsdatum') do
  begin C := List.Columns.Add; C.Caption := S; if S = 'Größe' then C.Alignment := taRightJustify; C.Width := MulDiv(180, CurrentPPI, 96); end;
end;
destructor TFreePDFZipList.Destroy;
begin
  if Assigned(List) then
  begin
    List.OnData := nil;
    List.OnSelectItem := nil;
    List.OnDblClick := nil;
    List.OnKeyDown := nil;
    FreeAndNil(List);
  end;
  ArchiveEntries.Free; IconCache.Free; Entries.Free; inherited;
end;
procedure TFreePDFZipList.OpenArchive(const AFileName: string);
var Z: TZipFile; I: Integer; N: string; E: TEntry;
  H: TZipHeader; Temp: TList<TEntry>;
begin
  Z := TZipFile.Create;
  try
    Temp := TList<TEntry>.Create;
    try
        Z.Open(AFileName, zmRead);
        for I := 0 to Z.FileCount-1 do
        begin
          N := StringReplace(Z.FileNames[I], '\', '/', [rfReplaceAll]);
          if N = '' then Continue;
          E := Default(TEntry);
          E.Folder := N[Length(N)] = '/';
          E.Name := N; E.Kind := ExtractFileExt(N);
          if E.Kind = '' then E.Kind := 'Datei';
          if not E.Folder then
          begin
            H := Z.FileInfo[I]; E.Size := H.UncompressedSize;
            try E.Modified := FileDateToDateTime(Integer(H.ModifiedDateTime)); except E.Modified := 0; end;
          end;
          Temp.Add(E);
        end;
        ArchiveEntries.Clear; ArchiveEntries.AddRange(Temp);
        ArchiveName := AFileName; CurrentPath := '';
        SortIndex := 0; Ascending := True; Rebuild('');
    finally Temp.Free; end;
  finally Z.Free; end;
end;
procedure TFreePDFZipList.ReloadArchive(const FocusName: string);
var A, P: string; S: Integer; D, Found: Boolean; E: TEntry;
begin
  A := ArchiveName; P := CurrentPath; S := SortIndex; D := Ascending;
  OpenArchive(A);
  while P <> '' do
  begin
    Found := False;
    for E in ArchiveEntries do
      if Copy(E.Name, 1, Length(P)) = P then begin Found := True; Break; end;
    if Found then Break;
    P := Copy(P, 1, LastDelimiter('/', Copy(P, 1, Length(P)-1)));
  end;
  CurrentPath := P; SortIndex := S; Ascending := D; Rebuild(FocusName);
end;
function TFreePDFZipList.IsParentItem(AIndex: Integer): Boolean;
begin
  Result := False;
  if (AIndex >= 0) and (AIndex < Entries.Count) then
    Result := Entries[AIndex].IsParent;
end;
procedure TFreePDFZipList.SupplyData(Sender: TObject; Item: TListItem);
var E: TEntry;
begin
  if (Item.Index < 0) or (Item.Index >= Entries.Count) then Exit;
  E := Entries[Item.Index]; Item.Caption := E.Name; Item.ImageIndex := IconFor(E); Item.SubItems.Clear;
  if E.Folder then Item.SubItems.Add('') else Item.SubItems.Add(ZipSizeText(E.Size));
  Item.SubItems.Add(E.Kind);
  if E.Modified = 0 then Item.SubItems.Add('') else Item.SubItems.Add(FormatDateTime('dd.mm.yyyy hh:nn:ss', E.Modified));
end;
procedure TFreePDFZipList.ColumnClick(Sender: TObject; Column: TListColumn);
var Selected: TDictionary<string,Boolean>; FocusName, K: string; I: Integer; E: TEntry;
  function KeyOf(const A: TEntry): string;
  begin
    if A.IsParent then Result := 'parent:'
    else Result := IntToStr(Ord(A.Folder)) + ':' + A.Name;
  end;
begin
  Selected := TDictionary<string,Boolean>.Create;
  try
    FocusName := '';
    for I := 0 to Entries.Count-1 do
    begin
      K := KeyOf(Entries[I]);
      if List.Items[I].Selected then Selected.AddOrSetValue(K,True);
      if List.Items[I].Focused then FocusName := K;
    end;
    if SortIndex = Column.Index then Ascending := not Ascending
    else begin SortIndex := Column.Index; Ascending := True; end;
    List.Items.BeginUpdate;
    try
      List.Items.Count := 0; SortEntries; List.Items.Count := Entries.Count;
      for I := 0 to Entries.Count-1 do
      begin
        E := Entries[I]; K := KeyOf(E);
        if Selected.ContainsKey(K) then List.Items[I].Selected := True;
        if K = FocusName then begin List.Items[I].Focused := True; List.Items[I].MakeVisible(False); end;
      end;
    finally List.Items.EndUpdate; end;
    List.Invalidate;
  finally Selected.Free; end;
end;
procedure TFreePDFZipList.Rebuild(const FocusName: string);
var A,E: TEntry; N: string; P,I: Integer; Folders: TDictionary<string,Boolean>;
begin
  Folders := TDictionary<string,Boolean>.Create;
  List.Items.BeginUpdate;
  try
    List.Items.Count := 0; Entries.Clear;
    E := Default(TEntry);
    E.Name := '..'; E.Folder := True; E.IsParent := True;
    E.Kind := 'Ordner'; Entries.Add(E);
    for A in ArchiveEntries do
    begin
      if Copy(A.Name,1,Length(CurrentPath)) <> CurrentPath then Continue;
      N := Copy(A.Name,Length(CurrentPath)+1,MaxInt);
      if N = '' then Continue;
      P := Pos('/',N); E := A;
      if P > 0 then
      begin
        E := Default(TEntry); E.Name := Copy(N,1,P-1);
        if (E.Name = '') or (E.Name = '.') or (E.Name = '..') or
           Folders.ContainsKey(E.Name) then Continue;
        Folders.Add(E.Name,True); E.Folder := True; E.Kind := 'Ordner';
      end else E.Name := N;
      if (E.Name = '.') or (E.Name = '..') then Continue;
      Entries.Add(E);
    end;
    SortEntries; List.Items.Count := Entries.Count;
    if Entries.Count > 0 then
    begin
      P := 0;
      for I := 0 to Entries.Count-1 do
        if Entries[I].Folder and (Entries[I].Name = FocusName) then begin P := I; Break; end;
      List.Items[P].Selected := True; List.Items[P].Focused := True;
      List.Items[P].MakeVisible(False);
    end;
  finally List.Items.EndUpdate; Folders.Free; end;
  List.Invalidate;
  if Assigned(FOnPathChanged) then FOnPathChanged(Self);
end;
procedure TFreePDFZipList.NavigateRoot;
var N: string; P: Integer;
begin
  if CurrentPath = '' then Exit;
  P := Pos('/', CurrentPath);
  N := Copy(CurrentPath, 1, P - 1);
  CurrentPath := '';
  Rebuild(N);
end;

procedure TFreePDFZipList.NavigateUp;
var N: string; P: Integer;
begin
  if CurrentPath = '' then
  begin
    if Assigned(FOnExitArchive) then FOnExitArchive(Self)
    else if FCloseAtRoot and Assigned(GetParentForm(Self)) then
      GetParentForm(Self).ModalResult := mrCancel;
    Exit;
  end;
  N := Copy(CurrentPath,1,Length(CurrentPath)-1);
  P := LastDelimiter('/',N);
  CurrentPath := Copy(N,1,P);
  Rebuild(Copy(N,P+1,MaxInt));
end;
procedure TFreePDFZipList.ListDblClick(Sender: TObject);
begin
  ActivateItem;
end;
procedure TFreePDFZipList.ActivateItem;
var I: Integer;
begin
  if Assigned(List.ItemFocused) then I := List.ItemFocused.Index
  else if Assigned(List.Selected) then I := List.Selected.Index
  else Exit;
  if IsParentItem(I) then
  begin NavigateUp; Exit; end;
  if (I >= 0) and (I < Entries.Count) and Entries[I].Folder then
  begin CurrentPath := CurrentPath + Entries[I].Name + '/'; Rebuild(''); end
  else if (I >= 0) and (I < Entries.Count) and Assigned(FOnOpenFile) then
    FOnOpenFile(Self);
end;
function TFreePDFZipList.FocusedFilePath: string;
var I: Integer;
begin
  Result := '';
  if Assigned(List.ItemFocused) then I := List.ItemFocused.Index
  else if Assigned(List.Selected) then I := List.Selected.Index
  else Exit;
  if (I >= 0) and (I < Entries.Count) and not Entries[I].Folder and not Entries[I].IsParent then
    Result := IncludeTrailingPathDelimiter(ArchiveName) +
      StringReplace(CurrentPath + Entries[I].Name, '/', '\', [rfReplaceAll]);
end;
function TFreePDFZipList.StatusText: string;
var I, F, D, SF, SD: Integer; B, SB: UInt64; E: TEntry;
begin
  F := 0; D := 0; SF := 0; SD := 0; B := 0; SB := 0;
  for I := 0 to Entries.Count - 1 do
  begin
    E := Entries[I];
    if E.IsParent then Continue;
    if E.Folder then Inc(D) else begin Inc(F); Inc(B, E.Size); end;
    if List.HandleAllocated and ((ListView_GetItemState(List.Handle, I, LVIS_SELECTED) and LVIS_SELECTED) <> 0) then
      if E.Folder then Inc(SD) else begin Inc(SF); Inc(SB, E.Size); end;
  end;
  Result := Format('Datei(en)/Verzeichnis(se): %d/%d - %d Datei(en) in %s', [F,D,F,ZipSizeText(B)]);
  if SF + SD > 0 then Result := Result + Format(' | Markiert: %d/%d - %s', [SF,SD,ZipSizeText(SB)]);
end;

procedure TFreePDFZipList.SelectedTransferPaths(Paths: TStrings);
var I: Integer;
begin
  for I := 0 to Entries.Count - 1 do
    if not Entries[I].IsParent and
       ((ListView_GetItemState(List.Handle, I, LVIS_SELECTED) and LVIS_SELECTED) <> 0) then
      Paths.Add(IncludeTrailingPathDelimiter(ArchiveName) +
        StringReplace(CurrentPath + Entries[I].Name, '/', '\', [rfReplaceAll]));
end;

procedure TFreePDFZipList.SelectedFilePaths(Paths: TStrings);
var I: Integer;
begin
  for I := 0 to Entries.Count - 1 do
    if not Entries[I].Folder and not Entries[I].IsParent and
       ((ListView_GetItemState(List.Handle, I, LVIS_SELECTED) and LVIS_SELECTED) <> 0) then
      Paths.Add(IncludeTrailingPathDelimiter(ArchiveName) +
        StringReplace(CurrentPath + Entries[I].Name, '/', '\', [rfReplaceAll]));
end;

function TFreePDFZipList.FindName(const Query: string; Direction: Integer): string;
var I, Current, First, Last, Next, Prev, N, Target, Rank: Integer;
    Q: string; State: TLVItem;
  function Matches(Index: Integer): Boolean;
  begin
    Result := not Entries[Index].IsParent and
      (Pos(Q, UpperCase(Entries[Index].Name)) > 0);
  end;
begin
  Result := '';
  Q := UpperCase(Query);
  if Q = '' then Exit;
  Current := -1;
  if Assigned(List.ItemFocused) then Current := List.ItemFocused.Index;
  First := -1; Last := -1; Next := -1; Prev := -1; N := 0;
  for I := 0 to Entries.Count - 1 do
    if Matches(I) then
    begin
      Inc(N);
      if First < 0 then First := I;
      Last := I;
      if (I > Current) and (Next < 0) then Next := I;
      if I < Current then Prev := I;
    end;
  if N = 0 then Exit('0 / 0');
  Target := First;
  if Direction > 0 then begin if Next >= 0 then Target := Next; end
  else if Direction < 0 then begin Target := Last; if Prev >= 0 then Target := Prev; end;
  Rank := 0;
  for I := 0 to Target do if Matches(I) then Inc(Rank);
  FillChar(State, SizeOf(State), 0);
  State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
  SendMessage(List.Handle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
  State.state := LVIS_SELECTED or LVIS_FOCUSED;
  SendMessage(List.Handle, LVM_SETITEMSTATE, Target, LPARAM(@State));
  List.Items[Target].MakeVisible(False);
  Result := Format('%d / %d', [Rank, N]);
end;

procedure TFreePDFZipList.SelectArchiveItems;
var I, RealCount, SelectedCount: Integer; H: HWND; State: TLVItem;
begin
  if not List.HandleAllocated then Exit;
  H := List.Handle;
  RealCount := 0;
  SelectedCount := 0;
  for I := 0 to Entries.Count - 1 do
    if not Entries[I].IsParent then
    begin
      Inc(RealCount);
      if (SendMessage(H, LVM_GETITEMSTATE, I, LVIS_SELECTED) and LVIS_SELECTED) <> 0 then
        Inc(SelectedCount);
    end;
  FillChar(State, SizeOf(State), 0);
  State.stateMask := LVIS_SELECTED;
  if (RealCount > 0) and (SelectedCount <> RealCount) then
    State.state := LVIS_SELECTED;
  SendMessage(H, WM_SETREDRAW, 0, 0);
  try
    SendMessage(H, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
    State.state := 0;
    for I := 0 to Entries.Count - 1 do
      if Entries[I].IsParent then
        SendMessage(H, LVM_SETITEMSTATE, I, LPARAM(@State));
  finally
    SendMessage(H, WM_SETREDRAW, 1, 0);
    List.Invalidate;
  end;
  if Assigned(FOnPathChanged) then FOnPathChanged(Self);
end;

procedure TFreePDFZipList.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = Ord('A')) and (Shift * [ssShift, ssCtrl, ssAlt] = [ssCtrl]) then
  begin Key := 0; SelectArchiveItems; end
  else if Key = VK_ESCAPE then begin Key := 0; if Assigned(FOnExitArchive) then FOnExitArchive(Self); end
  else if Key = VK_BACK then begin Key := 0; NavigateUp; end
  else if Key = VK_RETURN then begin Key := 0; ListDblClick(Sender); end;
end;
function TFreePDFZipList.IconFor(const E: TEntry): Integer;
var K,N: string; Info: TSHFileInfo; Attr: DWORD;
begin
  if E.Folder then begin K := '<folder>'; N := 'folder'; Attr := FILE_ATTRIBUTE_DIRECTORY; end
  else begin K := LowerCase(ExtractFileExt(E.Name)); N := 'file'+K; Attr := FILE_ATTRIBUTE_NORMAL; end;
  if IconCache.TryGetValue(K,Result) then Exit;
  Result := -1; FillChar(Info,SizeOf(Info),0);
  if SHGetFileInfo(PChar(N),Attr,Info,SizeOf(Info),SHGFI_ICON or SHGFI_SMALLICON or SHGFI_USEFILEATTRIBUTES) <> 0 then
  try Result := ImageList_AddIcon(Images.Handle,Info.hIcon);
  finally if Info.hIcon <> 0 then DestroyIcon(Info.hIcon); end;
  IconCache.AddOrSetValue(K,Result);
end;
procedure TFreePDFZipList.SortEntries;
begin
  Entries.Sort(TComparer<TEntry>.Construct(
    function(const A,B: TEntry): Integer
    begin
      if A.IsParent <> B.IsParent then
      begin if A.IsParent then Result := -1 else Result := 1; Exit; end;
      if A.Folder <> B.Folder then begin if A.Folder then Result := -1 else Result := 1; Exit; end;
      Result := 0;
      case SortIndex of
        1: if A.Size < B.Size then Result := -1 else if A.Size > B.Size then Result := 1;
        2: Result := CompareText(A.Kind,B.Kind);
        3: if A.Modified < B.Modified then Result := -1 else if A.Modified > B.Modified then Result := 1;
      end;
      if Result = 0 then Result := StrCmpLogicalW(PWideChar(A.Name),PWideChar(B.Name));
      if not Ascending then Result := -Result;
    end));
end;
end.
