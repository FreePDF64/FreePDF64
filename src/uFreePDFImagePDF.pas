unit uFreePDFImagePDF;

interface

type
  TImagePDFProgress = reference to function(Done, Total: Integer): Boolean;

// Erstellt eine PDF mit einer Seite je Bild bzw. TIFF-Frame.
// False bedeutet: abgebrochen, keine neue Zieldatei.
function CreateImagePDF(Source, Target: string;
  const Progress: TImagePDFProgress): Boolean;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Math;

const
  FrameDimensionPage: TGUID = '{7462DC86-6180-4C7E-8E3F-EE7333A7A483}';
  GPRead = 1;
  GP32bppARGB = $0026200A;
  PDFBitmapBGRA = 4;
  PDFBitmapBGRx = 3;

type
  // GDI+ Flat API: Strukturen entsprechen dem nativen Windows-ABI (Win64).
  TGPStartup = record
    Version: Cardinal;
    DebugCallback: Pointer;
    SuppressBackgroundThread: BOOL;
    SuppressExternalCodecs: BOOL;
  end;
  TGPRect = record
    X, Y, Width, Height: Integer;
  end;
  TGPData = record
    Width, Height: Cardinal;
    Stride, PixelFormat: Integer;
    Scan0: Pointer;
    Reserved: NativeUInt;
  end;

  PPdfWriter = ^TPdfWriter;
  TPdfWriteBlock = function(Writer: PPdfWriter; Data: Pointer;
    Size: Cardinal): Integer; cdecl;
  TPdfWriter = record
    Version: Integer;
    WriteBlock: TPdfWriteBlock;
    Stream: TStream;
    Failed: Boolean;
  end;

function GPStartup(out Token: NativeUInt; Input: Pointer;
  Output: Pointer): Integer; stdcall; external 'gdiplus.dll' name 'GdiplusStartup';
procedure GPShutdown(Token: NativeUInt); stdcall;
  external 'gdiplus.dll' name 'GdiplusShutdown';
function GPCreateBitmap(Name: PWideChar; out Image: Pointer): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipCreateBitmapFromFile';
function GPDispose(Image: Pointer): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipDisposeImage';
function GPFrameCount(Image: Pointer; Dimension: Pointer;
  out Count: Cardinal): Integer; stdcall; external 'gdiplus.dll' name 'GdipImageGetFrameCount';
function GPSelectFrame(Image: Pointer; Dimension: Pointer;
  Index: Cardinal): Integer; stdcall; external 'gdiplus.dll' name 'GdipImageSelectActiveFrame';
function GPWidth(Image: Pointer; out Value: Cardinal): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipGetImageWidth';
function GPHeight(Image: Pointer; out Value: Cardinal): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipGetImageHeight';
function GPDpiX(Image: Pointer; out Value: Single): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipGetImageHorizontalResolution';
function GPDpiY(Image: Pointer; out Value: Single): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipGetImageVerticalResolution';
function GPLock(Image: Pointer; Bounds: Pointer; Flags: Cardinal;
  Format: Integer; out Data: TGPData): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipBitmapLockBits';
function GPUnlock(Image: Pointer; var Data: TGPData): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipBitmapUnlockBits';

type
  TPdfInit = procedure; stdcall;
  TPdfDone = procedure; stdcall;
  TPdfNewDoc = function: Pointer; stdcall;
  TPdfCloseDoc = procedure(Doc: Pointer); stdcall;
  TPdfNewPage = function(Doc: Pointer; Index: Integer; W, H: Double): Pointer; stdcall;
  TPdfClosePage = procedure(Page: Pointer); stdcall;
  TPdfNewImage = function(Doc: Pointer): Pointer; stdcall;
  TPdfDestroyObject = procedure(Obj: Pointer); stdcall;
  TPdfNewBitmap = function(W, H, Format: Integer; Buffer: Pointer; Stride: Integer): Pointer; stdcall;
  TPdfBitmapBuffer = function(Bitmap: Pointer): Pointer; stdcall;
  TPdfBitmapStride = function(Bitmap: Pointer): Integer; stdcall;
  TPdfDestroyBitmap = procedure(Bitmap: Pointer); stdcall;
  TPdfSetBitmap = function(Pages: Pointer; Count: Integer; Obj, Bitmap: Pointer): Integer; stdcall;
  TPdfSetMatrix = function(Obj: Pointer; A, B, C, D, E, F: Double): Integer; stdcall;
  TPdfInsertObject = procedure(Page, Obj: Pointer); stdcall;
  TPdfGenerate = function(Page: Pointer): Integer; stdcall;
  TPdfSave = function(Doc: Pointer; Writer: PPdfWriter; Flags: Cardinal): Integer; stdcall;

  TPdfAPI = record
    Init: TPdfInit;
    Done: TPdfDone;
    NewDoc: TPdfNewDoc;
    CloseDoc: TPdfCloseDoc;
    NewPage: TPdfNewPage;
    ClosePage: TPdfClosePage;
    NewImage: TPdfNewImage;
    DestroyObject: TPdfDestroyObject;
    NewBitmap: TPdfNewBitmap;
    BitmapBuffer: TPdfBitmapBuffer;
    BitmapStride: TPdfBitmapStride;
    DestroyBitmap: TPdfDestroyBitmap;
    SetBitmap: TPdfSetBitmap;
    SetMatrix: TPdfSetMatrix;
    InsertObject: TPdfInsertObject;
    Generate: TPdfGenerate;
    Save: TPdfSave;
  end;

var
  ConversionActive: Boolean = False;

procedure CheckGP(Status: Integer; const Operation: string);
begin
  if Status <> 0 then
    raise Exception.CreateFmt('%s fehlgeschlagen (Windows-Grafikdecoder: %d).',
      [Operation, Status]);
end;

procedure CheckPDF(OK: Boolean; const Operation: string);
begin
  if not OK then
    raise Exception.Create('PDFium: ' + Operation + ' fehlgeschlagen.');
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
  A.NewDoc := TPdfNewDoc(ExportAddress(Module, 'FPDF_CreateNewDocument'));
  A.CloseDoc := TPdfCloseDoc(ExportAddress(Module, 'FPDF_CloseDocument'));
  A.NewPage := TPdfNewPage(ExportAddress(Module, 'FPDFPage_New'));
  A.ClosePage := TPdfClosePage(ExportAddress(Module, 'FPDF_ClosePage'));
  A.NewImage := TPdfNewImage(ExportAddress(Module, 'FPDFPageObj_NewImageObj'));
  A.DestroyObject := TPdfDestroyObject(ExportAddress(Module, 'FPDFPageObj_Destroy'));
  A.NewBitmap := TPdfNewBitmap(ExportAddress(Module, 'FPDFBitmap_CreateEx'));
  A.BitmapBuffer := TPdfBitmapBuffer(ExportAddress(Module, 'FPDFBitmap_GetBuffer'));
  A.BitmapStride := TPdfBitmapStride(ExportAddress(Module, 'FPDFBitmap_GetStride'));
  A.DestroyBitmap := TPdfDestroyBitmap(ExportAddress(Module, 'FPDFBitmap_Destroy'));
  A.SetBitmap := TPdfSetBitmap(ExportAddress(Module, 'FPDFImageObj_SetBitmap'));
  A.SetMatrix := TPdfSetMatrix(ExportAddress(Module, 'FPDFImageObj_SetMatrix'));
  A.InsertObject := TPdfInsertObject(ExportAddress(Module, 'FPDFPage_InsertObject'));
  A.Generate := TPdfGenerate(ExportAddress(Module, 'FPDFPage_GenerateContent'));
  A.Save := TPdfSave(ExportAddress(Module, 'FPDF_SaveAsCopy'));
end;

function WritePDFBlock(Writer: PPdfWriter; Data: Pointer; Size: Cardinal): Integer; cdecl;
begin
  Result := 0;
  if Writer^.Failed then Exit;
  try
    if Size > Cardinal(MaxInt) then
      raise EWriteError.Create('PDF-Datenblock zu groß.');
    if Size <> 0 then
      Writer^.Stream.WriteBuffer(Data^, Integer(Size));
    Result := 1;
  except
    // Keine Delphi-Exception über die DLL-Grenze transportieren.
    Writer^.Failed := True;
  end;
end;

function SafeDpi(Value: Single): Double;
begin
  if IsNan(Value) or IsInfinite(Value) or (Value <= 0) then
    Result := 72
  else
    Result := Value;
end;

procedure AddImagePage(const A: TPdfAPI; Doc, Image: Pointer; Index: Integer);
var
  W, H: Cardinal;
  DPIx, DPIy: Single;
  PageW, PageH: Double;
  Rect: TGPRect;
  Data: TGPData;
  Page, Obj, Bitmap, Buffer: Pointer;
  X, Y, Stride, Format: Integer;
  Line: PByte;
  HasAlpha: Boolean;
begin
  CheckGP(GPWidth(Image, W), 'Bildbreite lesen');
  CheckGP(GPHeight(Image, H), 'Bildhöhe lesen');
  if (W = 0) or (H = 0) or (W > Cardinal(MaxInt div 4)) or
    (H > Cardinal(MaxInt)) or (Int64(W) * H > MaxInt div 4) then
    raise Exception.Create('Ungültige oder zu große Bildabmessungen.');
  if GPDpiX(Image, DPIx) <> 0 then DPIx := 72;
  if GPDpiY(Image, DPIy) <> 0 then DPIy := 72;
  PageW := W * 72.0 / SafeDpi(DPIx);
  PageH := H * 72.0 / SafeDpi(DPIy);

  Rect.X := 0;
  Rect.Y := 0;
  Rect.Width := Integer(W);
  Rect.Height := Integer(H);
  FillChar(Data, SizeOf(Data), 0);
  CheckGP(GPLock(Image, @Rect, GPRead, GP32bppARGB, Data), 'Bildpixel lesen');
  try
    if (Data.Scan0 = nil) or (Abs(Int64(Data.Stride)) < Int64(W) * 4) then
      raise Exception.Create('Ungültiger Bildpuffer.');
    // Bei vollständig deckenden Bildern keinen überflüssigen Alpha-Kanal speichern.
    HasAlpha := False;
    for Y := 0 to Integer(H) - 1 do
    begin
      Line := PByte(NativeInt(Data.Scan0) + NativeInt(Y) * Data.Stride + 3);
      for X := 0 to Integer(W) - 1 do
      begin
        if Line^ <> 255 then
        begin
          HasAlpha := True;
          Break;
        end;
        Inc(Line, 4);
      end;
      if HasAlpha then Break;
    end;
    if HasAlpha then Format := PDFBitmapBGRA else Format := PDFBitmapBGRx;
    Bitmap := A.NewBitmap(Integer(W), Integer(H), Format, nil, 0);
    CheckPDF(Bitmap <> nil, 'Bildpuffer erstellen');
    try
      Buffer := A.BitmapBuffer(Bitmap);
      Stride := A.BitmapStride(Bitmap);
      CheckPDF((Buffer <> nil) and (Stride >= Integer(W) * 4), 'Bildpuffer lesen');
      for Y := 0 to Integer(H) - 1 do
        Move(PByte(NativeInt(Data.Scan0) + NativeInt(Y) * Data.Stride)^,
          PByte(NativeInt(Buffer) + NativeInt(Y) * Stride)^, Integer(W) * 4);

      Page := A.NewPage(Doc, Index, PageW, PageH);
      CheckPDF(Page <> nil, 'Seite erstellen');
      try
        Obj := A.NewImage(Doc);
        CheckPDF(Obj <> nil, 'Bildobjekt erstellen');
        try
          CheckPDF(A.SetBitmap(nil, 0, Obj, Bitmap) <> 0, 'Bild einfügen');
          CheckPDF(A.SetMatrix(Obj, PageW, 0, 0, PageH, 0, 0) <> 0,
            'Bildgröße einstellen');
          A.InsertObject(Page, Obj);
          Obj := nil; // Ab hier gehört das Objekt zur Seite.
          CheckPDF(A.Generate(Page) <> 0, 'Seiteninhalt erzeugen');
        finally
          if Obj <> nil then A.DestroyObject(Obj);
        end;
      finally
        A.ClosePage(Page);
      end;
    finally
      A.DestroyBitmap(Bitmap);
    end;
  finally
    GPUnlock(Image, Data);
  end;
end;

function CreateImagePDF(Source, Target: string;
  const Progress: TImagePDFProgress): Boolean;
var
  Module: HMODULE;
  A: TPdfAPI;
  Input: TGPStartup;
  Token: NativeUInt;
  Image, Doc: Pointer;
  Frames, I: Cardinal;
  IsTiff: Boolean;
  Writer: TPdfWriter;
  Temp, DLLPath: string;
  ID: TGUID;
begin
  Result := False;
  if ConversionActive then
    raise Exception.Create('Eine Bildkonvertierung läuft bereits.');
  if SameText(ExpandFileName(Source), ExpandFileName(Target)) then
    raise Exception.Create('Quell- und Zieldatei sind identisch.');
  ConversionActive := True;
  try
    DLLPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'pdfium.dll';
    Module := LoadLibraryEx(PChar(DLLPath), 0, LOAD_WITH_ALTERED_SEARCH_PATH);
    if Module = 0 then
      raise Exception.Create('PDFium konnte nicht geladen werden: ' + DLLPath +
        sLineBreak + SysErrorMessage(GetLastError));
    try
      BindPDF(Module, A);
      A.Init();
      try
        FillChar(Input, SizeOf(Input), 0);
        Input.Version := 1;
        Input.SuppressExternalCodecs := True;
        CheckGP(GPStartup(Token, @Input, nil), 'Windows-Grafikdecoder starten');
        try
          Image := nil;
          CheckGP(GPCreateBitmap(PWideChar(Source), Image), 'Bild öffnen');
          try
            IsTiff := SameText(ExtractFileExt(Source), '.tif') or
              SameText(ExtractFileExt(Source), '.tiff');
            Frames := 1;
            if IsTiff then
              CheckGP(GPFrameCount(Image, @FrameDimensionPage, Frames), 'TIFF-Seiten zählen');
            if (Frames = 0) or (Frames > Cardinal(MaxInt)) then
              raise Exception.Create('Keine gültigen Bildseiten gefunden.');
            Doc := A.NewDoc();
            CheckPDF(Doc <> nil, 'Dokument erstellen');
            try
              for I := 0 to Frames - 1 do
              begin
                if Assigned(Progress) and not Progress(Integer(I), Integer(Frames)) then Exit;
                if IsTiff then
                  CheckGP(GPSelectFrame(Image, @FrameDimensionPage, I), 'TIFF-Seite öffnen');
                AddImagePage(A, Doc, Image, Integer(I));
              end;
              if Assigned(Progress) and not Progress(Integer(Frames), Integer(Frames)) then Exit;
              if CreateGUID(ID) <> 0 then
                raise Exception.Create('Temporärer Dateiname konnte nicht erstellt werden.');
              Temp := IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(Target))) +
                '~fp64-' + GUIDToString(ID) + '.tmp';
              try
                FillChar(Writer, SizeOf(Writer), 0);
                Writer.Version := 1;
                Writer.WriteBlock := WritePDFBlock;
                Writer.Stream := TFileStream.Create(Temp, fmCreate);
                try
                  CheckPDF((A.Save(Doc, @Writer, 0) <> 0) and not Writer.Failed and
                    (Writer.Stream.Size > 0), 'PDF speichern');
                finally
                  Writer.Stream.Free;
                end;
                // Ausgabe erst nach vollständig erfolgreichem Schreiben veröffentlichen.
                if not MoveFileEx(PChar(Temp), PChar(Target), MOVEFILE_WRITE_THROUGH) then
                  RaiseLastOSError;
                Result := True;
              finally
                if FileExists(Temp) then System.SysUtils.DeleteFile(Temp);
              end;
            finally
              A.CloseDoc(Doc);
            end;
          finally
            GPDispose(Image);
          end;
        finally
          GPShutdown(Token);
        end;
      finally
        A.Done();
      end;
    finally
      FreeLibrary(Module);
    end;
  finally
    ConversionActive := False;
  end;
end;

end.
