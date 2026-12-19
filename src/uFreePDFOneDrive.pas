unit uFreePDFOneDrive;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types;

type
  TOneDriveState = (odsUnknown, odsOnlineOnly, odsLocal, odsPinned);

  TOneDriveRow = record
    Index: Integer;
    Caption, Path: string;
    State: TOneDriveState;
  end;
  TOneDriveRows = TArray<TOneDriveRow>;

  IOneDriveJob = interface
    procedure Execute;
    function TryRead(out Rows: TOneDriveRows): Boolean;
  end;

procedure ReadOneDriveRoots(Roots: TStrings);
function InOneDriveRoot(const Path: string; Roots: TStrings): Boolean;
function NewOneDriveJob(const Rows: TOneDriveRows): IOneDriveJob;
procedure DrawOneDriveState(DC: HDC; const R: TRect; PPI: Integer;
  State: TOneDriveState);

implementation

uses
  System.Win.Registry, System.Math, Winapi.GDIPAPI, Winapi.GDIPOBJ;

const
  CloudRecallOnOpen = $00040000;
  CloudPinned = $00080000;
  CloudRecallOnDataAccess = $00400000;
  CloudTagMask = $FFFF0FFF;
  CloudTag = $9000001A;
  CloudPartiallyOnDisk = $00000020;

type
  TCfGetState = function(Attributes, ReparseTag: DWORD): DWORD; stdcall;

  TOneDriveJob = class(TInterfacedObject, IOneDriveJob)
  private
    FRows: TOneDriveRows;
    FDone: Integer;
  public
    constructor Create(const Rows: TOneDriveRows);
    procedure Execute;
    function TryRead(out Rows: TOneDriveRows): Boolean;
  end;

function NormalRoot(const Path: string): string;
begin
  Result := Trim(Path);
  if (Length(Result) < 3) or (Result[2] <> ':') or
     (Result[3] <> '\') then Exit('');
  Result := IncludeTrailingPathDelimiter(Result);
  if Length(Result) <= 3 then Result := '';
end;

procedure ReadOneDriveRoots(Roots: TStrings);
var
  Reg: TRegistry;
  Keys: TStringList;
  procedure AddRoot(const Value: string);
  var S: string;
  begin
    S := NormalRoot(Value);
    if (S <> '') and (Roots.IndexOf(S) < 0) then Roots.Add(S);
  end;
  procedure ReadMounts(const Base, ValueName: string);
  var Key: string;
  begin
    Keys.Clear;
    if not Reg.OpenKeyReadOnly(Base) then Exit;
    try
      Reg.GetKeyNames(Keys);
    finally
      Reg.CloseKey;
    end;
    for Key in Keys do
      if Reg.OpenKeyReadOnly(Base + '\' + Key) then
      try
        try
          if Reg.ValueExists(ValueName) then AddRoot(Reg.ReadString(ValueName));
        except
          // Ein ungueltiger Registry-Wert darf andere Konten nicht blockieren.
        end;
      finally
        Reg.CloseKey;
      end;
  end;
begin
  Roots.Clear;
  AddRoot(System.SysUtils.GetEnvironmentVariable('OneDrive'));
  AddRoot(System.SysUtils.GetEnvironmentVariable('OneDriveConsumer'));
  AddRoot(System.SysUtils.GetEnvironmentVariable('OneDriveCommercial'));
  Reg := TRegistry.Create(KEY_READ);
  Keys := TStringList.Create;
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    try
      ReadMounts('Software\Microsoft\OneDrive\Accounts', 'UserFolder');
      ReadMounts('Software\SyncEngines\Providers\OneDrive', 'MountPoint');
    except
      // Umgebungspfade bleiben auch bei gesperrter Registry nutzbar.
    end;
  finally
    Keys.Free;
    Reg.Free;
  end;
end;

function InOneDriveRoot(const Path: string; Roots: TStrings): Boolean;
var S, Root: string;
begin
  Result := False;
  if Roots = nil then Exit;
  S := NormalRoot(Path);
  if S = '' then Exit;
  for Root in Roots do
    if SameText(Copy(S, 1, Length(Root)), Root) then Exit(True);
end;

function ReadState(const Path: string; CF: TCfGetState): TOneDriveState;
var
  FD: TWin32FindData;
  H: THandle;
  Attr, Tag, CFState: DWORD;
  NativePath: string;
begin
  Result := odsUnknown;
  if Path = '' then Exit;
  // Nur Verzeichniseintrag/Metadaten lesen, die Datei nicht oeffnen.
  NativePath := Path;
  if (Length(NativePath) >= 260) and (NativePath[2] = ':') then
    NativePath := '\\?\' + NativePath;
  H := Winapi.Windows.FindFirstFile(PChar(NativePath), FD);
  if H = INVALID_HANDLE_VALUE then Exit;
  Winapi.Windows.FindClose(H);
  Attr := FD.dwFileAttributes;
  Tag := 0;
  if (Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
  begin
    Tag := FD.dwReserved0;
    // Fremde Reparse Points (Junctions, symbolische Links) nicht als
    // OneDrive-Platzhalter ausgeben.
    if (Tag and CloudTagMask) <> CloudTag then Exit;
  end;

  CFState := 0;
  if Assigned(CF) and (Tag <> 0) then
  begin
    CFState := CF(Attr, Tag);
    if CFState = High(DWORD) then CFState := 0;
  end;
  // Verfuegbarkeit hat Vorrang vor einer angeforderten Pin-Aktion:
  // ein noch nicht vollstaendig geladener Platzhalter bleibt eine Wolke.
  if ((Attr and (CloudRecallOnDataAccess or FILE_ATTRIBUTE_OFFLINE)) <> 0) or
     ((Tag <> 0) and ((Attr and CloudRecallOnOpen) <> 0)) or
     ((CFState and CloudPartiallyOnDisk) <> 0) then
    Result := odsOnlineOnly
  else if (Attr and CloudPinned) <> 0 then
    Result := odsPinned
  else
    Result := odsLocal;
end;

constructor TOneDriveJob.Create(const Rows: TOneDriveRows);
begin
  inherited Create;
  FRows := Copy(Rows, 0, Length(Rows));
end;

procedure TOneDriveJob.Execute;
var
  I: Integer;
  CF: TCfGetState;
  Lib: HMODULE;
begin
  CF := nil;
  Lib := 0;
  try
    try
      // Optionale Windows-Cloud-Files-API: aeltere Systeme bleiben lauffaehig.
      Lib := LoadLibraryEx('cldapi.dll', 0, $00000800); // SYSTEM32
      if Lib <> 0 then
        CF := TCfGetState(GetProcAddress(Lib, 'CfGetPlaceholderStateFromAttributeTag'));
      for I := 0 to High(FRows) do
        FRows[I].State := ReadState(FRows[I].Path, CF);
    except
      // Fehlende Metadaten bleiben unbekannt; niemals einen Zustand raten.
    end;
  finally
    if Lib <> 0 then FreeLibrary(Lib);
    InterlockedExchange(FDone, 1);
  end;
end;

function TOneDriveJob.TryRead(out Rows: TOneDriveRows): Boolean;
begin
  Result := InterlockedCompareExchange(FDone, 0, 0) <> 0;
  if Result then Rows := FRows;
end;

function NewOneDriveJob(const Rows: TOneDriveRows): IOneDriveJob;
var Job: IOneDriveJob; Worker: TThread;
begin
  Job := TOneDriveJob.Create(Rows);
  Worker := TThread.CreateAnonymousThread(
    procedure
    begin
      Job.Execute;
    end);
  Worker.Start;
  Result := Job;
end;

// Eigene, auf die Windows-Dateizustaende abgestimmte Piktogramme.
// Vektorbasiert und ohne externe Bilddateien, unabhaengig von der Shell-Iconliste.
procedure DrawOneDriveState(DC: HDC; const R: TRect; PPI: Integer;
  State: TOneDriveState);
const
  Blue: ARGB = $FF1676CF;
  Green: ARGB = $FF16833C;
  White: ARGB = $FFFFFFFF;
var
  G: TGPGraphics;
  Pen: TGPPen;
  Fill: TGPSolidBrush;
  Cloud: TGPGraphicsPath;
  Size, X, Y: Integer;
begin
  if State = odsUnknown then Exit;
  Size := Min(MulDiv(20, PPI, 96), Min(R.Right - R.Left - 2, R.Bottom - R.Top - 2));
  if Size < 8 then Exit;
  X := R.Left + (R.Right - R.Left - Size) div 2;
  Y := R.Top + (R.Bottom - R.Top - Size) div 2;
  G := TGPGraphics.Create(DC);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    G.TranslateTransform(X, Y);
    G.ScaleTransform(Size / 20, Size / 20);
    if State = odsOnlineOnly then
    begin
      Pen := TGPPen.Create(Blue, 1.65);
      Cloud := TGPGraphicsPath.Create;
      try
        Cloud.StartFigure;
        Cloud.AddBezier(5, 15, 0, 15, 0, 8, 5, 8);
        Cloud.AddBezier(5, 8, 5, 2, 14, 2, 15, 8);
        Cloud.AddBezier(15, 8, 20, 7, 21, 15, 15, 15);
        Cloud.AddLine(15, 15, 5, 15);
        Cloud.CloseFigure;
        G.DrawPath(Pen, Cloud);
      finally
        Cloud.Free;
        Pen.Free;
      end;
    end
    else
    begin
      Pen := TGPPen.Create(Green, 1.8);
      try
        if State = odsPinned then
        begin
          Fill := TGPSolidBrush.Create(Green);
          try G.FillEllipse(Fill, 2, 2, 16, 16); finally Fill.Free; end;
          Pen.SetColor(White);
        end
        else
          G.DrawEllipse(Pen, 2, 2, 16, 16);
        G.DrawLine(Pen, 6, 10, 9, 13);
        G.DrawLine(Pen, 9, 13, 14, 7);
      finally
        Pen.Free;
      end;
    end;
  finally
    G.Free;
  end;
end;

end.
