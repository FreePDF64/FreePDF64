unit uFreePDFDocumentTools;

interface

uses System.Classes;

type
  TPDFExtractResult = record
    Found, Saved, Failed: Integer;
  end;

// Dokumentinformationen für Abschnitt 2 des PDF-Prüfberichts.
procedure AppendPDFiumDocumentInfo(const FileName: string; Lines: TStrings);
// Leeres TargetDir: nur Anlagen auflisten. Sonst zusätzlich extrahieren.
function PDFiumAttachments(const FileName, TargetDir: string;
  Lines: TStrings): TPDFExtractResult;
// Eingebettete JPEGs unverändert; übrige Bildobjekte als PNG.
function PDFiumExtractImages(const FileName, TargetDir: string;
  Lines: TStrings): TPDFExtractResult;

type
  TPDFHTMLProgress = reference to procedure(const Info: string; Completed, Total: Integer);

// Ausgabeordner mit index.html und einzelnen Seitenbildern. Bei Abbruch
// oder Fehler wird kein unvollständiger fertiger HTML-Ordner veröffentlicht.
function PDFiumExportHTML(const FileName, TargetDir: string;
  const Progress: TPDFHTMLProgress; out WarningCount: Integer): Integer;

implementation

uses Winapi.Windows, System.SysUtils, System.Math, System.Generics.Collections, System.IOUtils,
  Vcl.Graphics, Vcl.Imaging.pngimage;

type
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
  TPDFMatrix = record
    A, B, C, D, E, F: Single;
  end;

  TPdfInit = procedure; stdcall;
  TPdfDone = procedure; stdcall;
  TPdfLoad = function(Access: PPDFFileAccess; Password: PAnsiChar): Pointer; stdcall;
  TPdfClose = procedure(Doc: Pointer); stdcall;
  TPdfLastError = function: Cardinal; stdcall;
  TPdfCount = function(Obj: Pointer): Integer; stdcall;
  TPdfItem = function(Obj: Pointer; Index: Integer): Pointer; stdcall;
  TPdfFormItem = function(Obj: Pointer; Index: Cardinal): Pointer; stdcall;
  TPdfRelease = procedure(Obj: Pointer); stdcall;
  TPdfVersion = function(Doc: Pointer; var Version: Integer): Integer; stdcall;
  TPdfPageSize = function(Doc: Pointer; Index: Integer;
    var Width, Height: Double): Integer; stdcall;
  TPdfMeta = function(Doc: Pointer; Tag: PAnsiChar; Buffer: Pointer;
    Len: Cardinal): Cardinal; stdcall;
  TPdfName = function(Obj, Buffer: Pointer; Len: Cardinal): Cardinal; stdcall;
  TPdfAttachmentFile = function(Attachment, Buffer: Pointer; Len: Cardinal;
    var OutLen: Cardinal): Integer; stdcall;
  TPdfPointer = function(Obj: Pointer): Pointer; stdcall;
  TPdfImageFilter = function(Obj: Pointer; Index: Integer; Buffer: PAnsiChar;
    Len: Cardinal): Cardinal; stdcall;
  TPdfImageSize = function(Obj: Pointer; var W, H: Cardinal): Integer; stdcall;
  TPdfGetMatrix = function(Obj: Pointer; var Matrix: TPDFMatrix): Integer; stdcall;
  TPdfSetMatrix = function(Obj: Pointer; var Matrix: TPDFMatrix): Integer; stdcall;
  TPdfRendered = function(Doc, Page, Obj: Pointer): Pointer; stdcall;

  TPdfAPI = record
    Init: TPdfInit;
    Done: TPdfDone;
    Load: TPdfLoad;
    Close: TPdfClose;
    LastError: TPdfLastError;
    CountPages, Security, AttachmentCount, AnnotCount, AnnotSubtype,
      ObjectCount, ObjectKind, FormCount, FilterCount, BmpWidth, BmpHeight,
      BmpFormat, BmpStride: TPdfCount;
    LoadPage, AttachmentItem, AnnotItem, PageObject: TPdfItem;
    FormObject: TPdfFormItem;
    ClosePage, CloseAnnot, BmpDestroy: TPdfRelease;
    Version: TPdfVersion;
    PageSize: TPdfPageSize;
    Meta: TPdfMeta;
    AttachmentName, ImageRaw: TPdfName;
    AttachmentFile: TPdfAttachmentFile;
    AnnotAttachment, ImageBitmap, BmpBuffer: TPdfPointer;
    ImageFilter: TPdfImageFilter;
    ImageSize: TPdfImageSize;
    GetMatrix: TPdfGetMatrix;
    SetMatrix: TPdfSetMatrix;
    Rendered: TPdfRendered;
  end;

  TPDFSession = class
  private
    FModule: HMODULE;
    FInitialized: Boolean;
    FStream: TFileStream;
    FContext: TPDFReadContext;
    FAccess: TPDFFileAccess;
  public
    API: TPdfAPI;
    Doc: Pointer;
    constructor Create(const FileName: string);
    destructor Destroy; override;
  end;

const
  MaxDataSize = 512 * 1024 * 1024;
  MaxImagePixels = 100000000;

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
  A.CountPages := TPdfCount(ExportAddress(Module, 'FPDF_GetPageCount'));
  A.LoadPage := TPdfItem(ExportAddress(Module, 'FPDF_LoadPage'));
  A.ClosePage := TPdfRelease(ExportAddress(Module, 'FPDF_ClosePage'));
  A.Security := TPdfCount(ExportAddress(Module, 'FPDF_GetSecurityHandlerRevision'));
  A.Version := TPdfVersion(ExportAddress(Module, 'FPDF_GetFileVersion'));
  A.PageSize := TPdfPageSize(ExportAddress(Module, 'FPDF_GetPageSizeByIndex'));
  A.Meta := TPdfMeta(ExportAddress(Module, 'FPDF_GetMetaText'));
  A.AttachmentCount := TPdfCount(ExportAddress(Module, 'FPDFDoc_GetAttachmentCount'));
  A.AttachmentItem := TPdfItem(ExportAddress(Module, 'FPDFDoc_GetAttachment'));
  A.AttachmentName := TPdfName(ExportAddress(Module, 'FPDFAttachment_GetName'));
  A.AttachmentFile := TPdfAttachmentFile(ExportAddress(Module, 'FPDFAttachment_GetFile'));
  A.AnnotCount := TPdfCount(ExportAddress(Module, 'FPDFPage_GetAnnotCount'));
  A.AnnotItem := TPdfItem(ExportAddress(Module, 'FPDFPage_GetAnnot'));
  A.CloseAnnot := TPdfRelease(ExportAddress(Module, 'FPDFPage_CloseAnnot'));
  A.AnnotSubtype := TPdfCount(ExportAddress(Module, 'FPDFAnnot_GetSubtype'));
  A.AnnotAttachment := TPdfPointer(ExportAddress(Module, 'FPDFAnnot_GetFileAttachment'));
  A.ObjectCount := TPdfCount(ExportAddress(Module, 'FPDFPage_CountObjects'));
  A.PageObject := TPdfItem(ExportAddress(Module, 'FPDFPage_GetObject'));
  A.ObjectKind := TPdfCount(ExportAddress(Module, 'FPDFPageObj_GetType'));
  A.FormCount := TPdfCount(ExportAddress(Module, 'FPDFFormObj_CountObjects'));
  A.FormObject := TPdfFormItem(ExportAddress(Module, 'FPDFFormObj_GetObject'));
  A.FilterCount := TPdfCount(ExportAddress(Module, 'FPDFImageObj_GetImageFilterCount'));
  A.ImageFilter := TPdfImageFilter(ExportAddress(Module, 'FPDFImageObj_GetImageFilter'));
  A.ImageRaw := TPdfName(ExportAddress(Module, 'FPDFImageObj_GetImageDataRaw'));
  A.ImageSize := TPdfImageSize(ExportAddress(Module, 'FPDFImageObj_GetImagePixelSize'));
  A.GetMatrix := TPdfGetMatrix(ExportAddress(Module, 'FPDFPageObj_GetMatrix'));
  A.SetMatrix := TPdfSetMatrix(ExportAddress(Module, 'FPDFPageObj_SetMatrix'));
  A.Rendered := TPdfRendered(ExportAddress(Module, 'FPDFImageObj_GetRenderedBitmap'));
  A.ImageBitmap := TPdfPointer(ExportAddress(Module, 'FPDFImageObj_GetBitmap'));
  A.BmpWidth := TPdfCount(ExportAddress(Module, 'FPDFBitmap_GetWidth'));
  A.BmpHeight := TPdfCount(ExportAddress(Module, 'FPDFBitmap_GetHeight'));
  A.BmpFormat := TPdfCount(ExportAddress(Module, 'FPDFBitmap_GetFormat'));
  A.BmpStride := TPdfCount(ExportAddress(Module, 'FPDFBitmap_GetStride'));
  A.BmpBuffer := TPdfPointer(ExportAddress(Module, 'FPDFBitmap_GetBuffer'));
  A.BmpDestroy := TPdfRelease(ExportAddress(Module, 'FPDFBitmap_Destroy'));
end;

function ReadBlock(Param: Pointer; Position: Cardinal;
  Buffer: Pointer; Size: Cardinal): Integer; cdecl;
var C: PPDFReadContext;
begin
  Result := 0;
  try
    if (Param = nil) or (Buffer = nil) or (Size > Cardinal(MaxInt)) then Exit;
    C := PPDFReadContext(Param);
    if Int64(Position) + Int64(Size) > C^.FileSize then Exit;
    C^.Stream.Position := Int64(Position);
    if Size <> 0 then C^.Stream.ReadBuffer(Buffer^, Integer(Size));
    Result := 1;
  except
    Result := 0;
  end;
end;

constructor TPDFSession.Create(const FileName: string);
var DLLPath: string; ErrorCode: Cardinal;
begin
  inherited Create;
  DLLPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'pdfium.dll';
  FModule := LoadLibraryEx(PChar(DLLPath), 0, LOAD_WITH_ALTERED_SEARCH_PATH);
  if FModule = 0 then
    raise Exception.Create('PDFium konnte nicht geladen werden: ' + DLLPath);
  BindPDF(FModule, API);
  API.Init();
  FInitialized := True;
  FStream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  FContext.Stream := FStream;
  FContext.FileSize := FStream.Size;
  if (FContext.FileSize <= 0) or (FContext.FileSize > Int64(High(Cardinal))) then
    raise Exception.Create('PDF-Dateigröße außerhalb des unterstützten Bereichs (unter 4 GiB).');
  FillChar(FAccess, SizeOf(FAccess), 0);
  FAccess.FileLen := Cardinal(FContext.FileSize);
  FAccess.GetBlock := ReadBlock;
  FAccess.Param := @FContext;
  Doc := API.Load(@FAccess, nil);
  if Doc = nil then
  begin
    ErrorCode := API.LastError();
    if ErrorCode = 4 then raise Exception.Create('Die PDF ist kennwortgeschützt.');
    raise Exception.CreateFmt('PDFium konnte die PDF nicht öffnen (Fehler %d).', [ErrorCode]);
  end;
end;

destructor TPDFSession.Destroy;
begin
  if Doc <> nil then API.Close(Doc);
  FStream.Free;
  if FInitialized then API.Done();
  if FModule <> 0 then FreeLibrary(FModule);
  inherited;
end;

function ReadMeta(const S: TPDFSession; const Tag: AnsiString): string;
var N: Cardinal; Buf: TBytes;
begin
  Result := '';
  N := S.API.Meta(S.Doc, PAnsiChar(Tag), nil, 0);
  if (N < 2) or (N > 1048576) or Odd(N) then Exit;
  SetLength(Buf, Integer(N));
  if S.API.Meta(S.Doc, PAnsiChar(Tag), @Buf[0], N) = N then
    Result := string(PWideChar(@Buf[0]));
end;

procedure AppendPDFiumDocumentInfo(const FileName: string; Lines: TStrings);
var S: TPDFSession; Count, V, Revision: Integer; W, H: Double;
begin
  S := TPDFSession.Create(FileName);
  try
    Count := S.API.CountPages(S.Doc);
    Lines.Add('2. Seitenzahl: ' + IntToStr(Count) + ' (PDFium)');
    if (Count > 0) and (S.API.PageSize(S.Doc, 0, W, H) <> 0) then
      Lines.Add('   Seitengröße (erste Seite): ' +
        FormatFloat('0.##', W) + ' x ' + FormatFloat('0.##', H) + ' pt')
    else Lines.Add('   Seitengröße: nicht verfügbar');
    Revision := S.API.Security(S.Doc);
    if Revision = -1 then Lines.Add('   Verschlüsselt: nein')
    else if Revision >= 0 then
      Lines.Add('   Verschlüsselt: ja (Sicherheitsrevision ' + IntToStr(Revision) + ')')
    else Lines.Add('   Verschlüsselt: nicht verfügbar');
    if S.API.Version(S.Doc, V) <> 0 then
      Lines.Add('   PDF-Version: ' + IntToStr(V div 10) + '.' + IntToStr(V mod 10))
    else Lines.Add('   PDF-Version: nicht verfügbar');
    Lines.Add('   Titel: ' + ReadMeta(S, 'Title'));
    Lines.Add('   Autor: ' + ReadMeta(S, 'Author'));
  finally
    S.Free;
  end;
end;

// Sichere lokale Namen: keine Unterpfade, ADS oder reservierten Gerätenamen.
function DisplayName(const Name: string): string;
var I: Integer;
begin
  Result := Name;
  for I := 1 to Length(Result) do
    if Ord(Result[I]) < 32 then Result[I] := '_';
end;

function SafeName(const Name: string): string;
var I: Integer; C: Char; Base: string;
begin
  Result := '';
  for C in Name do
    if (Ord(C) < 32) or CharInSet(C, ['\', '/', ':', '*', '?', '"', '<', '>', '|']) then
      Result := Result + '_'
    else Result := Result + C;
  Result := Trim(Result);
  if Length(Result) > 160 then
    Result := Copy(Result, 1, 120) + Copy(ExtractFileExt(Result), 1, 32);
  while (Result <> '') and CharInSet(Result[Length(Result)], ['.', ' ']) do
    Delete(Result, Length(Result), 1);
  if (Result = '') or (Result = '.') or (Result = '..') then Result := 'Anlage';
  I := Pos('.', Result);
  if I > 0 then Base := Copy(Result, 1, I-1) else Base := Result;
  Base := UpperCase(Trim(Base));
  if (Base = 'CON') or (Base = 'PRN') or (Base = 'AUX') or (Base = 'NUL') or
    (Base = 'CONIN$') or (Base = 'CONOUT$') or
    ((Length(Base) = 4) and ((Copy(Base, 1, 3) = 'COM') or (Copy(Base, 1, 3) = 'LPT'))
      and CharInSet(Base[4], ['0'..'9', #$00B9, #$00B2, #$00B3])) then
    Result := '_' + Result;
end;

// CREATE_NEW verhindert auch bei einem gleichzeitig auftauchenden Namen
// das Überschreiben bereits vorhandener Dateien.
function CreateUniqueFile(const Dir, Name: string; out Path: string): THandle;
var Base, Ext, Clean: string; I: Integer; ErrorCode: Cardinal; Attr: Cardinal;
begin
  if not ForceDirectories(Dir) then
    raise Exception.Create('Zielverzeichnis konnte nicht erstellt werden: ' + Dir);
  Clean := SafeName(Name);
  Ext := ExtractFileExt(Clean);
  Base := ChangeFileExt(Clean, '');
  for I := 0 to 999999 do
  begin
    if I = 0 then Path := IncludeTrailingPathDelimiter(Dir) + Clean
    else Path := IncludeTrailingPathDelimiter(Dir) + Base + '_' + IntToStr(I) + Ext;
    Result := CreateFile(PChar(Path), GENERIC_WRITE, 0, nil, CREATE_NEW,
      FILE_ATTRIBUTE_NORMAL, 0);
    if Result <> INVALID_HANDLE_VALUE then Exit;
    ErrorCode := GetLastError;
    Attr := GetFileAttributes(PChar(Path));
    if (ErrorCode <> ERROR_FILE_EXISTS) and (ErrorCode <> ERROR_ALREADY_EXISTS) and
      (Attr = INVALID_FILE_ATTRIBUTES) then RaiseLastOSError(ErrorCode);
  end;
  raise Exception.Create('Kein eindeutiger Dateiname verfügbar.');
end;

function SaveBytes(const Dir, Name: string; const Data: TBytes): string;
var H: THandle; Written: DWORD; OK: Boolean;
begin
  H := CreateUniqueFile(Dir, Name, Result);
  OK := False;
  try
    if Length(Data) <> 0 then
    begin
      if not WriteFile(H, Data[0], DWORD(Length(Data)), Written, nil) then RaiseLastOSError;
      if Written <> DWORD(Length(Data)) then raise Exception.Create('Datei unvollständig geschrieben.');
    end;
    OK := True;
  finally
    CloseHandle(H);
    if not OK then System.SysUtils.DeleteFile(Result);
  end;
end;

function PDFiumAttachments(const FileName, TargetDir: string;
  Lines: TStrings): TPDFExtractResult;
var
  S: TPDFSession;
  Seen: TDictionary<Pointer, Byte>;
  Page, Annot: Pointer;
  I, J, Count, AnnotCount: Integer;
  Stats: TPDFExtractResult;

  procedure AddAttachment(Attachment: Pointer; const Location: string);
  var N, Size, Actual: Cardinal; Buf, Data: TBytes; Name, SavedName: string;
  begin
    if Attachment = nil then
    begin
      Inc(Stats.Failed);
      Lines.Add('WARNUNG: Anlage nicht lesbar (' + Location + ').');
      Exit;
    end;
    if Seen.ContainsKey(Attachment) then Exit;
    Seen.Add(Attachment, 0);
    Inc(Stats.Found);
    Name := 'Anlage_' + IntToStr(Stats.Found);
    try
      N := S.API.AttachmentName(Attachment, nil, 0);
      if (N >= 2) and (N <= 1048576) and not Odd(N) then
      begin
        SetLength(Buf, Integer(N));
        if S.API.AttachmentName(Attachment, @Buf[0], N) = N then
          if PWideChar(@Buf[0])^ <> #0 then Name := string(PWideChar(@Buf[0]));
      end;
      Lines.Add(IntToStr(Stats.Found) + ': ' + DisplayName(Name) + ' (' + Location + ')');
      if TargetDir = '' then Exit;
      Size := 0;
      if S.API.AttachmentFile(Attachment, nil, 0, Size) = 0 then
        raise Exception.Create('Inhalt nicht lesbar.');
      if Size > MaxDataSize then raise Exception.Create('Anlage größer als 512 MiB.');
      SetLength(Data, Integer(Size));
      if Size <> 0 then
      begin
        Actual := 0;
        if (S.API.AttachmentFile(Attachment, @Data[0], Size, Actual) = 0) or
          (Actual <> Size) then raise Exception.Create('Daten unvollständig.');
      end;
      SavedName := SaveBytes(TargetDir, Name, Data);
      Inc(Stats.Saved);
      Lines.Add('   Gespeichert: ' + ExtractFileName(SavedName));
    except
      on E: Exception do
      begin
        Inc(Stats.Failed);
        Lines.Add('   WARNUNG: ' + E.Message);
      end;
    end;
  end;

begin
  Stats := Default(TPDFExtractResult);
  S := TPDFSession.Create(FileName);
  try
    Seen := TDictionary<Pointer, Byte>.Create;
    try
      Count := S.API.AttachmentCount(S.Doc);
      if Count < 0 then
      begin
        Inc(Stats.Failed);
        Lines.Add('WARNUNG: Dokumentanlagen nicht lesbar.');
      end;
      for I := 0 to Count - 1 do
        AddAttachment(S.API.AttachmentItem(S.Doc, I), 'Dokument');
      // PDF-Dateianlagen können auch ausschließlich in Seitenkommentaren stehen.
      for I := 0 to S.API.CountPages(S.Doc) - 1 do
      begin
        Page := S.API.LoadPage(S.Doc, I);
        if Page = nil then
        begin
          Inc(Stats.Failed);
          Lines.Add('WARNUNG: Seite ' + IntToStr(I+1) + ' nicht lesbar.');
          Continue;
        end;
        try
          AnnotCount := S.API.AnnotCount(Page);
          if AnnotCount < 0 then
          begin
            Inc(Stats.Failed);
            Lines.Add('WARNUNG: Kommentare auf Seite ' + IntToStr(I+1) + ' nicht lesbar.');
          end;
          for J := 0 to AnnotCount - 1 do
          begin
            Annot := S.API.AnnotItem(Page, J);
            if Annot = nil then
            begin
              Inc(Stats.Failed);
              Continue;
            end;
            try
              if S.API.AnnotSubtype(Annot) = 17 then // FPDF_ANNOT_FILEATTACHMENT
                AddAttachment(S.API.AnnotAttachment(Annot), 'Seite ' + IntToStr(I+1));
            finally
              S.API.CloseAnnot(Annot);
            end;
          end;
        finally
          S.API.ClosePage(Page);
        end;
      end;
      Lines.Insert(0, 'Anzahl Dateianlagen: ' + IntToStr(Stats.Found) + ' (PDFium)');
      if TargetDir <> '' then
        Lines.Insert(1, 'Gespeichert: ' + IntToStr(Stats.Saved));
      if Stats.Failed > 0 then Lines.Insert(1, 'WARNUNG: Prüfung/Extraktion teilweise unvollständig.');
    finally
      Seen.Free;
    end;
  finally
    S.Free;
  end;
  Result := Stats;
end;

function AsOriginalJPEG(const A: TPdfAPI; Obj: Pointer; out Data: TBytes): Boolean;
var Filter: array[0..31] of AnsiChar; Size: Cardinal;
begin
  Result := False;
  Data := nil;
  if A.FilterCount(Obj) <> 1 then Exit;
  FillChar(Filter, SizeOf(Filter), 0);
  if A.ImageFilter(Obj, 0, @Filter[0], SizeOf(Filter)) <> 10 then Exit;
  if AnsiString(PAnsiChar(@Filter[0])) <> 'DCTDecode' then Exit;
  Size := A.ImageRaw(Obj, nil, 0);
  if (Size < 4) or (Size > MaxDataSize) then Exit;
  SetLength(Data, Integer(Size));
  if A.ImageRaw(Obj, @Data[0], Size) = Size then
    Result := (Data[0] = $FF) and (Data[1] = $D8) and (Data[2] = $FF) and
      (Data[Size-2] = $FF) and (Data[Size-1] = $D9);
  if not Result then Data := nil;
end;

// VCL-PNG-Encoder ohne externe Grafiksoftware. Farbkanäle und Alpha werden
// getrennt übertragen, einschließlich premultiplizierter PDFium-Bitmaps.
function SaveBitmapPNG(const A: TPdfAPI; BM: Pointer; const Dir, Name: string): string;
var
  W, H, Format, Stride, BPP, X, Y, C, Alpha: Integer;
  Source, Src, Dst, AlphaRow: PByte;
  Bmp: TBitmap;
  Png: TPngImage;
  Handle: THandle;
  Stream: THandleStream;
  OK: Boolean;
begin
  W := A.BmpWidth(BM);
  H := A.BmpHeight(BM);
  if (W <= 0) or (H <= 0) or (Int64(W) * H > MaxImagePixels) then
    raise Exception.Create('Ungültige oder zu große Bildabmessungen.');
  Format := A.BmpFormat(BM);
  case Format of
    1: BPP := 1;
    2: BPP := 3;
    3, 4, 5: BPP := 4;
  else
    raise Exception.Create('Unbekanntes PDFium-Bildformat.');
  end;
  Stride := A.BmpStride(BM);
  Source := A.BmpBuffer(BM);
  if (Source = nil) or (Stride < Int64(W) * BPP) then
    raise Exception.Create('Ungültiger Bildpuffer.');
  Bmp := TBitmap.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(W, H);
    for Y := 0 to H-1 do
    begin
      Src := PByte(NativeUInt(Source) + NativeUInt(Y)*NativeUInt(Stride));
      Dst := Bmp.ScanLine[Y];
      for X := 0 to W-1 do
      begin
        if BPP = 1 then
        begin
          Dst[0] := Src[0]; Dst[1] := Src[0]; Dst[2] := Src[0];
        end
        else
          for C := 0 to 2 do
            if Format = 5 then
            begin
              Alpha := Src[3];
              if Alpha = 0 then Dst[C] := 0
              else Dst[C] := Byte(Min(255, (Integer(Src[C])*255 + Alpha div 2) div Alpha));
            end
            else Dst[C] := Src[C];
        Inc(Src, BPP);
        Inc(Dst, 3);
      end;
    end;
    Png := TPngImage.Create;
    try
      Png.Assign(Bmp);
      if Format in [4,5] then
      begin
        Png.CreateAlpha;
        for Y := 0 to H-1 do
        begin
          AlphaRow := PByte(Png.AlphaScanline[Y]);
          Src := PByte(NativeUInt(Source) + NativeUInt(Y)*NativeUInt(Stride));
          for X := 0 to W-1 do
          begin
            AlphaRow[X] := Src[3];
            Inc(Src, BPP);
          end;
        end;
      end;
      Handle := CreateUniqueFile(Dir, Name, Result);
      OK := False;
      try
        Stream := THandleStream.Create(Handle);
        try
          Png.SaveToStream(Stream);
          OK := True;
        finally
          Stream.Free;
        end;
      finally
        CloseHandle(Handle);
        if not OK then System.SysUtils.DeleteFile(Result);
      end;
    finally
      Png.Free;
    end;
  finally
    Bmp.Free;
  end;
end;

function PDFiumExtractImages(const FileName, TargetDir: string;
  Lines: TStrings): TPDFExtractResult;
var S: TPDFSession; Page: Pointer; I, J, Count: Integer; Stats: TPDFExtractResult;

  procedure Scan(Obj: Pointer; Depth: Integer);
  var
    K, N: Integer;
    W, H: Cardinal;
    OldMatrix, Matrix: TPDFMatrix;
    BM: Pointer;
    Data: TBytes;
    Base, SavedName: string;
    Fallback: Boolean;
  begin
    if (Obj = nil) or (Depth > 64) then
    begin
      Inc(Stats.Failed);
      Exit;
    end;
    K := S.API.ObjectKind(Obj);
    if K = 5 then
    begin
      N := S.API.FormCount(Obj);
      if N < 0 then Inc(Stats.Failed);
      for K := 0 to N-1 do
        Scan(S.API.FormObject(Obj, Cardinal(K)), Depth+1);
      Exit;
    end;
    if K <> 3 then Exit;
    Inc(Stats.Found);
    Base := Format('%s-Seite%.4d-Bild%.4d', [ChangeFileExt(ExtractFileName(FileName), ''),
      I+1, Stats.Found]);
    try
      if AsOriginalJPEG(S.API, Obj, Data) then
        SavedName := SaveBytes(TargetDir, Base + '.jpg', Data)
      else
      begin
        if (S.API.ImageSize(Obj, W, H) = 0) or (W = 0) or (H = 0) or
          (UInt64(W)*UInt64(H) > MaxImagePixels) then
          raise Exception.Create('Ungültige oder zu große Bildabmessungen.');
        BM := nil;
        // Für Masken bei originaler Pixelgröße nur im Arbeitsspeicher
        // die Objektmatrix normalisieren, danach wiederherstellen.
        if S.API.GetMatrix(Obj, OldMatrix) <> 0 then
        begin
          FillChar(Matrix, SizeOf(Matrix), 0);
          Matrix.A := W;
          Matrix.D := H;
          if S.API.SetMatrix(Obj, Matrix) <> 0 then
            try
              BM := S.API.Rendered(S.Doc, Page, Obj);
            finally
              if S.API.SetMatrix(Obj, OldMatrix) = 0 then
              begin
                if BM <> nil then S.API.BmpDestroy(BM);
                BM := nil;
                raise Exception.Create('Bildmatrix konnte nicht wiederhergestellt werden.');
              end;
            end;
        end;
        if BM <> nil then
          if (S.API.BmpWidth(BM) <> Integer(W)) or (S.API.BmpHeight(BM) <> Integer(H)) then
          begin
            S.API.BmpDestroy(BM);
            BM := nil;
          end;
        Fallback := BM = nil;
        if Fallback then BM := S.API.ImageBitmap(Obj);
        if BM = nil then raise Exception.Create('Bild nicht dekodierbar.');
        try
          SavedName := SaveBitmapPNG(S.API, BM, TargetDir, Base + '.png');
        finally
          S.API.BmpDestroy(BM);
        end;
        if Fallback then
          Lines.Add('Hinweis: ' + Base + ' – Bildmaske ggf. nicht enthalten.');
      end;
      Inc(Stats.Saved);
      Lines.Add('   ' + ExtractFileName(SavedName));
    except
      on E: Exception do
      begin
        Inc(Stats.Failed);
        Lines.Add('WARNUNG: ' + Base + ': ' + E.Message);
      end;
    end;
  end;

begin
  Stats := Default(TPDFExtractResult);
  S := TPDFSession.Create(FileName);
  try
    for I := 0 to S.API.CountPages(S.Doc)-1 do
    begin
      Page := S.API.LoadPage(S.Doc, I);
      if Page = nil then
      begin
        Inc(Stats.Failed);
        Lines.Add('WARNUNG: Seite ' + IntToStr(I+1) + ' nicht lesbar.');
        Continue;
      end;
      try
        Count := S.API.ObjectCount(Page);
        if Count < 0 then Inc(Stats.Failed);
        for J := 0 to Count-1 do Scan(S.API.PageObject(Page,J),0);
      finally
        S.API.ClosePage(Page);
      end;
    end;
    Lines.Insert(0, 'PDFium – eingebettete Bilder: ' + IntToStr(Stats.Found) +
      '; gespeichert: ' + IntToStr(Stats.Saved));
    if Stats.Failed > 0 then Lines.Insert(1, 'WARNUNG: Extraktion teilweise unvollständig.');
  finally
    S.Free;
  end;
  Result := Stats;
end;


// HTML-Ausgabe: PDFium rendert jede Seite als PNG in Originalproportionen.
// Die reale Unicode-Textebene bleibt für Suche, Auswahl und Textansicht
// erhalten. Links werden nur für interne Ziele und sichere URI-Schemata übernommen.
type
  THTMLPageSize = function(Page: Pointer): Single; stdcall;
  THTMLCreateBitmap = function(W, H, Alpha: Integer): Pointer; stdcall;
  THTMLFillBitmap = function(BM: Pointer; X, Y, W, H: Integer;
    Color: Cardinal): Integer; stdcall;
  THTMLRenderPage = procedure(BM, Page: Pointer; X, Y, W, H, Rotate, Flags: Integer); stdcall;
  THTMLUnicode = function(TextPage: Pointer; Index: Integer): Cardinal; stdcall;
  THTMLCharBox = function(TextPage: Pointer; Index: Integer;
    var L, R, B, T: Double): Integer; stdcall;
  THTMLPageToDevice = function(Page: Pointer; X, Y, W, H, Rotate: Integer;
    PX, PY: Double; var DX, DY: Integer): Integer; stdcall;
  THTMLPermissions = function(Doc: Pointer): Cardinal; stdcall;
  THTMLLinkEnum = function(Page: Pointer; var Position: Integer;
    var Link: Pointer): Integer; stdcall;
  THTMLRectF = record
    Left, Top, Right, Bottom: Single;
  end;
  THTMLLinkRect = function(Link: Pointer; var R: THTMLRectF): Integer; stdcall;
  THTMLLinkDest = function(Doc, Link: Pointer): Pointer; stdcall;
  THTMLDestIndex = function(Doc, Dest: Pointer): Integer; stdcall;
  THTMLActionType = function(Action: Pointer): Cardinal; stdcall;
  THTMLURI = function(Doc, Action, Buffer: Pointer; Len: Cardinal): Cardinal; stdcall;

  THTMLAPI = record
    Width, Height: THTMLPageSize;
    CreateBitmap: THTMLCreateBitmap;
    FillBitmap: THTMLFillBitmap;
    RenderPage: THTMLRenderPage;
    LoadText: TPdfPointer;
    CloseText: TPdfRelease;
    CountChars: TPdfCount;
    CharUnicode: THTMLUnicode;
    CharBox: THTMLCharBox;
    PageToDevice: THTMLPageToDevice;
    Permissions: THTMLPermissions;
    LinkEnum: THTMLLinkEnum;
    LinkRect: THTMLLinkRect;
    LinkDest, ActionDest: THTMLLinkDest;
    DestIndex: THTMLDestIndex;
    LinkAction: TPdfPointer;
    ActionType: THTMLActionType;
    URI: THTMLURI;
  end;

  THTMLBox = record
    L, T, R, B: Integer;
    Valid: Boolean;
  end;

procedure BindHTML(Module: HMODULE; out A: THTMLAPI);
begin
  A.Width := THTMLPageSize(ExportAddress(Module, 'FPDF_GetPageWidthF'));
  A.Height := THTMLPageSize(ExportAddress(Module, 'FPDF_GetPageHeightF'));
  A.CreateBitmap := THTMLCreateBitmap(ExportAddress(Module, 'FPDFBitmap_Create'));
  A.FillBitmap := THTMLFillBitmap(ExportAddress(Module, 'FPDFBitmap_FillRect'));
  A.RenderPage := THTMLRenderPage(ExportAddress(Module, 'FPDF_RenderPageBitmap'));
  A.LoadText := TPdfPointer(ExportAddress(Module, 'FPDFText_LoadPage'));
  A.CloseText := TPdfRelease(ExportAddress(Module, 'FPDFText_ClosePage'));
  A.CountChars := TPdfCount(ExportAddress(Module, 'FPDFText_CountChars'));
  A.CharUnicode := THTMLUnicode(ExportAddress(Module, 'FPDFText_GetUnicode'));
  A.CharBox := THTMLCharBox(ExportAddress(Module, 'FPDFText_GetCharBox'));
  A.PageToDevice := THTMLPageToDevice(ExportAddress(Module, 'FPDF_PageToDevice'));
  A.Permissions := THTMLPermissions(ExportAddress(Module, 'FPDF_GetDocPermissions'));
  A.LinkEnum := THTMLLinkEnum(ExportAddress(Module, 'FPDFLink_Enumerate'));
  A.LinkRect := THTMLLinkRect(ExportAddress(Module, 'FPDFLink_GetAnnotRect'));
  A.LinkDest := THTMLLinkDest(ExportAddress(Module, 'FPDFLink_GetDest'));
  A.ActionDest := THTMLLinkDest(ExportAddress(Module, 'FPDFAction_GetDest'));
  A.DestIndex := THTMLDestIndex(ExportAddress(Module, 'FPDFDest_GetDestPageIndex'));
  A.LinkAction := TPdfPointer(ExportAddress(Module, 'FPDFLink_GetAction'));
  A.ActionType := THTMLActionType(ExportAddress(Module, 'FPDFAction_GetType'));
  A.URI := THTMLURI(ExportAddress(Module, 'FPDFAction_GetURIPath'));
end;

function HTMLEscape(const S: string): string;
begin
  Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
  Result := StringReplace(Result, '''', '&#39;', [rfReplaceAll]);
end;

function UnicodeCharacter(U: Cardinal): string;
begin
  Result := '';
  if (U = 0) or (U > $10FFFF) or ((U >= $D800) and (U <= $DFFF)) then Exit;
  if U < $10000 then Result := Char(U)
  else
  begin
    Dec(U, $10000);
    SetLength(Result, 2);
    Result[1] := Char($D800 + (U shr 10));
    Result[2] := Char($DC00 + (U and $3FF));
  end;
end;

// Transformation über PDFium berücksichtigt Seitendrehung und CropBox.
function DeviceBox(const A: THTMLAPI; Page: Pointer; W, H: Integer;
  L, R, B, T: Double; out Box: THTMLBox): Boolean;
var X, Y, I: Integer; PX, PY: Double;
begin
  Box := Default(THTMLBox);
  Result := False;
  if IsNan(L) or IsNan(R) or IsNan(B) or IsNan(T) or
    IsInfinite(L) or IsInfinite(R) or IsInfinite(B) or IsInfinite(T) then Exit;
  for I := 0 to 3 do
  begin
    if (I and 1) = 0 then PX := L else PX := R;
    if (I and 2) = 0 then PY := B else PY := T;
    if A.PageToDevice(Page, 0, 0, W, H, 0, PX, PY, X, Y) = 0 then Exit;
    if I = 0 then
    begin
      Box.L := X; Box.R := X; Box.T := Y; Box.B := Y;
    end
    else
    begin
      Box.L := Min(Box.L, X); Box.R := Max(Box.R, X);
      Box.T := Min(Box.T, Y); Box.B := Max(Box.B, Y);
    end;
  end;
  Box.L := EnsureRange(Box.L, 0, W);
  Box.R := EnsureRange(Box.R, 0, W);
  Box.T := EnsureRange(Box.T, 0, H);
  Box.B := EnsureRange(Box.B, 0, H);
  Result := (Box.R > Box.L) and (Box.B > Box.T);
  Box.Valid := Result;
end;

procedure MergeBox(var A: THTMLBox; const B: THTMLBox);
begin
  if not B.Valid then Exit;
  if not A.Valid then
  begin
    A := B;
    Exit;
  end;
  A.L := Min(A.L, B.L); A.R := Max(A.R, B.R);
  A.T := Min(A.T, B.T); A.B := Max(A.B, B.B);
end;

function CSSBox(const B: THTMLBox): string;
begin
  Result := 'left:' + IntToStr(B.L) + 'px;top:' + IntToStr(B.T) +
    'px;width:' + IntToStr(B.R-B.L) + 'px;height:' + IntToStr(B.B-B.T) + 'px;';
end;

procedure WriteHTMLText(const A: THTMLAPI; Page: Pointer; W, H: Integer;
  Writer: TStreamWriter; var WarningCount: Integer);
var
  TP: Pointer;
  I, Count: Integer;
  U: Cardinal;
  L, R, B, T: Double;
  Box, LineBox: THTMLBox;
  Ch, Text: string;
  AnyText: Boolean;
  Builder: TStringBuilder;

  procedure FlushLine;
  var LineHeight, LineWidth: Integer;
  begin
    Text := Builder.ToString;
    Builder.Clear;
    if Text <> '' then
    begin
      AnyText := True;
      if LineBox.Valid then
      begin
        LineHeight := Max(1, LineBox.B-LineBox.T);
        LineWidth := Max(1, LineBox.R-LineBox.L);
        Writer.WriteLine('<span class="line" dir="auto" data-width="' +
          IntToStr(LineWidth) + '" style="left:' + IntToStr(LineBox.L) +
          'px;top:' + IntToStr(LineBox.T) + 'px;font-size:' +
          IntToStr(LineHeight) + 'px">' + HTMLEscape(Text) + '</span>');
      end
      else
        // Text ohne verlässliche Koordinaten bleibt im Textmodus zugänglich.
        Writer.WriteLine('<span class="line unplaced" dir="auto">' +
          HTMLEscape(Text) + '</span>');
    end;
    LineBox := Default(THTMLBox);
  end;

begin
  TP := A.LoadText(Page);
  if TP = nil then
  begin
    Inc(WarningCount);
    Writer.WriteLine('<p class="scan-message">Textebene nicht lesbar.</p>');
    Exit;
  end;
  try
    Count := A.CountChars(TP);
    if Count < 0 then
    begin
      Inc(WarningCount);
      Writer.WriteLine('<p class="scan-message">Textebene nicht lesbar.</p>');
      Exit;
    end;
    Builder := TStringBuilder.Create;
    try
      LineBox := Default(THTMLBox);
      AnyText := False;
      for I := 0 to Count-1 do
      begin
        U := A.CharUnicode(TP, I);
        if (U = 13) or (U = 10) then
        begin
          FlushLine;
          Continue;
        end;
        if U = 9 then U := 32;
        if U < 32 then Continue;
        Ch := UnicodeCharacter(U);
        if Ch = '' then Continue;
        Builder.Append(Ch);
        if A.CharBox(TP, I, L, R, B, T) <> 0 then
          if DeviceBox(A, Page, W, H, L, R, B, T, Box) then MergeBox(LineBox, Box);
      end;
      FlushLine;
      if not AnyText then
        Writer.WriteLine('<p class="scan-message">Keine Textebene vorhanden.</p>');
    finally
      Builder.Free;
    end;
  finally
    A.CloseText(TP);
  end;
end;

procedure WriteHTMLLinks(const A: THTMLAPI; Doc, Page: Pointer; W, H, PageCount: Integer;
  Writer: TStreamWriter);
var
  Cursor, DestIndex: Integer;
  Link, Action, Dest: Pointer;
  R: THTMLRectF;
  B: THTMLBox;
  N: Cardinal;
  Buf: TBytes;
  URL, Lower: string;
begin
  Cursor := 0;
  Link := nil;
  while A.LinkEnum(Page, Cursor, Link) <> 0 do
  begin
    if Link = nil then Continue;
    URL := '';
    Dest := A.LinkDest(Doc, Link);
    Action := A.LinkAction(Link);
    if (Dest = nil) and (Action <> nil) then
      if A.ActionType(Action) = 1 then Dest := A.ActionDest(Doc, Action);
    if Dest <> nil then
    begin
      DestIndex := A.DestIndex(Doc, Dest);
      if (DestIndex >= 0) and (DestIndex < PageCount) then
        URL := '#p' + IntToStr(DestIndex+1);
    end
    else if Action <> nil then
      if A.ActionType(Action) = 3 then // PDFACTION_URI
      begin
        N := A.URI(Doc, Action, nil, 0);
        if (N > 1) and (N <= 65536) then
        begin
          SetLength(Buf, Integer(N));
          if (A.URI(Doc, Action, @Buf[0], N) = N) and (Buf[N-1] = 0) then
            URL := string(UTF8String(PAnsiChar(@Buf[0])));
          Lower := LowerCase(URL);
          if not (Lower.StartsWith('https://') or Lower.StartsWith('http://') or
            Lower.StartsWith('mailto:')) then URL := '';
          if (Pos(#13, URL) > 0) or (Pos(#10, URL) > 0) or (Pos(#9, URL) > 0) then
            URL := '';
        end;
      end;
    if URL = '' then Continue;
    if A.LinkRect(Link, R) = 0 then Continue;
    if not DeviceBox(A, Page, W, H, R.Left, R.Right, R.Bottom, R.Top, B) then Continue;
    Writer.WriteLine('<a class="pdf-link" href="' + HTMLEscape(URL) +
      '" title="' + HTMLEscape(URL) + '" aria-label="PDF-Link: ' +
      HTMLEscape(URL) + '" style="' + CSSBox(B) + '"></a>');
  end;
end;

procedure WriteHTMLHeader(Writer: TStreamWriter; S: TPDFSession; const FileName: string;
  Count: Integer);
var Title, Author, Subject, Keywords: string; I: Integer;
begin
  Title := ReadMeta(S, 'Title');
  if Title = '' then Title := ExtractFileName(FileName);
  Author := ReadMeta(S, 'Author');
  Subject := ReadMeta(S, 'Subject');
  Keywords := ReadMeta(S, 'Keywords');
  Writer.WriteLine('<!doctype html><html lang="de"><head><meta charset="utf-8">');
  Writer.WriteLine('<meta name="viewport" content="width=device-width, initial-scale=1">');
  Writer.WriteLine('<title>' + HTMLEscape(Title) + '</title>');
  if Author <> '' then Writer.WriteLine('<meta name="author" content="' + HTMLEscape(Author) + '">');
  if Subject <> '' then Writer.WriteLine('<meta name="description" content="' + HTMLEscape(Subject) + '">');
  if Keywords <> '' then Writer.WriteLine('<meta name="keywords" content="' + HTMLEscape(Keywords) + '">');
  Writer.WriteLine('<meta name="creator" content="' + HTMLEscape(ReadMeta(S, 'Creator')) + '">');
  Writer.WriteLine('<meta name="producer" content="' + HTMLEscape(ReadMeta(S, 'Producer')) + '">');
  Writer.WriteLine('<meta name="creationdate" content="' + HTMLEscape(ReadMeta(S, 'CreationDate')) + '">');
  Writer.WriteLine('<meta name="moddate" content="' + HTMLEscape(ReadMeta(S, 'ModDate')) + '">');
  Writer.WriteLine('<style>');
  Writer.WriteLine('html{background:#e5e7eb;scroll-padding-top:72px}body{margin:0;color:#1c2330;font:14px system-ui,sans-serif}');
  Writer.WriteLine('header{position:sticky;top:0;z-index:5;display:flex;align-items:center;gap:12px;flex-wrap:wrap;padding:12px 18px;background:#fff;border-bottom:1px solid #cbd5e1}');
  Writer.WriteLine('header strong{flex:1;min-width:120px;overflow-wrap:anywhere}button,select{font:inherit;padding:6px 10px}');
  Writer.WriteLine('main{padding:20px}.sheet{margin:0 auto 20px;width:max-content;max-width:none;scroll-margin-top:68px}');
  Writer.WriteLine('.page-label{color:#475569;margin:0 0 5px}.page{position:relative;background:#fff;box-shadow:0 1px 5px #0003;overflow:hidden}');
  Writer.WriteLine('.page-image{display:block;width:100%;height:100%;user-select:none;pointer-events:none}');
  Writer.WriteLine('.line{position:absolute;color:transparent;white-space:pre;font-family:Arial,sans-serif;line-height:1;transform-origin:0 0;cursor:text}');
  Writer.WriteLine('.scan-message{display:none}body.textview .scan-message{display:block;color:#475569}');
  Writer.WriteLine('.line::selection{background:#3b82f66b;color:transparent}.unplaced{clip-path:inset(100%);width:1px;height:1px;overflow:hidden}');
  Writer.WriteLine('.pdf-link{position:absolute;display:block}.pdf-link:focus,.pdf-link:hover{outline:2px solid #2563eb}');
  Writer.WriteLine('body.textview .sheet{width:auto;max-width:900px}body.textview .page{width:auto!important;height:auto!important;padding:24px}');
  Writer.WriteLine('body.textview .page-image,body.textview .pdf-link{display:none}body.textview .line{position:static;display:block;color:#18212b;white-space:pre-wrap;overflow-wrap:anywhere;font:16px/1.5 system-ui,sans-serif!important;transform:none!important}');
  Writer.WriteLine('body.textview .unplaced{clip-path:none;width:auto;height:auto;overflow:visible}body.textview .line::selection{color:#18212b}');
  Writer.WriteLine('@media print{header,.page-label{display:none}html{background:white}main{padding:0}.sheet{margin:0;break-after:page}.page{box-shadow:none}}');
  Writer.WriteLine('</style></head><body><header>');
  Writer.WriteLine('<strong>' + HTMLEscape(Title) + '</strong>');
  Writer.WriteLine('<label for="jump">Seite</label><select id="jump" aria-label="Seite auswählen">');
  for I := 1 to Count do
    Writer.WriteLine('<option value="p' + IntToStr(I) + '">' + IntToStr(I) +
      ' / ' + IntToStr(Count) + '</option>');
  Writer.WriteLine('</select><button id="mode" type="button" aria-pressed="false">Textansicht</button>');
  Writer.WriteLine('</header><main>');
end;

procedure WriteHTMLFooter(Writer: TStreamWriter);
begin
  Writer.WriteLine('</main><script>');
  // Nur lokales UI; PDF-Inhalte werden ausschließlich als HTML-Text ausgegeben.
  Writer.WriteLine('const mode=document.getElementById("mode"),jump=document.getElementById("jump");');
  Writer.WriteLine('jump.addEventListener("change",()=>{const p=document.getElementById(jump.value);if(p)p.scrollIntoView({block:"start"});});');
  Writer.WriteLine('function fit(page){if(document.body.classList.contains("textview"))return;const lines=[...page.querySelectorAll(".line[data-width]")];');
  Writer.WriteLine('for(const l of lines)l.style.transform="none";const widths=lines.map(l=>l.getBoundingClientRect().width);');
  Writer.WriteLine('lines.forEach((l,i)=>{if(widths[i]>0)l.style.transform="scaleX("+Number(l.dataset.width)/widths[i]+")"});}');
  Writer.WriteLine('const visible=new Set();const observer=new IntersectionObserver(es=>{for(const e of es){if(e.isIntersecting){visible.add(e.target);fit(e.target);}else visible.delete(e.target);}}, {rootMargin:"400px"});');
  Writer.WriteLine('document.querySelectorAll(".page").forEach(p=>observer.observe(p));');
  Writer.WriteLine('mode.addEventListener("click",()=>{const on=document.body.classList.toggle("textview");mode.textContent=on?"Seitenansicht":"Textansicht";mode.setAttribute("aria-pressed",String(on));if(!on)visible.forEach(fit)});');
  Writer.WriteLine('</script></body></html>');
end;

function PDFiumExportHTML(const FileName, TargetDir: string;
  const Progress: TPDFHTMLProgress; out WarningCount: Integer): Integer;
const
  MaxRenderPixels = 16000000;
  MaxRenderEdge = 16000;
var
  S: TPDFSession;
  A: THTMLAPI;
  Writer: TStreamWriter;
  Page, BM: Pointer;
  G: TGUID;
  WorkDir, FilePath, ImageName, ParentDir: string;
  WPt, HPt, Scale: Double;
  W, H, CW, CH, I, Count: Integer;
  Created: Boolean;
begin
  Result := 0;
  WarningCount := 0;
  S := TPDFSession.Create(FileName);
  try
    BindHTML(S.FModule, A);
    if (S.API.Security(S.Doc) >= 0) and ((A.Permissions(S.Doc) and $10) = 0) then
      raise Exception.Create('Die PDF gestattet keine Inhaltsentnahme.');
    Count := S.API.CountPages(S.Doc);
    if Count <= 0 then raise Exception.Create('Die PDF enthält keine Seiten.');
    if FileExists(TargetDir) or DirectoryExists(TargetDir) then
      raise Exception.Create('Der HTML-Zielordner ist bereits vorhanden.');
    ParentDir := ExtractFileDir(TargetDir);
    if not ForceDirectories(ParentDir) then raise Exception.Create('Zielverzeichnis nicht verfügbar.');
    CreateGUID(G);
    WorkDir := TargetDir + '.' + GUIDToString(G) + '.tmp';
    if not CreateDirectory(PChar(WorkDir), nil) then RaiseLastOSError;
    Created := True;
    try
      Writer := TStreamWriter.Create(IncludeTrailingPathDelimiter(WorkDir) + 'index.html',
        False, TEncoding.UTF8);
      try
        WriteHTMLHeader(Writer, S, FileName, Count);
        for I := 0 to Count-1 do
        begin
          if Assigned(Progress) then Progress('Seite ' + IntToStr(I+1), I, Count);
          Page := S.API.LoadPage(S.Doc, I);
          if Page = nil then
            raise Exception.CreateFmt('Seite %d konnte nicht geladen werden.', [I+1]);
          try
            WPt := A.Width(Page);
            HPt := A.Height(Page);
            if IsNan(WPt) or IsNan(HPt) or IsInfinite(WPt) or IsInfinite(HPt) or
              (WPt <= 0) or (HPt <= 0) then
              raise Exception.CreateFmt('Ungültiges Seitenformat auf Seite %d.', [I+1]);
            // Standard: 144 dpi, für sehr große Seiten sicher begrenzen.
            Scale := Min(2.0, Min(MaxRenderEdge/Max(WPt, HPt),
              Sqrt(MaxRenderPixels/(WPt*HPt))));
            W := Max(1, Integer(Floor(WPt*Scale)));
            H := Max(1, Integer(Floor(HPt*Scale)));
            Scale := Min(96/72, Scale);
            CW := Max(1, Integer(Round(WPt*Scale)));
            CH := Max(1, Integer(Round(HPt*Scale)));
            BM := A.CreateBitmap(W, H, 0);
            if BM = nil then raise Exception.CreateFmt('Bildspeicher für Seite %d fehlt.', [I+1]);
            try
              A.FillBitmap(BM, 0, 0, W, H, $FFFFFFFF);
              A.RenderPage(BM, Page, 0, 0, W, H, 0, 1 or 2);
              ImageName := Format('page-%.6d.png', [I+1]);
              FilePath := SaveBitmapPNG(S.API, BM, WorkDir, ImageName);
              ImageName := ExtractFileName(FilePath);
            finally
              S.API.BmpDestroy(BM);
            end;
            Writer.WriteLine('<section class="sheet" id="p' + IntToStr(I+1) +
              '"><div class="page-label">Seite ' + IntToStr(I+1) + '</div>');
            Writer.WriteLine('<div class="page" style="width:' + IntToStr(CW) +
              'px;height:' + IntToStr(CH) + 'px">');
            Writer.WriteLine('<img class="page-image" src="' + HTMLEscape(ImageName) +
              '" loading="lazy" decoding="async" alt="Seite ' + IntToStr(I+1) +
              '" width="' + IntToStr(CW) + '" height="' + IntToStr(CH) + '">');
            WriteHTMLText(A, Page, CW, CH, Writer, WarningCount);
            WriteHTMLLinks(A, S.Doc, Page, CW, CH, Count, Writer);
            Writer.WriteLine('</div></section>');
          finally
            S.API.ClosePage(Page);
          end;
        end;
        WriteHTMLFooter(Writer);
        Writer.Flush;
      finally
        Writer.Free;
      end;
      if Assigned(Progress) then Progress('HTML-Export abschließen', Count, Count);
      // Erst wenn alle Seiten vollständig sind, wird der Zielordner sichtbar.
      if not MoveFileEx(PChar(WorkDir), PChar(TargetDir), MOVEFILE_WRITE_THROUGH) then
        RaiseLastOSError;
      Created := False;
      Result := Count;
    finally
      if Created then
        try TDirectory.Delete(WorkDir, True); except end;
    end;
  finally
    S.Free;
  end;
end;

end.
