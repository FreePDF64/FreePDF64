unit uFreePDFTextAnalysis;

interface

// Textsuche und Prüfung der Textebene, ohne externe EXE oder Textdatei.
// Fehler beim Öffnen/Lesen werden als Exception an den Aufrufer gemeldet.
function PDFContainsText(const FileName, SearchText: string;
  CaseSensitive: Boolean): Boolean;
function PDFHasText(const FileName: string): Boolean;

implementation

uses Winapi.Windows, System.Classes, System.SysUtils, System.Character;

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

  TPdfInit = procedure; stdcall;
  TPdfDone = procedure; stdcall;
  TPdfLoad = function(Access: PPDFFileAccess; Password: PAnsiChar): Pointer; stdcall;
  TPdfClose = procedure(Doc: Pointer); stdcall;
  TPdfLastError = function: Cardinal; stdcall;
  TPdfCountPages = function(Doc: Pointer): Integer; stdcall;
  TPdfLoadPage = function(Doc: Pointer; Index: Integer): Pointer; stdcall;
  TPdfClosePage = procedure(Page: Pointer); stdcall;
  TPdfTextLoad = function(Page: Pointer): Pointer; stdcall;
  TPdfTextClose = procedure(TextPage: Pointer); stdcall;
  TPdfTextCount = function(TextPage: Pointer): Integer; stdcall;
  TPdfTextUnicode = function(TextPage: Pointer; Index: Integer): Cardinal; stdcall;
  TPdfFindStart = function(TextPage: Pointer; FindWhat: PWideChar;
    Flags: Cardinal; StartIndex: Integer): Pointer; stdcall;
  TPdfFindNext = function(FindHandle: Pointer): Integer; stdcall;
  TPdfFindClose = procedure(FindHandle: Pointer); stdcall;

  TPdfAPI = record
    Init: TPdfInit;
    Done: TPdfDone;
    Load: TPdfLoad;
    Close: TPdfClose;
    LastError: TPdfLastError;
    CountPages: TPdfCountPages;
    LoadPage: TPdfLoadPage;
    ClosePage: TPdfClosePage;
    TextLoad: TPdfTextLoad;
    TextClose: TPdfTextClose;
    TextCount: TPdfTextCount;
    TextUnicode: TPdfTextUnicode;
    FindStart: TPdfFindStart;
    FindNext: TPdfFindNext;
    FindClose: TPdfFindClose;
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
  A.TextLoad := TPdfTextLoad(ExportAddress(Module, 'FPDFText_LoadPage'));
  A.TextClose := TPdfTextClose(ExportAddress(Module, 'FPDFText_ClosePage'));
  A.TextCount := TPdfTextCount(ExportAddress(Module, 'FPDFText_CountChars'));
  A.TextUnicode := TPdfTextUnicode(ExportAddress(Module, 'FPDFText_GetUnicode'));
  A.FindStart := TPdfFindStart(ExportAddress(Module, 'FPDFText_FindStart'));
  A.FindNext := TPdfFindNext(ExportAddress(Module, 'FPDFText_FindNext'));
  A.FindClose := TPdfFindClose(ExportAddress(Module, 'FPDFText_FindClose'));
end;

// Wie bei der Schriftartenanalyse: Unicode-Pfade, kein vollständiges
// Einlesen auch sehr großer Dokumente und keine Exception über die DLL-Grenze.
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

function HasUsableCharacter(CodePoint: Cardinal): Boolean;
begin
  Result := False;
  // Steuerzeichen, Ersatzzeichen und nicht zugeordnete Zeichen ignorieren.
  if (CodePoint <= 32) or ((CodePoint >= 127) and (CodePoint <= 159)) or
    (CodePoint = $FFFD) or (CodePoint = $FEFF) or (CodePoint > $10FFFF) then Exit;
  if (CodePoint >= $D800) and (CodePoint <= $DFFF) then Exit;
  if CodePoint <= $FFFF then
    Result := not TCharacter.IsWhiteSpace(Char(CodePoint))
  else
    Result := True;
end;

// Es wird jeweils nur eine Seite ausgewertet. Für die Suche wird direkt
// die PDFium-Unicode-Suche verwendet; beim ersten Treffer wird beendet.
// Im Prüfbericht genügt bereits ein verwertbares Unicode-Textzeichen.
function CheckDocument(const A: TPdfAPI; Doc: Pointer; const SearchText: string;
  CaseSensitive, FindText: Boolean): Boolean;
const
  FPDF_MATCHCASE = 1;
var
  Page, TextPage, SearchHandle: Pointer;
  I, J, PageCount, Count: Integer;
  Flags: Cardinal;
  Partial: Boolean;
begin
  Result := False;
  Partial := False;
  Flags := 0;
  if CaseSensitive then Flags := FPDF_MATCHCASE;
  PageCount := A.CountPages(Doc);
  for I := 0 to PageCount - 1 do
  begin
    Page := A.LoadPage(Doc, I);
    if Page = nil then
    begin
      Partial := True;
      Continue;
    end;
    try
      TextPage := A.TextLoad(Page);
      if TextPage = nil then
      begin
        Partial := True;
        Continue;
      end;
      try
        Count := A.TextCount(TextPage);
        if Count < 0 then
        begin
          Partial := True;
          Continue;
        end;
        if Count = 0 then Continue;
        if FindText then
        begin
          SearchHandle := A.FindStart(TextPage, PWideChar(SearchText), Flags, 0);
          if SearchHandle = nil then
          begin
            Partial := True;
            Continue;
          end;
          try
            if A.FindNext(SearchHandle) <> 0 then Exit(True);
          finally
            A.FindClose(SearchHandle);
          end;
        end
        else
          for J := 0 to Count - 1 do
            if HasUsableCharacter(A.TextUnicode(TextPage, J)) then Exit(True);
      finally
        A.TextClose(TextPage);
      end;
    finally
      A.ClosePage(Page);
    end;
  end;
  if Partial then
    raise Exception.Create('Nicht alle PDF-Seiten konnten ausgewertet werden.');
end;

function CheckPDF(const FileName, SearchText: string;
  CaseSensitive, FindText: Boolean): Boolean;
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
          Result := CheckDocument(A, Doc, SearchText, CaseSensitive, FindText);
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

function PDFContainsText(const FileName, SearchText: string;
  CaseSensitive: Boolean): Boolean;
begin
  if SearchText = '' then Exit(False);
  Result := CheckPDF(FileName, SearchText, CaseSensitive, True);
end;

function PDFHasText(const FileName: string): Boolean;
begin
  Result := CheckPDF(FileName, '', False, False);
end;

end.
