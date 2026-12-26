unit OfficeLauncher;

// StartBox fuer FreePDF64 - basierend auf StartBox / OfficeLauncher
// Autor des Originalprogramms: Michael Tesch, Bredstedt.

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.ShellAPI, System.Classes,
  System.SysUtils, System.IniFiles, System.Types, System.Generics.Collections,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  Vcl.ImgList, Vcl.Menus;

procedure ToggleStartBox(AOwner: TWinControl; AAnchor: TControl);
procedure AddToStartBox(AOwner: TWinControl; AAnchor: TControl; const Target: string);
procedure HideStartBox;
procedure LayoutStartBox;
function IsStartBoxControl(C: TControl): Boolean;
function StartBoxHasFocus: Boolean;
function HandleStartBoxMessage(var Msg: TMsg; var Handled: Boolean): Boolean;
procedure ReleaseStartBox;

implementation

uses
  Winapi.ActiveX, Winapi.ShlObj, System.Win.ComObj, System.Variants,
  System.Math, System.UITypes, Vcl.Graphics, Vcl.Dialogs;

const
  SettingsSection = 'StartBox';
  ItemsSection = 'StartBox_Items';
  SB_PROCESS_QUERY_LIMITED_INFORMATION = $1000;
  SB_ENTRY_HEIGHT = 28;  // 96-DPI-Basismasse
  SB_ENTRY_GAP = 3;
  SB_ICON_SIZE = 18;
  SB_ADD_HEIGHT = 22;
  SB_BAR_HEIGHT = 28;
  SB_ODS_NOFOCUSRECT = $0200; // Windows DRAWITEMSTRUCT.itemState

type
  // Echte VCL-Schaltflaeche (TBitBtn) mit Systemfarben statt Theme-Fuellung.
  TStartBoxFaceButton = class(TBitBtn)
  private
    procedure CNDrawItem(var Message: TWMDrawItem); message CN_DRAWITEM;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  end;

  TStartBoxPanel = class(TPanel)
  private
    FIni: TIniFile;
    FAnchor: TControl;
    FButtons: TList<TBitBtn>;
    FImages: TImageList;
    FScroll: TScrollBox;
    FBar: TPanel;
    FAdd: TBitBtn;
    FAddPopup: TPopupMenu;
    FDialogBusy: Boolean;
    FPopup: TPopupMenu;
    FGeneralPopup: TPopupMenu;
    FPopupButton: TBitBtn;
    FReady, FLayoutBusy: Boolean;
    FPreviousFocus: HWND;
    function Px(Value: Integer): Integer;
    function AddEntry(const ACaption, Target: string): TBitBtn;
    function AddTarget(const Target: string; Persist: Boolean = True): Boolean;
    procedure LoadEntries;
    procedure DetectOffice;
    procedure DetectOfficeClick(Sender: TObject);
    procedure SaveEntries;
    procedure ApplyMenuFont;
    function EntryHeight: Integer;
    function AddButtonHeight: Integer;
    function BarHeight: Integer;
    function PreferredContentWidth: Integer;
    procedure PositionDropDown;
    procedure LayoutButtons;
    procedure RefreshIcons;
    function IconIndex(const Target: string): Integer;
    procedure Resized(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure AddFileClick(Sender: TObject);
    procedure AddPathClick(Sender: TObject);
    procedure EntryClick(Sender: TObject);
    procedure EntryMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure EntryDragOver(Sender, Source: TObject; X, Y: Integer;
      State: TDragState; var Accept: Boolean);
    procedure EntryDragDrop(Sender, Source: TObject; X, Y: Integer);
    procedure PopupOpening(Sender: TObject);
    procedure EditEntry(Sender: TObject);
    function EditTargetDialog(var Target: string;
      const DialogTitle: string = 'Pfad/URL anpassen';
      const PromptText: string = 'Pfad / Internetadresse:'): Boolean;
    procedure Launch(const Target: string; AsAdmin: Boolean);
    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;
  protected
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Reveal(AAnchor: TControl);
    procedure Dismiss;
  end;

var
  StartBox: TStartBoxPanel;

// Nur die Darstellung aendern: Klick, Tastatur, Drag&Drop und Popup bleiben
// native TBitBtn-Funktionen. Farben folgen den Windows-Systemeinstellungen.
function SBBlend(Base, Accent: COLORREF; Amount: Integer): COLORREF;
begin
  Result := RGB(
    (Integer(GetRValue(Base)) * (100 - Amount) + Integer(GetRValue(Accent)) * Amount) div 100,
    (Integer(GetGValue(Base)) * (100 - Amount) + Integer(GetGValue(Accent)) * Amount) div 100,
    (Integer(GetBValue(Base)) * (100 - Amount) + Integer(GetBValue(Accent)) * Amount) div 100);
end;

procedure TStartBoxFaceButton.CNDrawItem(var Message: TWMDrawItem);
type
  TContrastInfo = record
    cbSize: UINT;
    dwFlags: DWORD;
    lpszDefaultScheme: PChar;
  end;
var
  DC: HDC;
  R, TextR, FocusR: TRect;
  C: TCanvas;
  State, Flags: Cardinal;
  SavedDC, Pad, IconY, Radius, PlusSize, PlusX, PlusY: Integer;
  Pressed, IsEnabled, Hot, HasFocus, HighContrastMode, IsAdd: Boolean;
  MousePos: TPoint;
  Contrast: TContrastInfo;
  BaseColor, AccentColor, FillColor, BorderColor, TextColor: COLORREF;
  FillBrush: HBRUSH;
  BorderPen, PlusPen: HPEN;
begin
  if Message.DrawItemStruct = nil then
  begin
    inherited;
    Exit;
  end;
  DC := Message.DrawItemStruct^.hDC;
  R := Message.DrawItemStruct^.rcItem;
  State := Message.DrawItemStruct^.itemState;
  Pressed := (State and ODS_SELECTED) <> 0;
  IsEnabled := Enabled and ((State and ODS_DISABLED) = 0);
  HasFocus := IsEnabled and ((State and ODS_FOCUS) <> 0);
  IsAdd := Images = nil;
  // Hit-Test beim Zeichnen: kein alter Hover-Zustand beim erneuten Oeffnen.
  Hot := False;
  if IsEnabled and GetCursorPos(MousePos) then
    Hot := WindowFromPoint(MousePos) = Handle;
  FillChar(Contrast, SizeOf(Contrast), 0);
  Contrast.cbSize := SizeOf(Contrast);
  HighContrastMode := SystemParametersInfo(SPI_GETHIGHCONTRAST,
    Contrast.cbSize, @Contrast, 0) and ((Contrast.dwFlags and 1) <> 0);

  BaseColor := GetSysColor(COLOR_BTNFACE);
  AccentColor := GetSysColor(COLOR_HIGHLIGHT);
  TextColor := GetSysColor(COLOR_BTNTEXT);
  FillColor := BaseColor;
  BorderColor := SBBlend(BaseColor, TextColor, 15);
  if IsAdd then
  begin
    FillColor := SBBlend(BaseColor, AccentColor, 9);
    BorderColor := SBBlend(BaseColor, AccentColor, 42);
  end;
  if Hot or Pressed or HasFocus then
  begin
    BorderColor := AccentColor;
    if Pressed then FillColor := SBBlend(BaseColor, AccentColor, 26)
    else if Hot then FillColor := SBBlend(BaseColor, AccentColor, 14);
  end;
  if HighContrastMode then
  begin
    FillColor := BaseColor;
    BorderColor := TextColor;
    if Hot or Pressed then
    begin
      FillColor := AccentColor;
      TextColor := GetSysColor(COLOR_HIGHLIGHTTEXT);
      BorderColor := TextColor;
    end;
  end;
  if not IsEnabled then TextColor := GetSysColor(COLOR_GRAYTEXT);

  SavedDC := SaveDC(DC);
  if SavedDC = 0 then
  begin
    inherited;
    Exit;
  end;
  FillBrush := 0;
  BorderPen := 0;
  PlusPen := 0;
  try
    FillRect(DC, R, GetSysColorBrush(COLOR_BTNFACE));
    FillBrush := CreateSolidBrush(FillColor);
    BorderPen := CreatePen(PS_SOLID, Max(1, MulDiv(1, CurrentPPI, 96)), BorderColor);
    SelectObject(DC, FillBrush);
    SelectObject(DC, BorderPen);
    Radius := Max(4, MulDiv(8, CurrentPPI, 96));
    RoundRect(DC, R.Left, R.Top, R.Right, R.Bottom, Radius, Radius);

    Pad := Max(4, MulDiv(7, CurrentPPI, 96));
    TextR := R;
    InflateRect(TextR, -Pad, -2);
    Flags := DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS or DT_NOPREFIX or DT_LEFT;
    if not IsAdd then
    begin
      if (ImageIndex >= 0) and (ImageIndex < Images.Count) then
      begin
        IconY := R.Top + (R.Bottom - R.Top - Images.Height) div 2;
        C := TCanvas.Create;
        try
          C.Handle := DC;
          Images.Draw(C, TextR.Left, IconY, ImageIndex, IsEnabled);
        finally
          C.Handle := 0;
          C.Free;
        end;
        Inc(TextR.Left, Images.Width + Pad);
      end;
    end
    else
    begin
      PlusSize := Max(3, MulDiv(4, CurrentPPI, 96));
      PlusX := TextR.Left + PlusSize;
      PlusY := R.Top + (R.Bottom - R.Top) div 2;
      if TextR.Right > PlusX + PlusSize then
      begin
        PlusPen := CreatePen(PS_SOLID, Max(1, MulDiv(1, CurrentPPI, 96)), TextColor);
        SelectObject(DC, PlusPen);
        MoveToEx(DC, PlusX - PlusSize, PlusY, nil);
        LineTo(DC, PlusX + PlusSize + 1, PlusY);
        MoveToEx(DC, PlusX, PlusY - PlusSize, nil);
        LineTo(DC, PlusX, PlusY + PlusSize + 1);
        Inc(TextR.Left, 2 * PlusSize + Pad);
      end;
    end;
    SelectObject(DC, Font.Handle);
    SetBkMode(DC, TRANSPARENT);
    SetTextColor(DC, TextColor);
    if TextR.Right > TextR.Left then
      DrawText(DC, PChar(Caption), Length(Caption), TextR, Flags);
    if HasFocus and ((State and SB_ODS_NOFOCUSRECT) = 0) then
    begin
      FocusR := R;
      InflateRect(FocusR, -Max(2, Pad div 2), -Max(2, Pad div 2));
      if not IsRectEmpty(FocusR) then DrawFocusRect(DC, FocusR);
    end;
  finally
    RestoreDC(DC, SavedDC);
    if PlusPen <> 0 then DeleteObject(PlusPen);
    if BorderPen <> 0 then DeleteObject(BorderPen);
    if FillBrush <> 0 then DeleteObject(FillBrush);
  end;
  Message.Result := 1;
end;

// Nur der betroffene Button wird neu gezeichnet, nicht das Dropdown.
procedure TStartBoxFaceButton.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TStartBoxFaceButton.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

function StartBoxIniPath: string;
begin
  Result := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
end;

function IsWeb(const S: string): Boolean;
begin
  Result := SameText(Copy(S, 1, 7), 'http://') or
    SameText(Copy(S, 1, 8), 'https://');
end;

function IsTarget(const S: string): Boolean;
begin
  Result := (S <> '') and (IsWeb(S) or FileExists(S) or DirectoryExists(S));
end;

function NormalizeTarget(const Target: string): string;
var Lines: TStringList; Line, URL: string;
begin
  Result := Trim(Target);
  if (Result = '') or IsWeb(Result) then Exit;
  Result := ExpandFileName(Result);
  if SameText(ExtractFileExt(Result), '.url') and FileExists(Result) then
  begin
    Lines := TStringList.Create;
    try
      Lines.LoadFromFile(Result);
      for Line in Lines do
        if SameText(Copy(Line, 1, 4), 'URL=') then
        begin
          URL := Trim(Copy(Line, 5, MaxInt));
          if IsWeb(URL) then Result := URL;
          Break;
        end;
    finally
      Lines.Free;
    end;
  end;
  // .lnk absichtlich beibehalten, damit Argumente und Arbeitsordner
  // der Windows-Verknuepfung erhalten bleiben.
end;

function TargetCaption(const S: string): string;
var P: Integer;
begin
  if IsWeb(S) then
  begin
    Result := Copy(S, Pos('://', S) + 3, MaxInt);
    P := Pos('/', Result);
    if P > 0 then SetLength(Result, P - 1);
    if Result = '' then Result := S;
  end
  else
  begin
    Result := ExtractFileName(ExcludeTrailingPathDelimiter(S));
    if Result = '' then Result := S;
    if SameText(ExtractFileExt(Result), '.exe') or
       SameText(ExtractFileExt(Result), '.lnk') or
       SameText(ExtractFileExt(Result), '.url') then
      Result := ChangeFileExt(Result, '');
  end;
end;

function Elevated: Boolean;
var Token: THandle; Value, Size: DWORD;
begin
  // Bei nicht ermittelbaren Rechten keine direkte normale Ausfuehrung riskieren.
  Result := True;
  if OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Token) then
  try
    if GetTokenInformation(Token, TTokenInformationClass(20),
      @Value, SizeOf(Value), Size) then Result := Value <> 0;
  finally
    CloseHandle(Token);
  end;
end;

// Windows-API-Deklaration fuer Delphi-Units ohne GetShellWindow.
function SBGetShellWindow: HWND; stdcall;
  external 'user32.dll' name 'GetShellWindow';

function ExplorerIsUnelevated: Boolean;
var Wnd: HWND; PID, Value, Size: DWORD; Proc, Token: THandle;
begin
  Result := False;
  Wnd := SBGetShellWindow;
  if Wnd = 0 then Exit;
  PID := 0;
  GetWindowThreadProcessId(Wnd, @PID);
  if PID = 0 then Exit;
  Proc := OpenProcess(SB_PROCESS_QUERY_LIMITED_INFORMATION, False, PID);
  if Proc = 0 then Exit;
  try
    if OpenProcessToken(Proc, TOKEN_QUERY, Token) then
    try
      if GetTokenInformation(Token, TTokenInformationClass(20),
         @Value, SizeOf(Value), Size) then Result := Value = 0;
    finally
      CloseHandle(Token);
    end;
  finally
    CloseHandle(Proc);
  end;
end;

function TStartBoxPanel.Px(Value: Integer): Integer;
begin
  Result := MulDiv(Value, CurrentPPI, 96);
end;

constructor TStartBoxPanel.Create(AOwner: TComponent);
  procedure MenuEntry(const ACaption: string; ATag: Integer);
  var Item: TMenuItem;
  begin
    Item := TMenuItem.Create(FPopup);
    Item.Caption := ACaption;
    Item.Tag := ATag;
    if ATag <> 0 then Item.OnClick := EditEntry;
    FPopup.Items.Add(Item);
  end;
var Item: TMenuItem;
begin
  inherited Create(AOwner);
  Visible := False;
  Parent := AOwner as TWinControl;
  Align := alNone;
  Anchors := [akLeft, akTop];
  Caption := '';
  BevelOuter := bvNone;
  BorderStyle := bsNone;
  BorderWidth := Max(1, Px(1));
  ParentBackground := False;
  ParentColor := False;
  ParentFont := False;
  ApplyMenuFont;
  Color := clBtnFace;
  DoubleBuffered := True;
  FIni := TIniFile.Create(StartBoxIniPath);
  // Die alte Option ist obsolet: jeder Programmeintrag schliesst das Dropdown.
  if FIni.ValueExists(SettingsSection, 'HideAfterLaunch') then
    FIni.DeleteKey(SettingsSection, 'HideAfterLaunch');
  FButtons := TList<TBitBtn>.Create;
  FImages := TImageList.Create(Self);
  FImages.ColorDepth := cd32Bit;
  FImages.Masked := False;
  FImages.Width := Px(SB_ICON_SIZE);
  FImages.Height := Px(SB_ICON_SIZE);

  FBar := TPanel.Create(Self);
  FBar.Parent := Self;
  FBar.Align := alTop;
  FBar.BevelOuter := bvNone;
  FBar.Caption := '';
  FBar.ParentBackground := False;
  FBar.ParentColor := False;
  FBar.Color := clBtnFace;
  FBar.Height := BarHeight;
  FAdd := TStartBoxFaceButton.Create(Self);
  FAdd.Parent := FBar;
  FAdd.SetBounds(Px(SB_ENTRY_GAP), Px(SB_ENTRY_GAP), Px(92), AddButtonHeight);
  FAdd.Caption := 'Hinzufügen...';
  FAdd.OnClick := AddClick;

  FScroll := TScrollBox.Create(Self);
  FScroll.Parent := Self;
  FScroll.Align := alClient;
  FScroll.BorderStyle := bsNone;
  FScroll.AutoScroll := True;
  FScroll.HorzScrollBar.Visible := False;
  FScroll.ParentColor := False;
  FScroll.Color := clBtnFace;

  FPopup := TPopupMenu.Create(Self);
  FPopup.OnPopup := PopupOpening;
  MenuEntry('Umbenennen...', 1);
  MenuEntry('Pfad/URL anpassen...', 2);
  MenuEntry('-', 0);
  MenuEntry('Nach oben verschieben', 3);
  MenuEntry('Nach unten verschieben', 4);
  MenuEntry('-', 0);
  MenuEntry('Als Administrator ausführen', 6);
  MenuEntry('-', 0);
  MenuEntry('Löschen', 5);

  FAddPopup := TPopupMenu.Create(Self);
  Item := TMenuItem.Create(FAddPopup);
  Item.Caption := 'Datei(en) auswählen...';
  Item.OnClick := AddFileClick;
  FAddPopup.Items.Add(Item);
  Item := TMenuItem.Create(FAddPopup);
  Item.Caption := 'Pfad / Internetadresse eingeben...';
  Item.OnClick := AddPathClick;
  FAddPopup.Items.Add(Item);

  FGeneralPopup := TPopupMenu.Create(Self);
  Item := TMenuItem.Create(FGeneralPopup);
  Item.Caption := 'Datei(en) auswählen...';
  Item.OnClick := AddFileClick;
  FGeneralPopup.Items.Add(Item);
  Item := TMenuItem.Create(FGeneralPopup);
  Item.Caption := 'Pfad / Internetadresse eingeben...';
  Item.OnClick := AddPathClick;
  FGeneralPopup.Items.Add(Item);
  Item := TMenuItem.Create(FGeneralPopup);
  Item.Caption := 'Office-Programme erkennen';
  Item.OnClick := DetectOfficeClick;
  FGeneralPopup.Items.Add(Item);
  FScroll.PopupMenu := FGeneralPopup;
  FBar.PopupMenu := FGeneralPopup;

  SetBounds(0, 0, Px(140), Px(80));
  FImages.Width := Px(SB_ICON_SIZE);
  FImages.Height := Px(SB_ICON_SIZE);
  LoadEntries;
  FReady := True;
  LayoutButtons;
  OnResize := Resized;
end;

destructor TStartBoxPanel.Destroy;
begin
  FReady := False;
  // Eintraege werden sofort gespeichert; das Dropdown hat keine Fensterposition.
  FreeAndNil(FButtons);
  FreeAndNil(FIni);
  inherited;
end;

procedure TStartBoxPanel.CreateWnd;
begin
  inherited;
  DragAcceptFiles(Handle, True);
end;

procedure TStartBoxPanel.DestroyWnd;
begin
  DragAcceptFiles(Handle, False);
  inherited;
end;

procedure TStartBoxPanel.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  // Waehrend der VCL-Skalierung keine Zwischenlayouts erzeugen.
  FLayoutBusy := True;
  try
    inherited;
    BorderWidth := Max(1, Px(1));
    if FReady then
    begin
      ApplyMenuFont;
      RefreshIcons;
    end;
  finally
    FLayoutBusy := False;
  end;
  LayoutButtons;
end;

// Eigener schmaler Rahmen: auch unter VCL-Stilen eindeutig sichtbar.
procedure TStartBoxPanel.Paint;
var B, W, H: Integer;
begin
  inherited;
  W := ClientWidth;
  H := ClientHeight;
  B := Min(BorderWidth, Min(W div 2, H div 2));
  if B <= 0 then Exit;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := clBtnShadow;
  Canvas.FillRect(Rect(0, 0, W, B));
  Canvas.FillRect(Rect(0, H - B, W, H));
  Canvas.FillRect(Rect(0, B, B, H - B));
  Canvas.FillRect(Rect(W - B, B, W, H - B));
end;

// Systemmenue-Schrift in der DPI-Aufloesung des aktuellen Monitors.
// Die DPI-API wird dynamisch gebunden, damit aeltere Header/Windows-Versionen
// mit der VCL-Systemmenueschrift als Rueckfall weiterhin funktionieren.
procedure TStartBoxPanel.ApplyMenuFont;
type
  TGetMetricsForDpi = function(Action, Param: UINT; Data: Pointer;
    Flags, Dpi: UINT): BOOL; stdcall;
var
  GetMetrics: TGetMetricsForDpi;
  Metrics: TNonClientMetrics;
  H: HFONT;
  PPI: Integer;
begin
  PPI := Max(1, CurrentPPI);
  GetMetrics := TGetMetricsForDpi(GetProcAddress(GetModuleHandle('user32.dll'),
    'SystemParametersInfoForDpi'));
  if Assigned(GetMetrics) then
  begin
    ZeroMemory(@Metrics, SizeOf(Metrics));
    Metrics.cbSize := SizeOf(Metrics);
    if GetMetrics(SPI_GETNONCLIENTMETRICS, SizeOf(Metrics), @Metrics, 0,
       UINT(PPI)) then
    begin
      H := CreateFontIndirect(Metrics.lfMenuFont);
      if H <> 0 then
      begin
        Font.PixelsPerInch := PPI;
        Font.Handle := H;
        Exit;
      end;
    end;
  end;
  Font.Assign(Screen.MenuFont);
  Font.PixelsPerInch := PPI;
  Font.Height := MulDiv(Screen.MenuFont.Height, PPI,
    Max(1, Screen.MenuFont.PixelsPerInch));
end;

function TStartBoxPanel.EntryHeight: Integer;
begin
  Canvas.Font.Assign(Font);
  Result := Max(Px(SB_ENTRY_HEIGHT),
    Max(FImages.Height + Px(8), Canvas.TextHeight('Hg') + Px(8)));
end;

function TStartBoxPanel.AddButtonHeight: Integer;
begin
  // Der Hinzufuegen-Button ist unabhaengig von Symbolen und Listenzeilen.
  Canvas.Font.Assign(Font);
  Result := Max(Px(SB_ADD_HEIGHT), Canvas.TextHeight('Hg') + Px(6));
end;

function TStartBoxPanel.BarHeight: Integer;
begin
  Result := Max(Px(SB_BAR_HEIGHT), AddButtonHeight + 2 * Px(SB_ENTRY_GAP));
end;

function TStartBoxPanel.PreferredContentWidth: Integer;
var B: TBitBtn; TextW: Integer;
begin
  // Die tatsaechliche Schrift des jeweiligen Buttons messen, nicht
  // Zeichenanzahl oder einen pauschalen Pixelwert verwenden.
  Canvas.Font.Assign(FAdd.Font);
  Result := Canvas.TextWidth(FAdd.Caption) + Px(37);
  for B in FButtons do
  begin
    Canvas.Font.Assign(B.Font);
    TextW := Canvas.TextWidth(B.Caption);
    if B.ImageIndex >= 0 then Inc(TextW, FImages.Width + Px(7));
    Result := Max(Result, TextW + Px(24));
  end;
end;

procedure TStartBoxPanel.PositionDropDown;
var Pt: TPoint; X, Y, W, H, MaxHeight, ContentH, Gap, ScrollReserve: Integer;
begin
  if (Parent = nil) or (FAnchor = nil) then Exit;
  Gap := Px(SB_ENTRY_GAP);
  Pt := Parent.ScreenToClient(FAnchor.ClientToScreen(Point(FAnchor.Width, FAnchor.Height)));
  Y := EnsureRange(Pt.Y, 0, Max(0, Parent.ClientHeight - 1));
  MaxHeight := Max(1, Parent.ClientHeight - Y);
  ContentH := Gap + FButtons.Count * (EntryHeight + Gap);
  // Die StartBox darf den gesamten Platz bis zum unteren Fensterrand nutzen.
  // Bei wenigen Eintraegen nur so hoch wie der Inhalt werden.
  H := Max(1, Min(MaxHeight,
    Max(Px(65), BarHeight + ContentH + 2 * BorderWidth)));
  ScrollReserve := 0;
  if ContentH > H - BarHeight - 2 * BorderWidth then
    ScrollReserve := Px(20);
  // Nur so breit wie der laengste Eintrag, zuzueglich Symbol, Rand
  // und gegebenenfalls Scrollbalken. Innerhalb des Hauptfensters bleiben.
  W := Max(1, Min(Parent.ClientWidth,
    PreferredContentWidth + 2 * Gap + 2 * BorderWidth + ScrollReserve));
  X := EnsureRange(Pt.X - W, 0, Max(0, Parent.ClientWidth - W));
  if (Left <> X) or (Top <> Y) or (Width <> W) or (Height <> H) then
    SetBounds(X, Y, W, H);
end;

procedure TStartBoxPanel.Reveal(AAnchor: TControl);
begin
  FAnchor := AAnchor;
  if not Visible then FPreviousFocus := GetFocus;
  LayoutButtons;
  BringToFront;
  Show;
  BringToFront;
  if FAdd.CanFocus then FAdd.SetFocus;
end;

// Das Dropdown ueberdeckt nur einen kleinen Ausschnitt des Hauptfensters.
// Unter dem geschlossenen Panel genau diesen Ausschnitt in einem Durchgang
// zeichnen; weder das Hauptfenster noch beide Dateilisten komplett invalidieren.
procedure TStartBoxPanel.Dismiss;
var
  Host: TWinControl;
  Previous: TWinControl;
  R: TRect;
  W: HWND;
begin
  if not Visible then Exit;
  Host := Parent;
  if (Host = nil) or not HandleAllocated or not Host.HandleAllocated then
  begin
    Hide;
    FPreviousFocus := 0;
    Exit;
  end;
  R := BoundsRect;
  W := GetFocus;
  // Den Fokus nicht vom VCL-Tabreihenfolge-Fallback auf einen zufaelligen
  // Button bzw. das andere Dateifenster verschieben lassen.
  if not (csDestroying in Host.ComponentState) and
     (GetActiveWindow = Host.Handle) and not IsIconic(Host.Handle) and
     ((W = Handle) or IsChild(Handle, W)) and
     (FPreviousFocus <> 0) and IsChild(Host.Handle, FPreviousFocus) and
     not IsChild(Handle, FPreviousFocus) then
  begin
    Previous := Vcl.Controls.FindControl(FPreviousFocus);
    if Assigned(Previous) and Previous.CanFocus then Previous.SetFocus;
  end;
  FPreviousFocus := 0;
  // Native Sichtbarkeit ohne loeschenden Zwischenaufbau aendern, dann
  // VCL-Sichtbarkeit synchronisieren. Der Bereich wird sofort nachgezeichnet.
  if IsWindowVisible(Handle) and not IsIconic(Host.Handle) then
  begin
    SetWindowPos(Handle, 0, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or
      SWP_NOZORDER or SWP_NOACTIVATE or SWP_HIDEWINDOW or SWP_NOREDRAW);
    Hide;
    RedrawWindow(Host.Handle, @R, 0,
      RDW_INVALIDATE or RDW_ALLCHILDREN or RDW_UPDATENOW);
  end
  else Hide;
end;

procedure TStartBoxPanel.Resized(Sender: TObject);
begin
  LayoutButtons;
end;

procedure TStartBoxPanel.LayoutButtons;
var I, W, H, Gap, OldScroll, ContentH, ScrollReserve: Integer;
begin
  if not FReady or FLayoutBusy then Exit;
  FLayoutBusy := True;
  try
    PositionDropDown;
    Gap := Px(SB_ENTRY_GAP);
    H := EntryHeight;
    FBar.Height := BarHeight;
    Canvas.Font.Assign(FAdd.Font);
    FAdd.SetBounds(Gap, Gap, Max(1, Min(FBar.ClientWidth - 2 * Gap,
      Canvas.TextWidth(FAdd.Caption) + Px(31))), AddButtonHeight);
    ContentH := Gap + FButtons.Count * (H + Gap);
    ScrollReserve := 0;
    if ContentH > FScroll.Height then ScrollReserve := Px(20);
    // FScroll.Width enthaelt ggf. den nativen Scrollbalken;
    // dessen Platz genau einmal beruecksichtigen.
    W := Max(1, FScroll.Width - 2 * Gap - ScrollReserve);
    OldScroll := FScroll.VertScrollBar.Position;
    FScroll.VertScrollBar.Position := 0;
    FScroll.DisableAlign;
    try
      for I := 0 to FButtons.Count - 1 do
        FButtons[I].SetBounds(Gap, Gap + I * (H + Gap), W, H);
      FScroll.VertScrollBar.Range := ContentH;
    finally
      FScroll.EnableAlign;
    end;
    FScroll.VertScrollBar.Position := Min(OldScroll,
      Max(0, ContentH - FScroll.ClientHeight));
  finally
    FLayoutBusy := False;
  end;
end;

function TStartBoxPanel.IconIndex(const Target: string): Integer;
var Info: TSHFileInfo; Icon: TIcon; Name: string; Flags: UINT; Attr: DWORD;
begin
  Result := -1;
  Name := Target;
  Flags := SHGFI_ICON or SHGFI_LARGEICON;
  Attr := 0;
  if IsWeb(Target) then
  begin
    Name := '.url';
    Flags := Flags or SHGFI_USEFILEATTRIBUTES;
    Attr := FILE_ATTRIBUTE_NORMAL;
  end;
  ZeroMemory(@Info, SizeOf(Info));
  if SHGetFileInfo(PChar(Name), Attr, Info, SizeOf(Info), Flags) = 0 then Exit;
  if Info.hIcon = 0 then Exit;
  Icon := TIcon.Create;
  try
    // TIcon uebernimmt das Handle; kein zweites DestroyIcon.
    Icon.Handle := Info.hIcon;
    Result := FImages.AddIcon(Icon);
  finally
    Icon.Free;
  end;
end;

procedure TStartBoxPanel.RefreshIcons;
var B: TBitBtn;
begin
  FImages.Clear;
  FImages.Width := Px(SB_ICON_SIZE);
  FImages.Height := Px(SB_ICON_SIZE);
  for B in FButtons do B.ImageIndex := IconIndex(B.Hint);
end;

function TStartBoxPanel.AddEntry(const ACaption, Target: string): TBitBtn;
begin
  Result := TStartBoxFaceButton.Create(Self);
  Result.Parent := FScroll;
  Result.Caption := ACaption;
  Result.Hint := Target;
  Result.ShowHint := True;
  Result.Images := FImages;
  Result.ImageIndex := IconIndex(Target);
  Result.Layout := blGlyphLeft;
  Result.Spacing := Px(5);
  Result.Margin := Px(5);
  Result.PopupMenu := FPopup;
  Result.OnClick := EntryClick;
  Result.OnMouseDown := EntryMouseDown;
  Result.OnDragOver := EntryDragOver;
  Result.OnDragDrop := EntryDragDrop;
  FButtons.Add(Result);
end;

function TStartBoxPanel.AddTarget(const Target: string; Persist: Boolean): Boolean;
var S: string; B: TBitBtn;
begin
  Result := False;
  S := NormalizeTarget(Target);
  if not IsTarget(S) then Exit;
  for B in FButtons do if SameText(B.Hint, S) then Exit;
  AddEntry(TargetCaption(S), S);
  if Persist then
  begin
    SaveEntries;
    LayoutButtons;
  end;
  Result := True;
end;

procedure TStartBoxPanel.DetectOffice;
const
  Executables: array[0..6] of string =
    ('WINWORD.EXE','EXCEL.EXE','POWERPNT.EXE','OUTLOOK.EXE',
     'ONENOTE.EXE','MSACCESS.EXE','MSPUB.EXE');
  Captions: array[0..6] of string =
    ('Word','Excel','PowerPoint','Outlook','OneNote','Access','Publisher');
  SubDirs: array[0..5] of string =
    ('root\Office24','root\Office16','root\Office15','Office24','Office16','Office15');
var I: Integer; Root, Sub, P: string; Roots: TArray<string>;
    B: TBitBtn; Found: Boolean;
begin
  Roots := TArray<string>.Create(GetEnvironmentVariable('ProgramW6432'),
    GetEnvironmentVariable('ProgramFiles'), GetEnvironmentVariable('ProgramFiles(x86)'));
  for I := Low(Executables) to High(Executables) do
  begin
    P := '';
    for Root in Roots do
    begin
      if Root = '' then Continue;
      for Sub in SubDirs do
      begin
        P := IncludeTrailingPathDelimiter(Root) + 'Microsoft Office\' +
          Sub + '\' + Executables[I];
        if FileExists(P) then Break;
        P := '';
      end;
      if P <> '' then Break;
    end;
    if P <> '' then
    begin
      Found := False;
      for B in FButtons do
        if SameText(B.Hint, P) then begin Found := True; Break; end;
      if not Found then AddEntry(Captions[I], P);
    end;
  end;
end;

procedure TStartBoxPanel.DetectOfficeClick(Sender: TObject);
var OldCount: Integer;
begin
  OldCount := FButtons.Count;
  DetectOffice;
  if FButtons.Count <> OldCount then
  begin
    SaveEntries;
    LayoutButtons;
  end
  else MessageDlg('Keine weiteren Office-Programme gefunden.', mtInformation, [mbOK], 0);
end;

procedure TStartBoxPanel.LoadEntries;
var I, N: Integer; S, C: string;
begin
  if not FIni.ValueExists(ItemsSection, 'Count') then
  begin
    DetectOffice;
    // Auch eine leere Liste ist initialisiert. Geloeschte Office-Buttons
    // werden beim naechsten Aufruf nicht ungefragt wiederhergestellt.
    SaveEntries;
    Exit;
  end;
  N := EnsureRange(FIni.ReadInteger(ItemsSection, 'Count', 0), 0, 10000);
  for I := 0 to N - 1 do
  begin
    S := FIni.ReadString(ItemsSection, 'Item' + IntToStr(I) + '_Target', '');
    C := FIni.ReadString(ItemsSection, 'Item' + IntToStr(I) + '_Caption', '');
    if S = '' then Continue;
    if C = '' then C := TargetCaption(S);
    AddEntry(C, S);
  end;
end;

procedure TStartBoxPanel.SaveEntries;
var I: Integer;
begin
  FIni.EraseSection(ItemsSection);
  for I := 0 to FButtons.Count - 1 do
  begin
    FIni.WriteString(ItemsSection, 'Item' + IntToStr(I) + '_Target', FButtons[I].Hint);
    FIni.WriteString(ItemsSection, 'Item' + IntToStr(I) + '_Caption', FButtons[I].Caption);
  end;
  FIni.WriteInteger(ItemsSection, 'Count', FButtons.Count);
end;

procedure TStartBoxPanel.AddClick(Sender: TObject);
var P: TPoint;
begin
  P := FAdd.ClientToScreen(Point(0, FAdd.Height));
  FAddPopup.Popup(P.X, P.Y);
end;

procedure TStartBoxPanel.AddFileClick(Sender: TObject);
var Dlg: TOpenDialog; S: string; Changed: Boolean;
begin
  FDialogBusy := True;
  Dlg := TOpenDialog.Create(nil);
  Changed := False;
  try
    Dlg.Title := 'Datei(en) zur StartBox hinzufügen';
    Dlg.Filter := 'Alle Dateien (*.*)|*.*|Programme und Verknüpfungen (*.exe;*.lnk;*.url)|*.exe;*.lnk;*.url';
    Dlg.FilterIndex := 1;
    Dlg.Options := [ofFileMustExist, ofPathMustExist, ofAllowMultiSelect,
      ofNoChangeDir, ofEnableSizing, ofNoDereferenceLinks];
    if not Dlg.Execute then Exit;
    for S in Dlg.Files do
      if AddTarget(S, False) then Changed := True;
    if not Changed then
      MessageDlg('Die ausgewählten Ziele sind bereits vorhanden oder nicht erreichbar.',
        mtInformation, [mbOK], 0);
  finally
    Dlg.Free;
    FDialogBusy := False;
    if Changed then
    begin
      SaveEntries;
      LayoutButtons;
    end;
  end;
end;

procedure TStartBoxPanel.AddPathClick(Sender: TObject);
var S: string;
begin
  S := '';
  FDialogBusy := True;
  try
    if EditTargetDialog(S, 'Zur StartBox hinzufügen',
      'Datei, Ordner oder URL:') then
      if not AddTarget(S) then
        MessageDlg('Ziel nicht gefunden oder bereits vorhanden.', mtInformation, [mbOK], 0);
  finally
    FDialogBusy := False;
  end;
end;

procedure TStartBoxPanel.Launch(const Target: string; AsAdmin: Boolean);
var R: HINST; Verb, WorkDir: string;
    Shell, WindowsList, Loc, Root, DesktopHandle: OleVariant;
begin
  Dismiss;
  if not IsTarget(Target) then
  begin
    MessageDlg('Das gespeicherte Ziel ist nicht erreichbar.', mtWarning, [mbOK], 0);
    Exit;
  end;
  WorkDir := '';
  if not IsWeb(Target) then
    if DirectoryExists(Target) then WorkDir := Target
    else WorkDir := ExtractFilePath(Target);
  if AsAdmin then Verb := 'runas' else Verb := 'open';
  if not AsAdmin and Elevated then
  begin
    // Wie der normale FreePDF64-Neustart ueber die Desktop-Shell des Explorers.
    // Bei Fehler niemals als Administrator ersatzweise direkt starten.
    if not ExplorerIsUnelevated then
    begin
      MessageDlg('Kein normal gestarteter Windows-Explorer verfügbar. ' +
        'Bitte FreePDF64 ohne Administratorrechte neu starten.', mtWarning, [mbOK], 0);
      Exit;
    end;
    try
      Shell := CreateOleObject('Shell.Application');
      WindowsList := Shell.Windows;
      Loc := 0; Root := 0; DesktopHandle := 0;
      Shell := WindowsList.FindWindowSW(Loc, Root, 8, DesktopHandle, 1);
      Shell.Document.Application.ShellExecute(Target, '', WorkDir, 'open', SW_SHOWNORMAL);
    except
      on E: Exception do
      begin
        MessageDlg('Normaler Programmstart über Windows-Explorer fehlgeschlagen: ' +
          E.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
  end
  else
  begin
    R := ShellExecute(Handle, PChar(Verb), PChar(Target), nil,
      PChar(WorkDir), SW_SHOWNORMAL);
    if (NativeInt(R) = SE_ERR_NOASSOC) and not AsAdmin then
      R := ShellExecute(Handle, 'openas', PChar(Target), nil, nil, SW_SHOWNORMAL);
    if NativeInt(R) <= 32 then
    begin
      MessageDlg('Das Ziel konnte nicht geöffnet werden (Windows-Code ' +
        IntToStr(NativeInt(R)) + ').', mtWarning, [mbOK], 0);
      Exit;
    end;
  end;
end;

procedure TStartBoxPanel.EntryClick(Sender: TObject);
begin
  Launch(TBitBtn(Sender).Hint, False);
end;

procedure TStartBoxPanel.EntryMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then TBitBtn(Sender).BeginDrag(False, Px(6));
end;

procedure TStartBoxPanel.EntryDragOver(Sender, Source: TObject; X, Y: Integer;
  State: TDragState; var Accept: Boolean);
begin
  Accept := (Source is TBitBtn) and (Sender is TBitBtn) and
    (Source <> Sender) and (FButtons.IndexOf(TBitBtn(Source)) >= 0);
end;

procedure TStartBoxPanel.EntryDragDrop(Sender, Source: TObject; X, Y: Integer);
var FromIndex, ToIndex: Integer;
begin
  if not (Source is TBitBtn) or not (Sender is TBitBtn) then Exit;
  FromIndex := FButtons.IndexOf(TBitBtn(Source));
  ToIndex := FButtons.IndexOf(TBitBtn(Sender));
  if (FromIndex < 0) or (ToIndex < 0) or (FromIndex = ToIndex) then Exit;
  FButtons.Move(FromIndex, ToIndex);
  SaveEntries;
  LayoutButtons;
end;

procedure TStartBoxPanel.PopupOpening(Sender: TObject);
begin
  FPopupButton := nil;
  if FPopup.PopupComponent is TBitBtn then FPopupButton := TBitBtn(FPopup.PopupComponent);
end;

function TStartBoxPanel.EditTargetDialog(var Target: string;
  const DialogTitle, PromptText: string): Boolean;
var
  Dlg: TForm;
  Prompt: TLabel;
  Edit: TEdit;
  OK, Cancel: TButton;
  PPI, W, Y: Integer;
  WasDialogBusy: Boolean;
  function S(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, PPI, 96);
  end;
begin
  Result := False;
  Dlg := TForm.CreateNew(Application.MainForm);
  WasDialogBusy := FDialogBusy;
  FDialogBusy := True;
  try
    Dlg.Caption := DialogTitle;
    Dlg.BorderStyle := bsDialog;
    Dlg.BorderIcons := [biSystemMenu];
    Dlg.Position := poOwnerFormCenter;
    Dlg.PopupMode := pmExplicit;
    Dlg.PopupParent := Application.MainForm;
    Dlg.Scaled := True;
    if Dlg.CurrentPPI <> CurrentPPI then
      Dlg.ScaleForPPI(CurrentPPI);
    PPI := Dlg.CurrentPPI;
    if PPI <= 0 then PPI := 96;
    Dlg.Font.Assign(Font);
    if CurrentPPI > 0 then
      Dlg.Font.Height := MulDiv(Font.Height, PPI, CurrentPPI);
    W := S(250);
    Dlg.ClientWidth := W;
    Prompt := TLabel.Create(Dlg);
    Prompt.Parent := Dlg;
    Prompt.Caption := PromptText;
    Prompt.Left := S(10);
    Prompt.Top := S(10);

    Edit := TEdit.Create(Dlg);
    Edit.Parent := Dlg;
    Edit.SetBounds(S(10), Prompt.Top + Prompt.Height + S(5), W-S(20), S(24));
    Edit.Text := Target;
    Edit.AutoSelect := True;
    Y := Edit.Top + Edit.Height + S(12);

    OK := TButton.Create(Dlg);
    OK.Parent := Dlg;
    OK.Caption := 'OK';
    OK.Default := True;
    OK.ModalResult := mrOk;
    OK.SetBounds(W-S(180), Y, S(80), S(28));

    Cancel := TButton.Create(Dlg);
    Cancel.Parent := Dlg;
    Cancel.Caption := 'Abbrechen';
    Cancel.Cancel := True;
    Cancel.ModalResult := mrCancel;
    Cancel.SetBounds(W-S(94), Y, S(84), S(28));

    Dlg.ClientHeight := Y + S(38);
    Dlg.ActiveControl := Edit;
    Edit.SelectAll;
    if Dlg.ShowModal = mrOk then
    begin
      Target := Edit.Text;
      Result := True;
    end;
  finally
    FDialogBusy := WasDialogBusy;
    Dlg.Free;
  end;
end;

procedure TStartBoxPanel.EditEntry(Sender: TObject);
var B: TBitBtn; S: string; I, J: Integer;
begin
  B := FPopupButton;
  I := FButtons.IndexOf(B);
  if I < 0 then Exit;
  case TMenuItem(Sender).Tag of
    1: begin
      S := B.Caption;
      if not InputQuery('Umbenennen', 'Name:', S) or (Trim(S) = '') then Exit;
      B.Caption := Trim(S);
    end;
    2: begin
      S := B.Hint;
      if not EditTargetDialog(S) then Exit;
      S := NormalizeTarget(S);
      if not IsTarget(S) then
      begin
        MessageDlg('Das Ziel ist nicht erreichbar.', mtWarning, [mbOK], 0);
        Exit;
      end;
      B.Hint := S;
      RefreshIcons;
    end;
    3, 4: begin
      J := I;
      if TMenuItem(Sender).Tag = 3 then Dec(J) else Inc(J);
      if (J < 0) or (J >= FButtons.Count) then Exit;
      FButtons.Move(I, J);
    end;
    5: begin
      if MessageDlg('Eintrag "' + B.Caption + '" entfernen? Die Datei bleibt erhalten.',
        mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
      FButtons.Delete(I);
      FPopupButton := nil;
      B.Free;
      RefreshIcons;
    end;
    6: begin
      if MessageDlg('Dieses Ziel als Administrator ausführen?', mtConfirmation,
        [mbYes, mbNo], 0) = mrYes then Launch(B.Hint, True);
      Exit;
    end;
  end;
  SaveEntries;
  LayoutButtons;
end;

procedure TStartBoxPanel.WMDropFiles(var Msg: TWMDropFiles);
var I, N, Len: Cardinal; S: string; Changed: Boolean;
begin
  Changed := False;
  try
    N := DragQueryFile(Msg.Drop, $FFFFFFFF, nil, 0);
    if N > 0 then
      for I := 0 to N - 1 do
      begin
        Len := DragQueryFile(Msg.Drop, I, nil, 0);
        SetLength(S, Len + 1);
        DragQueryFile(Msg.Drop, I, PChar(S), Len + 1);
        SetLength(S, Len);
        if AddTarget(S, False) then Changed := True;
      end;
  finally
    DragFinish(Msg.Drop);
    if Changed then
    begin
      SaveEntries;
      LayoutButtons;
    end;
  end;
  Msg.Result := 0;
end;

procedure EnsureStartBox(AOwner: TWinControl);
begin
  if StartBox = nil then StartBox := TStartBoxPanel.Create(AOwner);
end;

procedure ToggleStartBox(AOwner: TWinControl; AAnchor: TControl);
begin
  EnsureStartBox(AOwner);
  if StartBox.Visible then StartBox.Dismiss
  else StartBox.Reveal(AAnchor);
end;

procedure AddToStartBox(AOwner: TWinControl; AAnchor: TControl; const Target: string);
begin
  EnsureStartBox(AOwner);
  if not StartBox.AddTarget(Target) then
    MessageDlg('Ziel nicht gefunden oder bereits vorhanden.', mtInformation, [mbOK], 0);
  StartBox.Reveal(AAnchor);
end;

procedure HideStartBox;
begin
  if Assigned(StartBox) and StartBox.Visible then StartBox.Dismiss;
end;

procedure LayoutStartBox;
begin
  if Assigned(StartBox) and StartBox.Visible then StartBox.LayoutButtons;
end;

function IsStartBoxControl(C: TControl): Boolean;
begin
  Result := Assigned(StartBox) and (C = StartBox);
end;

function StartBoxHasFocus: Boolean;
var Wnd: HWND;
begin
  Result := False;
  if not Assigned(StartBox) then Exit;
  if not StartBox.Visible or not StartBox.HandleAllocated then Exit;
  Wnd := GetFocus;
  Result := (Wnd = StartBox.Handle) or IsChild(StartBox.Handle, Wnd);
end;

// Benutzt die ohnehin vorhandene Application.OnMessage-Behandlung des
// Hauptprogramms. Solange geschlossen, keine Abfrage von Fensterhandles.
function HandleStartBoxMessage(var Msg: TMsg; var Handled: Boolean): Boolean;
var Inside, OnAnchor: Boolean; R: TRect; P1, P2: TPoint; Delta: Integer;
begin
  Result := False;
  if Handled or not Assigned(StartBox) then Exit;
  if not StartBox.Visible or not StartBox.HandleAllocated then Exit;
  if StartBox.FDialogBusy or (Application.ModalLevel > 0) then Exit;
  Inside := (Msg.hwnd = StartBox.Handle) or IsChild(StartBox.Handle, Msg.hwnd);
  if (Msg.message = WM_KEYDOWN) and (Msg.wParam = VK_ESCAPE) and
     (Screen.ActiveForm = Application.MainForm) then
  begin
    HideStartBox;
    Handled := True;
    Exit(True);
  end;
  if Msg.message = WM_MOUSEWHEEL then
  begin
    GetWindowRect(StartBox.Handle, R);
    if PtInRect(R, Msg.pt) then
    begin
      Delta := SmallInt(HiWord(DWORD(Msg.wParam)));
      StartBox.FScroll.VertScrollBar.Position := Max(0,
        StartBox.FScroll.VertScrollBar.Position - MulDiv(Delta, StartBox.EntryHeight + StartBox.Px(SB_ENTRY_GAP), 120));
      Handled := True;
      Exit(True);
    end;
  end;
  if (Msg.message = WM_LBUTTONDOWN) or (Msg.message = WM_RBUTTONDOWN) or
     (Msg.message = WM_MBUTTONDOWN) or (Msg.message = WM_NCLBUTTONDOWN) or
     (Msg.message = WM_NCRBUTTONDOWN) then
  begin
    if not Inside and (StartBox.Parent <> nil) and
       ((Msg.hwnd = StartBox.Parent.Handle) or IsChild(StartBox.Parent.Handle, Msg.hwnd)) then
    begin
      OnAnchor := False;
      if Assigned(StartBox.FAnchor) then
      begin
        P1 := StartBox.FAnchor.ClientToScreen(Point(0, 0));
        P2 := StartBox.FAnchor.ClientToScreen(Point(StartBox.FAnchor.Width, StartBox.FAnchor.Height));
        R := Rect(P1.X, P1.Y, P2.X, P2.Y);
        OnAnchor := PtInRect(R, Msg.pt);
      end;
      // Der zweite Klick auf den Button soll das Dropdown schliessen,
      // nicht nach einem vorzeitigen Schliessen erneut oeffnen.
      if not OnAnchor then HideStartBox;
    end;
  end;
  // Keine Dateilisten-Tastaturbefehle auf StartBox-Steuerelemente anwenden.
  Result := Inside;
end;

procedure ReleaseStartBox;
begin
  FreeAndNil(StartBox);
end;

end.
