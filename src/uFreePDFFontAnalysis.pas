unit uFreePDFFontAnalysis;

interface

uses System.Classes;

// Rein lesende Schriftartenanalyse, ohne externe EXE.
// Die Ausgabe enthält Name, Einbettungsstatus, Schriftprogramm und Seiten.
procedure ReadPDFDocumentFonts(const FileName: string; Lines: TStrings);

implementation

uses Winapi.Windows, System.SysUtils, System.Generics.Collections;

type
  // FPDF_FILEACCESS aus fpdfview.h (natürliches Win64-Alignment).
  TPDFReadBlock = function(Param: Pointer; Position: Cardinal;
    Buffer: Pointer; Size: Cardinal): Integer; cdecl;
  PPDFFileAccess = ^TPDFFileAccess;
  TPDFFileAccess = record
    FileLen: Cardinal;
    GetBlock: TPDFReadBlock;
    Param: Pointer;
  end;

  PPDFReadContext = ^TPDFReadContext;
  TPDFReadContext = record
    Stream: TFileStream;
    FileSize: Int64;
  end;

  TPdfInit = procedure; stdcall;
  TPdfDone = procedure; stdcall;
  TPdfLoad = function(Access: PPDFFileAccess; Password: PAnsiChar): Pointer; stdcall;
  TPdfClose = procedure(Doc: Pointer); stdcall;
  TPdfLastError = function: Cardinal; stdcall;
  TPdfCountPages = function(Doc: Pointer): Integer; stdcall;
  TPdfLoadPage = function(Doc: Pointer; Index: Integer): Pointer; stdcall;
  TPdfClosePage = procedure(Page: Pointer); stdcall;
  TPdfCountObjects = function(Page: Pointer): Integer; stdcall;
  TPdfGetObject = function(Page: Pointer; Index: Integer): Pointer; stdcall;
  TPdfObjectKind = function(Obj: Pointer): Integer; stdcall;
  TPdfGetFont = function(Obj: Pointer): Pointer; stdcall;
  TPdfFontName = function(Font: Pointer; Buffer: PAnsiChar; Len: NativeUInt): NativeUInt; stdcall;
  TPdfFontEmbedded = function(Font: Pointer): Integer; stdcall;
  TPdfFontData = function(Font: Pointer; Buffer: Pointer; BufLen: NativeUInt;
    var OutLen: NativeUInt): Integer; stdcall;
  TPdfFormCount = function(Obj: Pointer): Integer; stdcall;
  TPdfFormObject = function(Obj: Pointer; Index: Cardinal): Pointer; stdcall;

  TPdfAPI = record
    Init: TPdfInit;
    Done: TPdfDone;
    Load: TPdfLoad;
    Close: TPdfClose;
    LastError: TPdfLastError;
    CountPages: TPdfCountPages;
    LoadPage: TPdfLoadPage;
    ClosePage: TPdfClosePage;
    CountObjects: TPdfCountObjects;
    GetObject: TPdfGetObject;
    ObjectKind: TPdfObjectKind;
    GetFont: TPdfGetFont;
    FontName: TPdfFontName;
    FontEmbedded: TPdfFontEmbedded;
    FontData: TPdfFontData;
    FormCount: TPdfFormCount;
    FormObject: TPdfFormObject;
  end;

  // Seitenbereiche statt einer langen Liste einzelner Seitenzahlen.
  TFontPages = class
  private
    FFirst, FLast: Integer;
    FCompleted: string;
    function CurrentRange: string;
  public
    procedure AddPage(Page: Integer);
    function PageList: string;
  end;

function TFontPages.CurrentRange: string;
begin
  if FFirst = 0 then Exit('');
  Result := IntToStr(FFirst);
  if FLast <> FFirst then Result := Result + '-' + IntToStr(FLast);
end;

procedure TFontPages.AddPage(Page: Integer);
begin
  if Page = FLast then Exit;
  if FFirst = 0 then
  begin
    FFirst := Page;
    FLast := Page;
  end
  else if Page = FLast + 1 then
    FLast := Page
  else
  begin
    if FCompleted <> '' then FCompleted := FCompleted + ', ';
    FCompleted := FCompleted + CurrentRange;
    FFirst := Page;
    FLast := Page;
  end;
end;

function TFontPages.PageList: string;
begin
  Result := FCompleted;
  if Result <> '' then Result := Result + ', ';
  Result := Result + CurrentRange;
end;

function ExportAddress(Module: HMODULE; const Name: AnsiString): Pointer;
begin
  Result := GetProcAddress(Module, PAnsiChar(Name));
  if Result = nil then
    raise Exception.Create('PDFium-Schnittstelle fehlt: ' + string(Name));
end;

procedure BindPDF(Module: HMODULE; out A: TPdfAPI);
begin
  A.Init := TPdfInit(ExportAddress(Module, 'FPDF_InitLibrary'));
  A.Done := TPdfDone(ExportAddress(Module, 'FPDF_DestroyLibrary'));
  A.Load := TPdfLoad(ExportAddress(Module, 'FPDF_LoadCustomDocument'));
  A.Close := TPdfClose(ExportAddress(Module, 'FPDF_CloseDocument'));
  A.LastError := TPdfLastError(ExportAddress(Module, 'FPDF_GetLastError'));
  A.CountPages := TPdfCountPages(ExportAddress(Module, 'FPDF_GetPageCount'));
  A.LoadPage := TPdfLoadPage(ExportAddress(Module, 'FPDF_LoadPage'));
  A.ClosePage := TPdfClosePage(ExportAddress(Module, 'FPDF_ClosePage'));
  A.CountObjects := TPdfCountObjects(ExportAddress(Module, 'FPDFPage_CountObjects'));
  A.GetObject := TPdfGetObject(ExportAddress(Module, 'FPDFPage_GetObject'));
  A.ObjectKind := TPdfObjectKind(ExportAddress(Module, 'FPDFPageObj_GetType'));
  A.GetFont := TPdfGetFont(ExportAddress(Module, 'FPDFTextObj_GetFont'));
  A.FontName := TPdfFontName(ExportAddress(Module, 'FPDFFont_GetBaseFontName'));
  A.FontEmbedded := TPdfFontEmbedded(ExportAddress(Module, 'FPDFFont_GetIsEmbedded'));
  A.FontData := TPdfFontData(ExportAddress(Module, 'FPDFFont_GetFontData'));
  A.FormCount := TPdfFormCount(ExportAddress(Module, 'FPDFFormObj_CountObjects'));
  A.FormObject := TPdfFormObject(ExportAddress(Module, 'FPDFFormObj_GetObject'));
end;

// Unicode-Dateinamen und bedarfsweises Lesen auch großer PDF-Dateien.
// Keine Delphi-Exception darf über die DLL-Grenze gelangen.
function ReadBlock(Param: Pointer; Position: Cardinal;
  Buffer: Pointer; Size: Cardinal): Integer; cdecl;
var
  Context: PPDFReadContext;
begin
  Result := 0;
  try
    if (Param = nil) or (Buffer = nil) or (Size > Cardinal(MaxInt)) then Exit;
    Context := PPDFReadContext(Param);
    if Int64(Position) + Int64(Size) > Context^.FileSize then Exit;
    Context^.Stream.Position := Int64(Position);
    if Size <> 0 then Context^.Stream.ReadBuffer(Buffer^, Integer(Size));
    Result := 1;
  except
    Result := 0;
  end;
end;

// Aus InspectorFontEmbedding des FreePDF64-Viewers abgeleitet.
// Nur das eingebettete Schriftprogramm klassifizieren, nicht eine Ersatzschrift.
function DescribeFont(const A: TPdfAPI; Font: Pointer;
  var Partial: Boolean): string;
var
  Buf, Data: TBytes;
  N, RequiredLen, ActualLen: NativeUInt;
  Name, Status, Kind: string;
  Embedded: Integer;
begin
  Result := '';
  if Font = nil then begin Partial := True; Exit; end;
  N := A.FontName(Font, nil, 0);
  if (N = 0) or (N > 65536) then begin Partial := True; Exit; end;
  SetLength(Buf, Integer(N) + 1);
  if A.FontName(Font, PAnsiChar(@Buf[0]), N) <> N then
  begin
    Partial := True;
    Exit;
  end;
  Name := Trim(string(UTF8String(PAnsiChar(@Buf[0]))));
  if Name = '' then begin Partial := True; Exit; end;

  Embedded := A.FontEmbedded(Font);
  case Embedded of
    0: Status := 'Nicht eingebettet';
    1: Status := 'Eingebettet';
  else
    Status := 'Nicht verfügbar';
    Partial := True;
  end;

  Kind := 'Nicht verfügbar';
  if Embedded = 1 then
  begin
    RequiredLen := 0;
    if (A.FontData(Font, nil, 0, RequiredLen) <> 0) and
      (RequiredLen >= 4) and (RequiredLen <= 32 * 1024 * 1024) then
    begin
      SetLength(Data, Integer(RequiredLen));
      ActualLen := 0;
      if (A.FontData(Font, @Data[0], RequiredLen, ActualLen) <> 0) and
        (ActualLen >= 4) and (ActualLen <= RequiredLen) then
      begin
        if (Data[0] = 0) and (Data[1] = 1) and (Data[2] = 0) and (Data[3] = 0) then
          Kind := 'TrueType'
        else if (Data[0] = 79) and (Data[1] = 84) and (Data[2] = 84) and (Data[3] = 79) then
          Kind := 'OpenType (CFF)'
        else if (Data[0] = 37) and (Data[1] = 33) then
          Kind := 'PostScript'
        else if (Data[0] = 128) and (Data[1] = 1) then
          Kind := 'Type 1 (PFB)';
      end;
    end;
  end;
  Result := Name + ' | ' + Status + ' | ' + Kind;
end;

procedure CollectFonts(const A: TPdfAPI; Doc: Pointer; Lines: TStrings);
var
  Rows: TStringList;
  PageFonts: TDictionary<Pointer, string>;
  Page: Pointer;
  PageIndex, PageCount, ObjectCount, I, K: Integer;
  Partial: Boolean;

  // Wie InspectorFontEmbedding auch verschachtelte Form-XObjects prüfen.
  // Die Auswertung nutzt Textobjekte statt einer Abfrage je Zeichen.
  procedure Scan(Obj: Pointer; Depth: Integer);
  var
    Font: Pointer;
    Key: string;
    Index, Count, J: Integer;
    Use: TFontPages;
  begin
    if (Obj = nil) or (Depth > 64) then begin Partial := True; Exit; end;
    case A.ObjectKind(Obj) of
      1: begin
        Font := A.GetFont(Obj);
        if Font = nil then begin Partial := True; Exit; end;
        // Jedes Schriftobjekt nur einmal pro geladener Seite untersuchen.
        if not PageFonts.TryGetValue(Font, Key) then
        begin
          Key := DescribeFont(A, Font, Partial);
          PageFonts.Add(Font, Key);
        end;
        if Key = '' then Exit;
        if not Rows.Find(Key, Index) then
        begin
          Use := TFontPages.Create;
          try
            Index := Rows.AddObject(Key, Use);
          except
            Use.Free;
            raise;
          end;
        end;
        TFontPages(Rows.Objects[Index]).AddPage(PageIndex + 1);
      end;
      5: begin
        Count := A.FormCount(Obj);
        if Count < 0 then begin Partial := True; Exit; end;
        for J := 0 to Count - 1 do
          Scan(A.FormObject(Obj, Cardinal(J)), Depth + 1);
      end;
    end;
  end;

begin
  Rows := TStringList.Create;
  try
    Rows.CaseSensitive := True;
    Rows.Sorted := True;
    Rows.Duplicates := dupIgnore;
    PageFonts := TDictionary<Pointer, string>.Create;
    try
      PageCount := A.CountPages(Doc);
      if PageCount < 0 then
        raise Exception.Create('PDFium konnte die Seitenzahl nicht lesen.');
      Partial := False;
      for PageIndex := 0 to PageCount - 1 do
      begin
        PageFonts.Clear;
        Page := A.LoadPage(Doc, PageIndex);
        if Page = nil then begin Partial := True; Continue; end;
        try
          ObjectCount := A.CountObjects(Page);
          if ObjectCount < 0 then begin Partial := True; Continue; end;
          for I := 0 to ObjectCount - 1 do
            Scan(A.GetObject(Page, I), 0);
        finally
          A.ClosePage(Page);
        end;
      end;
      Lines.Add('Schriftartenübersicht (PDFium)');
      Lines.Add('Anzahl Schriftarten-Einträge: ' + IntToStr(Rows.Count));
      Lines.Add('Name | Einbettungsstatus | Schriftprogramm | Seiten');
      Lines.Add('');
      if Rows.Count = 0 then
        Lines.Add('Keine Textschriftarten gefunden.')
      else
        for K := 0 to Rows.Count - 1 do
          Lines.Add(Rows[K] + ' | ' + TFontPages(Rows.Objects[K]).PageList);
      if Partial then Lines.Add('Achtung: Analyse teilweise unvollständig.');
      Lines.Add('');
      Lines.Add('Erfasst werden Schriftarten verwendeter Textobjekte.');
      Lines.Add('Kodierung, ToUnicode, PDF-Objektnummer und Pfad der Ersatzschrift');
      Lines.Add('werden von dieser PDFium-Auswertung nicht ausgewiesen.');
    finally
      PageFonts.Free;
    end;
  finally
    for K := 0 to Rows.Count - 1 do Rows.Objects[K].Free;
    Rows.Free;
  end;
end;

procedure ReadPDFDocumentFonts(const FileName: string; Lines: TStrings);
var
  Module: HMODULE;
  A: TPdfAPI;
  Doc: Pointer;
  Stream: TFileStream;
  Access: TPDFFileAccess;
  Context: TPDFReadContext;
  DLLPath: string;
  ErrorCode: Cardinal;
begin
  if Lines = nil then Exit;
  DLLPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'pdfium.dll';
  Module := LoadLibraryEx(PChar(DLLPath), 0, LOAD_WITH_ALTERED_SEARCH_PATH);
  if Module = 0 then
    raise Exception.Create('PDFium konnte nicht geladen werden: ' + DLLPath);
  try
    BindPDF(Module, A);
    A.Init();
    try
      Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
      try
        Context.Stream := Stream;
        Context.FileSize := Stream.Size;
        if (Context.FileSize <= 0) or (Context.FileSize > Int64(High(Cardinal))) then
          raise Exception.Create('PDF-Dateigröße außerhalb des unterstützten Bereichs (unter 4 GiB).');
        FillChar(Access, SizeOf(Access), 0);
        Access.FileLen := Cardinal(Context.FileSize);
        Access.GetBlock := ReadBlock;
        Access.Param := @Context;
        Doc := A.Load(@Access, nil);
        if Doc = nil then
        begin
          ErrorCode := A.LastError();
          if ErrorCode = 4 then
            raise Exception.Create('Die PDF ist kennwortgeschützt.');
          raise Exception.CreateFmt('PDFium konnte die PDF nicht öffnen (Fehler %d).', [ErrorCode]);
        end;
        try
          CollectFonts(A, Doc, Lines);
        finally
          A.Close(Doc);
        end;
      finally
        Stream.Free;
      end;
    finally
      A.Done();
    end;
  finally
    FreeLibrary(Module);
  end;
end;

end.
