unit uFreePDFSearchProcess;

interface

uses Winapi.Windows, Winapi.Messages, System.Classes, System.SysUtils, System.IniFiles;

const
  SearchWindowMarker = 'FreePDF64.Search.Window.v1';
  SearchMainMarker = 'FreePDF64.MainProgram.Window.v1';
  SearchRequestNavigate = $46505301;
  SearchRequestPreview = $46505302;
  SearchRequestInfo = $46505303;
  SearchRequestRefresh = $46505304;
  WM_RESTORE_SEARCH_WINDOW = WM_APP + 211;
  SearchMaxPayload = 16 * 1024 * 1024;

type
  TSearchContext = record
    Path, Editor, MonitorPath, ExifTool, FallbackPath: string;
    Side: Integer;
    Sound, Grid: Boolean;
  end;

var
  SearchContext: TSearchContext;

procedure StartSearchProcess(const Context: TSearchContext);
procedure ReadSearchContext(const Encoded: string);
function IsSearchWindow(Wnd: HWND): Boolean;
function SendSearchRequest(SenderWnd: HWND; Command: NativeUInt;
  const Payload: string; ActivateMain: Boolean = True): Boolean;
function ReadSearchRequest(const Msg: TMessage; out Command: NativeUInt;
  out Payload: string): Boolean;
function LockSearchIni: THandle;
procedure UnlockSearchIni(Lock: THandle);
function SearchIniName: string;
procedure ReadSearchHistory(const Key: string; Items: TStrings);
procedure RememberSearchHistory(const Key, Value: string; Items: TStrings);
procedure ClearSearchHistory;
// Nur ZIP-Schreiboperationen serialisieren, niemals einen Suchlauf.
function LockArchiveMutation: THandle;
procedure UnlockArchiveMutation(Lock: THandle);

implementation

uses System.NetEncoding, System.StrUtils;

function EncodeContext(const Context: TSearchContext): string;
var L: TStringList; B: TStringBuilder; I: Integer;
begin
  L := TStringList.Create;
  B := TStringBuilder.Create;
  try
    L.Add(Context.Path); L.Add(Context.Editor); L.Add(Context.MonitorPath);
    L.Add(Context.ExifTool); L.Add(Context.FallbackPath);
    L.Add(IntToStr(Context.Side)); L.Add(IntToStr(Ord(Context.Sound)));
    L.Add(IntToStr(Ord(Context.Grid)));
    for I := 0 to L.Count - 1 do
      B.Append(Length(L[I])).Append(':').Append(L[I]);
    Result := TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes(B.ToString));
    Result := StringReplace(Result, #13, '', [rfReplaceAll]);
    Result := StringReplace(Result, #10, '', [rfReplaceAll]);
  finally B.Free; L.Free; end;
end;

procedure ReadSearchContext(const Encoded: string);
var L: TStringList; Raw: string; P, Q, N: Integer;
begin
  L := TStringList.Create;
  try
    Raw := TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(Encoded));
    P := 1;
    while P <= Length(Raw) do
    begin
      Q := PosEx(':', Raw, P);
      if (Q <= P) or not TryStrToInt(Copy(Raw, P, Q-P), N) or
        (N < 0) or (N > Length(Raw)-Q) then
        raise Exception.Create('Ungültige Suchparameter.');
      L.Add(Copy(Raw, Q+1, N));
      P := Q+1+N;
    end;
    if (L.Count <> 8) or not TryStrToInt(L[5], SearchContext.Side) or
       not (SearchContext.Side in [1,2]) then
      raise Exception.Create('Ungültige Suchparameter.');
    SearchContext.Path := L[0]; SearchContext.Editor := L[1];
    if SearchContext.Editor = '' then SearchContext.Editor := 'notepad.exe';
    SearchContext.MonitorPath := L[2]; SearchContext.ExifTool := L[3];
    SearchContext.FallbackPath := L[4];
    SearchContext.Sound := L[6] = '1'; SearchContext.Grid := L[7] = '1';
  finally L.Free; end;
end;

procedure StartSearchProcess(const Context: TSearchContext);
var SI: TStartupInfo; PI: TProcessInformation; Exe, Cmd: string;
begin
  Exe := ParamStr(0);
  Cmd := '"' + Exe + '" --search ' + EncodeContext(Context);
  UniqueString(Cmd);
  SI := Default(TStartupInfo); SI.cb := SizeOf(SI);
  PI := Default(TProcessInformation);
  if not CreateProcess(PChar(Exe), PChar(Cmd), nil, nil, False, 0,
    nil, PChar(ExtractFilePath(Exe)), SI, PI) then RaiseLastOSError;
  CloseHandle(PI.hThread);
  CloseHandle(PI.hProcess);
end;

function FindSearchMain(Wnd: HWND; Data: LPARAM): BOOL; stdcall;
begin
  Result := True;
  if GetProp(Wnd, PChar(SearchMainMarker)) <> 0 then
  begin
    PHandle(Data)^ := Wnd;
    Result := False;
  end;
end;

function IsSearchWindow(Wnd: HWND): Boolean;
begin
  Result := (Wnd <> 0) and IsWindow(Wnd) and
    (GetProp(Wnd, PChar(SearchWindowMarker)) <> 0);
end;

function SendSearchRequest(SenderWnd: HWND; Command: NativeUInt;
  const Payload: string; ActivateMain: Boolean): Boolean;
var Wnd: HWND; PID: DWORD; Data: TCopyDataStruct; Reply: DWORD_PTR;
begin
  Result := False;
  Wnd := 0;
  EnumWindows(@FindSearchMain, LPARAM(@Wnd));
  if (Wnd = 0) or not IsWindow(Wnd) or not IsWindowEnabled(Wnd) or
     (Length(Payload) > SearchMaxPayload div SizeOf(Char)) then Exit;
  if ActivateMain then
  begin
    PID := 0;
    GetWindowThreadProcessId(Wnd, @PID);
    if PID <> 0 then AllowSetForegroundWindow(PID);
  end;
  Data.dwData := Command;
  Data.cbData := Length(Payload) * SizeOf(Char);
  Data.lpData := PChar(Payload);
  Reply := 0;
  Result := (SendMessageTimeout(Wnd, WM_COPYDATA, WPARAM(SenderWnd),
    LPARAM(@Data), SMTO_ABORTIFHUNG, 10000, @Reply) <> 0) and
    (Reply = 1);
end;

function ReadSearchRequest(const Msg: TMessage; out Command: NativeUInt;
  out Payload: string): Boolean;
var Data: PCopyDataStruct; PID: DWORD;
begin
  Result := False; Payload := ''; Command := 0;
  if not IsSearchWindow(HWND(Msg.WParam)) or (Msg.LParam = 0) then Exit;
  PID := 0;
  GetWindowThreadProcessId(HWND(Msg.WParam), @PID);
  if (PID = 0) or (PID = GetCurrentProcessId) then Exit;
  Data := PCopyDataStruct(Msg.LParam);
  if (Data^.dwData < SearchRequestNavigate) or
     (Data^.dwData > SearchRequestRefresh) or
     (Data^.cbData = 0) or (Data^.cbData > SearchMaxPayload) or
     (Data^.cbData mod SizeOf(Char) <> 0) or (Data^.lpData = nil) then Exit;
  Command := Data^.dwData;
  SetString(Payload, PChar(Data^.lpData), Data^.cbData div SizeOf(Char));
  Result := True;
end;

// Die gemeinsame INI wird nur für die jeweils eigenen Schlüssel geändert.
// Ein Mutex serialisiert die Lese-/Änderungs-/Schreibfolge der Such-History.
function SearchIniName: string;
begin
  Result := ExtractFilePath(ParamStr(0)) + 'FreePDF64.ini';
end;

function LockSearchIni: THandle;
var W: DWORD;
begin
  Result := CreateMutex(nil, False, 'Local\FreePDF64_SearchIni_v1');
  if Result = 0 then RaiseLastOSError;
  W := WaitForSingleObject(Result, 3000);
  if (W <> WAIT_OBJECT_0) and (W <> WAIT_ABANDONED) then
  begin
    CloseHandle(Result);
    raise Exception.Create('Suchverlauf momentan nicht verfügbar.');
  end;
end;

procedure UnlockSearchIni(Lock: THandle);
begin
  ReleaseMutex(Lock); CloseHandle(Lock);
end;

procedure LoadHistory(Ini: TIniFile; const Key: string; Items: TStrings);
var I: Integer; S: string;
begin
  Items.BeginUpdate;
  try
    Items.Clear;
    for I := 0 to 254 do
    begin
      S := Ini.ReadString('Search', Key + IntToStr(I), '');
      if S = '' then Break;
      if Items.IndexOf(S) < 0 then Items.Add(S);
    end;
  finally Items.EndUpdate; end;
end;

procedure ReadSearchHistory(const Key: string; Items: TStrings);
var Lock: THandle; Ini: TIniFile;
begin
  Lock := LockSearchIni;
  try
    Ini := TIniFile.Create(SearchIniName);
    try LoadHistory(Ini, Key, Items); finally Ini.Free; end;
  finally UnlockSearchIni(Lock); end;
end;

procedure RememberSearchHistory(const Key, Value: string; Items: TStrings);
var Lock: THandle; Ini: TIniFile; L, Keys: TStringList; I: Integer; S: string;
begin
  S := Trim(Value);
  if S = '' then Exit;
  Lock := LockSearchIni;
  try
    Ini := TIniFile.Create(SearchIniName);
    try
      L := TStringList.Create; Keys := TStringList.Create;
      try
        LoadHistory(Ini, Key, L);
        I := L.IndexOf(S);
        if I >= 0 then L.Delete(I);
        L.Insert(0, S);
        while L.Count > 255 do L.Delete(L.Count-1);
        for I := 0 to L.Count-1 do
          if Ini.ReadString('Search', Key+IntToStr(I), '') <> L[I] then
            Ini.WriteString('Search', Key+IntToStr(I), L[I]);
        Ini.ReadSection('Search', Keys);
        for I := Keys.Count-1 downto 0 do
          if StartsText(Key, Keys[I]) and
             (StrToIntDef(Copy(Keys[I], Length(Key)+1, MaxInt), -1) >= L.Count) then
            Ini.DeleteKey('Search', Keys[I]);
        Items.Assign(L);
      finally Keys.Free; L.Free; end;
    finally Ini.Free; end;
  finally UnlockSearchIni(Lock); end;
end;

procedure ClearSearchHistory;
var Lock: THandle; Ini: TIniFile; Keys: TStringList; I: Integer;
begin
  Lock := LockSearchIni;
  try
    Ini := TIniFile.Create(SearchIniName);
    try
      Keys := TStringList.Create;
      try
        Ini.ReadSection('Search', Keys);
        for I := Keys.Count-1 downto 0 do
          if StartsText('FileField', Keys[I]) or StartsText('SearchField', Keys[I]) or
             StartsText('Textsearch', Keys[I]) then Ini.DeleteKey('Search', Keys[I]);
      finally Keys.Free; end;
    finally Ini.Free; end;
  finally UnlockSearchIni(Lock); end;
end;

function LockArchiveMutation: THandle;
var W: DWORD;
begin
  Result := CreateMutex(nil, False, 'Local\FreePDF64_ArchiveWrite_v1');
  if Result = 0 then RaiseLastOSError;
  W := WaitForSingleObject(Result, 0);
  if (W <> WAIT_OBJECT_0) and (W <> WAIT_ABANDONED) then
  begin
    CloseHandle(Result);
    raise Exception.Create('In einem anderen FreePDF64-Fenster wird gerade ein Archiv geändert. Bitte danach erneut versuchen.');
  end;
end;

procedure UnlockArchiveMutation(Lock: THandle);
begin
  if Lock <> 0 then
  begin ReleaseMutex(Lock); CloseHandle(Lock); end;
end;

end.
