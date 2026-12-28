unit uFreePDFZipList;
interface
uses System.SysUtils, System.Classes, System.Types, System.Zip, System.Generics.Collections,
  System.Generics.Defaults, System.Math, System.ZLib, System.IOUtils, System.DateUtils, Vcl.Forms, Vcl.Controls, Vcl.Graphics, Vcl.StdCtrls, Vcl.ComCtrls,
  Vcl.Dialogs, Vcl.ExtCtrls, Vcl.ImgList, Winapi.Windows, Winapi.Shlwapi, Winapi.ShellAPI, Winapi.CommCtrl, Winapi.Messages;
type
  TReadArchiveEntry = record
    Name: string;
    Folder: Boolean;
    Size, Offset: Int64;
    Modified: TDateTime;
  end;
  TFreePDFReadArchive = class
  private
    FData: TStream;
    FTempHandle: THandle;
    FEntries: TList<TReadArchiveEntry>;
    procedure ReadTar;
    function GetCount: Integer;
    function GetEntry(Index: Integer): TReadArchiveEntry;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    procedure Extract(Index: Integer; const OutputName: string;
      const Progress: TProc<Int64, Int64> = nil);
    property Count: Integer read GetCount;
    property Items[Index: Integer]: TReadArchiveEntry read GetEntry; default;
  end;
  // Ein Maximum je Anzeigeeinheit, nicht nur die groesste Datei.
  TSizeColumnValues = array[0..4] of UInt64;
  TShiftArrowMarkMode = (samIdle, samMark, samUnmark);

  TZipSelectionList = class(TListView)
  private
    FMouseDownFocusIndex: Integer;
    FExtraRowSpacing: Integer;
    FSelectedPaintIndex: Integer;
  protected
    procedure CreateWnd; override;
    procedure WndProc(var Message: TMessage); override;
  public
    procedure SetExtraRowSpacing(AValue: Integer);
    property MouseDownFocusIndex: Integer read FMouseDownFocusIndex write FMouseDownFocusIndex;
  end;
  TEntry = record
    Name, Kind: string;
    Folder, IsParent: Boolean;
    // Bei Ordnern: nur auf Anforderung anzeigen, gespeicherte Summe ist unkomprimiert.
    SizeKnown, SizePartial: Boolean;
    Size: UInt64;
    Modified: TDateTime;
  end;
  TZipDisplayRow = record
    Valid: Boolean;
    ItemIndex, IconIndex: Integer;
    SizeText, DateText: string;
  end;
  // Jede Ebene besitzt ihre eigene Temp-Kopie. Nur der äußere Pfad ist dauerhaft.
  TNestedArchiveFrame = record
    ParentArchive, EntryPath, TempRoot: string;
    ParentSortIndex: Integer;
    ParentAscending: Boolean;
  end;
  TExtractNestedArchive = function(const Source: string; out TempRoot: string): string;
  TDeleteNestedArchive = procedure(const TempRoot: string);

  TFreePDFZipList = class(TPanel)
  private
    List: TListView;
    Entries: TList<TEntry>;
    ArchiveEntries: TList<TEntry>;
    CurrentPath, ArchiveName, FRootArchive: string;
    FNestedFrames: TList<TNestedArchiveFrame>;
    FExtractNested: TExtractNestedArchive;
    FDeleteNested: TDeleteNestedArchive;
    Images: TImageList;
    IconCache: TDictionary<string,Integer>;
    FIconLogicalSize: Integer;
    FArchiveIconSource: IUnknown;
    SortIndex: Integer;
    Ascending: Boolean;
    FCloseAtRoot: Boolean;
    FOnExitArchive: TNotifyEvent;
    FOnPathChanged: TNotifyEvent;
    FOnOpenFile: TNotifyEvent;
    FOnMouseDown: TMouseEvent;
    FMarkedEntries: TDictionary<string, Byte>;
    FShiftArrowMode: TShiftArrowMarkMode;
    FLastBuiltPath: string;
    FMarkStatusTimer: TTimer;
    FDisplayRows: TArray<TZipDisplayRow>;
    FDisplayGeneration: UInt64;
    FStatusFileCount, FStatusFolderCount: Integer;
    FStatusBytes: UInt64;
    FStatusDirectoryBytes: UInt64;
    FStatusDirectoryKnown, FStatusDirectoryComplete: Integer;
    FStatusFilePartial, FStatusDirectoryPartial, FDirectorySizeCacheReady: Boolean;
    FSizeHasPartial: Boolean;
    FSizeValues: TSizeColumnValues;
    FSizeWidth, FSizePPI: Integer;
    FSizeFont: HFONT;
    FSizeWidthDirty: Boolean;
    function GetIsNested: Boolean;
    function GetArchiveReadOnly: Boolean;
    function GetDisplayArchivePath: string;
    function GetDisplayInnerPath: string;
    procedure ReleaseNestedRoots;
    procedure ResetNestedToOuter;
    procedure OpenNestedArchive(const EntryPath: string);
    procedure CloseNestedArchive;
    procedure UpdateIconSize;
    procedure ClearDisplayRows;
    function MarkedKey(AIndex: Integer): string;
    function NativeSelectedIndex: Integer;
    function IsTransferSelected(AIndex, ANativeIndex: Integer): Boolean;
    procedure ToggleMarkedEntry(AIndex: Integer; ANotify: Boolean = True);
    procedure MarkAllEntries;
    procedure ClearMarkedEntries;
    procedure MarkEntryRange(AFromIndex, AToIndex: Integer;
      ADeferredStatus: Boolean = False; AArrowStep: Boolean = False);
    procedure NotifyPathChanged;
    procedure MarkStatusTimerTick(Sender: TObject);
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    function DrawSelectedArchiveRow(CD: PNMLVCustomDraw): Boolean;
    procedure ListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure ListCustomDrawSubItem(Sender: TCustomListView; Item: TListItem; SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
    procedure ReadArchiveEntries(const AFileName: string);
    procedure Rebuild(const FocusName: string; ANotify: Boolean = True; AFocusFile: Boolean = False);
    procedure ListDblClick(Sender: TObject);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    function IconFor(const E: TEntry): Integer;
    procedure SupplyData(Sender: TObject; Item: TListItem);
    procedure ColumnClick(Sender: TObject; Column: TListColumn);
    procedure SortEntries;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetExtraRowSpacing(AValue: Integer);
    procedure SetIconSize(AValue: Integer);
    procedure UpdateSizeColumn;
    procedure CalculateDirectorySizes(All: Boolean; ANotify: Boolean = True);
    procedure ToggleFocusedMarkWithSize;
    procedure OpenArchive(const AFileName: string);
    procedure SaveTabState(S: TStrings);
    procedure LoadTabState(S: TStrings; CopyMarks: Boolean = True);
    procedure ReloadArchive(const FocusName: string = '');
    procedure ReloadAfterTransfer;
    procedure ActivateItem;
    procedure NavigateUp;
    procedure NavigateRoot;
    function GoToSearchEntry(const Entry: string; IsDir: Boolean): Boolean;
    procedure SelectArchiveItems;
    procedure ClearTransferredSelection(Paths: TStrings; const Completed: TArray<Boolean>);
    procedure KeepSingleSelection;
    procedure ResetShiftArrowMode;
    function FindName(const Query: string; Direction: Integer): string;
    procedure SelectedFilePaths(Paths: TStrings);
    procedure SelectedTransferPaths(Paths: TStrings);
    function FocusedFilePath: string;
    function StatusText: string;
    property OnOpenFile: TNotifyEvent read FOnOpenFile write FOnOpenFile;
    property OnMouseDown: TMouseEvent read FOnMouseDown write FOnMouseDown;
    property OnPathChanged: TNotifyEvent read FOnPathChanged write FOnPathChanged;
    property OnExitArchive: TNotifyEvent read FOnExitArchive write FOnExitArchive;
    property CloseAtRoot: Boolean read FCloseAtRoot write FCloseAtRoot;
    property ArchivePath: string read ArchiveName;
    property RootArchivePath: string read FRootArchive;
    property DisplayArchivePath: string read GetDisplayArchivePath;
    property DisplayInnerPath: string read GetDisplayInnerPath;
    property IsNested: Boolean read GetIsNested;
    property ArchiveReadOnly: Boolean read GetArchiveReadOnly;
    property ExtractNested: TExtractNestedArchive read FExtractNested write FExtractNested;
    property DeleteNested: TDeleteNestedArchive read FDeleteNested write FDeleteNested;
    property InnerPath: string read CurrentPath;
    function IsParentItem(AIndex: Integer): Boolean;
    property ListView: TListView read List;
  end;
procedure IncludeSizeColumnValue(var Values: TSizeColumnValues; Bytes: UInt64);
function SizeColumnWidth(AList: TWinControl; AFont: TFont;
  const Values: TSizeColumnValues; const AdditionalText: string = ''): Integer;
procedure DrawSortHeader(AList: TWinControl; AColumn: Integer; AAscending: Boolean; var Msg: TMessage);
procedure InvalidateSortHeader(AList: TWinControl);
procedure SetNativeListRowSpacing(AWnd: HWND; AValue: Integer; AImmediate: Boolean = False);
procedure SetNativeShellIconSize(AWnd: HWND; ASize: Integer);
procedure MapNativeShellIcon(AWnd: HWND; var Msg: TMessage);
function NormalizeFileIconSize(AValue: Integer): Integer;
function FileIconSizeAtIndex(AIndex: Integer): Integer;
function FileIconSizeIndex(AValue: Integer): Integer;
function ApplyShiftArrowMark(AMarks: TDictionary<string, Byte>; const AKey: string;
  var AMode: TShiftArrowMarkMode): Boolean;
function IsReadOnlyArchive(const AFileName: string): Boolean;
function IsSupportedArchive(const AFileName: string): Boolean;
implementation

function IsReadOnlyArchive(const AFileName: string): Boolean;
var E: string;
begin
  E := ExtractFileExt(AFileName);
  Result := SameText(E, '.gz') or SameText(E, '.tgz') or SameText(E, '.tar');
end;

function IsSupportedArchive(const AFileName: string): Boolean;
begin
  Result := SameText(ExtractFileExt(AFileName), '.zip') or IsReadOnlyArchive(AFileName);
end;

function ArchiveSafeName(const N: string): Boolean;
var P, B: string; C: Char;
begin
  Result := False;
  if N = '' then Exit;
  for C in N do
    if (Ord(C) < 32) or CharInSet(C, [':','<','>','"','|','*','?','\']) then Exit;
  for P in N.Split(['/']) do
  begin
    if (P = '') or (P = '.') or (P = '..') then Exit;
    if CharInSet(P[Length(P)], ['.', ' ']) then Exit;
    B := UpperCase(P);
    if Pos('.', B) > 0 then B := Copy(B, 1, Pos('.', B)-1);
    B := TrimRight(B);
    if (B = 'CON') or (B = 'PRN') or (B = 'AUX') or (B = 'NUL') or
       (B = 'CONIN$') or (B = 'CONOUT$') then Exit;
    if (Length(B) = 4) and ((Copy(B, 1, 3) = 'COM') or (Copy(B, 1, 3) = 'LPT')) then
      if CharInSet(B[4], ['0'..'9', #$00B9, #$00B2, #$00B3]) then Exit;
  end;
  Result := True;
end;

constructor TFreePDFReadArchive.Create(const AFileName: string);
var Input: TFileStream; Z: TZDecompressionStream; Buf: TBytes;
    Count: Integer; E: TReadArchiveEntry; N: string; RawGzip: Boolean;
    TrailerSize: Cardinal; G: TGUID; TempName: string;
begin
  inherited Create;
  FTempHandle := INVALID_HANDLE_VALUE;
  FEntries := TList<TReadArchiveEntry>.Create;
  RawGzip := SameText(ExtractFileExt(AFileName), '.gz') and
    not SameText(ExtractFileExt(ChangeFileExt(AFileName, '')), '.tar');
  if SameText(ExtractFileExt(AFileName), '.tar') then
    FData := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite)
  else
  begin
    // GZIP nur in eine private Arbeitsdatei expandieren, niemals in das
    // Quellverzeichnis. TAR-Dateinamen werden erst danach ausgewertet.
    Input := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
    try
      if Input.Size < 18 then raise Exception.Create('Ungültige GZIP-Datei.');
      Input.Position := Input.Size-4;
      Input.ReadBuffer(TrailerSize, SizeOf(TrailerSize));
      Input.Position := 0;
      // Exclusiver, nicht vererbbarer Handle; Windows entfernt die Datei
      // beim Schliessen des letzten Handles, auch bei Prozessabbruch.
      if CreateGUID(G) <> 0 then
        raise Exception.Create('Temporärer Dateiname konnte nicht erstellt werden.');
      TempName := TPath.Combine(TPath.GetTempPath,
        'FreePDF64-Archive-' + GUIDToString(G) + '.tmp');
      FTempHandle := Winapi.Windows.CreateFile(PChar(TempName),
        GENERIC_READ or GENERIC_WRITE, 0, nil, CREATE_NEW,
        FILE_ATTRIBUTE_NORMAL or FILE_FLAG_DELETE_ON_CLOSE, 0);
      if FTempHandle = INVALID_HANDLE_VALUE then RaiseLastOSError;
      // THandleStream besitzt den Windows-Handle nicht; Destroy schliesst ihn.
      FData := THandleStream.Create(FTempHandle);
      Z := TZDecompressionStream.Create(Input, 15+16);
      try
        SetLength(Buf, 256*1024);
        repeat
          Count := Z.Read(Buf[0], Length(Buf));
          if Count > 0 then FData.WriteBuffer(Buf[0], Count);
        until Count = 0;
      finally Z.Free; end;
      if Cardinal(UInt64(FData.Size) and $FFFFFFFF) <> TrailerSize then
        raise Exception.Create('GZIP-Größe stimmt nicht; mehrteilige oder beschädigte Datei.');
    finally Input.Free; end;
    FData.Position := 0;
  end;
  if RawGzip then
  begin
    N := ChangeFileExt(ExtractFileName(AFileName), '');
    if not ArchiveSafeName(N) then raise Exception.Create('Ungültiger GZIP-Dateiname.');
    E := Default(TReadArchiveEntry);
    E.Name := N; E.Size := FData.Size; E.Modified := 0;
    FEntries.Add(E);
  end
  else ReadTar;
end;

destructor TFreePDFReadArchive.Destroy;
begin
  try
    FData.Free;
  finally
    if (FTempHandle <> 0) and (FTempHandle <> INVALID_HANDLE_VALUE) then
      CloseHandle(FTempHandle);
    FTempHandle := INVALID_HANDLE_VALUE;
    FEntries.Free;
  end;
  inherited;
end;

function TarText(const B: TBytes; Start, Count: Integer): string;
var I: Integer;
begin
  I := 0;
  while (I < Count) and (B[Start+I] <> 0) do Inc(I);
  Result := TEncoding.UTF8.GetString(B, Start, I);
end;

function TarNumber(const B: TBytes; Start, Count: Integer): Int64;
var I, D: Integer; Base: Int64; C: Byte;
begin
  Result := 0;
  if (B[Start] and $80) <> 0 then
  begin
    if (B[Start] and $40) <> 0 then raise Exception.Create('Negativer TAR-Wert.');
    Base := 256;
    Result := B[Start] and $3F;
    Inc(Start); Dec(Count);
    for I := Start to Start+Count-1 do
    begin
      if Result > (High(Int64)-B[I]) div Base then raise Exception.Create('TAR-Wert zu groß.');
      Result := Result * Base + B[I];
    end;
    Exit;
  end;
  for I := Start to Start+Count-1 do
  begin
    C := B[I];
    if (C = 0) or (C = 32) then Continue;
    D := Integer(C)-Ord('0');
    if (D < 0) or (D > 7) or (Result > (High(Int64)-D) div 8) then
      raise Exception.Create('Ungültige TAR-Zahl.');
    Result := Result*8 + D;
  end;
end;

procedure TFreePDFReadArchive.ReadTar;
var B, Meta: TBytes; Names: TDictionary<string, Byte>; E: TReadArchiveEntry;
    Offset, Size, Next, Sum, Stamp, PaxSize, V: Int64;
    I, J, K, L, Eq, RecordLen: Integer; Flag: Byte;
    N, Prefix, LongName, PaxName, Key, Value: string; AllZero, Sparse: Boolean;
begin
  Names := TDictionary<string, Byte>.Create;
  try
    SetLength(B, 512);
    LongName := ''; PaxName := ''; PaxSize := -1; Sparse := False;
    while FData.Position < FData.Size do
    begin
      if FData.Size-FData.Position < 512 then raise Exception.Create('Unvollständiger TAR-Header.');
      FData.ReadBuffer(B[0], 512);
      AllZero := True; Sum := 0;
      for I := 0 to 511 do
      begin
        if B[I] <> 0 then AllZero := False;
        if (I >= 148) and (I <= 155) then Inc(Sum, 32) else Inc(Sum, B[I]);
      end;
      if AllZero then Exit;
      if Sum <> TarNumber(B, 148, 8) then raise Exception.Create('Ungültige TAR-Prüfsumme.');
      Size := TarNumber(B, 124, 12);
      Flag := B[156];
      Offset := FData.Position;
      if not (Flag in [Ord('x'), Ord('g'), Ord('L'), Ord('K')]) and (PaxSize >= 0) then
        Size := PaxSize;
      if (Size < 0) or (Size > FData.Size-Offset) then raise Exception.Create('Ungültige TAR-Dateigröße.');
      Next := Offset + Size;
      if Next mod 512 <> 0 then
      begin
        if FData.Size-Next < 512-Next mod 512 then raise Exception.Create('Unvollständiger TAR-Eintrag.');
        Inc(Next, 512-Next mod 512);
      end;
      if Flag in [Ord('x'), Ord('g'), Ord('L'), Ord('K')] then
      begin
        if Size > 4*1024*1024 then raise Exception.Create('TAR-Metadaten zu groß.');
        SetLength(Meta, Integer(Size));
        if Size > 0 then FData.ReadBuffer(Meta[0], Integer(Size));
        if Flag = Ord('L') then LongName := TarText(Meta, 0, Length(Meta))
        else if Flag in [Ord('x'), Ord('g')] then
        begin
          J := 0;
          while J < Length(Meta) do
          begin
            K := J;
            while (K < Length(Meta)) and (Meta[K] in [Ord('0')..Ord('9')]) do Inc(K);
            if (K = J) or (K >= Length(Meta)) or (Meta[K] <> 32) or
               not TryStrToInt(TEncoding.ASCII.GetString(Meta, J, K-J), RecordLen) then
              raise Exception.Create('Ungültige PAX-Metadaten.');
            if (RecordLen <= K-J+2) or (RecordLen > Length(Meta)-J) then
              raise Exception.Create('Ungültige PAX-Länge.');
            L := J+RecordLen-1;
            if Meta[L] <> 10 then raise Exception.Create('Ungültiger PAX-Datensatz.');
            Eq := K+1;
            while (Eq < L) and (Meta[Eq] <> Ord('=')) do Inc(Eq);
            if Eq >= L then raise Exception.Create('Ungültiger PAX-Schlüssel.');
            Key := TEncoding.UTF8.GetString(Meta, K+1, Eq-K-1);
            Value := TEncoding.UTF8.GetString(Meta, Eq+1, L-Eq-1);
            if (Flag = Ord('g')) and ((Key = 'path') or (Key = 'size') or
               (Pos('GNU.sparse', Key) = 1)) then
              raise Exception.Create('Nicht unterstützte globale PAX-Metadaten.');
            if Key = 'path' then PaxName := Value
            else if Key = 'size' then
            begin
              if not TryStrToInt64(Value, V) or (V < 0) then raise Exception.Create('Ungültige PAX-Größe.');
              PaxSize := V;
            end
            else if Pos('GNU.sparse', Key) = 1 then Sparse := True;
            Inc(J, RecordLen);
          end;
        end;
        FData.Position := Next;
        Continue;
      end;
      if (Flag in [0, Ord('0'), Ord('5')]) and not Sparse then
      begin
        N := TarText(B, 0, 100);
        if TarText(B, 257, 6) = 'ustar' then
        begin
          Prefix := TarText(B, 345, 155);
          if Prefix <> '' then N := Prefix + '/' + N;
        end;
        if LongName <> '' then N := LongName;
        if PaxName <> '' then N := PaxName;
        while Copy(N, 1, 2) = './' do Delete(N, 1, 2);
        while (N <> '') and (N[Length(N)] = '/') do Delete(N, Length(N), 1);
        // Verknüpfungen, Geräte und nicht Windows-kompatible Pfade nie extrahieren.
        if ArchiveSafeName(N) then
        begin
          E := Default(TReadArchiveEntry);
          E.Name := N; E.Folder := Flag = Ord('5');
          E.Offset := Offset; E.Size := Size;
          if E.Folder then begin E.Name := E.Name + '/'; E.Size := 0; end;
          try
            Stamp := TarNumber(B, 136, 12);
            E.Modified := UnixToDateTime(Stamp, False);
          except E.Modified := 0; end;
          if Names.ContainsKey(LowerCase(N)) then
            raise Exception.Create('Mehrdeutiger TAR-Eintrag: ' + N);
          Names.Add(LowerCase(N), 0);
          FEntries.Add(E);
        end;
      end;
      LongName := ''; PaxName := ''; PaxSize := -1; Sparse := False;
      FData.Position := Next;
    end;
    raise Exception.Create('TAR-Endemarkierung fehlt.');
  finally Names.Free; end;
end;

function TFreePDFReadArchive.GetCount: Integer;
begin
  Result := FEntries.Count;
end;

function TFreePDFReadArchive.GetEntry(Index: Integer): TReadArchiveEntry;
begin
  Result := FEntries[Index];
end;

procedure TFreePDFReadArchive.Extract(Index: Integer; const OutputName: string;
  const Progress: TProc<Int64, Int64>);
var E: TReadArchiveEntry; O: TFileStream; B: TBytes; Remaining, Done: Int64; N: Integer;
begin
  E := FEntries[Index];
  if E.Folder then raise Exception.Create('Bitte eine Datei auswählen.');
  if FileExists(OutputName) or DirectoryExists(OutputName) then
    raise Exception.Create('Mehrdeutiger Archiveintrag: ' + OutputName);
  FData.Position := E.Offset;
  O := TFileStream.Create(OutputName, fmCreate);
  try
    SetLength(B, 256*1024); Remaining := E.Size; Done := 0;
    while Remaining > 0 do
    begin
      N := Length(B);
      if Remaining < N then N := Integer(Remaining);
      FData.ReadBuffer(B[0], N);
      O.WriteBuffer(B[0], N);
      Dec(Remaining, N); Inc(Done, N);
      if Assigned(Progress) then Progress(Done, E.Size);
    end;
  finally O.Free; end;
end;


function ApplyShiftArrowMark(AMarks: TDictionary<string, Byte>; const AKey: string;
  var AMode: TShiftArrowMarkMode): Boolean;
begin
  Result := False;
  // '..' ist kein markierbarer Eintrag und legt den Modus nicht fest.
  if AKey = '' then Exit;
  if AMode = samIdle then
    if AMarks.ContainsKey(AKey) then AMode := samUnmark
    else AMode := samMark;
  // Der erste markierbare Eintrag bestimmt den Modus einer gehaltenen
  // Pfeiltaste. Ein neuer Tastendruck beginnt wieder im Modus samIdle.
  if AMode = samMark then
  begin
    if not AMarks.ContainsKey(AKey) then
    begin
      AMarks.Add(AKey, 0);
      Result := True;
    end;
  end
  else if (AMode = samUnmark) and AMarks.ContainsKey(AKey) then
  begin
    AMarks.Remove(AKey);
    Result := True;
  end;
end;

procedure InvalidateSortHeader(AList: TWinControl);
var H: HWND;
begin
  if not AList.HandleAllocated then Exit;
  H := ListView_GetHeader(AList.Handle);
  if H <> 0 then InvalidateRect(H, nil, False);
end;

type
  TSortHeaderProc = function(Wnd: HWND; Msg: UINT; WParam: WPARAM;
    ALParam: LPARAM; SubclassID, RefData: NativeUInt): LRESULT; stdcall;

function SortSetSubclass(Wnd: HWND; Proc: TSortHeaderProc;
  ID, Data: NativeUInt): BOOL; stdcall; external 'comctl32.dll' name 'SetWindowSubclass';
function SortGetSubclass(Wnd: HWND; Proc: TSortHeaderProc;
  ID: NativeUInt; var Data: NativeUInt): BOOL; stdcall; external 'comctl32.dll' name 'GetWindowSubclass';
function SortRemoveSubclass(Wnd: HWND; Proc: TSortHeaderProc;
  ID: NativeUInt): BOOL; stdcall; external 'comctl32.dll' name 'RemoveWindowSubclass';
function SortDefSubclass(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  LParam: LPARAM): LRESULT; stdcall; external 'comctl32.dll' name 'DefSubclassProc';

function ZipSetWindowTheme(Wnd: HWND; SubAppName, SubIdList: PWideChar): HRESULT; stdcall;
  external 'uxtheme.dll' name 'SetWindowTheme';

const
  // LVS_EX_TRACKSELECT | LVS_EX_ONECLICKACTIVATE | LVS_EX_TWOCLICKACTIVATE
  ZipHoverStyles = $000000C8;

  FileIconSizes: array[0..4] of Integer = (16, 24, 32, 48, 64);
  ShellIconSubclassID = $F64031;
  WM_FP_SHELLICONS = WM_APP + 314;
  FP_IID_ImageList: TGUID = '{46EB5926-582E-4017-9FDF-E8998DAA0950}';

type
  // Win32 IImageList ABI (CommonControls.h), auch fuer Delphi-Versionen
  // ohne eigene vollstaendige IImageList-Deklaration.
  IFPImageList = interface(IUnknown)
    ['{46EB5926-582E-4017-9FDF-E8998DAA0950}']
    function Add(Image, Mask: HBITMAP; out Index: Integer): HRESULT; stdcall;
    function ReplaceIcon(Index: Integer; Icon: HICON; out NewIndex: Integer): HRESULT; stdcall;
    function SetOverlayImage(Index, Overlay: Integer): HRESULT; stdcall;
    function Replace(Index: Integer; Image, Mask: HBITMAP): HRESULT; stdcall;
    function AddMasked(Image: HBITMAP; MaskColor: COLORREF; out Index: Integer): HRESULT; stdcall;
    function Draw(Params: Pointer): HRESULT; stdcall;
    function Remove(Index: Integer): HRESULT; stdcall;
    function GetIcon(Index: Integer; Flags: UINT; out Icon: HICON): HRESULT; stdcall;
    function GetImageInfo(Index: Integer; Info: Pointer): HRESULT; stdcall;
    function Copy(Dest: Integer; Source: IUnknown; Src: Integer; Flags: UINT): HRESULT; stdcall;
    function Merge(Index: Integer; Other: IUnknown; OtherIndex, DX, DY: Integer;
      const IID: TGUID; out Obj): HRESULT; stdcall;
    function Clone(const IID: TGUID; out Obj): HRESULT; stdcall;
    function GetImageRect(Index: Integer; out R: TRect): HRESULT; stdcall;
    function GetIconSize(out X, Y: Integer): HRESULT; stdcall;
    function SetIconSize(X, Y: Integer): HRESULT; stdcall;
    function GetImageCount(out Count: Integer): HRESULT; stdcall;
    function SetImageCount(Count: UINT): HRESULT; stdcall;
    function SetBkColor(Color: COLORREF; out Previous: COLORREF): HRESULT; stdcall;
    function GetBkColor(out Color: COLORREF): HRESULT; stdcall;
    function BeginDrag(Index, X, Y: Integer): HRESULT; stdcall;
    function EndDrag: HRESULT; stdcall;
    function DragEnter(Lock: HWND; X, Y: Integer): HRESULT; stdcall;
    function DragLeave(Lock: HWND): HRESULT; stdcall;
    function DragMove(X, Y: Integer): HRESULT; stdcall;
    function SetDragCursorImage(Other: IUnknown; Index, X, Y: Integer): HRESULT; stdcall;
    function DragShowNolock(Show: BOOL): HRESULT; stdcall;
    function GetDragImage(Point, Hotspot: Pointer; const IID: TGUID; out Obj): HRESULT; stdcall;
    function GetItemFlags(Index: Integer; out Flags: DWORD): HRESULT; stdcall;
    function GetOverlayImage(Overlay: Integer; out Index: Integer): HRESULT; stdcall;
  end;

  TShellIconState = class
    Original, Display, PrivateList: HIMAGELIST;
    Source: IFPImageList;
    LogicalSize, PixelSize: Integer;
    Busy, Pending: Boolean;
    IndexMap: TDictionary<Integer,Integer>;
    ReverseMap: TList<Integer>;
    FirstDynamicIndex, NextRecycle: Integer;
    constructor Create;
    destructor Destroy; override;
  end;

  // Die ersten Felder von NMLVDISPINFOA/W sind identisch; TLVItem ist
  // Unicode, enthaelt aber dieselben numerischen Felder/Zeigerbreiten.
  PFPListDispInfo = ^TFPListDispInfo;
  TFPListDispInfo = record
    hdr: TNMHdr;
    item: TLVItem;
  end;

type
  TFPGetShellImageListProc = function(Kind: Integer; const IID: TGUID;
    out Obj: IFPImageList): HRESULT; stdcall;
  TFPQueryImageListProc = function(List: HIMAGELIST; const IID: TGUID;
    out Obj: IFPImageList): HRESULT; stdcall;

function FPGetShellImageList(Kind: Integer; const IID: TGUID;
  out Obj: IFPImageList): HRESULT;
var M: HMODULE; Proc: TFPGetShellImageListProc;
begin
  Obj := nil;
  Result := E_NOTIMPL;
  // Nur bei tatsaechlicher Nutzung aufloesen, nie als statischen
  // Programmstart-Import erzwingen.
  M := GetModuleHandle(PChar('shell32.dll'));
  if M = 0 then Exit;
  Proc := TFPGetShellImageListProc(GetProcAddress(M, 'SHGetImageList'));
  if Assigned(Proc) then Result := Proc(Kind,IID,Obj);
end;

function FPQueryImageList(List: HIMAGELIST; const IID: TGUID;
  out Obj: IFPImageList): HRESULT;
var M: HMODULE; Proc: TFPQueryImageListProc;
begin
  Obj := nil;
  Result := E_NOTIMPL;
  if List = 0 then Exit;
  // Dokumentierter Windows-Name: HIMAGELIST_QueryInterface.
  // LoadLibrary verwendet den aktiven Side-by-Side-Kontext (ComCtl32 v6).
  // Fehlt der Export, bleibt die normale Symbolanzeige funktionsfaehig.
  M := LoadLibrary(PChar('comctl32.dll'));
  if M = 0 then Exit;
  try
    Proc := TFPQueryImageListProc(GetProcAddress(M, 'HIMAGELIST_QueryInterface'));
    if Assigned(Proc) then Result := Proc(List,IID,Obj);
  finally
    FreeLibrary(M);
  end;
end;

function FileIconSizeAtIndex(AIndex: Integer): Integer;
begin
  Result := FileIconSizes[EnsureRange(AIndex, Low(FileIconSizes), High(FileIconSizes))];
end;

function FileIconSizeIndex(AValue: Integer): Integer;
var I: Integer;
begin
  Result := 0;
  for I := Low(FileIconSizes) to High(FileIconSizes) do
    if FileIconSizes[I] = AValue then Exit(I);
end;

function NormalizeFileIconSize(AValue: Integer): Integer;
begin
  Result := FileIconSizeAtIndex(FileIconSizeIndex(AValue));
end;

constructor TShellIconState.Create;
begin
  inherited;
  IndexMap := TDictionary<Integer,Integer>.Create;
  ReverseMap := TList<Integer>.Create;
end;

destructor TShellIconState.Destroy;
begin
  ReverseMap.Free;
  IndexMap.Free;
  inherited;
end;

// Die kleinste ausreichend grosse Windows-Bildliste bevorzugen.
// Shell-Index bleibt in allen Systemgroessen gleich.
function BestShellImageList(APixels: Integer): IFPImageList;
const Kinds: array[0..3] of Integer = (1, 0, 2, 4); // SMALL,LARGE,EXTRALARGE,JUMBO
var I, X, Y, Best, Score: Integer; Candidate: IFPImageList;
begin
  Result := nil;
  Best := MaxInt;
  for I := Low(Kinds) to High(Kinds) do
  begin
    Candidate := nil;
    if FPGetShellImageList(Kinds[I], FP_IID_ImageList, Candidate) < 0 then Continue;
    if not Assigned(Candidate) then Continue;
    if Candidate.GetIconSize(X,Y) < 0 then Continue;
    if X < APixels then Score := 10000 + APixels-X else Score := X-APixels;
    if Score < Best then
    begin
      Best := Score;
      Result := Candidate;
    end;
    if Score < 10000 then Break;
  end;
end;

function ScaledListIcon(ASource: IFPImageList; AOriginal: HIMAGELIST;
  AIndex, APixels: Integer): HICON;
var H, Scaled: HICON;
begin
  Result := 0;
  H := 0;
  if Assigned(ASource) then
    if ASource.GetIcon(AIndex, ILD_TRANSPARENT, H) < 0 then H := 0;
  if (H = 0) and (AOriginal <> 0) then
    H := ImageList_GetIcon(AOriginal, AIndex, ILD_TRANSPARENT);
  if H = 0 then Exit;
  Scaled := HICON(CopyImage(H, IMAGE_ICON, APixels, APixels, 0));
  if (Scaled <> 0) and (Scaled <> H) then
  begin
    DestroyIcon(H);
    Result := Scaled;
  end
  else Result := H;
end;

function CacheShellIcon(S: TShellIconState; AIndex: Integer): Integer;
const MaxCachedIcons = 256;
var H: HICON; Slot, OldIndex: Integer;
begin
  if AIndex < 0 then Exit(AIndex);
  if S.IndexMap.TryGetValue(AIndex, Result) then Exit;
  Result := -1;
  H := ScaledListIcon(S.Source, S.Original, AIndex, S.PixelSize);
  if H = 0 then Exit;
  try
    // Nur sichtbare/benutzte Icons, maximal 256 pro Liste. Die ersten
    // Eintraege gehoeren den Overlays und werden nicht recycelt.
    if S.ReverseMap.Count < MaxCachedIcons then
    begin
      Result := ImageList_AddIcon(S.PrivateList,H);
      if Result >= 0 then
      begin
        while S.ReverseMap.Count <= Result do S.ReverseMap.Add(-1);
        S.ReverseMap[Result] := AIndex;
      end;
    end
    else
    begin
      Slot := EnsureRange(S.NextRecycle,S.FirstDynamicIndex,S.ReverseMap.Count-1);
      OldIndex := S.ReverseMap[Slot];
      Result := ImageList_ReplaceIcon(S.PrivateList,Slot,H);
      if Result >= 0 then
      begin
        S.IndexMap.Remove(OldIndex);
        S.ReverseMap[Slot] := AIndex;
        S.NextRecycle := Slot+1;
        if S.NextRecycle >= S.ReverseMap.Count then S.NextRecycle := S.FirstDynamicIndex;
      end;
    end;
    if Result >= 0 then S.IndexMap.AddOrSetValue(AIndex,Result);
  finally
    DestroyIcon(H);
  end;
end;

procedure RecalculateNativeListMetrics(Wnd: HWND);
var FontHandle: LRESULT;
begin
  if Wnd = 0 then Exit;
  FontHandle := SendMessage(Wnd,WM_GETFONT,0,0);
  // Ein identischer WM_SETFONT reicht bei kleiner werdenden Symbolen
  // nicht immer. Einen echten Wechsel ausloesen und exakt zuruecksetzen.
  // Keine VCL-Fontzuweisung und kein RecreateWnd.
  if FontHandle <> 0 then
    SendMessage(Wnd,WM_SETFONT,0,0);
  SendMessage(Wnd,WM_SETFONT,WPARAM(FontHandle),0);
end;

procedure ReleaseShellIcons(Wnd: HWND; S: TShellIconState);
var OldDisplay: HIMAGELIST;
begin
  OldDisplay := S.Display;
  S.Display := 0;
  if (OldDisplay <> 0) and
     (HIMAGELIST(SendMessage(Wnd, LVM_GETIMAGELIST, LVSIL_SMALL, 0)) = OldDisplay) and
     (OldDisplay <> S.Original) then
    SendMessage(Wnd, LVM_SETIMAGELIST, LVSIL_SMALL, LPARAM(S.Original));
  if S.PrivateList <> 0 then ImageList_Destroy(S.PrivateList);
  S.PrivateList := 0;
  S.Source := nil;
  S.IndexMap.Clear;
  S.ReverseMap.Clear;
  S.FirstDynamicIndex := 0;
  S.NextRecycle := 0;
end;

procedure QueueShellIcons(Wnd: HWND; S: TShellIconState);
begin
  if not S.Pending and not S.Busy then
    S.Pending := PostMessage(Wnd, WM_FP_SHELLICONS, 0, 0);
end;

procedure RefreshShellIcons(Wnd: HWND; S: TShellIconState);
var OriginalCOM: IFPImageList; X,Y,DPI,I,Index,Mapped: Integer;
    Info: TSHFileInfo; ShellDefault: HIMAGELIST;
begin
  if S.Busy then Exit;
  S.Pending := False;
  S.Busy := True;
  try
    ReleaseShellIcons(Wnd, S);
    S.Original := HIMAGELIST(SendMessage(Wnd, LVM_GETIMAGELIST, LVSIL_SMALL, 0));
    if (S.Original = 0) or (S.LogicalSize = 16) then Exit;
    DPI := GetDpiForWindow(Wnd);
    if DPI <= 0 then DPI := 96;
    S.PixelSize := MulDiv(S.LogicalSize,DPI,96);
    if not ImageList_GetIconSize(S.Original,X,Y) then Exit;
    if (X = S.PixelSize) and (Y = S.PixelSize) then Exit;
    OriginalCOM := nil;
    FPQueryImageList(S.Original, FP_IID_ImageList, OriginalCOM);
    // Nur bei bekannter Original-Systembildliste die groessere Shell-
    // Quelle verwenden; bei fremden LMD-Listen zwingend Originalindizes.
    FillChar(Info,SizeOf(Info),0);
    ShellDefault := HIMAGELIST(SHGetFileInfo(PChar('folder'),
      FILE_ATTRIBUTE_DIRECTORY,Info,SizeOf(Info),
      SHGFI_SYSICONINDEX or SHGFI_SMALLICON or SHGFI_USEFILEATTRIBUTES));
    if S.Original = ShellDefault then
    begin
      // Falls der optionale ComCtl32-Export fehlt, die bekannte
      // Systembildliste ueber die ebenfalls optionale Shell-API beziehen.
      if not Assigned(OriginalCOM) then
        FPGetShellImageList(1,FP_IID_ImageList,OriginalCOM); // SHIL_SMALL
      S.Source := BestShellImageList(S.PixelSize);
    end
    else S.Source := OriginalCOM;
    if Assigned(S.Source) and (S.Original = ShellDefault) and
       (S.Source.GetIconSize(X,Y) >= 0) and (X = S.PixelSize) and (Y = S.PixelSize) then
    begin
      // Exakt passende Systemgroesse: native Zeichnung ohne eigenen Cache.
      S.Display := HIMAGELIST(Pointer(S.Source));
      SendMessage(Wnd,LVM_SETIMAGELIST,LVSIL_SMALL,LPARAM(S.Display));
      Exit;
    end;
    // Nur OwnerData-Listen liefern die Quellindizes ueber GETDISPINFO.
    if (GetWindowLong(Wnd,GWL_STYLE) and LVS_OWNERDATA) = 0 then Exit;
    // Ohne IImageList-Zugriff waere die Overlay-Zuordnung nicht sicher.
    if not Assigned(OriginalCOM) then Exit;
    S.PrivateList := ImageList_Create(S.PixelSize,S.PixelSize,ILC_COLOR32 or ILC_MASK,16,16);
    if S.PrivateList = 0 then Exit;
    // Vorhandene Shell-Overlays (Verknuepfung, Status usw.) in denselben
    // Slots registrieren; die Zustandsbits der ListItems bleiben erhalten.
    if Assigned(OriginalCOM) then
      for I := 1 to 15 do
      begin
        Index := -1;
        if (OriginalCOM.GetOverlayImage(I,Index) >= 0) and (Index >= 0) then
        begin
          Mapped := CacheShellIcon(S,Index);
          if Mapped >= 0 then ImageList_SetOverlayImage(S.PrivateList,Mapped,I);
        end;
      end;
    S.FirstDynamicIndex := S.ReverseMap.Count;
    S.NextRecycle := S.FirstDynamicIndex;
    S.Display := S.PrivateList;
    SendMessage(Wnd,LVM_SETIMAGELIST,LVSIL_SMALL,LPARAM(S.Display));
  finally
    // Auch nach einer kleineren Bildliste die native Zeilenhoehe
    // ausdruecklich neu ermitteln lassen.
    RecalculateNativeListMetrics(Wnd);
    if (S.Display <> 0) and
       (HIMAGELIST(SendMessage(Wnd,LVM_GETIMAGELIST,LVSIL_SMALL,0)) <> S.Display) then
      SendMessage(Wnd,LVM_SETIMAGELIST,LVSIL_SMALL,LPARAM(S.Display));
    S.Busy := False;
    InvalidateRect(Wnd,nil,False);
  end;
end;

function ShellIconProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  ALParam: LPARAM; SubclassID, RefData: NativeUInt): LRESULT; stdcall;
var S: TShellIconState; Data: NativeUInt;
begin
  S := TShellIconState(Pointer(RefData));
  if (Msg = WM_DESTROY) or (Msg = WM_NCDESTROY) then
  begin
    S.Busy := True;
    ReleaseShellIcons(Wnd,S);
    SortRemoveSubclass(Wnd,ShellIconProc,SubclassID);
    S.Free;
    Result := SortDefSubclass(Wnd,Msg,WParam,ALParam);
    Exit;
  end;
  if S.Busy then
  begin
    Result := SortDefSubclass(Wnd,Msg,WParam,ALParam);
    Exit;
  end;
  if Msg = WM_FP_SHELLICONS then
  begin
    if S.Pending then
    begin
      S.Pending := False;
      RefreshShellIcons(Wnd,S);
    end;
    Result := 0;
    Exit;
  end;
  if (Msg = LVM_SETIMAGELIST) and (WParam = LVSIL_SMALL) then
  begin
    if (S.Display <> 0) and (HIMAGELIST(ALParam) = S.Display) then
    begin
      Result := SortDefSubclass(Wnd,Msg,WParam,ALParam);
      Exit;
    end;
    // LMD weist bei Refreshs oft dasselbe Quellhandle erneut zu. Die
    // gewaehlte Groesse dann nicht kurzzeitig durch Standard ersetzen.
    if (S.Display <> 0) and (HIMAGELIST(ALParam) = S.Original) and
       (HIMAGELIST(SendMessage(Wnd,LVM_GETIMAGELIST,LVSIL_SMALL,0)) = S.Display) then
    begin
      Result := LRESULT(S.Original);
      Exit;
    end;
    // Eine wirklich neue Quellbildliste uebernehmen; nie unsere
    // private Liste als fremden Rueckgabewert zurueckgeben.
    S.Busy := True;
    try
      ReleaseShellIcons(Wnd,S);
      Result := SortDefSubclass(Wnd,Msg,WParam,ALParam);
      S.Original := HIMAGELIST(ALParam);
    finally
      S.Busy := False;
    end;
    QueueShellIcons(Wnd,S);
    Exit;
  end;
  Result := SortDefSubclass(Wnd,Msg,WParam,ALParam);
  if Msg = $02E3 then // WM_DPICHANGED_AFTERPARENT
  begin
    Data := 0;
    if SortGetSubclass(Wnd,ShellIconProc,SubclassID,Data) and (Data = RefData) then
      QueueShellIcons(Wnd,S);
  end;
end;

procedure SetNativeShellIconSize(AWnd: HWND; ASize: Integer);
var Data: NativeUInt; S: TShellIconState;
begin
  if AWnd = 0 then Exit;
  ASize := NormalizeFileIconSize(ASize);
  Data := 0;
  if SortGetSubclass(AWnd,ShellIconProc,ShellIconSubclassID,Data) then
  begin
    S := TShellIconState(Pointer(Data));
    if S.LogicalSize = ASize then
    begin
      if S.Pending or ((S.Display <> 0) and
        (HIMAGELIST(SendMessage(AWnd,LVM_GETIMAGELIST,LVSIL_SMALL,0)) <> S.Display)) then
        RefreshShellIcons(AWnd,S);
      Exit;
    end;
    S.LogicalSize := ASize;
    if ASize = 16 then
    begin
      S.Busy := True;
      S.Pending := False;
      ReleaseShellIcons(AWnd,S);
      RecalculateNativeListMetrics(AWnd);
      SortRemoveSubclass(AWnd,ShellIconProc,ShellIconSubclassID);
      S.Free;
      InvalidateRect(AWnd,nil,False);
    end
    else RefreshShellIcons(AWnd,S);
    Exit;
  end;
  // 16 ist der unveraenderte native Standard: kein Hook/Cache.
  if ASize = 16 then Exit;
  S := TShellIconState.Create;
  S.LogicalSize := ASize;
  if SortSetSubclass(AWnd,ShellIconProc,ShellIconSubclassID,NativeUInt(S)) then
    RefreshShellIcons(AWnd,S)
  else S.Free;
end;

procedure MapNativeShellIcon(AWnd: HWND; var Msg: TMessage);
var Data: NativeUInt; S: TShellIconState; D: PFPListDispInfo;
begin
  if (Msg.Msg <> CN_NOTIFY) or (Msg.LParam = 0) then Exit;
  D := PFPListDispInfo(Msg.LParam);
  if (D^.hdr.hwndFrom <> AWnd) or
     ((D^.hdr.code <> LVN_GETDISPINFOA) and (D^.hdr.code <> LVN_GETDISPINFOW)) or
     ((D^.item.mask and LVIF_IMAGE) = 0) or (D^.item.iImage < 0) then Exit;
  Data := 0;
  if not SortGetSubclass(AWnd,ShellIconProc,ShellIconSubclassID,Data) then Exit;
  S := TShellIconState(Pointer(Data));
  if (S.PrivateList = 0) or (S.Display <> S.PrivateList) then Exit;
  D^.item.iImage := CacheShellIcon(S,D^.item.iImage);
  // Den kompakten Cacheindex nie als urspruenglichen Shellindex merken.
  D^.item.mask := D^.item.mask and not LVIF_DI_SETITEM;
end;

// Eine eigene, leere State-ImageList vergroessert ausschliesslich die
// native Zeilenhoehe. Die Shell-/Archiv-SmallImages bleiben unangetastet.
// Pro HWND ein kleiner Zustand; kein Zeichnen oder Messen pro Datei.
const
  RowSpacingSubclassID = $F64030;
  WM_FP_ROWSPACING = WM_APP + 313;

type
  PRowSpacingState = ^TRowSpacingState;
  TRowSpacingState = record
    Extra: Integer;
    BaseHeight, BasePPI: Integer;
    BaseFont: LRESULT;
    BaseSmallList: HIMAGELIST;
    Spacer: HIMAGELIST;
    Busy, Pending, NeedRows: Boolean;
  end;

procedure QueueRowSpacing(Wnd: HWND; S: PRowSpacingState);
begin
  if not S^.Pending and not S^.Busy then
    S^.Pending := PostMessage(Wnd, WM_FP_ROWSPACING, 0, 0);
end;

function CreateRowSpacer(AHeight: Integer): HIMAGELIST;
var B: Vcl.Graphics.TBitmap;
begin
  Result := ImageList_Create(1,Max(1,AHeight),ILC_COLOR32 or ILC_MASK,1,1);
  if Result = 0 then Exit;
  // Eine tatsaechlich vorhandene transparente Grafik: leere Bildlisten
  // werden von einigen Common-Controls-Versionen bei der Groessen-
  // berechnung ignoriert, insbesondere nach dem Verkleinern.
  B := Vcl.Graphics.TBitmap.Create;
  try
    B.PixelFormat := pf24bit;
    B.SetSize(1,Max(1,AHeight));
    B.Canvas.Brush.Color := clFuchsia;
    B.Canvas.FillRect(Rect(0,0,B.Width,B.Height));
    if ImageList_AddMasked(Result,B.Handle,ColorToRGB(clFuchsia)) < 0 then
    begin
      ImageList_Destroy(Result);
      Result := 0;
    end;
  finally
    B.Free;
  end;
end;

procedure ReleaseRowSpacer(Wnd: HWND; S: PRowSpacingState;
  ResetMetrics: Boolean = True);
var OldSpacer, Neutral: HIMAGELIST;
begin
  OldSpacer := S^.Spacer;
  if OldSpacer = 0 then Exit;
  S^.Spacer := 0;
  if HIMAGELIST(SendMessage(Wnd, LVM_GETIMAGELIST, LVSIL_STATE, 0)) = OldSpacer then
  begin
    // Ein NULL-Handle allein kann die zuletzt verwendete State-Bildhoehe
    // im nativen ListView stehen lassen. Zuerst eine echte, minimale
    // Bildliste zuweisen, damit auch die gespeicherten Masse schrumpfen.
    Neutral := 0;
    if ResetMetrics then
      Neutral := CreateRowSpacer(1);
    try
      if Neutral <> 0 then
        SendMessage(Wnd, LVM_SETIMAGELIST, LVSIL_STATE, LPARAM(Neutral));
      SendMessage(Wnd, LVM_SETIMAGELIST, LVSIL_STATE, 0);
    finally
      if Neutral <> 0 then ImageList_Destroy(Neutral);
    end;
    if ResetMetrics then RecalculateNativeListMetrics(Wnd);
  end;
  ImageList_Destroy(OldSpacer);
end;

function NativeRowHeight(Wnd: HWND): Integer;
var R, Adjacent: TRect; Index, Count, Other: Integer;
begin
  Result := 0;
  Count := Integer(SendMessage(Wnd,LVM_GETITEMCOUNT,0,0));
  if Count <= 0 then Exit;
  Index := EnsureRange(Integer(SendMessage(Wnd,LVM_GETTOPINDEX,0,0)),0,Count-1);
  R := Default(TRect);
  R.Left := LVIR_BOUNDS;
  if SendMessage(Wnd,LVM_GETITEMRECT,WPARAM(Index),LPARAM(@R)) = 0 then Exit;
  Result := Max(0,R.Bottom-R.Top);
  // Wirklicher Zeilenabstand: Abstand zweier Zeilenoberkanten. Die
  // Bounds eines Einzelitems koennen theoretisch nur Text/Icon umfassen.
  if Count > 1 then
  begin
    if Index < Count-1 then Other := Index+1 else Other := Index-1;
    Adjacent := Default(TRect);
    Adjacent.Left := LVIR_BOUNDS;
    if SendMessage(Wnd,LVM_GETITEMRECT,WPARAM(Other),LPARAM(@Adjacent)) <> 0 then
      if Adjacent.Top <> R.Top then Result := Abs(Adjacent.Top-R.Top);
  end;
end;

procedure RebuildNativeReportGeometry(Wnd: HWND);
const
  FP_LVM_SETVIEW = LVM_FIRST + 142;
  FP_LVM_GETVIEW = LVM_FIRST + 143;
  FP_VIEW_DETAILS = 1;
  FP_VIEW_LIST = 3;
var TopIndex, NewTop, HPos, NewHPos, H, DeltaY: Integer;
    SI: TScrollInfo;
    WasVisible: Boolean;
begin
  // Nur bei nachgewiesenem falschem Zeilenmass. Der native Layoutwechsel
  // bleibt am selben HWND; keine Shell-Navigation, keine Sortierung, keine
  // Aenderung von Selektion oder Fokus.
  if SendMessage(Wnd,FP_LVM_GETVIEW,0,0) <> FP_VIEW_DETAILS then Exit;
  TopIndex := Max(0,Integer(SendMessage(Wnd,LVM_GETTOPINDEX,0,0)));
  SI := Default(TScrollInfo);
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_POS;
  HPos := 0;
  if GetScrollInfo(Wnd,SB_HORZ,SI) then HPos := SI.nPos;
  WasVisible := IsWindowVisible(Wnd) and (GetProp(Wnd,PChar('SysSetRedraw')) = 0);
  if WasVisible then SendMessage(Wnd,WM_SETREDRAW,0,0);
  try
    if SendMessage(Wnd,FP_LVM_SETVIEW,FP_VIEW_LIST,0) = 1 then
    begin
      SendMessage(Wnd,FP_LVM_SETVIEW,FP_VIEW_DETAILS,0);
      // Zur Sicherheit den urspruenglichen Report-Stil beibehalten, auch
      // falls der native Rueckwechsel wider Erwarten abgelehnt wird.
      if SendMessage(Wnd,FP_LVM_GETVIEW,0,0) <> FP_VIEW_DETAILS then
        SetWindowLong(Wnd,GWL_STYLE,
          (GetWindowLong(Wnd,GWL_STYLE) and not LVS_TYPEMASK) or LVS_REPORT);
      NewTop := Max(0,Integer(SendMessage(Wnd,LVM_GETTOPINDEX,0,0)));
      H := NativeRowHeight(Wnd);
      DeltaY := (TopIndex-NewTop)*H;
      NewHPos := 0;
      SI.fMask := SIF_POS;
      if GetScrollInfo(Wnd,SB_HORZ,SI) then NewHPos := SI.nPos;
      if (HPos <> NewHPos) or (DeltaY <> 0) then
        SendMessage(Wnd,LVM_SCROLL,WPARAM(HPos-NewHPos),LPARAM(DeltaY));
    end;
  finally
    if WasVisible then
    begin
      SendMessage(Wnd,WM_SETREDRAW,1,0);
      InvalidateRect(Wnd,nil,False);
      if ListView_GetHeader(Wnd) <> 0 then InvalidateRect(ListView_GetHeader(Wnd),nil,False);
    end;
  end;
end;

function RowBaselineMatches(Wnd: HWND; S: PRowSpacingState): Boolean;
var DPI: Integer;
begin
  DPI := GetDpiForWindow(Wnd);
  if DPI <= 0 then DPI := 96;
  Result := (S^.BaseHeight > 0) and (S^.BasePPI = DPI) and
    (S^.BaseFont = SendMessage(Wnd,WM_GETFONT,0,0)) and
    (S^.BaseSmallList = HIMAGELIST(SendMessage(Wnd,LVM_GETIMAGELIST,LVSIL_SMALL,0)));
end;

procedure RefreshRowSpacing(Wnd: HWND; S: PRowSpacingState; RepairView: Boolean = False);
var BaseHeight, TargetHeight, ActualHeight, ImageHeight, Delta, DPI: Integer;
    H: HIMAGELIST;
begin
  if S^.Busy then Exit;
  S^.Pending := False;
  S^.Busy := True;
  try
    ReleaseRowSpacer(Wnd, S);
    S^.NeedRows := False;
    if S^.Extra = 0 then Exit;
    if (GetWindowLong(Wnd, GWL_STYLE) and LVS_TYPEMASK) <> LVS_REPORT then Exit;
    // Niemals vorhandene Statusbilder/Checkboxen zerstoeren oder ersetzen.
    if SendMessage(Wnd, LVM_GETIMAGELIST, LVSIL_STATE, 0) <> 0 then Exit;
    if (SendMessage(Wnd, LVM_GETEXTENDEDLISTVIEWSTYLE, 0, 0) and LVS_EX_CHECKBOXES) <> 0 then Exit;
    BaseHeight := NativeRowHeight(Wnd);
    if BaseHeight <= 0 then
    begin
      S^.NeedRows := True;
      Exit;
    end;
    DPI := GetDpiForWindow(Wnd);
    if DPI <= 0 then DPI := 96;
    // Gleiche Schrift und Symbolgroesse: eine ggf. noch im nativen
    // Cache verbliebene Zusatzhoehe niemals wieder als Basis addieren.
    if RowBaselineMatches(Wnd,S) then
    begin
      if RepairView and (BaseHeight <> S^.BaseHeight) then
      begin
        RebuildNativeReportGeometry(Wnd);
        BaseHeight := NativeRowHeight(Wnd);
      end;
      if BaseHeight <= 0 then BaseHeight := S^.BaseHeight
      else BaseHeight := Min(BaseHeight,S^.BaseHeight);
    end;
    S^.BaseHeight := BaseHeight;
    S^.BasePPI := DPI;
    S^.BaseFont := SendMessage(Wnd, WM_GETFONT, 0, 0);
    S^.BaseSmallList := HIMAGELIST(SendMessage(Wnd, LVM_GETIMAGELIST, LVSIL_SMALL, 0));
    TargetHeight := BaseHeight + MulDiv(S^.Extra, DPI, 96);
    ImageHeight := TargetHeight;
    H := CreateRowSpacer(ImageHeight);
    if H = 0 then Exit;
    S^.Spacer := H;
    SendMessage(Wnd, LVM_SETIMAGELIST, LVSIL_STATE, LPARAM(H));
    // Je nach Common-Controls-Version kann ein nativer Rand hinzukommen.
    // Einmalig auf die tatsaechliche Zeilenhoehe kalibrieren.
    ActualHeight := NativeRowHeight(Wnd);
    if (ActualHeight > 0) and (ActualHeight <> TargetHeight) then
    begin
      Delta := TargetHeight - ActualHeight;
      ReleaseRowSpacer(Wnd, S);
      H := CreateRowSpacer(Max(1,ImageHeight+Delta));
      if H <> 0 then
      begin
        S^.Spacer := H;
        SendMessage(Wnd, LVM_SETIMAGELIST, LVSIL_STATE, LPARAM(H));
      end;
    end;
    // Bei expliziter Einstellung auch die Verkleinerung kontrollieren.
    // Eine reine Invalidierung der Liste setzt die Zeilenmaße nicht neu.
    ActualHeight := NativeRowHeight(Wnd);
    if RepairView and (ActualHeight > 0) and (ActualHeight <> TargetHeight) then
      RebuildNativeReportGeometry(Wnd);
  finally
    S^.Busy := False;
    InvalidateRect(Wnd,nil,False);
  end;
end;

function RowSpacingProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  ALParam: LPARAM; SubclassID, RefData: NativeUInt): LRESULT; stdcall;
var S: PRowSpacingState; Data: NativeUInt;
begin
  S := PRowSpacingState(Pointer(RefData));
  if (Msg = WM_DESTROY) or (Msg = WM_NCDESTROY) then
  begin
    S^.Busy := True;
    ReleaseRowSpacer(Wnd, S, False);
    SortRemoveSubclass(Wnd, RowSpacingProc, SubclassID);
    Dispose(S);
    Result := SortDefSubclass(Wnd, Msg, WParam, ALParam);
    Exit;
  end;
  if S^.Busy then
  begin
    Result := SortDefSubclass(Wnd, Msg, WParam, ALParam);
    Exit;
  end;
  if Msg = WM_FP_ROWSPACING then
  begin
    if S^.Pending then
    begin
      S^.Pending := False;
      RefreshRowSpacing(Wnd, S);
    end;
    Result := 0;
    Exit;
  end;
  // Scrollen, Zeichnen und Tastatur unveraendert weiterreichen. Bei
  // solchen Nachrichten kann die Liste innerhalb des Handlers verschwinden.
  case Msg of
    WM_SETFONT, $02E3, WM_THEMECHANGED, LVM_SETIMAGELIST,
    LVM_SETITEMCOUNT, LVM_INSERTITEMA, LVM_INSERTITEMW: ;
  else
    Result := SortDefSubclass(Wnd, Msg, WParam, ALParam);
    Exit;
  end;
  // Bei einer fremden State-ImageList zuerst unsere eigene abmelden.
  if (Msg = LVM_SETIMAGELIST) and (WParam = LVSIL_STATE) and
     (S^.Spacer <> 0) and (HIMAGELIST(ALParam) <> S^.Spacer) then
  begin
    if (ALParam = 0) and (S^.Extra > 0) and
       (HIMAGELIST(SendMessage(Wnd,LVM_GETIMAGELIST,LVSIL_STATE,0)) = S^.Spacer) then
    begin
      // Die Original-State-Liste war leer. LMDs redundantes Setzen
      // von NULL darf den aktiven Benutzerabstand nicht aufheben.
      Result := 0;
      Exit;
    end;
    S^.Busy := True;
    try
      ReleaseRowSpacer(Wnd, S);
    finally
      S^.Busy := False;
    end;
  end;
  Result := SortDefSubclass(Wnd, Msg, WParam, ALParam);
  Data := 0;
  if not SortGetSubclass(Wnd, RowSpacingProc, SubclassID, Data) then Exit;
  if Data <> RefData then Exit;
  if S^.Extra = 0 then Exit;
  case Msg of
    WM_SETFONT, $02E3, WM_THEMECHANGED:
      QueueRowSpacing(Wnd, S);
    LVM_SETIMAGELIST:
      if (WParam = LVSIL_SMALL) or (WParam = LVSIL_STATE) then
        QueueRowSpacing(Wnd, S);
    LVM_SETITEMCOUNT, LVM_INSERTITEMA, LVM_INSERTITEMW:
      if S^.NeedRows then QueueRowSpacing(Wnd, S);
  end;
end;

procedure SetNativeListRowSpacing(AWnd: HWND; AValue: Integer; AImmediate: Boolean);
var Data: NativeUInt; S: PRowSpacingState; ActualHeight: Integer;
begin
  if AWnd = 0 then Exit;
  AValue := EnsureRange(AValue, 0, 10);
  Data := 0;
  if SortGetSubclass(AWnd, RowSpacingProc, RowSpacingSubclassID, Data) then
  begin
    S := PRowSpacingState(Pointer(Data));
    if S^.Extra = AValue then
    begin
      if AImmediate and S^.Pending then RefreshRowSpacing(AWnd,S,True);
      if not (AImmediate and (AValue = 0) and RowBaselineMatches(AWnd,S) and
         (NativeRowHeight(AWnd) > 0) and (NativeRowHeight(AWnd) <> S^.BaseHeight)) then Exit;
    end;
    S^.Extra := AValue;
    S^.Pending := False;
    if AValue = 0 then
    begin
      S^.Busy := True;
      try
        ReleaseRowSpacer(AWnd, S);
        // Falls der native Cache trotz geloeschter State-Liste noch
        // zu gross ist, die Report-Geometrie am gleichen HWND erneuern.
        // Danach erst die Basis aufgeben, wenn 0 wirklich erreicht ist.
        if AImmediate and RowBaselineMatches(AWnd,S) and
           (SendMessage(AWnd,LVM_GETIMAGELIST,LVSIL_STATE,0) = 0) and
           (NativeRowHeight(AWnd) <> S^.BaseHeight) and
           (NativeRowHeight(AWnd) > 0) then
          RebuildNativeReportGeometry(AWnd);
      finally
        S^.Busy := False;
      end;
      S^.NeedRows := False;
      ActualHeight := NativeRowHeight(AWnd);
      if not RowBaselineMatches(AWnd,S) or (ActualHeight = S^.BaseHeight) then
      begin
        SortRemoveSubclass(AWnd, RowSpacingProc, RowSpacingSubclassID);
        Dispose(S);
      end;
      // Falls 0 noch nicht messbar ist, die urspruengliche Basishoehe
      // bis zum naechsten expliziten Wechsel/Destroy behalten. Keine
      // erneute Addition auf einen eventuell veralteten nativen Cache.
      InvalidateRect(AWnd, nil, False);
    end
    else if AImmediate then RefreshRowSpacing(AWnd, S, True)
    else QueueRowSpacing(AWnd, S);
    Exit;
  end;
  // Standard 0: kein Hook, keine Hilfsbildliste.
  if AValue = 0 then Exit;
  New(S);
  S^ := Default(TRowSpacingState);
  S^.Extra := AValue;
  if SortSetSubclass(AWnd, RowSpacingProc, RowSpacingSubclassID, NativeUInt(S)) then
  begin
    if AImmediate then RefreshRowSpacing(AWnd, S, True)
    else QueueRowSpacing(AWnd, S);
  end
  else Dispose(S);
end;

procedure TZipSelectionList.CreateWnd;
begin
  FSelectedPaintIndex := -1;
  inherited;
  // Wie in den normalen Dateifenstern: kein Explorer-Hover. Einmal
  // pro HWND, auch nach einer Neuerstellung (z.B. bei DPI-Wechsel).
  ZipSetWindowTheme(Handle, PWideChar(#0), PWideChar(#0));
  SendMessage(Handle, LVM_SETEXTENDEDLISTVIEWSTYLE, ZipHoverStyles, 0);
  SendMessage(Handle, LVM_FIRST + 60, High(NativeUInt), 0); // LVM_SETHOTITEM
  SetNativeListRowSpacing(Handle, FExtraRowSpacing);
end;

procedure TZipSelectionList.SetExtraRowSpacing(AValue: Integer);
begin
  FExtraRowSpacing := EnsureRange(AValue, 0, 10);
  if HandleAllocated then SetNativeListRowSpacing(Handle, FExtraRowSpacing, True);
end;

procedure TFreePDFZipList.SetExtraRowSpacing(AValue: Integer);
begin
  if Assigned(List) then TZipSelectionList(List).SetExtraRowSpacing(AValue);
end;

function SortHeaderProc(Wnd: HWND; Msg: UINT; WParam: WPARAM;
  ALParam: LPARAM; SubclassID, RefData: NativeUInt): LRESULT; stdcall;
var DC: HDC; R, Client: TRect; Col, DPI, X, Y, W, V, Saved: Integer;
    P: array[0..2] of TPoint; B: HBRUSH;
begin
  if Msg = WM_NCDESTROY then
    SortRemoveSubclass(Wnd, SortHeaderProc, SubclassID);
  Result := SortDefSubclass(Wnd, Msg, WParam, ALParam);
  if (Msg <> WM_PAINT) and (Msg <> WM_PRINTCLIENT) then Exit;
  Col := Integer(RefData and $FF) - 1;
  DPI := Integer(RefData shr 9);
  if (Col < 0) or (DPI <= 0) then Exit;
  if SendMessage(Wnd, HDM_GETITEMRECT, Col, LPARAM(@R)) = 0 then Exit;
  GetClientRect(Wnd, Client);
  W := MulDiv(4, DPI, 96); V := MulDiv(3, DPI, 96);
  if (R.Right-R.Left < 4*W) or (R.Bottom-R.Top < 2*V+2) then Exit;
  X := R.Right - MulDiv(12, DPI, 96); Y := (R.Top+R.Bottom) div 2;
  if (X-W < Client.Left) or (X+W >= Client.Right) then Exit;
  if (RefData and $100) <> 0 then
  begin P[0] := Point(X-W,Y+V); P[1] := Point(X,Y-V); P[2] := Point(X+W,Y+V); end
  else
  begin P[0] := Point(X-W,Y-V); P[1] := Point(X,Y+V); P[2] := Point(X+W,Y-V); end;
  if Msg = WM_PRINTCLIENT then DC := HDC(WParam) else DC := GetDC(Wnd);
  if DC = 0 then Exit;
  try
    Saved := SaveDC(DC);
    if Saved = 0 then Exit;
    B := CreateSolidBrush(RGB(64,64,64));
    try
      if B = 0 then Exit;
      IntersectClipRect(DC,R.Left,R.Top,R.Right,R.Bottom);
      SelectObject(DC, GetStockObject(NULL_PEN));
      SelectObject(DC, B);
      Winapi.Windows.Polygon(DC, P[0], 3);
    finally
      RestoreDC(DC,Saved);
      if B <> 0 then DeleteObject(B);
    end;
  finally
    if Msg = WM_PAINT then ReleaseDC(Wnd,DC);
  end;
end;

procedure DrawSortHeader(AList: TWinControl; AColumn: Integer; AAscending: Boolean; var Msg: TMessage);
var H: HWND; Data, OldData: NativeUInt;
begin
  if (Msg.Msg <> WM_PAINT) and (Msg.Msg <> WM_NOTIFY) and
     (Msg.Msg <> CN_NOTIFY) then Exit;
  if not AList.HandleAllocated then Exit;
  // Listeneigene Daten-/Zeichennachrichten aendern weder Header noch
  // Sortierrichtung. Den Header nicht pro sichtbarer Zelle abfragen.
  // Auswahl- und sonstige Benachrichtigungen bleiben unveraendert.
  if Msg.Msg <> WM_PAINT then
    if Msg.LParam <> 0 then
      if PNMHdr(Msg.LParam)^.hwndFrom = AList.Handle then
        if (PNMHdr(Msg.LParam)^.code = NM_CUSTOMDRAW) or
           (PNMHdr(Msg.LParam)^.code = LVN_GETDISPINFOA) or
           (PNMHdr(Msg.LParam)^.code = LVN_GETDISPINFOW) or
           (PNMHdr(Msg.LParam)^.code = LVN_ODCACHEHINT) then Exit;
  H := ListView_GetHeader(AList.Handle);
  if H = 0 then Exit;
  if (AColumn < 0) or (AColumn > 254) then Exit;
  Data := (NativeUInt(AList.CurrentPPI) shl 9) or NativeUInt(AColumn+1);
  if AAscending then Data := Data or $100;
  if SortGetSubclass(H, SortHeaderProc, $F64004, OldData) then
    if OldData = Data then Exit;
  if SortSetSubclass(H, SortHeaderProc, $F64004, Data) then
    InvalidateRect(H, nil, False);
end;

procedure TZipSelectionList.WndProc(var Message: TMessage);
var CD: PNMLVCustomDraw;
begin
  // Nur HotTrack-Zustaende unterbinden; Auswahl, Fokus und Drag&Drop
  // sowie alle anderen Extended Styles unveraendert weiterreichen.
  // Keine zusaetzliche Maus-, Timer- oder Paint-Abfrage erforderlich.
  case Message.Msg of
    LVM_SETEXTENDEDLISTVIEWSTYLE:
      Message.LParam := Message.LParam and not NativeInt(ZipHoverStyles);
    LVM_FIRST + 60: // LVM_SETHOTITEM
      Message.WParam := High(NativeUInt);
    CN_NOTIFY:
      if (Message.LParam <> 0) and HandleAllocated then
        if (PNMHdr(Message.LParam)^.code = NM_CUSTOMDRAW) and
           (PNMHdr(Message.LParam)^.hwndFrom = Handle) then
        begin
          CD := PNMLVCustomDraw(Message.LParam);
          CD^.nmcd.uItemState := CD^.nmcd.uItemState and not Cardinal($0040); // CDIS_HOT
          // Der OwnerData-CustomDraw-Status CDIS_SELECTED ist nicht
          // eindeutig. Deshalb genau einen nativen Auswahlindex je
          // Zeichendurchlauf ermitteln, nicht je sichtbarer Zeile.
          if CD^.nmcd.dwDrawStage = CDDS_PREPAINT then
          begin
            FSelectedPaintIndex := -1;
            if (Owner is TFreePDFZipList) and (GetFocus = Handle) then
            begin
              FSelectedPaintIndex := ListView_GetNextItem(Handle, -1,
                LVNI_FOCUSED or LVNI_SELECTED);
              if FSelectedPaintIndex < 0 then
                FSelectedPaintIndex := ListView_GetNextItem(Handle, -1, LVNI_SELECTED);
            end;
          end
          else if (CD^.nmcd.dwDrawStage = CDDS_ITEMPREPAINT) and
                  (FSelectedPaintIndex >= 0) and
                  (CD^.nmcd.dwItemSpec = NativeUInt(FSelectedPaintIndex)) and
                  ((CD^.nmcd.uItemState and $1000) = 0) and
                  (Owner is TFreePDFZipList) then
            if TFreePDFZipList(Owner).DrawSelectedArchiveRow(CD) then
            begin
              Message.Result := CDRF_SKIPDEFAULT;
              Exit;
            end;
        end;
  end;
  if Owner is TFreePDFZipList then
    case Message.Msg of
      WM_KILLFOCUS, WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN:
        TFreePDFZipList(Owner).ResetShiftArrowMode;
    end;
  // Fokus des Ausgangseintrags sichern, bevor die native Liste ihn aendert.
  if Message.Msg = WM_LBUTTONDOWN then
    FMouseDownFocusIndex := ListView_GetNextItem(Handle, -1, LVNI_FOCUSED);
  // Leertaste und Umschalt+Leertaste auch in eigenstaendigen
  // Archivlisten einmal je Tastendruck ausfuehren.
  if ((Message.Msg = WM_KEYDOWN) or (Message.Msg = WM_CHAR)) and
     (Message.WParam = VK_SPACE) and (Owner is TFreePDFZipList) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    if (Message.Msg = WM_KEYDOWN) and
       ((NativeUInt(Message.LParam) and $40000000) = 0) then
    begin
      TFreePDFZipList(Owner).ResetShiftArrowMode;
      if GetKeyState(VK_SHIFT) < 0 then
        TFreePDFZipList(Owner).CalculateDirectorySizes(True)
      else TFreePDFZipList(Owner).ToggleFocusedMarkWithSize;
    end;
    Message.Result := 0;
    Exit;
  end;
  // Strg+A wird im RAM verarbeitet, nie als native Mehrfachauswahl.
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
  // Die automatische Groessenspalte nicht manuell verstellen.
  if (Message.Msg = WM_NOTIFY) and (Message.LParam <> 0) then
    if ((PNMHdr(Message.LParam)^.code = HDN_BEGINTRACKA) or
        (PNMHdr(Message.LParam)^.code = HDN_BEGINTRACKW) or
        (PNMHdr(Message.LParam)^.code = HDN_DIVIDERDBLCLICKA) or
        (PNMHdr(Message.LParam)^.code = HDN_DIVIDERDBLCLICKW)) and
       (PNMHdr(Message.LParam)^.hwndFrom = ListView_GetHeader(Handle)) and
       (PInteger(NativeUInt(Message.LParam) + SizeOf(TNMHdr))^ = 1) then
    begin
      Message.Result := 1;
      Exit;
    end;
  inherited WndProc(Message);
  if Owner is TFreePDFZipList then
  begin
    if (Message.Msg = WM_SETFONT) or (Message.Msg = $02E3) then
    begin
      TFreePDFZipList(Owner).FSizeWidthDirty := True;
      if Message.Msg = $02E3 then TFreePDFZipList(Owner).UpdateIconSize;
      if HandleAllocated then PostMessage(Handle, WM_APP + 301, 0, 0);
    end
    else if Message.Msg = WM_APP + 301 then
      TFreePDFZipList(Owner).UpdateSizeColumn;
  end;
  if Owner is TFreePDFZipList then
    DrawSortHeader(Self, TFreePDFZipList(Owner).SortIndex,
      TFreePDFZipList(Owner).Ascending, Message);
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
procedure IncludeSizeColumnValue(var Values: TSizeColumnValues; Bytes: UInt64);
var UnitIndex: Integer;
begin
  if Bytes < 1024 then UnitIndex := 0
  else if Bytes < UInt64(1024)*1024 then UnitIndex := 1
  else if Bytes < UInt64(1024)*1024*1024 then UnitIndex := 2
  else if Bytes < UInt64(1024)*1024*1024*1024 then UnitIndex := 3
  else UnitIndex := 4;
  if Bytes > Values[UnitIndex] then Values[UnitIndex] := Bytes;
end;

function SizeColumnWidth(AList: TWinControl; AFont: TFont;
  const Values: TSizeColumnValues; const AdditionalText: string): Integer;
var C: TCanvas; I, J, W, DigitWidth, PPI: Integer;
  S: string; Digit, WidestDigit: Char;
  Header: HWND; HeaderFont: HFONT; DC: HDC; OldFont: HGDIOBJ;
  Extent: TSize;
begin
  PPI := AList.CurrentPPI;
  C := TCanvas.Create;
  DC := GetDC(AList.Handle);
  try
    C.Handle := DC;
    C.Font.Assign(AFont);
    // Die Ziffer mit der groessten Breite als Obergrenze verwenden.
    // So passt auch bei proportionalen Ziffern jeder kleinere Wert
    // derselben Einheit, selbst wenn er mehr breite Ziffern besitzt.
    DigitWidth := -1; WidestDigit := '0';
    for Digit := '0' to '9' do
    begin
      W := C.TextWidth(string(Digit));
      if W > DigitWidth then
      begin DigitWidth := W; WidestDigit := Digit; end;
    end;
    Result := C.TextWidth(AdditionalText);
    for I := Low(Values) to High(Values) do
    begin
      if (I <> 0) and (Values[I] = 0) then Continue;
      S := ZipSizeText(Values[I]);
      for J := 1 to Length(S) do
        if CharInSet(S[J], ['0'..'9']) then S[J] := WidestDigit;
      Result := Max(Result, C.TextWidth(S));
    end;
    Inc(Result, MulDiv(14, PPI, 96));
    W := C.TextWidth('Größe');
    // Header kann eine andere Schrift als die Liste verwenden.
    Header := ListView_GetHeader(AList.Handle);
    if Header <> 0 then
    begin
      HeaderFont := HFONT(SendMessage(Header, WM_GETFONT, 0, 0));
      if HeaderFont <> 0 then
      begin
        OldFont := SelectObject(DC, HeaderFont);
        try
          if GetTextExtentPoint32(DC, PChar('Größe'), Length('Größe'), Extent) then
            W := Extent.cx;
        finally
          SelectObject(DC, OldFont);
        end;
      end;
    end;
    // Platz fuer Beschriftung, Rahmen und Sortierpfeil.
    Result := Max(Result, W + MulDiv(28, PPI, 96));
  finally
    C.Handle := 0;
    C.Free;
    ReleaseDC(AList.Handle, DC);
  end;
end;

procedure TFreePDFZipList.UpdateSizeColumn;
var W: Integer; Extra: string;
begin
  if not Assigned(List) or not List.HandleAllocated or
     (List.Columns.Count < 2) or (csDestroying in ComponentState) then Exit;
  if FSizeWidthDirty or (FSizeWidth = 0) or (FSizePPI <> List.CurrentPPI) or
     (FSizeFont <> List.Font.Handle) then
  begin
    Extra := '';
    if FSizeHasPartial then Extra := '≥ ' + ZipSizeText(High(UInt64));
    FSizeWidth := SizeColumnWidth(List, List.Font, FSizeValues, Extra);
    FSizePPI := List.CurrentPPI;
    FSizeFont := List.Font.Handle;
    FSizeWidthDirty := False;
  end;
  W := SendMessage(List.Handle, LVM_GETCOLUMNWIDTH, 1, 0);
  if W <> FSizeWidth then
    List.Columns[1].Width := FSizeWidth;
end;

procedure TFreePDFZipList.UpdateIconSize;
var PPI, Pixels: Integer;
begin
  if not Assigned(Images) or not Assigned(List) then Exit;
  PPI := List.CurrentPPI;
  if PPI <= 0 then PPI := 96;
  Pixels := MulDiv(FIconLogicalSize,PPI,96);
  if (Images.Width = Pixels) and (Images.Height = Pixels) then Exit;
  // Cacheindizes werden mit einer neuen Bildliste ungueltig. Keine
  // Neu-Navigation und kein erneutes Lesen des Archivs erforderlich.
  ClearDisplayRows;
  IconCache.Clear;
  FArchiveIconSource := nil;
  Images.SetSize(Pixels,Pixels);
  // Auch eine synchron erzwungene OnData-Abfrage waehrend SetSize
  // darf keine alten Bildindizes in den Anzeige-Cache uebernehmen.
  ClearDisplayRows;
  IconCache.Clear;
  if List.HandleAllocated then RecalculateNativeListMetrics(List.Handle);
  List.Invalidate;
end;

procedure TFreePDFZipList.SetIconSize(AValue: Integer);
begin
  FIconLogicalSize := NormalizeFileIconSize(AValue);
  UpdateIconSize;
end;

constructor TFreePDFZipList.Create(AOwner: TComponent);
var S: string; C: TListColumn;
begin
  inherited Create(AOwner);
  Visible := False;
  if AOwner is TWinControl then Parent := TWinControl(AOwner);
  BevelOuter := bvNone; Caption := '';
  Width := 850; Height := 520;
  Entries := TList<TEntry>.Create;
  ArchiveEntries := TList<TEntry>.Create;
  FNestedFrames := TList<TNestedArchiveFrame>.Create;
  IconCache := TDictionary<string,Integer>.Create;
  FMarkedEntries := TDictionary<string, Byte>.Create;
  FMarkStatusTimer := TTimer.Create(Self);
  FMarkStatusTimer.Enabled := False;
  FMarkStatusTimer.Interval := 100;
  FMarkStatusTimer.OnTimer := MarkStatusTimerTick;
  Images := TImageList.Create(Self);
  // Shell-Symbole mit Alpha-Kanal und transparenter Maske uebernehmen.
  Images.ColorDepth := cd32Bit;
  Images.Masked := True;
  Images.DrawingStyle := dsTransparent;
  Images.BkColor := clNone;
  FIconLogicalSize := 16;
  Images.Width := MulDiv(FIconLogicalSize, CurrentPPI, 96);
  Images.Height := Images.Width;
  Ascending := True;
  List := TZipSelectionList.Create(Self); List.Parent := Self; List.Align := alClient;
  List.ViewStyle := vsReport; List.OwnerData := True; List.ReadOnly := True;
  // Windows verwaltet lediglich den Cursor; rote Markierungen sind separat.
  List.RowSelect := True; List.MultiSelect := False; List.HideSelection := False;
  List.SmallImages := Images;
  List.DoubleBuffered := True;
  List.OnDblClick := ListDblClick; List.OnKeyDown := ListKeyDown;
  List.OnMouseDown := ListMouseDown;
  List.OnCustomDrawItem := ListCustomDrawItem;
  List.OnCustomDrawSubItem := ListCustomDrawSubItem;
  List.OnData := SupplyData; List.OnColumnClick := ColumnClick;
  for S in TArray<string>.Create('Name','Größe','Typ','Änderungsdatum') do
  begin C := List.Columns.Add; C.Caption := S; if S = 'Größe' then C.Alignment := taRightJustify; C.Width := MulDiv(180, CurrentPPI, 96); end;
end;
destructor TFreePDFZipList.Destroy;
begin
  FreeAndNil(FMarkStatusTimer);
  if Assigned(List) then
  begin
    List.OnData := nil;
    List.OnSelectItem := nil;
    List.OnDblClick := nil;
    List.OnKeyDown := nil;
    FreeAndNil(List);
  end;
  ReleaseNestedRoots;
  FNestedFrames.Free;
  FMarkedEntries.Free; ArchiveEntries.Free; IconCache.Free; Entries.Free; inherited;
end;
procedure TFreePDFZipList.ReadArchiveEntries(const AFileName: string);
var Z: TZipFile; I: Integer; N: string; E: TEntry;
  H: TZipHeader; Temp: TList<TEntry>; Names: TArray<string>;
  R: TFreePDFReadArchive; A: TReadArchiveEntry;
begin
  if IsReadOnlyArchive(AFileName) then
  begin
    R := TFreePDFReadArchive.Create(AFileName);
    try
      Temp := TList<TEntry>.Create;
      try
        Temp.Capacity := R.Count;
        for I := 0 to R.Count-1 do
        begin
          A := R[I]; E := Default(TEntry);
          E.Name := A.Name; E.Folder := A.Folder; E.Size := A.Size;
          E.Modified := A.Modified; E.Kind := ExtractFileExt(A.Name);
          if E.Kind = '' then E.Kind := 'Datei';
          Temp.Add(E);
        end;
        ArchiveEntries.Clear; ArchiveEntries.AddRange(Temp);
      finally Temp.Free; end;
    finally R.Free; end;
    Exit;
  end;
  Z := TZipFile.Create;
  try
    Temp := TList<TEntry>.Create;
    try
        Z.Open(AFileName, zmRead);
        Names := Z.FileNames;
        Temp.Capacity := Length(Names);
        for I := 0 to High(Names) do
        begin
          N := StringReplace(Names[I], '\', '/', [rfReplaceAll]);
          if N = '' then Continue;
          E := Default(TEntry);
          E.Folder := N[Length(N)] = '/';
          E.Name := N; E.Kind := ExtractFileExt(N);
          if E.Kind = '' then E.Kind := 'Datei';
          if not E.Folder then
          begin
            H := Z.FileInfo[I]; E.Size := H.UncompressedSize64;
            try E.Modified := FileDateToDateTime(Integer(H.ModifiedDateTime)); except E.Modified := 0; end;
          end;
          Temp.Add(E);
        end;
        ArchiveEntries.Clear; ArchiveEntries.AddRange(Temp);
    finally Temp.Free; end;
  finally Z.Free; end;
end;

const
  NestedTabMarker = '|FreePDF64Nested|';

function TFreePDFZipList.GetIsNested: Boolean;
begin
  Result := Assigned(FNestedFrames) and (FNestedFrames.Count > 0);
end;

function TFreePDFZipList.GetArchiveReadOnly: Boolean;
begin
  Result := IsNested or IsReadOnlyArchive(ArchiveName);
end;

function TFreePDFZipList.GetDisplayArchivePath: string;
var Frame: TNestedArchiveFrame;
begin
  Result := FRootArchive;
  for Frame in FNestedFrames do
    Result := IncludeTrailingPathDelimiter(Result) +
      StringReplace(Frame.EntryPath, '/', '\', [rfReplaceAll]);
end;

function TFreePDFZipList.GetDisplayInnerPath: string;
var Frame: TNestedArchiveFrame;
begin
  Result := '';
  for Frame in FNestedFrames do Result := Result + Frame.EntryPath + '/';
  Result := Result + CurrentPath;
end;

procedure TFreePDFZipList.ReleaseNestedRoots;
var I: Integer;
begin
  if not Assigned(FNestedFrames) then Exit;
  for I := FNestedFrames.Count - 1 downto 0 do
    if Assigned(FDeleteNested) then FDeleteNested(FNestedFrames[I].TempRoot);
  FNestedFrames.Clear;
end;

procedure TFreePDFZipList.ResetNestedToOuter;
begin
  if not IsNested then Exit;
  // Erst lesen; bei einem beschädigten/fehlenden äußeren Archiv bleibt die
  // zuletzt gültige Ansicht mit ihren Temp-Dateien erhalten.
  ReadArchiveEntries(FRootArchive);
  ArchiveName := FRootArchive;
  ReleaseNestedRoots;
  CurrentPath := '';
  FMarkedEntries.Clear;
  SortIndex := 0; Ascending := True;
  Rebuild('');
end;

procedure TFreePDFZipList.OpenNestedArchive(const EntryPath: string);
var Frame: TNestedArchiveFrame; LocalName, Source: string;
begin
  if not Assigned(FExtractNested) or not Assigned(FDeleteNested) then
    raise Exception.Create('Interne Archivnavigation ist nicht verfügbar.');
  if not IsSupportedArchive(EntryPath) then
    raise Exception.Create('Kein unterstütztes Archiv: ' + EntryPath);
  Frame := Default(TNestedArchiveFrame);
  Frame.ParentArchive := ArchiveName;
  Frame.EntryPath := EntryPath;
  Frame.ParentSortIndex := SortIndex;
  Frame.ParentAscending := Ascending;
  Source := IncludeTrailingPathDelimiter(ArchiveName) +
    StringReplace(EntryPath, '/', '\', [rfReplaceAll]);
  try
    // Nur diesen einen Archiveintrag in einen privaten Temp-Ordner holen.
    LocalName := FExtractNested(Source, Frame.TempRoot);
    if (Frame.TempRoot = '') or not FileExists(LocalName) then
      raise Exception.Create('Archiv konnte nicht extrahiert werden.');
    ReadArchiveEntries(LocalName);
    FNestedFrames.Add(Frame);
    Frame.TempRoot := ''; // Besitz an die neue Ebene übergeben.
    ArchiveName := LocalName;
    CurrentPath := '';
    FMarkedEntries.Clear;
    SortIndex := 0; Ascending := True;
    Rebuild('');
  finally
    if Frame.TempRoot <> '' then FDeleteNested(Frame.TempRoot);
  end;
end;

procedure TFreePDFZipList.CloseNestedArchive;
var Frame: TNestedArchiveFrame; P: Integer; E: TEntry; Found: Boolean;
begin
  if not IsNested then Exit;
  Frame := FNestedFrames.Last;
  ReadArchiveEntries(Frame.ParentArchive);
  ArchiveName := Frame.ParentArchive;
  FNestedFrames.Delete(FNestedFrames.Count - 1);
  FDeleteNested(Frame.TempRoot);
  P := LastDelimiter('/', Frame.EntryPath);
  CurrentPath := Copy(Frame.EntryPath, 1, P);
  while CurrentPath <> '' do
  begin
    Found := False;
    for E in ArchiveEntries do
      if Copy(E.Name, 1, Length(CurrentPath)) = CurrentPath then
      begin Found := True; Break; end;
    if Found then Break;
    CurrentPath := Copy(CurrentPath, 1,
      LastDelimiter('/', Copy(CurrentPath, 1, Length(CurrentPath)-1)));
  end;
  SortIndex := Frame.ParentSortIndex;
  Ascending := Frame.ParentAscending;
  FMarkedEntries.Clear;
  if CurrentPath = Copy(Frame.EntryPath, 1, P) then
    Rebuild(Copy(Frame.EntryPath, P+1, MaxInt), True, True)
  else
    Rebuild('');
end;

procedure TFreePDFZipList.OpenArchive(const AFileName: string);
begin
  ReadArchiveEntries(AFileName);
  ReleaseNestedRoots;
  ArchiveName := AFileName;
  FRootArchive := AFileName;
  CurrentPath := '';
  FMarkedEntries.Clear;
  SortIndex := 0; Ascending := True; Rebuild('');
end;

procedure TFreePDFZipList.SaveTabState(S: TStrings);
var I: Integer; K: string; Frame: TNestedArchiveFrame;
begin
  S.Clear;
  S.Add(DisplayInnerPath);
  S.Add(IntToStr(SortIndex));
  S.Add(IntToStr(Ord(Ascending)));
  I := ListView_GetNextItem(List.Handle, -1, LVNI_FOCUSED);
  if (I >= 0) and (I < Entries.Count) then S.Add(Entries[I].Name) else S.Add('');
  I := ListView_GetTopIndex(List.Handle);
  if (I >= 0) and (I < Entries.Count) then S.Add(Entries[I].Name) else S.Add('');
  if IsNested then
  begin
    // Kein Temp-Pfad in Registerkarten, Fensterwechsel oder Neustartdaten.
    S.Add(NestedTabMarker);
    S.Add(IntToStr(FNestedFrames.Count));
    for Frame in FNestedFrames do
    begin
      S.Add(Frame.EntryPath);
      S.Add(IntToStr(Frame.ParentSortIndex));
      S.Add(IntToStr(Ord(Frame.ParentAscending)));
    end;
    S.Add(CurrentPath);
  end;
  for K in FMarkedEntries.Keys do S.Add(K);
end;

procedure TFreePDFZipList.LoadTabState(S: TStrings; CopyMarks: Boolean);
var I, TopIndex, FocusIndex, Level, Depth, MarkStart: Integer; E: TEntry; P: string;
    Found: Boolean; R: TRect;
begin
  if not Assigned(S) or (S.Count < 5) then Exit;
  ResetNestedToOuter;
  P := S[0];
  MarkStart := 5;
  if (S.Count > 5) and (S[5] = NestedTabMarker) then
  begin
    if S.Count < 8 then raise Exception.Create('Ungültiger Archivzustand.');
    Depth := StrToIntDef(S[6], -1);
    if (Depth <= 0) or (Depth > (S.Count - 8) div 3) then
      raise Exception.Create('Ungültiger Archivzustand.');
    try
      for Level := 0 to Depth - 1 do
      begin
        I := 7 + Level * 3;
        SortIndex := EnsureRange(StrToIntDef(S[I+1], 0), 0, 3);
        Ascending := S[I+2] = '1';
        OpenNestedArchive(S[I]);
      end;
    except
      on Ex: Exception do
      begin
        // Wenn ein gespeichertes inneres Archiv fehlt, in der letzten
        // erreichbaren Ebene bleiben statt auf einen Temp-Pfad zu wechseln.
        Rebuild('');
        MessageDlg('Inneres Archiv konnte nicht wiederhergestellt werden: ' +
          Ex.Message, mtWarning, [mbOK], 0);
        Exit;
      end;
    end;
    P := S[7 + Depth * 3];
    MarkStart := 8 + Depth * 3;
  end;
  while P <> '' do
  begin
    Found := False;
    for E in ArchiveEntries do
      if Copy(E.Name, 1, Length(P)) = P then begin Found := True; Break; end;
    if Found then Break;
    P := Copy(P, 1, LastDelimiter('/', Copy(P, 1, Length(P)-1)));
  end;
  CurrentPath := P;
  SortIndex := EnsureRange(StrToIntDef(S[1], 0), 0, 3);
  Ascending := S[2] = '1';
  // Rebuild filtert ungueltige Markierungen per Dictionary. Keine
  // quadratische Suche (Dateien x Markierungen) beim Fenstertausch.
  FMarkedEntries.Clear;
  // Der Pfadwechsel ist hier beabsichtigt; die folgenden Marks gehoeren
  // bereits zum neuen Pfad und werden von Rebuild auf Existenz geprueft.
  FLastBuiltPath := CurrentPath;
  if CopyMarks then
    for I := MarkStart to S.Count - 1 do FMarkedEntries.AddOrSetValue(S[I], 0);
  ResetShiftArrowMode;
  Rebuild('');
  FocusIndex := -1; TopIndex := -1;
  for I := 0 to Entries.Count - 1 do
  begin
    if Entries[I].Name = S[3] then FocusIndex := I;
    if Entries[I].Name = S[4] then TopIndex := I;
  end;
  if FocusIndex >= 0 then
  begin
    ListView_SetItemState(List.Handle, -1, 0, LVIS_SELECTED or LVIS_FOCUSED);
    ListView_SetItemState(List.Handle, FocusIndex, LVIS_SELECTED or LVIS_FOCUSED,
      LVIS_SELECTED or LVIS_FOCUSED);
    List.Items[FocusIndex].MakeVisible(False);
  end;
  if TopIndex >= 0 then
  begin
    R := Default(TRect); R.Left := LVIR_BOUNDS;
    if SendMessage(List.Handle, LVM_GETITEMRECT, TopIndex, LPARAM(@R)) <> 0 then
      SendMessage(List.Handle, LVM_SCROLL, 0,
        (TopIndex - ListView_GetTopIndex(List.Handle)) * (R.Bottom - R.Top));
  end;
  List.Invalidate;
end;

procedure TFreePDFZipList.ReloadArchive(const FocusName: string);
var A, P: string; S: Integer; D, Found: Boolean; E: TEntry;
begin
  A := ArchiveName; P := CurrentPath; S := SortIndex; D := Ascending;
  ReadArchiveEntries(A);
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
procedure TFreePDFZipList.ReloadAfterTransfer;
var
  I, OldIndex, Target: Integer;
  OldKeys: TArray<string>;
  Indices: TDictionary<string, Integer>;
  P: string;
  E: TEntry;
  Found: Boolean;
  function EntryKey(const AEntry: TEntry): string;
  begin
    if AEntry.IsParent then Result := 'parent:'
    else Result := IntToStr(Ord(AEntry.Folder)) + ':' + AEntry.Name;
  end;
begin
  OldIndex := ListView_GetNextItem(List.Handle, -1, LVNI_FOCUSED);
  if OldIndex < 0 then OldIndex := NativeSelectedIndex;
  SetLength(OldKeys, Entries.Count);
  for I := 0 to High(OldKeys) do OldKeys[I] := EntryKey(Entries[I]);
  // Das aktuelle Verzeichnis und dessen Markierungen nicht durch eine
  // Zwischen-Navigation an die Archivwurzel verwerfen.
  ReadArchiveEntries(ArchiveName);
  P := CurrentPath;
  while P <> '' do
  begin
    Found := False;
    for E in ArchiveEntries do
      if Copy(E.Name, 1, Length(P)) = P then begin Found := True; Break; end;
    if Found then Break;
    P := Copy(P, 1, LastDelimiter('/', Copy(P, 1, Length(P)-1)));
  end;

  Indices := TDictionary<string, Integer>.Create;
  try
    List.Items.BeginUpdate;
    try
      Found := P = CurrentPath;
      CurrentPath := P;
      Rebuild('', False);
      Target := -1;
      if Found and (OldIndex >= 0) and (OldIndex < Length(OldKeys)) then
      begin
        for I := 0 to Entries.Count - 1 do Indices.AddOrSetValue(EntryKey(Entries[I]), I);
        if not Indices.TryGetValue(OldKeys[OldIndex], Target) then
        begin
          Target := -1;
          // Nach dem Bewegen des Cursor-Eintrags zum naechsten
          // tatsaechlich noch vorhandenen Nachbarn gehen.
          for I := OldIndex + 1 to High(OldKeys) do
            if Indices.TryGetValue(OldKeys[I], Target) then Break
            else Target := -1;
          if Target < 0 then
            for I := OldIndex - 1 downto 0 do
              if Indices.TryGetValue(OldKeys[I], Target) then Break
              else Target := -1;
        end;
      end;
      if Target >= 0 then
      begin
        ListView_SetItemState(List.Handle, -1, 0, LVIS_SELECTED or LVIS_FOCUSED);
        ListView_SetItemState(List.Handle, Target, LVIS_SELECTED or LVIS_FOCUSED,
          LVIS_SELECTED or LVIS_FOCUSED);
        List.Items[Target].MakeVisible(False);
      end;
    finally List.Items.EndUpdate; end;
  finally Indices.Free; end;
  List.Invalidate;
  NotifyPathChanged;
end;

function TFreePDFZipList.IsParentItem(AIndex: Integer): Boolean;
begin
  Result := False;
  if (AIndex >= 0) and (AIndex < Entries.Count) then
    Result := Entries[AIndex].IsParent;
end;
procedure TFreePDFZipList.ClearDisplayRows;
begin
  Inc(FDisplayGeneration);
  FDisplayRows := nil;
end;

procedure TFreePDFZipList.SupplyData(Sender: TObject; Item: TListItem);
const CacheRows = 512;
var
  E: TEntry;
  D: TZipDisplayRow;
  I, Slot: Integer;
  Generation: UInt64;
begin
  I := Item.Index;
  if (I < 0) or (I >= Entries.Count) then Exit;
  E := Entries[I];
  // Begrenzter Anzeige-Cache: OnData wird mehrfach pro sichtbarer Zeile
  // aufgerufen. Formatieren und Symbolsuche nur beim ersten Zugriff.
  if Length(FDisplayRows) = 0 then SetLength(FDisplayRows, CacheRows);
  Slot := I mod CacheRows;
  D := FDisplayRows[Slot];
  if not D.Valid or (D.ItemIndex <> I) then
  begin
    Generation := FDisplayGeneration;
    D := Default(TZipDisplayRow);
    D.ItemIndex := I;
    if not E.Folder or E.SizeKnown then
    begin
      D.SizeText := ZipSizeText(E.Size);
      if E.SizePartial then D.SizeText := '≥ ' + D.SizeText;
    end;
    if E.Modified <> 0 then D.DateText := FormatDateTime('dd.mm.yyyy hh:nn:ss', E.Modified);
    D.IconIndex := IconFor(E);
    D.Valid := True;
    // Bei einem waehrend der Abfrage neu aufgebauten Verzeichnis keinen
    // alten Eintrag in dessen Cache oder in dessen ListView uebernehmen.
    if Generation <> FDisplayGeneration then Exit;
    FDisplayRows[Slot] := D;
  end;
  // OnData muss weiterhin alle Felder des virtuellen Items ausfuellen.
  Item.Caption := E.Name;
  Item.ImageIndex := D.IconIndex;
  Item.SubItems.Clear;
  Item.SubItems.Add(D.SizeText);
  Item.SubItems.Add(E.Kind);
  Item.SubItems.Add(D.DateText);
end;
procedure TFreePDFZipList.ColumnClick(Sender: TObject; Column: TListColumn);
var FocusName, SelectedName, K: string; I, FocusIndex, SelectedIndex: Integer;
  function KeyOf(const A: TEntry): string;
  begin
    if A.IsParent then Result := 'parent:'
    else Result := IntToStr(Ord(A.Folder)) + ':' + A.Name;
  end;
begin
  ResetShiftArrowMode;
  FocusName := ''; SelectedName := '';
  FocusIndex := ListView_GetNextItem(List.Handle, -1, LVNI_FOCUSED);
  SelectedIndex := NativeSelectedIndex;
  if (FocusIndex >= 0) and (FocusIndex < Entries.Count) then
    FocusName := KeyOf(Entries[FocusIndex]);
  if (SelectedIndex >= 0) and (SelectedIndex < Entries.Count) then
    SelectedName := KeyOf(Entries[SelectedIndex]);
  if SortIndex = Column.Index then Ascending := not Ascending
  else begin SortIndex := Column.Index; Ascending := True; end;
  List.Items.BeginUpdate;
  try
    List.Items.Count := 0; SortEntries; List.Items.Count := Entries.Count;
    for I := 0 to Entries.Count-1 do
    begin
      K := KeyOf(Entries[I]);
      if K = SelectedName then ListView_SetItemState(List.Handle, I, LVIS_SELECTED, LVIS_SELECTED);
      if K = FocusName then
      begin
        ListView_SetItemState(List.Handle, I, LVIS_FOCUSED, LVIS_FOCUSED);
        List.Items[I].MakeVisible(False);
      end;
    end;
  finally List.Items.EndUpdate; end;
  List.Invalidate;
  InvalidateSortHeader(List);
end;
procedure AddArchiveSize(var Total: UInt64; Bytes: UInt64; var Partial: Boolean);
begin
  if Bytes > High(UInt64) - Total then
  begin Total := High(UInt64); Partial := True; end
  else Total := Total + Bytes;
end;

procedure TFreePDFZipList.CalculateDirectorySizes(All: Boolean; ANotify: Boolean);
var Targets: TDictionary<string, Integer>; Totals: TArray<UInt64>;
    Partials: TArray<Boolean>; A, E: TEntry; Child: string;
    I, P, FocusIndex, PrefixLength, FirstIndex, LastIndex: Integer; Pair: TPair<string, Integer>;
    Changed: Boolean;
begin
  FocusIndex := ListView_GetNextItem(List.Handle, -1, LVNI_FOCUSED);
  if FocusIndex < 0 then FocusIndex := NativeSelectedIndex;
  if not All then
  begin
    if (FocusIndex < 0) or (FocusIndex >= Entries.Count) then Exit;
    E := Entries[FocusIndex];
    if not E.Folder or E.IsParent or E.SizeKnown then Exit;
  end;
  if (FStatusFolderCount = 0) or (All and (FStatusDirectoryKnown = FStatusFolderCount)) then Exit;
  if not FDirectorySizeCacheReady then
  begin
    // Ein einziger Durchlauf ueber den RAM-Index des Archivs. Kein Entpacken,
    // kein erneutes Oeffnen, keine rekursive Suche je Unterverzeichnis.
    Targets := TDictionary<string, Integer>.Create;
    try
      SetLength(Totals, Entries.Count);
      SetLength(Partials, Entries.Count);
      for I := 0 to Entries.Count - 1 do
      begin
        E := Entries[I];
        if E.Folder and not E.IsParent then Targets.AddOrSetValue(E.Name, I);
      end;
      PrefixLength := Length(CurrentPath);
      for A in ArchiveEntries do
      begin
        if A.Folder or (Copy(A.Name, 1, PrefixLength) <> CurrentPath) then Continue;
        P := Pos('/', A.Name, PrefixLength + 1);
        if P <= PrefixLength + 1 then Continue; // Datei direkt im aktuellen Ordner.
        Child := Copy(A.Name, PrefixLength + 1, P - PrefixLength - 1);
        if Targets.TryGetValue(Child, I) then
          AddArchiveSize(Totals[I], A.Size, Partials[I]);
      end;
      for Pair in Targets do
      begin
        I := Pair.Value;
        E := Entries[I];
        E.Size := Totals[I];
        E.SizePartial := Partials[I];
        Entries[I] := E;
      end;
      FDirectorySizeCacheReady := True;
    finally
      Targets.Free;
    end;
  end;
  Changed := False;
  if All then
  begin FirstIndex := 0; LastIndex := Entries.Count - 1; end
  else
  begin FirstIndex := FocusIndex; LastIndex := FocusIndex; end;
  for I := FirstIndex to LastIndex do
  begin
    E := Entries[I];
    if not E.Folder or E.IsParent or E.SizeKnown then Continue;
    E.SizeKnown := True;
    Entries[I] := E;
    Changed := True;
    Inc(FStatusDirectoryKnown);
    if not E.SizePartial then Inc(FStatusDirectoryComplete)
    else FStatusDirectoryPartial := True;
    AddArchiveSize(FStatusDirectoryBytes, E.Size, FStatusDirectoryPartial);
    IncludeSizeColumnValue(FSizeValues, E.Size);
    FSizeHasPartial := FSizeHasPartial or E.SizePartial;
  end;
  if not Changed then Exit;
  ClearDisplayRows;
  FSizeWidthDirty := True;
  UpdateSizeColumn;
  List.Invalidate;
  if ANotify then NotifyPathChanged;
end;

procedure TFreePDFZipList.Rebuild(const FocusName: string; ANotify: Boolean; AFocusFile: Boolean);
var A,E: TEntry; N, K: string; P,I: Integer; Folders: TDictionary<string,Boolean>;
  ValidMarks: TDictionary<string, Byte>;
begin
  ResetShiftArrowMode;
  // Markierungen gelten nur innerhalb des aktuellen ZIP-Verzeichnisses.
  // Rebuilds durch Sortierung oder Refresh im selben Pfad behalten sie.
  if not SameText(FLastBuiltPath, CurrentPath) then
  begin
    FMarkedEntries.Clear;
    FLastBuiltPath := CurrentPath;
  end;
  Folders := TDictionary<string,Boolean>.Create;
  List.Items.BeginUpdate;
  try
    List.Items.Count := 0; ClearDisplayRows; Entries.Clear;
    FStatusFileCount := 0;
    FStatusFolderCount := 0;
    FStatusBytes := 0;
    FStatusDirectoryBytes := 0;
    FStatusDirectoryKnown := 0;
    FStatusDirectoryComplete := 0;
    FStatusFilePartial := False;
    FStatusDirectoryPartial := False;
    FDirectorySizeCacheReady := False;
    FSizeHasPartial := False;
    FSizeValues := Default(TSizeColumnValues);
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
      if E.Folder then Inc(FStatusFolderCount)
      else
      begin
        Inc(FStatusFileCount);
        AddArchiveSize(FStatusBytes, E.Size, FStatusFilePartial);
        IncludeSizeColumnValue(FSizeValues, E.Size);
      end;
    end;
    // Beim Neuladen eines veraenderten Archivs nur existierende rote
    // Eintraege behalten, sonst koennte ein geloeschter Eintrag F5 blockieren.
    if FMarkedEntries.Count > 0 then
    begin
      ValidMarks := TDictionary<string, Byte>.Create;
      try
        for I := 0 to Entries.Count - 1 do
        begin
          K := MarkedKey(I);
          if (K <> '') and FMarkedEntries.ContainsKey(K) then
            ValidMarks.AddOrSetValue(K, 0);
        end;
        FMarkedEntries.Clear;
        for K in ValidMarks.Keys do FMarkedEntries.AddOrSetValue(K, 0);
      finally ValidMarks.Free; end;
    end;
    SortEntries; List.Items.Count := Entries.Count;
    FSizeWidthDirty := True;
    UpdateSizeColumn;
    if Entries.Count > 0 then
    begin
      P := 0;
      for I := 0 to Entries.Count-1 do
        if (Entries[I].Folder <> AFocusFile) and (Entries[I].Name = FocusName) then begin P := I; Break; end;
      List.Items[P].Selected := True; List.Items[P].Focused := True;
      List.Items[P].MakeVisible(False);
    end;
  finally List.Items.EndUpdate; Folders.Free; end;
  List.Invalidate;
  InvalidateSortHeader(List);
  if ANotify then NotifyPathChanged;
end;
function TFreePDFZipList.GoToSearchEntry(const Entry: string; IsDir: Boolean): Boolean;
var N, Parent, Child: string; I, J: Integer; E: TEntry; Found: Boolean; R: TRect;
begin
  Result := False;
  N := StringReplace(Entry, '\', '/', [rfReplaceAll]);
  while (N <> '') and (N[Length(N)] = '/') do Delete(N, Length(N), 1);
  if N = '' then Exit;
  Found := False;
  for E in ArchiveEntries do
    if SameText(E.Name, N) or (IsDir and SameText(Copy(E.Name,1,Length(N)+1), N+'/')) then
    begin Found := True; Break; end;
  if not Found then Exit;
  J := LastDelimiter('/', N);
  Parent := Copy(N, 1, J);
  Child := Copy(N, J+1, MaxInt);
  CurrentPath := Parent;
  FMarkedEntries.Clear;
  Rebuild('');
  for I := 0 to Entries.Count-1 do
    if not Entries[I].IsParent and SameText(Entries[I].Name, Child) and
       (Entries[I].Folder = IsDir) then
    begin
      ListView_SetItemState(List.Handle, -1, 0, LVIS_SELECTED or LVIS_FOCUSED);
      ListView_SetItemState(List.Handle, I, LVIS_SELECTED or LVIS_FOCUSED,
        LVIS_SELECTED or LVIS_FOCUSED);
      List.Items[I].MakeVisible(False);
      R := Default(TRect); R.Left := LVIR_BOUNDS;
      if SendMessage(List.Handle, LVM_GETITEMRECT, I, LPARAM(@R)) <> 0 then
        SendMessage(List.Handle, LVM_SCROLL, 0,
          (I - Integer(SendMessage(List.Handle, LVM_GETCOUNTPERPAGE, 0, 0)) div 2 - ListView_GetTopIndex(List.Handle)) *
          (R.Bottom-R.Top));
      List.Invalidate;
      Result := True;
      Break;
    end;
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
    if IsNested then
    begin
      try
        CloseNestedArchive;
      except
        on E: Exception do MessageDlg(E.Message, mtError, [mbOK], 0);
      end;
    end
    else if Assigned(FOnExitArchive) then FOnExitArchive(Self)
    else if FCloseAtRoot and Assigned(GetParentForm(Self)) then
      GetParentForm(Self).ModalResult := mrCancel;
    Exit;
  end;
  N := Copy(CurrentPath,1,Length(CurrentPath)-1);
  P := LastDelimiter('/',N);
  CurrentPath := Copy(N,1,P);
  Rebuild(Copy(N,P+1,MaxInt));
end;
function TFreePDFZipList.MarkedKey(AIndex: Integer): string;
begin
  Result := '';
  if (AIndex < 0) or (AIndex >= Entries.Count) or Entries[AIndex].IsParent then Exit;
  Result := LowerCase(DisplayArchivePath + '|' + CurrentPath + Entries[AIndex].Name);
end;

function TFreePDFZipList.NativeSelectedIndex: Integer;
begin
  Result := -1;
  if List.HandleAllocated then
    Result := ListView_GetNextItem(List.Handle, -1, LVNI_SELECTED);
end;

function TFreePDFZipList.IsTransferSelected(AIndex, ANativeIndex: Integer): Boolean;
begin
  Result := False;
  if (AIndex < 0) or (AIndex >= Entries.Count) or Entries[AIndex].IsParent then Exit;
  // Rote Mehrfachmarkierung hat Vorrang. Der Cursor ist nur die Einzelauswahl,
  // wenn keine roten Eintraege vorhanden sind.
  if FMarkedEntries.Count > 0 then
    Result := FMarkedEntries.ContainsKey(MarkedKey(AIndex))
  else
    Result := AIndex = ANativeIndex;
end;

procedure TFreePDFZipList.ToggleMarkedEntry(AIndex: Integer; ANotify: Boolean);
var K: string;
begin
  K := MarkedKey(AIndex);
  if K = '' then Exit;
  if FMarkedEntries.ContainsKey(K) then FMarkedEntries.Remove(K)
  else FMarkedEntries.Add(K, 0);
  // Nur sichtbare Zeilen werden beim naechsten Paint gezeichnet.
  List.Invalidate;
  if ANotify then NotifyPathChanged;
end;

procedure TFreePDFZipList.ToggleFocusedMarkWithSize;
var FocusIndex: Integer; K: string; WasMarked: Boolean;
begin
  ResetShiftArrowMode;
  FocusIndex := ListView_GetNextItem(List.Handle, -1, LVNI_FOCUSED);
  if FocusIndex < 0 then FocusIndex := NativeSelectedIndex;
  K := MarkedKey(FocusIndex);
  if K = '' then Exit;
  WasMarked := FMarkedEntries.ContainsKey(K);
  ToggleMarkedEntry(FocusIndex, False);
  if not WasMarked then CalculateDirectorySizes(False, False);
  NotifyPathChanged;
end;

procedure TFreePDFZipList.MarkAllEntries;
var I: Integer; K: string;
begin
  for I := 0 to Entries.Count - 1 do
  begin
    K := MarkedKey(I);
    if K <> '' then FMarkedEntries.AddOrSetValue(K, 0);
  end;
end;

procedure TFreePDFZipList.ClearMarkedEntries;
begin
  if FMarkedEntries.Count = 0 then Exit;
  FMarkedEntries.Clear;
  List.Invalidate;
  NotifyPathChanged;
end;

procedure TFreePDFZipList.NotifyPathChanged;
begin
  if Assigned(FMarkStatusTimer) then FMarkStatusTimer.Enabled := False;
  if Assigned(FOnPathChanged) then FOnPathChanged(Self);
end;

procedure TFreePDFZipList.MarkStatusTimerTick(Sender: TObject);
begin
  NotifyPathChanged;
end;

procedure TFreePDFZipList.MarkEntryRange(AFromIndex, AToIndex: Integer;
  ADeferredStatus, AArrowStep: Boolean);
var I, FirstIndex, LastIndex, FirstChanged, LastChanged: Integer; K: string;
    CursorChanged: Boolean;
begin
  if Entries.Count = 0 then Exit;
  if AFromIndex < 0 then AFromIndex := AToIndex;
  if AFromIndex < 0 then Exit;
  AFromIndex := Min(AFromIndex, Entries.Count - 1);
  AToIndex := EnsureRange(AToIndex, 0, Entries.Count - 1);
  FirstChanged := -1;
  LastChanged := -1;
  if AArrowStep then
  begin
    // Nur den Ausgangseintrag bearbeiten, nie das Pfeiltastenziel.
    // Am Listenrand bei jeder Tastenwiederholung den Eintrag toggeln.
    K := MarkedKey(AFromIndex);
    if AFromIndex = AToIndex then
    begin
      if K = '' then Exit;
      FShiftArrowMode := samIdle;
    end;
    if ApplyShiftArrowMark(FMarkedEntries, K, FShiftArrowMode) then
    begin
      FirstChanged := AFromIndex;
      LastChanged := AFromIndex;
    end;
  end
  else
  begin
    // Umschalt+Klick und die übrigen Bereichstasten bleiben inklusiv.
    FirstIndex := Min(AFromIndex, AToIndex);
    LastIndex := Max(AFromIndex, AToIndex);
    for I := FirstIndex to LastIndex do
    begin
      K := MarkedKey(I);
      if (K = '') or FMarkedEntries.ContainsKey(K) then Continue;
      FMarkedEntries.Add(K, 0);
      if FirstChanged < 0 then FirstChanged := I;
      LastChanged := I;
    end;
  end;
  CursorChanged := (ListView_GetNextItem(List.Handle, -1, LVNI_FOCUSED) <> AToIndex) or
    (NativeSelectedIndex <> AToIndex);
  if CursorChanged then
    ListView_SetItemState(List.Handle, AToIndex, LVIS_FOCUSED or LVIS_SELECTED,
      LVIS_FOCUSED or LVIS_SELECTED);
  SendMessage(List.Handle, LVM_ENSUREVISIBLE, AToIndex, 0);
  if FirstChanged >= 0 then
    SendMessage(List.Handle, LVM_REDRAWITEMS, FirstChanged, LastChanged);
  if (FirstChanged >= 0) or CursorChanged then
    if ADeferredStatus then
    begin
      // Statusberechnung für schnelle Tastenfolgen zusammenfassen.
      if not FMarkStatusTimer.Enabled then FMarkStatusTimer.Enabled := True;
    end
    else NotifyPathChanged;
end;

procedure TFreePDFZipList.ListMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var Hit: TListItem; HitIndex, FocusIndex: Integer; K: string;
begin
  if Button = mbLeft then
  begin
    Hit := List.GetItemAt(X, Y);
    if Assigned(Hit) then HitIndex := Hit.Index else HitIndex := -1;
    FocusIndex := TZipSelectionList(List).MouseDownFocusIndex;
    TZipSelectionList(List).MouseDownFocusIndex := -1;
    if (FocusIndex < 0) and Assigned(List.ItemFocused) then
      FocusIndex := List.ItemFocused.Index;
    if HitIndex >= 0 then
    begin
      if ssShift in Shift then
      begin
        // Bereich ab bisherigem Cursor einschliesslich des Zieleintrags.
        if FocusIndex < 0 then FocusIndex := HitIndex;
        MarkEntryRange(FocusIndex, HitIndex);
      end
      else if ssCtrl in Shift then
      begin
        // Beim ersten Strg+Klick den bisherigen Cursor übernehmen.
        // Danach ausschließlich das Klickziel umschalten.
        K := MarkedKey(HitIndex);
        if K <> '' then
        begin
          if (FMarkedEntries.Count = 0) and (FocusIndex <> HitIndex) then
          begin
            K := MarkedKey(FocusIndex);
            if K <> '' then FMarkedEntries.AddOrSetValue(K, 0);
          end;
          ListView_SetItemState(List.Handle, HitIndex, LVIS_FOCUSED or LVIS_SELECTED,
            LVIS_FOCUSED or LVIS_SELECTED);
          ToggleMarkedEntry(HitIndex);
        end;
      end
      else
        ClearMarkedEntries;
    end
    else if not (ssCtrl in Shift) and not (ssShift in Shift) then
      ClearMarkedEntries;
  end;
  if Assigned(FOnMouseDown) then FOnMouseDown(Sender, Button, Shift, X, Y);
end;

function TFreePDFZipList.DrawSelectedArchiveRow(CD: PNMLVCustomDraw): Boolean;
var
  I, Idx, ImageIndex, SavedDC, Pad, ColCount: Integer;
  Wnd, Header: HWND;
  Item: TListItem;
  DC: HDC;
  RowRect, IconRect, LabelRect, R: TRect;
  Cells: array[0..3] of TRect;
  Texts: array[0..3] of string;
  Origin: TPoint;
  Bg, Edge: HBRUSH;
  Flags: Cardinal;
  TextColor: COLORREF;
  K: string;
begin
  Result := False;
  // Nur die aktive Auswahlzeile selbst zeichnen. Alle anderen Zeilen
  // (auch die inaktive Auswahl) weiterhin vom nativen ListView zeichnen.
  if not Assigned(List) or not Assigned(Entries) or not Assigned(Images) then Exit;
  Idx := Integer(CD^.nmcd.dwItemSpec);
  if (Idx < 0) or (Idx >= Entries.Count) then Exit;
  Wnd := List.Handle;
  Header := ListView_GetHeader(Wnd);
  if Header = 0 then Exit;
  ColCount := List.Columns.Count;
  if ColCount <> Length(Cells) then Exit;
  RowRect.Left := LVIR_BOUNDS;
  if SendMessage(Wnd, LVM_GETITEMRECT, Idx, LPARAM(@RowRect)) = 0 then Exit;
  IconRect.Left := LVIR_ICON;
  if SendMessage(Wnd, LVM_GETITEMRECT, Idx, LPARAM(@IconRect)) = 0 then Exit;
  LabelRect.Left := LVIR_LABEL;
  if SendMessage(Wnd, LVM_GETITEMRECT, Idx, LPARAM(@LabelRect)) = 0 then Exit;
  // Headerrechtecke beruecksichtigen horizontalen Scrollversatz und
  // Spaltenbreiten; die Zeilenhoehe kommt direkt aus dem ListView.
  Origin := Point(0, 0);
  Winapi.Windows.ClientToScreen(Header, Origin);
  Winapi.Windows.ScreenToClient(Wnd, Origin);
  for I := 0 to ColCount - 1 do
  begin
    if SendMessage(Header, HDM_GETITEMRECT, I, LPARAM(@R)) = 0 then Exit;
    Cells[I] := Rect(R.Left + Origin.X, RowRect.Top,
      R.Right + Origin.X, RowRect.Bottom);
    if I = 0 then
    begin
      RowRect.Left := Cells[I].Left;
      RowRect.Right := Cells[I].Right;
    end
    else
    begin
      RowRect.Left := Min(RowRect.Left, Cells[I].Left);
      RowRect.Right := Max(RowRect.Right, Cells[I].Right);
    end;
  end;
  if (RowRect.Right <= RowRect.Left) or (RowRect.Bottom <= RowRect.Top) then Exit;

  // Bereits vorhandene OwnerData-Anzeige (inkl. Symbol-Cache) verwenden,
  // nur einmal fuer die tatsaechlich ausgewählte Zeile.
  Item := List.Items[Idx];
  if not Assigned(Item) then Exit;
  Texts[0] := Item.Caption;
  ImageIndex := Item.ImageIndex;
  for I := 1 to ColCount - 1 do
    if I - 1 < Item.SubItems.Count then Texts[I] := Item.SubItems[I - 1]
    else Texts[I] := '';
  TextColor := RGB(0, 0, 0);
  if Assigned(FMarkedEntries) and (FMarkedEntries.Count <> 0) then
  begin
    K := MarkedKey(Idx);
    if (K <> '') and FMarkedEntries.ContainsKey(K) then TextColor := RGB(255, 0, 0);
  end;

  DC := CD^.nmcd.hdc;
  SavedDC := SaveDC(DC);
  if SavedDC = 0 then Exit;
  Bg := 0;
  Edge := 0;
  try
    // Helles Auswahlblau mit durchgehendem Rand wie im Dateifenster.
    Bg := CreateSolidBrush(RGB(204, 232, 255));
    Edge := CreateSolidBrush(RGB(0, 120, 215));
    if (Bg = 0) or (Edge = 0) then Exit;
    Winapi.Windows.FillRect(DC, RowRect, Bg);
    IntersectClipRect(DC, RowRect.Left + 1, RowRect.Top + 1,
      RowRect.Right - 1, RowRect.Bottom - 1);
    SelectObject(DC, List.Font.Handle);
    SetBkMode(DC, TRANSPARENT);
    SetTextColor(DC, TextColor);
    Pad := Max(2, MulDiv(5, List.CurrentPPI, 96));
    if (ImageIndex >= 0) and (ImageIndex < Images.Count) then
      ImageList_Draw(Images.Handle, ImageIndex, DC, IconRect.Left,
        RowRect.Top + (RowRect.Bottom - RowRect.Top - Images.Height) div 2,
        ILD_TRANSPARENT);
    for I := 0 to ColCount - 1 do
    begin
      R := Cells[I];
      Inc(R.Left, Pad);
      Dec(R.Right, Pad);
      // Der native ListView beginnt den Namen 2 Pixel innerhalb von LVIR_LABEL.
      // Nur in der Namensspalte an diesen Textursprung angleichen.
      if I = 0 then R.Left := Max(R.Left, LabelRect.Left + 2);
      if R.Right <= R.Left then Continue;
      Flags := DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS;
      case List.Columns[I].Alignment of
        taRightJustify: Flags := Flags or DT_RIGHT;
        taCenter: Flags := Flags or DT_CENTER;
      else
        Flags := Flags or DT_LEFT;
      end;
      Winapi.Windows.DrawText(DC, PChar(Texts[I]), Length(Texts[I]), R, Flags);
    end;
    RestoreDC(DC, SavedDC);
    SavedDC := 0;
    Winapi.Windows.FrameRect(DC, RowRect, Edge);
    Result := True;
  finally
    if SavedDC <> 0 then RestoreDC(DC, SavedDC);
    if Bg <> 0 then DeleteObject(Bg);
    if Edge <> 0 then DeleteObject(Edge);
  end;
end;

procedure TFreePDFZipList.ListCustomDrawItem(Sender: TCustomListView;
  Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
var K: string;
begin
  DefaultDraw := True;
  // Ohne rote Markierungen keine Pfade aufbauen oder kleinschreiben.
  if FMarkedEntries.Count = 0 then Exit;
  K := MarkedKey(Item.Index);
  if (K <> '') and FMarkedEntries.ContainsKey(K) then
    Sender.Canvas.Font.Color := clRed;
end;

procedure TFreePDFZipList.ListCustomDrawSubItem(Sender: TCustomListView;
  Item: TListItem; SubItem: Integer; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  ListCustomDrawItem(Sender, Item, State, DefaultDraw);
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
  else if (I >= 0) and (I < Entries.Count) then
  begin
    if IsSupportedArchive(Entries[I].Name) then
    begin
      try
        OpenNestedArchive(CurrentPath + Entries[I].Name);
      except
        on E: Exception do MessageDlg('Archiv-Anzeige: ' + E.Message, mtError, [mbOK], 0);
      end;
    end
    else if Assigned(FOnOpenFile) then FOnOpenFile(Self);
  end;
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
var I, SF, SD, NativeIndex: Integer; SB, Total: UInt64; E: TEntry;
    Partial, MarkPartial: Boolean; Prefix: string;
  procedure AddSelected(const A: TEntry);
  begin
    if A.IsParent then Exit;
    if A.Folder then
    begin
      Inc(SD);
      if not A.SizeKnown then
      begin MarkPartial := True; Exit; end;
      MarkPartial := MarkPartial or A.SizePartial;
    end
    else Inc(SF);
    AddArchiveSize(SB, A.Size, MarkPartial);
  end;
begin
  SF := 0; SD := 0; SB := 0; MarkPartial := False;
  // Die Verzeichnissumme stammt aus dem RAM-Index. Bei Einzelauswahl
  // nur den aktuellen Eintrag abfragen statt die ganze Liste zu durchlaufen.
  if FMarkedEntries.Count = 0 then
  begin
    NativeIndex := NativeSelectedIndex;
    if (NativeIndex >= 0) and (NativeIndex < Entries.Count) then
      AddSelected(Entries[NativeIndex]);
  end
  else
    for I := 0 to Entries.Count - 1 do
    begin
      E := Entries[I];
      if not E.IsParent and IsTransferSelected(I, -1) then AddSelected(E);
    end;
  Total := FStatusBytes;
  Partial := FStatusFilePartial;
  Result := Format('Datei(en)/Verzeichnis(se): %d/%d - ',
    [FStatusFileCount, FStatusFolderCount]);
  if FStatusDirectoryKnown > 0 then
  begin
    Partial := Partial or FStatusDirectoryPartial or
      (FStatusDirectoryComplete < FStatusFolderCount);
    AddArchiveSize(Total, FStatusDirectoryBytes, Partial);
    Prefix := '';
    if Partial then Prefix := '≥ ';
    Result := Result + 'Gesamt: ' + Prefix + ZipSizeText(Total);
  end
  else
  begin
    Prefix := '';
    if Partial then Prefix := '≥ ';
    Result := Result + Format('%d Datei(en) in %s%s', [FStatusFileCount, Prefix, ZipSizeText(Total)]);
  end;
  if SF + SD > 0 then
  begin
    Prefix := '';
    if MarkPartial then Prefix := '≥ ';
    Result := Result + Format(' | Markiert: %d/%d - %s%s', [SF,SD,Prefix,ZipSizeText(SB)]);
  end;
  if IsNested then Result := Result + ' | Schreibgeschützt';
end;

procedure TFreePDFZipList.SelectedTransferPaths(Paths: TStrings);
var I, NativeIndex: Integer;
begin
  NativeIndex := -1;
  if FMarkedEntries.Count = 0 then NativeIndex := NativeSelectedIndex;
  for I := 0 to Entries.Count - 1 do
    if IsTransferSelected(I, NativeIndex) then
      Paths.Add(IncludeTrailingPathDelimiter(ArchiveName) +
        StringReplace(CurrentPath + Entries[I].Name, '/', '\', [rfReplaceAll]));
end;

procedure TFreePDFZipList.SelectedFilePaths(Paths: TStrings);
var I, NativeIndex: Integer;
begin
  NativeIndex := -1;
  if FMarkedEntries.Count = 0 then NativeIndex := NativeSelectedIndex;
  for I := 0 to Entries.Count - 1 do
    if not Entries[I].Folder and IsTransferSelected(I, NativeIndex) then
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

procedure TFreePDFZipList.ClearTransferredSelection(Paths: TStrings;
  const Completed: TArray<Boolean>);
var I, J: Integer; P, Prefix: string; Names: TStringList;
begin
  Names := TStringList.Create;
  try
    Names.Sorted := True;
    Names.CaseSensitive := True;
    Names.Duplicates := dupIgnore;
    for J := 0 to High(Completed) do
      if Completed[J] and (J < Paths.Count) then Names.Add(Paths[J]);
    if Names.Count = 0 then Exit;
    Prefix := IncludeTrailingPathDelimiter(ArchiveName);
    for I := 0 to Entries.Count - 1 do
      if not Entries[I].IsParent then
      begin
        P := Prefix + StringReplace(CurrentPath + Entries[I].Name, '/', '\', [rfReplaceAll]);
        if Names.IndexOf(P) >= 0 then
          FMarkedEntries.Remove(MarkedKey(I));
      end;
  finally Names.Free; end;
  List.Invalidate;
  NotifyPathChanged;
end;

procedure TFreePDFZipList.KeepSingleSelection;
var KeepIndex: Integer;
begin
  FMarkedEntries.Clear;
  if List.HandleAllocated then
  begin
    KeepIndex := ListView_GetNextItem(List.Handle, -1, LVNI_FOCUSED);
    if KeepIndex < 0 then KeepIndex := NativeSelectedIndex;
    if (KeepIndex >= 0) and (KeepIndex < Entries.Count) then
      ListView_SetItemState(List.Handle, KeepIndex, LVIS_SELECTED or LVIS_FOCUSED,
        LVIS_SELECTED or LVIS_FOCUSED);
  end;
  List.Invalidate;
  NotifyPathChanged;
end;

procedure TFreePDFZipList.SelectArchiveItems;
begin
  // Keine Windows-Mehrfachauswahl, keine LVM_SETITEMSTATE-Nachrichten.
  // Nur RAM-Markierungen, eine Invalidation und eine Statusberechnung.
  MarkAllEntries;
  List.Invalidate;
  NotifyPathChanged;
end;

procedure TFreePDFZipList.ResetShiftArrowMode;
begin
  FShiftArrowMode := samIdle;
end;

procedure TFreePDFZipList.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var FocusIndex, TargetIndex: Integer;
    ArrowStep: Boolean;
begin
  ArrowStep := (Shift * [ssShift, ssCtrl, ssAlt] = [ssShift]) and
    (Key in [VK_UP, VK_DOWN]);
  if not ArrowStep and not (Key in [VK_SHIFT, VK_LSHIFT, VK_RSHIFT]) then
    ResetShiftArrowMode;
  FocusIndex := ListView_GetNextItem(List.Handle, -1, LVNI_FOCUSED);
  if ArrowStep and (FocusIndex < 0) then FocusIndex := NativeSelectedIndex;
  if (Key = Ord('A')) and (Shift * [ssShift, ssCtrl, ssAlt] = [ssCtrl]) then
  begin Key := 0; SelectArchiveItems; end
  else if (Key = VK_SPACE) and (Shift = []) then
  begin Key := 0; ToggleFocusedMarkWithSize; end
  else if (Key = VK_SPACE) and (Shift = [ssShift]) then
  begin Key := 0; CalculateDirectorySizes(True); end
  else if (Key = VK_INSERT) and (Shift = []) then
  begin Key := 0; ToggleMarkedEntry(FocusIndex); end
  else if (Key = VK_ESCAPE) and (FMarkedEntries.Count > 0) then
  begin Key := 0; KeepSingleSelection; end
  else if (ssShift in Shift) and (Key in [VK_UP, VK_DOWN, VK_HOME, VK_END, VK_PRIOR, VK_NEXT]) then
  begin
    TargetIndex := FocusIndex;
    case Key of
      VK_UP: Dec(TargetIndex);
      VK_DOWN: Inc(TargetIndex);
      VK_HOME: TargetIndex := 0;
      VK_END: TargetIndex := Entries.Count - 1;
      VK_PRIOR: Dec(TargetIndex, Max(1, List.Items.Count div 2));
      VK_NEXT: Inc(TargetIndex, Max(1, List.Items.Count div 2));
    end;
    if not ArrowStep or (FocusIndex >= 0) then
      MarkEntryRange(FocusIndex, TargetIndex, True, ArrowStep);
    Key := 0;
  end
  else if Key = VK_ESCAPE then begin Key := 0; if Assigned(FOnExitArchive) then FOnExitArchive(Self); end
  else if Key = VK_BACK then begin Key := 0; NavigateUp; end
  else if Key = VK_RETURN then begin Key := 0; ListDblClick(Sender); end;
end;
function TFreePDFZipList.IconFor(const E: TEntry): Integer;
var K,N: string; Info: TSHFileInfo; Attr: DWORD;
    Source: IFPImageList; H: HICON; SystemList: HIMAGELIST;
begin
  if E.Folder then begin K := '<folder>'; N := 'folder'; Attr := FILE_ATTRIBUTE_DIRECTORY; end
  else begin K := LowerCase(ExtractFileExt(E.Name)); N := 'file'+K; Attr := FILE_ATTRIBUTE_NORMAL; end;
  if IconCache.TryGetValue(K,Result) then Exit;
  Result := -1; FillChar(Info,SizeOf(Info),0);
  if FIconLogicalSize > 16 then
  begin
    SystemList := HIMAGELIST(SHGetFileInfo(PChar(N),Attr,Info,SizeOf(Info),
      SHGFI_SYSICONINDEX or SHGFI_SMALLICON or SHGFI_USEFILEATTRIBUTES));
    if SystemList <> 0 then
    begin
      if not Assigned(FArchiveIconSource) then FArchiveIconSource := BestShellImageList(Images.Width);
      Source := nil;
      if Assigned(FArchiveIconSource) then
        FArchiveIconSource.QueryInterface(FP_IID_ImageList,Source);
      H := ScaledListIcon(Source,SystemList,Info.iIcon,Images.Width);
      if H <> 0 then
        try Result := ImageList_AddIcon(Images.Handle,H);
        finally DestroyIcon(H); end;
    end;
  end;
  if Result < 0 then
  begin
    FillChar(Info,SizeOf(Info),0);
    if SHGetFileInfo(PChar(N),Attr,Info,SizeOf(Info),
       SHGFI_ICON or SHGFI_SMALLICON or SHGFI_USEFILEATTRIBUTES) <> 0 then
      try Result := ImageList_AddIcon(Images.Handle,Info.hIcon);
      finally if Info.hIcon <> 0 then DestroyIcon(Info.hIcon); end;
  end;
  IconCache.AddOrSetValue(K,Result);
end;
procedure TFreePDFZipList.SortEntries;
begin
  // Die Anzeigen sind nach sichtbarem Index adressiert; bei jeder
  // Umsortierung verwerfen, bevor OnData neue Indizes erhalten kann.
  ClearDisplayRows;
  Entries.Sort(TComparer<TEntry>.Construct(
    function(const A,B: TEntry): Integer
    var ASize, BSize: UInt64;
    begin
      if A.IsParent <> B.IsParent then
      begin if A.IsParent then Result := -1 else Result := 1; Exit; end;
      if A.Folder <> B.Folder then begin if A.Folder then Result := -1 else Result := 1; Exit; end;
      Result := 0;
      case SortIndex of
        1: begin
          ASize := A.Size; BSize := B.Size;
          // Intern vorbereitete, aber noch nicht angezeigte Ordnergroessen
          // duerfen die bisherige Sortierung nicht beeinflussen.
          if A.Folder and not A.SizeKnown then ASize := 0;
          if B.Folder and not B.SizeKnown then BSize := 0;
          if ASize < BSize then Result := -1 else if ASize > BSize then Result := 1;
        end;
        2: Result := CompareText(A.Kind,B.Kind);
        3: if A.Modified < B.Modified then Result := -1 else if A.Modified > B.Modified then Result := 1;
      end;
      if Result = 0 then Result := StrCmpLogicalW(PWideChar(A.Name),PWideChar(B.Name));
      if not Ascending then Result := -Result;
    end));
end;
end.
