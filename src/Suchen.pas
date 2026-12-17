//
// Programmname: FreePDF64
//

unit Suchen;

interface

uses
  Winapi.Windows, Winapi.PsAPI, Winapi.Messages, System.SysUtils, System.Variants, System.Diagnostics,
  System.Classes, Vcl.Graphics, Vcl.Controls, System.IOUtils,
  Vcl.StdCtrls, Vcl.Forms, Vcl.Dialogs, Vcl.ExtCtrls, Vcl.ComCtrls,
  Vcl.Buttons, Vcl.ImgList, Vcl.FileCtrl, IniFiles, Vcl.Menus, System.DateUtils,
  ShellAPI, Vcl.WinXCtrls, ShlObj, ActiveX, StrUtils, Types, Masks,
  LMDShBase, LMDShDlg, CommCtrl, MMSystem, LMDCustomComponent, Vcl.Samples.Spin;

type
  TZeit = (zCreation, zLastAccess, zLastWrite);
  // Erstellt, letzter Zugriff, letzte Änderung
type
  TFileAttributes = set of (ReadOnly, Hidden, SysFile, VolumeId, Directory, Archive, AnyFile);

type
  TByteStringFormat = (bsfDefault, bsfBytes, bsfKB, bsfMB, bsfGB, bsfTB);

type
  TSuche_Form = class(TForm)
    Panel_oben: TPanel;
    DirCheckbox: TCheckBox;
    Suchpanel: TPanel;
    StatusBar1: TStatusBar;
    ButtonHoch: TButton;
    Browse: TButton;
    Label1: TLabel;
    Label2: TLabel;
    FileField: TComboBox;
    StopSearchButton: TBitBtn;
    StartSearchButton: TBitBtn;
    HiddenCheckbox: TCheckBox;
    SearchField: TComboBox;
    Label4: TLabel;
    SearchMaxDate: TDateTimePicker;
    SearchMinDate: TDateTimePicker;
    DatumCheckBox: TCheckBox;
    ButtonRoot: TButton;
    FilesFoldersCB: TComboBox;
    FileSizeCombo: TComboBox;
    SizeAuswahl: TComboBox;
    Splitter1: TSplitter;
    Clear: TSpeedButton;
    PanelBottom: TPanel;
    Btn_2: TSpeedButton;
    Btn_6: TSpeedButton;
    Btn_1: TSpeedButton;
    Btn_5: TSpeedButton;
    Btn_4: TSpeedButton;
    UmbenennenCB: TCheckBox;
    ListBox1: TListBox;
    Btn_3: TSpeedButton;
    LMDShellSysBrowseDialog1: TLMDShellSysBrowseDialog;
    Btn_0: TSpeedButton;
    Timer1: TTimer;
    SuchergebnisBtn: TBitBtn;
    TextCB: TComboBox;
    LabelTextCB: TLabel;
    DateigroesseLabel: TLabel;
    MainMenu1: TMainMenu;
    Editor1: TMenuItem;
    DateiInfo1: TMenuItem;
    Kopieren1: TMenuItem;
    Bewegen1: TMenuItem;
    Lschen1: TMenuItem;
    Markieren1: TMenuItem;
    Info: TButton;
    AlterCB: TCheckBox;
    AgeAuswahl: TComboBox;
    AgeSizeEdit: TSpinEdit;
    FileSize: TSpinEdit;
    DTP: TDateTimePicker;
    DateiCheckBox: TCheckBox;
    Gehezu1: TMenuItem;
    Btn_8: TSpeedButton;
    SuchergebnisCB: TCheckBox;
    SucheEdit: TEdit;
    AnzeigenPanel: TPanel;
    TextLb: TLabel;
    PDFCB: TCheckBox;
    procedure ButtonHochClick(Sender: TObject);
    procedure BrowseClick(Sender: TObject);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FileFieldDropDown(Sender: TObject);
    procedure StopSearchButtonClick(Sender: TObject);
    procedure StartSearchButtonClick(Sender: TObject);
    procedure SearchFieldDropDown(Sender: TObject);
    procedure DateiinsQuellverzeichniskopieren1Click(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure DatumCheckBoxClick(Sender: TObject);
    procedure ButtonRootClick(Sender: TObject);
    procedure FilesFoldersCBChange(Sender: TObject);
    procedure FileSizeKeyPress(Sender: TObject; var Key: Char);
    procedure FileSizeEnter(Sender: TObject);
    procedure FileSizeClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure Btn_4Click(Sender: TObject);
    procedure Btn_0Click(Sender: TObject);
    procedure Timer1Timer(Sender: TObject);
    procedure SuchpanelResize(Sender: TObject);
    procedure ListBox1Click(Sender: TObject);
    procedure ListBox1DblClick(Sender: TObject);
    procedure ListBox1MouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_1Click(Sender: TObject);
    procedure Btn_2Click(Sender: TObject);
    procedure Btn_3Click(Sender: TObject);
    procedure SuchergebnisBtnClick(Sender: TObject);
    procedure TextCBDropDown(Sender: TObject);
    procedure Editor1Click(Sender: TObject);
    procedure DateiInfo1Click(Sender: TObject);
    procedure Kopieren1Click(Sender: TObject);
    procedure Bewegen1Click(Sender: TObject);
    procedure Lschen1Click(Sender: TObject);
    procedure Markieren1Click(Sender: TObject);
    procedure InfoClick(Sender: TObject);
    procedure AlterCBClick(Sender: TObject);
    procedure DateiCheckBoxClick(Sender: TObject);
    procedure ListBox1DrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure SucheEditChange(Sender: TObject);
    procedure Panel_obenEnter(Sender: TObject);
    procedure MoveSelectedItemsToTop(ListBox: TListBox);
    procedure AnzeigenPanelClick(Sender: TObject);
    procedure Btn_8Click(Sender: TObject);
    procedure FileFieldCloseUp(Sender: TObject);
    procedure SuchergebnisCBClick(Sender: TObject);
    public
      { Public-Deklarationen }
      procedure PlaySoundFile(FileName: string);
      procedure FileFieldChange(Sender: TObject);
      procedure SuspendForMemoPreview;
      procedure RestoreAfterPreview;
    private
      { Private-Deklarationen }
      flbHorzScrollWidth: Integer;
      FHorzExtentPending: Boolean;
      FLastLiveResultsUpdate: UInt64;
      BrowseHook: HHOOK;
      FLastPersistent: string;
      FWaitForm: TForm;
      FZipResults: Boolean;
      FSearchResults: TStringList;
      FSearchResultsLower: TStringList;
      FSearchEditBusy: Boolean;
      FPreviewSuspended: Boolean;
      SearchStopwatch: TStopwatch;
      // Kandidaten der letzten Suche. Bei erweitertem Suchtext
      // wird nur diese verkleinerte Menge weiter geprüft.
      FSearchLastText: string;
      FSearchCandidates: TArray<Integer>;
      FSearchDebounceTimer: TTimer;
      FPendingSearchText: string;
      procedure EnableResultBufferedPainting;
      function PublishLiveSearchResults: Boolean;
      procedure WMApplySearchExtent(var Msg: TMessage); message WM_APP + 210;
      procedure ExecuteResultSearch;
      procedure SearchDebounceTimer(Sender: TObject);
      procedure ListBox1Data(Control: TWinControl; Index: Integer; var Data: string);
      function ListBox1DataFind(Control: TWinControl; FindString: string): Integer;
      procedure DeleteSelectedResults;
      procedure DeleteResults(APermanent: Boolean);
      procedure TransferSelectedResults(AMove: Boolean);
      procedure ShowSearchWait;
      procedure HideSearchWait;
      procedure CenterSearchWait;
      procedure PumpSearchMessages;
      procedure RebuildSearchLowerCache;
      procedure ResetResultSearchCache;
      function IsShortCut(var Message: TWMKey): Boolean; override;
      procedure PositioniereSucheControls;
      procedure FormatiereText(const AText: string; AStyle: TFontStyles);
    public
      property PreviewSuspended: Boolean read FPreviewSuspended;
    end;

var
  Suche_Form: TSuche_Form;
  // Globale Variablen
  StopSuche, Links, Rechts, ExactMatch, AltLeftDown: Boolean;
  Zaehler, SFHStart, SFHResize: Integer;
  SuchZaehler: Int64;
  Anzeige: String;

implementation

{$R *.dfm}

uses Winapi.Dwmapi, System.Zip, System.Generics.Collections, uFreePDFFileConflict, FreePDF64_Unit, FreePDF64_Notify_Unit, Einstellungen_Unit, Suche_Info_Unit, uPortableViewerLauncher;

// Gemeinsamer Verlauf fuer alle drei Such-ComboBoxen.
// Der zuletzt verwendete Wert steht oben; gleiche Werte erscheinen nur einmal.
procedure BereinigeSuchverlauf(ACombo: TComboBox);
var
  I, J: Integer;
begin
  ACombo.Items.BeginUpdate;
  try
    I := 0;
    while I < ACombo.Items.Count do
    begin
      if Trim(ACombo.Items[I]) = '' then
        ACombo.Items.Delete(I)
      else
      begin
        J := 0;
        while J < I do
        begin
          if SameText(Trim(ACombo.Items[J]), Trim(ACombo.Items[I])) then
            Break;
          Inc(J);
        end;
        if J < I then
          ACombo.Items.Delete(I)
        else
          Inc(I);
      end;
    end;
  finally
    ACombo.Items.EndUpdate;
  end;
end;

procedure MerkeSuchverlauf(ACombo: TComboBox);
var
  I: Integer;
  S: string;
begin
  S := Trim(ACombo.Text);
  BereinigeSuchverlauf(ACombo);
  if S = '' then Exit;
  ACombo.Items.BeginUpdate;
  try
    I := ACombo.Items.Count - 1;
    while I >= 0 do
    begin
      if SameText(Trim(ACombo.Items[I]), S) then
        ACombo.Items.Delete(I);
      Dec(I);
    end;
    ACombo.Items.Insert(0, S);
  finally
    ACombo.Items.EndUpdate;
  end;
  ACombo.Text := S;
end;

procedure LoescheAlteSuchverlaufsSchluessel(AIni: TIniFile);
var
  Keys: TStringList;
  I: Integer;
begin
  Keys := TStringList.Create;
  try
    AIni.ReadSection('Search', Keys);
    for I := Keys.Count - 1 downto 0 do
      if SameText(Copy(Keys[I], 1, 9), 'FileField') or
         SameText(Copy(Keys[I], 1, 11), 'SearchField') or
         SameText(Copy(Keys[I], 1, 10), 'Textsearch') then
        AIni.DeleteKey('Search', Keys[I]);
  finally
    Keys.Free;
  end;
end;

procedure TSuche_Form.PositioniereSucheControls;
begin
  // SucheEdit rechts unten in der ListBox
  SucheEdit.Left := ListBox1.Left + ListBox1.Width - SucheEdit.Width - AnzeigenPanel.Width - 26;
  SucheEdit.Top  := ListBox1.Top + ListBox1.Height - SucheEdit.Height - 5;

  // AnzeigenPanel direkt rechts neben SucheEdit,
  AnzeigenPanel.Left := SucheEdit.Left + SucheEdit.Width;
  AnzeigenPanel.Top  := ListBox1.Top + ListBox1.Height - AnzeigenPanel.Height - 5;
end;


function TSuche_Form.IsShortCut(var Message: TWMKey): Boolean;
begin
  if ListBox1.Focused and (Message.CharCode = VK_DELETE) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssShift]) then
  begin
    DeleteResults(True);
    Exit(True);
  end;
  if ListBox1.Focused and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = []) then
    case Message.CharCode of
      VK_F3: begin Btn_8.Click; Exit(True); end;
      VK_F4: if FZipResults then begin Btn_1.Click; Exit(True); end;
      VK_F9: if FZipResults then begin Btn_0.Click; Exit(True); end;
      VK_F5: begin Btn_2.Click; Exit(True); end;
      VK_F6: begin Btn_3.Click; Exit(True); end;
      VK_F8, VK_DELETE: begin Btn_4.Click; Exit(True); end;
    end;
  if Message.CharCode = VK_F2 then
  begin
    SuchergebnisCB.Checked := not SuchergebnisCB.Checked;

    if SuchergebnisCB.Checked then
    begin
      SucheEdit.Text        := '';
      SucheEdit.Visible     := True;
      AnzeigenPanel.Visible := True;

      PositioniereSucheControls;

      SucheEdit.Color     := $00E8F1FF;
      AnzeigenPanel.Color := $00D6E8FF;

      if SucheEdit.CanFocus then
        SucheEdit.SetFocus;
    end else
    begin
      SucheEdit.Visible     := False;
      AnzeigenPanel.Visible := False;

      SucheEdit.Color     := clWhite;
      AnzeigenPanel.Color := clWhite;
    end;

    Result := True;
    Exit;
  end;

  Result := inherited IsShortCut(Message);
end;

procedure TSuche_Form.Panel_obenEnter(Sender: TObject);
begin
  SucheEdit.Visible     := False;
  AnzeigenPanel.Visible := False;
end;

procedure TSuche_Form.PlaySoundFile(FileName: string);
begin
  if FileExists(FileName) then
    PlaySound(pchar(FileName), 0, SND_ASYNC or SND_FILENAME);

  { Flags are:
    SND_SYNC  =0 = Start playing, and wait for the sound to finish
    SND_ASYNC =1 = Start playing, and don't wait to return
    SND_LOOP  =8 = Keep looping the sound until another sound is played }
end;

// Explorer-Contextmenü öffnen!
procedure ContextMenuForFile(Wnd: HWND; FileName: String; X, Y: Integer);
Var
  ContextMenu: IContextMenu;
  Popup: HMENU;
  CmdInfo: TCMInvokeCommandInfo;
  PIDL: PItemIDList;
  ShellFolder: IShellFolder;
  Eaten, Attr: LongWord;
  FileDir: String;
begin
  if SHGetDesktopFolder(ShellFolder) <> NO_ERROR then
    Exit;
  FileDir := ExtractFileDir(FileName);
  FileName := ExtractFileName(FileName);
  if (FileDir <> '') and
    ((ShellFolder.ParseDisplayName(Wnd, NIL, pchar(FileDir), Eaten, PIDL,
    Attr) <> NO_ERROR) or (ShellFolder.BindToObject(PIDL, NIL, IID_IShellFolder,
    Pointer(ShellFolder)) <> NO_ERROR)) or
    (ShellFolder.ParseDisplayName(Wnd, NIL, pchar(FileName), Eaten, PIDL, Attr)
    <> NO_ERROR) or (ShellFolder.GetUIObjectOf(Wnd, 1, PIDL, IID_IContextMenu,
    NIL, Pointer(ContextMenu)) <> NO_ERROR) then
    Exit;
  Popup := CreatePopUpMenu;
  if Popup = 0 then
    Exit;
  try
    if Failed(ContextMenu.QueryContextMenu(Popup, 0, 1, $7FFF, CMF_NORMAL)) then
      Exit;
    FillChar(CmdInfo, Sizeof(TCMInvokeCommandInfo), 0);
    CmdInfo.cbSize := Sizeof(TCMInvokeCommandInfo);
    CmdInfo.lpVerb := PAnsiChar(TrackPopupMenuEx(Popup, TPM_LEFTALIGN or
      TPM_RETURNCMD or TPM_RIGHTBUTTON or TPM_HORIZONTAL or TPM_VERTICAL, X, Y,
      Wnd, NIL)) - 1;
    CmdInfo.nShow := SW_SHOWNORMAL;
    if CmdInfo.lpVerb = PAnsiChar(-1) then
      Exit;
    ContextMenu.InvokeCommand(CmdInfo);
  finally
    DestroyMenu(Popup);
  end;
end;

// Zeichenpuffer nur für das Trefferpanel, nicht für das gesamte Suchfenster.
procedure TSuche_Form.EnableResultBufferedPainting;
var
  Wnd: HWND;
  ExStyle: Longint;
begin
  Wnd := Suchpanel.Handle;
  ExStyle := GetWindowLong(Wnd, GWL_EXSTYLE);
  if (ExStyle and WS_EX_COMPOSITED) <> 0 then Exit;
  if (GetClassLong(Wnd, GCL_STYLE) and
     (CS_OWNDC or CS_CLASSDC or CS_PARENTDC)) <> 0 then Exit;
  SetWindowLong(Wnd, GWL_EXSTYLE, ExStyle or WS_EX_COMPOSITED);
  SetWindowPos(Wnd, 0, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or
    SWP_NOZORDER or SWP_NOACTIVATE or SWP_FRAMECHANGED);
end;

// Die ersten Treffer weiter sofort bzw. in kurzen Intervallen anzeigen,
// ohne für jeden einzelnen Treffer das virtuell gezeichnete ListBox-Fenster
// neu aufzubauen.
function TSuche_Form.PublishLiveSearchResults: Boolean;
var
  NowTick: UInt64;
begin
  Result := False;
  if ListBox1.Count = FSearchResults.Count then Exit;
  NowTick := GetTickCount64;
  if (FLastLiveResultsUpdate <> 0) and
     (NowTick - FLastLiveResultsUpdate < 100) then Exit;
  FLastLiveResultsUpdate := NowTick;
  ListBox1.Count := FSearchResults.Count;
  Result := True;
end;

// Eine Änderung des horizontalen Scrollbereichs erst nach Abschluss
// des Zeichenvorgangs anwenden, damit DrawItem kein Neuzeichnen auslöst.
procedure TSuche_Form.WMApplySearchExtent(var Msg: TMessage);
var
  Extent: Integer;
begin
  if not FHorzExtentPending then Exit;
  FHorzExtentPending := False;
  if not ListBox1.HandleAllocated or (flbHorzScrollWidth <= 0) then Exit;
  Extent := MulDiv(flbHorzScrollWidth, 96, ListBox1.CurrentPPI);
  if ListBox1.Perform(LB_GETHORIZONTALEXTENT, 0, 0) <> Extent then
    ListBox1.Perform(LB_SETHORIZONTALEXTENT, Extent, 0);
end;

procedure TSuche_Form.FormCreate(Sender: TObject);
var
  Laenge: Integer;
  Scale: Single;
begin
  // Zeilenhöhe des Suchergebnisses einstellen ---------------------------------
  Scale := ListBox1.CurrentPPI / 96;
  ListBox1.ItemHeight := Round(18 * Scale);
  // ---------------------------------------------------------------------------

  FSearchResults := TStringList.Create;
  FSearchResultsLower := TStringList.Create;
  ResetResultSearchCache;

  // Kurze Entprellung für die Suche im Suchergebnis.
  // Dadurch wird beim schnellen Tippen nicht für jeden einzelnen
  // Buchstaben sofort eine komplette 400.000er-Suche gestartet.
  FSearchDebounceTimer := TTimer.Create(Self);
  FSearchDebounceTimer.Enabled := False;
  FSearchDebounceTimer.Interval := 120;
  FSearchDebounceTimer.OnTimer := SearchDebounceTimer;

  // Virtuelle Ergebnisliste: Die Treffer werden nicht ein zweites Mal
  // im Windows-ListBox-Control gespeichert.
  ListBox1.Style := lbVirtualOwnerDraw;
  // Mehrfachauswahl ist für LB_SETSEL erforderlich.
  // Damit funktioniert die schnelle Markierung der Treffer auch
  // bei sehr großen virtuellen Listen.
  ListBox1.MultiSelect := True;
  ListBox1.OnData := ListBox1Data;
  ListBox1.OnDataFind := ListBox1DataFind;
  ListBox1.OnDrawItem := ListBox1DrawItem;
  EnableResultBufferedPainting;

  // Sicherheitshalber direkt verbinden, damit jeder Tastendruck in
  // SucheEdit sofort die Suche im aktuellen Ergebnis auslöst.
  SucheEdit.OnChange := SucheEditChange;

    // Suche_Form zusätzlich in der Taskbar anzeigen lassen
  SetWindowLong(Handle, GWL_EXSTYLE, GetWindowLong(Handle, GWL_EXSTYLE) or
    WS_EX_APPWINDOW);

  Suche_ItemAnzeigen  := False;

  // Die Buttons werden dargestellt und ausgerichtet!
  Laenge := Suche_Form.Width div 9;
  Btn_8.Left := 1;
  Btn_8.Align := alLeft;
  Btn_8.Width := Laenge;
  Btn_1.Left := 2;
  Btn_1.Align := alLeft;
  Btn_1.Width := Laenge;
  Btn_2.Left := 3;
  Btn_2.Align := alLeft;
  Btn_2.Width := Laenge;
  Btn_3.Left := 4;
  Btn_3.Align := alLeft;
  Btn_3.Width := Laenge;
  Btn_4.Left := 5;
  Btn_4.Align := alLeft;
  Btn_4.Width := Laenge;
  Btn_0.Left := 6;
  Btn_0.Align := alLeft;
  Btn_0.Width := Laenge;
  Btn_6.Left := 7;
  Btn_6.Align := alLeft;
  Btn_6.Width := Laenge;
  Btn_5.Left := 8;
  Btn_5.Align := alClient;
  Btn_5.Width := Laenge;
end;

// Während einer Memo-Vorschau bleibt das Suchformular in seiner normalen
// Größe erhalten. Hide/Show ersetzt die Windows-Minimierungsanimation.
procedure TSuche_Form.SuspendForMemoPreview;
begin
  if FPreviewSuspended then Exit;
  FPreviewSuspended := True;
  Hide;
end;

procedure TSuche_Form.RestoreAfterPreview;
const
  SearchCloakAttribute = 13; // DWMWA_CLOAK
var
  Wnd: HWND;
  Cloaked: Boolean;
  CloakValue: BOOL;
begin
  if FPreviewSuspended or IsIconic(Handle) then
  begin
    Wnd := Handle;
    CloakValue := True;
    Cloaked := DwmSetWindowAttribute(Wnd, SearchCloakAttribute,
      @CloakValue, SizeOf(CloakValue)) >= 0;
    try
      // FPreviewSuspended bleibt während Show gesetzt: OnShow darf
      // die bestehende Ergebnisliste nicht neu initialisieren.
      if IsIconic(Wnd) then WindowState := wsNormal;
      if not Visible then Show;
      Realign;
      RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or
        RDW_FRAME or RDW_ALLCHILDREN or RDW_UPDATENOW);
      if Cloaked then DwmFlush;
    finally
      FPreviewSuspended := False;
      if Cloaked and IsWindow(Wnd) then
      begin
        CloakValue := False;
        DwmSetWindowAttribute(Wnd, SearchCloakAttribute,
          @CloakValue, SizeOf(CloakValue));
      end;
    end;
  end;
  BringToFront;
  SetForegroundWindow(Handle);
  if ListBox1.CanFocus and not ListBox1.Focused then ListBox1.SetFocus;
end;

procedure TSuche_Form.FormResize(Sender: TObject);
var
  Laenge: Integer;
begin
  if WindowState = wsMinimized then Exit;
  PositioniereSucheControls;

  // Die Buttons werden dargestellt und ausgerichtet!
  Laenge := Suche_Form.Width div 8;
  Btn_5.Width := Laenge;
  Btn_5.Left := 1;
  Btn_6.Width := Laenge;
  Btn_6.Left := 2;
  Btn_0.Width := Laenge;
  Btn_0.Left := 3;
  Btn_4.Width := Laenge;
  Btn_4.Left := 4;
  Btn_3.Width := Laenge;
  Btn_3.Left := 5;
  Btn_2.Width := Laenge;
  Btn_2.Left := 6;
  Btn_1.Width := Laenge;
  Btn_1.Left := 7;
  Btn_8.Width := Laenge;
  Btn_8.Left := 8;

  SFHResize := Suche_Form.Height;
end;

procedure TSuche_Form.FormClose(Sender: TObject; var Action: TCloseAction);
var
  IniDat: TIniFile;
  IniFile: String;
  i: Integer;
begin
  if not StartSearchButton.Enabled then
  begin
    StopSuche := True;
    Action := caNone;
    Exit;
  end;
  SucheEdit.Visible     := False;
  AnzeigenPanel.Visible := False;
  StopSuche             := True;

  // Suchergebnisse beim Schließen freigeben, Form selbst bleibt erhalten
  FSearchResults.Clear;
  FSearchResultsLower.Clear;
  ResetResultSearchCache;
  ListBox1.Count := 0;

  // Horizontaler Scrollbalken wird wieder entfernt
  flbHorzScrollWidth := 0;
  FHorzExtentPending := False;
  Listbox1.Perform(LB_SETHORIZONTALEXTENT, 0, 0);

  // Nachfolgender Abschnitt wird leider für Constraints benötigt
  Suche_Form.Constraints.MaxHeight := 0;
  Suche_Form.Visible  := False;
  EndSearchShellGuard;
  PanelBottom.Visible := True;
  StatusBar1.Visible  := True;
  Suche_Form.Constraints.MinHeight := Suche_Form.Height - Suchpanel.Height + PanelBottom.Height + StatusBar1.Height;
  if (SFHResize < SFHStart) and (Suche_Form.Height = Suche_Form.Height - Suchpanel.Height) then
  begin
    Suche_Form.Height := SFHStart;
    SFHResize := SFHStart;
  end else
  begin
    if SFHResize < SFHStart then
      Suche_Form.Height := SFHResize
    else
    if SFHResize > SFHStart then
    begin
      Suche_Form.Height := SFHResize;
      SFHStart := SFHResize;
    end else
    if SFHStart > SFHResize then
      Suche_Form.Height := SFHStart
    else
    if SFHResize < Suche_Form.Height then
    begin
      Suche_Form.Height := SFHResize;
      SFHStart := SFHResize;
    end;
  end;
  // ============================================================

  BereinigeSuchverlauf(FileField);
  BereinigeSuchverlauf(SearchField);
  BereinigeSuchverlauf(TextCB);
  try
    IniFile := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
    IniDat := TIniFile.Create(IniFile);
    try
      // Alte Verlaufsschluessel loeschen, damit entfernte Eintraege
      // nach einem Neustart nicht wieder erscheinen.
      LoescheAlteSuchverlaufsSchluessel(IniDat);
      // Speichere beim Beenden des Programmes in die 'FreePDF64.ini'
      with IniDat do
        // Verlauf Suche-Form schreiben.
        IniDat.EraseSection('Suche');
        if SearchField.Items.Count > 0 then
          for i := 0 to SearchField.Items.Count - 1 do
            IniDat.WriteString('Search', 'SearchField' + IntToStr(i), SearchField.Items[i]);

        if FileField.Items.Count > 0 then
          for i := 0 to FileField.Items.Count - 1 do
            IniDat.WriteString('Search', 'FileField' + IntToStr(i), FileField.Items[i]);

        // Textsuche schreiben.
        if TextCB.Items.Count > 0 then
        for i := 0 to TextCB.Items.Count - 1 do
          IniDat.WriteString('Search', 'Textsearch' + IntToStr(i), TextCB.Items[i]);

      IniDat.WriteInteger('Search', 'Top',    Suche_Form.Top);
      IniDat.WriteInteger('Search', 'Left',   Suche_Form.Left);
      IniDat.WriteInteger('Search', 'Height', Suche_Form.Height);
      IniDat.WriteInteger('Search', 'Width',  Suche_Form.Width);
    finally
      IniDat.Free;
    end;
  except
    Showmessage('Fehler festgestellt!');
  end;

  // Nicht mehr benötigte Speicherseiten aus dem Working Set entfernen.
  EmptyWorkingSet(GetCurrentProcess);
end;

procedure TSuche_Form.Bewegen1Click(Sender: TObject);
begin
  Btn_3.Click;
end;

function BrowseHookProc(nCode: Integer; wParam: WPARAM; lParam: LPARAM): LRESULT; stdcall;
var
  RDlg, RSearch: TRect;
  X, Y: Integer;
begin
  if (nCode = HCBT_ACTIVATE) and (Suche_Form <> nil) then
  begin
    // Rechteck des Dialogs
    GetWindowRect(wParam, RDlg);

    // Rechteck des Suchfeldes (SearchField)
    GetWindowRect(Suche_Form.SearchField.Handle, RSearch);

    // X = horizontale Mitte des Suchfeldes
    X := RSearch.Left + ((RSearch.Right - RSearch.Left) div 2)
         - ((RDlg.Right - RDlg.Left) div 2) + 160;   // 160 px nach rechts

    // Y = Unterkante des Suchfeldes
    Y := RSearch.Bottom;

    // Fenster verschieben
    SetWindowPos(wParam, 0, X, Y, 0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
  end;

  Result := CallNextHookEx(Suche_Form.BrowseHook, nCode, wParam, lParam);
end;

procedure TSuche_Form.BrowseClick(Sender: TObject);
var
  s: String;
begin
  s := SearchField.Text;

  LMDShellSysBrowseDialog1.SelectedPath := s;
  LMDShellSysBrowseDialog1.Caption := 'Laufwerk oder Verzeichnis auswählen';
  LMDShellSysBrowseDialog1.InstructionText := 'Bitte das gewünschte Laufwerk oder Verzeichnis auswählen:';

  // Hook setzen – fängt das nächste Fenster ab
  BrowseHook := SetWindowsHookEx(WH_CBT, @BrowseHookProc, 0, GetCurrentThreadId);

  if LMDShellSysBrowseDialog1.Execute then
    s := LMDShellSysBrowseDialog1.SelectedPath;

  // Hook entfernen
  UnhookWindowsHookEx(BrowseHook);

  SearchField.Text := s;
end;

// MessageDlg zentriert
function MessageDlgCenter(const Msg: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons; ADefault: TMsgDlgBtn = mbOK): Integer;
var
  R: TRect;
  D: TForm;
begin
  if not Assigned(Screen.ActiveForm) then
  begin
    if ADefault in Buttons then
      Result := MessageDlg(Msg, DlgType, Buttons, 0, ADefault)
    else
      Result := MessageDlg(Msg, DlgType, Buttons, 0);
  end
  else
  begin
    if ADefault in Buttons then
      D := CreateMessageDialog(Msg, DlgType, Buttons, ADefault)
    else
      D := CreateMessageDialog(Msg, DlgType, Buttons);
    with D do
      try
        GetWindowRect(Screen.ActiveForm.Handle, R);
        Left := R.Left + ((R.Right - R.Left) div 2) - (Width div 2);
        Top := R.Top + ((R.Bottom - R.Top) div 2) - (Height div 2);
        Result := ShowModal;
      finally
        Free;
      end;
  end;
end;

// Dateien/Verzeichnisse löschen
function DeleteFiles(const AFile: string; APermanent: Boolean): Boolean;
var
  sh: SHFileOpStruct;
begin
  ZeroMemory(@sh, Sizeof(sh));
  with sh do
  begin
    Wnd := Application.Handle;
    wFunc := FO_DELETE;
    pFrom := pchar(AFile + #0);
    fFlags := FOF_NOCONFIRMATION;
    if not APermanent then fFlags := fFlags or FOF_ALLOWUNDO;
  end;
  Result := (SHFileOperation(sh) = 0) and not sh.fAnyOperationsAborted;
end;

// Löschen (mit F8)
procedure TSuche_Form.Btn_4Click(Sender: TObject);
begin
  DeleteResults(False);
end;

procedure TSuche_Form.DeleteResults(APermanent: Boolean);
var
  i: Integer;
  s, Msg: String;
  FileCount, DirectoryCount: Integer;
  Paths: TStringList;
begin
  if FZipResults then
  begin
    if ListBox1.SelCount = 0 then Exit;
    if MessageDlg('Markierte ZIP-Einträge einschließlich Unterverzeichnissen endgültig löschen?', mtWarning, [mbYes,mbNo],0,mbYes) <> mrYes then Exit;
    Paths := TStringList.Create;
    try
      for I := 0 to ListBox1.Count-1 do
        if ListBox1.Selected[I] then
        begin
          S := FSearchResults[I];
          if (S <> '') and (S[1]='[') then S := Copy(S,2,Length(S)-2);
          Paths.Add(S);
        end;
      try
        SearchZipRemove(Paths);
        StartSearchButtonClick(nil);
      except on E: Exception do MessageDlgCenter(E.Message,mtError,[mbOk]); end;
    finally Paths.Free; end;
    Exit;
  end;
  // Nichts markiert
  if ListBox1.SelCount = 0 then
    Exit;

  FileCount := 0;
  DirectoryCount := 0;

  // Ermitteln, wie viele Dateien und Verzeichnisse markiert sind
  for i := 0 to ListBox1.Count - 1 do
  begin
    if ListBox1.Selected[i] then
    begin
      s := FSearchResults[i];

      // Verzeichnis: [Pfad]
      if (Length(s) >= 2) and
         (s[1] = '[') and
         (s[Length(s)] = ']') then
        Inc(DirectoryCount)
      else
        Inc(FileCount);
    end;
  end;

  // Passenden Hinweistext erzeugen
  if (FileCount = 1) and (DirectoryCount = 0) then
  begin
    Msg :=
      'Soll die Datei wirklich gelöscht werden?';
  end
  else
  if (FileCount > 1) and (DirectoryCount = 0) then
  begin
    Msg :=
      'Sollen ' + IntToStr(FileCount) +
      ' Dateien wirklich gelöscht werden?';
  end
  else
  if (FileCount = 0) and (DirectoryCount = 1) then
  begin
    Msg :=
      'Soll das Verzeichnis wirklich gelöscht werden?' +
      sLineBreak + sLineBreak +
      'ACHTUNG: Das komplette Verzeichnis einschließlich' +
      sLineBreak +
      'aller Unterverzeichnisse und Dateien wird gelöscht.';
  end
  else
  if (FileCount = 0) and (DirectoryCount > 1) then
  begin
    Msg :=
      'Sollen ' + IntToStr(DirectoryCount) +
      ' Verzeichnisse wirklich gelöscht werden?' +
      sLineBreak + sLineBreak +
      'ACHTUNG: Die kompletten Verzeichnisse einschließlich' +
      sLineBreak +
      'aller Unterverzeichnisse und Dateien werden gelöscht.';
  end
  else
  begin
    // Dateien und Verzeichnisse gemischt
    Msg :=
      'Sollen ' + IntToStr(FileCount) +
      ' Dateien und ' +
      IntToStr(DirectoryCount) +
      ' Verzeichnisse wirklich gelöscht werden?' +
      sLineBreak + sLineBreak +
      'ACHTUNG: Die ausgewählten Verzeichnisse werden' +
      sLineBreak +
      'einschließlich aller Unterverzeichnisse und Dateien gelöscht.';
  end;

  // Sicherheitsabfrage
  if APermanent then
  begin
    if MessageDlg(Msg + sLineBreak + sLineBreak +
      'Endgültiges Löschen: Die Einträge werden nicht in den Papierkorb verschoben.',
      mtWarning, [mbYes, mbNo], 0, mbYes) <> mrYes then Exit;
  end
  else if MessageDlgCenter(
       Msg,
       mtWarning,
       [mbYes, mbNo], mbYes
     ) <> mrYes then
    Exit;

  // Von hinten nach vorne löschen.
  // Dadurch bleiben die Indizes stabil.
  for i := ListBox1.Count - 1 downto 0 do
  begin
    if ListBox1.Selected[i] then
    begin
      s := FSearchResults[i];

      // Bei Verzeichnissen [ und ] entfernen
      if (Length(s) >= 2) and
         (s[1] = '[') and
         (s[Length(s)] = ']') then
      begin
        Delete(s, 1, 1);
        Delete(s, Length(s), 1);
      end;

      if not DeleteFiles(s, APermanent) then
        ListBox1.Selected[i] := False;
    end;
  end;

  // Gelöschte Einträge aus den Suchergebnissen entfernen
  DeleteSelectedResults;

  // Falls noch Einträge vorhanden sind,
  // ersten Eintrag auswählen
  if ListBox1.Count > 0 then
    ListBox1.Selected[0] := True;
end;

// Task schließen (hier Ghostscript)
procedure KillTask(ExeFileName: string);
var
  h: HWND;
begin // ExeFileName = caption or cmd path
  h := FindWindow(NIL, LPCWSTR(ExeFileName));
  if h <> 0 then
    PostMessage(h, WM_CLOSE, 0, 0);
end;

// F3: PDF/Bilder im Viewer, Textdateien im Memo des Hauptprogramms.
procedure TSuche_Form.Btn_8Click(Sender: TObject);
var
  I: Integer;
  S, Ext: string;
  Dateien, MemoDateien: TStringList;
  ViewerSelected: Boolean;
begin
  if ListBox1.SelCount = 0 then Exit;
  Dateien := TStringList.Create;
  MemoDateien := TStringList.Create;
  try
    ViewerSelected := False;
    for I := 0 to ListBox1.Count - 1 do
    begin
      if not ListBox1.Selected[I] then Continue;
      S := FSearchResults[I];
      if S = '' then Continue;
      if (S[1] = '[') and (S[Length(S)] = ']') then Continue;
      if not FZipResults and not FileExists(S) then Continue;
      Ext := LowerCase(ExtractFileExt(S));
      if MatchText(Ext, ['.pdf', '.bmp', '.jpg', '.jpeg', '.png', '.tif', '.tiff']) then
      begin
        ViewerSelected := True;
        if FZipResults then
          try
            if Ext = '.pdf' then SearchZipPDF(S)
            else SearchZipImage(S);
          except
            on E: Exception do MessageDlgCenter(E.Message, mtError, [mbOk]);
          end
        else
          Dateien.Add(ExpandFileName(S));
      end
      else
        // Alle übrigen Dateien direkt im Memo anzeigen.
        MemoDateien.Add(S);
    end;

    // Bestehende Mehrfachanzeige im Viewer bleibt unverändert.
    if ViewerSelected then
    begin
      if Dateien.Count > 0 then OpenPDFsPortable(Dateien);
      Exit;
    end;

    // Wie im Dateifenster jeweils eine Datei im Memo anzeigen.
    for S in MemoDateien do
      try
        if FreePDF64_Form.PreviewSearchText(S) then Exit;
      except
        on E: Exception do
        begin
          MessageDlgCenter(E.Message, mtError, [mbOk]);
          Exit;
        end;
      end;
    MessageDlgCenter('Keine Datei zur Anzeige ausgewählt oder Datei nicht verfügbar!',
      mtInformation, [mbOk]);
  finally
    MemoDateien.Free;
    Dateien.Free;
  end;
end;

procedure TSuche_Form.Markieren1Click(Sender: TObject);
begin
  Suche_Form.Caption := 'Markieren gestartet. Bitte warten...';

  if ListBox1.Count = 0 then
  begin
    Suche_Form.Caption := 'Suchen nach Datei(en)/Verzeichnis(se)';
    Exit;
  end;

  LockWindowUpdate(ListBox1.Handle);
  try
    // Alle Einträge direkt über die Windows-ListBox markieren.
    // -1 bedeutet: alle Einträge.
    SendMessage(ListBox1.Handle, LB_SETSEL, 1, -1);

    // Die Anzahl ist nach Select-All bekannt:
    StatusBar1.Panels[1].Text :=
      'Markiert: ' + IntToStr(ListBox1.Count);
  finally
    LockWindowUpdate(0);
  end;

  StatusBar1.Canvas.Font := StatusBar1.Font;
  StatusBar1.Panels[0].Width := ListBox1.Width - (StatusBar1.Canvas.TextWidth(StatusBar1.Panels[1].Text) + 36);

  // Zum obersten Eintrag gehen
  ListBox1.ItemIndex := 0;

  Suche_Form.Caption := 'Suchen nach Datei(en)/Verzeichnis(se)';
end;

procedure TSuche_Form.ButtonHochClick(Sender: TObject);
var
  SText: String;
begin
  // Item in ComboBox aufnehmen...
  SText := IncludeTrailingBackslash(SearchField.Text);

  SearchField.Text := ExcludeTrailingBackslash
    (ExtractFileDir(ExcludeTrailingBackslash(SearchField.Text)));
  if Length(SearchField.Text) = 2 then
    SearchField.Text := IncludeTrailingBackslash
      (ExtractFileDir(ExcludeTrailingBackslash(SearchField.Text)));
  MerkeSuchverlauf(SearchField);
  if SearchField.Text = '' then
    SearchField.Text := ExcludeTrailingBackslash(Ziel);
end;

// Zum Root des Laufwerks gehen
procedure TSuche_Form.ButtonRootClick(Sender: TObject);
begin
  SearchField.Text := IncludeTrailingBackslash
    (ExtractFileDrive(SearchField.Text));
end;

// Suche nach Dateigröße - zurücksetzen!
procedure TSuche_Form.ClearClick(Sender: TObject);
begin
  FileSizeCombo.ItemIndex := 1;
  FileSize.Value          := 1;
  SizeAuswahl.ItemIndex   := 1;
end;

// Kopieren: fFlags siehe Stichwort SHFILEOPSTRUCT
// Wird dem Parameter False übergeben, wird der Anwender gefragt, bevor eine Datei
// überschrieben wird. Steht der Parameter auf True wird die Datei automatisch umbenannt.
function CopyFileEx(const ASource, ADest: string;
  ARenameCheck: Boolean = False): Boolean;
var
  sh: TSHFileOpStruct;
begin
  sh.Wnd := Application.Handle;
  sh.wFunc := FO_COPY;

  // String muss mit #0#0 terminiert werden, um das Listenende zu setzen
  sh.pFrom := pchar(ASource + #0#0);
  sh.pTo := pchar(ADest + #0#0);
  sh.fFlags := fof_MultiDestFiles;
  if ARenameCheck then
    sh.fFlags := sh.fFlags or fof_RenameOnCollision;
  Result := SHFileOperation(sh) = 0;
end;

// Bewegen: fFlags siehe Stichwort SHFILEOPSTRUCT
function MoveFileEx(const ASource, ADest: string;
  ARenameCheck: Boolean = False): Boolean;
var
  sh: TSHFileOpStruct;
begin
  sh.Wnd := Application.Handle;
  sh.wFunc := FO_MOVE;

  // String muss mit #0#0 terminiert werden, um das Listenende zu setzen
  sh.pFrom := pchar(ASource + #0#0);
  sh.pTo := pchar(ADest + #0#0);
  sh.fFlags := fof_MultiDestFiles;
  if ARenameCheck then
    sh.fFlags := sh.fFlags or fof_RenameOnCollision;
  Result := SHFileOperation(sh) = 0;
end;

procedure TSuche_Form.DateiInfo1Click(Sender: TObject);
begin
  Btn_0.Click;
end;

procedure TSuche_Form.DateiinsQuellverzeichniskopieren1Click(Sender: TObject);
var
  i: Integer;
  s: String;
begin
  if FZipResults then
  begin
    MessageDlgCenter('Bitte ZIP-Treffer zuerst im Dateifenster öffnen.', mtInformation, [mbOk]);
    Exit;
  end;
  if ListBox1.SelCount = 0 then
    Exit;

  for i := 0 to ListBox1.Count - 1 do
    if ListBox1.Selected[i] then
    begin
      s := FSearchResults[i];
      // Prüfe, ob das erste Zeichen ein [ ist - und entfernen
      if Pos('[', s) <> 0 then
        Delete(s, 1, 1);
      // Prüfe, ob das letzte Zeichen ein ] ist - und entfernen
      if s[Length(s)] = ']' then
        Delete(s, Length(s), 1);

      if DirectoryExists(s) then
      begin
        if Einstellungen_Form.SystemklangCB.Checked then
          PlaySoundFile(ExtractFilePath(Application.ExeName) +
            'sounds\standard.wav');
        MessageDlgCenter('Keine Datei(en) ausgewählt!', mtInformation, [mbOk]);
        Exit;
      end;

      if UmbenennenCB.Checked then
        CopyFileEx(pchar(s),
          pchar(IncludeTrailingBackslash(FreePDF64_Notify.MonitoringFolder.Text)
          + ExtractFileName(s)), True)
      else
        CopyFileEx(pchar(s),
          pchar(IncludeTrailingBackslash(FreePDF64_Notify.MonitoringFolder.Text)
          + ExtractFileName(s)), False);
      StatusBar1.Panels[0].Text := 'Datei(en) kopiert ins Überwachungs-Quellverzeichnis...'
    end;
//  ListBox1.ClearSelection;
end;

procedure TSuche_Form.DatumCheckBoxClick(Sender: TObject);
begin
  if DatumCheckBox.Checked = True then
  begin
    if AlterCB.Checked then
      AlterCB.Checked := False;
    SearchMinDate.Enabled := True;
    SearchMaxDate.Enabled := True;
  end else
  begin
    SearchMinDate.Enabled := False;
    SearchMaxDate.Enabled := False;
  end;
end;

procedure TSuche_Form.DateiCheckBoxClick(Sender: TObject);
begin
  if DateiCheckBox.Checked = True then
  begin
    FileSizeCombo.Enabled := True;
    FileSize.Enabled      := True;
    SizeAuswahl.Enabled   := True;
  end else
  begin
    FileSizeCombo.Enabled := False;
    FileSize.Enabled      := False;
    SizeAuswahl.Enabled   := False;
  end;
end;

procedure TSuche_Form.AlterCBClick(Sender: TObject);
begin
  if AlterCB.Checked = True then
  begin
    if DatumCheckBox.Checked then
      DatumCheckBox.Checked := False;
    AgeSizeEdit.Enabled   := True;
    AgeAuswahl.Enabled    := True;
  end else
  begin
    AgeSizeEdit.Enabled   := False;
    AgeAuswahl.Enabled    := False;
  end;
end;

procedure TSuche_Form.RebuildSearchLowerCache;
var
  I: Integer;
begin
  FSearchResultsLower.BeginUpdate;
  try
    FSearchResultsLower.Clear;
    FSearchResultsLower.Capacity := FSearchResults.Count;
    for I := 0 to FSearchResults.Count - 1 do
      FSearchResultsLower.Add(LowerCase(FSearchResults[I]));
  finally
    FSearchResultsLower.EndUpdate;
  end;
end;

procedure TSuche_Form.ResetResultSearchCache;
begin
  FSearchLastText := '';
  SetLength(FSearchCandidates, 0);
end;

procedure TSuche_Form.CenterSearchWait;
var
  R: TRect;
begin
  if not Assigned(FWaitForm) then
    Exit;

  // Das Wartefenster immer exakt über dem Suchergebnis zentrieren.
  if not IsWindow(ListBox1.Handle) then
    Exit;

  GetWindowRect(ListBox1.Handle, R);

  FWaitForm.Left :=
    R.Left + ((R.Right - R.Left) - FWaitForm.Width) div 2;
  FWaitForm.Top :=
    R.Top + ((R.Bottom - R.Top) - FWaitForm.Height) div 2;
end;

procedure TSuche_Form.ShowSearchWait;
var
  WaitLabel: TLabel;
begin
  // Das Wartefenster wird nur einmal erzeugt und danach wiederverwendet.
  if not Assigned(FWaitForm) then
  begin
    FWaitForm := TForm.Create(Self);
    FWaitForm.BorderStyle := bsToolWindow;
    FWaitForm.BorderIcons := [];
    FWaitForm.FormStyle := fsStayOnTop;
    FWaitForm.Position := poDesigned;
    FWaitForm.Width := 480;
    FWaitForm.Height := 80;
    FWaitForm.Caption := 'Suche';

    WaitLabel := TLabel.Create(FWaitForm);
    WaitLabel.Parent := FWaitForm;
    WaitLabel.Align := alClient;
    WaitLabel.Alignment := taCenter;
    WaitLabel.Layout := tlCenter;
    WaitLabel.Caption := 'Suchergebnis wird vorbereitet...';
  end;

  CenterSearchWait;
  FWaitForm.Show;
  FWaitForm.BringToFront;
  FWaitForm.Update;

  // Das Fenster einmal zeichnen lassen, bevor die Suche weiterläuft.
  Application.ProcessMessages;
end;

procedure TSuche_Form.HideSearchWait;
begin
  if Assigned(FWaitForm) then
    FWaitForm.Hide;
end;

procedure TSuche_Form.PumpSearchMessages;
begin
  // Während langer Suchvorgänge muss die VCL ihre Paint-/Fenster-
  // Nachrichten weiterhin verarbeiten. Die Abfrage wird nur periodisch
  // aufgerufen, damit die Suche selbst nicht durch ProcessMessages
  // ausgebremst wird.
  Application.ProcessMessages;
end;

procedure TSuche_Form.AnzeigenPanelClick(Sender: TObject);
begin
  // Wie in der Originalversion: bei der Verarbeitung der
  // Suchergebnisse den Hinweis "Bitte warten..." anzeigen.
  try
    ShowSearchWait;

    SendMessage(ListBox1.Handle, WM_SETREDRAW, 0, 0);
    try
      MoveSelectedItemsToTop(ListBox1);
    finally
      SendMessage(ListBox1.Handle, WM_SETREDRAW, 1, 0);
      ListBox1.Invalidate;
      ListBox1.Update;
    end;
  finally
    HideSearchWait;
  end;
end;

procedure TSuche_Form.Editor1Click(Sender: TObject);
begin
  Btn_1.Click;
  Suche_Form.SetFocus;
end;

procedure TSuche_Form.MoveSelectedItemsToTop(ListBox: TListBox);
var
  SelectedItems: TStringList;
  I: Integer;
begin
  SelectedItems := TStringList.Create;
  try
    for I := 0 to ListBox.Count - 1 do
      if ListBox.Selected[I] then
        SelectedItems.Add(FSearchResults[I]);

    if SelectedItems.Count = 0 then
      Exit;

    for I := ListBox.Count - 1 downto 0 do
      if ListBox.Selected[I] then
        FSearchResults.Delete(I);

    for I := SelectedItems.Count - 1 downto 0 do
      FSearchResults.Insert(0, SelectedItems[I]);

    // FSearchResults wurde durch Delete/Insert verändert.
    // Deshalb muss der Suchcache exakt dieselbe Reihenfolge haben.
    RebuildSearchLowerCache;
    ResetResultSearchCache;

    ListBox.Count := FSearchResults.Count;
    ListBox.ClearSelection;
    for I := 0 to SelectedItems.Count - 1 do
      ListBox.Selected[I] := True;
    ListBox.Invalidate;
  finally
    SelectedItems.Free;
  end;
end;

// Suche den Inhalt von SucheEdit.Text im Suchergebnis der ListBox
procedure TSuche_Form.SucheEditChange(Sender: TObject);
begin
  if FSearchEditBusy then
    Exit;

  // Nur den zuletzt eingegebenen Text übernehmen.
  // Die eigentliche 400.000er-Suche erfolgt einmal nach einer
  // kurzen Pause, wenn der Benutzer aufgehört hat zu tippen.
  FPendingSearchText := SucheEdit.Text;

  // Die Meldung sofort anzeigen, damit der Benutzer direkt sieht,
  // dass die Eingabe verarbeitet wird.
  if FSearchResults.Count > 0 then
  begin
    ShowSearchWait;
    SucheEdit.Color := clWhite;
    AnzeigenPanel.Color := clWhite;
  end;

  if Assigned(FSearchDebounceTimer) then
  begin
    FSearchDebounceTimer.Enabled := False;
    FSearchDebounceTimer.Enabled := True;
  end
  else
    ExecuteResultSearch;
end;

procedure TSuche_Form.SearchDebounceTimer(Sender: TObject);
begin
  FSearchDebounceTimer.Enabled := False;
  ExecuteResultSearch;
end;

procedure TSuche_Form.ExecuteResultSearch;
var
  I: Integer;
  CandidatePos: Integer;
  SearchText: string;
  MarkedCount: Integer;
  FileCount: Integer;
  DirectoryCount: Integer;
  SavedOnClick: TNotifyEvent;
  UseCandidates: Boolean;
  CandidateCount: Integer;
  NewCandidates: TArray<Integer>;
  LastPumpTick: UInt64;
  CurrentTick: UInt64;
  RestartSearch: Boolean;
  SavedTopIndex: Integer;
begin
  if FSearchEditBusy then
    Exit;

  FSearchEditBusy := True;
  RestartSearch := False;
  SavedTopIndex := 0;

  try
    SearchText := LowerCase(Trim(FPendingSearchText));
    MarkedCount := 0;
    FileCount := 0;
    DirectoryCount := 0;

    if FSearchResults.Count = 0 then
    begin
      ResetResultSearchCache;
      StatusBar1.Panels[1].Text := 'Markiert: 0';
      HideSearchWait;
      Exit;
    end;

    if FSearchResultsLower.Count <> FSearchResults.Count then
      RebuildSearchLowerCache;

    SavedOnClick := ListBox1.OnClick;
    ListBox1.OnClick := nil;

    try
      // Aktuelle Scrollposition sichern.
      SavedTopIndex := ListBox1.TopIndex;

      // Während der Suche nicht neu zeichnen.
      SendMessage(ListBox1.Handle, WM_SETREDRAW, 0, 0);
      try
        // Alte Auswahl in EINEM Windows-Aufruf löschen.
        SendMessage(ListBox1.Handle, LB_SETSEL, 0, LPARAM(-1));

        if SearchText = '' then
        begin
          ResetResultSearchCache;
        end
        else
        begin
          // Bereits gefundene Kandidaten weiterverwenden, wenn der
          // neue Suchtext nur verlängert wurde.
          UseCandidates :=
            (FSearchLastText <> '') and
            (Length(SearchText) > Length(FSearchLastText)) and
            (Copy(SearchText, 1, Length(FSearchLastText)) = FSearchLastText) and
            (Length(FSearchCandidates) > 0);

          CandidateCount := 0;

          if UseCandidates then
            SetLength(NewCandidates, Length(FSearchCandidates))
          else
            SetLength(NewCandidates, FSearchResults.Count);

          LastPumpTick := GetTickCount64;

          if UseCandidates then
          begin
            for I := 0 to High(FSearchCandidates) do
            begin
              if Pos(
                   SearchText,
                   FSearchResultsLower[FSearchCandidates[I]]
                 ) > 0 then
              begin
                NewCandidates[CandidateCount] := FSearchCandidates[I];
                Inc(CandidateCount);
              end;

              CurrentTick := GetTickCount64;

              if CurrentTick - LastPumpTick >= 40 then
              begin
                PumpSearchMessages;
                LastPumpTick := CurrentTick;

                if FPendingSearchText <> SearchText then
                begin
                  RestartSearch := True;
                  Break;
                end;
              end;
            end;
          end
          else
          begin
            for I := 0 to FSearchResults.Count - 1 do
            begin
              if Pos(SearchText, FSearchResultsLower[I]) > 0 then
              begin
                NewCandidates[CandidateCount] := I;
                Inc(CandidateCount);
              end;

              CurrentTick := GetTickCount64;

              if CurrentTick - LastPumpTick >= 40 then
              begin
                PumpSearchMessages;
                LastPumpTick := CurrentTick;

                if FPendingSearchText <> SearchText then
                begin
                  RestartSearch := True;
                  Break;
                end;
              end;
            end;
          end;

          if not RestartSearch then
          begin
            SetLength(NewCandidates, CandidateCount);
            FSearchCandidates := NewCandidates;
            FSearchLastText := SearchText;

            // ---------------------------------------------------------
            // SCHNELLERE MARKIERUNG
            //
            // Bisher wurde fuer JEDEN Treffer ein eigenes LB_SETSEL
            // gesendet. Bei 100.000 Treffern waren das 100.000
            // Windows-Aufrufe.
            //
            // Jetzt wird die guenstigere Variante verwendet:
            //
            // - alle Treffer -> 1 Aufruf: "alle markieren"
            // - mehr Treffer als Nichttreffer -> erst alle markieren,
            //   danach nur die Nichttreffer abwaehlen
            // - wenige Treffer -> nur die Treffer markieren
            //
            // Dadurch wird besonders die Suche nach haeufigen
            // Buchstaben erheblich schneller.
            // ---------------------------------------------------------
            CandidatePos := 0;

            if CandidateCount = FSearchResults.Count then
            begin
              // Jeder Eintrag ist ein Treffer: EIN Windows-Aufruf.
              SendMessage(
                ListBox1.Handle,
                LB_SETSEL,
                1,
                LPARAM(-1)
              );
            end
            else if CandidateCount > (FSearchResults.Count div 2) then
            begin
              // Die Mehrheit sind Treffer:
              // zuerst alles markieren und danach nur die wenigen
              // Nichttreffer wieder abwaehlen.
              SendMessage(
                ListBox1.Handle,
                LB_SETSEL,
                1,
                LPARAM(-1)
              );

              for I := 0 to FSearchResults.Count - 1 do
              begin
                if (CandidatePos < CandidateCount) and
                   (FSearchCandidates[CandidatePos] = I) then
                begin
                  Inc(CandidatePos);
                end
                else
                begin
                  SendMessage(
                    ListBox1.Handle,
                    LB_SETSEL,
                    0,
                    LPARAM(I)
                  );
                end;
              end;
            end
            else
            begin
              // Weniger als die Haelfte sind Treffer:
              // nur die Treffer markieren.
              for I := 0 to CandidateCount - 1 do
              begin
                SendMessage(
                  ListBox1.Handle,
                  LB_SETSEL,
                  1,
                  LPARAM(FSearchCandidates[I])
                );
              end;
            end;

            MarkedCount := CandidateCount;

            // Dateianzahl / Verzeichnisanzahl berechnen.
            for I := 0 to CandidateCount - 1 do
            begin
              if (Length(FSearchResults[FSearchCandidates[I]]) > 0) and
                 (FSearchResults[FSearchCandidates[I]][1] = '[') then
                Inc(DirectoryCount)
              else
                Inc(FileCount);
            end;
          end;
        end;
      finally
        // Die ListBox darf durch LB_SETSEL intern scrollen.
        // Noch bevor die Anzeige wieder freigegeben wird,
        // die urspruengliche Position wiederherstellen.
        if SavedTopIndex >= 0 then
          ListBox1.TopIndex := SavedTopIndex;

        SendMessage(ListBox1.Handle, WM_SETREDRAW, 1, 0);
        ListBox1.Invalidate;
        ListBox1.Update;
      end;
    finally
      ListBox1.OnClick := SavedOnClick;
    end;

    if not RestartSearch then
    begin
      if SearchText = '' then
      begin
        FileCount := 0;
        DirectoryCount := 0;

        for I := 0 to FSearchResults.Count - 1 do
        begin
          if (Length(FSearchResults[I]) > 0) and
             (FSearchResults[I][1] = '[') then
            Inc(DirectoryCount)
          else
            Inc(FileCount);
        end;
      end;

      StatusBar1.Panels[1].Text :=
        'Dateien: ' + IntToStr(FileCount) +
        ' | Verzeichnisse: ' + IntToStr(DirectoryCount) +
        ' | Gesamt: ' + IntToStr(FileCount + DirectoryCount);

      StatusBar1.Canvas.Font := StatusBar1.Font;
      StatusBar1.Panels[0].Width :=
        ListBox1.Width -
        (Canvas.TextWidth(StatusBar1.Panels[1].Text) + 36);
    end;

  finally
    FSearchEditBusy := False;

    if RestartSearch then
    begin
      if Assigned(FSearchDebounceTimer) then
        FSearchDebounceTimer.Enabled := False;

      ExecuteResultSearch;
    end
    else
      HideSearchWait;
  end;
end;

procedure TSuche_Form.FormKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = #13) then
    StartSearchButton.Click;
end;

procedure TSuche_Form.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if ListBox1.Focused and (Key = VK_DELETE) and (Shift = [ssShift]) then
  begin
    Key := 0;
    DeleteResults(True);
    Exit;
  end;
  if ListBox1.Focused and (Shift = []) then
    case Key of
      VK_F3: begin Key := 0; Btn_8.Click; Exit; end;
      VK_F4: if FZipResults then begin Key := 0; Btn_1.Click; Exit; end;
      VK_F9: if FZipResults then begin Key := 0; Btn_0.Click; Exit; end;
      VK_F5: begin Key := 0; Btn_2.Click; Exit; end;
      VK_F6: begin Key := 0; Btn_3.Click; Exit; end;
      VK_F8, VK_DELETE: begin Key := 0; Btn_4.Click; Exit; end;
    end;
  if Key = VK_ESCAPE then
    StopSearchButton.Click;
end;

// Suche-Checkbox für Suchen im Suchergebnis
procedure TSuche_Form.SuchergebnisCBClick(Sender: TObject);
begin
  if SuchergebnisCB.Checked then
    if (ListBox1.Count > 0) then
    begin
      SucheEdit.Text        := '';
      SucheEdit.Visible     := True;
      AnzeigenPanel.Visible := True;

      SucheEdit.Color     := $00E8F1FF;
      AnzeigenPanel.Color := $00D6E8FF;

      SucheEdit.SetFocus;
    end else
    begin
      SucheEdit.Visible     := False;
      AnzeigenPanel.Visible := False;

      SucheEdit.Color     := clWhite;
      AnzeigenPanel.Color := clWhite;
    end;
end;

procedure TSuche_Form.FormShow(Sender: TObject);
var
  s: Integer;
  IniDat: TIniFile;
  IniFile: String;
begin
  if FPreviewSuspended then Exit;
  s := Suche_Form.Height;
  try
    IniFile := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
    IniDat := TIniFile.Create(IniFile);
    with IniDat do
    begin
      Suche_Form.Top    := ReadInteger('Search', 'Top',    Suche_Form.Top);
      Suche_Form.Left   := ReadInteger('Search', 'Left',   Suche_Form.Left);
      Suche_Form.Height := ReadInteger('Search', 'Height', Suche_Form.Height);
      Suche_Form.Width  := ReadInteger('Search', 'Width',  Suche_Form.Width);
    end;
    // Speicher wird wieder freigeben
    IniDat.Free;
  except
    Showmessage('Fehler festgestellt!');
  end;
  SFHStart := Suche_Form.Height;

  if SFHStart = Suche_Form.Height - Suchpanel.Height - PanelBottom.Height - StatusBar1.Height then
    SFHStart := SFHStart + 200
  else
  if SFHStart < s then
    SFHStart := s
  else
    SFHStart := Suche_Form.Height;

  Suche_Form.Height := s;

  StatusBar1.Panels[0].Text := '';
  StatusBar1.Panels[1].Text := '';
  Suche_Form.Constraints.MinHeight := Suche_Form.Height - Suchpanel.Height - PanelBottom.Height - StatusBar1.Height;
  Suche_Form.Constraints.MaxHeight := Suche_Form.Constraints.MinHeight;
  Suche_Form.Constraints.MinWidth  := 800;

  Timer1.Enabled          := False;
  SuchergebnisCB.Enabled  := False;
  SuchergebnisCB.Checked  := False;
  SuchergebnisBtn.Enabled := False;
  SucheEdit.Visible       := False;
  AnzeigenPanel.Visible   := False;
  PDFCB.Checked           := False;
  DTP.Date := Date;
  DTP.Time := Time;

  FSearchResults.Clear;
  FSearchResultsLower.Clear;
  ResetResultSearchCache;
  ListBox1.Count := 0;
  FilesFoldersCB.ItemIndex := 1; // Zeige Dateien
  FileSizeCombo.ItemIndex  := 1;
  FileSize.Value           := 1;
  SizeAuswahl.ItemIndex    := 1;
  FileSizeCombo.Enabled    := False;
  FileSize.Enabled         := False;
  DateiCheckBox.Enabled    := True;
  DateiCheckBox.Checked    := False;
  Sizeauswahl.Enabled      := False;
  SizeAuswahl.ItemIndex    := 0;
  TextCB.Enabled           := True;
  TextCB.Text              := '';
  FileField.Text           := '';
  TextLb.Enabled           := True;
  PDFCB.Enabled            := True;
  DirCheckbox.Checked      := True;
  HiddenCheckbox.State     := cbChecked;
  DatumCheckBox.Checked    := False;
  AlterCB.Checked          := False;
  AgeSizeEdit.Value        := 1;
  AgeAuswahl.ItemIndex     := 1; // Tag(e)
  SizeAuswahl.ItemIndex    := 1; // KByte
  SearchMinDate.DateTime   := Now - 31;
  SearchMaxDate.DateTime   := Now;
  UmbenennenCB.Checked     := False;
  FileField.SetFocus;

  if FreePDF64_Form.QuellLabel.Color = clGradientActiveCaption then
  begin
    Links := True;
    Rechts := False;
    SearchField.Text := ExcludeTrailingBackslash(FreePDF64_Form.LMDShellFolder1.ActiveFolder.PathName);
    if Length(SearchField.Text) = 2 then
      SearchField.Text := IncludeTrailingBackslash(SearchField.Text);
  end else
  begin
    Rechts := True;
    Links := False;
    SearchField.Text := ExcludeTrailingBackslash(FreePDF64_Form.LMDShellFolder2.ActiveFolder.PathName);
    if Length(SearchField.Text) = 2 then
      SearchField.Text := IncludeTrailingBackslash(SearchField.Text);
  end;

  Btn_4.Enabled := True;
  Btn_4.ShowHint := True;

  // Ist die Suche_Form nun sichtbar?
  if Self.Visible then
  begin
    PanelBottom.Visible := False;
    StatusBar1.Visible  := False;
  end;
end;

procedure TSuche_Form.FormatiereText(const AText: string; AStyle: TFontStyles);
var
  SuchPosition: Integer;
  Gefunden: Integer;
  TextLaenge: Integer;
begin
  TextLaenge := Suche_Info.RichEdit1.GetTextLen;
  SuchPosition := 0;

  while SuchPosition < TextLaenge do
  begin
    Gefunden := Suche_Info.RichEdit1.FindText(
      AText,
      SuchPosition,
      TextLaenge - SuchPosition,
      [stMatchCase]
    );

    if Gefunden < 0 then
      Break;

    Suche_Info.RichEdit1.SelStart := Gefunden;
    Suche_Info.RichEdit1.SelLength := Length(AText);
    Suche_Info.RichEdit1.SelAttributes.Style := AStyle;

    SuchPosition := Gefunden + Length(AText);
  end;
end;

// Fragezeichen: Hilfe für die Suchfunktionen
procedure TSuche_Form.InfoClick(Sender: TObject);
var
  SuchText: string;
begin
  Suche_Info.Position := poDesigned;
  Suche_Info.Left     := Self.Left + (Self.Width - Suche_Info.Width) div 2;
  Suche_Info.Top      := Self.Top + Panel_Oben.Height;

  SuchText :=
    'Suchen nach:' + #13 +
    '- Ein Stern * für eine beliebige Anzahl Zeichen.' + #13 +
    '- Beispiel: Test oder *Test* findet alle Dateien und Verzeichnisse, die Test im Namen enthalten.' + #13 +
    '- Beispiel: Test. findet nur den exakten Namen Test.' + #13 + #13 +
    '- Ein Fragezeichen ? steht für ein beliebiges Zeichen. Mehrere Fragezeichen ? stehen für: von - bis.' + #13 +
    '- Beispiel: Test?.log findet u.a.: Test1.log, Test8.log, usw.' + #13 +
    '- Beispiel: Test??.log findet u.a.: Test1.log, Test8.log, TestA3.log, Test45.log, usw.' + #13 + #13 +
    '- Mehrere Suchmasken müssen direkt durch das Pipe-Zeichen | getrennt eingegeben werden.' + #13 +
    '- Beispiel: Lights at the*|Lake* findet u.a.: Lights at the Night Circus.jpg sowie Lake Mist.txt, usw.' + #13 +
    '- Beispiel: *.pdf|*.prn findet alle Dateien mit der Endung pdf und prn.' + #13 + #13 +
    'Versteckt+System:' + #13 +
    '- [✓] Zeigt auch alle Datei(en)/Verzeichnis(se) an mit dem Attribut Hidden (H) und System (S).' + #13 +
    '- [-] Es werden zusätzlich alle Dateiattribute zum markiertem Eintrag angezeigt.' + #13 +
    '- Dateiattribute: Archive [A], Hidden [H], ReadOnly [R], System [S], Directory [D].' + #13 + #13 +
    'Text suchen:' + #13 +
    '- Läßt sich nur bei "Zeige nur Dateien" nutzen.' + #13 +
    '- Bei Auswahl "[X] inkl. PDF" werden auch PDF-Dateien durchsucht.' + #13 + #13 +
    'Suchergebnis:' + #13 +
    '- Angezeigt werden sortiert Datei(en) zuerst, Verzeichnis(se) zuletzt.' + #13 +
    '- Zur Suche die Checkbox "Suche im Suchergebnis" anklicken (oder F2) und dann einfach' + #13 +
    '  Suchbegriff in Suchfeld unten links eingeben.' + #13 +
    '- Alt+linker Mausklick öffnet markierte Datei des Suchergebnisses.' + #13 +
    '- Rechter Mausklick öffnet Standard-Kontextmenü der markierten Datei/Verzeichnis.' + #13 +
    '- Doppelklick mit der Maus geht direkt im Hauptfenster zur markierten Datei/Verzeichnis.' + #13 +
    '  Handelt es sich um eine PDF-Datei, wird diese im FreePDF64-Viewer angezeigt. Mit F10' + #13 +
    '  geht man auch bei PDF-Dateien im Hauptfenster zur markierten Datei.' + #13 +
    '- F3 zeigt markierte PDF- und Bilddateien im FreePDF64-Viewer an.' + #13 +
    '  Textdateien (z. B. TXT, LOG, INI) werden im Ausgabebereich des Hauptfensters angezeigt.' + #13 +
    '- Strg+A markiert alle Dateien des Suchergebnisses.';

  // Gesamten Text in das RichEdit schreiben.
  Suche_Info.RichEdit1.PlainText := False;
  Suche_Info.RichEdit1.Lines.Text := SuchText;

  // Überschriften fett formatieren.
  FormatiereText('Suchen nach:', [fsBold]);
  FormatiereText('Versteckt+System:', [fsBold]);
  FormatiereText('Text suchen:', [fsBold]);
  FormatiereText('Suchergebnis:', [fsBold]);

  // Gewünschte Beispiele fett + kursiv formatieren.
  // FormatiereText formatiert alle Vorkommen des jeweiligen Textes.
  FormatiereText('Test', [fsBold, fsItalic]);
  FormatiereText('*Test*', [fsBold, fsItalic]);
  FormatiereText('Test.', [fsBold, fsItalic]);
  FormatiereText('Test?.log', [fsBold, fsItalic]);
  FormatiereText('Test??.log', [fsBold, fsItalic]);
  FormatiereText('Test1.log', [fsBold, fsItalic]);
  FormatiereText('Test8.log', [fsBold, fsItalic]);
  FormatiereText('TestA3.log', [fsBold, fsItalic]);
  FormatiereText('Test45.log', [fsBold, fsItalic]);
  FormatiereText('Lights at the*|Lake*', [fsBold, fsItalic]);
  FormatiereText('Lights at the Night', [fsBold, fsItalic]);
  FormatiereText('Circus.jpg', [fsBold, fsItalic]);
  FormatiereText('Lake Mist.txt', [fsBold, fsItalic]);
  FormatiereText('*.pdf|*.prn', [fsBold, fsItalic]);
  FormatiereText('pdf', [fsBold, fsItalic]);
  FormatiereText('prn', [fsBold, fsItalic]);

  // Alle (*), (?) und  (|) im Info-Text
  // ebenfalls fett + kursiv formatieren.
  FormatiereText('*', [fsBold, fsItalic]);
  FormatiereText('|', [fsBold, fsItalic]);
  FormatiereText('?', [fsBold, fsItalic]);

  // Cursor/Markierung entfernen.
  Suche_Info.RichEdit1.SelStart := 0;
  Suche_Info.RichEdit1.SelLength := 0;

  Suche_Info.ShowModal;
end;

procedure TSuche_Form.Kopieren1Click(Sender: TObject);
begin
  Btn_2.Click;
end;

function TextHoehe(Font: TFont; Text: String): Integer;
var
  b: TBitMap;
begin
  b := TBitMap.Create;
  b.Canvas.Font := Font;
  Result := b.Canvas.TextHeight(Text);
  b.Free;
end;

// Ausgabe Consolelog -> Memofenster
procedure GetDosOutput(Output: TMemo; CommandLine: String; Work: String);
var
  SA: TSecurityAttributes;
  SI: TStartupInfo;
  PI: TProcessInformation;
  StdOutPipeRead, StdOutPipeWrite: THandle;
  WasOK: Boolean;
  Buffer: Array [0 .. 255] of AnsiChar;
  BytesRead: Cardinal;
  WorkDir: String;
  Handle: Boolean;
begin
  // Memo-Inhalt-Schriftfarbe auf Weiss setzen
  FreePDF64_Form.Memo1.Font.Color := clWhite;
  with SA do
  begin
    nLength := Sizeof(SA);
    bInheritHandle := True;
    lpSecurityDescriptor := NIL;
  end;
  CreatePipe(StdOutPipeRead, StdOutPipeWrite, @SA, 0);
  try
    with SI do
    begin
      FillChar(SI, Sizeof(SI), 0);
      cb := Sizeof(SI);
      dwFlags := STARTF_USESHOWWINDOW or STARTF_USESTDHANDLES;
      wShowWindow := SW_HIDE;
      hStdInput := GetStdHandle(STD_INPUT_HANDLE); // don't redirect stdin
      hStdOutput := StdOutPipeWrite;
      hStdError := StdOutPipeWrite;
    end;
    WorkDir := Work;
    Handle := CreateProcess(NIL, pchar('cmd.exe /C ' + CommandLine), NIL, NIL,
      True, 0, NIL, pchar(WorkDir), SI, PI);
    CloseHandle(StdOutPipeWrite);
    if Handle then
      try
        repeat
          WasOK := ReadFile(StdOutPipeRead, Buffer, 255, BytesRead, nil);
          if WasOK and (BytesRead > 0) then
          begin
            Buffer[BytesRead] := #0;
            Output.SelStart := Output.GetTextLen;
            Output.SelLength := 0;
            Output.SelText := Buffer;
          end;
        until (not WasOK) or (BytesRead = 0);
        WaitForSingleObject(PI.hProcess, INFINITE);
      finally
        CloseHandle(PI.hThread);
        CloseHandle(PI.hProcess);
      end;
  finally
    CloseHandle(StdOutPipeRead);
  end;
  // Memo-Inhalt-Schriftfarbe wieder auf Schwarz setzen
  FreePDF64_Form.Memo1.Font.Color := clBlack;
end;

// Datei-Info aufrufen
procedure TSuche_Form.Btn_0Click(Sender: TObject);
var
  i: Integer;
  Work, Befehlszeile, s, Root: String;
begin
  Root := '';
  if FZipResults and (ListBox1.SelCount <> 1) then Exit;
  try
  Info_Anzeigen := True;

  if ListBox1.Count = 0 then
    Exit;

  FreePDF64_Form.FavClose;
  FreePDF64_Form.Memo1.Clear;

  if not FileExists(ExifTool) then
  begin
    MessageDlgCenter('Achtung: Die Datei "exiftool.exe" fehlt im Ordner "' +
      IncludeTrailingBackslash(Einstellungen_Form.Edit8.Text) + '"!',
      mtError, [mbOk]);
    Exit;
  end;

  for i := 0 to ListBox1.Count - 1 do
  begin
    if ListBox1.Selected[i] then
    begin
      s := FSearchResults[i];
      // Prüfe, ob das erste Zeichen ein [ ist - und entfernen
      if Pos('[', s) <> 0 then
        Delete(s, 1, 1);
      // Prüfe, ob das letzte Zeichen ein ] ist - und entfernen
      if s[Length(s)] = ']' then
        Delete(s, Length(s), 1);

      Work := SearchField.Text;
      if FZipResults then
      begin
        if FSearchResults[i][1] = '[' then Exit;
        try
          s := SearchZipPreview(s, Root);
        except on E: Exception do begin MessageDlgCenter(E.Message, mtError, [mbOk]); Exit; end; end;
        Work := ExtractFileDir(s);
      end;
      FreePDF64_Form.PanelOverPrgB.Visible := True;

      if DirectoryExists(s) then
        FreePDF64_Form.PaneloverPrgB.Caption := '[' + s + ']'
      else
        FreePDF64_Form.PanelOverPrgB.Caption := s;

      Befehlszeile := ExifTool + ' -L ' + GE + ' -g1 -charset filename=cp1252 -a -All:All -e "' + s + '"';
    end;
  end;
  if ListBox1.SelCount = 0 then
  begin
    MessageDlgCenter('Datei-Informationen anzeigen: Bitte EINE Datei auswählen!', mtInformation, [mbOk]);
    Exit;
  end;

  FreePDF64_Form.Show;
  FreePDF64_Form.BringToFront;
  SuspendForMemoPreview;

  // DOS-Ausgabe nach Memo1
  GetDosOutput(FreePDF64_Form.Memo1, Befehlszeile, Work);
  // Zur ersten Memo-Zeile gehen...
  FreePDF64_Form.Memo1.Perform(EM_LineScroll, 0, -FreePDF64_Form.Memo1.Lines.Count - 1);

  if FreePDF64_Form.Memo1.Lines.Count > 0 then
  begin
    FreePDF64_Form.ShowBottomPreview;
    // Buttons unsichtbar machen...
    FreePDF64_Form.PDF_Erstellung.Visible := False;
    FreePDF64_Form.FormatBtn.Visible := False;
    FreePDF64_Form.PanelBottom.Visible := False;
  end;

  FreePDF64_Form.MemoBtn.Visible := True;
  finally
    SearchZipCleanup(Root);
    Info_Anzeigen := False;
  end;
end;

// Im Editor öffnen
procedure TSuche_Form.Btn_1Click(Sender: TObject);
var
  i: Integer;
  s: String;
begin

  if ListBox1.SelCount = 0 then
    Exit;

  try
    for i := 0 to ListBox1.Count - 1 do
    begin
      if ListBox1.Selected[i] then
      begin
        s := FSearchResults[i];
        // Prüfe, ob das erste Zeichen ein [ ist - und entfernen
        if Pos('[', s) <> 0 then
          Delete(s, 1, 1);
        // Prüfe, ob das letzte Zeichen ein ] ist - und entfernen
        if s[Length(s)] = ']' then
          Delete(s, Length(s), 1);

        if FZipResults then
        begin
          if FSearchResults[i][1] = '[' then Continue;
          OpenSearchEditor(s);
          Continue;
        end;
        if DirectoryExists(s) then
        begin
          if Einstellungen_Form.SystemklangCB.Checked then
            PlaySoundFile(ExtractFilePath(Application.ExeName) +
              'sounds\standard.wav');
          MessageDlgCenter('Keine Datei(en) ausgewählt!',
            mtInformation, [mbOk]);
          Exit;
        end;
        // Der interne Editor (Notepad) oder der in die FreePDF64.ini eingetragene wird aufgerufen...
        if Einstellungen_Form.Edit2.Text = '' then
          Einstellungen_Form.Edit2.Text := 'notepad.exe';
        ShellExecute(Application.Handle, 'open',
          pchar(Einstellungen_Form.Edit2.Text), pchar(' "' + s + '"'), NIL,
          SW_SHOWNORMAL)
      end;
    end;
  except
    MessageBox(0, 'Anzeigefehler', 'Problem', 16);
    Exit;
  end;
end;

// Suchefenster-Inhalt speichern in neue Textdatei...
procedure TSuche_Form.SuchergebnisBtnClick(Sender: TObject);
var
  f: TextFile;
  i: Integer;
  tmp, s: String;
begin
  if ListBox1.Count = 0 then
    Exit;

  s := StatusBar1.Panels[0].Text;

  StatusBar1.Panels[0].Text := '';
  StatusBar1.Panels[1].Text := '';

  AssignFile(f, ExtractFilePath(Application.ExeName) +
    'FreePDF64-Suchergebnis.txt');
  Rewrite(f);
  // Überschriftszeilen
  WriteLn(f, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss - ', Now) + 'Ergebnis der FreePDF64-Suche'));
  WriteLn(f, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss - ', Now) + 'Suchen nach: ' + FileField.Text));
  if TextCB.Text <> '' then
    WriteLn(f, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss - ', Now) + 'Textsuche  : ' + TextCB.Text));
  if DirCheckbox.Checked then
    WriteLn(f, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss - ', Now) + 'Suchen in: ' + SearchField.Text + ' (inkl. Unterverzeichnisse)'))
  else
    WriteLn(f, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss - ', Now) + 'Suchen in: ' + SearchField.Text + ' (ohne Unterverzeichnisse)'));

  WriteLn(f, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss - ', Now) + s));

  for i := 0 to ListBox1.Count - 1 do
  begin
    tmp := FSearchResults[i];
    WriteLn(f, tmp);
  end;

  WriteLn(f, '');
  CloseFile(f);
  StatusBar1.Panels[0].Text := 'Datei "FreePDF64-Suchergebnis.txt" liegt nun unter: ' + ExtractFilePath(Application.ExeName);

  if Einstellungen_Form.Edit2.Text = '' then
    Einstellungen_Form.Edit2.Text := 'notepad.exe';
  ShellExecute(Application.Handle, 'open', PChar(Einstellungen_Form.Edit2.Text), PChar(' "' + ExtractFilePath(Application.ExeName) +
               'FreePDF64-Suchergebnis.txt' + '"'), NIL, SW_SHOWNORMAL);
end;

Procedure TSuche_Form.SuchpanelResize(Sender: TObject);
begin
  StatusBar1.Canvas.Font := StatusBar1.Font;
  StatusBar1.Panels[0].Width := ListBox1.Width - (Canvas.TextWidth(StatusBar1.Panels[1].Text) + 36);
end;

// Gemeinsame Fehlerbehandlung für Kopieren und Bewegen.
procedure TSuche_Form.TransferSelectedResults(AMove: Boolean);
var
  I, ErrorCode, Choice, DoneCount, FailedCount, Total: Integer;
  S, Dest, Target, Base, Ext, ActionName, Summary: string;
  N, ConflictCount: Integer;
  SourceAttr, TargetAttr: DWORD;
  SkipConflicts, ReplaceAll, ReplaceOne, CanReplace: Boolean;
  SkipAll, Aborted, Cancelled: Boolean;
  Moved, BatchMoved: TArray<Boolean>;
  Paths: TStringList;
  Indices: TArray<Integer>;
  J, ZipIndex: Integer;
  ZipRoot: string;
  Prepare: TTransferPrepare;
  G: TGUID;
  SavedTransferClick: TNotifyEvent;
begin
  if ListBox1.SelCount = 0 then Exit;
  if AMove then
    ActionName := 'Bewegen'
  else
    ActionName := 'Kopieren';
  LMDShellSysBrowseDialog1.SelectedPath := '';
  if AMove then
    LMDShellSysBrowseDialog1.Caption := 'In welches Verzeichnis soll verschoben werden?'
  else
    LMDShellSysBrowseDialog1.Caption := 'In welches Verzeichnis soll kopiert werden?';
  LMDShellSysBrowseDialog1.InstructionText := 'Bitte das gewünschte Verzeichnis auswählen:';
  if not LMDShellSysBrowseDialog1.Execute then Exit;
  Dest := IncludeTrailingBackslash(LMDShellSysBrowseDialog1.SelectedPath);
  Total := ListBox1.SelCount;
  SetLength(Moved, ListBox1.Count);
  SkipAll := False;
  SkipConflicts := False;
  ReplaceAll := False;
  ConflictCount := 0;
  Cancelled := False;
  DoneCount := 0;
  FailedCount := 0;
  StatusBar1.Panels[1].Text := '';
  StatusBar1.Panels[0].Text := ActionName + ' wird durchgeführt...';
  ZipRoot := '';
  Prepare := nil;
  BeginSearchShellGuard;

  try

  Paths := TStringList.Create;
  try
    SetLength(Indices, Total);
    for I := 0 to ListBox1.Count - 1 do
    begin
      if not ListBox1.Selected[I] then Continue;
      S := FSearchResults[I];
      if (Length(S) >= 2) and (S[1] = '[') and (S[Length(S)] = ']') then
        S := Copy(S, 2, Length(S) - 2);
      Indices[Paths.Count] := I;
      Paths.Add(S);
    end;
    if FZipResults then
    begin
      CreateGUID(G);
      ZipRoot := TPath.Combine(TPath.GetTempPath, 'FreePDF64-ZIP-' + GUIDToString(G));
      ForceDirectories(ZipRoot);
      ZipIndex := 0;
      Prepare := function(const Source: string): string
        begin
          Inc(ZipIndex);
          Result := SearchZipExtract(Source, TPath.Combine(ZipRoot, IntToStr(ZipIndex)));
        end;
    end;

    TransferBatch(Self, Paths, Dest, ActionName, AMove, UmbenennenCB.Checked,
      BatchMoved, DoneCount, ConflictCount, FailedCount, Cancelled, Prepare);

    if FZipResults and AMove then
    begin
      EndSearchShellGuard;
      if not Cancelled and (DoneCount = Paths.Count) and (FailedCount = 0) and (ConflictCount = 0) then
      begin
        try
          SearchZipRemove(Paths);
          FreePDF64_Form.RefreshSearchTransfer(Dest, Paths, True);
          StartSearchButtonClick(nil);
        except on E: Exception do MessageDlgCenter('Zieldateien kopiert; ZIP: '+E.Message, mtError,[mbOk]); end;
      end
      else MessageDlgCenter('ZIP unverändert. Bereits übertragene Zieldateien bleiben erhalten.',mtInformation,[mbOk]);
      Exit;
    end;
    // Erst den Schutz aufheben, dann die neue Shell-Benachrichtigung senden.
    EndSearchShellGuard;
    for J := 0 to High(BatchMoved) do Moved[Indices[J]] := BatchMoved[J];
    // Nur bei moeglichen Aenderungen die sichtbaren betroffenen Listen einlesen.
    if (DoneCount > 0) or (FailedCount > 0) or Cancelled then
      FreePDF64_Form.RefreshSearchTransfer(Dest, Paths, AMove);
  finally Paths.Free; end;
  if AMove then
  begin
    for I := High(Moved) downto 0 do
      if Moved[I] then FSearchResults.Delete(I);
    RebuildSearchLowerCache;
    ResetResultSearchCache;
    ListBox1.Count := FSearchResults.Count;
    ListBox1.Invalidate;
  end;
  // Auswahl nach dem Transfer ohne Einzelereignisse zuruecksetzen.

  SavedTransferClick := ListBox1.OnClick;
  ListBox1.OnClick := nil;
  ListBox1.Perform(WM_SETREDRAW, 0, 0);
  try
    if AMove then
    begin
      ListBox1.Perform(LB_SETSEL, 0, -1);
      if ListBox1.Count > 0 then ListBox1.Perform(LB_SETSEL, 1, 0);
    end
    else
      for I := 0 to High(Moved) do
        if Moved[I] then ListBox1.Perform(LB_SETSEL, 0, I);
  finally
    ListBox1.Perform(WM_SETREDRAW, 1, 0);
    ListBox1.OnClick := SavedTransferClick;
    ListBox1.Invalidate;
  end;

  if ListBox1.SelCount > 0 then
    StatusBar1.Panels[1].Text := 'Markiert: ' + IntToStr(ListBox1.SelCount)
  else StatusBar1.Panels[1].Text := '';
  Summary := Format('%s: %d erfolgreich, %d bereits vorhanden, %d mit Fehler übersprungen.',
    [ActionName, DoneCount, ConflictCount, FailedCount]);
  if Cancelled then
    Summary := Summary + sLineBreak + Format('Abgebrochen; %d weitere Einträge nicht abgeschlossen.',
      [Total - DoneCount - FailedCount - ConflictCount]);
  StatusBar1.Panels[0].Text := Summary;

  finally
    EndSearchShellGuard;
    SearchZipCleanup(ZipRoot);

  end;
end;

// Markierte Datei(en)/Verzeichnis(se) kopieren
procedure TSuche_Form.Btn_2Click(Sender: TObject);
begin
  TransferSelectedResults(False);
end;

// Erstes und letztes Zeichen entfernen
function RemoveFirstAndLastChar(const s: string): string;
begin
  if Length(s) > 1 then
    Result := Copy(s, 2, Length(s) - 2)
  else
    Result := '';
  // Wenn der String nur ein Zeichen oder leer ist, gibt es nichts zu entfernen
end;

// Größe der Datei ermitteln
function GetFileSize(const FileName: string): Int64; // auch Hidden
var
  SearchRec: TSearchRec;
begin
  Result := -1; // Initialisiere mit -1, falls Datei nicht gefunden wird
  if FindFirst(FileName, faAnyFile, SearchRec) = 0 then
  begin
    try
      Result := SearchRec.Size;
    finally
      FindClose(SearchRec);
    end;
  end;
end;

// Abfrage auf Attribute (Dateien und Verzeichnisse)
function GetFileAttributes(const FileName: string): TFileAttributes;
var
  srec: TSearchRec;
  faReadOnly, faHidden, faArchive: Integer;
begin
  faReadOnly := $00000001;
  faHidden   := $00000002;
  faArchive  := $00000020;

  Result := [];

  if FindFirst(FileName, faAnyFile, srec) = 0 then
  begin
    try
      // allgemeine Attribute
      if (srec.Attr and faReadOnly)  <> 0 then Result := Result + [ReadOnly];
      if (srec.Attr and faHidden)    <> 0 then Result := Result + [Hidden];
      if (srec.Attr and faSysFile)   <> 0 then Result := Result + [SysFile];
      if (srec.Attr and faVolumeID)  <> 0 then Result := Result + [VolumeId];
      if (srec.Attr and faArchive)   <> 0 then Result := Result + [Archive];

      // Verzeichnisattribut
      if (srec.Attr and faDirectory) <> 0 then
        Result := Result + [Directory];

      // Kennzeichnung: beliebige Datei / Objekt
      if (srec.Attr and faAnyFile) <> 0 then
        Result := Result + [AnyFile];
    finally
      FindClose(srec);
    end;
  end;
end;

// Datum der Datei/Verzeichnis ermitteln
function GetFileLastWriteTime(const FileName: string): TDateTime;
var
  FileInfo: TShFileInfo;
  FileHandle: THandle;
  FileData: TWin32FindData;
  SystemTime: TSystemTime;
  LocalFileTime: TFileTime;
begin
  // Initialize the TShFileInfo structure
  ZeroMemory(@FileInfo, SizeOf(FileInfo));

  // Get the file handle
  FileHandle := FindFirstFile(PChar(FileName), FileData);
  if FileHandle <> INVALID_HANDLE_VALUE then
  begin
    try
      // Convert the file time to local file time
      FileTimeToLocalFileTime(FileData.ftLastWriteTime, LocalFileTime);
      // Convert the local file time to system time
      FileTimeToSystemTime(LocalFileTime, SystemTime);
      // Convert the system time to TDateTime
      Result := SystemTimeToDateTime(SystemTime);
    finally
      // Close the file handle
      CloseHandle(FileHandle);
//      Windows.FindClose(FileHandle);
    end;
  end
  else
    raise Exception.CreateFmt('File not found: %s', [FileName]);
end;

function SearchZipPath(const P: string; out Archive, Prefix: string): Boolean; forward;

function ZipSearchStatus(const Path: string): string;
var
  Archive, Prefix, Entry, Name: string;
  Z: TZipFile;
  H: TZipHeader;
  I: Integer;
  D: TDateTime;
  IsDir: Boolean;
begin
  Result := '';
  Entry := Path;
  IsDir := (Entry <> '') and (Entry[1] = '[');
  if IsDir then Entry := Copy(Entry, 2, Length(Entry)-2);
  if not SearchZipPath(Entry, Archive, Prefix) then Exit;
  Entry := ExcludeTrailingPathDelimiter(Prefix);
  if IsDir then Result := 'Verzeichnis im ZIP-Archiv';
  Z := TZipFile.Create;
  try
    try
      Z.Open(Archive, zmRead);
      for I := 0 to Z.FileCount - 1 do
      begin
        Name := StringReplace(Z.FileNames[I], '/', '\', [rfReplaceAll]);
        if not SameText(ExcludeTrailingPathDelimiter(Name), Entry) then Continue;
        if IsDir <> ((Name <> '') and (Name[Length(Name)] = '\')) then Continue;
        H := Z.FileInfo[I];
        if not IsDir then
          Result := FloatToStrF(Int64(H.UncompressedSize64), ffNumber, 15, 0) + ' Bytes';
        if H.ModifiedDateTime <> 0 then
        begin
          try
            D := FileDateToDateTime(Integer(H.ModifiedDateTime));
            Result := FormatDateTime('dd.mm.yyyy hh:mm:ss', D) + ', ' + Result;
          except
            // Ungültiges ZIP-Datum: vorhandene Größenangabe beibehalten.
          end;
        end;
        Break;
      end;
    except
      Result := 'ZIP-Dateiinformationen nicht verfügbar';
    end;
  finally
    Z.Free;
  end;
end;

procedure TSuche_Form.ListBox1Click(Sender: TObject);
var
  i, SelectedCount: Integer;
  s: String;
  d: TDateTime;
  at: String;
  fa: TFileAttributes;
begin
  if TransferUIActive then Exit;
  SucheEdit.Visible      := False;
  AnzeigenPanel.Visible  := False;
  SuchergebnisCB.Checked := False;

  if ListBox1.Count = 0 then
    Exit;

  SelectedCount := ListBox1.SelCount;
  if SelectedCount > 0 then
    StatusBar1.Panels[1].Text := 'Markiert: ' + IntToStr(SelectedCount)
  else
    StatusBar1.Panels[1].Text := '';
  // Dateidetails nur bei Einzelauswahl: keine tausend synchronen Dateizugriffe.
  if SelectedCount <> 1 then
  begin
    StatusBar1.Panels[0].Text := '';
    Exit;
  end;

  for i := 0 to ListBox1.Count - 1 do
    if ListBox1.Selected[i] then
    begin
      if FZipResults then
      begin
        StatusBar1.Panels[0].Text := ZipSearchStatus(FSearchResults[i]);
        Break;
      end;
      if FileExists(FSearchResults[i]) then
      begin
        d := GetFileLastWriteTime(FSearchResults[i]);

        // Größenausgabe formatieren
        s := FloatToStrF(GetFileSize(FSearchResults[i]),
                         ffNumber, 15, 0) + ' Bytes';

        if HiddenCheckBox.State = cbGrayed then
        begin
          fa := GetFileAttributes(FSearchResults[i]);

          at := '';
          if ReadOnly  in fa then at := at + 'R';
          if Archive   in fa then at := at + 'A';
          if Hidden    in fa then at := at + 'H';
          if SysFile   in fa then at := at + 'S';
          if Directory in fa then at := at + 'D';

          StatusBar1.Panels[0].Text :=
            FormatDateTime('dd.mm.yyyy hh:mm:ss', d) +
            ', ' + s +
            ' (Attribute: ' + at + ')';

          if at = '' then
            StatusBar1.Panels[0].Text :=
              FormatDateTime('dd.mm.yyyy hh:mm:ss', d) +
              ', ' + s;
        end
        else
          StatusBar1.Panels[0].Text :=
            FormatDateTime('dd.mm.yyyy hh:mm:ss', d) +
            ', ' + s;
      end
      else if DirectoryExists(RemoveFirstAndLastChar(FSearchResults[i])) then
      begin
        d := GetFileLastWriteTime(
               RemoveFirstAndLastChar(FSearchResults[i]));

        if HiddenCheckBox.State = cbGrayed then
        begin
          fa := GetFileAttributes(
                  RemoveFirstAndLastChar(FSearchResults[i]));

          at := '';
          if ReadOnly  in fa then at := at + 'R';
          if Archive   in fa then at := at + 'A';
          if Hidden    in fa then at := at + 'H';
          if SysFile   in fa then at := at + 'S';
          if Directory in fa then at := at + 'D';

          StatusBar1.Panels[0].Text :=
            FormatDateTime('dd.mm.yyyy hh:mm:ss', d) +
            ' (Attribute: ' + at + ')';

          if at = '' then
            StatusBar1.Panels[0].Text :=
              FormatDateTime('dd.mm.yyyy hh:mm:ss', d);
        end
        else
          StatusBar1.Panels[0].Text :=
            FormatDateTime('dd.mm.yyyy hh:mm:ss', d);
      end;
      Break;
    end;
end;

// Markierte Datei(en)/Verzeichnis(se) verschieben
procedure TSuche_Form.Btn_3Click(Sender: TObject);
begin
  TransferSelectedResults(True);
end;

procedure TSuche_Form.Timer1Timer(Sender: TObject);
var
  DateiAnzahl: Integer;
  VerzeichnisAnzahl: Integer;
  StatusText: string;
begin
  // Timer zunächst ausschalten.
  Timer1.Enabled := False;

  // =========================================================
  // SUCHE LÄUFT NOCH
  //
  // Der Start-Button ist während der Suche deaktiviert.
  // In diesem Fall nur den aktuellen Pfad anzeigen.
  // =========================================================
  if not StartSearchButton.Enabled then
  begin
    if StatusBar1.Panels[0].Text <> Anzeige then
      StatusBar1.Panels[0].Text := Anzeige;

    // Timer wieder aktivieren, damit der nächste
    // aktuelle Suchpfad angezeigt werden kann.
    Timer1.Enabled := True;

    Exit;
  end;

  // =========================================================
  // SUCHE IST BEENDET ODER WURDE ABGEBROCHEN
  // =========================================================

  // ---------------------------------------------------------
  // Anzahl Verzeichnisse
  // ---------------------------------------------------------
  VerzeichnisAnzahl := Zaehler;

  // ---------------------------------------------------------
  // Anzahl Dateien
  //
  // ListBox1 enthält am Ende:
  //
  //   Verzeichnisse + Dateien
  //
  // Zaehler enthält:
  //
  //   Verzeichnisse
  //
  // Deshalb:
  //
  //   Dateien = ListBox1.Count - Zaehler
  // ---------------------------------------------------------
  DateiAnzahl :=
    ListBox1.Count - VerzeichnisAnzahl;

  // Sicherheit gegen negative Werte
  if VerzeichnisAnzahl < 0 then
    VerzeichnisAnzahl := 0;

  if DateiAnzahl < 0 then
    DateiAnzahl := 0;

  // =========================================================
  // STATUS-TEXT ERSTELLEN
  // =========================================================
  case FilesFoldersCB.ItemIndex of

    // =======================================================
    // Dateien und Verzeichnisse
    // =======================================================
    0:
      begin
        if DateiCheckBox.Checked then
        begin
          // Nur Dateien
          StatusText :=
            '[' +
            IntToStr(DateiAnzahl) +
            ' Datei(en) gefunden]';
        end
        else
        begin
          // Dateien und Verzeichnisse
          StatusText :=
            '[' +
            IntToStr(DateiAnzahl) +
            ' Datei(en) und ' +
            IntToStr(VerzeichnisAnzahl) +
            ' Verzeichnis(se) gefunden]';
        end;
      end;

    // =======================================================
    // Nur Dateien
    // =======================================================
    1:
      begin
        StatusText :=
          '[' +
          IntToStr(DateiAnzahl) +
          ' Datei(en) gefunden]';
      end;

    // =======================================================
    // Nur Verzeichnisse
    // =======================================================
    2:
      begin
        StatusText :=
          '[' +
          IntToStr(VerzeichnisAnzahl) +
          ' Verzeichnis(se) gefunden]';
      end;

  else
    begin
      StatusBar1.Panels[0].Text := '';
      Exit;
    end;

  end;

  // =========================================================
  // ABGEBROCHEN?
  // =========================================================
  if StopSuche then
    StatusText :=
      StatusText +
      ' - Suche abgebrochen';

  // =========================================================
  // GESAMTE SUCHDAUER STOPPEN
  //
  // Die Stoppuhr wurde beim Klick auf den Start-Button
  // gestartet.
  // =========================================================
  if SearchStopwatch.IsRunning then
    SearchStopwatch.Stop;

  // =========================================================
  // GESAMTE SUCHDAUER ANZEIGEN
  // =========================================================
  StatusText :=
    StatusText + Format('   |  Suchdauer: %.2f s', [SearchStopwatch.Elapsed.TotalSeconds]);

  // =========================================================
  // ENDGÜLTIGE STATUSANZEIGE
  // =========================================================
  StatusBar1.Panels[0].Text := StatusText;

end;

// PDF-Text aus pdftotext.exe extrahieren und den Suchbegriff darin suchen.
// Bei Nicht-PDF-Dateien bleibt die bisherige Byte-Suche erhalten.
function SearchPdfTextWithPdftotext(const FileName, ForString: string;
  CaseSensitive: Boolean): Longint;
var
  ExePath, TempPath, TempFile, CommandLine: string;
  StartupInfo: TStartupInfo;
  ProcessInfo: TProcessInformation;
  ExitCode: Cardinal;
  PdfText, SearchFor: string;
  Cmd: array[0..32767] of Char;
  TempBuffer: array[0..MAX_PATH] of Char;
  TempDirBuffer: array[0..MAX_PATH] of Char;
  Created: Boolean;
begin
  Result := -1;
  ExePath := IncludeTrailingPathDelimiter(ExtractFilePath(Application.ExeName)) +
    'xpdf\bin64\pdftotext.exe';

  if not FileExists(ExePath) then
    Exit;

  if GetTempPath(Length(TempDirBuffer), TempDirBuffer) = 0 then
    Exit;
  TempPath := IncludeTrailingPathDelimiter(string(TempDirBuffer));
  if GetTempFileName(PChar(TempPath), 'fp6', 0, TempBuffer) = 0 then
    Exit;
  TempFile := string(TempBuffer);

  try
    // pdftotext erwartet eine Ausgabedatei. Die von GetTempFileName
    // angelegte leere Datei wird deshalb vor dem Start entfernt.
    DeleteFile(TempFile);

    // -enc UTF-8 sorgt für eine einheitliche Kodierung der Textausgabe.
    // -q unterdrückt unnötige Meldungen; Pfade werden in Anführungszeichen gesetzt.
    CommandLine := '"' + ExePath + '" -q -enc UTF-8 "' + FileName + '" "' + TempFile + '"';
    StrPLCopy(Cmd, CommandLine, Length(Cmd) - 1);

    FillChar(StartupInfo, SizeOf(StartupInfo), 0);
    StartupInfo.cb := SizeOf(StartupInfo);
    StartupInfo.dwFlags := STARTF_USESHOWWINDOW;
    StartupInfo.wShowWindow := SW_HIDE;
    FillChar(ProcessInfo, SizeOf(ProcessInfo), 0);

    Created := CreateProcess(nil, Cmd, nil, nil, False, CREATE_NO_WINDOW,
      nil, PChar(ExtractFilePath(ExePath)), StartupInfo, ProcessInfo);
    if not Created then
      Exit;

    try
      WaitForSingleObject(ProcessInfo.hProcess, INFINITE);
      if not GetExitCodeProcess(ProcessInfo.hProcess, ExitCode) then
        Exit;
      if ExitCode <> 0 then
        Exit;
    finally
      CloseHandle(ProcessInfo.hThread);
      CloseHandle(ProcessInfo.hProcess);
    end;

    if not FileExists(TempFile) then
      Exit;

    try
      PdfText := TFile.ReadAllText(TempFile, TEncoding.UTF8);
    except
      Exit;
    end;

    if CaseSensitive then
    begin
      SearchFor := ForString;
    end
    else
    begin
      PdfText := UpperCase(PdfText);
      SearchFor := UpperCase(ForString);
    end;

    if Pos(SearchFor, PdfText) > 0 then
      Result := 0;
  finally
    if FileExists(TempFile) then
      DeleteFile(TempFile);
  end;
end;

// Textsuche in Datei(en)
function ScanFile(const FileName, forString: string; caseSensitive: Boolean): Longint;
const
  BufferSize = 32768; // 32 KB
var
  F: TFileStream;
  Buffer: TBytes;
  ReadBytes: Integer;
  SearchFor: string;
  Haystack: string;
  PosFound: Integer;
  Overlap: Integer;
  Ext: string;
begin
  Result := -1;

  if (forString = '') or (FileName = '') then
    Exit;

  // PDFs müssen als PDF-Text extrahiert werden. Die Suche in den rohen
  // PDF-Bytes findet komprimierten oder kodierten Text nicht zuverlässig.
  if Suche_Form.PDFCB.Checked then
  begin
    Ext := LowerCase(ExtractFileExt(FileName));
    if Ext = '.pdf' then
      Exit(SearchPdfTextWithPdftotext(FileName, forString, caseSensitive));
  end;

  // Suchstring vorbereiten
  if caseSensitive then
    SearchFor := forString
  else
    SearchFor := UpperCase(forString);

  // Datei öffnen (ReadOnly, aber löschbar!)
  F := nil;
  try
    try
      F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
      SetLength(Buffer, BufferSize);
      Overlap := Length(SearchFor);

      while True do
      begin
        ReadBytes := F.Read(Buffer[0], BufferSize);
        if ReadBytes = 0 then
          Break;

        // Puffer in String konvertieren
        SetString(Haystack, PAnsiChar(@Buffer[0]), ReadBytes);

        if not caseSensitive then
          Haystack := UpperCase(Haystack);

        PosFound := Pos(SearchFor, Haystack);

        if PosFound > 0 then
        begin
          Result := F.Position - ReadBytes + PosFound - 1;
          Break;
        end;

        // Überlappung für Suchstring am Blockende
        if ReadBytes = BufferSize then
          F.Position := F.Position - Overlap;
      end;
    except
      // Datei kann nicht gelesen werden: Datei überspringen.
      Result := -1;
    end;
  finally
    F.Free;
  end;
end;

// Rekursiv suchen mit FindFirst...
// Der 2te Parameter sind die Dateiattribute:
// faReadOnly      Schreibgeschützte Datei
// faHidden        Versteckte Datei
// faSysFile       Systemdatei
// faVolumeID      Laufwerks-ID-Datei
// faDirectory     Verzeichnis
// faArchive       Archivdatei
// faAnyFile       Beliebige Datei
// Der Parameter gibt an, welche Dateien mit welchem Dateiattribut gesucht werden sollen.
// Auch kann auf diese Weise nach Verzeichnissen gesucht werden können.

// Dem dritten Parameter werden letztendlich bei einem Sucherfolg die Dateiinformationen übergeben:
// type
// TSearchRec = record
// Time: Integer;
// Size: Integer;
// Attr: Integer;
// Name: TFileName;
// ExcludeAttr: Integer;
// FindHandle: THandle;
// FindData: TWin32FindData; z.B. SR.FindData.cFileName
// end;

// ============================================================================
// SUCHE OHNE DATUMS- UND GRÖSSENABFRAGE
// ============================================================================
procedure GetFilesInDirectory(Directory: string; const Mask: string;
  List: TStrings; WithSubDirs, ClearList: Boolean);
var
  DirectoryResults: TStringList;
  FileResults: TStringList;

  FirstResultsShown: Integer;
  ResultsPublishedOnStop: Boolean;

  LastStatusUpdate: UInt64;
  LastMessagePump: UInt64;
  MaskArray: TStringDynArray;

  procedure PublishResults;
  var
    I: Integer;
    TotalCount: Integer;
    EstimatedBytes: NativeInt;
  begin
    TotalCount := DirectoryResults.Count + FileResults.Count;
    EstimatedBytes := 0;

    // Grobe Schätzung des benötigten Textspeichers für die ListBox.
    // Die Suchlogik und die Reihenfolge der Ergebnisse bleiben unverändert.
    for I := 0 to DirectoryResults.Count - 1 do
      Inc(EstimatedBytes, NativeInt(Length(DirectoryResults[I])) * SizeOf(Char));

    for I := 0 to FileResults.Count - 1 do
      Inc(EstimatedBytes, NativeInt(Length(FileResults[I])) * SizeOf(Char));

    List.BeginUpdate;
    try
      List.Clear;

      // Windows vorab über die ungefähre Anzahl und Speichergröße informieren.
      // List ist TStrings; deshalb wird die Windows-Nachricht direkt an die ListBox gesendet.
      if (TotalCount > 0) and Assigned(Suche_Form) and Assigned(Suche_Form.ListBox1) then
        Suche_Form.ListBox1.Perform(LB_INITSTORAGE, TotalCount, EstimatedBytes);

      for I := 0 to DirectoryResults.Count - 1 do
        List.Add(DirectoryResults[I]);

      for I := 0 to FileResults.Count - 1 do
        List.Add(FileResults[I]);
    finally
      List.EndUpdate;
    end;
  end;

  procedure PublishResultsOnStop;
  begin
    if ResultsPublishedOnStop then
      Exit;

    ResultsPublishedOnStop := True;
    PublishResults;
  end;

  procedure UpdateSearchStatus(const CurrentDirectory: string);
  var
    NowTick: UInt64;
  begin
    NowTick := GetTickCount64;

    if (LastStatusUpdate = 0) or
       (NowTick - LastStatusUpdate >= 100) then
    begin
      LastStatusUpdate := NowTick;
      Anzeige := CurrentDirectory;
      Suche_Form.Timer1.Enabled := True;
      if not ResultsPublishedOnStop then
        Suche_Form.PublishLiveSearchResults;
    end;
  end;

  function SearchShouldStop(const CurrentDirectory: string): Boolean;
  var
    NowTick: UInt64;
  begin
    UpdateSearchStatus(CurrentDirectory);

    // Nachrichten regelmäßig, aber nicht pro Dateisystemeintrag verarbeiten.
    // Abbrechen bleibt auch bei großen Ergebnislisten ansprechbar.
    NowTick := GetTickCount64;
    if (LastMessagePump = 0) or (NowTick - LastMessagePump >= 50) then
    begin
      LastMessagePump := NowTick;
      Application.ProcessMessages;
    end;

    Result := StopSuche;

    if Result then
      PublishResultsOnStop;
  end;

  function FindFirstExW(const Path: string;
    var Data: WIN32_FIND_DATAW): THandle;
  begin
    Result :=
      FindFirstFileExW(
        PChar(Path),
        FindExInfoBasic,
        @Data,
        FindExSearchNameMatch,
        nil,
        0
      );
  end;

  function FormatSearchResult(const FullPath: string;
    IsDirectory: Boolean): string;
  begin
    if IsDirectory then
      Result := '[' + FullPath + ']'
    else
      Result := FullPath;
  end;

  procedure ShowSearchResult(const S: string);
  begin
    if FirstResultsShown >= 100 then
      Exit;

    Inc(FirstResultsShown);

    List.Add(S);

    if Assigned(Suche_Form) and Assigned(Suche_Form.ListBox1) then
      if Suche_Form.PublishLiveSearchResults then
      begin
        LastMessagePump := GetTickCount64;
        Application.ProcessMessages;
      end;

    if StopSuche then
      PublishResultsOnStop;
  end;

  procedure AddDirectoryResult(const FullPath: string);
  var
    S: string;
  begin
    if StopSuche then
      Exit;

    S := FormatSearchResult(FullPath, True);

    DirectoryResults.Add(S);

    ShowSearchResult(S);

    Inc(Zaehler);
  end;

  procedure AddFileResult(const FullPath: string);
  var
    S: string;
  begin
    if StopSuche then
      Exit;

    S := FormatSearchResult(FullPath, False);

    FileResults.Add(S);

    ShowSearchResult(S);
  end;

  procedure ScanDir(const Dir: string);
  var
    h: THandle;
    fd: WIN32_FIND_DATAW;

    ShowDirs: Boolean;
    ShowFiles: Boolean;

    SearchText: string;
    SearchTextUpper: string;
    HasSearchText: Boolean;

    NameStr: string;
    FullPath: string;

    IsDir, MaskOK: Boolean;
    Maske: string;

    SubDirs: TStringList;
    I: Integer;

    DirectoryMatchesMask: Boolean;

    ScanResult: Longint;

    HiddenAndSystem: Boolean;
  begin
    if SearchShouldStop(Dir) then
      Exit;

    SearchText := Suche_Form.TextCB.Text;
    HasSearchText := SearchText <> '';
    if HasSearchText then
      SearchTextUpper := UpperCase(SearchText)
    else
      SearchTextUpper := '';

    ShowDirs :=
      (Suche_Form.FilesFoldersCB.ItemIndex = 0) or
      (Suche_Form.FilesFoldersCB.ItemIndex = 2);

    ShowFiles :=
      (Suche_Form.FilesFoldersCB.ItemIndex = 0) or
      (Suche_Form.FilesFoldersCB.ItemIndex = 1);

    h := FindFirstExW(Dir + '*.*', fd);

    if h <> INVALID_HANDLE_VALUE then
    try
      repeat
        if SearchShouldStop(Dir) then
          Break;

        NameStr := fd.cFileName;

        if (NameStr <> '.') and
           (NameStr <> '..') then
        begin
          Inc(SuchZaehler);

          IsDir :=
            (fd.dwFileAttributes and
             FILE_ATTRIBUTE_DIRECTORY) <> 0;

          FullPath := Dir + NameStr;

          // --------------------------------------------------------------
          // HIDDEN + SYSTEM
          //
          // cbUnchecked:
          //   HIDDEN + SYSTEM gleichzeitig -> nicht anzeigen
          //
          // cbChecked:
          //   alles anzeigen
          //
          // cbGrayed:
          //   wie im Original ebenfalls alles anzeigen
          // --------------------------------------------------------------
          HiddenAndSystem :=
            ((fd.dwFileAttributes and FILE_ATTRIBUTE_HIDDEN) <> 0) and
            ((fd.dwFileAttributes and FILE_ATTRIBUTE_SYSTEM) <> 0);

          if (Suche_Form.HiddenCheckbox.State = cbUnchecked) and
             HiddenAndSystem then
          begin
            // HIDDEN + SYSTEM wird nur bei cbUnchecked übersprungen.
          end
          else if IsDir and ShowDirs then
          begin
            DirectoryMatchesMask := False;

            for Maske in MaskArray do
            begin
              if SearchShouldStop(Dir) then
                Break;

              if ExactMatch then
                DirectoryMatchesMask := SameText(NameStr, Maske)
              else
                DirectoryMatchesMask := MatchesMask(NameStr, Maske);

              if DirectoryMatchesMask then
                Break;
            end;

            if DirectoryMatchesMask and
               not StopSuche then
            begin
              if (not HasSearchText) or
                 (Pos(
                    SearchTextUpper,
                    UpperCase(NameStr)
                  ) > 0) then
              begin
                AddDirectoryResult(FullPath);
              end;
            end;
          end
          else if (not IsDir) and ShowFiles then
          begin
            for Maske in MaskArray do
            begin
              if SearchShouldStop(Dir) then
                Break;


              if ExactMatch then
                MaskOK := SameText(NameStr, Maske)
              else
                MaskOK := MatchesMask(NameStr, Maske);

              if not MaskOK then
                Continue;

              begin
                if not HasSearchText then
                begin
                  AddFileResult(FullPath);
                end
                else
                begin
                  if StopSuche then
                    Break;

                  ScanResult :=
                    ScanFile(
                      FullPath,
                      SearchText,
                      False
                    );

                  if ScanResult = -2 then
                  begin
                    StopSuche := True;
                    PublishResultsOnStop;
                    Exit;
                  end;

                  if ScanResult >= 0 then
                  begin
                    if not StopSuche then
                      AddFileResult(FullPath);
                  end;
                end;

                Break;
              end;
            end;
          end;
        end;

      until StopSuche or
            not FindNextFileW(h, fd);

    finally
      CloseHandle(h);
    end;

    // ================================================================
    // UNTERVERZEICHNISSE
    // ================================================================
    if WithSubDirs and
       not StopSuche then
    begin
      SubDirs := TStringList.Create;
      try
        SubDirs.CaseSensitive := False;
        SubDirs.Sorted := True;

        h := FindFirstExW(Dir + '*.*', fd);

        if h <> INVALID_HANDLE_VALUE then
        try
          repeat
            if SearchShouldStop(Dir) then
              Break;

            NameStr := fd.cFileName;

            if ((fd.dwFileAttributes and
                 FILE_ATTRIBUTE_DIRECTORY) <> 0) and
               (NameStr <> '.') and
               (NameStr <> '..') then
            begin
              // ----------------------------------------------------------
              // Auch hier ausschließlich HIDDEN + SYSTEM prüfen.
              //
              // cbUnchecked -> H+S-Verzeichnis nicht durchsuchen
              // cbChecked    -> H+S-Verzeichnis durchsuchen
              // cbGrayed    -> H+S-Verzeichnis durchsuchen
              // ----------------------------------------------------------
              HiddenAndSystem :=
                ((fd.dwFileAttributes and FILE_ATTRIBUTE_HIDDEN) <> 0) and
                ((fd.dwFileAttributes and FILE_ATTRIBUTE_SYSTEM) <> 0);

              if (Suche_Form.HiddenCheckbox.State <> cbUnchecked) or
                 not HiddenAndSystem then
              begin
                SubDirs.Add(NameStr);
              end;
            end;

          until StopSuche or
                not FindNextFileW(h, fd);

        finally
          CloseHandle(h);
        end;

        for I := 0 to SubDirs.Count - 1 do
        begin
          if SearchShouldStop(Dir) then
            Break;

          ScanDir(
            IncludeTrailingPathDelimiter(
              Dir + SubDirs[I]
            )
          );

          if StopSuche then
            Break;
        end;

      finally
        SubDirs.Free;
      end;
    end;

    UpdateSearchStatus(Dir);
  end;

var
  RootDirectory: string;
begin
  Zaehler := 0;

  FirstResultsShown := 0;
  ResultsPublishedOnStop := False;
  LastStatusUpdate := 0;
  LastMessagePump := 0;
  MaskArray := SplitString(Mask, '|');

  DirectoryResults := nil;
  FileResults := nil;

  try
    DirectoryResults := TStringList.Create;
    FileResults := TStringList.Create;
    FileResults.CaseSensitive := False;
    FileResults.Sorted := True;
    FileResults.Duplicates := dupIgnore;

    DirectoryResults.CaseSensitive := False;
    DirectoryResults.Duplicates := dupIgnore;

    if ClearList then
      List.Clear;

    if Directory = '\' then
      Exit;

    RootDirectory :=
      IncludeTrailingPathDelimiter(Directory);

    ScanDir(RootDirectory);

    // Falls noch kein sofortiger Abbruch-Publish erfolgt ist:
    PublishResults;

  finally
    DirectoryResults.Free;
    FileResults.Free;
  end;
end;

// ============================================================================
// DATE / SIZE
// ============================================================================
procedure GetFilesInDirectory_DateSize(Directory: string; const Mask: string;
  List: TStrings; MinMaxFileSize: Int64; WithSubDirs, ClearList: Boolean);
var
  DirectoryResults: TStringList;
  FileResults: TStringList;

  FirstResultsShown: Integer;
  ResultsPublishedOnStop: Boolean;

  LastStatusUpdate: UInt64;
  LastMessagePump: UInt64;
  MaskArray: TStringDynArray;

  procedure PublishResults;
  var
    I: Integer;
    TotalCount: Integer;
    EstimatedBytes: NativeInt;
  begin
    TotalCount := DirectoryResults.Count + FileResults.Count;
    EstimatedBytes := 0;

    // Grobe Schätzung des benötigten Textspeichers für die ListBox.
    // Die Suchlogik und die Reihenfolge der Ergebnisse bleiben unverändert.
    for I := 0 to DirectoryResults.Count - 1 do
      Inc(EstimatedBytes, NativeInt(Length(DirectoryResults[I])) * SizeOf(Char));

    for I := 0 to FileResults.Count - 1 do
      Inc(EstimatedBytes, NativeInt(Length(FileResults[I])) * SizeOf(Char));

    List.BeginUpdate;
    try
      List.Clear;

      // Windows vorab über die ungefähre Anzahl und Speichergröße informieren.
      // List ist TStrings; deshalb wird die Windows-Nachricht direkt an die ListBox gesendet.
      if (TotalCount > 0) and Assigned(Suche_Form) and Assigned(Suche_Form.ListBox1) then
        Suche_Form.ListBox1.Perform(LB_INITSTORAGE, TotalCount, EstimatedBytes);

      for I := 0 to DirectoryResults.Count - 1 do
        List.Add(DirectoryResults[I]);

      for I := 0 to FileResults.Count - 1 do
        List.Add(FileResults[I]);
    finally
      List.EndUpdate;
    end;
  end;

  procedure PublishResultsOnStop;
  begin
    if ResultsPublishedOnStop then
      Exit;

    ResultsPublishedOnStop := True;
    PublishResults;
  end;

  procedure UpdateSearchStatus(const CurrentDirectory: string);
  var
    NowTick: UInt64;
  begin
    NowTick := GetTickCount64;

    if (LastStatusUpdate = 0) or
       (NowTick - LastStatusUpdate >= 100) then
    begin
      LastStatusUpdate := NowTick;
      Anzeige := CurrentDirectory;
      Suche_Form.Timer1.Enabled := True;
      if not ResultsPublishedOnStop then
        Suche_Form.PublishLiveSearchResults;
    end;
  end;

  function SearchShouldStop(const CurrentDirectory: string): Boolean;
  var
    NowTick: UInt64;
  begin
    UpdateSearchStatus(CurrentDirectory);

    // Nachrichten regelmäßig, aber nicht pro Dateisystemeintrag verarbeiten.
    // Abbrechen bleibt auch bei großen Ergebnislisten ansprechbar.
    NowTick := GetTickCount64;
    if (LastMessagePump = 0) or (NowTick - LastMessagePump >= 50) then
    begin
      LastMessagePump := NowTick;
      Application.ProcessMessages;
    end;

    Result := StopSuche;

    if Result then
      PublishResultsOnStop;
  end;

  function FindFirstExW(const Path: string;
    var Data: WIN32_FIND_DATAW): THandle;
  begin
    Result :=
      FindFirstFileExW(
        PChar(Path),
        FindExInfoBasic,
        @Data,
        FindExSearchNameMatch,
        nil,
        0
      );
  end;

  function FormatSearchResult(const FullPath: string;
    IsDirectory: Boolean): string;
  begin
    if IsDirectory then
      Result := '[' + FullPath + ']'
    else
      Result := FullPath;
  end;

  function FileTimeToDateTimeValue(
    const FileTime: TFileTime): TDateTime;
  var
    LocalFileTime: TFileTime;
    SystemTime: TSystemTime;
  begin
    Result := 0;

    if FileTimeToLocalFileTime(
      FileTime,
      LocalFileTime
    ) then
    begin
      if FileTimeToSystemTime(
        LocalFileTime,
        SystemTime
      ) then
      begin
        Result := SystemTimeToDateTime(SystemTime);
      end;
    end;
  end;

  function GetFileSize64(
    const Data: WIN32_FIND_DATAW): Int64;
  begin
    Result :=
      (Int64(Data.nFileSizeHigh) shl 32) or
      Int64(Data.nFileSizeLow);
  end;

  procedure ShowSearchResult(const S: string);
  begin
    if FirstResultsShown >= 100 then
      Exit;

    Inc(FirstResultsShown);

    List.Add(S);

    if Assigned(Suche_Form) and Assigned(Suche_Form.ListBox1) then
      if Suche_Form.PublishLiveSearchResults then
      begin
        LastMessagePump := GetTickCount64;
        Application.ProcessMessages;
      end;

    if StopSuche then
      PublishResultsOnStop;
  end;

  procedure AddDirectoryResult(const FullPath: string);
  var
    S: string;
  begin
    if StopSuche then
      Exit;

    S := FormatSearchResult(FullPath, True);

    DirectoryResults.Add(S);

    ShowSearchResult(S);

    Inc(Zaehler);
  end;

  procedure AddFileResult(const FullPath: string);
  var
    S: string;
  begin
    if StopSuche then
      Exit;

    S := FormatSearchResult(FullPath, False);

    FileResults.Add(S);

    ShowSearchResult(S);
  end;

  procedure ScanDir(const Dir: string);
  var
    h: THandle;
    fd: WIN32_FIND_DATAW;

    SearchTextUpper: string;

    ShowDirs: Boolean;
    ShowFiles: Boolean;

    CheckDate: Boolean;
    CheckSize: Boolean;
    CheckText: Boolean;

    SearchText: string;
    MinDate: TDateTime;
    MaxDate: TDateTime;

    FileSizeMode: Integer;
    CurrentFileSize: Int64;
    CurrentFileDate: TDateTime;

    NameStr: string;
    FullPath: string;
    Maske: string;

    IsDir: Boolean;
    DirectoryMatchesMask: Boolean;

    SubDirs: TStringList;
    I: Integer;

    DateOK: Boolean;
    SizeOK: Boolean;
    MaskOK: Boolean;

    ScanResult: Longint;

    HiddenAndSystem: Boolean;
  begin
    if SearchShouldStop(Dir) then
      Exit;

    SearchText := Suche_Form.TextCB.Text;
    CheckText := SearchText <> '';
    if CheckText then
      SearchTextUpper := UpperCase(SearchText)
    else
      SearchTextUpper := '';

    CheckDate := Suche_Form.DatumCheckBox.Checked;
    CheckSize := Suche_Form.DateiCheckBox.Checked;

    MinDate := Suche_Form.SearchMinDate.DateTime;
    MaxDate := Suche_Form.SearchMaxDate.DateTime;

    FileSizeMode := Suche_Form.FileSizeCombo.ItemIndex;

    ShowDirs :=
      (Suche_Form.FilesFoldersCB.ItemIndex = 0) or
      (Suche_Form.FilesFoldersCB.ItemIndex = 2);

    ShowFiles :=
      (Suche_Form.FilesFoldersCB.ItemIndex = 0) or
      (Suche_Form.FilesFoldersCB.ItemIndex = 1);

    h := FindFirstExW(Dir + '*.*', fd);

    if h <> INVALID_HANDLE_VALUE then
    try
      repeat
        if SearchShouldStop(Dir) then
          Break;

        NameStr := fd.cFileName;

        if (NameStr = '.') or
           (NameStr = '..') then
          Continue;

        Inc(SuchZaehler);

        IsDir :=
          (fd.dwFileAttributes and
           FILE_ATTRIBUTE_DIRECTORY) <> 0;

        FullPath := Dir + NameStr;

        // --------------------------------------------------------------
        // HIDDEN + SYSTEM
        // --------------------------------------------------------------
        HiddenAndSystem :=
          ((fd.dwFileAttributes and FILE_ATTRIBUTE_HIDDEN) <> 0) and
          ((fd.dwFileAttributes and FILE_ATTRIBUTE_SYSTEM) <> 0);

        // Nur cbUnchecked blendet H+S aus.
        // cbChecked und cbGrayed zeigen alles.
        if (Suche_Form.HiddenCheckbox.State = cbUnchecked) and
           HiddenAndSystem then
        begin
          Continue;
        end;

        // ===================================================
        // VERZEICHNIS
        // ===================================================
        if IsDir then
        begin
          if ShowDirs then
          begin
            DateOK := True;

            if CheckDate then
            begin
              CurrentFileDate :=
                FileTimeToDateTimeValue(
                  fd.ftLastWriteTime
                );

              DateOK :=
                (CompareDateTime(
                   CurrentFileDate,
                   MinDate
                 ) >= 0) and
                (CompareDateTime(
                   CurrentFileDate,
                   MaxDate
                 ) <= 0);
            end;

            if DateOK and
               not SearchShouldStop(Dir) then
            begin
              DirectoryMatchesMask := False;

              for Maske in MaskArray do
              begin
                if SearchShouldStop(Dir) then
                  Break;

                if ExactMatch then
                  DirectoryMatchesMask := SameText(NameStr, Maske)
                else
                  DirectoryMatchesMask := MatchesMask(NameStr, Maske);

                if DirectoryMatchesMask then
                  Break;
              end;

              if DirectoryMatchesMask and
                 not StopSuche then
              begin
                if (not CheckText) or
                   (Pos(
                      SearchTextUpper,
                       UpperCase(NameStr)
                    ) > 0) then
                begin
                  AddDirectoryResult(FullPath);
                end;
              end;
            end;
          end;
        end

        // ===================================================
        // DATEI
        // ===================================================
        else if ShowFiles then
        begin
          if CheckDate then
          begin
            CurrentFileDate :=
              FileTimeToDateTimeValue(
                fd.ftLastWriteTime
              );

            DateOK :=
              (CompareDateTime(
                 CurrentFileDate,
                 MinDate
               ) >= 0) and
              (CompareDateTime(
                 CurrentFileDate,
                 MaxDate
               ) <= 0);

            if not DateOK then
              Continue;
          end;

          if CheckSize then
          begin
            CurrentFileSize :=
              GetFileSize64(fd);

            case FileSizeMode of
              0:
                SizeOK :=
                  CurrentFileSize = MinMaxFileSize;

              1:
                SizeOK :=
                  CurrentFileSize > MinMaxFileSize;

              2:
                SizeOK :=
                  CurrentFileSize < MinMaxFileSize;
            else
              SizeOK := True;
            end;

            if not SizeOK then
              Continue;
          end;

          if SearchShouldStop(Dir) then
            Break;

          MaskOK := False;

          for Maske in MaskArray do
          begin
            if SearchShouldStop(Dir) then
              Break;

            if ExactMatch then
              MaskOK := SameText(NameStr, Maske)
            else
              MaskOK := MatchesMask(NameStr, Maske);

            if MaskOK then
              Break;
          end;

          if StopSuche then
            Break;

          if not MaskOK then
            Continue;

          if CheckText then
          begin
            if StopSuche then
              Break;

            ScanResult :=
              ScanFile(
                FullPath,
                SearchText,
                False
              );

            if ScanResult = -2 then
            begin
              StopSuche := True;
              PublishResultsOnStop;
              Exit;
            end;

            if ScanResult < 0 then
              Continue;

            if StopSuche then
              Break;
          end;

          if not StopSuche then
            AddFileResult(FullPath);
        end;

      until StopSuche or
            not FindNextFileW(h, fd);

    finally
      CloseHandle(h);
    end;

    // ===================================================
    // UNTERVERZEICHNISSE
    // ===================================================
    if WithSubDirs and
       not StopSuche then
    begin
      SubDirs := TStringList.Create;
      try
        SubDirs.CaseSensitive := False;
        SubDirs.Sorted := True;

        h := FindFirstExW(Dir + '*.*', fd);

        if h <> INVALID_HANDLE_VALUE then
        try
          repeat
            if SearchShouldStop(Dir) then
              Break;

            NameStr := fd.cFileName;

            if ((fd.dwFileAttributes and
                 FILE_ATTRIBUTE_DIRECTORY) <> 0) and
               (NameStr <> '.') and
               (NameStr <> '..') then
            begin
              // Nur HIDDEN + SYSTEM gemeinsam wird bei cbUnchecked
              // vom rekursiven Durchsuchen ausgeschlossen.
              HiddenAndSystem :=
                ((fd.dwFileAttributes and FILE_ATTRIBUTE_HIDDEN) <> 0) and
                ((fd.dwFileAttributes and FILE_ATTRIBUTE_SYSTEM) <> 0);

              if (Suche_Form.HiddenCheckbox.State <> cbUnchecked) or
                 not HiddenAndSystem then
              begin
                SubDirs.Add(NameStr);
              end;
            end;

          until StopSuche or
                not FindNextFileW(h, fd);

        finally
          CloseHandle(h);
        end;

        for I := 0 to SubDirs.Count - 1 do
        begin
          if SearchShouldStop(Dir) then
            Break;

          ScanDir(
            IncludeTrailingPathDelimiter(
              Dir + SubDirs[I]
            )
          );

          if StopSuche then
            Break;
        end;

      finally
        SubDirs.Free;
      end;
    end;

    UpdateSearchStatus(Dir);
  end;

var
  RootDirectory: string;
begin
  Zaehler := 0;

  FirstResultsShown := 0;
  ResultsPublishedOnStop := False;
  LastStatusUpdate := 0;
  LastMessagePump := 0;
  MaskArray := SplitString(Mask, '|');

  DirectoryResults := nil;
  FileResults := nil;

  try
    DirectoryResults := TStringList.Create;
    FileResults := TStringList.Create;
    FileResults.CaseSensitive := False;
    FileResults.Sorted := True;
    FileResults.Duplicates := dupIgnore;

    DirectoryResults.CaseSensitive := False;
    DirectoryResults.Duplicates := dupIgnore;

    if ClearList then
      List.Clear;

    if Directory = '\' then
      Exit;

    RootDirectory :=
      IncludeTrailingPathDelimiter(Directory);

    ScanDir(RootDirectory);

    PublishResults;

  finally
    DirectoryResults.Free;
    FileResults.Free;
  end;
end;

// ============================================================================
// AGE
// ============================================================================
procedure GetFilesInDirectory_Age(Directory: string; const Mask: string;
  List: TStrings; MinMaxFileSize: Int64; WithSubDirs, ClearList: Boolean);
var
  DirectoryResults: TStringList;
  FileResults: TStringList;

  FirstResultsShown: Integer;
  ResultsPublishedOnStop: Boolean;

  LastStatusUpdate: UInt64;
  LastMessagePump: UInt64;
  MaskArray: TStringDynArray;

  procedure PublishResults;
  var
    I: Integer;
    TotalCount: Integer;
    EstimatedBytes: NativeInt;
  begin
    TotalCount := DirectoryResults.Count + FileResults.Count;
    EstimatedBytes := 0;

    // Grobe Schätzung des benötigten Textspeichers für die ListBox.
    // Die Suchlogik und die Reihenfolge der Ergebnisse bleiben unverändert.
    for I := 0 to DirectoryResults.Count - 1 do
      Inc(EstimatedBytes, NativeInt(Length(DirectoryResults[I])) * SizeOf(Char));

    for I := 0 to FileResults.Count - 1 do
      Inc(EstimatedBytes, NativeInt(Length(FileResults[I])) * SizeOf(Char));

    List.BeginUpdate;
    try
      List.Clear;

      // Windows vorab über die ungefähre Anzahl und Speichergröße informieren.
      // List ist TStrings; deshalb wird die Windows-Nachricht direkt an die ListBox gesendet.
      if (TotalCount > 0) and Assigned(Suche_Form) and Assigned(Suche_Form.ListBox1) then
        Suche_Form.ListBox1.Perform(LB_INITSTORAGE, TotalCount, EstimatedBytes);

      for I := 0 to DirectoryResults.Count - 1 do
        List.Add(DirectoryResults[I]);

      for I := 0 to FileResults.Count - 1 do
        List.Add(FileResults[I]);
    finally
      List.EndUpdate;
    end;
  end;

  procedure PublishResultsOnStop;
  begin
    if ResultsPublishedOnStop then
      Exit;

    ResultsPublishedOnStop := True;
    PublishResults;
  end;

  procedure UpdateSearchStatus(const CurrentDirectory: string);
  var
    NowTick: UInt64;
  begin
    NowTick := GetTickCount64;

    if (LastStatusUpdate = 0) or
       (NowTick - LastStatusUpdate >= 100) then
    begin
      LastStatusUpdate := NowTick;
      Anzeige := CurrentDirectory;
      Suche_Form.Timer1.Enabled := True;
      if not ResultsPublishedOnStop then
        Suche_Form.PublishLiveSearchResults;
    end;
  end;

  function SearchShouldStop(const CurrentDirectory: string): Boolean;
  var
    NowTick: UInt64;
  begin
    UpdateSearchStatus(CurrentDirectory);

    // Nachrichten regelmäßig, aber nicht pro Dateisystemeintrag verarbeiten.
    // Abbrechen bleibt auch bei großen Ergebnislisten ansprechbar.
    NowTick := GetTickCount64;
    if (LastMessagePump = 0) or (NowTick - LastMessagePump >= 50) then
    begin
      LastMessagePump := NowTick;
      Application.ProcessMessages;
    end;

    Result := StopSuche;

    if Result then
      PublishResultsOnStop;
  end;

  function FormatSearchResult(const FullPath: string;
    IsDirectory: Boolean): string;
  begin
    if IsDirectory then
      Result := '[' + FullPath + ']'
    else
      Result := FullPath;
  end;

  procedure ShowSearchResult(const S: string);
  begin
    if FirstResultsShown >= 100 then
      Exit;

    Inc(FirstResultsShown);

    List.Add(S);

    if Assigned(Suche_Form) and Assigned(Suche_Form.ListBox1) then
      if Suche_Form.PublishLiveSearchResults then
      begin
        LastMessagePump := GetTickCount64;
        Application.ProcessMessages;
      end;

    if StopSuche then
      PublishResultsOnStop;
  end;

  procedure AddDirectoryResult(const FullPath: string);
  var
    S: string;
  begin
    if StopSuche then
      Exit;

    S := FormatSearchResult(FullPath, True);

    DirectoryResults.Add(S);

    ShowSearchResult(S);

    Inc(Zaehler);
  end;

  procedure AddFileResult(const FullPath: string);
  var
    S: string;
  begin
    if StopSuche then
      Exit;

    S := FormatSearchResult(FullPath, False);

    FileResults.Add(S);

    ShowSearchResult(S);
  end;

  procedure ScanDir(const CurrentDirectory: string);
  var
    SR: TSearchRec;

    Maske: string;

    FilesFoldersIdx: Integer;

    UseAge: Boolean;
    UseText: Boolean;
    UseSize: Boolean;

    TextSearch: string;
    FileSizeMode: Integer;

    AgeDateTime: TDateTime;
    AgeDateOnly: TDate;

    r1: Integer;

    MaskOK: Boolean;
    SizeOK: Boolean;

    FullPath: string;

    SubDirs: TStringList;
    I: Integer;

    ScanResult: Longint;

    HiddenAndSystem: Boolean;
const
  faHidden: Byte = 2;
  begin
    if SearchShouldStop(CurrentDirectory) then
      Exit;

    FilesFoldersIdx :=
      Suche_Form.FilesFoldersCB.ItemIndex;

    UseAge :=
      Suche_Form.AlterCB.Checked;

    UseText :=
      Suche_Form.TextCB.Text <> '';

    UseSize :=
      Suche_Form.DateiCheckBox.Checked;

    TextSearch :=
      Suche_Form.TextCB.Text;

    FileSizeMode :=
      Suche_Form.FileSizeCombo.ItemIndex;

    AgeDateTime :=
      Suche_Form.DTP.DateTime;

    AgeDateOnly :=
      Suche_Form.DTP.Date;

    // ===================================================
    // AKTUELLES VERZEICHNIS
    // ===================================================
    for Maske in MaskArray do
    begin
      if SearchShouldStop(CurrentDirectory) then
        Exit;

      // Immer mit faAnyFile suchen.
      // Die HIDDEN+SYSTEM-Entscheidung erfolgt anschließend
      // ausdrücklich über HiddenCheckbox.State.
      if FindFirst(
        CurrentDirectory + Maske,
        faAnyFile,
        SR
      ) = 0 then
      try
        repeat
          if SearchShouldStop(CurrentDirectory) then
            Break;

          if (SR.Name = '.') or
             (SR.Name = '..') then
            Continue;

          Inc(SuchZaehler);

          FullPath :=
            CurrentDirectory +
            SR.FindData.cFileName;

          // --------------------------------------------------------------
          // HIDDEN + SYSTEM
          //
          // cbUnchecked -> nur H+S ausblenden
          // cbChecked    -> alles anzeigen
          // cbGrayed    -> alles anzeigen
          // --------------------------------------------------------------
          HiddenAndSystem :=
            ((SR.Attr and faHidden) <> 0) and
            ((SR.Attr and faSysFile) <> 0);

          if (Suche_Form.HiddenCheckbox.State = cbUnchecked) and
             HiddenAndSystem then
          begin
            Continue;
          end;

          // =================================================
          // VERZEICHNIS
          // =================================================
          if ((SR.Attr and faDirectory) <> 0) then
          begin
            if (FilesFoldersIdx = 0) or
               (FilesFoldersIdx = 2) then
            begin
              if UseAge then
              begin
                r1 :=
                  CompareDate(
                    SR.TimeStamp,
                    AgeDateOnly
                  );

                if (r1 = 0) or
                   (r1 = 1) then
                begin
                if ExactMatch then
                  MaskOK := SameText(
                  String(SR.FindData.cFileName),
                  Maske
                  )
               else
                 MaskOK := MatchesMask(
                 String(SR.FindData.cFileName),
                 Maske
                 );
                  if MaskOK and
                     not StopSuche then
                  begin
                    AddDirectoryResult(FullPath);
                  end;
                end;
              end;
            end;
          end

          // =================================================
          // DATEI
          // =================================================
          else if (FilesFoldersIdx = 0) or
                  (FilesFoldersIdx = 1) then
          begin
            if UseAge then
            begin
              r1 :=
                CompareDateTime(
                  SR.TimeStamp,
                  AgeDateTime
                );

              if (r1 <> 0) and
                 (r1 <> 1) then
                Continue;
            end;

            if SearchShouldStop(CurrentDirectory) then
              Break;

            if UseSize then
            begin
              case FileSizeMode of
                0:
                  SizeOK :=
                    SR.Size = MinMaxFileSize;

                1:
                  SizeOK :=
                    SR.Size > MinMaxFileSize;

                2:
                  SizeOK :=
                    SR.Size < MinMaxFileSize;
              else
                SizeOK := True;
              end;

              if not SizeOK then
                Continue;
            end;

            if SearchShouldStop(CurrentDirectory) then
              Break;

            if ExactMatch then
               MaskOK := SameText(
               String(SR.FindData.cFileName),
               Maske
               )
            else
              MaskOK := MatchesMask(

               String(SR.FindData.cFileName),
               Maske
             );

            if not MaskOK then
              Continue;

            if UseText then
            begin
              if StopSuche then
                Break;

              ScanResult :=
                ScanFile(
                  FullPath,
                  TextSearch,
                  False
                );

              if ScanResult = -2 then
              begin
                StopSuche := True;
                PublishResultsOnStop;
                Exit;
              end;

              if ScanResult < 0 then
                Continue;

              if StopSuche then
                Break;
            end;

            if not StopSuche then
              AddFileResult(FullPath);
          end;

        until StopSuche or
              (FindNext(SR) <> 0);

      finally
        FindClose(SR);
      end;
    end;

    // ===================================================
    // UNTERVERZEICHNISSE
    // ===================================================
    if WithSubDirs and
       not StopSuche then
    begin
      SubDirs := TStringList.Create;
      try
        SubDirs.CaseSensitive := False;
        SubDirs.Sorted := True;

        if FindFirst(
          CurrentDirectory + '*.*',
          faAnyFile,
          SR
        ) = 0 then
        try
          repeat
            if SearchShouldStop(CurrentDirectory) then
              Break;

            if ((SR.Attr and faDirectory) = faDirectory) and
               (SR.Name <> '.') and
               (SR.Name <> '..') then
            begin
              // ----------------------------------------------------------
              // Auch hier nur HIDDEN + SYSTEM gemeinsam ausschließen.
              //
              // cbUnchecked -> H+S-Verzeichnis nicht durchsuchen
              // cbChecked    -> durchsuchen
              // cbGrayed    -> durchsuchen
              // ----------------------------------------------------------
              HiddenAndSystem :=
                ((SR.Attr and faHidden) <> 0) and
                ((SR.Attr and faSysFile) <> 0);

              if (Suche_Form.HiddenCheckbox.State <> cbUnchecked) or
                 not HiddenAndSystem then
              begin
                SubDirs.Add(SR.Name);
              end;
            end;

          until StopSuche or
                (FindNext(SR) <> 0);

        finally
          FindClose(SR);
        end;

        for I := 0 to SubDirs.Count - 1 do
        begin
          if SearchShouldStop(CurrentDirectory) then
            Break;

          ScanDir(
            IncludeTrailingPathDelimiter(
              CurrentDirectory + SubDirs[I]
            )
          );

          if StopSuche then
            Break;
        end;

      finally
        SubDirs.Free;
      end;
    end;

    UpdateSearchStatus(CurrentDirectory);
  end;

var
  RootDirectory: string;
begin
  Zaehler := 0;

  FirstResultsShown := 0;
  ResultsPublishedOnStop := False;
  LastStatusUpdate := 0;
  LastMessagePump := 0;
  MaskArray := SplitString(Mask, '|');

  DirectoryResults := nil;
  FileResults := nil;

  try
    DirectoryResults := TStringList.Create;
    FileResults := TStringList.Create;
    FileResults.CaseSensitive := False;
    FileResults.Sorted := True;
    FileResults.Duplicates := dupIgnore;

    DirectoryResults.CaseSensitive := False;
    DirectoryResults.Duplicates := dupIgnore;

    if ClearList then
      List.Clear;

    if Directory = '\' then
      Exit;

    RootDirectory :=
      IncludeTrailingPathDelimiter(
        Directory
      );

    ScanDir(RootDirectory);

    PublishResults;

  finally
    DirectoryResults.Free;
    FileResults.Free;
  end;
end;

// Start der Suche durch Klick auf den Suche-Button1
// ZIP-Pfad in physisches Archiv und internen Suchbereich zerlegen.
function SearchZipPath(const P: string; out Archive, Prefix: string): Boolean;
var N: string; I: Integer;
begin
  N := ExcludeTrailingPathDelimiter(StringReplace(Trim(P), '/', '\', [rfReplaceAll]));
  Archive := ''; Prefix := '';
  Result := False;
  if SameText(ExtractFileExt(N), '.zip') and FileExists(N) then
  begin Archive := N; Exit(True); end;
  for I := 1 to Length(N)-4 do
    if SameText(Copy(N,I,5), '.zip\') and FileExists(Copy(N,1,I+3)) then
    begin
      Archive := Copy(N,1,I+3);
      Prefix := IncludeTrailingBackslash(Copy(N,I+5,MaxInt));
      Exit(True);
    end;
end;

procedure SearchZipEntries(const Archive, Prefix, Mask: string; MinSize: Int64;
  Form: TSuche_Form; Results: TStrings);
var
  Z: TZipFile; Names: TArray<string>; H: TZipHeader;
  Dirs, SeenFiles: TDictionary<string, Byte>;
  DirResults, FileResults: TStringList;
  I: Integer; N, D, TempRoot, TempFile: string; G: TGUID;
  Stamp: TDateTime; IsDir: Boolean; LastPump: UInt64;
  Patterns: TStringDynArray;

  function MatchesEntry(const Entry: string; Folder: Boolean; Size: Int64;
    Modified: TDateTime): Boolean;
  var Rel, Base, Pattern: string; Match: Boolean;
  begin
    Result := False;
    if not StartsText(Prefix, Entry) then Exit;
    Rel := Copy(Entry, Length(Prefix)+1, MaxInt);
    if Rel = '' then Exit;
    if not Form.DirCheckbox.Checked and (Pos('\', Rel)>0) then Exit;
    if Folder and (Form.FilesFoldersCB.ItemIndex=1) then Exit;
    if not Folder and (Form.FilesFoldersCB.ItemIndex=2) then Exit;
    if Form.DatumCheckBox.Checked then
      if (Modified=0) or (Modified<Form.SearchMinDate.DateTime) or
         (Modified>Form.SearchMaxDate.DateTime) then Exit;
    if Form.AlterCB.Checked then
      if (Modified=0) or (Modified<Form.DTP.DateTime) then Exit;
    if not Folder and Form.DateiCheckBox.Checked then
      case Form.FileSizeCombo.ItemIndex of
        0: if Size<>MinSize then Exit;
        1: if Size<=MinSize then Exit;
        2: if Size>=MinSize then Exit;
      end;
    Base := ExtractFileName(Entry);
    Match := False;
    for Pattern in Patterns do
      if (ExactMatch and SameText(Base,Pattern)) or
         (not ExactMatch and MatchesMask(Base,Pattern)) then
      begin Match := True; Break; end;
    if not Match then Exit;
    if Folder and (Form.TextCB.Text<>'') and
       not ContainsText(Base,Form.TextCB.Text) then Exit;
    Result := True;
  end;

  procedure AddDir(const Entry: string; Modified: TDateTime);
  begin
    if Entry='' then Exit;
    if Dirs.ContainsKey(Entry) then Exit;
    Dirs.Add(Entry,0);
    if MatchesEntry(Entry,True,0,Modified) then
      DirResults.Add('['+Archive+'\'+Entry+']');
  end;

  function SafeEntry(const Entry: string): Boolean;
  var Part: string; C: Char;
  begin
    Result := False;
    if (Entry='') or (Entry[1]='\') then Exit;
    for C in Entry do
      if (Ord(C)<32) or CharInSet(C,[':', '<','>','"','|','*','?']) then Exit;
    for Part in Entry.Split(['\']) do
      if (Part='') or (Part='.') or (Part='..') then Exit;
    Result := True;
  end;

  function TextMatches(Index: Integer; const Entry: string): Boolean;
  var Scan: Longint; Data: TBytes; Ext: string;
  begin
    Result := True;
    if Form.TextCB.Text='' then Exit;
    // Nur den einzelnen Treffer entpacken; keinen Archivpfad als Ziel verwenden.
    Result := False;
    Ext := ExtractFileExt(Entry);
    TempFile := TPath.Combine(TempRoot,'entry'+Ext);
    try
      Z.Read(Index, Data);
      TFile.WriteAllBytes(TempFile,Data);
      SetLength(Data,0);
      Scan := ScanFile(TempFile,Form.TextCB.Text,False);
      if Scan=-2 then StopSuche := True;
      Result := Scan>=0;
    finally
      if FileExists(TempFile) then System.SysUtils.DeleteFile(TempFile);
    end;
  end;

begin
  Z := nil; Dirs := nil; SeenFiles := nil;
  DirResults := nil; FileResults := nil;
  TempRoot := '';
  try
    Z := TZipFile.Create;
    Dirs := TDictionary<string,Byte>.Create;
    SeenFiles := TDictionary<string,Byte>.Create;
    DirResults := TStringList.Create;
    FileResults := TStringList.Create;
    Patterns := SplitString(Mask,'|');
    if Form.TextCB.Text<>'' then
    begin
      CreateGUID(G);
      TempRoot := TPath.Combine(TPath.GetTempPath,'FreePDF64-Search-'+GUIDToString(G));
      if not ForceDirectories(TempRoot) then RaiseLastOSError;
    end;
    Z.Open(Archive,zmRead);
    Names := Z.FileNames;
    LastPump := 0;
    for I := 0 to High(Names) do
    begin
      if StopSuche then Break;
      if (LastPump=0) or (GetTickCount64-LastPump>=50) then
      begin
        LastPump := GetTickCount64;
        Anzeige := Archive+'\'+Prefix;
        Form.Timer1.Enabled := True;
        Application.ProcessMessages;
        if StopSuche then Break;
      end;
      N := StringReplace(Names[I], '/', '\', [rfReplaceAll]);
      IsDir := (N<>'') and (N[Length(N)]='\');
      N := ExcludeTrailingPathDelimiter(N);
      if not SafeEntry(N) then Continue;
      H := Z.FileInfo[I];
      Stamp := 0;
      if H.ModifiedDateTime<>0 then
        try Stamp := FileDateToDateTime(Integer(H.ModifiedDateTime)); except Stamp := 0; end;
      Inc(SuchZaehler);
      if IsDir then AddDir(N,Stamp)
      else if not SeenFiles.ContainsKey(N) then
      begin
        SeenFiles.Add(N,0);
        if MatchesEntry(N,False,Int64(H.UncompressedSize64),Stamp) then
          if TextMatches(I,N) and not StopSuche then FileResults.Add(Archive+'\'+N);
      end;
    end;
    // Implizite Verzeichnisse ohne eigenen ZIP-Eintrag ergänzen.
    if not StopSuche then
      for I := 0 to High(Names) do
      begin
        if (I mod 256)=0 then Application.ProcessMessages;
        if StopSuche then Break;
        N := ExcludeTrailingPathDelimiter(StringReplace(Names[I], '/', '\', [rfReplaceAll]));
        if not SafeEntry(N) then Continue;
        D := ExtractFileDir(N);
        while D<>'' do
        begin
          AddDir(D,0);
          D := ExtractFileDir(D);
        end;
      end;
    Results.AddStrings(DirResults);
    Results.AddStrings(FileResults);
    Zaehler := DirResults.Count;
  finally
    Z.Free; Dirs.Free; SeenFiles.Free; DirResults.Free; FileResults.Free;
    if TempRoot<>'' then
      try TDirectory.Delete(TempRoot,True); except end;
    Form.Timer1.Enabled := True;
  end;
end;

procedure TSuche_Form.StartSearchButtonClick(Sender: TObject);
var
  Path, Mask, ZipArchive, ZipPrefix: String;
  IsZip, UseWaitWindow: Boolean;
  MinMaxFileSize: Int64;
  i: Integer;
begin
  // =========================================================
  // GESAMTE SUCHZEIT MESSEN
  //
  // Start: direkt beim Klick auf den Start-Button
  // Ende: wird später im Timer1Timer behandelt
  // =========================================================
  SearchStopwatch := TStopwatch.StartNew;
  FLastLiveResultsUpdate := 0;

  // Horizontaler Scrollbalken wird entfernt...
  flbHorzScrollWidth := 0;
  FHorzExtentPending := False;
  Listbox1.Perform(LB_SETHORIZONTALEXTENT, 0, 0);
  MinMaxFileSize := 0;

  IsZip := SearchZipPath(SearchField.Text, ZipArchive, ZipPrefix);
  if not IsZip and not System.SysUtils.DirectoryExists(SearchField.Text) then
  begin
    MessageDlgCenter(
      'Suchpfad nicht gefunden!' + #13 + SearchField.Text,
      mtwarning,
      [mbOk]
    );

    if Einstellungen_Form.SystemklangCB.Checked then
      PlaySoundFile(
        ExtractFilePath(Application.ExeName) + 'sounds\alert.wav'
      );

    // Suche wurde wegen ungültigem Pfad nicht gestartet.
    // Stopwatch stoppen, damit keine laufende Zeit bestehen bleibt.
    SearchStopwatch.Stop;

    Exit;
  end;

  // Auch nach einer DPI-bedingten Handle-Neuerzeugung wieder puffern.
  EnableResultBufferedPainting;

  // Aufhebung der Größenbeschränkung
  Suche_Form.Constraints.MinHeight := Suche_Form.Height - Suchpanel.Height + PanelBottom.Height + StatusBar1.Height;

  Suche_Form.Constraints.MaxHeight := 0;

  PanelBottom.Visible    := True;
  StatusBar1.Visible     := True;
  SucheEdit.Visible      := False;
  SuchergebnisCB.Checked := False;
  AnzeigenPanel.Visible  := False;

  // PanelBottom mit den Buttons soll immer über der StatusBar erscheinen
  StatusBar1.Top := PanelBottom.Top + PanelBottom.Height + 1;

  StatusBar1.Panels[0].Text := '...';
  StatusBar1.Panels[1].Text := 'Markiert: ';

  StatusBar1.Canvas.Font := StatusBar1.Font;

  StatusBar1.Panels[0].Width := ListBox1.Width - (Canvas.TextWidth(StatusBar1.Panels[1].Text) + 36);

  Zaehler := 0;
  SuchZaehler := 0;
  FZipResults := IsZip;
  FSearchResults.Clear;
  FSearchResultsLower.Clear;
  ResetResultSearchCache;
  ListBox1.Count := 0;
  FreePDF64_Form.Memo1.Clear;
  StatusBar1.Panels[1].Text := '';

  FileField.Text   := Trim(FileField.Text);
  SearchField.Text := Trim(SearchField.Text);

  // Erst nach dem vollständigen Startlayout wieder Nachrichten verarbeiten.
  Mask := Trim(FileField.Text);
  ExactMatch := False;

  if (Mask <> '') and (Mask[Length(Mask)] = '.') then
  begin
    Delete(Mask, Length(Mask), 1);
    ExactMatch := True;
  end else
  begin
    if (Pos('*', Mask) = 0) and
       (Pos('?', Mask) = 0) and
       (Pos('|', Mask) = 0) then
      Mask := '*' + Mask + '*';
  end;

  Path := IncludeTrailingBackslash(SearchField.Text);

  StopSuche := False;
  StartSearchButton.Enabled := False;

  // Der Stop-Button bekommt den Fokus nach Start der Suche
  StopSearchButton.SetFocus;

  if (SFHResize < SFHStart) and
     (Suche_Form.Height = Suche_Form.Height - Suchpanel.Height) then
  begin
    Suche_Form.Height := SFHStart;
    SFHResize := SFHStart;
  end
  else
  begin
    if SFHResize < SFHStart then
      Suche_Form.Height := SFHResize
    else
    if SFHResize > SFHStart then
    begin
      Suche_Form.Height := SFHResize;
      SFHStart := SFHResize;
    end
    else
    if SFHStart > SFHResize then
      Suche_Form.Height := SFHStart
    else
    if SFHResize < Suche_Form.Height then
    begin
      Suche_Form.Height := SFHResize;
      SFHStart := SFHResize;
    end;
  end;

  // Reset time, so that all files of the current day can be found
  SearchMinDate.Time := Time;
  SearchMaxDate.Time := StrToTime('23:59:59');

  // =========================================================
  // SUCHE NACH GRÖSSE
  // =========================================================
  if Length(FileSize.Text) > 0 then
  begin
    if SizeAuswahl.ItemIndex = 0 then // Byte
    begin
      try
        MinMaxFileSize := StrToInt(FileSize.Text);
      except
        on EConvertError do
          MinMaxFileSize := 0;
      end;
    end;

    if SizeAuswahl.ItemIndex = 1 then // KB
    begin
      try
        MinMaxFileSize := StrToInt(FileSize.Text) * 1024;
      except
        on EConvertError do
          MinMaxFileSize := 0;
      end;
    end;

    if SizeAuswahl.ItemIndex = 2 then // MB
    begin
      try
        MinMaxFileSize := StrToInt(FileSize.Text) * (1024 * 1024);
      except
        on EConvertError do
          MinMaxFileSize := 0;
      end;
    end;

    if SizeAuswahl.ItemIndex = 3 then // GB
    begin
      try
        MinMaxFileSize :=
          StrToInt64(FileSize.Text) * (1024 * 1024 * 1024);
      except
        on EConvertError do
          MinMaxFileSize := 0;
      end;
    end;
  end;

  // =========================================================
  // SUCHFELDER-EINTRÄGE HINZUFÜGEN
  // =========================================================
  MerkeSuchverlauf(SearchField);
  MerkeSuchverlauf(FileField);
  MerkeSuchverlauf(TextCB);

  // =========================================================
  // SUCHE STARTEN
  // =========================================================
  if Path <> '' then
  begin
    // Die eigentliche Dateisuche läuft zunächst ohne Wartehinweis.
    // Der Hinweis wird erst nach Abschluss der Dateisuche bei der
    // Aufbereitung und Anzeige des Suchergebnisses eingeblendet.

    if Mask = '' then
      Mask := '*.*';

    if Mask = '*.*' then
      Mask := '*';

    Zaehler := 0;
    // Das vollständige Startlayout samt Abbrechen-Schaltfläche zeichnen,
    // bevor die erste (gegebenenfalls langsamere) Dateisystemabfrage beginnt.
    Application.ProcessMessages;
    try
      // -------------------------------------------------------
      // Suche nach Alter
      // -------------------------------------------------------
      if AlterCB.Checked then
      begin
        DTP.Date := Date;
        DTP.Time := Time;

        if AgeAuswahl.ItemIndex = 0 then // Stunden
          DTP.DateTime := IncHour(
            DTP.DateTime,
            -AgeSizeEdit.Value
          );

        if AgeAuswahl.ItemIndex = 1 then // Tage
          DTP.DateTime := IncDay(
            DTP.Date,
            -AgeSizeEdit.Value
          );

        if AgeAuswahl.ItemIndex = 2 then // Wochen
          DTP.DateTime := IncWeek(
            DTP.Date,
            -AgeSizeEdit.Value
          );

        if AgeAuswahl.ItemIndex = 3 then // Monate
          DTP.DateTime := IncMonth(
            DTP.DateTime,
            -AgeSizeEdit.Value
          );

        if AgeAuswahl.ItemIndex = 4 then // Jahre
          DTP.DateTime := IncYear(
            DTP.DateTime,
            -AgeSizeEdit.Value
          );

        if IsZip then
        begin
          try
            SearchZipEntries(ZipArchive, ZipPrefix, Mask, MinMaxFileSize, Self, FSearchResults);
          except
            on E: Exception do MessageDlgCenter('ZIP-Suchfehler: ' + E.Message, mtError, [mbOk]);
          end;
        end
        else
        GetFilesInDirectory_Age(
          Path,
          Mask,
          FSearchResults,
          MinMaxFileSize,
          DirCheckbox.Checked,
          True
        );
      end

      // -------------------------------------------------------
      // Suche nach Datum und/oder Größe
      // -------------------------------------------------------
      else
      if DatumCheckBox.Checked or DateiCheckBox.Checked then
      begin
        if IsZip then
        begin
          try
            SearchZipEntries(ZipArchive, ZipPrefix, Mask, MinMaxFileSize, Self, FSearchResults);
          except
            on E: Exception do MessageDlgCenter('ZIP-Suchfehler: ' + E.Message, mtError, [mbOk]);
          end;
        end
        else
        GetFilesInDirectory_DateSize(
          Path,
          Mask,
          FSearchResults,
          MinMaxFileSize,
          DirCheckbox.Checked,
          True
        );
      end

      // -------------------------------------------------------
      // Normale Suche
      // -------------------------------------------------------
      else
      begin
        if IsZip then
        begin
          try
            SearchZipEntries(ZipArchive, ZipPrefix, Mask, MinMaxFileSize, Self, FSearchResults);
          except
            on E: Exception do MessageDlgCenter('ZIP-Suchfehler: ' + E.Message, mtError, [mbOk]);
          end;
        end
        else
        GetFilesInDirectory(
          Path,
          Mask,
          FSearchResults,
          DirCheckbox.Checked,
          True
        );
      end;

    finally
      // -------------------------------------------------------
      // Dateisuche beendet
      // -------------------------------------------------------
      // Erst jetzt darf der Hinweis erscheinen. Die eigentliche
      // Dateisuche ist bereits abgeschlossen; der Hinweis gilt nur
      // noch für die Aufbereitung und Anzeige des Ergebnisses.
      // Bei kleinen Listen ist die Aufbereitung praktisch sofort beendet.
      // Kein kurz aufblitzendes Wartefenster für diese Suchen.
      UseWaitWindow := FSearchResults.Count >= 50000;
      if UseWaitWindow then ShowSearchWait;
      try
        // Die Kleinbuchstaben-Versionen werden einmalig erzeugt.
        // Dadurch muss SucheEditChange nicht bei jedem Tastendruck
        // für jeden Treffer erneut LowerCase() ausführen.
        RebuildSearchLowerCache;
        if ListBox1.Count <> FSearchResults.Count then
          ListBox1.Count := FSearchResults.Count;
        // Auch bei gleicher Anzahl kann sich die endgültige Reihenfolge
        // geändert haben. Nur invalidieren, nicht sofort wieder zeichnen.
        ListBox1.Invalidate;
        StartSearchButton.Enabled := True;
        StopSearchButton.Caption  := 'Abbrechen';
      finally
        if UseWaitWindow then HideSearchWait;
      end;
    end;
  end
  else
    Showmessage('Bitte geben Sie einen gültigen Suchpfad ein.');

  // =========================================================
  // SUCHENDE-SOUND
  // =========================================================
  if Einstellungen_Form.SystemklangCB.Checked then
    PlaySoundFile(
      ExtractFilePath(Application.ExeName) + 'sounds\standard.wav'
    );

  // =========================================================
  // ABGEBROCHEN
  // =========================================================
  if StopSuche then
    Suche_Form.StatusBar1.Panels[0].Text :=
      Suche_Form.StatusBar1.Panels[0].Text +
      ' - Suche abgebrochen';

  // =========================================================
  // KEINE ERGEBNISSE
  // =========================================================
  if ListBox1.Count = 0 then
  begin
    StatusBar1.Panels[0].Text := '';
    StatusBar1.Panels[1].Text := '';
  end;

  // =========================================================
  // ERGEBNISSE VORHANDEN
  // =========================================================
  if ListBox1.Count > 1 then
  begin
    SuchergebnisCB.Enabled  := True;
    SuchergebnisBtn.Enabled := True;

    StatusBar1.Panels[1].Text := 'Markiert: ' + IntToStr(ListBox1.SelCount);

    StatusBar1.Canvas.Font := StatusBar1.Font;

    StatusBar1.Panels[0].Width := ListBox1.Width - (Canvas.TextWidth(StatusBar1.Panels[1].Text) + 36);
  end
  else begin
    SuchergebnisCB.Enabled  := False;
    SuchergebnisBtn.Enabled := False;
  end;

  // =========================================================
  // FOKUS NACH ENDE DER SUCHE
  // =========================================================
  if Active and Visible and Enabled then
  begin
    if ListBox1.Count = 0 then
    begin
      if FileField.CanFocus then
        FileField.SetFocus;
    end else
    begin
      ListBox1.Selected[0] := True;

      if ListBox1.CanFocus then
        ListBox1.SetFocus;
    end;
  end;

  if ListBox1.SelCount > 0 then
  begin
    StatusBar1.Panels[1].Text := 'Markiert: ' + IntToStr(ListBox1.SelCount);
    StatusBar1.Panels[0].Width := ListBox1.Width - (Canvas.TextWidth(StatusBar1.Panels[1].Text) + 36);
  end;

  // Nicht mehr benötigte Speicherseiten aus dem Working Set entfernen.
  EmptyWorkingSet(GetCurrentProcess);
end;

procedure TSuche_Form.StopSearchButtonClick(Sender: TObject);
begin
  if StartSearchButton.Enabled then
  begin
    SucheEdit.Visible     := False;
    AnzeigenPanel.Visible := False;
    Close;
    Exit;
  end;

  // Abbruch anfordern. Die Suchroutine verarbeitet Windows-Nachrichten
  // weiter und beendet sich dadurch sauber, ohne dass die Anwendung
  // als "Keine Rückmeldung" erscheint.
  StopSuche := True;
  StopSearchButton.Caption := 'Warten...';
end;

procedure TSuche_Form.SearchFieldDropDown(Sender: TObject);
begin
  BereinigeSuchverlauf(SearchField);
end;

procedure TSuche_Form.FileFieldChange(Sender: TObject);
begin
  FLastPersistent := FileField.Text;
end;

procedure TSuche_Form.FileFieldCloseUp(Sender: TObject);
begin
  // Auswahl uebernehmen, ohne den Verlauf beim Oeffnen zu veraendern.
  MerkeSuchverlauf(FileField);
  FLastPersistent := FileField.Text;
end;

procedure TSuche_Form.FileFieldDropDown(Sender: TObject);
begin
  BereinigeSuchverlauf(FileField);
end;

procedure TSuche_Form.TextCBDropDown(Sender: TObject);
begin
  BereinigeSuchverlauf(TextCB);
end;

Procedure TSuche_Form.FilesFoldersCBChange(Sender: TObject);
begin
  if FilesFoldersCB.ItemIndex <> 1 then
  begin
    FileSizeCombo.Enabled := False;
    FileSize.Enabled      := False;
    SizeAuswahl.Enabled   := False;
    TextCB.Enabled        := False;
    TextCB.Text           := '';
    TextLb.Enabled        := False;
    PDFCB.Enabled         := False;
    PDFCB.Checked         := False;
  end else
  begin
    DateiCheckBox.Enabled := True;
    if not DatumCheckBox.Checked then
    begin
      TextCB.Enabled := True;
      TextCB.Text    := '';
      TextLb.Enabled := True;
      PDFCB.Enabled  := True;
    end;
  end;

  if FilesFoldersCB.ItemIndex = 0 then
    DateiCheckBox.Enabled := True;
end;

procedure TSuche_Form.FileSizeClick(Sender: TObject);
begin
  FileSize.SelectAll;
end;

procedure TSuche_Form.FileSizeEnter(Sender: TObject);
begin
  FileSize.SelectAll;
end;

procedure TSuche_Form.FileSizeKeyPress(Sender: TObject; var Key: Char);
begin
  if Key in [Chr(Ord('0')) .. Chr(Ord('9')), Chr(Ord(8)), Chr(Ord(115))] then
  begin
    //
  end
  else
    Key := #0;
end;

// Contextmenü des ausgewählten Items anzeigen
procedure TSuche_Form.ListBox1MouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  s: String;
begin
  if FZipResults then Exit;
  if ListBox1.SelCount = 0 then
    Exit;

  if Button = MBRight then
  begin
    s := FSearchResults[ListBox1.ItemIndex];
    // Prüfe, ob das erste Zeichen ein [ ist - und entfernen
    if Pos('[', s) <> 0 then
      Delete(s, 1, 1);
    // Prüfe, ob das letzte Zeichen ein ] ist - und entfernen
    if s[Length(s)] = ']' then
      Delete(s, Length(s), 1);

    ContextMenuForFile(Application.Handle, s, Mouse.CursorPos.X, Mouse.CursorPos.Y);
  end;

  // Abfrage auf Alt + linke Maustaste...
  AltLeftDown := (Button = mbLeft) and (ssAlt in Shift);
end;

// Gehe zum Verzeichnis des Eintrags in der Listbox, wenn PDF dann öffnen im Viewer
procedure TSuche_Form.ListBox1DblClick(Sender: TObject);
var
  i: Integer;
  s: String;
  ZipDir: Boolean;
begin
  // Keine Auswahl → Hinweis
  if (ListBox1.SelCount = 0) or (ListBox1.Count = 0) then
  begin
    MessageDlgCenter('Kein Eintrag gewählt!', mtInformation, [mbOk]);
    Exit;
  end;

  // ALT + Linksklick → Datei direkt öffnen
  if AltLeftDown and not FZipResults then
  begin
    s := FSearchResults[ListBox1.ItemIndex];

    if FileExists(s) then
    begin
      if SameText(ExtractFileExt(s), '.pdf') then
        OpenPDFPortable(s)
      else
        ShellExecute(Handle, 'open', PChar(s), nil, nil, SW_SHOWNORMAL);
    end;

    Exit;
  end;

  // Normale Suche
  // Markierten Eintrag holen
  s := '';

  for i := 0 to ListBox1.Count - 1 do
    if ListBox1.Selected[i] then
    begin
      s := FSearchResults[i];
      Break;
    end;

  if s = '' then
    Exit;

  ZipDir := FZipResults and (s[1]='[');
  // Klammern entfernen: [Pfad] → Pfad
  if (Length(s) > 0) and (s[1] = '[') then
    Delete(s, 1, 1);

  if (Length(s) > 0) and (s[Length(s)] = ']') then
    Delete(s, Length(s), 1);

  // Normale Suchtreffer über die zentrale Navigation öffnen.
  // ZIP-interne Treffer behalten ihren bisherigen Navigationsweg.
  if not FZipResults then
  begin
    if FreePDF64_Form.TrayIcon1.Visible then
      FreePDF64_Form.TrayIcon1Click(Sender);
    if (Sender = ListBox1) and FileExists(s) and
       SameText(ExtractFileExt(s), '.pdf') then
      Btn_8Click(Sender);
    Close;
    FreePDF64_Form.BringToFront;
    FreePDF64_Form.GoToSearchResult(s);
    Exit;
  end;

  Suche_ItemAnzeigen := True;
  FreePDF64_Form.BringToFront;

  // ============================================================
  // LINKS
  // ============================================================
  if Links then
  begin
    // ----------------------------------------------------------
    // Verzeichnis:
    // Direkt in das angeklickte Verzeichnis wechseln.
    // Dadurch nur EIN ChDir.
    // ----------------------------------------------------------
    if ZipDir or DirectoryExists(s) then
    begin
      FreePDF64_Form.LMDShellFolder1.ChDir(s);

      // Das Verzeichnis ist jetzt geöffnet.
      // Eine erneute Suche/Markierung des Ordners ist nicht
      // notwendig, da wir uns bereits darin befinden.
    end
    else
    begin
      // --------------------------------------------------------
      // Datei:
      // Übergeordnetes Verzeichnis öffnen und Datei markieren.
      // --------------------------------------------------------
      FreePDF64_Form.LMDShellFolder1.ChDir(ExtractFilePath(s));

      for i := 0 to FreePDF64_Form.LMDShellList1.Items.Count - 1 do
        if SameText(
          FreePDF64_Form.LMDShellList1.Items[i].Caption,
          ExtractFileName(s)
        ) then
        begin
          FreePDF64_Form.LMDShellList1.ItemFocused :=
            FreePDF64_Form.LMDShellList1.Items[i];

          FreePDF64_Form.LMDShellList1.Selected :=
            FreePDF64_Form.LMDShellList1.Items[i];

          FreePDF64_Form.LMDShellList1.SetFocus;

          FreePDF64_Form.LMDShellList1.Items[i].MakeVisible(False);

          Break;
        end;
    end;
  end

  // ============================================================
  // RECHTS
  // ============================================================
  else
  begin
    // ----------------------------------------------------------
    // Verzeichnis:
    // Direkt in das angeklickte Verzeichnis wechseln.
    // Dadurch nur EIN ChDir.
    // ----------------------------------------------------------
    if ZipDir or DirectoryExists(s) then
    begin
      FreePDF64_Form.LMDShellFolder2.ChDir(s);

      // Das Verzeichnis ist jetzt geöffnet.
    end
    else
    begin
      // --------------------------------------------------------
      // Datei:
      // Übergeordnetes Verzeichnis öffnen und Datei markieren.
      // --------------------------------------------------------
      FreePDF64_Form.LMDShellFolder2.ChDir(ExtractFilePath(s));

      for i := 0 to FreePDF64_Form.LMDShellList2.Items.Count - 1 do
        if SameText(
          FreePDF64_Form.LMDShellList2.Items[i].Caption,
          ExtractFileName(s)
        ) then
        begin
          FreePDF64_Form.LMDShellList2.ItemFocused :=
            FreePDF64_Form.LMDShellList2.Items[i];

          FreePDF64_Form.LMDShellList2.Selected :=
            FreePDF64_Form.LMDShellList2.Items[i];

          FreePDF64_Form.LMDShellList2.SetFocus;

          FreePDF64_Form.LMDShellList2.Items[i].MakeVisible(False);

          Break;
        end;
    end;
  end;

  // ============================================================
  // Autosize
  // ============================================================
  //
  // Wie im Original, aber nur die tatsächlich verwendete
  // LMDShellList wird angepasst.
  // ============================================================
  if Links then
    FreePDF64_Form.LMDShellList1.Column[0].AutoSize := True
  else
    FreePDF64_Form.LMDShellList2.Column[0].AutoSize := True;

  // Wenn im Tray → nach vorne holen
  if FreePDF64_Form.TrayIcon1.Visible then
    FreePDF64_Form.TrayIcon1Click(Sender);

  // PDF nur bei Doppelklick auf die ListBox öffnen
  if (Sender = ListBox1) and FileExists(s) and
     SameText(ExtractFileExt(s), '.pdf') then
    Btn_8Click(Sender);

  Close;
end;

procedure TSuche_Form.ListBox1Data(Control: TWinControl; Index: Integer;
  var Data: string);
begin
  if (Index >= 0) and (Index < FSearchResults.Count) then
    Data := FSearchResults[Index]
  else
    Data := '';
end;

function TSuche_Form.ListBox1DataFind(Control: TWinControl; FindString: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to FSearchResults.Count - 1 do
    if SameText(FSearchResults[I], FindString) then
      Exit(I);
end;

procedure TSuche_Form.DeleteSelectedResults;
var
  I: Integer;
begin
  for I := ListBox1.Count - 1 downto 0 do
    if ListBox1.Selected[I] then
      FSearchResults.Delete(I);

  RebuildSearchLowerCache;
  ResetResultSearchCache;
  ListBox1.Count := FSearchResults.Count;
  ListBox1.ClearSelection;
  ListBox1.Invalidate;
end;

procedure TSuche_Form.ListBox1DrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  S: string;
  Scale: Single;
  TextLeft: Integer;
  TextTop: Integer;
  TextPx: Integer;
  Len: Integer;
begin
  if not Assigned(FSearchResults) or (Index < 0) or
     (Index >= FSearchResults.Count) then
  begin
    ListBox1.Canvas.Brush.Color := clWindow;
    ListBox1.Canvas.FillRect(Rect);
    Exit;
  end;
  S := FSearchResults[Index];
  Scale := ListBox1.CurrentPPI / 96;

  with ListBox1.Canvas do
  begin
    // Hintergrund und Schriftfarbe
    if odSelected in State then
    begin
      // Blau wie die Textauswahl im FileField
      Brush.Color := $00D77800;
      Font.Color := clWhite;
    end
    else if odHotLight in State then
    begin
      Brush.Color := $00F5F5F5;
      Font.Color := clBlack;
    end
    else
    begin
      Brush.Color := clWindow;
      Font.Color := clWindowText;
    end;

    FillRect(Rect);

    // Tatsächliche Texthöhe der aktuellen Schrift
    TextPx := TextHeight('Hg');

    // Text exakt vertikal in der Zeile zentrieren
    TextTop := Rect.Top + ((Rect.Bottom - Rect.Top) - TextPx) div 2;

    // Linker Innenabstand
    TextLeft := Rect.Left + Round(8 * Scale);
    TextOut(TextLeft, TextTop, S);

    // Horizontale Scrollbreite
    Len := TextWidth(S) + Round(20 * Scale);

    if Len > flbHorzScrollWidth then
    begin
      flbHorzScrollWidth := Len;

      if not FHorzExtentPending and HandleAllocated and
         not (csDestroying in ComponentState) then
        FHorzExtentPending := PostMessage(Handle, WM_APP + 210, 0, 0);
    end;

    if FreePDF64_Form.Gitternetzlinien1.Checked then
    begin
      // Die horizontale Trennlinie zwischen den ListBox-Einträgen
      Pen.Color := $00DDDDDD;
      MoveTo(Rect.Left, Rect.Bottom - 1);
      LineTo(Rect.Right, Rect.Bottom - 1);
    end;
  end;
end;

procedure TSuche_Form.Lschen1Click(Sender: TObject);
begin
  Btn_4.Click;
end;

end.

