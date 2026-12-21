program FreePDF64;

uses
  Winapi.Windows,
  Winapi.Messages,
  uFreePDFSearchProcess in 'uFreePDFSearchProcess.pas',
  uPortableViewerLauncher in 'uPortableViewerLauncher.pas',
  uFreePDFImagePDF in 'uFreePDFImagePDF.pas',
  uFreePDFFontAnalysis in 'uFreePDFFontAnalysis.pas',
  uFreePDFTextAnalysis in 'uFreePDFTextAnalysis.pas',
  uFreePDFDocumentTools in 'uFreePDFDocumentTools.pas',
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Themes,
  Vcl.Styles,
  LMDShConsts in 'LMDShConsts.pas',
  FreePDF64_Unit in 'FreePDF64_Unit.pas' {FreePDF64_Form},
  DokuInfo_Unit in 'DokuInfo_Unit.pas' {DokuInfo_Form},
  Einstellungen_Unit in 'Einstellungen_Unit.pas' {Einstellungen_Form},
  Encrypt_Unit in 'Encrypt_Unit.pas' {Encrypt_Form},
  Seiten_Unit in 'Seiten_Unit.pas' {Seiten_Form},
  Favoriten_Unit in 'Favoriten_Unit.pas' {Favoriten_Form},
  Info_Unit in 'Info_Unit.pas' {Info_Form},
  FreePDF64_Notify_Unit in 'FreePDF64_Notify_Unit.pas' {FreePDF64_Notify},
  Einstellungen_Hilfe_Unit in 'Einstellungen_Hilfe_Unit.pas' {Einstellungen_Hilfe_Form},
  Favoriten2_Unit in 'Favoriten2_Unit.pas' {Favoriten2_Form},
  Wasserzeichen_Unit in 'Wasserzeichen_Unit.pas' {Wasserzeichen_Form},
  Zusatz_Unit in 'Zusatz_Unit.pas' {Zusatz_Form},
  Splashscreen_Unit in 'Splashscreen_Unit.pas' {Splashscreen_Form},
  Dateianlage_Unit in 'Dateianlage_Unit.pas' {Dateianlage_Form},
  Status_Unit in 'Status_Unit.pas' {Status_Form},
  Auswahl_Unit in 'Auswahl_Unit.pas' {Auswahl_Form},
  uFreePDFFileConflict in 'uFreePDFFileConflict.pas',
  Suchen in 'Suchen.pas' {Suche_Form},
  Anleitung_Unit in 'Anleitung_Unit.pas' {Anleitung_Form},
  Suche_Info_Unit in 'Suche_Info_Unit.pas' {Suche_Info},
  FreePDF64PrinterConfig in '..\FreePDF64_PostScriptPrinter\Source\FreePDF64PrinterConfig.pas';


const
  MainProgramWindowMarker = 'FreePDF64.MainProgram.Window.v1';
  WM_ACTIVATE_FREEPDF_MAIN = $8000 + 194;

function FindMainProgramWindow(Wnd: HWND; Data: LPARAM): BOOL; stdcall;
begin
  Result := True;
  if GetProp(Wnd, PChar(MainProgramWindowMarker)) <> 0 then
  begin
    PHandle(Data)^ := Wnd;
    Result := False;
  end;
end;

function ActivateRunningMainProgram: Boolean;
var
  Wnd: HWND;
  TargetPID: DWORD;
begin
  Wnd := 0;
  EnumWindows(@FindMainProgramWindow, LPARAM(@Wnd));
  Result := (Wnd <> 0) and IsWindow(Wnd);
  if not Result then Exit;
  TargetPID := 0;
  GetWindowThreadProcessId(Wnd, @TargetPID);
  if TargetPID <> 0 then
    AllowSetForegroundWindow(TargetPID);
  PostMessage(Wnd, WM_ACTIVATE_FREEPDF_MAIN, 0, 0);
end;

type
  TPDFExceptionHandler = class
    procedure HandleException(Sender: TObject; E: Exception);
  end;

procedure TPDFExceptionHandler.HandleException(Sender: TObject; E: Exception);
begin
  // Unterdrueckt ausschliesslich den VCL-Fehlerdialog fuer EAccessViolation.
  // Ein ungueltiger Speicherzugriff wird dadurch NICHT repariert.
  if E is EAccessViolation then
    Exit;
  Application.ShowException(E);
end;

var
  hMutex: THandle;
  PreviousProcess: THandle;
  PreviousPID: Integer;
  MutexName: string;
  ForceMainMode: Boolean;
  PDFDatei: string;
  PDFModus: Boolean;
  EmptyIndependentViewer: Boolean;
  PDFDateien: TStringList;
  I: Integer;
  ExceptionHandler: TPDFExceptionHandler;
begin
  // Der Suchmodus umgeht Eininstanzprüfung, Hauptformular, Drucker-
  // Überwachung und Tray-Initialisierung vollständig.
  if (ParamCount > 0) and SameText(ParamStr(1), '--search') then
  begin
    try
      if ParamCount <> 2 then
        raise Exception.Create('Ungültige Suchparameter.');
      ReadSearchContext(ParamStr(2));
      Application.Initialize;
      Application.MainFormOnTaskbar := True;
      Application.Title := 'FreePDF64 - Suche';
      Application.CreateForm(TSuche_Form, Suche_Form);
      Application.CreateForm(TSuche_Info, Suche_Info);
      Application.Run;
    except
      on E: Exception do Application.ShowException(E);
    end;
  end
  else
  begin
  hMutex := 0;
  // Wurde FreePDF64 mit einem PDF-Dateipfad gestartet
  // (z. B. durch Doppelklick im Windows-Explorer)?
  PDFDatei := '';
  PDFModus := False;
  EmptyIndependentViewer := False;
  ForceMainMode := False;

  PDFDateien := TStringList.Create;
  try
    for I := 1 to ParamCount do
    begin
      if SameText(ParamStr(I), '--main') then
      begin
        ForceMainMode := True;
        Continue;
      end;
      // Die Sitzungsdaten sind kein Dateipfad (ggf. sehr lange Base64-Daten).
      if (I = 2) and (ParamCount = 4) and ForceMainMode and
         SameText(ParamStr(I), '--restart-state') then Break;
      if SameText(ParamStr(I), '--viewer-empty') then
      begin
        EmptyIndependentViewer := True;
        Continue;
      end;
      if SameText(ParamStr(I), '--viewer-independent') then
      begin
        Continue;
      end;
      PDFDatei := ExpandFileName(ParamStr(I));
      if SameText(ExtractFileExt(PDFDatei), '.pdf') and FileExists(PDFDatei) then
        PDFDateien.Add(PDFDatei);
    end;
    PDFModus := ((PDFDateien.Count > 0) or EmptyIndependentViewer) and
      not ForceMainMode;

    // PDF-Dateien niemals im Hauptprozess darstellen.
    if PDFModus then
    begin
      if PDFDateien.Count > 0 then
        OpenPDFsPortable(PDFDateien);
      if EmptyIndependentViewer and (PDFDateien.Count = 0) then
        OpenPortableViewer;
      Halt(0);
    end;

  // Beim administrativen Neustart zuerst das Ende der alten Instanz abwarten.
  if (ParamCount = 4) and SameText(ParamStr(2), '--restart-state') then
  begin
    if not TryStrToInt(ParamStr(3), PreviousPID) or (PreviousPID <= 0) then Halt(1);
    PreviousProcess := OpenProcess(SYNCHRONIZE, False, DWORD(PreviousPID));
    if PreviousProcess <> 0 then
    begin
      try
        if WaitForSingleObject(PreviousProcess, 60000) <> WAIT_OBJECT_0 then
        begin
          MessageBox(0, 'Die bisherige FreePDF64-Instanz wurde nicht beendet.',
            'FreePDF64', MB_ICONWARNING or MB_OK);
          Halt(1);
        end;
      finally
        CloseHandle(PreviousProcess);
      end;
    end;
  end;

  begin
    MutexName := 'Local\FreePDF64_MainProgram_SingleInstance_v2';
    hMutex := CreateMutex(nil, True, PChar(MutexName));
    if (ParamCount = 4) and SameText(ParamStr(2), '--restart-state') then
      for I := 1 to 600 do
      begin
        if (hMutex <> 0) and (GetLastError <> ERROR_ALREADY_EXISTS) then Break;
        if hMutex <> 0 then CloseHandle(hMutex);
        Sleep(100);
        hMutex := CreateMutex(nil, True, PChar(MutexName));
      end;
    if hMutex = 0 then
    begin
      MessageBox(0, 'Die Instanzpruefung konnte nicht initialisiert werden.',
        'FreePDF64', MB_ICONERROR or MB_OK);
      Halt(1);
    end;
    if GetLastError = ERROR_ALREADY_EXISTS then
    begin
      CloseHandle(hMutex);
      // Bei parallelem Start kann das Hauptfenster noch im Aufbau sein.
      for I := 1 to 40 do
      begin
        if ActivateRunningMainProgram then Break;
        Sleep(100);
      end;
      Halt(0);
    end;
  end;

  try
  Application.Initialize;
  // Nur der eigenstaendige Explorer-Prozess beendet sich mit dem letzten PDF.
  // Ein regulaer gestartetes Hauptprogramm bleibt im Speicher.
  ExceptionHandler := TPDFExceptionHandler.Create;
  Application.OnException := ExceptionHandler.HandleException;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'FreePDF64';

  // PDF-Dateien werden vor der Initialisierung bereits an den externen
  // FreePDF64ViewerPortable weitergeleitet. Hier startet nur das Hauptprogramm.

  Application.CreateForm(TFreePDF64_Form, FreePDF64_Form);
  SetProp(FreePDF64_Form.Handle, PChar('FreePDF64.MainProgram.Window.v1'), THandle(1));
  Application.CreateForm(TEinstellungen_Form, Einstellungen_Form);
  Application.CreateForm(TAuswahl_Form, Auswahl_Form);
  Application.CreateForm(TEncrypt_Form, Encrypt_Form);
  Application.CreateForm(TDokuInfo_Form, DokuInfo_Form);
  Application.CreateForm(TSeiten_Form, Seiten_Form);
  Application.CreateForm(TFavoriten_Form, Favoriten_Form);
  Application.CreateForm(TInfo_Form, Info_Form);
  Application.CreateForm(TFreePDF64_Notify, FreePDF64_Notify);
  Application.CreateForm(TEinstellungen_Hilfe_Form, Einstellungen_Hilfe_Form);
  Application.CreateForm(TFavoriten2_Form, Favoriten2_Form);
  Application.CreateForm(TWasserzeichen_Form, Wasserzeichen_Form);
  Application.CreateForm(TZusatz_Form, Zusatz_Form);
  Application.CreateForm(TDateianlage_Form, Dateianlage_Form);
  Application.CreateForm(TStatus_Form, Status_Form);
  Application.CreateForm(TAnleitung_Form, Anleitung_Form);

  try
    // Splashscreen nur bei aktivierter Option einmalig erzeugen und anzeigen.
    // Er wird bewusst nicht mehr automatisch mit den anderen Formularen erzeugt.
    if FreePDF64_Form.Splash1.Checked then
    begin
      Splashscreen_Form := TSplashscreen_Form.Create(Application);
      try
        Splashscreen_Form.Position := poScreenCenter;
        Splashscreen_Form.ShowModal;
      finally
        FreeAndNil(Splashscreen_Form);
      end;
    end;
    Application.Run;
  finally
    Application.OnException := nil;
    ExceptionHandler.Free;
  end;

  if hMutex <> 0 then
    CloseHandle(hMutex);
  except
    // Auch Exceptions waehrend der Formularinitialisierung abfangen.
    // Der betroffene Startvorgang wird dann ohne Fehlerdialog beendet.
    on E: EAccessViolation do
      ;
  end;
  finally
    PDFDateien.Free;
  end;
  end; // normaler Haupt-/Viewer-Start
end.
