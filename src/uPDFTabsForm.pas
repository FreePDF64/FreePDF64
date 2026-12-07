unit uPDFTabsForm;

interface

uses
  uPDFPortablePaths,
  uPDFLanguage,
  System.SysUtils, System.Classes, System.Types, System.Net.HttpClient, System.JSON, Winapi.Windows, Winapi.Messages, Winapi.CommCtrl, Winapi.RichEdit, Winapi.ShellAPI, Winapi.ShlObj,
  Vcl.Forms, Vcl.AppEvnts, Vcl.Controls, Vcl.ComCtrls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics, Vcl.Buttons,
  Vcl.Dialogs, uPDFModernDialogs, Vcl.Menus, Vcl.Imaging.jpeg, Vcl.Imaging.pngimage, System.IniFiles, System.Win.Registry, Math,
  uPDFBrowserForm, uFreePDF64PDFiumView, uFreePDF64PDFiumCore, uPDFGlobalSearch, uPDFMergeTabs, uPDFVisualCompare,
  uFreePDFVCLRibbon33e;

type
  // Teilungsbutton mit orangefarbenem Rahmen; keine protected Color-Eigenschaft.
  TTabChevronButton = class(TSpeedButton)
  public
    PointsRight: Boolean;
  protected
    procedure Paint; override;
  end;

  TOutlinedSplitButton = class(TButton)
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

  // Mausrad auch dann an den Hilfetext weitergeben, wenn der Schließen-Button
  // den Tastaturfokus besitzt.
  TViewerHelpForm = class(TForm)
  public
    HelpScroll: TScrollBox;
    HelpVirtualBar: TScrollBar;
    HelpSearch: TEdit;
    HelpSearchIndex: Integer;
    HelpHighlight: TRichEdit;
    HelpResizeTimer: TTimer;
    HelpLastWidth: Integer;
    procedure UpdateHelpViewport(Sender: TObject);
    procedure SetHelpPosition(Value: Integer);
    procedure ScheduleHelpResize(Sender: TObject);
    procedure ApplyHelpResize(Sender: TObject);
    procedure OpenProjectLink(Sender: TObject);
    procedure OpenContactMail(Sender: TObject);
    procedure FindNextHelp(Sender: TObject);
    procedure HelpSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure HelpFormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure JumpToHelpSection(Sender: TObject);
    procedure ResizeHelpContents(Sender: TObject);
  protected
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
  end;

  // Die Verlaufsliste ist ein nicht selbst scrollender Bereich. Mausrad-
  // Ereignisse werden an die aeussere, scrollbar angelegte Startseite gegeben.
  TRecentPDFScrollBox = class(TScrollBox)
  protected
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint): Boolean; override;
  end;

  TTabSearchHintWindow = class(THintWindow)
  private
    FHintFontHeight: Integer;
    FHintFontName: string;
    FHintTextColor: TColor;
    FHintPadding: Integer;
    FMultiline: Boolean;
    procedure ApplyHintFont;
  protected
    procedure Paint; override;
  public
    function CalcHintRect(MaxWidth: Integer; const AHint: string;
      AData: TCustomData): TRect; override;
  end;

  TTabSearchListBox = class(TListBox)
  private
    procedure CMHintShow(var Message: TCMHintShow); message CM_HINTSHOW;
  end;

  TPDFTabsForm = class(TForm)
  private
    FNavigationEvents: TApplicationEvents;
    FVCLRibbon: TFreePDFVCLRibbon;
    FFinalStatusTimer: TTimer;
    FLastOrangeTool: Integer;
    FLastOrangeSave: Boolean;
    FUnsavedRibbonTabs: TList;
    procedure NavigationApplicationMessage(var Msg: TMsg; var Handled: Boolean);
    procedure VCLRibbonCommand(Sender: TObject; CommandId: Integer; const Value: string);
    procedure VCLRibbonCollapseChanged(Sender: TObject);
    procedure DispatchRibbonCommand(CommandId: Integer);
    procedure SendFilesByEmail(Sender: TObject);
    procedure SendRecentByEmail(Sender: TObject);
    procedure ComposeEmail(Files: TStrings);
    procedure SyncVCLRibbonCommands;
    procedure FinalStatusTick(Sender: TObject);
    procedure UpdateFinalStatus;
    procedure FillRibbonFonts;
  private
    FRibbonPreferenceMinimized: Boolean;
    FRibbonPreferenceTimer: TTimer;
    FLastRibbonDocumentView: Boolean;
    FFirstPDFRibbonSelected: Boolean;
    FPreparingDocumentView: Boolean;
    procedure RibbonPreferenceTimerTick(Sender: TObject);
    procedure SaveRibbonPreference;
    procedure ApplyVCLRibbonDesign;
    procedure UpdateVCLRibbonVisibility(const AHasDocuments: Boolean);
  private
    FTabs: TPageControl;
    FWelcomePanel: TScrollBox;
    FWelcomeImage: TImage;
    FWelcomeTitle: TLabel;
    FWelcomeHint: TLabel;
    FWelcomeOpenButton: TButton;
    FWelcomeWorkspaceButton: TButton;
    FRecentPDFs: TStringList;
    FRecentListDirty: Boolean;
    FStartupDocumentPending: Boolean;
    FRestoringLastSession: Boolean;
    FRecentTitle: TLabel;
    FRecentScroll: TScrollBox;
    FRecentClearButton: TButton;
    FRecentPopup: TPopupMenu;
    FRecentPopupIndex: Integer;
    FEmptyTabStrip: TPanel;
    FViewerHeader: TPanel;
    FTabActionsPanel: TPanel;
    FLeftPDFOverlay: TPanel;
    FTabSplitButton: TButton;
    FSyncScrollButton: TSpeedButton;
    FSyncZoomButton: TSpeedButton;
    FSyncScrollEnabled, FSyncZoomEnabled: Boolean;
    FSyncLastX, FSyncLastY: Integer;
    FSyncLastZoom: Double;
    FSyncRightLastX, FSyncRightLastY: Integer;
    FSyncRightLastZoom: Double;
    FSyncSampleValid: Boolean;
    FTabTextSearchButton: TButton;
    FSplitButtonPopup: TPopupMenu;
    FTabPrevButton: TSpeedButton;
    FTabNextButton: TSpeedButton;
    FHomeMenu: TMenuItem;
    FFileMenu: TMenuItem;
    FEditMenu: TMenuItem;
    FSplitViewMenuItem: TMenuItem;
    FVisualCompareMenuItem: TMenuItem;
    FSplitHost: TPanel;
    FSplitLeft: TPanel;
    FSplitRight: TPanel;
    FSplitDivider: TSplitter;
    FSplitLeftScaled: Boolean;
    FSplitRightScaled: Boolean;
    FSplitFocusTimer: TTimer;
    FSplitMouseWasDown: Boolean;
    FSplitLeftTopBarVisible: Boolean;
    FSplitRightTopBarVisible: Boolean;
    FSplitLeftNavBarVisible: Boolean;
    FSplitRightNavBarVisible: Boolean;
    FSplitLeftTab: TTabSheet;
    FSplitRightTab: TTabSheet;
    FSplitActiveRight: Boolean;
    FSplitShiftTab: Integer;
    FSplitAnchorTab: TTabSheet;
    FSplitSelectedTab: TTabSheet;
    FSplitLastSelectedTab: TTabSheet;
    FLocalSearchMenuItem: TMenuItem;
    FGlobalSearchMenuItem: TMenuItem;
    FMergePDFMenuItem: TMenuItem;
    FWorkspaceMenu: TMenuItem;
    FOptionsMenu: TMenuItem;
    FHelpRootMenuItem: TMenuItem;
    FUpdateAutoMenuItem: TMenuItem;
    FUpdateManualMenuItem: TMenuItem;
    FUpdateStartupTimer: TTimer;
    FUpdateCheckBusy: Boolean;
    FDesignMenu: TMenuItem;
    FDesignItems: array[0..6] of TMenuItem;
    FDesignIndex: Integer;
    FAppliedDesignIndex: Integer;
    FDesignHasBeenApplied: Boolean;
    FLanguageMenu: TMenuItem;
    FGermanMenuItem: TMenuItem;
    FEnglishMenuItem: TMenuItem;
    FRestartRequested: Boolean;
    FPendingRestartLanguage: string;
    FFullScreen: Boolean;
    FFullScreenPDF: TPDFBrowserForm;
    FFullScreenPDFTab: TTabSheet;
    FFullScreenPDFScaled: Boolean;
    FFullScreenBounds: TRect;
    FFullScreenWindowState: TWindowState;
    FFullScreenBorderStyle: TFormBorderStyle;
    FFullScreenTabsVisible: Boolean;
    FFullScreenEmptyStripVisible: Boolean;
    FUpdatingTabLayout: Boolean;
    FOriginalTabsWindowProc: TWndMethod;
    FClosedPDFs: TStringList;
    FSessionPDFs: TStringList;
    FTabContextMenu: TPopupMenu;
    FReopenClosedItem: TMenuItem;
    FTabHintWindow: THintWindow;
    FTabPreviewMenuItem: TMenuItem;
    FTabPreviewEnabled: Boolean;
    FTabPreviewTimer: TTimer;
    FTabPreviewForm: TForm;
    FTabPreviewImage: TImage;
    FTabPreviewTitle: TLabel;
    FTabPreviewPath: TLabel;
    FTabPreviewIndex: Integer;
    FTabPreviewStarted: Cardinal;
    FTabPreviewRequested: string;
    FHintTabIndex: Integer;
    FTrackingTabsMouseLeave: Boolean;
    FTabHintWatchTimer: TTimer;
    FWindowResizeTimer: TTimer;
    FTabFitTimer: TTimer;
    FTabFitPendingPage: TTabSheet;
    FTabFitRetryCount: Integer;
    FHoverCloseTabIndex: Integer;
    FCloseRestoreTab: TTabSheet; // aktiven Tab beim Schliessen eines anderen erhalten
    FCloseTargetTab: TTabSheet; // X-Schliessen ohne Aktivieren einer ungeladenen PDF
    FTabCloseInProgress: Boolean;
    FPressedCloseTab: TTabSheet;
    FDragTabIndex: Integer;
    FDragStartPoint: TPoint;
    FDraggingTab: Boolean;
    FDragTarget, FDragMouseX, FDragGrabX: Integer;
    FDragIgnoreUp: Boolean;
    FDragOffsets: array of Integer;
    FDragTimer: TTimer;
    FDragLastTick: UInt64;
    FDragBuffer: TBitmap;
    FHelpMainMenu: TMainMenu;
    FTrayPopup: TPopupMenu;
    FTrayMenuItem: TMenuItem;
    FWindowsStartMenuItem: TMenuItem;
    FStartMinimizedMenuItem: TMenuItem;
    FStartMinimized: Boolean;
    FStartupMinimizePending: Boolean;
    FTrayEnabled: Boolean;
    FTrayVisible: Boolean;
    FExitFromTray: Boolean;
    FOpenButton: TButton;
    FMainProgramButton: TButton;
    FTabSearchButton: TSpeedButton;
    FLocalTabSearchHotkeyRegistered: Boolean;
    FLocalTextSearchHotkeyRegistered: Boolean;
    FTabCountBadge: TPaintBox;
    FGlobalSearchForm: TPDFGlobalSearchForm;
    FLocalSearchOpen: Boolean;
    FTabSearchForm: TForm;
    FTabSearchEdit: TEdit;
    FTabSearchList: TListBox;
    FTabSearchHoverIndex: Integer;
    FLastNormalBounds: TRect;
    FRestoringWindowSettings: Boolean;
    FAddingPDF: Boolean;
    FMultiPDFLoadDepth: Integer;
    FMultiPDFLayoutPending: Boolean;
    FMultiPDFLastPDF: TPDFBrowserForm;
    FMultiPDFRecentPending: Boolean;
    FPendingExplorerFiles: TStringList;
    FExplorerBatchTimer: TTimer;
    FCreatedPDFForegroundTimer: TTimer;
    FDeferredActivePDF: TPDFBrowserForm;
    FActivationTimer: TTimer;
    FActivationChecks: Integer;
    FPendingPDFDisposals: TList;
    FPDFDisposalTimer: TTimer;
    FFirstPDFInitialized: Boolean;
    FInitialWindowOffscreen: Boolean;
    FInitialWindowBounds: TRect;
    FInitialWindowMaximized: Boolean;
    FRightPDFOverlay: TPanel;
    FSessionPrompted: Boolean;
    FSessionRestoreMode: Integer;
    FDefaultZoom, FLastPDFZoom, FDefaultLayout: Integer;
    FSessionMenu: TMenuItem;

    procedure DragTabTick(Sender: TObject);
    procedure FinishTabDrag(Commit: Boolean);
    procedure PaintTabDrag(ADestDC: HDC = 0);
    function TabDragBounds: TRect;
    procedure InvalidateTabDrag;
    procedure DrawTabBody(ACanvas: TCanvas; TabIndex: Integer;
      const Rect: TRect; Active, Floating: Boolean);

    function GlobalSearchOpen: Boolean;
    procedure SearchWindowChanged(Sender: TObject);
    procedure DesignClick(Sender: TObject);
    procedure ApplyViewerDesign;
    procedure UpdateIntegratedOptionsVisibility;
    procedure UpdateAutoClick(Sender: TObject);
    procedure UpdateManualClick(Sender: TObject);
    procedure UpdateStartupTick(Sender: TObject);
    procedure StartUpdateCheck(AManual: Boolean);
    procedure SplitButtonPopup(Sender: TObject);
    procedure SplitPopupCloseLeft(Sender: TObject);
    procedure SplitPopupCloseRight(Sender: TObject);
    procedure SplitPopupSwap(Sender: TObject);
    procedure ReplaceSplitPane(ANewTab: TTabSheet);
    procedure UpdateSplitMenuState;
    procedure SplitMenuClick(Sender: TObject);
    procedure VisualCompareClick(Sender: TObject);
    procedure StartSplit(ALeft, ARight: TTabSheet);
    procedure StopSplit;
    procedure SplitPaneClick(Sender: TObject);
    procedure SplitThumbClick(Sender: TObject);
    procedure SplitFocusTimerTick(Sender: TObject);
    procedure SplitSyncClick(Sender: TObject);
    procedure UpdateSplitSyncButtons;
    procedure CheckSplitSynchronization;
    procedure UpdateSplitBorders;
    procedure SetSplitPDFToolbars(APDF: TPDFBrowserForm; AShow: Boolean;
      var ATopWasVisible, ANavWasVisible: Boolean);
    function PDFInTab(ATab: TTabSheet): TPDFBrowserForm;
    procedure ChangeLanguageClick(Sender: TObject);
    procedure RefreshLanguage;
    procedure FillZoomCombos;
    procedure RememberLastZoom(Browser: TPDFBrowserForm);
    procedure PDFDisposalTimerTick(Sender: TObject);
    procedure ShowModernInfo(AAbout: Boolean; AMergeHelp: Boolean = False);
    procedure ShowAboutViewer(Sender: TObject);
    procedure PDFVerknuepfungClick(Sender: TObject);
    procedure ToggleTrayMode(Sender: TObject);
    procedure SessionModeClick(Sender: TObject);
    procedure SetSessionMode(Mode: Integer);
    procedure UpdateSessionMode;
    procedure ToggleWindowsStart(Sender: TObject);
    procedure ToggleStartMinimized(Sender: TObject);
    function IsWindowsStartEnabled: Boolean;
    procedure ApplyStartupMinimized(var Msg: TMessage); message WM_APP + 198;
    procedure RestoreFromTray(Sender: TObject);
    procedure ExitFromTray(Sender: TObject);
    procedure SetTrayIcon(AVisible: Boolean);
    procedure WMTrayCallback(var Msg: TMessage); message WM_APP + 195;
    procedure ShowViewerHelp(Sender: TObject);
    procedure UpdateWelcomeView;
    procedure WelcomeResize(Sender: TObject);
    procedure LoadRecentPDFs;
    procedure SaveRecentPDFs;
    procedure RememberRecentPDF(const AFileName: string);
    procedure RefreshRecentPDFList;
    procedure LoadRecentThumbnail(const AFileName: string; AImage: TImage);
    function RecentPDFPageCount(const AFileName: string): Integer;
    procedure CleanupRecentThumbnails(const AClearAll: Boolean);
    procedure RecentPDFClick(Sender: TObject);
    procedure RecentPDFContext(Sender: TObject; MousePos: TPoint;
      var Handled: Boolean);
    procedure RecentPDFRemove(Sender: TObject);
    procedure RecentPDFShowFolder(Sender: TObject);
    procedure RecentPDFClear(Sender: TObject);
    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;

    procedure TabsWindowProc(var Msg: TMessage);
    procedure WMViewerActivate(var Msg: TWMActivate); message WM_ACTIVATE;
    procedure WMViewerHotKey(var Msg: TMessage); message WM_HOTKEY;
    procedure UpdateEmptyTabStrip;
    procedure PositionTabActions;
    procedure TabArrowClick(Sender: TObject);
    procedure TabsResized(Sender: TObject);
    procedure SplitHostResized(Sender: TObject);
    procedure EmptyTabStripMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure TabContextPopup(Sender: TObject);
    procedure LoadClosedPDFs;
    procedure SaveClosedPDFs;
    procedure UpdateClosedPDFHistory(const AFileName: string; AAdd: Boolean);
    procedure WMRestoreSession(var Msg: TMessage); message WM_APP + 211;
    procedure WriteWorkspace(const APath, AName: string; ASession: Boolean);
    procedure LoadWorkspace;
    procedure SaveWorkspace;
    procedure OpenWorkspaceClick(Sender: TObject);
    procedure ManageWorkspacesClick(Sender: TObject);
    procedure WorkspaceListDblClick(Sender: TObject);
    procedure OpenWorkspaceFile(const APath: string);
    function WorkspaceFolder: string;
    procedure SaveWorkspaceClick(Sender: TObject);
    procedure ReopenLastClosedPDF(Sender: TObject);
    procedure ReopenSelectedClosedPDF(Sender: TObject);
    procedure ActivationTimerTick(Sender: TObject);
    procedure ExplorerBatchTimerTick(Sender: TObject);
    procedure CreatedPDFForegroundTimerTick(Sender: TObject);
    procedure QueueCreatedPDFForeground;
    procedure RestoreInitialWindow;
    procedure BringViewerToForeground;
    procedure WMOpenQueuedPDF(var Msg: TMessage); message WM_APP + 192;
    procedure WMLoadActivePDF(var Msg: TMessage); message WM_APP + 193;
    procedure OpenPDFClick(Sender: TObject);
    procedure ReloadActivePDFClick(Sender: TObject);
    procedure OpenMainProgramClick(Sender: TObject);
    procedure UpdateTabCount;
    procedure PaintTabCountBadge(Sender: TObject);
    procedure GlobalSearchClick(Sender: TObject);
    procedure MergePDFClick(Sender: TObject);
    procedure LocalSearchMenuClick(Sender: TObject);
    procedure EditMenuClick(Sender: TObject);
    procedure TabSearchClick(Sender: TObject);
    procedure TabSearchChanged(Sender: TObject);
    procedure TabSearchChoose(Sender: TObject);
    procedure TabSearchListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure TabSearchListMouseLeave(Sender: TObject);
    procedure TabSearchListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure SetTabSearchHover(Index: Integer);
    procedure TabSearchListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure TabSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TabSearchDeactivate(Sender: TObject);
    procedure TabsFormClose(Sender: TObject; var Action: TCloseAction);
    procedure ClearAllPDFTabs;
    function ConfirmCloseUnsavedPDFs(AOnlyActive: Boolean): Boolean;
    procedure ApplyShownWindowSettings(var Msg: TMessage); message WM_APP + 194;
    procedure TabsFormShow(Sender: TObject);
    procedure LoadWindowSettings;
    procedure SaveWindowSettings;
    procedure RememberNormalBounds;
    procedure HomeMenuClick(Sender: TObject);
    procedure CloseActive(Sender: TObject);
    procedure CloseTabAt(AIndex: Integer);
    function ThumbDropOnTab(Sender: TObject; const P: TPoint; const Pages: TArray<Integer>): Boolean;
    function TabCloseRect(AIndex: Integer): TRect;
    procedure ViewerKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ToggleFullScreen;
    procedure WMRefreshAfterFullScreen(var Msg: TMessage); message WM_APP + 210;
    procedure WMCopyData(var Msg: TWMCopyData); message WM_COPYDATA;
    function IsShortCut(var Message: TWMKey): Boolean; override;
    procedure CMDialogKey(var Message: TCMDialogKey); message CM_DIALOGKEY;
    procedure CreateParams(var Params: TCreateParams); override;
    procedure AlignHelpMenuRight;
    procedure WMInitMenu(var Msg: TMessage); message WM_INITMENU;
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure HideAllAttachmentWindows;
    procedure RefreshAttachmentPositions;
    procedure TabsChange(Sender: TObject);
    procedure TabsChanging(Sender: TObject; var AllowChange: Boolean);
    procedure TabsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure TabsMouseLeave(Sender: TObject);
    procedure TabHintWatchTimerTick(Sender: TObject);
    procedure HideTabHint;
    procedure TabPreviewMenuClick(Sender: TObject);
    procedure TabPreviewTimerTick(Sender: TObject);
    procedure HideTabPreview;
    procedure DrawPDFTab(Control: TCustomTabControl; TabIndex: Integer;
      const Rect: TRect; Active: Boolean);

    procedure WindowMoved(var Msg: TWMMove); message WM_MOVE;
    procedure WindowSized(var Msg: TWMSize); message WM_SIZE;
    procedure WindowResizeSettled(Sender: TObject);
    procedure TabFitTimerTick(Sender: TObject);
    procedure TabMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure LoadSelectedPDF;
    procedure TabDoubleClick(Sender: TObject);
    procedure TabMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
  public
    procedure ShowPDFMergeHelp;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure BeginMultiPDFLoad;
    procedure EndMultiPDFLoad;
    procedure AddPDF(APDF: TPDFBrowserForm);
    procedure AddAttachmentPDF(APDF: TPDFBrowserForm; ASource: TPDFBrowserForm);
    procedure ActivatePDF(APDF: TPDFBrowserForm; APostLoad: Boolean = True);
    procedure ShowCreatedPDFInForeground;
    function PrepareHiddenStartup: Boolean;
    procedure GetOpenPDFFileNames(AFiles: TStrings);
    procedure FinishStartupDocumentOpen;
    function ActivateExistingPDF(const AFileName: string): Boolean;
  end;

type
  TPDFTabAttachmentsProc = procedure(const AFileName: string;
    APDF: TPDFBrowserForm);

var
  PDFTabsWindow: TPDFTabsForm;
  PDFTabAttachmentsInitializer: TPDFTabAttachmentsProc;
  // True nur bei einem eigenstaendigen Explorer-Start mit PDF-Parametern.
  PDFTabsExplorerOnlyProcess: Boolean = False;
  // Hauptfenster explizit im Explorer-Prozess geöffnet?
  PDFTabsMainFormWasShown: Boolean = False;

procedure ShowEmptyPDFViewer;
procedure ShowPDFInTabs(APDF: TPDFBrowserForm);
function IsSupportedViewerFile(const AFileName: string): Boolean;
function ActivateExistingPortableViewer: Boolean;
function SendPDFToExistingTabs(const AFileName: string): Boolean;
function SendPDFToExternalTabs(const AFileName: string): Boolean;
procedure ActivateExternalCreatedPDFViewer;
function ActivateRunningMainProgram: Boolean;
procedure MarkMainProgramWindow(Wnd: HWND);

var
  PDFTabsShowMainForm: TNotifyEvent = nil;

implementation


uses
  uPDFAttachmentTemp;

{$R ViewerStartbild.res}

// Das PDF-Formular muss nicht Controls[0] sein (z.B. bei Overlays).
function WorkspaceBrowserInTab(ATab: TTabSheet): TPDFBrowserForm;
var
  K: Integer;
begin
  Result := nil;
  if ATab = nil then Exit;
  for K := 0 to ATab.ControlCount - 1 do
    if ATab.Controls[K] is TPDFBrowserForm then
    begin
      Result := TPDFBrowserForm(ATab.Controls[K]);
      Exit;
    end;
end;

procedure TTabChevronButton.Paint;
var
  CX, CY, DX, DY: Integer;
  P: array[0..2] of TPoint;
  BackgroundColor, ArrowColor: TColor;
  BG, FG: COLORREF;
begin
  // Hintergrund und Pfeil gemeinsam ohne designabhängigen Hover-Effekt zeichnen.
  BackgroundColor := clBtnFace;
  if Parent is TPanel then
    BackgroundColor := TPanel(Parent).Color;
  ArrowColor := Font.Color;
  if not Enabled then
    ArrowColor := clGrayText;
  if Enabled and MouseInControl then
  begin
    BG := ColorToRGB(BackgroundColor);
    FG := ColorToRGB(ArrowColor);
    BackgroundColor := RGB((7 * GetRValue(BG) + GetRValue(FG)) div 8,
      (7 * GetGValue(BG) + GetGValue(FG)) div 8,
      (7 * GetBValue(BG) + GetBValue(FG)) div 8);
  end;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := BackgroundColor;
  Canvas.FillRect(Rect(0, 0, Width, Height));
  // Geometrische Mitte statt der Grundlinie eines Schriftzeichens.
  CX := (Width - 1) div 2;
  CY := (Height - 1) div 2;
  DX := Max(2, MulDiv(Width, 2, 21));
  DY := Max(3, MulDiv(Width, 3, 21));
  if PointsRight then
  begin
    P[0] := Point(CX - DX, CY - DY);
    P[1] := Point(CX + DX, CY);
    P[2] := Point(CX - DX, CY + DY);
  end
  else
  begin
    P[0] := Point(CX + DX, CY - DY);
    P[1] := Point(CX - DX, CY);
    P[2] := Point(CX + DX, CY + DY);
  end;
  Canvas.Pen.Style := psSolid;
  Canvas.Pen.Mode := pmCopy;
  Canvas.Pen.Width := Max(1, MulDiv(Width, 2, 21));
  Canvas.Pen.Color := ArrowColor;
  Canvas.Polyline(P);
end;

procedure TOutlinedSplitButton.WndProc(var Message: TMessage);
var
  DC: HDC;
  Brush: HBRUSH;
  R: TRect;
  I: Integer;
begin
  inherited WndProc(Message);
  if (Message.Msg = WM_PAINT) or (Message.Msg = WM_NCPAINT) then
  begin
    if not HandleAllocated then Exit;
    DC := GetWindowDC(Handle);
    if DC = 0 then Exit;
    try
      R := Rect(0, 0, Width, Height);
      Brush := CreateSolidBrush(RGB(255, 165, 0));
      try
        // Vier Pixel breiter, orangefarbener Rahmen.
        for I := 1 to 4 do
        begin
          Winapi.Windows.FrameRect(DC, R, Brush);
          InflateRect(R, -1, -1);
        end;
      finally
        DeleteObject(Brush);
      end;
    finally
      ReleaseDC(Handle, DC);
    end;
  end;
end;

// Such-, Sortier- und Vorschaufunktionen des Arbeitsbereich-Managers.
type
  TWorkspaceEntry = record
    DisplayName, FilePath: string;
    SavedAt: TDateTime;
    PDFCount: Integer;
  end;

  TWorkspaceListController = class
  public
    List: TListView;
    Search: TEdit;
    OwnerForm: TForm;
    DesignIndex: Integer;
    SortColumn: Integer;
    SortAscending: Boolean;
    Entries: array of TWorkspaceEntry;
    LastDateWidth, LastPDFWidth: Integer;
    procedure ResizeColumns(Sender: TObject);
    procedure CheckColumnWidths(Sender: TObject);
    procedure Refresh;
    procedure SearchChanged(Sender: TObject);
    procedure ColumnClicked(Sender: TObject; Column: TListColumn);
    procedure ShowContents(Sender: TObject);
    procedure ContentsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  end;

procedure TWorkspaceListController.ResizeColumns(Sender: TObject);
var
  AvailableWidth, NameWidth: Integer;
begin
  if (List = nil) or (List.Columns.Count < 3) then Exit;
  // Die beiden rechten Spalten behalten ihre DPI-skalierten Breiten.
  // Platz fuer die vertikale Scrollleiste einplanen, damit keine
  // horizontale Scrollleiste durch Rundungsdifferenzen entsteht.
  AvailableWidth := List.ClientWidth - GetSystemMetrics(SM_CXVSCROLL) - 4;
  NameWidth := AvailableWidth - List.Columns[1].Width - List.Columns[2].Width;
  if NameWidth < 80 then NameWidth := 80;
  if List.Columns[0].Width <> NameWidth then
    List.Columns[0].Width := NameWidth;
end;

procedure TWorkspaceListController.CheckColumnWidths(Sender: TObject);
var
  Ini: TIniFile;
begin
  if (List = nil) or (List.Columns.Count < 3) then Exit;
  // Mindestbreiten auch nach manuellem Ziehen der Spaltentrenner erzwingen.
  // Die Werte sind DPI-skaliert und lassen Ueberschriften und Daten lesbar.
  if List.Columns[1].Width < MulDiv(150, List.CurrentPPI, 96) then
    List.Columns[1].Width := MulDiv(150, List.CurrentPPI, 96);
  if List.Columns[2].Width < MulDiv(115, List.CurrentPPI, 96) then
    List.Columns[2].Width := MulDiv(115, List.CurrentPPI, 96);
  // Die Spalten 1 und 2 duerfen vom Benutzer ueber den Header veraendert
  // werden. Bei Aenderung passt sich ausschliesslich die Namensspalte an.
  if (LastDateWidth <> List.Columns[1].Width) or
     (LastPDFWidth <> List.Columns[2].Width) then
  begin
    LastDateWidth := List.Columns[1].Width;
    LastPDFWidth := List.Columns[2].Width;
    ResizeColumns(List);
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      Ini.WriteInteger('Arbeitsbereiche', 'DateColumnWidth', LastDateWidth);
      Ini.WriteInteger('Arbeitsbereiche', 'ContainedFilesColumnWidth', LastPDFWidth);
    finally
      Ini.Free;
    end;
  end;
end;

procedure TWorkspaceListController.Refresh;
var
  Indices: array of Integer;
  I, J, Tmp, C: Integer;
  Item: TListItem;
  SelectedFile: string;
  SelectedFiles: TStringList;
  Match: Boolean;
begin
  SelectedFiles := TStringList.Create;
  try
  for I := 0 to List.Items.Count - 1 do
    if List.Items[I].Selected and (List.Items[I].SubItems.Count > 2) then
      SelectedFiles.Add(List.Items[I].SubItems[2]);
  SelectedFile := '';
  if (List.Selected <> nil) and (List.Selected.SubItems.Count > 2) then
    SelectedFile := List.Selected.SubItems[2];
  // Die Einträge wurden bereits durch ReloadList aus den vorhandenen
  // Arbeitsbereichsdateien geladen. Hier nur die Anzeige sortieren/filtern:
  // ein erneutes Einlesen mit anderem INI-Schema würde die Liste leeren.
  SetLength(Indices, Length(Entries));
  C := 0;
  for I := 0 to High(Entries) do
  begin
    Match := (Search = nil) or
      (Pos(AnsiLowerCase(Trim(Search.Text)),
       AnsiLowerCase(Entries[I].DisplayName)) > 0);
    if Match then
    begin
      Indices[C] := I;
      Inc(C);
    end;
  end;
  SetLength(Indices, C);
  for I := 0 to C - 2 do
    for J := I + 1 to C - 1 do
    begin
      case SortColumn of
        0: Tmp := CompareText(Entries[Indices[I]].DisplayName, Entries[Indices[J]].DisplayName);
        2: Tmp := Entries[Indices[I]].PDFCount - Entries[Indices[J]].PDFCount;
      else
        if Entries[Indices[I]].SavedAt < Entries[Indices[J]].SavedAt then Tmp := -1
        else if Entries[Indices[I]].SavedAt > Entries[Indices[J]].SavedAt then Tmp := 1
        else Tmp := CompareText(Entries[Indices[I]].DisplayName, Entries[Indices[J]].DisplayName);
      end;
      if not SortAscending then Tmp := -Tmp;
      if Tmp > 0 then
      begin
        Tmp := Indices[I]; Indices[I] := Indices[J]; Indices[J] := Tmp;
      end;
    end;
  List.Items.BeginUpdate;
  try
    List.Items.Clear;
    for I := 0 to C - 1 do
    begin
      Item := List.Items.Add;
      Item.Caption := Entries[Indices[I]].DisplayName;
      if Entries[Indices[I]].SavedAt > 0 then
        Item.SubItems.Add(FormatDateTime('dd.mm.yyyy hh:nn', Entries[Indices[I]].SavedAt))
      else
        Item.SubItems.Add('–');
      Item.SubItems.Add(IntToStr(Entries[Indices[I]].PDFCount));
      Item.SubItems.Add(Entries[Indices[I]].FilePath);
      if SelectedFiles.IndexOf(Entries[Indices[I]].FilePath) >= 0 then
        Item.Selected := True;
    end;
    if (List.Selected = nil) and (List.Items.Count > 0) then
      List.Selected := List.Items[0];
  finally
    List.Items.EndUpdate;
  end;
  finally
    SelectedFiles.Free;
  end;
end;

procedure TWorkspaceListController.SearchChanged(Sender: TObject);
var
  I: Integer;
  Item: TListItem;
  Filter, SelectedFile: string;
  SelectedFiles: TStringList;
begin
  SelectedFiles := TStringList.Create;
  try
  for I := 0 to List.Items.Count - 1 do
    if List.Items[I].Selected and (List.Items[I].SubItems.Count > 2) then
      SelectedFiles.Add(List.Items[I].SubItems[2]);
  // Nur die sichtbaren Einträge filtern. Der vollständige Datenbestand
  // in Entries bleibt bei Eingabe und Löschen des Suchtexts erhalten.
  Filter := AnsiLowerCase(Trim(Search.Text));
  SelectedFile := '';
  if (List.Selected <> nil) and (List.Selected.SubItems.Count > 2) then
    SelectedFile := List.Selected.SubItems[2];
  List.Items.BeginUpdate;
  try
    List.Items.Clear;
    for I := 0 to High(Entries) do
    begin
      if (Filter <> '') and
         (Pos(Filter, AnsiLowerCase(Entries[I].DisplayName)) = 0) then
        Continue;
      Item := List.Items.Add;
      Item.Caption := Entries[I].DisplayName;
      if Entries[I].SavedAt > 0 then
        Item.SubItems.Add(FormatDateTime('dd.mm.yyyy hh:nn', Entries[I].SavedAt))
      else
        Item.SubItems.Add('–');
      Item.SubItems.Add(IntToStr(Entries[I].PDFCount));
      Item.SubItems.Add(Entries[I].FilePath);
      if SelectedFiles.IndexOf(Entries[I].FilePath) >= 0 then
        Item.Selected := True;
    end;
    if (List.Selected = nil) and (List.Items.Count > 0) then
      List.Selected := List.Items[0];
  finally
    List.Items.EndUpdate;
  end;
  finally
    SelectedFiles.Free;
  end;
end;

function CompareWorkspaceListItems(Item1, Item2: TListItem; Data: Integer): Integer;
var
  A, B: string;
  Col: Integer;
begin
  Col := Abs(Data) - 1;
  case Col of
    0: begin A := Item1.Caption; B := Item2.Caption; end;
    2: begin
      Result := StrToIntDef(Item1.SubItems[1], 0) -
                StrToIntDef(Item2.SubItems[1], 0);
      if Data < 0 then Result := -Result;
      Exit;
    end;
  else
    begin
      A := Item1.SubItems[0];
      B := Item2.SubItems[0];
      // dd.mm.yyyy hh:nn -> yyyymmddhhnn
      if Length(A) >= 16 then A := Copy(A, 7, 4) + Copy(A, 4, 2) +
        Copy(A, 1, 2) + Copy(A, 12, 2) + Copy(A, 15, 2);
      if Length(B) >= 16 then B := Copy(B, 7, 4) + Copy(B, 4, 2) +
        Copy(B, 1, 2) + Copy(B, 12, 2) + Copy(B, 15, 2);
    end;
  end;
  Result := CompareText(A, B);
  if Data < 0 then Result := -Result;
end;

procedure TWorkspaceListController.ColumnClicked(Sender: TObject; Column: TListColumn);
begin
  if SortColumn = Column.Index then
    SortAscending := not SortAscending
  else
  begin
    SortColumn := Column.Index;
    SortAscending := Column.Index = 0;
  end;
  // Sortierung dauerhaft in der bereits vorhandenen Viewer-INI speichern.
  with TIniFile.Create(ViewerIniFileName) do
  try
    WriteInteger('Arbeitsbereiche', 'SortColumn', SortColumn);
    WriteBool('Arbeitsbereiche', 'SortAscending', SortAscending);
  finally
    Free;
  end;
  // Bereits sichtbare ListView-Einträge direkt sortieren.
  // Kein Clear/Neuaufbau: die Einträge bleiben bei jedem Spaltenklick erhalten.
  if SortAscending then
    List.CustomSort(@CompareWorkspaceListItems, SortColumn + 1)
  else
    List.CustomSort(@CompareWorkspaceListItems, -(SortColumn + 1));
end;

procedure TWorkspaceListController.ContentsKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    if Sender is TCustomForm then
      TCustomForm(Sender).ModalResult := mrCancel;
    Key := 0;
  end;
end;

procedure TWorkspaceListController.ShowContents(Sender: TObject);
var
  Dialog: TForm;
  Memo: TMemo;
  CloseButton: TButton;
  Ini: TIniFile;
  I, Count: Integer;
  S, FilePath: string;
begin
  Count := 0;
  for I := 0 to List.Items.Count - 1 do
    if List.Items[I].Selected then Inc(Count);
  if Count <> 1 then Exit;
  if (List.Selected = nil) or (List.Selected.SubItems.Count < 3) then Exit;
  FilePath := List.Selected.SubItems[2];
  if not FileExists(FilePath) then Exit;
  Dialog := TForm.CreateNew(OwnerForm);
  try
    Dialog.Caption := Tr('Inhalt anzeigen...');
    Dialog.KeyPreview := True;
    Dialog.OnKeyDown := ContentsKeyDown;
    Dialog.Position := poOwnerFormCenter;
    Dialog.BorderStyle := bsSizeable;
    Dialog.Font.Name := 'Segoe UI';
    Dialog.Font.Size := 10;
    Dialog.ClientWidth := MulDiv(660, OwnerForm.CurrentPPI, 96);
    Dialog.ClientHeight := MulDiv(390, OwnerForm.CurrentPPI, 96);
    case DesignIndex of
      1: Dialog.Color := RGB(249,251,254);
      3: Dialog.Color := RGB(232,232,232);
      6: Dialog.Color := RGB(231,234,237);
      5: Dialog.Color := RGB(220,233,247);
    else Dialog.Color := clWhite;
    end;
    Memo := TMemo.Create(Dialog);
    Memo.Parent := Dialog;
    Memo.Align := alClient;
    Memo.ReadOnly := True;
    Memo.ScrollBars := ssBoth;
    Memo.WordWrap := False;
    Memo.Font.Name := 'Segoe UI';
    Memo.Font.Size := 10;
    // Auch die Dateipfadanzeige im Inhaltsdialog an das gewählte Design anpassen.
    case DesignIndex of
      1: begin Memo.Color := RGB(249,251,254); Memo.Font.Color := RGB(35,48,65); end;
      3: begin Memo.Color := RGB(232,232,232); Memo.Font.Color := clBlack; end;
      6: begin Memo.Color := RGB(242,244,246); Memo.Font.Color := RGB(49,57,65); end;
      5: begin Memo.Color := RGB(220,233,247); Memo.Font.Color := RGB(24,55,88); end;
    else begin Memo.Color := clWindow; Memo.Font.Color := clWindowText; end;
    end;
    Ini := TIniFile.Create(FilePath);
    try
      Count := Ini.ReadInteger('PDFs', 'Count', 0);
      if Count > 200 then Count := 200;
      if Count < 0 then Count := 0;
      for I := 1 to Count do
      begin
        S := Ini.ReadString('PDFs', 'File' + IntToStr(I), '');
        if S <> '' then Memo.Lines.Add(S);
      end;
    finally
      Ini.Free;
    end;
    CloseButton := TPDFDesignButton.Create(Dialog);
    CloseButton.Parent := Dialog;
    TPDFDesignButton(CloseButton).SetDesign(DesignIndex);
    CloseButton.Align := alBottom;
    CloseButton.Height := MulDiv(42, OwnerForm.CurrentPPI, 96);
    CloseButton.Caption := Tr('Schließen');
    CloseButton.ModalResult := mrOk;
    CloseButton.Cancel := True;
    Dialog.ShowModal;
  finally
    Dialog.Free;
  end;
end;

// Arbeitsbereich-Dialoge mit eigenen DPI-gerechten Abmessungen statt
// der festen Groessen der Standard-InputQuery/MessageDlg-Fenster.
function WorkspaceDialog(AOwner: TForm; const ATitle, AText: string;
  AConfirm: Boolean; AInput: Boolean; var AValue: string; ADesign: Integer;
  AAlwaysAsk: PBoolean = nil): Integer;
var
  Dialog: TForm;
  Heading, Info: TLabel;
  AlwaysAsk: TCheckBox;
  Edit: TEdit;
  AcceptButton, CancelButton: TButton;
  D, Margin, Gap, ContentW, TextH, ButtonW, ButtonH, Y, TotalW: Integer;
  R: TRect;
  Flags: Cardinal;
  S: string;
  BackColor, ForeColor: TColor;
begin
  Result := mrCancel;
  Dialog := TForm.CreateNew(AOwner);
  try
    D := AOwner.CurrentPPI;
    if D < 96 then D := 96;
    Dialog.Scaled := False; // Alle Abmessungen werden genau einmal mit D skaliert.
    Dialog.BorderStyle := bsDialog;
    Dialog.BorderIcons := [biSystemMenu];
    Dialog.Position := poOwnerFormCenter;
    Dialog.Caption := Tr(ATitle);
    Dialog.Font.Name := 'Segoe UI';
    Dialog.Font.Size := 11;
    case ADesign of
      1: begin BackColor := RGB(249,251,254); ForeColor := RGB(35,48,65); end;
      3: begin BackColor := RGB(232,232,232); ForeColor := clBlack; end;
      6: begin BackColor := RGB(231,234,237); ForeColor := RGB(49,57,65); end;
      5: begin BackColor := RGB(220,233,247); ForeColor := RGB(24,55,88); end;
    else begin BackColor := clWhite; ForeColor := clWindowText; end;
    end;
    Dialog.Color := BackColor;
    Dialog.Font.Color := ForeColor;
    Margin := MulDiv(24, D, 96);
    Gap := MulDiv(14, D, 96);
    ContentW := MulDiv(460, D, 96);
    TotalW := ContentW + 2 * Margin;
    Dialog.ClientWidth := TotalW;

    Heading := TLabel.Create(Dialog);
    Heading.Parent := Dialog;
    Heading.SetBounds(Margin, Margin, ContentW, MulDiv(32, D, 96));
    Heading.AutoSize := False;
    Heading.Font.Name := 'Segoe UI Semibold';
    Heading.Font.Size := 15;
    Heading.Caption := Tr(ATitle);
    Heading.Font.Color := ForeColor;

    Info := TLabel.Create(Dialog);
    Info.Parent := Dialog;
    Info.AutoSize := False;
    Info.WordWrap := True;
    Info.Font.Size := 11;
    Info.Caption := Tr(AText);
    Info.Font.Color := ForeColor;
    Dialog.Canvas.Font.Assign(Info.Font);
    R := Rect(0, 0, ContentW, 0);
    Flags := DT_WORDBREAK or DT_CALCRECT or DT_NOPREFIX;
    S := Info.Caption;
    DrawText(Dialog.Canvas.Handle, PChar(S), Length(S), R, Flags);
    TextH := R.Bottom - R.Top + MulDiv(6, D, 96);
    if TextH < MulDiv(36, D, 96) then TextH := MulDiv(36, D, 96);
    Info.SetBounds(Margin, Heading.Top + Heading.Height + Gap,
      ContentW, TextH);
    Y := Info.Top + Info.Height + Gap;

    Edit := nil;
    if AInput then
    begin
      Edit := TEdit.Create(Dialog);
      Edit.Parent := Dialog;
      Edit.Font.Size := 11;
      if ADesign = 1 then
      begin
        Edit.Color := RGB(249,251,254);
        Edit.Font.Color := RGB(35,48,65);
      end;
      Edit.SetBounds(Margin, Y, ContentW, MulDiv(36, D, 96));
      Edit.Text := AValue;
      Y := Edit.Top + Edit.Height + Gap;
    end;

    AlwaysAsk := nil;
    if AAlwaysAsk <> nil then
    begin
      AlwaysAsk := TCheckBox.Create(Dialog);
      AlwaysAsk.Parent := Dialog;
      AlwaysAsk.Caption := Tr('Immer nachfragen');
      AlwaysAsk.Checked := AAlwaysAsk^;
      AlwaysAsk.SetBounds(Margin, Y, ContentW, MulDiv(30, D, 96));
      Y := AlwaysAsk.Top + AlwaysAsk.Height + Gap;
    end;

    ButtonW := MulDiv(118, D, 96);
    ButtonH := MulDiv(38, D, 96);
    Dialog.ClientHeight := Y + ButtonH + Margin;
    AcceptButton := TPDFDesignButton.Create(Dialog);
    AcceptButton.Parent := Dialog;
    // Primäre Aktion links, alternative Aktion rechts (übliche Dialogreihenfolge).
    AcceptButton.SetBounds(TotalW - Margin - 2 * ButtonW - Gap,
      Y, ButtonW, ButtonH);
    if AConfirm then AcceptButton.Caption := Tr('Ja')
    else if AInput then AcceptButton.Caption := 'OK'
    else AcceptButton.Caption := 'OK';
    if AConfirm then AcceptButton.ModalResult := mrYes
    else AcceptButton.ModalResult := mrOk;
    AcceptButton.Default := not AConfirm;
    // ESC schliesst reine Hinweisdialoge wie ein Klick auf OK.
    // Bei Eingabe- und Bestaetigungsdialogen bleibt Abbrechen/Nein erhalten.
    AcceptButton.Cancel := not (AConfirm or AInput);
    TPDFDesignButton(AcceptButton).SetDesign(ADesign);

    if AConfirm or AInput then
    begin
      CancelButton := TPDFDesignButton.Create(Dialog);
      CancelButton.Parent := Dialog;
      CancelButton.SetBounds(AcceptButton.Left + ButtonW + Gap,
        Y, ButtonW, ButtonH);
      if AConfirm then CancelButton.Caption := Tr('Nein')
      else CancelButton.Caption := Tr('Abbrechen');
      if AConfirm then CancelButton.ModalResult := mrNo
      else CancelButton.ModalResult := mrCancel;
      CancelButton.Cancel := True;
      CancelButton.Default := AConfirm;
      TPDFDesignButton(CancelButton).SetDesign(ADesign);
    end;
    if AInput then Dialog.ActiveControl := Edit
    else if AConfirm then Dialog.ActiveControl := CancelButton
    else Dialog.ActiveControl := AcceptButton;
    Result := Dialog.ShowModal;
    if AlwaysAsk <> nil then AAlwaysAsk^ := AlwaysAsk.Checked;
    if AInput and (Result = mrOk) then AValue := Edit.Text;
  finally
    Dialog.Free;
  end;
end;


// Im Installationsordner von FreePDF64 werden die eigenständigen
// Viewer-Optionen ausgeblendet; außerhalb bleibt alles unverändert.
function RunningAlongsideFreePDF64: Boolean;
begin
  Result := FileExists(IncludeTrailingPathDelimiter(
    ExtractFilePath(ParamStr(0))) + 'FreePDF64.exe');
end;


const
  LOCAL_TAB_SEARCH_HOTKEY_ID = $5A71;
  LOCAL_TEXT_SEARCH_HOTKEY_ID = $5A72;
  PDFTabWindowMarker = 'FreePDF64.Portable.PDFTabs.Window.v1';
  PDFTabMessageId = $46504450;
  PDFCreatedMessageId = $46504451;
  MainProgramWindowMarker = 'FreePDF64.MainProgram.Window.v1';

function FindMainWindowCallback(Wnd: HWND; Data: LPARAM): BOOL; stdcall;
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
  EnumWindows(@FindMainWindowCallback, LPARAM(@Wnd));
  Result := (Wnd <> 0) and IsWindow(Wnd);
  if not Result then
    Exit;

  // Dem Hauptprogramm die Vordergrundaktivierung gestatten.
  // Die eigentliche Aktivierung erfolgt in dessen Nachrichten-Thread.
  TargetPID := 0;
  GetWindowThreadProcessId(Wnd, @TargetPID);
  if TargetPID <> 0 then
    AllowSetForegroundWindow(TargetPID);
  PostMessage(Wnd, WM_APP + 194, 0, 0);
end;

procedure MarkMainProgramWindow(Wnd: HWND);
begin
  if Wnd <> 0 then
    SetProp(Wnd, PChar(MainProgramWindowMarker), THandle(1));
end;


function FindTabsWindowCallback(Wnd: HWND; Data: LPARAM): BOOL; stdcall;
begin
  Result := True;
  if GetProp(Wnd, PChar(PDFTabWindowMarker)) <> 0 then
  begin
    PPointer(Data)^ := Pointer(Wnd);
    Result := False;
  end;
end;

type
  PExternalPDFWindowSearch = ^TExternalPDFWindowSearch;
  TExternalPDFWindowSearch = record
    Wnd: HWND;
    CurrentPID: DWORD;
  end;

function FindExternalTabsWindowCallback(Wnd: HWND; Data: LPARAM): BOOL; stdcall;
var
  Search: PExternalPDFWindowSearch;
  PID: DWORD;
begin
  Result := True;
  Search := PExternalPDFWindowSearch(Data);
  if GetProp(Wnd, PChar(PDFTabWindowMarker)) = 0 then Exit;
  PID := 0;
  GetWindowThreadProcessId(Wnd, @PID);
  if (PID <> 0) and (PID <> Search^.CurrentPID) then
  begin
    Search^.Wnd := Wnd;
    Result := False;
  end;
end;

function SendPDFToExternalTabs(const AFileName: string): Boolean;
var
  Search: TExternalPDFWindowSearch;
  Data: TCopyDataStruct;
  Path: string;
  Reply: DWORD_PTR;
  TargetPID: DWORD;
begin
  Result := False;
  Search.Wnd := 0;
  Search.CurrentPID := GetCurrentProcessId;
  EnumWindows(@FindExternalTabsWindowCallback, LPARAM(@Search));
  if (Search.Wnd = 0) or not IsWindow(Search.Wnd) then Exit;
  Path := ExpandFileName(AFileName);
  if not FileExists(Path) then Exit;
  Data.dwData := PDFCreatedMessageId;
  Data.cbData := (Length(Path) + 1) * SizeOf(Char);
  Data.lpData := PChar(Path);
  TargetPID := 0;
  GetWindowThreadProcessId(Search.Wnd, @TargetPID);
  if TargetPID <> 0 then AllowSetForegroundWindow(TargetPID);
  // Bei der PDF-Erstellung erst NACH Abschluss aller Hauptfenster-
  // Aktualisierungen aktivieren, sonst holt FreePDF64 sich den Fokus zurueck.
  Reply := 0;
  Result := (SendMessageTimeout(Search.Wnd, WM_COPYDATA, 0,
    LPARAM(@Data), SMTO_ABORTIFHUNG or SMTO_BLOCK, 4000, @Reply) <> 0)
    and (Reply = 1);
end;

procedure ActivateExternalCreatedPDFViewer;
var
  Search: TExternalPDFWindowSearch;
begin
  Search.Wnd := 0;
  Search.CurrentPID := GetCurrentProcessId;
  EnumWindows(@FindExternalTabsWindowCallback, LPARAM(@Search));
  if (Search.Wnd = 0) or not IsWindow(Search.Wnd) then Exit;
  if IsIconic(Search.Wnd) then ShowWindow(Search.Wnd, SW_RESTORE);
  SetWindowPos(Search.Wnd, HWND_TOPMOST, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  SetWindowPos(Search.Wnd, HWND_NOTOPMOST, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  SetForegroundWindow(Search.Wnd);
end;

function ActivateExistingPortableViewer: Boolean;
var
  Wnd: HWND;
  TargetPID: DWORD;
begin
  Wnd := 0;
  EnumWindows(@FindTabsWindowCallback, LPARAM(@Wnd));
  Result := (Wnd <> 0) and IsWindow(Wnd);
  if not Result then Exit;
  TargetPID := 0;
  GetWindowThreadProcessId(Wnd, @TargetPID);
  if TargetPID <> 0 then AllowSetForegroundWindow(TargetPID);
  ShowWindow(Wnd, SW_RESTORE);
  SetForegroundWindow(Wnd);
end;

function SendPDFToExistingTabs(const AFileName: string): Boolean;
var
  Wnd: HWND;
  Data: TCopyDataStruct;
  Path: string;
  Reply: DWORD_PTR;
begin
  Result := False;
  Wnd := 0;
  EnumWindows(@FindTabsWindowCallback, LPARAM(@Wnd));
  if Wnd = 0 then Exit;
  Path := ExpandFileName(AFileName);
  Data.dwData := PDFTabMessageId;
  Data.cbData := (Length(Path) + 1) * SizeOf(Char);
  Data.lpData := PChar(Path);
  Reply := 0;
  Result := SendMessageTimeout(Wnd, WM_COPYDATA, 0, LPARAM(@Data),
    SMTO_ABORTIFHUNG or SMTO_BLOCK, 4000, @Reply) <> 0;
  Result := Result and (Reply = 1);
end;

// Einheitliche Dateityppruefung fuer Explorer, Verlauf und Drag & Drop.
// Die bisher akzeptierten Erweiterungen bleiben unveraendert.
function IsSupportedViewerFile(const AFileName: string): Boolean;
var
  Ext: string;
begin
  Ext := ExtractFileExt(AFileName);
  Result := SameText(Ext, '.pdf') or SameText(Ext, '.jpg') or
    SameText(Ext, '.jpeg') or SameText(Ext, '.png') or
    SameText(Ext, '.bmp') or SameText(Ext, '.tif') or
    SameText(Ext, '.tiff');
end;

procedure TPDFTabsForm.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  // Kein Owner-Fenster: andernfalls bleibt das PDF-Fenster
  // vor dem FreePDF64-Hauptfenster (Windows-Z-Order).
  Params.WndParent := 0;
  Params.Style := Params.Style or WS_CLIPCHILDREN;
  // WS_MINIMIZE hier NICHT setzen: das stoert VCL-Layout und OnShow.
  Params.ExStyle := Params.ExStyle or WS_EX_APPWINDOW;
  Params.ExStyle := Params.ExStyle and not WS_EX_TOPMOST;
end;

procedure TPDFTabsForm.AlignHelpMenuRight;
var
  Info: TMenuItemInfo;
  I: Integer;
  MenuHandle: HMENU;
begin
  if (FHelpMainMenu = nil) or not HandleAllocated then Exit;
  // Sichtbare Position suchen: ausgeblendete VCL-Menuepunkte haben
  // keinen Eintrag im nativen Windows-Menue.
  MenuHandle := GetMenu(Handle);
  if MenuHandle = 0 then Exit;
  for I := 0 to GetMenuItemCount(MenuHandle) - 1 do
  begin
    FillChar(Info, SizeOf(Info), 0);
    Info.cbSize := SizeOf(Info);
    Info.fMask := MIIM_SUBMENU or MIIM_FTYPE;
    if GetMenuItemInfo(MenuHandle, I, True, Info) and
       (Info.hSubMenu = FHelpMainMenu.Items[FHelpMainMenu.Items.Count - 1].Handle) then
    begin
      if (Info.fType and MFT_RIGHTJUSTIFY) = 0 then
      begin
        Info.fMask := MIIM_FTYPE;
        Info.fType := Info.fType or MFT_RIGHTJUSTIFY;
        SetMenuItemInfo(MenuHandle, I, True, Info);
        DrawMenuBar(Handle);
      end;
      Break;
    end;
  end;
end;

procedure TPDFTabsForm.WMInitMenu(var Msg: TMessage);
begin
  inherited;
  AlignHelpMenuRight;
end;

procedure TPDFTabsForm.CreateWnd;
begin
  inherited CreateWnd;
  // Das Hauptfenster erhält ausdrücklich das Programmsymbol.
  // Bei MainFormOnTaskbar verwendet Windows das Fenstersymbol.
  Icon.Assign(Application.Icon);
  SendMessage(Handle, WM_SETICON, ICON_BIG, LPARAM(Icon.Handle));
  SendMessage(Handle, WM_SETICON, ICON_SMALL, LPARAM(Icon.Handle));
  SetProp(Handle, PChar(PDFTabWindowMarker), THandle(1));
  AlignHelpMenuRight;
end;

procedure TPDFTabsForm.DestroyWnd;
begin
  if HandleAllocated then
  begin
    RemoveProp(Handle, PChar(PDFTabWindowMarker));
  end;
  inherited DestroyWnd;
end;

procedure TPDFTabsForm.WMCopyData(var Msg: TWMCopyData);
var
  FileName: string;
begin
  Msg.Result := 0;
  if (Msg.CopyDataStruct = nil) or
     ((Msg.CopyDataStruct^.dwData <> PDFTabMessageId) and
      (Msg.CopyDataStruct^.dwData <> PDFCreatedMessageId)) or
     (Msg.CopyDataStruct^.lpData = nil) or
     (Msg.CopyDataStruct^.cbData < 2 * SizeOf(Char)) or
     (Msg.CopyDataStruct^.cbData mod SizeOf(Char) <> 0) then Exit;
  SetString(FileName, PChar(Msg.CopyDataStruct^.lpData),
    Msg.CopyDataStruct^.cbData div SizeOf(Char) - 1);
  if not (IsSupportedViewerFile(FileName)) or
     not FileExists(FileName) then Exit;
  // Niemals im synchronen WM_COPYDATA-Handler PDFium-Forms erstellen.
  FPendingExplorerFiles.Add(FileName);
  // Bereits wartende Dateien gemeinsam verarbeiten, ohne feste Empfangspause.
  // WM_COPYDATA bleibt frei von synchroner PDF-Initialisierung.
  if FPendingExplorerFiles.Count = 1 then
    if not PostMessage(Handle, WM_APP + 192, 0, 0) then
      FExplorerBatchTimer.Enabled := True;
  // Nur bei normalen Oeffnungen sofort aktivieren. Bei erstellten
  // PDFs aktiviert das Hauptprogramm erst ganz am Ende den Viewer.
  if Msg.CopyDataStruct^.dwData = PDFTabMessageId then
    BringViewerToForeground;
  Msg.Result := 1;
end;

procedure TPDFTabsForm.QueueCreatedPDFForeground;
begin
  // Keine verzoegerte Aktivierung: vermeidet sichtbares Nach-vorne-Springen.
  FCreatedPDFForegroundTimer.Enabled := False;
end;

procedure TPDFTabsForm.CreatedPDFForegroundTimerTick(Sender: TObject);
begin
  FCreatedPDFForegroundTimer.Enabled := False;
  if (FTabs <> nil) and (FTabs.PageCount > 0) then
    BringViewerToForeground;
end;

procedure TPDFTabsForm.ExplorerBatchTimerTick(Sender: TObject);
begin
  FExplorerBatchTimer.Enabled := False;
  if FPendingExplorerFiles.Count > 0 then
    PostMessage(Handle, WM_APP + 192, 0, 0);
end;

function TPDFTabsForm.ActivateExistingPDF(const AFileName: string): Boolean;
var
  I: Integer;
  Tab: TTabSheet;
  FullName: string;
begin
  Result := False;
  if FTabs = nil then Exit;
  FullName := ExpandFileName(AFileName);
  for I := 0 to FTabs.PageCount - 1 do
  begin
    Tab := FTabs.Pages[I];
    if SameText(ExpandFileName(Tab.Hint), FullName) then
    begin
      FTabs.ActivePage := Tab;
      if not Visible then Show;
      if IsIconic(Handle) then ShowWindow(Handle, SW_RESTORE);
      PostMessage(Handle, WM_APP + 193, 0, 0);
      BringViewerToForeground;
      Result := True;
      Exit;
    end;
  end;
end;

procedure TPDFTabsForm.WMOpenQueuedPDF(var Msg: TMessage);
var
  FileName: string;
  PDF: TPDFBrowserForm;
  LastOpenedPDF: TPDFBrowserForm;
begin
  // Bereits wartende Explorer-Nachrichten vor dem Anlegen verarbeiten.
  // Der Timer sorgt dafuer, dass ein zusammengehoeriger Dateistapel
  // gesammelt wird, bevor die erste PDFium-Instanz starten kann.
  FExplorerBatchTimer.Enabled := False;
  if FPendingExplorerFiles.Count = 0 then Exit;
  LastOpenedPDF := nil;
  BeginMultiPDFLoad;
  try
  while FPendingExplorerFiles.Count > 0 do
  begin
    FileName := FPendingExplorerFiles[0];
    FPendingExplorerFiles.Delete(0);
    if not FileExists(FileName) then Continue;
    if ActivateExistingPDF(FileName) then Continue;
    PDF := nil;
    try
      PDF := TPDFBrowserForm.Create(nil);
      PDF.OnGlobalSearch := GlobalSearchClick;
      PDF.PDFFileName := FileName;
      PDF.StandalonePDFMode := False;
      AddPDF(PDF);
      LastOpenedPDF := PDF;
    except
      on E: Exception do
      begin
        // AddPDF kann das Formular bereits einem Tab zugeordnet haben.
        if (PDF <> nil) and (PDF.Parent = nil) then PDF.Free;
      end;
    end;
  end;
  finally
    EndMultiPDFLoad;
  end;
  // Die zuletzt per Explorer empfangene PDF sichtbar machen.
  // Erst nach dem Abarbeiten der Warteschlange aktivieren.
  if LastOpenedPDF <> nil then
    ActivatePDF(LastOpenedPDF);
  if LastOpenedPDF <> nil then
  begin
    BringViewerToForeground;
  end;
end;

function TabsIniFileName: string;
begin
  // Alle Viewer-Einstellungen in der gemeinsamen INI im Programmverzeichnis.
  Result := ViewerIniFileName;
end;

procedure TPDFTabsForm.RememberNormalBounds;
begin
  if not FRestoringWindowSettings and not FInitialWindowOffscreen and
      HandleAllocated and Visible and
     (WindowState = wsNormal) and (Width > 200) and (Height > 150) then
    FLastNormalBounds := BoundsRect;
end;

procedure TPDFTabsForm.LoadWindowSettings;
var
  Ini: TIniFile;
  L, T, W, H: Integer;
  R: TRect;
begin
  FRestoringWindowSettings := True;
  try
    Ini := TIniFile.Create(TabsIniFileName);
    try
      W := Ini.ReadInteger('PDFTabsFenster', 'Breite', 1100);
      H := Ini.ReadInteger('PDFTabsFenster', 'Hoehe', 800);
      L := Ini.ReadInteger('PDFTabsFenster', 'Links', (Screen.Width - W) div 2);
      T := Ini.ReadInteger('PDFTabsFenster', 'Oben', (Screen.Height - H) div 2);
      W := EnsureRange(W, 450, Screen.DesktopWidth);
      H := EnsureRange(H, 300, Screen.DesktopHeight);
      R := Rect(L, T, L + W, T + H);
      if not IntersectRect(R, R, Screen.DesktopRect) then
      begin
        L := (Screen.Width - W) div 2;
        T := (Screen.Height - H) div 2;
      end;
      WindowState := wsNormal;
      Position := poDesigned;
      SetBounds(L, T, W, H);
      FLastNormalBounds := BoundsRect;
      if Ini.ReadBool('PDFTabsFenster', 'Maximiert', False) then
        WindowState := wsMaximized;
    finally
      Ini.Free;
    end;
  finally
    FRestoringWindowSettings := False;
  end;
end;

function ViewerVersionString: string;
var
  Dummy, Size: DWORD;
  Buf: TBytes;
  Info: PVSFixedFileInfo;
  InfoPtr: Pointer;
  InfoLen: UINT;
begin
  Result := '0.0.0.0';
  Size := GetFileVersionInfoSize(PChar(Application.ExeName), Dummy);
  if Size = 0 then Exit;
  SetLength(Buf, Size);
  if GetFileVersionInfo(PChar(Application.ExeName), 0, Size, @Buf[0]) and
     VerQueryValue(@Buf[0], '\', InfoPtr, InfoLen) and
     (InfoLen >= SizeOf(TVSFixedFileInfo)) then
  begin
    Info := PVSFixedFileInfo(InfoPtr);
    Result := Format('%d.%d.%d.%d',
      [HiWord(Info.dwFileVersionMS), LoWord(Info.dwFileVersionMS),
       HiWord(Info.dwFileVersionLS), LoWord(Info.dwFileVersionLS)]);
  end;
end;

function NewerViewerVersion(const RemoteTag, LocalVersion: string): Boolean;
var
  A, B: TArray<string>;
  I, N, R, L: Integer;
  Remote: string;
begin
  Result := False;
  Remote := Trim(RemoteTag);
  if (Remote <> '') and (UpCase(Remote[1]) = 'V') then
    Delete(Remote, 1, 1);
  // Nur stabile Versionen mit numerischen Versionsnummern automatisch vergleichen.
  for I := 1 to Length(Remote) do
    if not CharInSet(Remote[I], ['0'..'9', '.']) then Exit;
  A := Remote.Split(['.']);
  B := LocalVersion.Split(['.']);
  N := Max(Length(A), Length(B));
  for I := 0 to N - 1 do
  begin
    R := 0; L := 0;
    if (I < Length(A)) and not TryStrToInt(A[I], R) then Exit;
    if (I < Length(B)) and not TryStrToInt(B[I], L) then Exit;
    if R > L then Exit(True);
    if R < L then Exit(False);
  end;
end;

procedure TPDFTabsForm.UpdateAutoClick(Sender: TObject);
var
  Ini: TIniFile;
begin
  FUpdateAutoMenuItem.Checked := not FUpdateAutoMenuItem.Checked;
  Ini := TIniFile.Create(TabsIniFileName);
  try
    Ini.WriteBool('Updates', 'Automatic', FUpdateAutoMenuItem.Checked);
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.UpdateManualClick(Sender: TObject);
begin
  StartUpdateCheck(True);
end;

procedure TPDFTabsForm.UpdateStartupTick(Sender: TObject);
var
  Ini: TIniFile;
  Last: TDateTime;
begin
  FUpdateStartupTimer.Enabled := False;
  Ini := TIniFile.Create(TabsIniFileName);
  try
    if not Ini.ReadBool('Updates', 'Automatic', True) then Exit;
    Last := Ini.ReadDateTime('Updates', 'LastCheck', 0);
    if (Last > 0) and (Now - Last < 7) then Exit;
  finally
    Ini.Free;
  end;
  StartUpdateCheck(False);
end;

// Eigenes DPI-skaliertes Updatefenster (125 % / 250 %), ohne Aenderung
// der Netzwerk- oder Versionsvergleichslogik.
function ShowViewerUpdateDialog(AOwner: TCustomForm; const ATitle,
  AMessage, AInstalled, AAvailable, AQuestion: string;
  AOfferOpen: Boolean; const ADownloadUrl: string = ''): Boolean;
var
  Dlg: TForm;
  HeaderPanel, DividerPanel: TPanel;
  Head, InstalledLabel, AvailableLabel, QuestionLabel: TLabel;
  OpenButton, CancelButton: TButton;
  DownloadEdit: TEdit;
  P, W, H, M, FontSize: Integer;
  function Sc(V: Integer): Integer;
  begin
    Result := MulDiv(V, P, 96);
  end;
begin
  Result := False;
  Dlg := TForm.CreateNew(AOwner);
  try
    Dlg.BorderStyle := bsDialog;
    Dlg.Position := poOwnerFormCenter;
    Dlg.Caption := ATitle;
    Dlg.Font.Assign(AOwner.Font);
    P := AOwner.CurrentPPI;
    if P < 96 then P := 96;
    Dlg.Scaled := False;
    Dlg.Font.Name := 'Segoe UI';
    FontSize := Sc(13);
    Dlg.Font.Height := -FontSize;
    Dlg.Color := clWhite;
    W := Sc(540);
    H := Sc(310);
    M := Sc(26);
    Dlg.ClientWidth := W;
    Dlg.ClientHeight := H;
    Dlg.Constraints.MinWidth := W;
    Dlg.Constraints.MinHeight := H + Sc(35);

    // Ruhiger Kopfbereich mit klarer Hierarchie; alle Maße DPI-skaliert.
    HeaderPanel := TPanel.Create(Dlg);
    HeaderPanel.Parent := Dlg;
    HeaderPanel.SetBounds(0, 0, W, Sc(82));
    HeaderPanel.BevelOuter := bvNone;
    HeaderPanel.Color := $00F5F0E9;
    HeaderPanel.ParentBackground := False;

    Head := TLabel.Create(Dlg);
    Head.Parent := HeaderPanel;
    Head.SetBounds(M, Sc(23), W - 2 * M, Sc(38));
    Head.AutoSize := False;
    Head.Transparent := True;
    Head.Font.Name := 'Segoe UI';
    Head.Font.Height := -Sc(17);
    Head.Font.Style := [fsBold];
    Head.Font.Color := $008B4E1D;
    Head.Caption := AMessage;

    InstalledLabel := TLabel.Create(Dlg);
    InstalledLabel.Parent := Dlg;
    InstalledLabel.SetBounds(M, Sc(107), W - 2 * M, Sc(34));
    InstalledLabel.AutoSize := False;
    InstalledLabel.Font.Height := -FontSize;
    InstalledLabel.Font.Color := clWindowText;
    InstalledLabel.Caption := AInstalled;

    AvailableLabel := TLabel.Create(Dlg);
    AvailableLabel.Parent := Dlg;
    AvailableLabel.SetBounds(M, Sc(149), W - 2 * M, Sc(36));
    AvailableLabel.AutoSize := False;
    AvailableLabel.Font.Height := -FontSize;
    AvailableLabel.Font.Style := [fsBold];
    AvailableLabel.Font.Color := $008B4E1D;
    AvailableLabel.Caption := AAvailable;

    QuestionLabel := TLabel.Create(Dlg);
    QuestionLabel.Parent := Dlg;
    QuestionLabel.SetBounds(M, Sc(192), W - 2 * M, Sc(25));
    QuestionLabel.AutoSize := False;
    QuestionLabel.Font.Height := -FontSize;
    QuestionLabel.Caption := AQuestion;

    // Direkter Downloadlink der neuen Version, sichtbar und kopierbar.
    if ADownloadUrl <> '' then
    begin
      DownloadEdit := TEdit.Create(Dlg);
      DownloadEdit.Parent := Dlg;
      DownloadEdit.SetBounds(M, Sc(220), W - 2 * M, Sc(24));
      DownloadEdit.ReadOnly := True;
      DownloadEdit.TabStop := True;
      DownloadEdit.Text := ADownloadUrl;
      DownloadEdit.Hint := ADownloadUrl;
      DownloadEdit.ShowHint := True;
    end;

    DividerPanel := TPanel.Create(Dlg);
    DividerPanel.Parent := Dlg;
    DividerPanel.SetBounds(M, Sc(248), W - 2 * M, Sc(1));
    DividerPanel.BevelOuter := bvNone;
    DividerPanel.Color := $00E2E2E2;
    DividerPanel.ParentBackground := False;

    CancelButton := TButton.Create(Dlg);
    CancelButton.Parent := Dlg;
    CancelButton.SetBounds(W - M - Sc(130), H - Sc(52), Sc(130), Sc(38));
    CancelButton.Font.Height := -Sc(11);
    CancelButton.Caption := 'OK';
    CancelButton.ModalResult := mrCancel;
    CancelButton.Cancel := True;

    if AOfferOpen then
    begin
      CancelButton.Caption := 'Abbrechen';
      if SameText(PDFLanguage, 'en') then CancelButton.Caption := 'Cancel';
      OpenButton := TButton.Create(Dlg);
      OpenButton.Parent := Dlg;
      OpenButton.SetBounds(W - M - Sc(300), H - Sc(52), Sc(158), Sc(38));
      OpenButton.Font.Height := -Sc(11);
      if ADownloadUrl <> '' then
      begin
        if SameText(PDFLanguage, 'en') then OpenButton.Caption := 'Download'
        else OpenButton.Caption := 'Herunterladen';
      end
      else if SameText(PDFLanguage, 'en') then OpenButton.Caption := 'Open GitHub'
      else OpenButton.Caption := 'GitHub öffnen';
      OpenButton.ModalResult := mrOk;
      OpenButton.Default := True;
    end
    else
      CancelButton.Default := True;
    Result := Dlg.ShowModal = mrOk;
  finally
    Dlg.Free;
  end;
end;

function ViewerUpdateText(AEnglish: Boolean; const AEnglishText, AGermanText: string): string;
begin
  if AEnglish then
    Result := AEnglishText
  else
    Result := AGermanText;
end;

procedure TPDFTabsForm.StartUpdateCheck(AManual: Boolean);
begin
  if FUpdateCheckBusy then Exit;
  FUpdateCheckBusy := True;
  TThread.CreateAnonymousThread(
    procedure
    var
      Http: THTTPClient;
      Response: IHTTPResponse;
      Root: TJSONValue;
      Tag, Url, DownloadUrl, ErrorText: string;
      Assets: TJSONValue;
      Asset: TJSONValue;
      AssetName, AssetUrl: string;
      I: Integer;
      Success: Boolean;
    begin
      Tag := ''; Url := ''; DownloadUrl := ''; ErrorText := ''; Success := False;
      Http := THTTPClient.Create;
      try
        Http.ConnectionTimeout := 5000;
        Http.ResponseTimeout := 8000;
        Http.UserAgent := 'FreePDF64-Viewer-Portable';
        try
          Response := Http.Get('https://api.github.com/repos/FreePDF64/FreePDF64ViewerPortable/releases/latest');
          if Response.StatusCode <> 200 then
            raise Exception.Create('GitHub HTTP ' + IntToStr(Response.StatusCode));
          Root := TJSONObject.ParseJSONValue(Response.ContentAsString(TEncoding.UTF8));
          try
            if not (Root is TJSONObject) then
              raise Exception.Create('Invalid GitHub response');
            Tag := TJSONObject(Root).GetValue<string>('tag_name', '');
            Url := TJSONObject(Root).GetValue<string>('html_url', '');
            if (Tag = '') or (Url = '') or
               not Url.StartsWith('https://github.com/FreePDF64/FreePDF64ViewerPortable/releases/') then
              raise Exception.Create('Invalid release data');
            // GitHub-Release-Asset statt nur Release-Seite anbieten.
            Assets := TJSONObject(Root).GetValue('assets');
            if Assets is TJSONArray then
              for I := 0 to TJSONArray(Assets).Count - 1 do
              begin
                Asset := TJSONArray(Assets).Items[I];
                if not (Asset is TJSONObject) then Continue;
                AssetName := TJSONObject(Asset).GetValue<string>('name', '');
                AssetUrl := TJSONObject(Asset).GetValue<string>('browser_download_url', '');
                if ((IsPAFViewer and AssetName.ToLower.EndsWith('.paf.exe')) or
                    (not IsPAFViewer and AssetName.ToLower.EndsWith('.zip') and
                     not AssetName.ToLower.Contains('source') and
                     not AssetName.ToLower.Contains('paf'))) and
                   AssetName.ToLower.StartsWith('freepdf64viewerportable') and
                   AssetUrl.StartsWith('https://github.com/FreePDF64/FreePDF64ViewerPortable/releases/download/') then
                begin
                  DownloadUrl := AssetUrl;
                  Break;
                end;
              end;
            Success := True;
          finally
            Root.Free;
          end;
        except
          on E: Exception do ErrorText := E.Message;
        end;
      finally
        Http.Free;
      end;
      TThread.Synchronize(nil,
        procedure
        var
          Ini: TIniFile;
          MsgText: string;
        begin
          if PDFTabsWindow = nil then Exit;
          PDFTabsWindow.FUpdateCheckBusy := False;
          if Success then
          begin
            Ini := TIniFile.Create(TabsIniFileName);
            try
              Ini.WriteDateTime('Updates', 'LastCheck', Now);
            finally
              Ini.Free;
            end;
            if NewerViewerVersion(Tag, ViewerVersionString) then
            begin
              if PDFLanguage = 'en' then
                MsgText := 'A new version is available.' + sLineBreak + sLineBreak +
                  'Installed version: ' + ViewerVersionString + sLineBreak +
                  'Available version: ' + Tag + sLineBreak + sLineBreak +
                  'Open GitHub Releases?'
              else
                MsgText := 'Eine neue Version ist verfügbar.' + sLineBreak + sLineBreak +
                  'Installierte Version: ' + ViewerVersionString + sLineBreak +
                  'Verfügbare Version: ' + Tag + sLineBreak + sLineBreak +
                  'GitHub Releases öffnen?';
              if ShowViewerUpdateDialog(PDFTabsWindow,
                   'FreePDF64-Viewer Portable',
                   ViewerUpdateText(SameText(PDFLanguage, 'en'),
                     'A new version is available.', 'Eine neue Version ist verfügbar.'),
                   ViewerUpdateText(SameText(PDFLanguage, 'en'), 'Installed version: ',
                     'Installierte Version: ') + ViewerVersionString,
                   ViewerUpdateText(SameText(PDFLanguage, 'en'), 'Available version: ',
                     'Verfügbare Version: ') + Tag,
                   ViewerUpdateText(SameText(PDFLanguage, 'en'), 'Open the matching download?',
                     'Passenden Download öffnen?'), True, DownloadUrl) then
              begin
                if DownloadUrl <> '' then
                  ShellExecute(0, 'open', PChar(DownloadUrl), nil, nil, SW_SHOWNORMAL)
                else
                  ShellExecute(0, 'open', PChar(Url), nil, nil, SW_SHOWNORMAL);
              end;
            end
            else if AManual then
            begin
              if PDFLanguage = 'en' then MsgText := 'You are using the latest version.'
              else MsgText := 'Alles bestens! Die neueste Version ist bereits installiert.';
              MessageDlg(MsgText, mtInformation, [mbOK], 0);
            end;
          end
          else if AManual then
          begin
            if Pos('GitHub HTTP 503', ErrorText) > 0 then
            begin
              if PDFLanguage = 'en' then
                MsgText := 'The update check could not be completed.' + sLineBreak +
                  sLineBreak + 'GitHub is temporarily unavailable (HTTP 503).' +
                  sLineBreak + sLineBreak + 'Please try again later.'
              else
                MsgText := 'Die Updateprüfung konnte nicht abgeschlossen werden.' +
                  sLineBreak + sLineBreak +
                  'GitHub ist vorübergehend nicht erreichbar (HTTP 503).' +
                  sLineBreak + sLineBreak +
                  'Bitte versuchen Sie es später erneut.';
              MessageDlg(MsgText, mtInformation, [mbOK], 0);
            end
            else
            begin
              if PDFLanguage = 'en' then MsgText := 'Update check failed: '
              else MsgText := 'Updateprüfung fehlgeschlagen: ';
              MessageDlg(MsgText + ErrorText, mtWarning, [mbOK], 0);
            end;
          end;
        end);
    end).Start;
end;

procedure TPDFTabsForm.TabsFormShow(Sender: TObject);
begin

  DragAcceptFiles(Handle, True);
  if not FUpdateStartupTimer.Enabled then
    FUpdateStartupTimer.Enabled := True;
  // Der Dateistart hat sein Ribbon-Layout bereits im Konstruktor erhalten.
  // Keine erneute Synchronisierung und kein Einklappen vor dem ersten Tab.
  if not FStartupDocumentPending then
    UpdateWelcomeView;
  if not FSessionPrompted then
  begin
    FSessionPrompted := True;
    PostMessage(Handle, WM_APP + 211, 0, 0);
  end;
  // Fensterzustand wurde bereits im Konstruktor vor dem ersten Anzeigen
  // aus der INI geladen. Keine erneute Normal-/Maximiert-Umschaltung.
end;

procedure TPDFTabsForm.WMRestoreSession(var Msg: TMessage);
var
  Ini: TIniFile;
  Path, S, LeftFile, RightFile: string;
  I, N, Mode, Answer: Integer;
  AlwaysAsk: Boolean;
  LeftTab, RightTab: TTabSheet;
  SyncScroll, SyncZoom, ActiveRight: Boolean;
begin
  try
  if PDFTabsExplorerOnlyProcess or (FTabs.PageCount <> 0) then Exit;
  for I := 1 to ParamCount do
    if IsSupportedViewerFile(ParamStr(I)) then Exit;
  Path := ViewerDataFolder + 'LastSession.ini';
  if not FileExists(Path) then Exit;
  Ini := TIniFile.Create(Path);
  try
    N := Ini.ReadInteger('PDFs', 'Count', 0);
    LeftFile := Ini.ReadString('Session', 'Left', '');
    RightFile := Ini.ReadString('Session', 'Right', '');
    SyncScroll := Ini.ReadBool('Session', 'SyncScroll', False);
    SyncZoom := Ini.ReadBool('Session', 'SyncZoom', False);
    ActiveRight := Ini.ReadBool('Session', 'ActiveRight', False);
  finally
    Ini.Free;
  end;
  if (N <= 0) or (N > 200) then Exit;
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    Mode := Ini.ReadInteger('Viewer', 'SessionRestoreMode', 0);
    if Mode = 2 then Exit;
    if Mode <> 1 then
    begin
      S := '';
      AlwaysAsk := True;
      Answer := WorkspaceDialog(Self, 'Letzte Sitzung wiederherstellen?',
        'Möchten Sie die zuletzt geöffneten Dokumente wiederherstellen?',
        True, False, S, FDesignIndex, @AlwaysAsk);
      if not AlwaysAsk then
      begin
        if Answer = mrYes then Mode := 1 else Mode := 2;
        if Answer in [mrYes, mrNo] then
          SetSessionMode(Mode);
      end;
      if Answer <> mrYes then Exit;
    end;
  finally
    Ini.Free;
  end;
  FRestoringLastSession := True;
  try
    OpenWorkspaceFile(Path);
  finally
    FRestoringLastSession := False;
  end;
  LeftTab := nil;
  RightTab := nil;
  for I := 0 to FTabs.PageCount - 1 do
  begin
    if SameText(FTabs.Pages[I].Hint, LeftFile) then LeftTab := FTabs.Pages[I];
    if SameText(FTabs.Pages[I].Hint, RightFile) then RightTab := FTabs.Pages[I];
  end;
  if (LeftTab <> nil) and (RightTab <> nil) then
  begin
    StartSplit(LeftTab, RightTab);
    if FSplitHost <> nil then
    begin
      FSyncScrollEnabled := SyncScroll;
      FSyncZoomEnabled := SyncZoom;
      FSplitActiveRight := ActiveRight;
      FSyncSampleValid := False;
      UpdateSplitSyncButtons;
      UpdateSplitBorders;
      PDFInTab(LeftTab).RequestPDFLoadFast;
      PDFInTab(RightTab).RequestPDFLoadFast;
    end;
  end;
  finally
    if FStartupMinimizePending then
      PostMessage(Handle, WM_APP + 198, 0, 0);
  end;
end;

procedure TPDFTabsForm.ApplyShownWindowSettings(var Msg: TMessage);
begin
  if not Visible or FInitialWindowOffscreen then Exit;
  if FStartupMinimizePending then Exit;
  // Ein bereits minimiert gestartetes Fenster darf nicht erneut durch
  // LoadWindowSettings auf Normal/Maximiert gesetzt werden.
  if WindowState = wsMinimized then Exit;
  LoadWindowSettings;
  // Nach der VCL-Initialisierung die tatsächliche Fenstergeometrie setzen.
  if WindowState = wsMaximized then
    ShowWindow(Handle, SW_SHOWMAXIMIZED)
  else
    SetWindowPos(Handle, 0, Left, Top, Width, Height,
      SWP_NOZORDER or SWP_NOACTIVATE);
end;

procedure TPDFTabsForm.SaveWindowSettings;
var
  Ini: TIniFile;
  R: TRect;
begin
  R := FLastNormalBounds;
  if (WindowState = wsNormal) and not FInitialWindowOffscreen then
    R := BoundsRect;
  if (R.Right - R.Left < 450) or (R.Bottom - R.Top < 300) then
    R := Rect(Left, Top, Left + 1100, Top + 800);
  Ini := TIniFile.Create(TabsIniFileName);
  try
    Ini.WriteInteger('PDFTabsFenster', 'Links', R.Left);
    Ini.WriteInteger('PDFTabsFenster', 'Oben', R.Top);
    Ini.WriteInteger('PDFTabsFenster', 'Breite', R.Right - R.Left);
    Ini.WriteInteger('PDFTabsFenster', 'Hoehe', R.Bottom - R.Top);
    Ini.WriteBool('PDFTabsFenster', 'Maximiert', WindowState = wsMaximized);
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.OpenPDFClick(Sender: TObject);
var
  Dialog: TFileOpenDialog;
  I: Integer;
  PDF: TPDFBrowserForm;
  LastOpenedPDF: TPDFBrowserForm;
  Ini: TIniFile;
  LastOpenDir: string;
begin
  LastOpenedPDF := nil;
  Ini := TIniFile.Create(TabsIniFileName);
  try
    LastOpenDir := Ini.ReadString('Viewer', 'LastOpenDirectory', '');
  finally
    Ini.Free;
  end;
  if not DirectoryExists(LastOpenDir) then
    LastOpenDir := '';
  Dialog := TFileOpenDialog.Create(Self);
  try
    Dialog.Title := Tr('Datei(en) öffnen');
    // Zuletzt im Öffnen-Dialog verwendeter Ordner, unabhängig vom aktiven Tab.
    if LastOpenDir <> '' then
      Dialog.DefaultFolder := LastOpenDir
    else
      Dialog.DefaultFolder := '::{20D04FE0-3AEA-1069-A2D8-08002B30309D}';
    Dialog.FileName := '';
    with Dialog.FileTypes.Add do
    begin
      DisplayName := 'PDF- und Bilddateien (*.pdf;*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff)';
      FileMask := '*.pdf;*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff';
    end;
    with Dialog.FileTypes.Add do
    begin
      DisplayName := 'Alle Dateien (*.*)';
      FileMask := '*.*';
    end;
    Dialog.Options := Dialog.Options + [fdoFileMustExist, fdoPathMustExist, fdoAllowMultiSelect];
    if not Dialog.Execute then Exit;
    BeginMultiPDFLoad;
    try
      for I := 0 to Dialog.Files.Count - 1 do
    begin
      PDF := TPDFBrowserForm.Create(nil);
      PDF.OnGlobalSearch := GlobalSearchClick;
      try
        PDF.PDFFileName := Dialog.Files[I];
        PDF.StandalonePDFMode := False;
        AddPDF(PDF);
        LastOpenedPDF := PDF;
      except
        PDF.Free;
        raise;
      end;
    end;
    finally
      EndMultiPDFLoad;
    end;
    // Nur bei explizitem "PDF öffnen" zur zuletzt geöffneten PDF wechseln.
    // Stapelimporte aus Suche und Hauptfenster behalten ihre Auswahl.
    if LastOpenedPDF <> nil then
    begin
      ActivatePDF(LastOpenedPDF);
      LastOpenDir := ExtractFilePath(Dialog.Files[Dialog.Files.Count - 1]);
      if DirectoryExists(LastOpenDir) then
      begin
        Ini := TIniFile.Create(TabsIniFileName);
        try
          Ini.WriteString('Viewer', 'LastOpenDirectory', LastOpenDir);
        finally
          Ini.Free;
        end;
      end;
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TPDFTabsForm.LoadClosedPDFs;
var
  Ini: TIniFile;
  I, Count: Integer;
  FileName: string;
begin
  FClosedPDFs.Clear;
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    Count := Ini.ReadInteger('ClosedPDFs', 'Count', 0);
    if Count < 0 then Count := 0;
    if Count > 20 then Count := 20;
    for I := Count downto 1 do
    begin
      FileName := Trim(Ini.ReadString('ClosedPDFs', 'File' + IntToStr(I), ''));
      if (FileName <> '') and (FClosedPDFs.IndexOf(FileName) < 0) then
        FClosedPDFs.Add(FileName);
    end;
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.LoadWorkspace;
var
  Ini: TIniFile;
  I, N: Integer;
  S: string;
begin
  FSessionPDFs.Clear;
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    N := Ini.ReadInteger('PDFSession', 'Count', 0);
    if N < 0 then N := 0;
    if N > 200 then N := 200;
    for I := 1 to N do
    begin
      S := Trim(Ini.ReadString('PDFSession', 'File' + IntToStr(I), ''));
      if (S <> '') and (FSessionPDFs.IndexOf(S) < 0) then
        FSessionPDFs.Add(S);
    end;
  finally
    Ini.Free;
  end;
end;

function IsFreePDFTempAttachment(const AFileName: string): Boolean;
begin
  Result := Pos('FreePDF64_Attachment_', ExtractFileName(AFileName)) = 1;
end;

procedure TPDFTabsForm.SaveWorkspace;
var
  Path, TempPath: string;
  Stream: TFileStream;
  BOM: Word;
begin
  Path := ViewerDataFolder + 'LastSession.ini';
  TempPath := Path + '.tmp';
  try
    if FileExists(TempPath) and not System.SysUtils.DeleteFile(TempPath) then Exit;
    Stream := TFileStream.Create(TempPath, fmCreate);
    try
      BOM := $FEFF;
      Stream.WriteBuffer(BOM, SizeOf(BOM));
    finally
      Stream.Free;
    end;
    WriteWorkspace(TempPath, '', True);
    Winapi.Windows.WritePrivateProfileStringW(nil, nil, nil, PWideChar(TempPath));
    if not Winapi.Windows.MoveFileExW(PWideChar(TempPath), PWideChar(Path),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
  except
    on E: Exception do
      PDFModernMessageDlg(Tr('Die letzte Sitzung konnte nicht gespeichert werden.') +
        sLineBreak + E.Message, mtWarning, [mbOK], 0);
  end;
end;

function TPDFTabsForm.WorkspaceFolder: string;
var
  BaseDir, OldDir, NewDir: string;
begin
  BaseDir := ViewerDataFolder;
  OldDir := BaseDir + 'Arbeitsbereiche';
  NewDir := BaseDir + 'Workspaces';
  // Vorhandene Arbeitsbereiche bei der ersten Verwendung uebernehmen.
  // Falls Workspaces bereits existiert, keine vorhandenen Daten ueberschreiben.
  if DirectoryExists(OldDir) and not DirectoryExists(NewDir) then
    RenameFile(OldDir, NewDir);
  Result := NewDir + PathDelim;
end;

procedure TPDFTabsForm.SaveWorkspaceClick(Sender: TObject);
var
  Name, Path, Id: string;
  G: TGUID;
begin
  if FTabs.PageCount = 0 then
  begin
    WorkspaceDialog(Self, 'Information', 'Es sind keine unterstützten Dateien geöffnet.', False, False, Name, FDesignIndex);
    Exit;
  end;
  Name := Tr('Arbeitsbereich') + ' ' + FormatDateTime('dd.mm.yyyy hh:nn', Now);
  if WorkspaceDialog(Self, 'Arbeitsbereich speichern', 'Name des Arbeitsbereichs:', False, True, Name, FDesignIndex) <> mrOk then Exit;
  Name := Trim(Name);
  if Name = '' then Exit;
  ForceDirectories(WorkspaceFolder);
  if CreateGUID(G) <> S_OK then Exit;
  Id := GUIDToString(G);
  Id := StringReplace(StringReplace(Id, '{', '', []), '}', '', []);
  Path := WorkspaceFolder + Id + '.ini';
  WriteWorkspace(Path, Name, False);
  WorkspaceDialog(Self, 'Information', Format(Tr('Arbeitsbereich „%s“ gespeichert.'), [Name]), False, False, Name, FDesignIndex);
end;

procedure TPDFTabsForm.WriteWorkspace(const APath, AName: string; ASession: Boolean);
var
  Ini: TIniFile;
  I, N: Integer;
  S: string;
  Browser: TPDFBrowserForm;
begin
  Ini := TIniFile.Create(APath);
  try
    Ini.WriteString('Info', 'Name', AName);
    Ini.WriteDateTime('Info', 'Created', Now);
    Ini.WriteDateTime('Info', 'Modified', Now);
    N := 0;
    for I := 0 to FTabs.PageCount - 1 do
    begin
      S := Trim(FTabs.Pages[I].Hint);
      if (S = '') or IsFreePDFTempAttachment(S) then Continue;
      Inc(N);
      Ini.WriteString('PDFs', 'File' + IntToStr(N), S);
      if ASession then
      begin
        Browser := PDFInTab(FTabs.Pages[I]);
        if FFullScreen and (FTabs.Pages[I] = FFullScreenPDFTab) then
          Browser := FFullScreenPDF;
      end
      else Browser := WorkspaceBrowserInTab(FTabs.Pages[I]);
      if Browser <> nil then
      begin
        Ini.WriteInteger('PDFs', 'Page' + IntToStr(N), Browser.WorkspacePage);
        Ini.WriteFloat('PDFs', 'Zoom' + IntToStr(N), Browser.WorkspaceZoom);
        Ini.WriteBool('PDFs', 'Fit' + IntToStr(N), Browser.WorkspaceFit);
        Ini.WriteInteger('PDFs', 'ViewMode' + IntToStr(N), Browser.WorkspaceViewMode);
        Ini.WriteBool('PDFs', 'TwoPage' + IntToStr(N), Browser.WorkspaceTwoPage);
        Ini.WriteBool('PDFs', 'Continuous' + IntToStr(N), Browser.WorkspaceContinuous);
        Ini.WriteBool('PDFs', 'Sidebar' + IntToStr(N), Browser.WorkspaceSidebarVisible);
        Ini.WriteInteger('PDFs', 'SidebarWidth96' + IntToStr(N), Browser.WorkspaceSidebarWidth96);
        Ini.WriteInteger('PDFs', 'ScrollX' + IntToStr(N), Browser.WorkspaceScrollX);
        Ini.WriteInteger('PDFs', 'ScrollY' + IntToStr(N), Browser.WorkspaceScrollY);
        if Browser.IsBasicImage then
        begin
          Ini.WriteFloat('PDFs', 'ImageZoom' + IntToStr(N), Browser.WorkspaceImageZoom);
          Ini.WriteInteger('PDFs', 'ImageFitMode' + IntToStr(N), Browser.WorkspaceImageFitMode);
        end;
      end;
    end;
    Ini.WriteInteger('PDFs', 'Count', N);
    if ASession and (FSplitHost <> nil) then
    begin
      Ini.WriteString('Session', 'Left', FSplitLeftTab.Hint);
      Ini.WriteString('Session', 'Right', FSplitRightTab.Hint);
      Ini.WriteBool('Session', 'SyncScroll', FSyncScrollEnabled);
      Ini.WriteBool('Session', 'SyncZoom', FSyncZoomEnabled);
      Ini.WriteBool('Session', 'ActiveRight', FSplitActiveRight);
    end;
    if FTabs.ActivePage <> nil then
      Ini.WriteString('PDFs', 'ActiveFile', FTabs.ActivePage.Hint);
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.OpenWorkspaceFile(const APath: string);
var
  Ini: TIniFile;
  I, N, MissingCount: Integer;
  S, ActiveFile: string;
  PDF: TPDFBrowserForm;
  OpenFiles: TStringList;
  J: Integer;
  LoadErrors: TStringList;
  AddedToTabs: Boolean;
  TargetPDF: TPDFBrowserForm;
  TargetTab: TTabSheet;
begin
  if not FileExists(APath) then Exit;
  Ini := TIniFile.Create(APath);
  OpenFiles := nil;
  LoadErrors := nil;
  try
    OpenFiles := TStringList.Create;
    LoadErrors := TStringList.Create;
    N := Ini.ReadInteger('PDFs', 'Count', 0);
    ActiveFile := Ini.ReadString('PDFs', 'ActiveFile', '');
    if (N < 0) or (N > 200) then Exit;
    for I := 0 to FTabs.PageCount - 1 do
      OpenFiles.Add(FTabs.Pages[I].Hint);
    MissingCount := 0;
    BeginMultiPDFLoad;
    try
    for I := 1 to N do
    begin
      S := Trim(Ini.ReadString('PDFs', 'File' + IntToStr(I), ''));
      if (S = '') or IsFreePDFTempAttachment(S) or (OpenFiles.IndexOf(S) >= 0) then Continue;
      if not FileExists(S) then
      begin
        Inc(MissingCount);
        Continue;
      end;
      PDF := nil;
      AddedToTabs := False;
      try
        PDF := TPDFBrowserForm.Create(nil);
        PDF.OnGlobalSearch := GlobalSearchClick;
        PDF.PDFFileName := S;
        PDF.StartPage := Max(1, Ini.ReadInteger('PDFs', 'Page' + IntToStr(I), 1));
        PDF.SetWorkspaceView(Ini.ReadFloat('PDFs', 'Zoom' + IntToStr(I), 1.0),
          Ini.ReadBool('PDFs', 'Fit' + IntToStr(I), True),
          Ini.ReadInteger('PDFs', 'ScrollX' + IntToStr(I), 0),
          Ini.ReadInteger('PDFs', 'ScrollY' + IntToStr(I), 0));
        PDF.SetWorkspaceSidebarWidth(
          Ini.ReadInteger('PDFs', 'SidebarWidth96' + IntToStr(I), 0));
        PDF.SetWorkspaceLayout(
          Ini.ReadInteger('PDFs', 'ViewMode' + IntToStr(I), 1),
          Ini.ReadBool('PDFs', 'TwoPage' + IntToStr(I), False),
          Ini.ReadBool('PDFs', 'Continuous' + IntToStr(I), True),
          TFreePDF64PDFiumView.GlobalThumbnailsVisible);
        if PDF.IsBasicImage and
           Ini.ValueExists('PDFs', 'ImageZoom' + IntToStr(I)) then
          PDF.SetWorkspaceImageView(
            Ini.ReadFloat('PDFs', 'ImageZoom' + IntToStr(I), 1.0),
            Ini.ReadInteger('PDFs', 'ImageFitMode' + IntToStr(I), 1));

        PDF.StandalonePDFMode := False;
        AddPDF(PDF);
        AddedToTabs := True;
        OpenFiles.Add(S);
      except
        on E: Exception do
        begin
          // Ein Fehler in einem PDF darf den gesamten Arbeitsbereich
          // nicht abbrechen. Bereits eingebettete Formulare gehören
          // der Registerkarte und dürfen hier nicht freigegeben werden.
          if (PDF <> nil) and (PDF.Parent = nil) and not AddedToTabs then
            PDF.Free;
          LoadErrors.Add(ExtractFileName(S) + ': '+ E.Message);
        end;
      end;
    end;
    // Den im Arbeitsbereich gespeicherten aktiven Tab bevorzugen.
    // Nur dieses PDF nach dem Sammelimport initialisieren.
    TargetPDF := nil;
    TargetTab := nil;
    if ActiveFile <> '' then
      for J := 0 to FTabs.PageCount - 1 do
        if SameText(FTabs.Pages[J].Hint, ActiveFile) then
        begin
          TargetTab := FTabs.Pages[J];
          TargetPDF := WorkspaceBrowserInTab(TargetTab);
          Break;
        end;
    if TargetPDF <> nil then
      FMultiPDFLastPDF := TargetPDF;
    finally
      EndMultiPDFLoad;
    end;
    // Ein bereits zuvor geoeffneter aktiver Tab benoetigt keinen
    // erneuten PDF-Start; beim Wechsel startet er nur bei Bedarf.
    if (TargetTab <> nil) and (FTabs.ActivePage <> TargetTab) then
      FTabs.ActivePage := TargetTab;
    if LoadErrors.Count > 0 then
      MessageDlg(Tr('Fehler beim Laden des Arbeitsbereichs:') + sLineBreak +
        LoadErrors.Text, mtError, [mbOK], 0);
    if MissingCount > 0 then
      WorkspaceDialog(Self, Tr('Hinweis'), Format(Tr('%d PDF-Datei(en) sind nicht erreichbar.'), [MissingCount]), False, False, S, FDesignIndex);
  finally
    LoadErrors.Free;
    OpenFiles.Free;
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.OpenWorkspaceClick(Sender: TObject);
begin
  ManageWorkspacesClick(Sender);
end;

procedure TPDFTabsForm.WorkspaceListDblClick(Sender: TObject);
begin
  // Ereignisse benötigen eine Methode mit TNotifyEvent-Signatur.
  // Nur bei einer tatsächlichen Auswahl den Öffnen-Dialog bestätigen.
  if (Sender is TListView) and (TListView(Sender).Selected <> nil) and
     (TListView(Sender).Owner is TForm) then
    TForm(TListView(Sender).Owner).ModalResult := mrOk;
end;

procedure TPDFTabsForm.ManageWorkspacesClick(Sender: TObject);
var
  Form: TForm;
  List: TListView;
  Bar, Header, SearchBar: TPanel;
  SearchBox: TEdit;
  ColumnTimer: TTimer;
  Controller: TWorkspaceListController;
  BContents: TButton;
  HeaderTitle, HeaderHint: TLabel;
  BOpen, BReplace, BRename, BDelete, BClose: TButton;
  UIUnit, ButtonH, ButtonY, Gap, LeftPos, CloseWidth: Integer;
  SavedWidth, SavedHeight: Integer;
  WorkArea: TRect;
  SR: TSearchRec;
  Ini: TIniFile;
  Name, Path, NewName: string;
  Modified: TDateTime;
  Action: Integer;
  PendingWorkspacePaths: TStringList;
  ReplaceWorkspace: Boolean;
  EntryCount, InsertAt: Integer;
  BackColor, HeadColor, ForeColor: TColor;
  SelectedPaths: TStringList;
  SelectedCount, DeleteIndex: Integer;
  WorkspaceIndex: Integer;
  procedure CaptureSelectedWorkspaces;
  var
    K: Integer;
    Candidate: string;
  begin
    PendingWorkspacePaths.Clear;
    for K := 0 to List.Items.Count - 1 do
      if List.Items[K].Selected and (List.Items[K].SubItems.Count > 2) then
      begin
        Candidate := List.Items[K].SubItems[2];
        if (Candidate <> '') and FileExists(Candidate) and
           (PendingWorkspacePaths.IndexOf(Candidate) < 0) then
          PendingWorkspacePaths.Add(Candidate);
      end;
  end;
  function SelectedPath: string;
  begin
    Result := '';
    if List.Selected <> nil then Result := List.Selected.SubItems[2];
  end;
  procedure ReloadList(Sender: TObject);
  var
    J, K, L, CompareResult: Integer;
    TempEntry: TWorkspaceEntry;
    Item: TListItem;
  begin
      List.Items.BeginUpdate;
      try
      List.Items.Clear;
      SetLength(Controller.Entries, 0);
      EntryCount := 0;
      ForceDirectories(WorkspaceFolder);
      if System.SysUtils.FindFirst(WorkspaceFolder + '*.ini', faAnyFile, SR) = 0 then
      try
        repeat
          if (SR.Attr and faDirectory) <> 0 then Continue;
          Path := WorkspaceFolder + SR.Name;
          Ini := TIniFile.Create(Path);
          try
            Name := Ini.ReadString('Info', 'Name', ChangeFileExt(SR.Name, ''));
            Modified := Ini.ReadDateTime('Info', 'Modified', 0);
            // Direkt nach dem echten Zeitwert sortieren, nicht nach dem
            // lokal formatierten Datumstext. Neueste Speicherung zuerst.
            InsertAt := 0;
            while InsertAt < EntryCount do
            begin
              if Modified > Controller.Entries[InsertAt].SavedAt then Break;
              if (Modified = Controller.Entries[InsertAt].SavedAt) and
                 (CompareText(Name, Controller.Entries[InsertAt].DisplayName) < 0) then Break;
              Inc(InsertAt);
            end;
            SetLength(Controller.Entries, EntryCount + 1);
            for J := EntryCount downto InsertAt + 1 do
              Controller.Entries[J] := Controller.Entries[J - 1];
            Controller.Entries[InsertAt].DisplayName := Name;
            Controller.Entries[InsertAt].FilePath := Path;
            Controller.Entries[InsertAt].SavedAt := Modified;
            Controller.Entries[InsertAt].PDFCount := Ini.ReadInteger('PDFs', 'Count', 0);
            Inc(EntryCount);
          finally
            Ini.Free;
          end;
        until System.SysUtils.FindNext(SR) <> 0;
      finally
        System.SysUtils.FindClose(SR);
      end;
      // Sortieren der eingelesenen Einträge VOR dem Aufbau der sichtbaren Liste.
      // So kann ein Spaltenklick die Liste nicht mehr durch Refresh leeren.
      for K := 0 to EntryCount - 2 do
        for L := K + 1 to EntryCount - 1 do
        begin
          case Controller.SortColumn of
            0: CompareResult := CompareText(Controller.Entries[K].DisplayName,
                                           Controller.Entries[L].DisplayName);
            2: CompareResult := Controller.Entries[K].PDFCount -
                                Controller.Entries[L].PDFCount;
          else
            if Controller.Entries[K].SavedAt < Controller.Entries[L].SavedAt then
              CompareResult := -1
            else if Controller.Entries[K].SavedAt > Controller.Entries[L].SavedAt then
              CompareResult := 1
            else
              CompareResult := CompareText(Controller.Entries[K].DisplayName,
                                           Controller.Entries[L].DisplayName);
          end;
          if not Controller.SortAscending then CompareResult := -CompareResult;
          if CompareResult > 0 then
          begin
            TempEntry := Controller.Entries[K];
            Controller.Entries[K] := Controller.Entries[L];
            Controller.Entries[L] := TempEntry;
          end;
        end;
      for K := 0 to EntryCount - 1 do
      begin
        if (Trim(SearchBox.Text) <> '') and
           (Pos(AnsiLowerCase(Trim(SearchBox.Text)),
                AnsiLowerCase(Controller.Entries[K].DisplayName)) = 0) then
          Continue;
        Item := List.Items.Add;
        Item.Caption := Controller.Entries[K].DisplayName;
        if Controller.Entries[K].SavedAt > 0 then
          Item.SubItems.Add(FormatDateTime('dd.mm.yyyy hh:nn', Controller.Entries[K].SavedAt))
        else
          Item.SubItems.Add('–');
        Item.SubItems.Add(IntToStr(Controller.Entries[K].PDFCount));
        Item.SubItems.Add(Controller.Entries[K].FilePath);
      end;
      if List.Items.Count > 0 then List.Selected := List.Items[0];
      finally
        List.Items.EndUpdate;
      end;

  end;
begin
  Controller := nil;
  List := nil;
  PendingWorkspacePaths := TStringList.Create;
  try
    Form := TForm.CreateNew(Self);
    try
    Form.Caption := Tr('Arbeitsbereiche verwalten');
    Form.Position := poDesigned;
    Form.BorderStyle := bsSizeable;
    UIUnit := Self.CurrentPPI;
    if UIUnit < 96 then UIUnit := 96;
    // Die zuletzt gewaehlte Dialoggroesse aus der portablen Viewer-INI laden.
    // Bei fehlenden Eintraegen gelten die bisherigen Standardabmessungen.
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      SavedWidth := Ini.ReadInteger('Arbeitsbereiche', 'CompactWindowWidth',
        MulDiv(780, UIUnit, 96));
      SavedHeight := Ini.ReadInteger('Arbeitsbereiche', 'WindowHeight',
        MulDiv(490, UIUnit, 96));
    finally
      Ini.Free;
    end;
    Form.Constraints.MinWidth := MulDiv(760, UIUnit, 96);
    Form.Constraints.MinHeight := MulDiv(350, UIUnit, 96);
    WorkArea := Screen.MonitorFromWindow(Self.Handle).WorkareaRect;
    Form.ClientWidth := EnsureRange(SavedWidth, Form.Constraints.MinWidth,
      Max(Form.Constraints.MinWidth, WorkArea.Right - WorkArea.Left -
        MulDiv(48, UIUnit, 96)));
    Form.ClientHeight := EnsureRange(SavedHeight, Form.Constraints.MinHeight,
      Max(Form.Constraints.MinHeight, WorkArea.Bottom - WorkArea.Top -
        MulDiv(80, UIUnit, 96)));
    // Bei jeder Oeffnung mittig zum Viewer, nicht zur letzten Dialogposition.
    Form.Left := EnsureRange(Self.Left + (Self.Width - Form.Width) div 2,
      WorkArea.Left, Max(WorkArea.Left, WorkArea.Right - Form.Width));
    Form.Top := EnsureRange(Self.Top + (Self.Height - Form.Height) div 2,
      WorkArea.Top, Max(WorkArea.Top, WorkArea.Bottom - Form.Height));
    Form.Font.Name := 'Segoe UI';
    Form.Font.Size := 10;
    case FDesignIndex of
      1: begin BackColor := RGB(249,251,254); HeadColor := RGB(225,232,241); ForeColor := RGB(35,48,65); end;
      3: begin BackColor := RGB(232,232,232); HeadColor := RGB(220,220,220); ForeColor := clBlack; end;
      6: begin BackColor := RGB(231,234,237); HeadColor := RGB(216,221,225); ForeColor := RGB(49,57,65); end;
      5: begin BackColor := RGB(220,233,247); HeadColor := RGB(190,214,237); ForeColor := RGB(24,55,88); end;
    else begin BackColor := $00FAFAFA; HeadColor := clWhite; ForeColor := clWindowText; end;
    end;
    Form.Color := BackColor;
    Form.Font.Color := ForeColor;
    Header := TPanel.Create(Form);
    Header.Parent := Form;
    Header.Align := alTop;
    Header.Height := MulDiv(94, UIUnit, 96);
    Header.BevelOuter := bvNone;
    Header.Color := HeadColor;
    Header.ParentBackground := False;
    HeaderTitle := TLabel.Create(Form);
    HeaderTitle.Parent := Header;
    HeaderTitle.SetBounds(MulDiv(22, UIUnit, 96), MulDiv(16, UIUnit, 96),
      MulDiv(690, UIUnit, 96), MulDiv(30, UIUnit, 96));
    HeaderTitle.Font.Name := 'Segoe UI Semibold';
    HeaderTitle.Font.Size := 16;
    HeaderTitle.Caption := Tr('Meine Arbeitsbereiche');
    HeaderTitle.Font.Color := ForeColor;
    HeaderHint := TLabel.Create(Form);
    HeaderHint.Parent := Header;
    HeaderHint.SetBounds(MulDiv(23, UIUnit, 96), MulDiv(54, UIUnit, 96),
      MulDiv(710, UIUnit, 96), MulDiv(23, UIUnit, 96));
    if FDesignIndex = 0 then HeaderHint.Font.Color := clGray
    else HeaderHint.Font.Color := ForeColor;
    HeaderHint.Caption := Tr('Gespeicherte PDF- und Bild-Sammlungen öffnen und verwalten');
    HeaderHint.AutoSize := True;
    HeaderTitle.AutoSize := True;
    Header.Height := HeaderHint.Top + HeaderHint.Height + MulDiv(16, UIUnit, 96);
    SearchBar := TPanel.Create(Form);
    SearchBar.Parent := Form;
    SearchBar.Align := alTop;
    SearchBar.Height := MulDiv(44, UIUnit, 96);
    SearchBar.BevelOuter := bvNone;
    SearchBar.Color := BackColor;
    SearchBar.ParentBackground := False;
    SearchBox := TEdit.Create(Form);
    SearchBox.Parent := SearchBar;
    SearchBox.SetBounds(MulDiv(18, UIUnit, 96), MulDiv(7, UIUnit, 96),
      SearchBar.ClientWidth - MulDiv(18 + 245 + 18 + 10, UIUnit, 96),
      MulDiv(29, UIUnit, 96));
    SearchBox.Anchors := [akLeft, akTop, akRight];
    SearchBox.TextHint := Tr('Arbeitsbereiche filtern...');
    if FDesignIndex = 1 then
    begin
      SearchBox.Color := RGB(249,251,254);
      SearchBox.Font.Color := RGB(35,48,65);
    end;
    Controller := TWorkspaceListController.Create;
    Controller.Search := SearchBox;
    Controller.OwnerForm := Form;
    Controller.DesignIndex := FDesignIndex;
    // Letzte Sortierung beim Öffnen wiederherstellen.
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      Controller.SortColumn := Ini.ReadInteger('Arbeitsbereiche', 'SortColumn', 1);
      if (Controller.SortColumn < 0) or (Controller.SortColumn > 2) then
        Controller.SortColumn := 1;
      Controller.SortAscending := Ini.ReadBool('Arbeitsbereiche', 'SortAscending', False);
    finally
      Ini.Free;
    end;
    SearchBox.OnChange := Controller.SearchChanged;
    List := TListView.Create(Form);
    List.Parent := Form;
    List.Align := alClient;
    List.ViewStyle := vsReport;
    Controller.List := List;
    List.OnColumnClick := Controller.ColumnClicked;
    // TListView bietet bei vielen Einträgen automatisch eine vertikale
    // Scrollleiste sowie Mausrad- und Tastaturnavigation.
    List.ReadOnly := True;
    List.MultiSelect := True;
    List.RowSelect := True;
    List.HideSelection := False;
    if FDesignIndex = 1 then
    begin
      List.Color := RGB(249,251,254);
      List.Font.Color := RGB(35,48,65);
    end
    else List.Color := clWhite;
    List.GridLines := False;
    List.DoubleBuffered := True;
    List.Columns.Add.Caption := Tr('Name');
    List.Columns[0].Width := MulDiv(355, UIUnit, 96);
    List.Columns.Add.Caption := Tr('Speicherdatum');
    List.Columns[1].Width := MulDiv(205, UIUnit, 96);
    List.Columns.Add.Caption := Tr('Enthaltene Dateien');
    List.Columns[2].Width := MulDiv(115, UIUnit, 96);
    // Die zuletzt vom Benutzer gewaehlten Breiten aus der Viewer-INI laden.
    Ini := TIniFile.Create(ViewerIniFileName);
    try
      List.Columns[1].Width := Ini.ReadInteger('Arbeitsbereiche',
        'DateColumnWidth', List.Columns[1].Width);
      List.Columns[2].Width := Ini.ReadInteger('Arbeitsbereiche',
        'ContainedFilesColumnWidth', List.Columns[2].Width);
    finally
      Ini.Free;
    end;
    // Ungueltige oder uebermaessige Werte auf sinnvolle Grenzen setzen.
    if List.Columns[1].Width > MulDiv(600, UIUnit, 96) then
      List.Columns[1].Width := MulDiv(205, UIUnit, 96);
    if List.Columns[2].Width > MulDiv(350, UIUnit, 96) then
      List.Columns[2].Width := MulDiv(115, UIUnit, 96);
    if List.Columns[1].Width < MulDiv(150, UIUnit, 96) then
      List.Columns[1].Width := MulDiv(150, UIUnit, 96);
    if List.Columns[2].Width < MulDiv(115, UIUnit, 96) then
      List.Columns[2].Width := MulDiv(115, UIUnit, 96);
    Controller.LastDateWidth := List.Columns[1].Width;
    Controller.LastPDFWidth := List.Columns[2].Width;
    List.OnResize := Controller.ResizeColumns;
    Controller.ResizeColumns(List);
    // TListView bietet kein in allen Delphi-Versionen einheitliches
    // Ereignis fuer die manuelle Spaltenbreitenaenderung.
    ColumnTimer := TTimer.Create(Form);
    ColumnTimer.Interval := 150;
    ColumnTimer.OnTimer := Controller.CheckColumnWidths;
    ColumnTimer.Enabled := True;
    BContents := TPDFDesignButton.Create(Form);
    BContents.Parent := SearchBar;
    TPDFDesignButton(BContents).SetDesign(FDesignIndex);
    BContents.Caption := Tr('Inhalt anzeigen...');
    BContents.Anchors := [akRight, akTop];
    BContents.SetBounds(SearchBar.ClientWidth - MulDiv(245 + 18, UIUnit, 96),
      MulDiv(5, UIUnit, 96), MulDiv(245, UIUnit, 96),
      MulDiv(34, UIUnit, 96));
    BContents.OnClick := Controller.ShowContents;
    Bar := TPanel.Create(Form);
    Bar.Parent := Form;
    Bar.Align := alBottom;
    Bar.Height := MulDiv(72, UIUnit, 96);
    Bar.BevelOuter := bvNone;
    Bar.Color := HeadColor;
    Bar.ParentBackground := False;
    ButtonH := MulDiv(38, UIUnit, 96);
    ButtonY := (Bar.Height - ButtonH) div 2;
    Gap := MulDiv(10, UIUnit, 96);
    LeftPos := MulDiv(18, UIUnit, 96);
    BOpen := TPDFDesignButton.Create(Form);
    BOpen.Parent := Bar;
    TPDFDesignButton(BOpen).SetDesign(FDesignIndex);
    BOpen.SetBounds(LeftPos, ButtonY, MulDiv(95, UIUnit, 96), ButtonH);
    BOpen.Caption := Tr('Öffnen'); BOpen.ModalResult := mrOk;
    BOpen.Default := True;
    // Doppelklick nutzt dieselbe Öffnen-Aktion wie der Button.
    // Der Standardbutton erlaubt außerdem Öffnen mit Enter.
    List.OnDblClick := WorkspaceListDblClick;
    // Arbeitsbereich exklusiv laden: bisherige PDFs erst nach
    // erfolgreicher Abfrage ungespeicherter Aenderungen schliessen.
    BReplace := TPDFDesignButton.Create(Form);
    BReplace.Parent := Bar;
    TPDFDesignButton(BReplace).SetDesign(FDesignIndex);
    BReplace.SetBounds(BOpen.Left + BOpen.Width + Gap, ButtonY,
      MulDiv(220, UIUnit, 96), ButtonH);
    BReplace.Caption := StringReplace(Tr('Arbeitsbereich wiederherstellen'), '&', '&&', [rfReplaceAll]);
    BReplace.ModalResult := mrYes;
    BRename := TPDFDesignButton.Create(Form);
    BRename.Parent := Bar;
    TPDFDesignButton(BRename).SetDesign(FDesignIndex);
    BRename.SetBounds(BReplace.Left + BReplace.Width + Gap, ButtonY,
      MulDiv(95, UIUnit, 96), ButtonH);
    BRename.Caption := Tr('Umbenennen'); BRename.ModalResult := mrRetry;
    BDelete := TPDFDesignButton.Create(Form);
    BDelete.Parent := Bar;
    TPDFDesignButton(BDelete).SetDesign(FDesignIndex);
    BDelete.SetBounds(BRename.Left + BRename.Width + Gap, ButtonY,
      MulDiv(115, UIUnit, 96), ButtonH);
    BDelete.Caption := Tr('Löschen'); BDelete.ModalResult := mrIgnore;
    BClose := TPDFDesignButton.Create(Form);
    BClose.Parent := Bar;
    TPDFDesignButton(BClose).SetDesign(FDesignIndex);
    CloseWidth := MulDiv(110, UIUnit, 96);
    BClose.SetBounds(Bar.ClientWidth - MulDiv(20, UIUnit, 96) - CloseWidth,
      ButtonY, CloseWidth, ButtonH);
    BClose.Anchors := [akRight, akTop];
    BClose.Caption := Tr('Schließen'); BClose.ModalResult := mrCancel;
    BClose.Cancel := True;
    Form.ActiveControl := List;
    ReplaceWorkspace := False;
    repeat
      ReloadList(nil);
      Action := Form.ShowModal;
      if Action = mrOk then
      begin
        CaptureSelectedWorkspaces;
        if PendingWorkspacePaths.Count > 0 then Break;
      end
      else if Action = mrYes then
      begin
        CaptureSelectedWorkspaces;
        if PendingWorkspacePaths.Count > 0 then
        begin
          // Abbrechen oder fehlgeschlagenes Speichern behaelt alle Tabs.
          if ConfirmCloseUnsavedPDFs(False) then
          begin
            ReplaceWorkspace := True;
            Break;
          end;
          PendingWorkspacePaths.Clear;
        end;
      end
      else if Action = mrRetry then
      begin
        Path := SelectedPath;
        if Path <> '' then
        begin
          Ini := TIniFile.Create(Path);
          try
            NewName := Ini.ReadString('Info', 'Name', 'Arbeitsbereich');
            if (WorkspaceDialog(Self, 'Arbeitsbereich umbenennen', 'Neuer Name:', False, True, NewName, FDesignIndex) = mrOk) and
               (Trim(NewName) <> '') then
            begin
              Ini.WriteString('Info', 'Name', Trim(NewName));
              Ini.WriteDateTime('Info', 'Modified', Now);
            end;
          finally Ini.Free; end;
        end;
      end
      else if Action = mrIgnore then
      begin
        // Alle markierten Arbeitsbereiche erfassen, bevor die Liste neu geladen wird.
        SelectedPaths := TStringList.Create;
        try
          for DeleteIndex := 0 to List.Items.Count - 1 do
            if List.Items[DeleteIndex].Selected and
               (List.Items[DeleteIndex].SubItems.Count > 2) then
            begin
              Path := List.Items[DeleteIndex].SubItems[2];
              if (Path <> '') and (SelectedPaths.IndexOf(Path) < 0) then
                SelectedPaths.Add(Path);
            end;
          SelectedCount := SelectedPaths.Count;
          if SelectedCount > 0 then
          begin
            if SelectedCount = 1 then
              Name := 'Soll der Arbeitsbereich wirklich gelöscht werden?'
            else
              Name := Format(Tr('%d Arbeitsbereiche wirklich löschen?'), [SelectedCount]);
            if WorkspaceDialog(Self, 'Arbeitsbereich löschen', Name,
              True, False, NewName, FDesignIndex) = mrYes then
              for DeleteIndex := 0 to SelectedPaths.Count - 1 do
                System.SysUtils.DeleteFile(SelectedPaths[DeleteIndex]);
          end;
        finally
          SelectedPaths.Free;
        end;
      end
      else Break;
    until False;
  finally
    try
    if (Controller <> nil) and (List <> nil) and (List.Columns.Count >= 3) then
    begin
      Ini := TIniFile.Create(ViewerIniFileName);
      try
        Ini.WriteInteger('Arbeitsbereiche', 'DateColumnWidth', List.Columns[1].Width);
        Ini.WriteInteger('Arbeitsbereiche', 'ContainedFilesColumnWidth', List.Columns[2].Width);
        Ini.WriteInteger('Arbeitsbereiche', 'CompactWindowWidth', Form.ClientWidth);
        Ini.WriteInteger('Arbeitsbereiche', 'WindowHeight', Form.ClientHeight);
      finally
        Ini.Free;
      end;
    end;
    finally
      try
        Form.Free;
      finally
        Controller.Free;
      end;
    end;
  end;
  // Den Arbeitsbereich erst nach dem vollständigen Schließen des modalen
  // Verwaltungsdialogs wechseln. So laufen dessen Nachrichten und
  // Ereignisse nicht parallel zur Freigabe der bisherigen PDF-Controls.
    if PendingWorkspacePaths.Count > 0 then
    begin
      // Beim Wiederherstellen keinen leeren Dokumentzustand zwischen
      // Schliessen und Laden an Startseite und Ribbon weitergeben.
      if ReplaceWorkspace then
        BeginMultiPDFLoad;
      try
        if ReplaceWorkspace then
          ClearAllPDFTabs;
        // In Listenreihenfolge alle gewaehlten Arbeitsbereiche laden.
        // OpenWorkspaceFile vermeidet doppelt geoeffnete Dateien.
        for WorkspaceIndex := 0 to PendingWorkspacePaths.Count - 1 do
          OpenWorkspaceFile(PendingWorkspacePaths[WorkspaceIndex]);
      finally
        if ReplaceWorkspace then
          EndMultiPDFLoad;
      end;
    end;
  finally
    PendingWorkspacePaths.Free;
  end;
end;

procedure TPDFTabsForm.SaveClosedPDFs;
var
  Ini: TIniFile;
  I, N: Integer;
begin
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    // Nur den eigenen Abschnitt aktualisieren; andere Einstellungen erhalten.
    Ini.EraseSection('ClosedPDFs');
    N := FClosedPDFs.Count;
    if N > 20 then N := 20;
    Ini.WriteInteger('ClosedPDFs', 'Count', N);
    for I := 0 to N - 1 do
      Ini.WriteString('ClosedPDFs', 'File' + IntToStr(I + 1),
        FClosedPDFs[FClosedPDFs.Count - 1 - I]);
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.UpdateClosedPDFHistory(const AFileName: string;
  AAdd: Boolean);
var
  Mutex: THandle;
  WaitResult: DWORD;
  I: Integer;
begin
  if Trim(AFileName) = '' then Exit;
  // Alle Viewer-Prozesse lesen/aendern/schreiben den Verlauf atomar.
  Mutex := CreateMutex(nil, False, 'Local\FreePDF64_ClosedPDFs_Lock');
  if Mutex = 0 then
    RaiseLastOSError;
  try
    WaitResult := WaitForSingleObject(Mutex, INFINITE);
    if (WaitResult <> WAIT_OBJECT_0) and
       (WaitResult <> WAIT_ABANDONED) then
      raise Exception.Create('ClosedPDFs-Sperre konnte nicht erworben werden.');
    try
      LoadClosedPDFs;
      // Windows-Dateipfade ohne Beachtung der Gross-/Kleinschreibung vergleichen.
      for I := FClosedPDFs.Count - 1 downto 0 do
        if SameText(FClosedPDFs[I], AFileName) then
          FClosedPDFs.Delete(I);
      if AAdd then
      begin
        FClosedPDFs.Add(AFileName);
        while FClosedPDFs.Count > 20 do
          FClosedPDFs.Delete(0);
      end;
      SaveClosedPDFs;
    finally
      ReleaseMutex(Mutex);
    end;
  finally
    CloseHandle(Mutex);
  end;
end;

function ViewerExeVersion: string;
var
  InfoSize, Dummy: DWORD;
  Info: TBytes;
  FixedInfo: PVSFixedFileInfo;
  FixedLen: UINT;
begin
  Result := 'nicht verfügbar';
  InfoSize := GetFileVersionInfoSize(PChar(Application.ExeName), Dummy);
  if InfoSize = 0 then Exit;
  SetLength(Info, InfoSize);
  if not GetFileVersionInfo(PChar(Application.ExeName), 0, InfoSize, @Info[0]) then Exit;
  FixedInfo := nil;
  FixedLen := 0;
  if VerQueryValue(@Info[0], '\', Pointer(FixedInfo), FixedLen) and
     (FixedInfo <> nil) and (FixedLen >= SizeOf(TVSFixedFileInfo)) and
     (FixedInfo^.dwSignature = $FEEF04BD) then
    Result := Format('%d.%d.%d.%d',
      [HiWord(FixedInfo^.dwFileVersionMS), LoWord(FixedInfo^.dwFileVersionMS),
       HiWord(FixedInfo^.dwFileVersionLS), LoWord(FixedInfo^.dwFileVersionLS)]);
end;

procedure TViewerHelpForm.UpdateHelpViewport(Sender: TObject);
var
  I, Y: Integer;
  Card: TControl;
begin
  if (HelpVirtualBar = nil) or (HelpScroll = nil) then Exit;
  for I := 0 to HelpScroll.ControlCount - 1 do
  begin
    Card := HelpScroll.Controls[I];
    Y := Integer(Card.Tag) - HelpVirtualBar.Position;
    if (Y < HelpScroll.ClientHeight) and (Y + Card.Height > 0) then
    begin
      Card.Top := Y;
      Card.Visible := True;
    end
    else
      Card.Visible := False;
  end;
end;

procedure TViewerHelpForm.SetHelpPosition(Value: Integer);
begin
  if HelpVirtualBar <> nil then
  begin
    HelpVirtualBar.Position := EnsureRange(Value, 0,
      Max(0, HelpVirtualBar.Max - HelpVirtualBar.PageSize + 1));
    UpdateHelpViewport(nil);
  end
  else if HelpScroll <> nil then
    HelpScroll.VertScrollBar.Position := Value;
end;

function TViewerHelpForm.DoMouseWheel(Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  NewPos, Step: Integer;
begin
  if HelpScroll = nil then
  begin
    Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
    Exit;
  end;
  Step := MulDiv(60, HelpScroll.CurrentPPI, 96);
  if HelpVirtualBar <> nil then
  begin
    SetHelpPosition(HelpVirtualBar.Position - MulDiv(WheelDelta, Step, WHEEL_DELTA));
    Result := True;
    Exit;
  end;
  NewPos := HelpScroll.VertScrollBar.Position - MulDiv(WheelDelta, Step, WHEEL_DELTA);
  HelpScroll.VertScrollBar.Position := EnsureRange(NewPos, 0,
    Max(0, HelpScroll.VertScrollBar.Range - HelpScroll.ClientHeight));
  Result := True;
end;

procedure TViewerHelpForm.OpenProjectLink(Sender: TObject);
begin
  ShellExecute(Handle, 'open',
    PChar('https://github.com/FreePDF64/FreePDF64ViewerPortable'),
    nil, nil, SW_SHOWNORMAL);
end;

procedure TViewerHelpForm.OpenContactMail(Sender: TObject);
begin
  ShellExecute(Handle, 'open',
    PChar('mailto:FreePDF64@outlook.com?subject=Fragen%2FAnregungen%2Fetc.%20zu%20FreePDF64ViewerPortable'),
    nil, nil, SW_SHOWNORMAL);
end;

procedure TViewerHelpForm.JumpToHelpSection(Sender: TObject);
begin
  if (HelpScroll <> nil) and (Sender is TLabel) then
    SetHelpPosition(Integer(TLabel(Sender).Tag));
end;

procedure TViewerHelpForm.ScheduleHelpResize(Sender: TObject);
begin
  // Beim Ziehen des Fensterrands nicht alle Hilfekarten neu vermessen.
  if HelpResizeTimer <> nil then
  begin
    HelpResizeTimer.Enabled := False;
    HelpResizeTimer.Enabled := True;
  end;
end;

procedure TViewerHelpForm.ApplyHelpResize(Sender: TObject);
begin
  if HelpResizeTimer <> nil then HelpResizeTimer.Enabled := False;
  if (HelpScroll <> nil) and ((HelpScroll.ClientWidth <> HelpLastWidth) or
    (HelpVirtualBar <> nil)) then
  begin
    HelpLastWidth := HelpScroll.ClientWidth;
    ResizeHelpContents(nil);
  end;
end;

procedure TViewerHelpForm.ResizeHelpContents(Sender: TObject);
var
  I, J, NewY, Margin, CardWidth, TextWidth, BodyHeight, CardHeight,
  Scale, OldRange, OldPosition, NewPosition, K: Integer;
  Card: TPanel;
  L: TLabel;
  TOC: Boolean;
begin
  if (HelpScroll = nil) or (HelpScroll.ControlCount = 0) then Exit;
  Scale := CurrentPPI;
  if Scale < 96 then Scale := 96;
  Margin := MulDiv(22, Scale, 96);
  CardWidth := Max(MulDiv(200, Scale, 96), HelpScroll.ClientWidth - MulDiv(44, Scale, 96));
  TextWidth := Max(MulDiv(150, Scale, 96), CardWidth - MulDiv(36, Scale, 96));
  OldRange := Max(1, HelpScroll.VertScrollBar.Range - HelpScroll.ClientHeight);
  OldPosition := HelpScroll.VertScrollBar.Position;
  // Vor dem Neuaufbau auf den Dokumentanfang gehen: TScrollBox verschiebt
  // sonst beim Umsetzen der Karten den virtuellen Scrollbereich.
  if HelpVirtualBar <> nil then
  begin
    OldRange := Max(1, HelpVirtualBar.Max - HelpVirtualBar.PageSize + 1);
    OldPosition := HelpVirtualBar.Position;
  end;
  HelpScroll.VertScrollBar.Position := 0;
  if HelpHighlight <> nil then
    FreeAndNil(HelpHighlight);
  NewY := MulDiv(6, Scale, 96);
  HelpScroll.DisableAlign;
  try
    for I := 0 to HelpScroll.ControlCount - 1 do
    begin
      if not (HelpScroll.Controls[I] is TPanel) then Continue;
      Card := TPanel(HelpScroll.Controls[I]);
      Card.Width := CardWidth;
      Card.Left := Margin;
      Card.Tag := NewY + MulDiv(5, Scale, 96);
      if HelpVirtualBar = nil then Card.Top := Integer(Card.Tag);
      // Nur das erste Panel ist das Inhaltsverzeichnis; Links in
      // normalen Karten sind keine Inhaltsverzeichnis-Eintraege.
      TOC := I = 0;
      if TOC then
      begin
        for J := 0 to Card.ControlCount - 1 do
          if Card.Controls[J] is TLabel then
          begin
            L := TLabel(Card.Controls[J]);
            L.Width := TextWidth;
          end;
        CardHeight := Card.Height;
      end
      else
      begin
        CardHeight := MulDiv(47, Scale, 96);
        for J := 0 to Card.ControlCount - 1 do
          if Card.Controls[J] is TLabel then
          begin
            L := TLabel(Card.Controls[J]);
            L.Width := TextWidth;
            if L.WordWrap then
            begin
              L.AutoSize := True;
              BodyHeight := Max(MulDiv(19, Scale, 96), L.Height);
              L.AutoSize := False;
              L.Height := BodyHeight;
              CardHeight := Max(CardHeight, L.Top + BodyHeight + MulDiv(8, Scale, 96));
            end;
          end;
        Card.Height := CardHeight;
      end;
      // Kapitelpositionen für die anklickbare Inhaltsübersicht nachführen.
      if not TOC then
        for J := 0 to Card.ControlCount - 1 do
          if (Card.Controls[J] is TLabel) and
             (TLabel(Card.Controls[J]).Font.Style = [fsBold]) then
          begin
            // Inhaltsverzeichnis-Einträge stehen im ersten Panel.
            if HelpScroll.Controls[0] is TPanel then
              with TPanel(HelpScroll.Controls[0]) do
                for K := 0 to ControlCount - 1 do
                  if (Controls[K] is TLabel) and
                     SameText(TLabel(Controls[K]).Caption, TLabel(Card.Controls[J]).Caption) then
                    TLabel(Controls[K]).Tag := Card.Tag;
            Break;
          end;
      NewY := Integer(Card.Tag) + Card.Height + MulDiv(7, Scale, 96);
    end;
  finally
    HelpScroll.EnableAlign;
  end;
  // Erst nach dem Layout den vollstaendigen Bereich festlegen.
  if HelpVirtualBar <> nil then
  begin
    HelpVirtualBar.Max := Max(1, NewY + MulDiv(12, Scale, 96) - 1);
    HelpVirtualBar.PageSize := Max(1, HelpScroll.ClientHeight);
    HelpVirtualBar.LargeChange := Max(1, HelpScroll.ClientHeight);
    HelpVirtualBar.SmallChange := MulDiv(60, Scale, 96);
    SetHelpPosition(MulDiv(OldPosition, Max(0, HelpVirtualBar.Max -
      HelpVirtualBar.PageSize + 1), OldRange));
    Exit;
  end;
  HelpScroll.VertScrollBar.Range := NewY + MulDiv(12, Scale, 96);
  NewPosition := MulDiv(OldPosition, Max(0, HelpScroll.VertScrollBar.Range - HelpScroll.ClientHeight), OldRange);
  HelpScroll.VertScrollBar.Position := NewPosition;
end;

procedure TViewerHelpForm.FindNextHelp(Sender: TObject);
var
  I, J, K, Count, MatchPos, TargetTop, CurrentTop, ScrollDelta: Integer;
  L: TLabel;
  Matches, Positions: TList;
  S, LowerCaption: string;
  CF: TCharFormat2;
begin
  if (HelpScroll = nil) or (HelpSearch = nil) then Exit;
  // Die vorherige Markierung entfernen, auch wenn das Suchfeld geleert wird.
  if HelpHighlight <> nil then
    FreeAndNil(HelpHighlight);
  S := Trim(HelpSearch.Text);
  if S = '' then
  begin
    HelpSearchIndex := -1;
    Exit;
  end;
  Matches := TList.Create;
  Positions := nil;
  try
    Positions := TList.Create;
    for I := 0 to HelpScroll.ControlCount - 1 do
      if HelpScroll.Controls[I] is TWinControl then
        for J := 0 to TWinControl(HelpScroll.Controls[I]).ControlCount - 1 do
          if HelpScroll.Controls[I] is TPanel then
            if TWinControl(HelpScroll.Controls[I]).Controls[J] is TLabel then
            begin
              L := TLabel(TWinControl(HelpScroll.Controls[I]).Controls[J]);
              if L.Cursor = crHandPoint then Continue;
              LowerCaption := AnsiLowerCase(L.Caption);
              K := 1;
              while K <= Length(LowerCaption) do
              begin
                MatchPos := Pos(AnsiLowerCase(S), Copy(LowerCaption, K, MaxInt));
                if MatchPos = 0 then Break;
                MatchPos := K + MatchPos - 1;
                Matches.Add(L);
                Positions.Add(Pointer(NativeInt(MatchPos)));
                K := MatchPos + Max(1, Length(S));
              end;
            end;
    Count := Matches.Count;
    if Count = 0 then
    begin
      HelpSearchIndex := -1;
      if Sender <> HelpSearch then MessageBeep(MB_ICONINFORMATION);
      Exit;
    end;
    if Sender = HelpSearch then HelpSearchIndex := -1;
    HelpSearchIndex := (HelpSearchIndex + 1) mod Count;
    L := TLabel(Matches[HelpSearchIndex]);
    MatchPos := NativeInt(Positions[HelpSearchIndex]);

    // Ein RichEdit liegt nur während der Suche über dem betreffenden Label.
    // Dadurch wird ausschließlich das gefundene Wort gelb markiert;
    // Layout und die übrigen Labels bleiben unverändert.
    if HelpVirtualBar <> nil then
      SetHelpPosition(Integer(TPanel(L.Parent).Tag) + L.Top - HelpScroll.ClientHeight div 3);
    HelpHighlight := TRichEdit.Create(Self);
    HelpHighlight.Parent := L.Parent;
    HelpHighlight.SetBounds(L.Left, L.Top, L.Width, L.Height);
    HelpHighlight.BorderStyle := bsNone;
    HelpHighlight.ReadOnly := True;
    HelpHighlight.TabStop := False;
    HelpHighlight.WantReturns := False;
    HelpHighlight.ScrollBars := ssNone;
    HelpHighlight.WordWrap := L.WordWrap;
    HelpHighlight.Font.Assign(L.Font);
    HelpHighlight.Color := TPanel(L.Parent).Color;
    HelpHighlight.PlainText := True;
    HelpHighlight.Text := L.Caption;
    HelpHighlight.HideSelection := False;
    HelpHighlight.SelStart := MatchPos - 1;
    HelpHighlight.SelLength := Length(S);
    FillChar(CF, SizeOf(CF), 0);
    CF.cbSize := SizeOf(CF);
    CF.dwMask := CFM_BACKCOLOR or CFM_COLOR;
    CF.crBackColor := RGB(255, 235, 90);
    CF.crTextColor := clBlack;
    SendMessage(HelpHighlight.Handle, EM_SETCHARFORMAT, SCF_SELECTION, LPARAM(@CF));
    HelpHighlight.SelLength := 0;
    HelpHighlight.BringToFront;
    // Die absolute Top-Koordinate der Karte ist bei bereits gescrollter
    // ScrollBox nicht stabil. Deshalb die tatsaechliche Bildschirmposition
    // des markierten Textfelds relativ zum sichtbaren ScrollBox-Bereich
    // bestimmen und nur um diese Differenz scrollen.
    if HelpVirtualBar <> nil then Exit;
    HelpScroll.HandleNeeded;
    HelpHighlight.HandleNeeded;
    CurrentTop := HelpHighlight.ClientToScreen(Point(0, 0)).Y;
    TargetTop := HelpScroll.ClientToScreen(Point(0, HelpScroll.ClientHeight div 3)).Y;
    ScrollDelta := CurrentTop - TargetTop;
    HelpScroll.VertScrollBar.Position := EnsureRange(
      HelpScroll.VertScrollBar.Position + ScrollDelta,
      0, Max(0, HelpScroll.VertScrollBar.Range - HelpScroll.ClientHeight));
  finally
    Positions.Free;
    Matches.Free;
  end;
end;

procedure TViewerHelpForm.HelpFormKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_F3) and (Shift = []) and Assigned(HelpSearch) then
  begin
    FindNextHelp(nil);
    Key := 0;
  end;
end;

procedure TViewerHelpForm.HelpSearchKeyDown(Sender: TObject;
  var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    FindNextHelp(nil);
    Key := 0;
  end;
end;

procedure TPDFTabsForm.ShowModernInfo(AAbout, AMergeHelp: Boolean);
var
  D: TForm;
  TopPanel, BottomPanel, BodyPanel: TPanel;
  Scroll: TScrollBox;
  TitleLabel, SubLabel: TLabel;
  HelpSearchButton: TButton;
  Btn: TButton;
  Img: TImage;
  Y, Scale: Integer;
  Ini: TIniFile;
  SavedWidth, SavedHeight: Integer;
  TOCLabels: array of TLabel;
  TOCCount: Integer;
  function Px(V: Integer): Integer;
  begin
    Result := MulDiv(V, Scale, 96);
  end;
  procedure AddTOC(const AItems: array of string);
  var
    I, H: Integer;
    L: TLabel;
    P: TPanel;
  begin
    TOCCount := Length(AItems);
    SetLength(TOCLabels, TOCCount);
    H := Px(36 + TOCCount * 27);
    P := TPanel.Create(D);
    P.Parent := Scroll;
    P.Tag := Y + Px(5);
    P.SetBounds(Px(22), Y + Px(5), Max(Px(320), Scroll.ClientWidth - Px(44)), H);
    P.BevelOuter := bvNone;
    P.ParentBackground := False;
    P.Color := RGB(224, 237, 251);
    for I := 0 to TOCCount - 1 do
    begin
      L := TLabel.Create(D);
      L.Parent := P;
      L.SetBounds(Px(18), Px(12 + I * 27), P.Width - Px(36), Px(24));
      L.Font.Name := 'Segoe UI';
      L.Font.Size := 10;
      L.Font.Color := RGB(0, 85, 170);
      L.Font.Style := [fsUnderline];
      L.ShowAccelChar := False;
      L.Cursor := crHandPoint;
      L.Caption := AItems[I];
      L.OnClick := TViewerHelpForm(D).JumpToHelpSection;
      TOCLabels[I] := L;
    end;
    Inc(Y, H + Px(14));
  end;
  procedure AddSection(const ATitle, ABody: string);
  var
    Card: TPanel;
    Head, Body: TLabel;
    BodyHeight, CardHeight, ContentWidth: Integer;
    ContactHead, ContactLink: TLabel;
    I: Integer;
  begin
    if (ABody = '') and not (AAbout or AMergeHelp) then
      for I := 0 to TOCCount - 1 do
        if SameText(TOCLabels[I].Caption, ATitle) then
          TOCLabels[I].Tag := Y;
    ContentWidth := Max(Px(320), Scroll.ClientWidth - Px(44));
    Card := TPanel.Create(D);
    Card.Parent := Scroll;
    Card.BevelOuter := bvNone;
    Card.ParentBackground := False;
    Card.Color := RGB(244, 248, 253);
    Card.Tag := Y + Px(5);
    if TViewerHelpForm(D).HelpVirtualBar <> nil then
    begin
      Card.Visible := False;
      Card.SetBounds(Px(22), 0, ContentWidth, Px(65));
    end
    else Card.SetBounds(Px(22), Y + Px(5), ContentWidth, Px(65));

    Head := TLabel.Create(D);
    Head.Parent := Card;
    Head.SetBounds(Px(18), Px(8), ContentWidth - Px(36), Px(21));
    Head.Font.Name := 'Segoe UI';
    Head.Font.Size := 11;
    Head.Font.Style := [fsBold];
    Head.Font.Color := RGB(24, 83, 150);
    Head.ShowAccelChar := False;
    Head.Caption := ATitle;
    if ABody = '' then
    begin
      // Themenüberschriften mittig in ihrer eigenen blauen Karte.
      Card.Color := RGB(224, 237, 251);
      Card.Height := Px(47);
      Head.AutoSize := False;
      Head.Alignment := taLeftJustify;
      Head.Layout := tlCenter;
      Head.SetBounds(Px(18), 0, ContentWidth - Px(36), Card.Height);
      Inc(Y, Card.Height + Px(7));
      Exit;
    end;

    Body := TLabel.Create(D);
    Body.Parent := Card;
    Body.AutoSize := False;
    Body.WordWrap := True;
    Body.ShowAccelChar := False; // & ist Text, kein Zugriffstasten-Marker.
    Body.Font.Name := 'Segoe UI';
    Body.Font.Size := 10;
    Body.Font.Color := RGB(44, 55, 70);
    Body.SetBounds(Px(18), Px(32), ContentWidth - Px(36), Px(30));
    Body.Caption := ABody;
    if SameText(ABody, 'https://github.com/FreePDF64/FreePDF64ViewerPortable') then
    begin
      Body.Font.Color := RGB(0, 102, 204);
      Body.Font.Style := [fsUnderline];
      Body.Cursor := crHandPoint;
      Body.Hint := Tr('Projektseite im Webbrowser öffnen');
      Body.ShowHint := True;
      Body.OnClick := TViewerHelpForm(D).OpenProjectLink;
    end;
    // Zeilenumbruch anhand der bevorzugten Höhe des Labels berechnen.
    Body.AutoSize := True;
    Body.Width := ContentWidth - Px(36);
    BodyHeight := Max(Px(19), Body.Height);
    Body.AutoSize := False;
    Body.Height := BodyHeight;
    CardHeight := Px(36) + BodyHeight + Px(8);
    if AAbout and (SameText(ATitle, 'Projektseite') or
       SameText(ATitle, 'Project page')) then
    begin
      ContactHead := TLabel.Create(D);
      ContactHead.Parent := Card;
      ContactHead.SetBounds(Px(18), CardHeight + Px(3),
        ContentWidth - Px(36), Px(20));
      ContactHead.Font.Name := 'Segoe UI';
      ContactHead.Font.Size := 10;
      ContactHead.Font.Style := [fsBold];
      ContactHead.Font.Color := RGB(24, 83, 150);
      ContactHead.Caption := Tr('Fragen, Anregungen und eventuelle Fehlermeldungen');

      ContactLink := TLabel.Create(D);
      ContactLink.Parent := Card;
      ContactLink.SetBounds(Px(18), CardHeight + Px(25),
        ContentWidth - Px(36), Px(22));
      ContactLink.Font.Name := 'Segoe UI';
      ContactLink.Font.Size := 10;
      ContactLink.Font.Color := RGB(0, 102, 204);
      ContactLink.Font.Style := [fsUnderline];
      ContactLink.Cursor := crHandPoint;
      ContactLink.Caption := Tr('E-Mail an FreePDF64@outlook.com');
      ContactLink.Hint := Tr('E-Mail-Programm öffnen');
      ContactLink.ShowHint := True;
      ContactLink.OnClick := TViewerHelpForm(D).OpenContactMail;
      Inc(CardHeight, Px(53));
    end;
    Card.Height := CardHeight;
    Inc(Y, CardHeight + Px(7));
  end;
begin
  D := TViewerHelpForm.CreateNew(Self);
  try
    Scale := CurrentPPI;
    if Scale < 96 then Scale := 96;
    D.Font.Name := 'Segoe UI';
    D.Font.Size := 10;
    D.Color := clWhite;
    D.Position := poOwnerFormCenter;
    D.BorderStyle := bsSizeable;
    if PDFLanguage = 'en' then D.Caption := 'FreePDF64-Viewer Portable - Help'
    else D.Caption := 'FreePDF64-Viewer Portable - Hilfe';
    if AAbout then D.Caption := Tr('Über FreePDF64-Viewer Portable');
    if AMergeHelp then D.Caption := Tr('Hilfe') + ' - ' + Tr('PDFs zusammenführen...');
    D.ClientWidth := Px(750);
    D.ClientHeight := Px(540);
    D.Constraints.MinWidth := Px(600);
    D.Constraints.MinHeight := Px(400);
    if not (AAbout or AMergeHelp) then
    begin
      Ini := TIniFile.Create(ViewerIniFileName);
      try
        SavedWidth := Ini.ReadInteger('Funktionsuebersicht', 'Breite', D.ClientWidth);
        SavedHeight := Ini.ReadInteger('Funktionsuebersicht', 'Hoehe', D.ClientHeight);
      finally
        Ini.Free;
      end;
      D.ClientWidth := EnsureRange(SavedWidth, D.Constraints.MinWidth,
        Max(D.Constraints.MinWidth, Screen.WorkAreaWidth - Px(50)));
      D.ClientHeight := EnsureRange(SavedHeight, D.Constraints.MinHeight,
        Max(D.Constraints.MinHeight, Screen.WorkAreaHeight - Px(50)));
    end;
    D.KeyPreview := True;

    TopPanel := TPanel.Create(D);
    TopPanel.Parent := D;
    TopPanel.Align := alTop;
    if not (AAbout or AMergeHelp) then TopPanel.Height := Px(150)
    else TopPanel.Height := Px(112);
    TopPanel.BevelOuter := bvNone;
    TopPanel.ParentBackground := False;
    TopPanel.Color := RGB(19, 93, 169);

    Img := TImage.Create(D);
    Img.Parent := TopPanel;
    Img.SetBounds(Px(24), Px(24), Px(54), Px(54));
    Img.Picture.Icon.Assign(Application.Icon);
    Img.Stretch := True;

    TitleLabel := TLabel.Create(D);
    TitleLabel.Parent := TopPanel;
    TitleLabel.SetBounds(Px(95), Px(26), Px(555), Px(35));
    TitleLabel.Font.Name := 'Segoe UI';
    TitleLabel.Font.Size := 19;
    TitleLabel.Font.Style := [fsBold];
    TitleLabel.Font.Color := clWhite;
    if AMergeHelp then TitleLabel.Caption := Tr('PDFs zusammenführen...')
    else if AAbout then TitleLabel.Caption := 'FreePDF64-Viewer Portable'
    else TitleLabel.Caption := Tr('Funktionsübersicht');

    SubLabel := TLabel.Create(D);
    SubLabel.Parent := TopPanel;
    SubLabel.SetBounds(Px(97), Px(68), Px(540), Px(24));
    SubLabel.Font.Size := 10;
    SubLabel.Font.Color := RGB(224, 237, 250);
    if AMergeHelp then
    begin
      if PDFLanguage = 'en' then
        SubLabel.Caption := 'Select PDF files, pages and their order'
      else
        SubLabel.Caption := 'PDF-Dateien, Seiten und Reihenfolge auswählen';
    end
    else if AAbout then
    begin
      if PDFLanguage = 'en' then
        SubLabel.Caption := 'Version ' + ViewerExeVersion + ' · Portable PDF application for Windows 64-bit'
      else
        SubLabel.Caption := 'Version ' + ViewerExeVersion + ' · Portable PDF-Anwendung für Windows 64-Bit';
    end
    else SubLabel.Caption := Tr('Alles Wichtige auf einen Blick');

    if not (AAbout or AMergeHelp) then
    begin
      D.OnKeyDown := TViewerHelpForm(D).HelpFormKeyDown;
      TViewerHelpForm(D).HelpSearchIndex := -1;
      TViewerHelpForm(D).HelpHighlight := nil;
      TViewerHelpForm(D).HelpSearch := TEdit.Create(D);
      with TViewerHelpForm(D).HelpSearch do
      begin
        Parent := TopPanel;
        SetBounds(Px(97), Px(105), Px(380), Px(28));
        if PDFLanguage = 'en' then TextHint := 'Search feature overview...'
        else TextHint := 'Funktionsübersicht durchsuchen...';
        OnKeyDown := TViewerHelpForm(D).HelpSearchKeyDown;
        OnChange := TViewerHelpForm(D).FindNextHelp;
      end;
      HelpSearchButton := TButton.Create(D);
      HelpSearchButton.Parent := TopPanel;
      if PDFLanguage = 'en' then HelpSearchButton.Caption := 'Find next'
      else HelpSearchButton.Caption := 'Weitersuchen';
      HelpSearchButton.SetBounds(Px(488), Px(105), Px(125), Px(28));
      HelpSearchButton.OnClick := TViewerHelpForm(D).FindNextHelp;
    end;

    BottomPanel := TPanel.Create(D);
    BottomPanel.Parent := D;
    BottomPanel.Align := alBottom;
    BottomPanel.Height := Px(66);
    BottomPanel.BevelOuter := bvNone;
    BottomPanel.ParentBackground := False;
    BottomPanel.Color := RGB(230, 239, 249);

    Btn := TButton.Create(D);
    Btn.Parent := BottomPanel;
    Btn.Caption := Tr('Schließen');
    Btn.ModalResult := mrOk;
    Btn.Default := True;
    Btn.Cancel := True; // ESC schließt beide Dialoge.
    Btn.SetBounds(D.ClientWidth - Px(156), Px(15), Px(125), Px(35));
    Btn.Anchors := [akRight, akTop];

    BodyPanel := TPanel.Create(D);
    BodyPanel.Parent := D;
    BodyPanel.Align := alClient;
    BodyPanel.BevelOuter := bvNone;
    BodyPanel.Color := clWhite;
    BodyPanel.ParentBackground := False;

    if not (AAbout or AMergeHelp) then
      with TViewerHelpForm(D) do
      begin
        HelpVirtualBar := TScrollBar.Create(D);
        HelpVirtualBar.Parent := BodyPanel;
        HelpVirtualBar.Kind := sbVertical;
        HelpVirtualBar.Align := alRight;
        HelpVirtualBar.OnChange := UpdateHelpViewport;
      end;
    Scroll := TScrollBox.Create(D);
    TViewerHelpForm(D).HelpScroll := Scroll;
    Scroll.Parent := BodyPanel;
    Scroll.Align := alClient;
    Scroll.BorderStyle := bsNone;
    Scroll.Color := RGB(250, 252, 255);
    Scroll.ParentBackground := False;
    Scroll.VertScrollBar.Tracking := True;
    // Der Bereich wird explizit aus allen Karten berechnet.
    Scroll.AutoScroll := False;
    Y := Px(6);
    if AMergeHelp then
    begin
      if PDFLanguage = 'en' then
      begin
        AddSection('1. Select PDF files',
          'Use the checkboxes to select open PDF files for merging.');
        AddSection('2. Choose pages',
          'All - All pages' + sLineBreak +
          '3 - Page 3' + sLineBreak +
          '2-5 - Pages 2 through 5' + sLineBreak +
          '1, 4, 8 - Individual pages' + sLineBreak +
          '1-3, 7, 10-12 - Combined ranges');
        AddSection('3. Change the order',
          'Select a file row and use the arrow buttons to move it up or down.');
        AddSection('4. Merge',
          'Click Merge to save the selected files and pages to a new PDF.');
        AddSection('Note',
          'Original files remain unchanged. Unsaved changes in open PDFs are not included.');
      end
      else
      begin
        AddSection('1. PDF-Dateien auswählen',
          'Wählen Sie die geöffneten PDF-Dateien mit den Kontrollkästchen aus.');
        AddSection('2. Seiten festlegen',
          'Alle - Sämtliche Seiten' + sLineBreak +
          '3 - Seite 3' + sLineBreak +
          '2-5 - Seiten 2 bis 5' + sLineBreak +
          '1, 4, 8 - Einzelne Seiten' + sLineBreak +
          '1-3, 7, 10-12 - Kombinierte Seitenbereiche');
        AddSection('3. Reihenfolge ändern',
          'Markieren Sie eine PDF-Zeile und ändern Sie mit den Pfeiltasten ihre Position.');
        AddSection('4. Zusammenführen',
          'Klicken Sie auf „Zusammenführen“, um eine neue PDF-Datei zu speichern.');
        AddSection('Hinweis',
          'Die Originaldateien bleiben unverändert. Ungespeicherte Änderungen werden nicht übernommen.');
      end;
    end
    else if AAbout then
    begin
      AddSection(Tr('Version'), ViewerExeVersion);
      if PDFLanguage = 'en' then
      begin
        AddSection('About the application',
          'A standalone PDF viewer with tabs, document properties, attachment management and PDF tools.');
        AddSection('Copyright and contact',
          'Copyright © 2026 Michael Tesch' + sLineBreak + 'FreePDF64@outlook.com');
        AddSection('License – GNU GPL v3',
          'FreePDF64-Viewer Portable is free and open-source software licensed under the GNU GPL v3 (GPL-3.0-only).' + sLineBreak +
          'Use, modification and redistribution are permitted under the terms of this license.' + sLineBreak +
          'The complete license text is included in the LICENSE_NOTICE_EN.txt file.');
        AddSection('Project page', 'https://github.com/FreePDF64/FreePDF64ViewerPortable');
        AddSection('Third-party software and libraries',
          'PDFium – PDF rendering engine, © The PDFium Authors.' + sLineBreak +
          'V8 – JavaScript engine, © The V8 Project Authors.' + sLineBreak +
          'PDFium and V8 are used under their respective open-source licenses.' + sLineBreak +
          'The complete license terms, copyright notices and notices for bundled third-party libraries ' +
          'are provided in the accompanying PDFium subfolder (LICENSE file and licenses folder).' + sLineBreak +
          'PDFium: https://pdfium.googlesource.com/pdfium/' + sLineBreak +
          'V8: https://v8.dev/' + sLineBreak +
          'FreePDF64-Viewer Portable is not an official PDFium, V8 or Google product.');
        AddSection('Tabler Icons – MIT License',
          'Copyright (c) 2020-2026 Paweł Kuna' + sLineBreak +
          'Ribbon icons from Tabler Icons, licensed under the MIT License.' + sLineBreak +
          'When distributing the application with these icons, include the original MIT license text.' + sLineBreak +
          'The complete license is provided in TablerIcons/LICENSE.txt.' + sLineBreak +
          'https://github.com/tabler/tabler-icons');
        AddSection('Settings file',
          ViewerIniFileName);
        AddSection('Application executable', Application.ExeName);
      end
      else
      begin
        AddSection('Über das Programm',
          'Eigenständiger PDF-Viewer mit Registerkarten, Dokumenteigenschaften, Anlagenverwaltung und PDF-Werkzeugen.');
        AddSection('Copyright und Kontakt',
          'Copyright © 2026 Michael Tesch' + sLineBreak + 'FreePDF64@outlook.com');
        AddSection('Lizenz – GNU GPL v3',
          'FreePDF64-Viewer Portable ist freie und quelloffene Software unter der GNU GPL v3 (GPL-3.0-only).' + sLineBreak +
          'Nutzung, Änderung und Weitergabe sind gemäß den Bedingungen dieser Lizenz gestattet.' + sLineBreak +
          'Der vollständige Lizenztext ist in der Datei LIZENZ_DE.txt enthalten.');
        AddSection('Projektseite', 'https://github.com/FreePDF64/FreePDF64ViewerPortable');
        AddSection('Zusatzprogramme und Bibliotheken',
          'PDFium – PDF-Darstellungsbibliothek, © The PDFium Authors.' + sLineBreak +
          'V8 – JavaScript-Engine, © The V8 Project Authors.' + sLineBreak +
          'PDFium und V8 werden unter ihren jeweiligen Open-Source-Lizenzen verwendet.' + sLineBreak +
          'Die vollständigen Lizenzbedingungen, Copyright-Hinweise und Hinweise zu eingebundenen ' +
          'Drittanbieter-Bibliotheken befinden sich im mitgelieferten Unterordner PDFium (Datei LICENSE und Ordner licenses).' + sLineBreak +
          'PDFium: https://pdfium.googlesource.com/pdfium/' + sLineBreak +
          'V8: https://v8.dev/' + sLineBreak +
          'FreePDF64-Viewer Portable ist kein offizielles Produkt von PDFium, V8 oder Google.');
        AddSection('Tabler Icons – MIT-Lizenz',
          'Copyright (c) 2020-2026 Paweł Kuna' + sLineBreak +
          'Die Ribbon-Symbole stammen aus Tabler Icons und stehen unter der MIT-Lizenz.' + sLineBreak +
          'Bei der Weitergabe mit diesen Symbolen muss der Original-MIT-Lizenztext beiliegen.' + sLineBreak +
          'Der vollständige Lizenztext befindet sich in TablerIcons/LICENSE.txt.' + sLineBreak +
          'https://github.com/tabler/tabler-icons');
        AddSection('Einstellungsdatei',
          ViewerIniFileName);
        AddSection('Programmdatei', Application.ExeName);
      end;
    end
    else if PDFLanguage = 'en' then
    begin
      AddTOC([
        '1. Introduction',
        '2. Getting started',
        '3. Open and organize documents',
        '4. Navigate documents',
        '5. Adjust the view',
        '6. Search documents',
        '7. Comments and highlights',
        '8. Edit PDF pages',
        '9. Objects and watermarks',
        '10. Forms and signatures',
        '11. Privacy and redaction',
        '12. Manage documents',
        '13. Tools and export',
        '14. Settings',
        '15. Keyboard shortcuts',
        '16. Troubleshooting and support',
        '17. Appendix']);
      AddSection('1. Introduction', '');
      AddSection('Purpose and file formats',
        'Open, read, compare and edit PDFs and view JPG, JPEG, PNG, BMP, TIF and TIFF files. The viewer is a portable 64-bit Windows application.');
      AddSection('2. Getting started', '');
      AddSection('Installation and startup',
        'Extract the complete ZIP edition to a writable folder and start the viewer executable.');
      AddSection('Ribbon commands and high-DPI icons',
        'The VCL Ribbon organizes commands by task. Use the File tab for saving and '
        + 'exporting PDFs, pages and embedded images. The Edit tab contains object editing, text, images, links, attachments and watermarks. '
        + 'The Help tab contains theme selection, language settings and program information. '
        + 'Ribbon icons use Tabler Icons SVG artwork rendered for high-DPI displays. '
        + ''
        + 'The image and PDF commands are integrated into the Ribbon.');
      AddSection('Ribbon tabs and commands',
        'The first PDF selects View. Image tools are shown only for image documents. ' +
        'File: file actions (including Save PDF as...), Send (email), Export, document properties (Ctrl+D) and exit. Home: open, save, print, workspaces and search. View: zoom, layout, navigation, hand tool, tab previews, images and comparison. Annotations: highlighting, comments and drawing. Edit: PDF objects, undo/redo, text, images, links, attachments, watermarks and fonts. Fill: field navigation, required fields and signatures. Page: delete, rotate, extract and merge pages. Redaction: visual and permanent redaction. Measure: measurements. Options: themes, language, default zoom and startup settings. Help: updates and feature overview (F1).');
      AddSection('3. Open and organize documents', '');
      AddSection('Open PDF files',
        'Use File → Open PDF…, Ctrl+O, or drag and drop. Each PDF opens in its own tab.');
      AddSection('Open image files',
        'Open JPG, JPEG, PNG, BMP, TIF and TIFF files alongside PDFs. Each file appears in its own tab. '
        + 'Opening an image selects the View ribbon tab. The Compare group is hidden for images and available for PDFs. Switching between image and PDF tabs does not require reopening the files.');
      AddSection('Recently opened PDFs on the start page',
        'When no PDF is open, the scrollable start page shows the 15 most recently opened PDFs. '
        + 'Entries are arranged in two columns, or one column in a narrow window. A thumbnail of the first page appears beside the file name and path. '
        + 'Click an entry or thumbnail to open the PDF. Right-click an entry to remove it or open its folder. '
        + 'Use Clear history to remove the whole list after confirmation and delete all cached start-page thumbnails. The history is stored in FreePDFViewer.ini; thumbnail BMP files are stored in the Thumbnails folder in the settings directory and are automatically deleted at startup if older than 30 days.');
      AddSection('Reopen closed PDFs',
        'Right-click the empty start page. Recently closed documents are listed under Reopen closed PDFs. Unavailable entries are greyed out.');
      AddSection('Manage tabs',
        'Click × on a tab, use the middle mouse button, or press Ctrl+W to close a PDF. Unsaved changes trigger a confirmation. '
        + 'Drag a tab to reorder it; adjacent tabs slide aside. Release to apply the order or press Esc to cancel.');
      AddSection('Named PDF workspaces',
        'Use Workspaces > Manage workspaces... to manage saved workspaces, or Workspaces > Save workspace... to save the current PDF collection. '
        + 'The workspace button opens management with the left mouse button and saves a workspace with the right mouse button. '
        + 'The management window is centered over the viewer and shows each workspace name, save date and PDF count. '
        + 'Use the search field to filter workspaces by name. Click the Name, Saved date or Contained files column header to sort; click again to reverse the order. '
        + 'The last selected sort column and direction are stored in FreePDFViewer.ini and restored the next time the window opens. '
        + 'Use Ctrl+Click to select or deselect individual workspaces, Shift+Click to select a range, or Ctrl+A to select all displayed workspaces. '
        + 'Use Show contents... to inspect the saved PDF file paths of a single workspace without opening it. '
        + 'Double-click a workspace or press Enter to open it, or use Open to load all selected workspaces. '
        + 'Restore workspace closes existing PDFs after checking for unsaved changes, then loads all selected workspaces. '
        + 'You can rename one workspace at a time or delete multiple selected workspaces together after a confirmation. '
        + 'Already open PDFs remain open when using Open, and duplicates are not opened again. Missing files are reported. '
        + 'Workspaces are stored as local INI files in the workspace folder beside the EXE; the PDF files themselves are not modified. '
        + 'Each workspace stores the PDFs in tab order, their page, zoom, scroll positions and thumbnail sidebar width, and the last active tab.');
      AddSection('Restore last session',
        'When closing the viewer, open documents and their view settings, including thumbnail sidebar widths, are saved locally. '
        + 'At the next normal start, choose Yes to restore them or No (Esc) to show the start page. '
        + 'Clear Always ask to remember Yes or No. Under Options > Session restoration, choose Ask again, Restore automatically or Open home page without asking. '
        + 'Opening a file directly skips the prompt. Saved workspaces are unaffected.');
      AddSection('Ribbon favorites', 'Right-click a ribbon button to add or remove a favorite or change its group. In Favorites > Manage, drag entries to reorder them and optionally select Favorites as the default ribbon. Favorites are stored locally. The Fit Page button and the complete zoom drop-down can also be added to Favorites by right-clicking. Zoom settings are automatically synchronized between the drop-downs in View and Favorites.');
      AddSection('4. Navigate documents', '');
      AddSection('Go to a page',
        'Use the page navigation controls on View or click a page thumbnail.');
      AddSection('Keyboard navigation',
        'Home jumps to the beginning of the PDF; End jumps to the end. Page Up and Page Down scroll smoothly by one viewport in continuous mode or switch to the previous or next page (spread in two-page view).');
      AddSection('Hand Tool and panning',
        'Click Hand tool on the View tab to move a zoomed PDF page by dragging with the left mouse button. ' +
        'The button is highlighted in orange while the Hand Tool is active. The pointer changes to a hand when the tool is active and to a closed hand while dragging. ' +
        'Release the mouse button to stop panning. Alt + left mouse drag also pans the page without selecting Hand Tool. ' +
        'Hold the middle mouse button (mouse wheel) and drag to pan horizontally or vertically, regardless of the selected tool. Release it to resume normal tool behavior. Choose another tool to turn off Hand Tool. In continuous view, mouse wheel scrolling uses the Windows scroll-line setting, DPI-scaled steps and smooth movement.');
      AddSection('Table of contents and loading',
        'Use Contents to display embedded PDF bookmarks. The first PDF page is prioritized; “Opening PDF…” disappears as soon as the first page has rendered. Visible toolbars are not unnecessarily redrawn while loading.');
      AddSection('Personal bookmarks', 'Open View > Personal bookmarks and choose Add bookmark or Show bookmarks. The page and thumbnail context menus also offer both commands for the clicked page. Right-click the bookmark list to add, rename or delete a bookmark; single-click a bookmark to jump to its page. Drag bookmarks to reorder them, or use the context menu to sort by name or page, filter the list and delete multiple selected bookmarks. New bookmarks also restore the saved zoom and page-relative scroll position; bookmarks created for another page start at its top. Older bookmarks retain page-only navigation. One named bookmark per page is stored in Bookmarks.ini in the portable settings folder. The PDF remains unchanged.');
      AddSection('5. Adjust the view', '');
      AddSection('Full screen',
        'Press F11 to toggle full screen. Esc exits full screen.');
      AddSection('Display and navigation',
        'Use the arrow buttons to change pages. Zoom in predefined steps or click 100 % for original size. '
        + 'Fit page adjusts the current page to the viewport. Switch between one/two pages and continuous/page-by-page scrolling.');
      AddSection('Zoom levels and default zoom',
        'The zoom drop-down and the plus/minus buttons use the same predefined levels: 10, 25, 50, 75, 100, 125, 150, 175, 200, 250, 300, 400, 600, 800 and 1000 %. '
        + 'Choose Page width, Page height, Fit page or a percentage to adjust the view. '
        + 'Under Options > Default view > Default zoom, select the initial zoom for newly opened PDFs, including files opened from Windows Explorer. '
        + 'Last zoom uses the last remembered zoom setting. The default zoom is saved locally in the INI file. '
        + 'For oversized pages, zoom is limited to the supported rendering size. Restored workspaces and sessions retain their saved view settings.');
      AddSection('Split view and thumbnails',
        'Select two PDF tabs with Ctrl+Click, then choose Split view to display them side by side. '
        + 'Drag the divider to adjust the pane widths. Click inside a PDF or press Tab to change the active pane; '
        + 'a blue border identifies it. Each pane has three small buttons at the top left: '
        + 'close split view, search within that pane''s PDF, and show or hide its page thumbnails. '
        + 'In normal view, the thumbnail state (on or off) is saved permanently in FreePDFViewer.ini and applies to all currently open and subsequently opened PDFs, including after restarting the viewer. Split view always starts without thumbnails; each pane can show or hide its thumbnails independently. Returning to normal view restores the saved setting. '
        + 'The thumbnail button disappears when its sidebar is open and reappears when the sidebar is closed. '
        + 'F3 finds the next match in the active pane; Shift+F3 finds the previous match. '
        + 'Choose Split view again or use a split button to return to the single-pane view. '
        + 'The split button is available when two tabs are selected or split view is active. '
        + 'In split view, S toggles synchronized scrolling from the left PDF to the right PDF; '
        + 'Z toggles synchronized zoom. Both functions can be switched on or off independently. '
        + 'Split view is a comparison-only mode: editing, saving, printing and document properties are disabled in the ribbon. Page navigation and zoom act on the active pane.');
      AddSection('Image tools in the ribbon and zoom',
        'Use the Images ribbon group to zoom in or out, show the image at 100%, fit the entire image to the viewing area, '
        + 'or fit it to the available width. Fit to page centers the image in the viewing area. '
        + 'Hold Ctrl and turn the mouse wheel to zoom; without Ctrl, the wheel scrolls normally.');
      AddSection('Multipage TIFF navigation',
        'Open a multipage TIFF and use Previous TIFF / Next TIFF in the Images ribbon group to navigate its pages. '
        + 'Zoom and rotation are available for TIFF pages. '
        + 'Use Save as to export all pages as a new multipage TIFF, including individual page rotations. The original file is preserved.');
      AddSection('6. Search documents', '');
      AddSection('Search features on Home',
        'Local text search (Ctrl+F) and global PDF search (Ctrl+Shift+F) are available on the Home tab. '
        + 'These commands are disabled when no PDF is open. F3 finds the next match in the current PDF.');
      AddSection('Search modes and highlights',
        'Search open tabs (Ctrl+Shift+A) locates open PDF tabs by document name; it does not jump to a text match. '
        + 'Search PDF (Ctrl+F) finds text in the current PDF; Search all PDFs (Ctrl+Shift+F) searches across all open PDFs. '
        + 'Click inside the PDF page to clear temporary search highlights.');
      AddSection('Search PDF and Search all PDFs',
        'Search PDF searches the current PDF. Both search dialogs offer Match case and Whole words. The options are saved separately for each dialog and restored when the viewer is restarted. Only one search dialog can be open at a time. Press F3 for the next match and Shift+F3 for the previous one. Search all PDFs or press Ctrl+Shift+F to search all open PDF tabs. The button is available directly after opening PDFs from FreePDF64 without switching tabs. The search handler is also assigned to all tabs when PDFs are opened directly. A single click on a result displays the relevant PDF page and highlights the match. The global search window is hidden so the PDF can be viewed. Click Search all PDFs again to bring the search window back without starting a new search.');
      AddSection('Select and copy text with the mouse',
        'Drag the left mouse button over PDF text to select it with a light-blue highlight and outline. ' +
        'Double-click to select a word, then press Ctrl+C to copy the selection to the clipboard. ' +
        'Alt + drag pans a zoomed page. The PDF file is not modified. ' +
        'Scanned pages without a text layer cannot be selected this way.');
      AddSection('7. Comments and highlights', '');
      AddSection('Highlight text and rectangular areas',
        'In Edit mode, enable Highlight text and drag the left mouse button over the desired words or text passages. '
        + 'For selections across multiple lines, the highlighted areas follow the selected text. '
        + 'Hold Shift while dragging with the left mouse button to select a freely sized rectangular area, including image areas. '
        + 'A blue outline shows the selected rectangle while dragging and disappears when the mouse button is released. '
        + 'Choose the highlight color using Color.... Highlights are saved as PDF annotations; save changes with Save As.');
      AddSection('Text comments on PDF pages',
        'Enable Add comment on the Annotations tab, click a position on the PDF page and enter your comment '
        + 'in the multiline text field. A yellow speech-bubble icon marks the comment. '
        + 'Move the mouse over the icon to display your comment, including line breaks. '
        + 'Right-click the icon for Edit comment or Delete comment. '
        + 'To move a comment, hold Ctrl, grab the yellow comment icon with the left mouse button and drag it. '
        + 'The icon follows the mouse pointer immediately, with the pointer centered on the icon. '
        + 'Release the mouse button to place the comment at its new position. '
        + 'Comments are stored as PDF annotations when you save the PDF and can be '
        + 'edited again after reopening, provided the document permissions allow it.');
      AddSection('Comment overview',
        'Right-click a PDF page or a thumbnail and choose Manage comments to list all PDF notes with their page numbers. '
        + 'Double-click a comment to jump to its page. Edit and Delete use the existing PDF annotation functions.');
      AddSection('Undo and redo text and highlights',
        'Use Undo and Redo on the Edit tab to undo or redo inserted text and highlights '
        + 'in the order they were created. This does not apply to other drawings or page operations. '
        + 'The editing history belongs to the open document and is reset when the document is closed or saved.');
      AddSection('8. Edit PDF pages', '');
      AddSection('Thumbnails and editing PDF pages',
        'At high DPI the initial sidebar is more compact; saved workspace widths take precedence. ' +
        'Click the thumbnail icon at the top left to open the PDF file’s thumbnail view. A normal left-click clears previous selections, selects only the clicked thumbnail and displays that page. Use Ctrl+Click to add or remove individual pages from the selection and Shift+Click to select a range. A blue border indicates the currently displayed page; a red border indicates a selected thumbnail. If the current page is also selected, both borders appear (blue outside, red inside). Press Esc to clear the thumbnail selection without closing the thumbnail view. Right-click to delete or rotate selected pages together, use Extract page(s)… to save them as a separate PDF, or choose Insert PDF before page… / Insert PDF after page… to insert all pages of another PDF at the selected position. The Page ribbon also provides Insert PDF before / after; without a thumbnail selection, the current page is used. ' +
        'Use “Extract page...” in the PDF page context menu to save the clicked page as a separate PDF file. The thumbnail selection remains unchanged. '
        + 'Drag a thumbnail with the left mouse button held down to change the PDF page order. Drag one or more selected thumbnails onto another loaded PDF tab to append pages. Choose Yes to copy, No to move, or Cancel. Save both documents after moving. Forms, JavaScript PDFs and pending edits are excluded. Page thumbnails automatically resize when you widen or narrow the left sidebar with the mouse. Save the modified PDF with Save As…. The original remains unchanged when extracting pages.');
      AddSection('Fast rotation without a temporary PDF file',
        'Pages are rotated directly in the open PDFium document in memory. The original file is not overwritten immediately; changes become permanent only when saved.');
      AddSection('Copy and move pages between PDF tabs', 'Select one or more thumbnails and drag them onto another PDF tab. Choose Copy or Move. Pages are appended in their original order. Moving requires confirmation; source pages are removed only after successful import. Save the modified documents. Safety checks may prevent transfers involving interactive forms, JavaScript or pending edits.');
      AddSection('Merge PDF files and selected pages',
        'Choose File > Merge PDFs... (below Extract PDF images...) to combine PDF files already open in tabs. '
        + 'Tick the files to include and enter pages separately for each PDF: All, 3, 2-5, '
        + '1, 4, 8 or 1-3, 7, 10-12. Select a row and use the arrow buttons to change '
        + 'the PDF order; its page selection moves with it. Click the question-mark '
        + 'button in the merge dialog for help. Save the result as a new PDF. '
        + 'Original PDFs are not modified; unsaved changes in open tabs are not included.');
      AddSection('9. Objects and watermarks', '');
      AddSection('Insert text into PDF pages',
        'In Edit mode, enable Insert text and click the desired position on a PDF page. '
        + 'Type in the input field displayed over the page. Hold Ctrl and drag with the left mouse button to move the input field; '
        + 'drag its bottom-right resize handle to adjust its width and height. '
        + 'Press Enter to insert the text or Esc to cancel. '
        + 'Choose the font, font size, text color, bold, italic and underline in the ribbon for text and hyperlinks. The font list contains the installed Windows fonts in alphabetical order. '
        + 'The text is inserted into the PDF page content; save changes with Save As.');
      AddSection('Insert images into PDF pages',
        'Choose "Insert image..." from the Insert tools menu, the PDF page context menu or the PDF thumbnail context menu. '
        + 'Select a PNG, JPEG, BMP or TIFF image (.tif/.tiff). For multi-page TIFF files, select the page to insert. A preview appears on the PDF page; click with the left mouse button to place it. '
        + 'Drag with the left mouse button to move the placed image until saving. Drag a corner handle to resize it visually. '
        + 'Press Esc to discard the preview. Saving embeds the placed image; no Enter confirmation is required. Use Undo and Redo before saving to undo or restore placement, movement and resizing. '
        + 'Save the PDF and reopen it to check the result. The image is embedded in the PDF page content.');
      AddSection('Edit existing PDF objects: move, resize and rotate',
        'Choose Edit > Edit PDF objects to enable the object editing mode. '
        + 'Click existing text, an image or a vector path to select it. '
        + 'Drag the selected object to move it; drag the lower-right selection handle to resize it. '
        + 'Use the rotation handle above the selection to rotate the object with live preview and angle display; hold Shift to snap to 15-degree increments. The cursor shows a fixed left-right arrow. '
        + 'The selection frame stays visible after a transformation. Use arrow keys for 1-pixel steps or Shift+arrow keys for 10-pixel steps. '
        + 'Press Esc once to exit object editing. Use Undo and Redo for object transformations, '
        + 'then save the PDF and reopen it to verify the changes. '
        + 'Complex drawings may contain multiple independent PDF objects.');
      AddSection('Object placement and formatting', 'Move inserted text, images and hyperlinks before confirming with OK; Esc cancels pending placement. Text and hyperlinks share font, size, bold, italic and underline controls. Hyperlinks are blue; text color remains selectable for normal text.');
      AddSection('Text watermarks',
        'Right-click in the PDF thumbnail pane and select Add text watermark. Enter the text, '
        + 'then choose font size, opacity, rotation angle and whether to apply it to the current page '
        + 'or all pages. Save the PDF to keep the watermark.');
      AddSection('Image watermarks',
        'Choose Add image watermark in the PDF thumbnail context menu. Select a JPG or PNG image '
        + 'and set its size, opacity, rotation and page range. Save the PDF to keep the result.');
      AddSection('Undo and redo watermarks',
        'After inserting a text or image watermark, the Tools toolbar is shown so that Undo and Redo ' +
        'are accessible. A watermark applied to all pages can be undone or restored as one action. ' +
        'Check the result before saving the PDF.');
      AddSection('Add and move hyperlinks',
        'Choose Add hyperlink in the PDF thumbnail context menu, then drag a rectangle on the PDF page. '
        + 'Enter the visible text and a web or email link target. The link appears blue and underlined. '
        + 'Hover to see the link target and a hand cursor. Hold Ctrl and drag with the left mouse button '
        + 'to move the hyperlink text, underline and clickable area together. Save the PDF to keep the changes. '
        + 'These editing features are available for PDF files only, not images.');
      AddSection('Automatic HTTPS for hyperlinks',
        'When adding a hyperlink, a web address without http:// or https:// automatically receives https://. '
        + 'Existing http:// and https:// prefixes remain unchanged. Email addresses use mailto:. '
        + 'For example, example.com becomes https://example.com.');
      AddSection('Correct an invalid hyperlink target',
        'If a hyperlink address is invalid, the input dialog remains available for correction. ' +
        'The entered display text is retained and the link target can be edited.');
      AddSection('Manage hyperlinks',
        'Right-click the PDF thumbnail pane and choose Manage hyperlinks to list URI links ' +
        'with page number, display text and destination. Select a link to jump to its page, ' +
        'change its destination or delete the clickable link annotation. When deleting a link, ' +
        'the visible text remains. Save the PDF to preserve your changes.');
      AddSection('10. Forms and signatures', '');
      AddSection('Interactive PDF forms (AcroForm)',
        'Fill in text fields and multiline notes directly in the PDF. Supported forms include checkboxes, radio buttons, drop-down lists and PDF list boxes. '
        + 'Use Tab to move between editable fields. Hidden, invisible and non-viewable fields are skipped.');
      AddSection('Form choices, required fields and Unicode',
        'Select a single entry or multiple entries in supported list boxes (Ctrl for multiple selection). '
        + 'Field labels and values may contain Unicode characters, including accented letters and German umlauts. '
        + 'Required fields and read-only field properties are respected where supported by the PDF form.');
      AddSection('Multiline form editing',
        'Press Enter or Shift+Enter to insert line breaks in multiline form fields. '
        + 'The editor uses a readable font size while typing.');
      AddSection('Form field highlighting and zoom',
        'Interactive form fields can be highlighted for easier identification. '
        + 'The temporary text editor scales with the PDF zoom level, including during active editing.');
      AddSection('JavaScript (V8) and automatic calculations',
        'Supported AcroForm JavaScript actions can validate field entries and update calculated values, '
        + 'including totals affected by checkboxes and radio buttons. Calculated results on other pages '
        + 'are refreshed when displayed without having to save and reopen the PDF. '
        + 'JavaScript compatibility depends on the form and the PDFium/V8 implementation.');
      AddSection('Static XFA forms',
        'Supported static XFA forms can be edited using their interactive fields. When saving, '
        + 'the corresponding XFA datasets are synchronized with the AcroForm field values where '
        + 'the form structure allows it. Dynamic XFA and every possible XFA form are not guaranteed to work.');
      AddSection('Save completed PDF forms',
        'Save the completed PDF and reopen it to check the entered values and selections. '
        + 'Use Save As to preserve the original document when needed. Some forms may depend on PDF features not supported by this viewer.');
      AddSection('Draw or import a signature',
        'Right-click a PDF page or a PDF thumbnail and choose Add signature. '
        + 'Draw with the mouse, import a PNG file, or select a previously saved signature. '
        + 'The signature can be stored locally in the portable Signaturen folder as an unencrypted PNG.');
      AddSection('Place and adjust a signature',
        'Choose the width in millimetres (5–200) using the number field or slider. '
        + 'Click the slider track for 10 mm steps or use the arrow keys for 1 mm steps. '
        + 'Before confirming, move the signature by dragging or with the arrow keys '
        + '(Shift plus arrow keys moves 10 pixels); resize proportionally using the corner handles. '
        + 'Press Enter to insert it into the PDF, or Esc to cancel. '
        + 'The transparent background is retained; save the PDF to preserve the signature.');
      AddSection('Manage saved signatures',
        'Open Saved signatures to select, rename or delete local signatures. '
        + 'The thumbnail grid rearranges when the window is resized. '
        + 'Local PNG files are not encrypted and should be protected accordingly.');
      AddSection('11. Privacy and redaction', '');
      AddSection('Secure redaction: preview and finalization',
        'Choose Mark for redaction on the Redaction tab and drag rectangles over the content to be removed. '
        + 'These rectangles are only a preview: the underlying PDF content remains intact and searchable until finalization. '
        + 'Use Undo and Redo to adjust pending rectangles, or Esc to discard them. '
        + 'The orange Apply redaction button is located on the Redaction tab. '
        + 'It is enabled once at least one redaction rectangle has been marked. '
        + 'Click the button, review the confirmation and save the result as a new PDF file. '
        + 'Affected pages are fully rasterized at 300 DPI with the black redactions applied permanently. '
        + 'Text selection and text search are no longer available on those pages. Bookmarks are not retained. '
        + 'The original PDF is not overwritten. Inspect the saved PDF before sharing it.');
      AddSection('Redaction inspection report',
        'With Edit and Redaction (Preview) active and at least one rectangle marked, press Ctrl+Shift+R to display the inspection report. '
        + 'The report counts marked, analyzed and failed regions and intersecting page objects: text, images, paths/vectors and other objects. '
        + 'It distinguishes fully contained from partially intersecting objects, lists partial counts by object type and reports objects with unknown bounds. '
        + 'It also counts affected annotations, including comments/markup, form/signature widgets and other annotations, plus duplicate hits across rectangles. '
        + 'The report is an analysis of the marked areas, not proof that content has already been removed. '
        + 'If any region fails inspection, finalization is blocked and no output file is created.');
      AddSection('Secure redaction: button and saved result',
        'The Apply redaction button is on the Redaction tab. It is highlighted orange only while Redaction (Preview) is selected; '
        + 'when another drawing tool is selected, the orange highlight disappears and the button is disabled. '
        + 'The finalization command first checks all marked regions, asks for confirmation and opens a Save As dialog. '
        + 'The original file cannot be selected as the output. Affected pages are rasterized at 300 DPI with the black regions applied; '
        + 'the generated PDF is checked again. Review the output visually and verify that confidential content is no longer searchable or extractable before sharing. '
        + 'The security check does not provide a complete forensic guarantee. An additional independent review is recommended for highly confidential documents.');
      AddSection('12. Manage documents', '');
      AddSection('Print',
        'Choose Home > Print for the active PDF.');
      AddSection('Editing and saving',
        'Edit opens the annotation and drawing tools. Visual redaction draws black rectangles over text, but the underlying text is NOT removed and can still be extracted. Do not use this for secure redaction of confidential information. Save changes with Save As….');
      AddSection('Save As and unsaved changes',
        'Save As suggests the source PDF folder. When closing modified PDFs, the confirmation lists '
        + 'the affected file names and offers Save all, Do not save or Cancel.');
      AddSection('Rotate, save and print images',
        'Rotate images 90 degrees left or right using the Images ribbon group. A changed image is indicated by an orange Save button. '
        + 'Zooming, scrolling and fitting do not mark an image as changed. '
        + 'Use Save as to save a supported single-page image; cancelling keeps the change indicator. '
        + 'Printing is available from the Images ribbon group.');
      AddSection('Send PDF and image files by email',
        'Choose Send by email under File > Send. The current file is preselected in the file dialog; use Ctrl or Shift to select multiple PDFs and images. On the start page, right-click a recent file to attach it directly. Save changes first. A compatible Simple MAPI email application is required; the message opens for editing and is not sent automatically.');
      AddSection('PDF inspector', 'Document information, PDF object editing, Font overview, Page analysis and Image analysis are available via Ctrl+D. The font overview shows embedding status and recognizable embedded font program formats. Page analysis includes page formats and rotation. Image analysis lists nested images individually, with pixel dimensions, DPI and color space where available.');
      AddSection('Editing PDF metadata',
        'Open Document Properties and choose Edit metadata. You can edit Title, Author, Subject, Keywords and Creator. '
        + 'Select Save As and enter a destination filename. You can create a new PDF or confirm replacement of an existing destination PDF. '
        + 'The viewer first writes a temporary PDF, checks the result with PDFium and only then publishes it. '
        + 'If saving fails or you cancel the Save As dialog, your entries remain in the metadata editor. '
        + 'The currently open source PDF cannot be overwritten directly; choose a different filename. '
        + 'The writer supports selected classic, stream-based and hybrid cross-reference structures and selected XMP packets, including supported FlateDecode variants. '
        + 'Some complex XMP structures, filters and PDF variants may still be rejected. '
        + 'Encrypted and digitally signed PDFs are deliberately protected. '
        + 'After saving, open the output PDF and check its document properties.');
      AddSection('Font embedding', 'The font overview reports embedding status where supported by PDFium, including fonts in nested form objects. Embedded font program formats are identified where available; nested text, vector and image objects are counted separately.');
      AddSection('Attachments and document properties',
        'PDF attachments are files embedded in a PDF, such as invoices, spreadsheets or supplementary documents. This lets related files be shared and archived together. A small asterisk (*) on the paperclip indicates that the currently displayed PDF contains embedded attachments. Without an asterisk, no embedded attachments have been detected. The tooltip always reads “Show PDF attachments” regardless of whether attachments are available. Click the paperclip to show or hide the attachment list and view or extract embedded files. The attachment window opens near the upper left edge of the document area. Document properties provide information about the PDF and its security settings.');
      AddSection('13. Tools and export', '');
      AddSection('Visual comparison of two PDFs',
        'Select two open PDF tabs and choose "Visually compare PDFs..." from the split-view menu. '
        + 'A separate comparison window displays both pages side by side with a centered divider. '
        + 'Differences are highlighted in color. Use Previous and Next to navigate between difference regions; '
        + 'Show marks and Hide marks toggle the colored outlines without hiding either PDF. '
        + 'Page navigation changes the compared page pair. The comparison runs in the background, '
        + 'shows progress and can be cancelled. Small text changes are detected while minor rendering '
        + 'and anti-aliasing variations are filtered to reduce false highlights. '
        + 'The comparison window remembers its last size. Both original PDF files remain unchanged.');
      AddSection('Active editing and measurement tools',
        'When an editing or measurement tool is active, its toolbar button is shown in bold with an orange accent. '
        + 'The highlighting disappears when the tool is deactivated or another tool takes over.');
      AddSection('Measure rectangles on PDF pages',
        'Choose Measure on the Tools tab. '
        + 'Drag a rectangle on a PDF page with the left mouse button. '
        + 'Its width is displayed above the rectangle and its height beside the left edge. '
        + 'You can create multiple measurement rectangles on a document. Press Esc to exit measurement mode.');
      AddSection('Measurement units and drawing scale',
        'Select millimetres (mm), centimetres (cm) or inches (in) on the Tools tab. '
        + 'Use Drawing scale to enter a ratio such as 1:1 or 1:50. '
        + 'The displayed dimensions take the selected scale and unit into account.');
      AddSection('Edit measurements and undo or redo',
        'Right-click a measurement rectangle to remove it. '
        + 'Use Undo and Redo on the Edit tab to reverse or restore measurement changes. '
        + 'When the Tools toolbar is hidden, measurement overlays are hidden temporarily; '
        + 'select Measure again to display them.');
      AddSection('Measurement report and CSV export',
        'Open Measurement report from the Measure drop-down. '
        + 'The report lists the page, measurement number, width, height, unit and scale. '
        + 'Use Copy report to copy the table or Save as CSV to export it. '
        + 'Close returns to the PDF without changing the measurements.');
      AddSection('Save measurements and manage comments',
        'Save the PDF with Save As to retain measurement rectangles and their dimensions '
        + 'as PDF annotations. Saved measurements can also be displayed in compatible '
        + 'PDF readers such as Adobe Reader. After reopening the PDF, '
        + 'choose Manage comments to find the saved measurements; '
        + 'double-click an entry to jump to its page.');
      AddSection('Export PDF pages as images',
        'On the File tab, in the Export group, select Export pages as images... '
        + 'Choose PNG, JPEG or TIFF, the current page, all pages or a page range, '
        + 'and 150, 300 or 600 DPI. Each page is exported as a separate image. '
        + 'Ctrl+S opens the regular PDF Save As dialog.');
      AddSection('Export PDF pages as text',
        'On the File tab, in the Export group, select Export pages as text... The viewer extracts the available PDF text '
        + 'into a UTF-8 .txt file and suggests the folder of the current PDF. The completion dialog can be closed with Esc. '
        + 'Scanned pages without a text layer require OCR, which is not part of this export.');
      AddSection('Extract embedded PDF images',
        'Choose “Extract PDF images...” to list image objects embedded in the PDF, including their page number, image number, pixel dimensions and original JPEG information when available. '
        + 'Select an image to see its preview; use Ctrl for multiple selection or the Select all and Clear selection buttons. '
        + 'Export selected image objects as original data where supported (JPEG, otherwise PNG), or convert them to PNG, JPEG or TIFF. '
        + 'The Entire page (PNG/JPEG/TIFF) options render complete PDF pages, including all visible content, rather than extracting only individual embedded image objects. '
        + 'Some PDFs store one visible picture as multiple horizontal image strips. The preview may display the complete assembled page, while individual-image export still saves the separate strips. '
        + 'Choose Entire page to save the complete appearance. The dialog remembers its window size in FreePDFViewer.ini and closes with Esc.');
      AddSection('Export document properties', 'Export any selection of the five inspector views as PDF, UTF-8 text or CSV without changing the original document. PDF and text reports use aligned property and value columns, section headings and wrapped values.');
      AddSection('14. Settings', '');
      AddSection('Language and default view',
        'Use the Options tab for language, theme and default view.');
      AddSection('Select a theme',
        'Five themes are available: Standard, Modern Light, Classic Gray, Classic Blue and '
        + 'Ice Gray. The VCL Ribbon is color-matched to the selected '
        + 'theme as far as the selected design permits. The File button and some surfaces '
        + 'retain their native Windows appearance. Choose a theme from the Theme drop-down on the Options tab.');
      AddSection('Default layout',
        'Under Options, choose Automatic, Single-page view, Two-page view, Page by page or Continuous. Automatic uses the PDF page layout when available; otherwise single-page continuous view is used. The setting is saved in the INI file. Restored workspaces and sessions take precedence.');
      if not RunningAlongsideFreePDF64 then
      AddSection('Options: standalone viewer',
          'On the File ribbon tab, the Options group is located next to the File group. '
          + 'Start with Windows launches the viewer when the current Windows user signs in; a check mark indicates the current state. '
          + 'Start minimized starts the viewer minimized when no PDF is opened. If Minimize to notification area on close is also enabled, it starts in the Windows notification area. '
          + 'The minimized-start setting is stored in FreePDFViewer.ini. If you move the portable EXE, configure the Windows startup path again. '
          + 'Associate PDFs... opens the Windows PDF file-association setup. Windows 10/11 require you to confirm the default PDF app yourself.');
      AddSection('Options: notification area',
        'Minimize to notification area on close is available both in standalone mode and when the viewer runs from the FreePDF64 folder. '
        + 'When enabled, closing the window minimizes the viewer to the Windows notification area instead of exiting. '
        + 'The ZIP edition stores settings beside the EXE. The setting is saved in FreePDFViewer.ini in the settings directory. File > Exit closes the viewer; unsaved changes may still trigger a save prompt.');
      AddSection('4K and high-DPI dialogs',
        'Global PDF search and saved workspace management use DPI-aware spacing, line heights and buttons. '
        + 'Workspace dialogs for saving, renaming, deleting and displaying messages also scale their window sizes and wrap text.');
      AddSection('15. Keyboard shortcuts', '');
      AddSection('Files and search',
        'Ctrl+O: Open; Ctrl+S: Save; Ctrl+W: Close tab; Ctrl+D: Document properties; Ctrl+F: Search PDF; Ctrl+Shift+F: Search all PDFs; Ctrl+Shift+A: Search open tabs; F3 / Shift+F3: Next / previous match; Ctrl+C: Copy selected text.');
      AddSection('Navigation, forms and help',
        'Home / End: Start / end of document; Page Up / Down: Scroll or change pages; F11: Full screen; F7: Required fields report; F8 / Shift+F8: Next / previous form field; F1: Feature overview; Alt+F4: Close window. Esc exits a tool, dialog or active tab depending on context.');
      AddSection('16. Troubleshooting and support', '');
      AddSection('Frequently asked questions',
        'Cannot find text? Scanned pages without a text layer require OCR. Missing edits? Save the edited document. Incomplete workspace? Check that the saved file paths still exist.');
      AddSection('Error logging',
        'The viewer automatically records handled program errors in FreePDF_Error.log beside the EXE. ' +
        'Each entry contains the date and time, thread ID, error context, exception type and message. ' +
        'The error message is still displayed in the viewer. The EXE folder must be writable for the log to be saved. ' +
        'This error log is separate from FreePDF64ViewerLog.txt, which records attachment-management actions.');
      AddSection('Log file',
        'The viewer logs attachment-management actions in FreePDF64ViewerLog.txt. The file is stored beside the EXE and is created or appended as needed. The folder must be writable.');
      AddSection('Project page and more information',
        'https://github.com/FreePDF64/FreePDF64ViewerPortable');
      AddSection('17. Appendix', '');
      AddSection('Glossary and version information',
        'AcroForm: interactive PDF form fields. DPI: dots per inch. Workspace: saved document collection with view settings. Find the current version under Help > About and release information on the project page.');
      AddSection('Tabler Icons: license and redistribution',
        'The Ribbon icon artwork is from Tabler Icons by Paweł Kuna and contributors, '
        + 'distributed under the MIT License. The complete original license text is '
        + 'included in TablerIcons/LICENSE.txt and must accompany redistributed copies '
        + 'that include these icons. The project itself remains licensed under GNU GPL v3. '
        + 'See Help → About for third-party notices and the official project link: '
        + 'https://github.com/tabler/tabler-icons');
    end
    else
    begin
      AddTOC([
        '1. Einführung',
        '2. Erste Schritte',
        '3. Dokumente öffnen und organisieren',
        '4. Navigation im Dokument',
        '5. Ansicht anpassen',
        '6. Dokumente durchsuchen',
        '7. Kommentare und Markierungen',
        '8. PDF-Seiten bearbeiten',
        '9. Objekte und Wasserzeichen',
        '10. Formulare und Unterschriften',
        '11. Datenschutz und Schwärzung',
        '12. Dokumentverwaltung',
        '13. Werkzeuge und Export',
        '14. Einstellungen',
        '15. Tastenkombinationen',
        '16. Problemlösung und Support',
        '17. Anhang']);
      AddSection('1. Einführung', '');
      AddSection('Zweck und Dateiformate',
        'Öffnen, lesen, vergleichen und bearbeiten Sie PDFs sowie JPG-, JPEG-, PNG-, BMP-, TIF- und TIFF-Dateien. Der Viewer ist eine portable Windows-64-Bit-Anwendung.');
      AddSection('2. Erste Schritte', '');
      AddSection('Installation und Programmstart',
        'Entpacken Sie die ZIP-Ausgabe vollständig in einen beschreibbaren Ordner und starten Sie die Viewer-EXE.');
      AddSection('Ribbon-Befehle und hochauflösende Symbole',
        'Das VCL-Ribbon ordnet die Befehle nach Aufgaben. Unter Datei finden Sie '
        + 'das Speichern und den Export von PDFs, Seiten und eingebetteten Bildern. '
        + 'Unter Bearbeiten finden Sie Objektbearbeitung, Text, Bilder, Hyperlinks, Anlagen und Wasserzeichen. Unter Hilfe stehen '
        + 'Design, Sprache und Programminformationen zur Verfügung. '
        + 'Die Ribbon-Symbole basieren auf originalen Tabler-SVGs und sind für hohe '
        + 'Bildschirmauflösungen aufbereitet. PDF- und Bildwerkzeuge sind im Ribbon integriert.');
      AddSection('Ribbon-Registerkarten und Befehle',
        'Beim Öffnen der ersten PDF wird Ansicht gewählt. Bildwerkzeuge erscheinen ausschließlich bei Bilddateien. ' +
        'Datei: Dateifunktionen (einschließlich PDF speichern unter...), Senden (E-Mail), Export, Dokumenteigenschaften (Strg+D) und Beenden. Start: Öffnen, Speichern, Drucken, Arbeitsbereiche und Suche. Ansicht: Zoom, Layout, Navigation, Handwerkzeug, Registerkartenvorschau, Bilder und Vergleich. Anmerkungen: Hervorhebungen, Kommentare und Zeichnen. Bearbeiten: PDF-Objekte, Rückgängig/Wiederholen, Text, Bilder, Hyperlinks, Anlagen, Wasserzeichen und Schrift. Ausfüllen: Feldnavigation, Pflichtfelder und Unterschriften. Seite: Löschen, Drehen, Extrahieren und Zusammenführen. Schwärzung: optische und endgültige Schwärzung. Messen: Messung. Optionen: Designs, Sprache, Standardlayout, Standardvergrößerung und Startoptionen. Hilfe: Updates und Funktionsübersicht (F1).');
      AddSection('3. Dokumente öffnen und organisieren', '');
      AddSection('PDF-Dateien öffnen',
        'Über „Datei → PDF öffnen …“, Strg+O oder per Drag&Drop. Mehrere PDFs werden in eigenen Tabs geöffnet.');
      AddSection('Bilddateien öffnen',
        'JPG-, JPEG-, PNG-, BMP-, TIF- und TIFF-Dateien können zusammen mit PDFs geöffnet werden. '
        + 'Jede Datei erhält eine eigene Registerkarte. Beim Wechsel zwischen Bild- und PDF-Registerkarten '
        + 'müssen die Dateien nicht erneut geöffnet werden. Beim Öffnen eines Bildes wird die Ribbon-Registerkarte „Ansicht“ gewählt. Die Gruppe „Vergleichen“ wird bei Bildern ausgeblendet und steht bei PDFs zur Verfügung.');
      AddSection('Zuletzt geöffnete PDF-Dateien auf der Startseite',
        'Wenn kein PDF geöffnet ist, zeigt die scrollbar gestaltete Startseite die letzten 15 geöffneten PDF-Dateien. '
        + 'Die Einträge erscheinen platzsparend in zwei Spalten nebeneinander; bei schmalem Fenster in einer Spalte. '
        + 'Neben dem Dateinamen und Dateipfad wird ein kleines Vorschaubild der ersten PDF-Seite angezeigt. '
        + 'Ein Klick auf den Eintrag oder das Vorschaubild öffnet die PDF-Datei. '
        + 'Per Rechtsklick können Sie einen Eintrag aus der Liste entfernen oder den Dateiordner öffnen. '
        + 'Mit „Verlauf löschen“ entfernen Sie die gesamte Liste nach einer Bestätigung. '
        + 'Der Verlauf wird in FreePDFViewer.ini gespeichert. Vorschaubilder liegen als BMP-Dateien im Ordner Thumbnails im Einstellungsverzeichnis. Beim Start werden Vorschaubilder gelöscht, die älter als 30 Tage sind; „Verlauf löschen“ entfernt zusätzlich alle gespeicherten Vorschaubilder.');
      AddSection('Geschlossene PDFs wieder öffnen',
        'Klicken Sie auf der leeren Startseite mit der rechten Maustaste. '
        + 'Unter „Geschlossene PDFs wieder öffnen“ finden Sie zuletzt geschlossene Dokumente. '
        + 'Nicht verfügbare Einträge sind ausgegraut.');
      AddSection('Tabs verwalten',
        'Das × im Tab, die mittlere Maustaste oder Strg+W schließen ein PDF. Bei ungespeicherten Änderungen erscheint eine Rückfrage. '
        + 'Ziehen Sie eine Registerkarte, um sie zu verschieben. Benachbarte Registerkarten gleiten zur Seite. Loslassen übernimmt die Reihenfolge, Esc bricht ab.');
      AddSection('Benannte PDF-Arbeitsbereiche',
        'Über „Arbeitsbereiche > Arbeitsbereiche verwalten...“ verwalten Sie Ihre gespeicherten Arbeitsbereiche. '
        + 'Mit „Arbeitsbereiche > Arbeitsbereich speichern...“ speichern Sie die aktuelle PDF-Sammlung. '
        + 'Das Arbeitsbereiche-Symbol öffnet die Verwaltung mit der linken Maustaste und speichert einen Arbeitsbereich mit der rechten Maustaste. '
        + 'Das Verwaltungsfenster erscheint mittig über dem Viewer und zeigt Name, Speicherdatum und PDF-Anzahl. '
        + 'Über das Suchfeld filtern Sie Arbeitsbereiche nach ihrem Namen. Klicken Sie auf die Spaltenüberschriften „Name“, „Speicherdatum“ oder „Enthaltene Dateien“, um zu sortieren; ein weiterer Klick kehrt die Reihenfolge um. '
        + 'Die zuletzt gewählte Sortierspalte und Sortierrichtung werden in der FreePDFViewer.ini gespeichert und beim nächsten Öffnen wiederhergestellt. '
        + 'Mit Strg+Klick wählen Sie mehrere Arbeitsbereiche einzeln aus oder ab, mit Umschalt+Klick markieren Sie einen zusammenhängenden Bereich und mit Strg+A alle angezeigten Arbeitsbereiche. '
        + 'Mit „Inhalt anzeigen...“ sehen Sie die gespeicherten PDF-Dateipfade eines einzelnen Arbeitsbereichs, ohne ihn zu öffnen. '
        + 'Ein Doppelklick oder Enter öffnet einen Arbeitsbereich; mit „Öffnen“ laden Sie alle ausgewählten Arbeitsbereiche. '
        + 'Mit „Arbeitsbereich wiederherstellen“ werden nach Prüfung ungespeicherter Änderungen die bisher geöffneten PDFs geschlossen und anschließend alle ausgewählten Arbeitsbereiche geladen. '
        + 'Einzelne Arbeitsbereiche können umbenannt werden; mehrere markierte Arbeitsbereiche lassen sich nach einer gemeinsamen Sicherheitsabfrage löschen. '
        + 'Beim normalen Öffnen bleiben bereits geöffnete PDFs erhalten; doppelte Dateien werden nicht erneut geöffnet. Fehlende Dateien werden gemeldet. '
        + 'Arbeitsbereiche liegen als lokale INI-Dateien im Arbeitsbereichsordner neben der EXE; die PDF-Dateien selbst bleiben unverändert. '
        + 'Gespeichert werden die PDFs in Tab-Reihenfolge, je PDF Seite, Zoomstufe, Scrollposition und Breite der Miniaturansicht sowie der zuletzt aktive Tab.');
      AddSection('Letzte Sitzung wiederherstellen',
        'Beim Beenden werden geöffnete Dokumente und ihre Ansichtseinstellungen einschließlich der Breite der Miniaturansichten lokal gespeichert. '
        + 'Beim nächsten normalen Start stellt Ja die Sitzung wieder her; Nein (Esc) öffnet die Startseite. '
        + 'Ohne Immer nachfragen wird Ja oder Nein gespeichert. Unter Optionen > Sitzungswiederherstellung stehen Erneute Nachfrage, Automatisch wiederherstellen und Startseite ohne Nachfrage zur Auswahl. '
        + 'Beim direkten Öffnen einer Datei entfällt die Nachfrage. Gespeicherte Arbeitsbereiche bleiben unverändert.');
      AddSection('Ribbon-Favoriten', 'Per Rechtsklick auf eine Ribbon-Schaltfläche Favoriten hinzufügen, entfernen oder die Gruppe ändern. Unter Favoriten > Verwalten die Reihenfolge per Drag & Drop ändern und optional Favoriten als Standard-Ribbon wählen. Die Favoriten werden lokal gespeichert. Auch die Schaltfläche „Seite anpassen“ und das vollständige Zoom-Dropdown „Ganze Seite“ können per Rechtsklick zu den Favoriten hinzugefügt werden. Die Zoom-Einstellungen werden automatisch zwischen den Dropdowns in Ansicht und Favoriten synchronisiert.');
      AddSection('4. Navigation im Dokument', '');
      AddSection('Direkt zu einer Seite wechseln',
        'Verwenden Sie unter Ansicht die Seitennavigation oder klicken Sie auf eine Seitenminiatur.');
      AddSection('Tastaturnavigation',
        'Pos1 springt zum Dokumentanfang, Ende zum Dokumentende. Bild hoch und Bild runter scrollen in der durchgehenden Ansicht flüssig um eine Bildschirmhöhe oder wechseln in der seitenweisen Ansicht zur vorherigen bzw. nächsten Seite (Doppelseite in der Doppelansicht).');
      AddSection('Hand-Werkzeug und Seiten verschieben',
        'Klicken Sie unter „Ansicht“ auf „Handwerkzeug“, um eine vergrößerte PDF-Seite mit gedrückter linker Maustaste zu verschieben. ' +
        'Der Button ist bei aktiviertem Hand-Werkzeug orange hervorgehoben. Der Mauszeiger zeigt eine Hand und während des Ziehens eine geschlossene Hand. ' +
        'Beim Loslassen endet das Verschieben. Mit Alt + linker Maustaste können Sie die Seite auch ohne ausgewähltes Hand-Werkzeug verschieben. ' +
        'Halten Sie die mittlere Maustaste (Mausrad) gedrückt und ziehen Sie die PDF horizontal oder vertikal, unabhängig vom ausgewählten Werkzeug. Nach dem Loslassen gilt wieder dessen normale Mausbedienung. Beim Werkzeugwechsel wird das Handwerkzeug ausgeschaltet. In der fortlaufenden Ansicht berücksichtigt das Mausrad die Windows-Einstellung für Scrollzeilen, DPI-skalierte Schritte und eine sanfte Scrollbewegung.');
      AddSection('Inhaltsverzeichnis und Laden',
        'Über „Inhalte“ zeigen Sie die eingebetteten PDF-Lesezeichen an. ' +
        'Die erste PDF-Seite wird bevorzugt geladen; „PDF wird geöffnet...“ ' +
        'verschwindet, sobald die erste Seite gerendert ist. ' +
        'Beim Laden werden bereits sichtbare Symbolleisten nicht unnötig neu gezeichnet.');
      AddSection('Persönliche Lesezeichen', 'Öffnen Sie Ansicht > Persönliche Lesezeichen und wählen Sie Lesezeichen hinzufügen oder Lesezeichen anzeigen. Beide Befehle stehen auch im Kontextmenü der PDF-Seite und der Miniaturansicht für die angeklickte Seite zur Verfügung. Über das Kontextmenü der Lesezeichenliste können Sie Lesezeichen hinzufügen, umbenennen oder löschen. Ein einfacher Linksklick auf ein Lesezeichen springt zur entsprechenden Seite. Lesezeichen lassen sich per Drag & Drop anordnen, über das Kontextmenü nach Namen oder Seitenzahl sortieren, filtern und bei Mehrfachauswahl löschen. Neue Lesezeichen stellen auch die gespeicherte Zoomstufe und seitenrelative Scrollposition wieder her; Lesezeichen für eine andere Seite beginnen am Seitenanfang. Ältere Lesezeichen springen weiterhin nur zur Seite. Pro Seite wird ein benanntes Lesezeichen in Bookmarks.ini im portablen Einstellungsordner gespeichert. Die PDF bleibt unverändert.');
      AddSection('5. Ansicht anpassen', '');
      AddSection('Vollbild',
        'Drücken Sie F11 zum Ein- oder Ausschalten des Vollbildmodus. ESC beendet den Vollbildmodus.');
      AddSection('Anzeige und Navigation',
        'Mit der PDF-Werkzeugleiste Seiten wechseln, zoomen, Seiten einpassen, zwei Seiten oder die durchgehende Anzeige wählen.');
      AddSection('Zoom, 100 % und Seitennavigation',
        'Mit den Pfeiltasten zur vorherigen oder nächsten Seite wechseln. Der direkte 100-%-Button zeigt die Originalgröße; '
        + 'die Zoomtasten verwenden feste Stufen. „Seite anpassen“ passt die aktuelle Seite an den sichtbaren Bereich an.');
      AddSection('Zoomstufen und Standardvergrößerung',
        'Das Zoom-Dropdown und die Plus-/Minus-Schaltflächen verwenden dieselben festen Zoomstufen: 10, 25, 50, 75, 100, 125, 150, 175, 200, 250, 300, 400, 600, 800 und 1000 %. '
        + 'Wählen Sie „Seitenbreite“, „Seitenhöhe“, „Ganze Seite“ oder einen Prozentwert, um die Ansicht anzupassen. '
        + 'Unter „Optionen > Standardansicht > Standardvergrößerung“ legen Sie die Vergrößerung beim Öffnen neuer PDFs fest, auch beim Öffnen über den Windows-Explorer. '
        + '„Letzte Vergrößerung“ verwendet die zuletzt gemerkte Vergrößerung. Die Standardvergrößerung wird lokal in der INI-Datei gespeichert. '
        + 'Bei zu großen Seiten wird die Vergrößerung auf die technisch darstellbare Größe begrenzt. Wiederhergestellte Arbeitsbereiche und Sitzungen behalten ihre gespeicherten Ansichtseinstellungen.');
      AddSection('Zweifensteransicht und Miniaturen',
        'Mit Strg+Klick zwei PDF-Registerkarten auswählen und über „Ansicht teilen“ nebeneinander anzeigen. '
        + 'Den Mitteltrenner mit der Maus verschieben, um die Fensterbreiten anzupassen. '
        + 'Mit einem Klick in ein PDF oder mit der Tab-Taste zwischen den Teilfenstern wechseln; '
        + 'ein blauer Rahmen kennzeichnet das aktive Fenster. Links oben in jedem Teilfenster befinden sich '
        + 'drei kleine Schaltflächen: Teilung beenden, Text im jeweiligen PDF suchen und dessen '
        + 'Seitenminiaturen ein- oder ausblenden. Bei geöffneter Seitenleiste verschwindet der '
        + 'Miniaturbutton und erscheint nach dem Schließen wieder. '
        + 'In der normalen Ansicht wird der Zustand der Miniaturansicht (eingeschaltet oder ausgeschaltet) dauerhaft in FreePDFViewer.ini gespeichert und gilt für alle bereits geöffneten sowie später geöffneten PDF-Dateien, auch nach einem Neustart. Die Zweifensteransicht startet immer ohne Miniaturansichten; diese lassen sich für beide Teilfenster unabhängig voneinander ein- und ausschalten. Nach dem Beenden der Zweifensteransicht wird die gespeicherte Einstellung der normalen Ansicht wiederhergestellt. '
        + 'F3 sucht im aktiven Teilfenster weiter, Umschalt+F3 rückwärts. '
        + 'Über „Ansicht teilen“ oder einen Teilungsbutton zur Einfensteransicht zurückkehren. '
        + 'Der Teilungsbutton ist bei zwei ausgewählten Registerkarten oder aktiver Teilung verfügbar. '
        + 'In der Zweifensteransicht schaltet S das synchrone Scrollen vom linken zum rechten PDF ein oder aus. '
        + 'Mit Z lässt sich der Zoomfaktor des rechten PDFs an den linken koppeln. '
        + 'Beide Funktionen sind unabhängig voneinander zuschaltbar.');
      AddSection('Bildwerkzeuge im Ribbon und Zoom',
        'Über die Ribbon-Gruppe „Bilder“ können Sie vergrößern, verkleinern, 100 % wählen, das ganze Bild '
        + 'an den Anzeigebereich oder an dessen Breite anpassen. Beim Einpassen wird das Bild zentriert. '
        + 'Mit Strg + Mausrad zoomen Sie das Bild; ohne Strg wird wie gewohnt gescrollt.');
      AddSection('Mehrseitige TIFF-Dateien',
        'Bei mehrseitigen TIFFs wechseln Sie im Ribbon über „TIFF zurück“ und „TIFF weiter“ zwischen den Seiten; '
        + 'die Seitenanzeige zeigt die aktuelle Position. Zoomen und Drehen sind auch hier möglich. '
        + 'Über „Speichern unter...“ werden alle Seiten einschließlich ihrer individuellen Drehungen '
        + 'als neue mehrseitige TIFF-Datei gespeichert. Das Original bleibt unverändert.');
      AddSection('6. Dokumente durchsuchen', '');
      AddSection('Suchfunktionen unter Start',
        'Die lokale Textsuche (Strg+F) und die globale PDF-Suche (Strg+Umschalt+F) ' +
        'finden Sie unter „Start“. Ohne geöffnete PDF sind die Befehle deaktiviert. ' +
        'F3 sucht die nächste Fundstelle innerhalb der aktuellen PDF.');
      AddSection('Sucharten und Markierungen',
        '„Geöffnete Registerkarten suchen“ (Strg+Umschalt+A) sucht nach geöffneten PDF-Tabs, nicht nach Textstellen. '
        + '„PDF durchsuchen“ (Strg+F) durchsucht die aktuelle PDF, „Alle PDFs durchsuchen“ (Strg+Umschalt+F) alle geöffneten PDFs. '
        + 'Ein Klick in die PDF-Seite entfernt die temporären Suchmarkierungen.');
      AddSection('PDF durchsuchen und Alle PDFs durchsuchen',
        '„PDF durchsuchen“ durchsucht die aktuelle PDF. Beide Suchdialoge bieten die Optionen „Groß-/Kleinschreibung beachten“ und „Ganze Wörter“. Die Einstellungen werden für beide Dialoge getrennt gespeichert und nach einem Programmneustart wiederhergestellt. Es kann jeweils nur ein Suchdialog geöffnet sein. Mit F3 springen Sie zum nächsten Treffer, mit Umschalt+F3 zum vorherigen Treffer. ' +
        '„Alle PDFs durchsuchen“ oder Strg+Umschalt+F durchsucht alle geöffneten PDF-Registerkarten. Die Schaltfläche ist direkt nach dem Öffnen der PDFs aus FreePDF64 verfügbar, ohne Registerwechsel. Auch beim direkten Start mit PDF-Dateien wird der Such-Handler für alle Registerkarten gesetzt. ' +
        'Ein einfacher Klick auf einen Treffer zeigt die entsprechende PDF-Seite an und hebt die Fundstelle hervor. Das globale Suchfenster wird dabei ausgeblendet. Über „Alle PDFs durchsuchen“ lässt es sich wieder in den Vordergrund holen, ohne die Suche erneut auszuführen.');
      AddSection('Text mit der Maus auswählen und kopieren',
        'Mit gedrückter linker Maustaste über den Text ziehen, um ihn hellblau mit einem Rahmen zu markieren. ' +
        'Ein Doppelklick wählt ein Wort aus. Mit Strg+C kopieren Sie die Auswahl in die Zwischenablage. ' +
        'Alt + Ziehen verschiebt eine vergrößerte Seite. Die PDF-Datei bleibt unverändert. ' +
        'Bei gescannten Seiten ohne Textebene ist keine Textauswahl möglich.');
      AddSection('7. Kommentare und Markierungen', '');
      AddSection('Text und rechteckige Bereiche hervorheben',
        'Im Bearbeitungsmodus „Text hervorheben“ aktivieren und mit gedrückter linker Maustaste '
        + 'über einzelne Wörter oder Textabschnitte ziehen. Bei mehrzeiliger Auswahl folgen die Markierungen dem ausgewählten Text. '
        + 'Mit gedrückter Umschalttaste und linker Maustaste lässt sich auch ein beliebiger rechteckiger Bereich '
        + 'aufziehen, beispielsweise über Bildern. Während des Ziehens zeigt ein blauer Rahmen den gewählten Bereich; '
        + 'beim Loslassen verschwindet er. Die Hervorhebungsfarbe über „Farbe...“ auswählen. '
        + 'Hervorhebungen werden als PDF-Annotationen gespeichert; Änderungen über „Speichern unter...“ sichern.');
      AddSection('Textkommentare auf PDF-Seiten',
        'In der Werkzeugleiste „Kommentar“ aktivieren, auf die gewünschte Stelle der PDF-Seite klicken '
        + 'und den Kommentar mehrzeilig eingeben. Eine gelbe Sprechblase kennzeichnet die Notiz. '
        + 'Beim Überfahren des Symbols mit der Maus erscheint der eigene Kommentartext einschließlich Zeilenumbrüchen. '
        + 'Per Rechtsklick stehen „Kommentar bearbeiten“ und „Kommentar löschen“ zur Verfügung. '
        + 'Zum Verschieben Strg gedrückt halten, das gelbe Kommentarsymbol mit der linken Maustaste greifen und ziehen. '
        + 'Das Symbol folgt unmittelbar dem Mauszeiger, der mittig auf dem Symbol liegt. '
        + 'Beim Loslassen der Maustaste wird der Kommentar an der neuen Position abgelegt. '
        + 'Beim Speichern werden Kommentare als echte PDF-Anmerkungen übernommen und können nach erneutem Öffnen '
        + 'weiter bearbeitet werden, sofern die Dokumentberechtigungen dies zulassen.');
      AddSection('Kommentarübersicht',
        'Über das Kontextmenü einer PDF-Seite oder der Miniaturansicht → „Kommentare verwalten...“ werden alle PDF-Notizen mit Seitenzahl und Text angezeigt. '
        + 'Ein einfacher Linksklick auf ein Lesezeichen springt zur entsprechenden Seite. Bearbeiten und Löschen verwenden die vorhandene Kommentarfunktion.');
      AddSection('Text und Hervorhebungen rückgängig machen und wiederholen',
        'Mit den gebogenen Pfeilsymbolen „Rückgängig“ und „Wiederholen“ in der Textwerkzeugleiste '
        + 'lassen sich eingefügter PDF-Text und Hervorhebungen in ihrer Bearbeitungsreihenfolge '
        + 'zurücknehmen und wiederherstellen. Andere Zeichnungen und Seitenbearbeitungen sind nicht enthalten. '
        + 'Der Verlauf gehört zum geöffneten Dokument und wird beim Schließen oder Speichern zurückgesetzt.');
      AddSection('8. PDF-Seiten bearbeiten', '');
      AddSection('Miniaturansicht und PDF-Seiten bearbeiten',
        'Bei hoher DPI-Skalierung ist die Seitenleiste beim Öffnen kompakter; gespeicherte Arbeitsbereichsbreiten haben Vorrang. ' +
        'Über Klick auf das Miniaturansicht-Symbol links oben öffnen Sie die Miniaturansicht der PDF-Datei. Ein einfacher Linksklick hebt bisherige Markierungen auf, markiert nur die angeklickte Miniatur und zeigt die entsprechende Seite an. Mit Strg+Klick fügen Sie einzelne Seiten zur Auswahl hinzu oder entfernen sie daraus; mit Umschalt+Klick wählen Sie einen zusammenhängenden Seitenbereich aus. Ein blauer Rahmen kennzeichnet die aktuell angezeigte Seite, ein roter Rahmen eine markierte Miniatur. Ist die aktuelle Seite zugleich markiert, erscheinen beide Rahmen (blau außen, rot innen). Mit Esc heben Sie die Markierung auf, ohne die Miniaturansicht zu schließen. ' +
        'Per Rechtsklick lassen sich mehrere markierte Seiten gemeinsam löschen, drehen oder über „Seite(n) extrahieren...“ ' +
        'als eigenständige neue PDF-Datei speichern. Mit „PDF einfügen vor Seite...“ oder „PDF einfügen nach Seite...“ fügen Sie alle Seiten einer anderen PDF-Datei an der ausgewählten Position ein. Im Ribbon „Seite“ unter „Seitenverwaltung“ stehen „PDF davor einfügen...“ und „PDF danach einfügen...“ ebenfalls zur Verfügung; ohne Miniaturauswahl gilt die aktuelle Seite. Über das Kontextmenü der PDF-Seite können Sie mit „Seite extrahieren...“ die angeklickte Seite als eigenständige PDF-Datei speichern. Die Miniaturauswahl bleibt unverändert. ' +
        'Per Ziehen mit gedrückter linker Maustaste können Sie Seiten in der PDF-Reihenfolge verschieben. Ziehen Sie eine oder mehrere markierte Miniaturen auf eine andere vollständig geladene PDF-Registerkarte, um Seiten anzuhängen. Ja kopiert, Nein verschiebt, Abbrechen verwirft die Aktion. Nach dem Verschieben beide Dokumente speichern. Formulare, JavaScript-PDFs und offene Bearbeitungen sind ausgeschlossen. ' +
        'Die Größe der Seitenminiaturen passt sich automatisch an, wenn Sie die linke Seitenleiste mit der Maus verbreitern oder verkleinern. ' +
        'Die geänderte PDF können Sie über „Speichern unter...“ sichern. ' +
        'Das Original bleibt beim Extrahieren unverändert.');
      AddSection('Schnelles Drehen ohne temporaere PDF-Datei',
        'Seiten werden im geoeffneten PDFium-Dokument direkt im Speicher gedreht. ' +
        'Das Original wird dadurch nicht sofort ueberschrieben. ' +
        'Die Aenderungen werden erst beim Speichern dauerhaft uebernommen.');
      AddSection('Seiten zwischen PDF-Registerkarten kopieren und verschieben', 'Markieren Sie eine oder mehrere Miniaturansichten und ziehen Sie diese auf eine andere PDF-Registerkarte. Wählen Sie Kopieren oder Verschieben. Die Seiten werden in ursprünglicher Reihenfolge am Ende angehängt. Verschieben erfordert eine Bestätigung; Quellseiten werden erst nach erfolgreichem Import entfernt. Speichern Sie die geänderten Dokumente. Sicherheitsprüfungen können die Übertragung bei interaktiven Formularen, JavaScript oder offenen Bearbeitungen verhindern.');
      AddSection('PDF-Dateien und ausgewählte Seiten zusammenführen',
        'Über „Datei > PDFs zusammenführen...“ (direkt unter „PDF-Bilder extrahieren...“) können Sie PDF-Dateien aus '
        + 'geöffneten Registerkarten zu einer neuen PDF zusammenführen. '
        + 'Wählen Sie die gewünschten Dateien per Kontrollkästchen und geben Sie '
        + 'für jede PDF eigene Seiten an: Alle, 3, 2-5, 1, 4, 8 oder 1-3, 7, 10-12. '
        + 'Mit den Pfeiltasten ändern Sie die Reihenfolge; die Seitenangabe bleibt '
        + 'der jeweiligen PDF zugeordnet. Über die Schaltfläche mit dem Fragezeichen '
        + 'öffnen Sie die Dialoghilfe. Das Ergebnis wird als neue PDF gespeichert. '
        + 'Die Originaldateien bleiben unverändert; ungespeicherte Änderungen '
        + 'geöffneter PDFs werden nicht übernommen.');
      AddSection('9. Objekte und Wasserzeichen', '');
      AddSection('Text in PDF-Seiten einfügen',
        'Im Bearbeitungsmodus „Text einfügen“ aktivieren und auf die gewünschte Stelle der PDF-Seite klicken. '
        + 'Den Text in das eingeblendete Eingabefeld schreiben. Mit gedrückter Strg-Taste und linker Maustaste '
        + 'lässt sich das Eingabefeld verschieben; am Ziehgriff unten rechts können Breite und Höhe verändert werden. '
        + 'Mit Enter den Text einfügen oder mit Esc abbrechen. '
        + 'Im Ribbon Schriftart, Schriftgröße, Textfarbe, Fett, Kursiv und Unterstrichen für Text und Hyperlinks auswählen. Die Schriftartenliste enthält die installierten Windows-Schriftarten in alphabetischer Reihenfolge. '
        + 'Der Text wird als PDF-Seiteninhalt eingefügt; Änderungen über „Speichern unter...“ sichern.');
      AddSection('Bilder in PDF-Seiten einfügen',
        'Wählen Sie „Bild einfügen...“ im Werkzeugmenü „Einfügen...“, im Kontextmenü der PDF-Seite oder im Kontextmenü der PDF-Miniaturansichten. '
        + 'Wählen Sie ein PNG-, JPEG-, BMP- oder TIFF-Bild (.tif/.tiff). Bei mehrseitigen TIFF-Dateien wählen Sie die gewünschte Seite. Die Vorschau erscheint auf der PDF-Seite; mit einem Linksklick platzieren Sie das Bild. '
        + 'Mit der linken Maustaste können Sie das platzierte Bild bis zum Speichern verschieben. '
        + 'Über die Eckpunkte lässt sich die Größe direkt mit der Maus verändern. '
        + 'Beim Speichern wird das platzierte Bild übernommen; Enter ist nicht erforderlich. Mit Esc verwerfen Sie die Vorschau. '
        + 'Mit „Rückgängig“ und „Wiederholen“ können Sie vor dem Speichern das Platzieren, Verschieben und Skalieren rückgängig machen und wiederholen. '
        + 'Speichern Sie die PDF und öffnen Sie sie zur Kontrolle erneut. Das Bild wird als PDF-Seiteninhalt eingefügt.');
      AddSection('Vorhandene PDF-Objekte verschieben, skalieren und drehen',
        'Unter „Bearbeiten > PDF-Objekte bearbeiten“ den Objektmodus aktivieren. '
        + 'Vorhandene Texte, Bilder oder Vektorpfade anklicken, um sie auszuwählen. '
        + 'Das markierte Objekt mit gedrückter linker Maustaste verschieben oder '
        + 'über den rechten unteren Eckgriff skalieren. '
        + 'Mit dem Drehgriff oberhalb des Auswahlrahmens das Objekt bei sichtbarer Live-Vorschau und Winkelanzeige drehen. Umschalt rastet in 15°-Schritten ein. Der Mauszeiger zeigt einen festen Links-Rechts-Pfeil. '
        + 'Der Auswahlrahmen bleibt nach einer Änderung sichtbar. Pfeiltasten verschieben um 1 Pixel, Umschalt+Pfeiltasten um 10 Pixel. '
        + 'Einmal ESC beendet die Objektbearbeitung. Rückgängig/Wiederholen unterstützt Objekttransformationen. '
        + 'Änderungen speichern und die PDF erneut öffnen. '
        + 'Komplexe Zeichnungen können aus mehreren getrennten PDF-Objekten bestehen.');
      AddSection('Objektplatzierung und Schriftformatierung', 'Verschieben Sie eingefügte Texte, Bilder und Hyperlinks vor der Bestätigung mit OK. ESC verwirft die Platzierung. Text und Hyperlinks verwenden gemeinsame Einstellungen für Schriftart, Größe, Fett, Kursiv und Unterstrichen. Hyperlinks sind blau; die Textfarbe normaler Texte bleibt wählbar.');
      AddSection('Textwasserzeichen hinzufügen',
        'Klicken Sie mit der rechten Maustaste in die PDF-Miniaturansicht und wählen Sie '
        + '„Textwasserzeichen hinzufügen...“. Geben Sie den Text ein und wählen Sie Schriftgröße, '
        + 'Deckkraft, Drehwinkel sowie die aktuelle oder alle Seiten. Speichern Sie anschließend die PDF.');
      AddSection('Bildwasserzeichen hinzufügen',
        'Wählen Sie „Bildwasserzeichen hinzufügen...“ im Kontextmenü der PDF-Miniaturansicht. '
        + 'Wählen Sie eine JPG- oder PNG-Datei und stellen Sie Größe, Deckkraft, Drehwinkel und '
        + 'Seitenbereich ein. Speichern Sie anschließend die PDF.');
      AddSection('Wasserzeichen rückgängig machen und wiederholen',
        'Nach dem Einfügen eines Text- oder Bildwasserzeichens wird die Symbolleiste „Werkzeuge“ ' +
        'eingeblendet, damit Rückgängig und Wiederholen erreichbar sind. Ein Wasserzeichen auf ' +
        'allen Seiten kann als gemeinsamer Schritt rückgängig gemacht und wiederhergestellt werden. ' +
        'Prüfen Sie das Ergebnis vor dem Speichern der PDF.');
      AddSection('Hyperlinks hinzufügen und verschieben',
        'Wählen Sie „Hyperlink hinzufügen...“ im Kontextmenü der PDF-Miniaturansicht und ziehen Sie '
        + 'mit der Maus einen Bereich auf der PDF-Seite auf. Geben Sie den sichtbaren Anzeigetext und '
        + 'eine Webadresse oder E-Mail-Adresse ein. Der Text erscheint blau und unterstrichen. '
        + 'Beim Überfahren zeigt ein Hinweis das Linkziel und der Mauszeiger wird zur Hand. '
        + 'Mit gedrückter Strg-Taste und linker Maustaste verschieben Sie Text, Unterstrich und '
        + 'anklickbaren Linkbereich gemeinsam. Speichern Sie die PDF, um die Änderungen zu übernehmen. '
        + 'Diese Bearbeitungsfunktionen stehen nur für PDF-Dateien zur Verfügung, nicht für Bilder.');
      AddSection('HTTPS bei Hyperlinks automatisch ergänzen',
        'Beim Hinzufügen eines Hyperlinks wird einer Webadresse ohne http:// oder https:// automatisch https:// vorangestellt. '
        + 'Bereits vorhandene http://- und https://-Angaben bleiben unverändert. E-Mail-Adressen erhalten mailto:. '
        + 'Beispiel: beispiel.de wird zu https://beispiel.de.');
      AddSection('Ungültige Hyperlink-Adresse korrigieren',
        'Bei einer ungültigen Hyperlink-Adresse bleibt der Eingabedialog zur Korrektur verfügbar. ' +
        'Der eingegebene Anzeigetext bleibt erhalten; das Linkziel kann berichtigt werden.');
      AddSection('Hyperlinks verwalten',
        'Klicken Sie mit der rechten Maustaste in die PDF-Miniaturansicht und wählen Sie ' +
        '„Hyperlinks verwalten...“. Die Übersicht zeigt URI-Hyperlinks mit Seitenzahl, ' +
        'Anzeigetext und Linkziel. Sie können zur betreffenden Seite springen, das Linkziel ' +
        'ändern oder die anklickbare Linkannotation löschen. Beim Löschen bleibt der sichtbare ' +
        'Text erhalten. Speichern Sie die PDF, um die Änderungen zu übernehmen.');
      AddSection('10. Formulare und Unterschriften', '');
      AddSection('Interaktive PDF-Formulare (AcroForm)',
        'Textfelder und mehrzeilige Notizfelder direkt in der PDF ausfüllen. Unterstützt werden außerdem Kontrollkästchen, Optionsfelder, Dropdown-Listen und echte PDF-Listenfelder. '
        + 'Mit Tab wechseln Sie zwischen bearbeitbaren Feldern. Versteckte, unsichtbare und nicht anzeigbare Felder werden übersprungen.');
      AddSection('Auswahlfelder, Pflichtfelder und Unicode',
        'In unterstützten Listenfeldern können Sie einzelne oder mit Strg mehrere Einträge auswählen. '
        + 'Feldbezeichnungen und Werte können Unicode-Zeichen einschließlich Umlauten und Sonderzeichen enthalten. '
        + 'Pflichtfelder und schreibgeschützte Feldeigenschaften werden berücksichtigt, soweit das PDF-Formular dies unterstützt.');
      AddSection('Mehrzeilige Formulareingabe',
        'In mehrzeiligen Formularfeldern erzeugen Enter und Umschalt+Enter Zeilenumbrüche. '
        + 'Die Schrift bleibt während der Eingabe gut lesbar.');
      AddSection('Formularhervorhebung und Zoom',
        'Interaktive Formularfelder können zur leichteren Erkennung hervorgehoben werden. '
        + 'Die Schrift des temporären Eingabeeditors passt sich dem PDF-Zoom an, auch während einer aktiven Bearbeitung.');
      AddSection('JavaScript (V8) und automatische Berechnungen',
        'Unterstützte AcroForm-JavaScript-Aktionen können Eingaben prüfen und berechnete Werte aktualisieren, '
        + 'auch bei Änderungen von Kontrollkästchen und Optionsfeldern. Berechnungsergebnisse auf anderen '
        + 'Seiten werden beim Anzeigen aktualisiert, ohne dass die PDF zuvor gespeichert und erneut '
        + 'geöffnet werden muss. Die JavaScript-Kompatibilität hängt vom Formular und von PDFium/V8 ab.');
      AddSection('Statische XFA-Formulare',
        'Unterstützte statische XFA-Formulare lassen sich über ihre interaktiven Felder bearbeiten. '
        + 'Beim Speichern werden die zugehörigen XFA-Datensätze mit den AcroForm-Feldwerten synchronisiert, '
        + 'soweit die Formularstruktur dies zulässt. Dynamische XFA-Formulare und beliebige XFA-Strukturen '
        + 'werden nicht uneingeschränkt unterstützt.');
      AddSection('Ausgefüllte PDF-Formulare speichern',
        'Speichern Sie die ausgefüllte PDF und öffnen Sie sie erneut, um Eingaben und Auswahlen zu kontrollieren. '
        + 'Mit „Speichern unter...“ können Sie bei Bedarf das Original erhalten. Manche Formulare benötigen PDF-Funktionen, die dieser Viewer nicht unterstützt.');
      AddSection('Unterschrift zeichnen oder importieren',
        'Klicken Sie mit der rechten Maustaste auf eine PDF-Seite oder eine PDF-Miniatur '
        + 'und wählen Sie „Unterschrift hinzufügen...“. Zeichnen Sie mit der Maus, '
        + 'importieren Sie eine PNG-Datei oder wählen Sie eine gespeicherte Unterschrift. '
        + 'Die Signatur kann als unverschlüsselte PNG-Datei im portablen Ordner „Signaturen“ gespeichert werden.');
      AddSection('Unterschrift platzieren und anpassen',
        'Stellen Sie die Breite zwischen 5 und 200 mm über Zahlenfeld oder Schieberegler ein. '
        + 'Ein Klick in die Reglerspur ändert den Wert um 10 mm, die Pfeiltasten um 1 mm. '
        + 'Vor dem Übernehmen können Sie die Unterschrift mit der Maus oder den Pfeiltasten verschieben '
        + '(Umschalt + Pfeiltaste: 10 Pixel) und an den Eckpunkten proportional skalieren. '
        + 'Mit Enter wird die Unterschrift übernommen, mit Esc verworfen. '
        + 'Der transparente Hintergrund bleibt erhalten. Speichern Sie anschließend die PDF.');
      AddSection('Gespeicherte Unterschriften verwalten',
        'Gespeicherte Unterschriften können ausgewählt, umbenannt oder gelöscht werden. '
        + 'Die Vorschaubilder ordnen sich beim Ändern der Fenstergröße automatisch neu an. '
        + 'Beachten Sie, dass lokal gespeicherte PNG-Dateien nicht verschlüsselt sind.');
      AddSection('11. Datenschutz und Schwärzung', '');
      AddSection('Sichere Schwärzung: Vorschau und endgültige Anwendung',
        'Wählen Sie unter „Schwärzung“ die Funktion „Zum Schwärzen markieren“ und ziehen Sie Rechtecke über die zu entfernenden Inhalte. '
        + 'Die Rechtecke sind zunächst nur eine Vorschau: Der ursprüngliche PDF-Inhalt bleibt bis zur endgültigen Schwärzung erhalten und durchsuchbar. '
        + 'Mit „Rückgängig“ und „Wiederholen“ können Sie vorgemerkte Rechtecke bearbeiten; mit Esc verwerfen Sie diese. '
        + 'Die orange Schaltfläche „Endgültig schwärzen...“ befindet sich unter „Schwärzung“. '
        + 'Sie ist aktiv, sobald mindestens ein Schwärzungsrechteck vorgemerkt wurde. '
        + 'Klicken Sie darauf, bestätigen Sie den Vorgang und speichern Sie das Ergebnis als neue PDF-Datei. '
        + 'Betroffene Seiten werden vollständig mit 300 DPI gerastert; die schwarzen Schwärzungen sind fest eingearbeitet. '
        + 'Textauswahl und Textsuche sind auf diesen Seiten anschließend nicht mehr möglich. Lesezeichen werden nicht übernommen. '
        + 'Die Original-PDF wird nicht überschrieben. Prüfen Sie die neue Datei vor der Weitergabe.');
      AddSection('Schwärzungsprüfbericht',
        'Wenn „Bearbeiten“ und „Schwärzung (Vorschau)“ aktiv sind und mindestens ein Rechteck vorgemerkt ist, öffnen Sie den Prüfbericht mit Strg+Umschalt+R. '
        + 'Er zeigt die Anzahl vorgemerkter, analysierter und fehlgeschlagener Bereiche sowie betroffene Seitenobjekte: Text, Bilder, Pfade/Vektoren und sonstige Objekte. '
        + 'Er unterscheidet vollständig enthaltene und teilweise betroffene Objekte, gliedert teilweise betroffene Objekte nach Art und nennt Objekte mit unbekannten Grenzen. '
        + 'Zusätzlich werden betroffene Annotationen erfasst, darunter Kommentare/Markierungen, Formular-/Signatur-Widgets und sonstige Annotationen sowie Mehrfachtreffer durch mehrere Bereiche. '
        + 'Der Bericht analysiert die vorgemerkten Bereiche; er bedeutet nicht, dass Inhalte bereits entfernt wurden. '
        + 'Wenn ein Bereich nicht vollständig geprüft werden kann, wird die endgültige Schwärzung abgebrochen und keine Ausgabedatei erstellt.');
      AddSection('Sichere Schwärzung: Schaltfläche und Ausgabedatei',
        'Die Schaltfläche „Endgültig schwärzen...“ befindet sich unter „Schwärzung“. Sie ist nur beim Werkzeug „Schwärzung (Vorschau)“ orange hervorgehoben. '
        + 'Beim Wechsel zu einem anderen Zeichenwerkzeug verschwindet die orange Farbe und die Schaltfläche wird deaktiviert. '
        + 'Vor der endgültigen Schwärzung werden alle vorgemerkten Bereiche geprüft; danach folgen eine Sicherheitsabfrage und „Speichern unter...“. '
        + 'Die Originaldatei kann nicht als Ausgabedatei gewählt werden. Betroffene Seiten werden mit 300 DPI gerastert und die schwarzen Bereiche fest eingearbeitet; '
        + 'die neue PDF wird anschließend erneut geprüft. Kontrollieren Sie die Ausgabedatei vor der Weitergabe auch visuell und prüfen Sie, dass vertrauliche Inhalte nicht mehr suchbar oder extrahierbar sind. '
        + 'Die Sicherheitsprüfung bietet keine vollständige forensische Garantie. Bei besonders vertraulichen Dokumenten wird eine zusätzliche unabhängige Prüfung empfohlen.');
      AddSection('12. Dokumentverwaltung', '');
      AddSection('Drucken',
        'Wählen Sie Start > Drucken für das aktive PDF.');
      AddSection('Bearbeiten und Speichern',
        '„Bearbeiten“ öffnet die Markierungs- und Zeichenwerkzeuge. „Schwärzung (Vorschau)“ zeichnet schwarze Rechtecke über Text. ' +
        'Der darunterliegende Text wird NICHT entfernt und kann weiterhin extrahiert werden. Keine sichere Schwärzung vertraulicher Inhalte. ' +
        'Änderungen mit „Speichern unter...“ sichern.');
      AddSection('Speichern unter und ungespeicherte Änderungen',
        '„Speichern unter“ schlägt den Ordner der ursprünglichen PDF vor. '
        + 'Beim Schließen werden die Namen aller geänderten PDFs angezeigt; '
        + 'zur Auswahl stehen „Alle speichern“, „Nicht speichern“ und „Abbrechen“.');
      AddSection('Bilder drehen, speichern und drucken',
        'Mit den Symbolen drehen Sie Bilder um 90° nach links oder rechts. Nach einer Änderung '
        + 'wird der Speichern-Button orange. Zoomen, Scrollen und Einpassen gelten nicht als Änderung. '
        + 'Einzelne Bilder lassen sich über „Speichern unter...“ sichern; bei Abbruch bleibt die '
        + 'Änderungsanzeige bestehen. Die Ribbon-Gruppe „Bilder“ bietet auch eine Druckfunktion.');
      AddSection('PDFs und Bilder per E-Mail senden',
        'Wählen Sie „Per E-Mail senden...“ unter Datei > Senden. Die aktuelle Datei ist im Dateidialog vorausgewählt; mit Strg oder Umschalt wählen Sie mehrere PDFs und Bilder. Auf der Startseite können Sie eine zuletzt geöffnete Datei per Rechtsklick direkt anhängen. Speichern Sie Änderungen zuerst. Ein Simple-MAPI-kompatibles E-Mail-Programm ist erforderlich. Die Nachricht wird zur Bearbeitung geöffnet und nicht automatisch versendet.');
      AddSection('PDF-Inspektor', 'Über Strg+D stehen Dokumentinformationen, PDF-Objektbearbeitung, Schriftartenübersicht, Seitenanalyse und Bildanalyse zur Verfügung. Die Schriftartenübersicht zeigt Einbettungsstatus und erkennbare eingebettete Schriftprogrammformate. Die Seitenanalyse enthält Papierformate und Drehung. Die Bildanalyse listet auch verschachtelte Bilder einzeln auf, mit Pixelabmessungen, DPI und Farbraum, soweit verfügbar.');
      AddSection('PDF-Metadaten bearbeiten',
        'Öffnen Sie die Dokumenteigenschaften und wählen Sie „Metadaten bearbeiten...“. '
        + 'Sie können Titel, Autor, Betreff, Schlüsselwörter und Ersteller ändern. '
        + 'Wählen Sie „Speichern unter...“ und geben Sie eine Zieldatei an. Sie können eine neue PDF erstellen oder das Überschreiben einer vorhandenen Zieldatei bestätigen. '
        + 'Der Viewer schreibt zunächst eine temporäre PDF, prüft das Ergebnis mit PDFium und stellt die Datei erst danach bereit. '
        + 'Wenn das Speichern fehlschlägt oder Sie den Speicherdialog abbrechen, bleiben Ihre Eingaben im Metadatenfenster erhalten. '
        + 'Die aktuell geöffnete Quell-PDF kann nicht direkt überschrieben werden; wählen Sie einen anderen Dateinamen. '
        + 'Unterstützt werden ausgewählte klassische, streambasierte und hybride Querverweisstrukturen sowie ausgewählte XMP-Pakete einschließlich unterstützter FlateDecode-Varianten. '
        + 'Komplexe XMP-Strukturen, Filter und weitere PDF-Sonderfälle können weiterhin abgewiesen werden. '
        + 'Verschlüsselte und digital signierte PDFs bleiben bewusst geschützt. '
        + 'Öffnen Sie nach dem Speichern die Zieldatei und prüfen Sie ihre Dokumenteigenschaften.');
      AddSection('Schrifteinbettung', 'Die Schriftartenübersicht zeigt den Einbettungsstatus, soweit PDFium ihn bereitstellt, auch für Schriften in verschachtelten Formularobjekten. Erkennbare eingebettete Schriftprogrammformate werden angezeigt; verschachtelte Text-, Vektor- und Bildobjekte werden separat gezählt.');
      AddSection('Anlagen und Dokumenteigenschaften',
        'PDF-Anlagen sind Dateien, die direkt in ein PDF eingebettet sind, zum Beispiel Rechnungen, Tabellen oder ergänzende Dokumente. ' +
        'So lassen sich zusammengehörige Unterlagen gemeinsam weitergeben und archivieren. ' +
        'Ein kleines Sternchen (*) an der Büroklammer zeigt an, dass die aktuell angezeigte PDF eingebettete Anlagen enthält. Ohne Sternchen wurden keine eingebetteten Anlagen erkannt. ' +
        'Der Hinweistext lautet unabhängig vom Vorhandensein von Anlagen immer „PDF-Anlagen anzeigen“. Mit einem Klick auf die Büroklammer können Sie die Anlagenliste ein- oder ausblenden, eingebettete Dateien anzeigen und bei Bedarf extrahieren. ' +
        'Das Anlagenfenster öffnet sich nahe dem oberen linken Rand des Dokumentbereichs. Die Dokumenteigenschaften informieren unter anderem über das PDF und seine Sicherheitseinstellungen.');
      AddSection('13. Werkzeuge und Export', '');
      AddSection('Visueller Vergleich zweier PDF-Dateien',
        'Wählen Sie zwei geöffnete PDF-Registerkarten aus und rufen Sie im Menü der Zweifensteransicht '
        + '„PDFs visuell vergleichen...“ auf. Das separate Vergleichsfenster zeigt beide PDF-Seiten '
        + 'nebeneinander mit mittiger Trennlinie. Erkannte Unterschiede werden farbig umrahmt. '
        + 'Mit „Vorheriger“ und „Nächster“ wechseln Sie zwischen den Unterschiedsbereichen. '
        + '„Anzeigen“ und „Ausblenden“ schalten nur die farbigen Markierungen um; beide PDFs bleiben sichtbar. '
        + 'Über die Seitennavigation wählen Sie das nächste Seitenpaar. Der Vergleich wird im Hintergrund '
        + 'berechnet, zeigt den Fortschritt an und lässt sich mit „Abbrechen“ beenden. '
        + 'Auch kleine Textänderungen werden berücksichtigt; geringfügige Darstellungsabweichungen '
        + 'und Antialiasing werden gefiltert, um Fehlmarkierungen zu reduzieren. '
        + 'Die zuletzt verwendete Fenstergröße wird gespeichert. Die Original-PDF-Dateien bleiben unverändert.');
      AddSection('Aktive Bearbeitungs- und Messwerkzeuge erkennen',
        'Wenn ein Bearbeitungs- oder Messwerkzeug aktiv ist, wird die entsprechende Schaltfläche fett und orange hervorgehoben. '
        + 'Beim Beenden oder Wechseln des Werkzeugs verschwindet die Hervorhebung.');
      AddSection('Rechtecke auf PDF-Seiten messen',
        'Unter „Werkzeuge“ den Befehl „Messen“ wählen. '
        + 'Mit gedrückter linker Maustaste ein Rechteck auf der PDF-Seite aufziehen. '
        + 'Die Breite erscheint oberhalb des Rechtecks, die Höhe links daneben. '
        + 'Pro Dokument können mehrere Messrechtecke erstellt werden. Mit Esc den Messmodus beenden.');
      AddSection('Maßeinheiten und Zeichnungsmaßstab',
        'In der Messwerkzeugleiste Millimeter (mm), Zentimeter (cm) oder Zoll (in) auswählen. '
        + 'Über „Maßstab...“ ein Verhältnis wie 1:1 oder 1:50 festlegen. '
        + 'Die angezeigten Maße berücksichtigen die gewählte Einheit und den Maßstab.');
      AddSection('Messungen bearbeiten und rückgängig machen',
        'Ein Messrechteck mit der rechten Maustaste anklicken, um es zu löschen. '
        + 'Über „Rückgängig“ und „Wiederholen“ unter „Bearbeiten“ '
        + 'lassen sich Messänderungen zurücknehmen oder wiederherstellen. '
        + 'Beim Schließen der Werkzeug-Symbolleiste werden Messrechtecke vorübergehend ausgeblendet; '
        + 'durch erneutes Aktivieren von „Messen“ werden sie wieder angezeigt.');
      AddSection('Messbericht und CSV-Export',
        'Im Dropdown „Messen“ den Eintrag „Messbericht...“ öffnen. '
        + 'Der Bericht zeigt Seite, Nummer, Breite, Höhe, Einheit und Maßstab. '
        + 'Mit „Bericht kopieren“ die Tabelle in die Zwischenablage übernehmen '
        + 'oder mit „Als CSV speichern“ exportieren. '
        + '„Schließen“ beendet den Bericht, ohne die Messungen zu verändern.');
      AddSection('Messungen speichern und Kommentare verwalten',
        'Über „Speichern unter...“ die Messrechtecke einschließlich der Maßangaben '
        + 'als PDF-Anmerkungen sichern. Die gespeicherten Messungen sind auch '
        + 'in kompatiblen PDF-Anzeigeprogrammen wie Adobe Reader sichtbar. '
        + 'Nach dem erneuten Öffnen der PDF lassen sich die Messungen unter '
        + '„Kommentare verwalten...“ anzeigen. Ein Doppelklick auf einen Eintrag '
        + 'springt zur zugehörigen PDF-Seite.');
      AddSection('PDF-Seiten als Bilder exportieren',
        'Wählen Sie unter Datei > Export '
        + '„Seiten als Bilder exportieren...“. Wählen Sie PNG, JPEG oder TIFF, '
        + 'die aktuelle Seite, alle Seiten oder einen Seitenbereich sowie 150, 300 oder 600 DPI. '
        + 'Jede PDF-Seite wird als eigene Bilddatei exportiert. '
        + 'Strg+S öffnet weiterhin den normalen PDF-Dialog „Speichern unter...“.');
      AddSection('PDF-Seiten als Text exportieren',
        'Wählen Sie unter Datei > Export „Seiten als Text exportieren...“. '
        + 'Der extrahierbare PDF-Text wird als UTF-8-TXT-Datei gespeichert; als Speicherort wird der Ordner der geöffneten PDF vorgeschlagen. '
        + 'Die Abschlussmeldung kann mit ESC geschlossen werden. Eingescannte Seiten ohne Textebene benötigen eine separate OCR-Erkennung.');
      AddSection('Eingebettete PDF-Bilder extrahieren',
        'Über „PDF-Bilder extrahieren...“ werden eingebettete Bildobjekte mit Seitenzahl, Bildnummer, Pixelabmessungen und gegebenenfalls erkanntem JPEG-Originalformat aufgelistet. '
        + 'Ein Klick zeigt die Bildvorschau. Mit Strg können mehrere Bilder markiert werden; außerdem stehen „Alle auswählen“ und „Auswahl aufheben“ zur Verfügung. '
        + 'Ausgewählte Bildobjekte lassen sich möglichst im Originalformat (JPEG, andernfalls PNG) oder als PNG, JPEG und TIFF exportieren. '
        + 'Die Optionen „Ganze Seite (PNG/JPEG/TIFF)“ exportieren die vollständig gerenderte PDF-Seite einschließlich aller sichtbaren Inhalte, nicht nur die einzelnen eingebetteten Bilder. '
        + 'Manche PDFs speichern ein sichtbares Bild als mehrere waagerechte Bildstreifen. Die Vorschau kann dann das vollständige Seitenmotiv zeigen, während der Export einzelner Bilder weiterhin die getrennten Streifen speichert. '
        + 'Wählen Sie „Ganze Seite“, um die vollständige Darstellung zu speichern. Die Fenstergröße wird in FreePDFViewer.ini gespeichert; mit Esc schließen Sie das Fenster.');
      AddSection('Dokumenteigenschaften exportieren', 'Beliebige Bereiche der fünf Inspektoransichten als PDF, UTF-8-Text oder CSV exportieren, ohne das Originaldokument zu verändern. PDF- und Textberichte verwenden ausgerichtete Eigenschafts- und Wertespalten, Abschnittsüberschriften und Zeilenumbrüche.');
      AddSection('14. Einstellungen', '');
      AddSection('Sprache und Standardansicht',
        'Verwenden Sie die Registerkarte Optionen für Sprache, Design und Standardansicht.');
      AddSection('Design auswählen',
        'Fünf Designs stehen zur Auswahl: Standard, Modern Hell, Klassisch Grau, Klassisch Blau '
        + 'und Eisgrau. Das VCL-Ribbon übernimmt die Farben '
        + 'des ausgewählten Designs. Wählen Sie das Design im Dropdown „Design“ auf der Registerkarte Optionen.');
      AddSection('Standardlayout',
        'Unter „Optionen“ wählen Sie „Automatisch“, „Einzelansicht“, „Doppelansicht“, „Seitenweise“ oder „Durchgehend“. „Automatisch“ berücksichtigt die Layoutvorgabe der PDF; fehlt diese, wird die Einzelansicht mit durchgehendem Scrollen verwendet. Die Einstellung wird in der INI-Datei gespeichert. Gespeicherte Arbeitsbereiche und Sitzungen haben Vorrang.');
      if not RunningAlongsideFreePDF64 then
      AddSection('Optionen: Eigenständiger Viewer',
        'In der Ribbon-Registerkarte „Datei“ befindet sich die Gruppe „Optionen“ direkt neben der Gruppe „Datei“. ' +
        'Mit „Mit Windows starten“ wird der Viewer bei der Anmeldung des aktuellen Windows-Benutzers automatisch gestartet; ein Häkchen zeigt den Zustand an. ' +
        '„Beim Start minimieren“ startet den Viewer ohne geöffnetes PDF minimiert. Ist zusätzlich „Beim Schließen in den Infobereich“ aktiviert, startet er im Windows-Infobereich. ' +
        'Die Einstellung für den minimierten Start wird in FreePDFViewer.ini gespeichert. Nach dem Verschieben der portablen EXE muss der Autostartpfad erneut eingerichtet werden. ' +
        '„PDFs verknüpfen …“ öffnet die Einrichtung der PDF-Dateizuordnung. Unter Windows 10/11 muss die Standard-App vom Benutzer selbst bestätigt werden.');
      AddSection('Optionen: Infobereich',
        '„Beim Schließen in den Infobereich“ ist sowohl beim eigenständigen Viewer als auch beim Betrieb aus dem FreePDF64-Verzeichnis verfügbar. ' +
        'Ist die Option aktiviert, wird das Fenster beim Schließen in den Windows-Infobereich minimiert, statt das Programm zu beenden. ' +
        'Die ZIP-Version speichert Einstellungen neben der EXE. Die Einstellung wird in FreePDFViewer.ini im Einstellungsverzeichnis gespeichert. „Datei → Exit“ beendet den Viewer; bei ungespeicherten Änderungen kann eine Speicherabfrage erscheinen.');
      AddSection('4K- und High-DPI-Dialoge',
        'Die globale PDF-Suche und die Verwaltung gespeicherter Arbeitsbereiche verwenden ' +
        'DPI-gerechte Abstände, Zeilenhöhen und Schaltflächen. ' +
        'Auch die Arbeitsbereich-Dialoge zum Speichern, Umbenennen, Löschen und für Hinweise ' +
        'verwenden skalierte Fenstergrößen und umbrechende Texte.');
      AddSection('15. Tastenkombinationen', '');
      AddSection('Datei und Suche',
        'Strg+O: Öffnen; Strg+S: Speichern; Strg+W: Registerkarte schließen; Strg+D: Dokumenteigenschaften; Strg+F: PDF durchsuchen; Strg+Umschalt+F: Alle PDFs durchsuchen; Strg+Umschalt+A: offene Registerkarten suchen; F3 / Umschalt+F3: nächster / vorheriger Treffer; Strg+C: markierten Text kopieren.');
      AddSection('Navigation, Formulare und Hilfe',
        'Pos1 / Ende: Dokumentanfang / -ende; Bild hoch / runter: scrollen oder Seiten wechseln; F11: Vollbild; F7: Pflichtfelderbericht; F8 / Umschalt+F8: nächstes / vorheriges Formularfeld; F1: Funktionsübersicht; Alt+F4: Fenster schließen. ESC beendet je nach Kontext ein Werkzeug, einen Dialog oder die aktive Registerkarte.');
      AddSection('16. Problemlösung und Support', '');
      AddSection('Häufige Fragen',
        'Kein Text auffindbar? Gescannte Seiten ohne Textebene benötigen OCR. Änderungen fehlen? Speichern Sie das bearbeitete Dokument. Arbeitsbereich unvollständig? Prüfen Sie, ob die gespeicherten Dateipfade noch existieren.');
      AddSection('Fehlerprotokollierung',
        'Der Viewer protokolliert behandelte Programmfehler automatisch in der Datei FreePDF_Error.log neben der EXE. ' +
        'Jeder Eintrag enthält Datum und Uhrzeit, Thread-ID, Fehlerkontext, Fehlertyp und Fehlermeldung. ' +
        'Die Fehlermeldung wird weiterhin im Viewer angezeigt. Damit die Protokolldatei gespeichert werden kann, muss der EXE-Ordner beschreibbar sein. ' +
        'Dieses Fehlerprotokoll ist unabhängig von FreePDF64ViewerLog.txt für Aktionen der Anlagenverwaltung.');
      AddSection('Protokolldatei',
        'Der Viewer protokolliert Aktionen der Anlagenverwaltung in der Datei FreePDF64ViewerLog.txt. ' +
        'Sie liegt im selben Ordner wie die EXE und wird bei Bedarf angelegt oder ergänzt. ' +
        'Der Ordner muss dafür beschreibbar sein.');
      AddSection('Projektseite und weitere Informationen',
        'https://github.com/FreePDF64/FreePDF64ViewerPortable');
      AddSection('17. Anhang', '');
      AddSection('Glossar und Versionsinformationen',
        'AcroForm: interaktive PDF-Formularfelder. DPI: Auflösung in Punkten pro Zoll. Arbeitsbereich: gespeicherte Dokumentauswahl mit Ansichtseinstellungen. Die aktuelle Programmversion finden Sie unter Hilfe > Über; Versionsinformationen auf der Projektseite.');
      AddSection('Tabler Icons: Lizenz und Weitergabe',
        'Die Ribbon-Symbole stammen aus Tabler Icons von Paweł Kuna und Mitwirkenden '
        + 'und stehen unter der MIT-Lizenz. Der vollständige Original-Lizenztext '
        + 'liegt in TablerIcons/LICENSE.txt und muss bei einer Weitergabe mit '
        + 'den enthaltenen Symbolen mitgeliefert werden. Das Programm selbst '
        + 'bleibt unter GNU GPL v3 lizenziert. Weitere Hinweise finden Sie '
        + 'unter Hilfe → Über. Projektseite: https://github.com/tabler/tabler-icons');
    end;
    if TViewerHelpForm(D).HelpVirtualBar = nil then
    begin
      Scroll.VertScrollBar.Range := Y + Px(12);
      Scroll.VertScrollBar.Visible := True;
    end
    else Scroll.VertScrollBar.Visible := False;
    if not (AAbout or AMergeHelp) then
    begin
      TViewerHelpForm(D).HelpLastWidth := -1;
      TViewerHelpForm(D).HelpResizeTimer := TTimer.Create(D);
      TViewerHelpForm(D).HelpResizeTimer.Enabled := False;
      TViewerHelpForm(D).HelpResizeTimer.Interval := 140;
      TViewerHelpForm(D).HelpResizeTimer.OnTimer := TViewerHelpForm(D).ApplyHelpResize;
      TViewerHelpForm(D).ApplyHelpResize(nil);
      D.OnResize := TViewerHelpForm(D).ScheduleHelpResize;
    end;
    D.ShowModal;
    if not (AAbout or AMergeHelp) and (D.WindowState <> wsMinimized) then
    begin
      Ini := TIniFile.Create(ViewerIniFileName);
      try
        Ini.WriteInteger('Funktionsuebersicht', 'Breite', D.ClientWidth);
        Ini.WriteInteger('Funktionsuebersicht', 'Hoehe', D.ClientHeight);
      finally
        Ini.Free;
      end;
    end;
  finally
    D.Free;
  end;
end;

procedure TPDFTabsForm.ShowPDFMergeHelp;
begin
  ShowModernInfo(False, True);
end;

procedure TPDFTabsForm.ShowAboutViewer(Sender: TObject);
begin
  ShowModernInfo(True);
end;

procedure TPDFTabsForm.ShowViewerHelp(Sender: TObject);
begin
  ShowModernInfo(False);
end;

procedure TPDFTabsForm.SetTrayIcon(AVisible: Boolean);
var
  Data: TNotifyIconDataW;
begin
  if AVisible = FTrayVisible then Exit;
  FillChar(Data, SizeOf(Data), 0);
  Data.cbSize := SizeOf(Data);
  Data.Wnd := Handle;
  Data.uID := 1;
  if AVisible then
  begin
    Data.uFlags := NIF_MESSAGE or NIF_ICON or NIF_TIP;
    Data.uCallbackMessage := WM_APP + 195;
    Data.hIcon := Application.Icon.Handle;
    StringToWideChar('FreePDF64-Viewer', @Data.szTip[0], Length(Data.szTip));
    FTrayVisible := Shell_NotifyIconW(NIM_ADD, @Data);
  end
  else
  begin
    Shell_NotifyIconW(NIM_DELETE, @Data);
    FTrayVisible := False;
  end;
end;

procedure TPDFTabsForm.RestoreFromTray(Sender: TObject);
begin
  // Erst die Fensterdarstellung wiederherstellen, dann Tray-Icon entfernen.
  if WindowState = wsMinimized then WindowState := wsNormal;
  Show;
  ShowWindow(Handle, SW_RESTORE);
  UpdateWelcomeView;
  BringToFront;
  SetForegroundWindow(Handle);
  SetTrayIcon(False);
end;

procedure TPDFTabsForm.ExitFromTray(Sender: TObject);
begin
  // Bewusstes Beenden: anders als beim Fenster-X nicht in den Tray wechseln.
  FExitFromTray := True;
  try
    Close; // TabsFormClose führt die Sicherheitsabfragen aus.
  finally
    // Bei Abbrechen bleibt die Anwendung samt Tray-Funktion benutzbar.
    FExitFromTray := False;
  end;
end;

function ConfirmPDFViewerAssociation(AOwner: TCustomForm; const AAppTitle: string): Boolean;
var
  D: TViewerHelpForm;
  Header, Footer, InfoCard: TPanel;
  Content: TScrollBox;
  IconImage: TImage;
  L: TLabel;
  YesButton, NoButton: TButton;
  Scale: Integer;
  function Px(V: Integer): Integer;
  begin
    Result := MulDiv(V, Scale, 96);
  end;
  procedure TextLine(AParent: TWinControl; const AText: string;
    AX, AY, AWidth, AHeight, ASize: Integer; ABold: Boolean; AColor: TColor);
  begin
    L := TLabel.Create(D);
    L.Parent := AParent;
    L.SetBounds(Px(AX), Px(AY), Px(AWidth), Px(AHeight));
    L.AutoSize := False;
    L.WordWrap := True;
    L.ShowAccelChar := False;
    L.Caption := AText;
    L.Font.Name := 'Segoe UI';
    L.Font.Size := ASize;
    L.Font.Color := AColor;
    if ABold then L.Font.Style := [fsBold];
  end;
begin
  Result := False;
  D := TViewerHelpForm.CreateNew(AOwner);
  try
    Scale := AOwner.CurrentPPI;
    if Scale < 96 then Scale := 96;
    D.Caption := Tr('PDF-Dateien verknüpfen');
    D.Position := poOwnerFormCenter;
    D.BorderStyle := bsDialog;
    D.Font.Name := 'Segoe UI';
    D.Font.Size := 10;
    D.Color := clWhite;
    D.ClientWidth := Px(630);
    D.ClientHeight := Px(460);
    D.Constraints.MinWidth := Px(510);
    D.Constraints.MinHeight := Px(300);
    D.KeyPreview := True;

    Header := TPanel.Create(D);
    Header.Parent := D;
    Header.Align := alTop;
    Header.Height := Px(92);
    Header.BevelOuter := bvNone;
    Header.ParentBackground := False;
    Header.Color := RGB(19, 93, 169);

    IconImage := TImage.Create(D);
    IconImage.Parent := Header;
    IconImage.SetBounds(Px(24), Px(24), Px(54), Px(54));
    IconImage.Picture.Icon.Assign(Application.Icon);
    IconImage.Stretch := True;

    TextLine(Header, Tr('PDF-Dateien verknüpfen'), 95, 24, 505, 36,
      19, True, clWhite);
    TextLine(Header, AAppTitle + Tr(' als Standard-App einrichten'),
      97, 67, 500, 23, 10, False, RGB(224, 237, 250));

    Footer := TPanel.Create(D);
    Footer.Parent := D;
    Footer.Align := alBottom;
    Footer.Height := Px(68);
    Footer.BevelOuter := bvNone;
    Footer.ParentBackground := False;
    Footer.Color := RGB(230, 239, 249);

    NoButton := TButton.Create(D);
    NoButton.Parent := Footer;
    NoButton.Caption := Tr('Abbrechen');
    NoButton.ModalResult := mrCancel;
    NoButton.Cancel := True;
    NoButton.SetBounds(Px(475), Px(16), Px(130), Px(36));
    NoButton.Anchors := [akRight, akTop];

    YesButton := TButton.Create(D);
    YesButton.Parent := Footer;
    YesButton.Caption := Tr('Weiter');
    YesButton.ModalResult := mrYes;
    YesButton.Default := True;
    YesButton.SetBounds(Px(325), Px(16), Px(135), Px(36));
    YesButton.Anchors := [akRight, akTop];

    Content := TScrollBox.Create(D);
    Content.Parent := D;
    Content.Align := alClient;
    Content.BorderStyle := bsNone;
    Content.ParentBackground := False;
    Content.Color := RGB(250, 252, 255);
    Content.VertScrollBar.Visible := True;
    Content.VertScrollBar.Tracking := True;
    Content.HorzScrollBar.Visible := False;
    Content.AutoScroll := True;
    D.HelpScroll := Content;

    TextLine(Content, Tr('PDF-Dateien direkt im Viewer öffnen'),
      28, 22, 565, 29, 13, True, RGB(24, 83, 150));
    TextLine(Content,
      AAppTitle + Tr(' wird für Ihr Windows-Benutzerkonto als PDF-Anwendung registriert.'),
      28, 65, 560, 48, 10, False, RGB(44, 55, 70));

    InfoCard := TPanel.Create(D);
    InfoCard.Parent := Content;
    InfoCard.SetBounds(Px(25), Px(127), Px(580), Px(112));
    InfoCard.BevelOuter := bvNone;
    InfoCard.ParentBackground := False;
    InfoCard.Color := RGB(233, 243, 253);
    TextLine(InfoCard, Tr('So geht es weiter'), 18, 13, 530, 26,
      11, True, RGB(24, 83, 150));
    TextLine(InfoCard,
      Tr('1. Der Viewer wird in Windows registriert.') + sLineBreak +
      Tr('2. Die Windows-Einstellungen für Standard-Apps werden geöffnet.') + sLineBreak +
      Tr('3. Dort wählen Sie ') + AAppTitle + Tr(' für PDF-Dateien aus.'),
      18, 43, 540, 65, 10, False, RGB(44, 55, 70));

    TextLine(Content, Tr('Hinweis zur portablen Version'),
      28, 260, 555, 27, 11, True, RGB(24, 83, 150));
    TextLine(Content,
      Tr('Wenn Sie die EXE-Datei verschieben oder den Laufwerksbuchstaben ändern, müssen Sie die Verknüpfung erneut einrichten.'),
      28, 292, 560, 56, 10, False, RGB(44, 55, 70));

    // Inhalt reicht über die sichtbare Fläche hinaus und kann mit
    // Scrollleiste, Mausrad oder Tastatur vollständig gelesen werden.
    Content.VertScrollBar.Range := Px(390);
    Result := D.ShowModal = mrYes;
  finally
    D.Free;
  end;
end;

procedure ShowRegistrationInfoDialog(AOwner: TForm; ASettingsOpened: Boolean); forward;

procedure TPDFTabsForm.PDFVerknuepfungClick(Sender: TObject);
var
  Reg: TRegistry;
  ExePath, CommandLine, ProgId, Capabilities, AppTitle, AppKey: string;
  IsIntegrated: Boolean;

  procedure WriteValue(const KeyName, ValueName, Value: string);
  begin
    if not Reg.OpenKey(KeyName, True) then
      raise Exception.Create('Registry-Schlüssel kann nicht angelegt werden: ' + KeyName);
    try
      Reg.WriteString(ValueName, Value);
    finally
      Reg.CloseKey;
    end;
  end;
begin
  ExePath := ExpandFileName(Application.ExeName);
  IsIntegrated := FileExists(IncludeTrailingPathDelimiter(ExtractFilePath(ExePath)) + 'FreePDF64.exe');
  if IsIntegrated then
  begin
    ProgId := 'FreePDF64ViewerIntegrated.PDF';
    Capabilities := 'Software\FreePDF64ViewerIntegrated\Capabilities';
    AppTitle := 'FreePDF64-Viewer (mit FreePDF64)';
    AppKey := 'FreePDF64-Viewer Integrated';
  end
  else
  begin
    ProgId := 'FreePDF64ViewerPortable.PDF';
    Capabilities := 'Software\FreePDF64ViewerPortable\Capabilities';
    AppTitle := 'FreePDF64-Viewer Portable (Standalone)';
    AppKey := 'FreePDF64-Viewer Portable';
  end;
  if not ConfirmPDFViewerAssociation(Self, AppTitle) then Exit;

  CommandLine := '"' + ExePath + '" "%1"';
  Reg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    try
      WriteValue('Software\Classes\' + ProgId, '', AppTitle + ' PDF-Dokument');
      // Explizite Anzeigenamen fuer die Windows-Auswahl und die ProgID.
      WriteValue('Software\Classes\' + ProgId, 'FriendlyTypeName', AppTitle);
      WriteValue('Software\Classes\' + ProgId, 'ApplicationName', AppTitle);
      WriteValue('Software\Classes\' + ProgId, 'ApplicationDescription', AppTitle);
      WriteValue('Software\Classes\' + ProgId + '\DefaultIcon', '', '"' + ExePath + '",0');
      WriteValue('Software\Classes\' + ProgId + '\shell\open', 'FriendlyAppName', AppTitle);
      WriteValue('Software\Classes\' + ProgId + '\shell\open\command', '', CommandLine);
      // Kein Applications\<ExeName>: dieser Schluessel kollidiert bei
      // gleichnamigen EXE-Dateien in unterschiedlichen Verzeichnissen.
      WriteValue(Capabilities, 'ApplicationName', AppTitle);
      WriteValue(Capabilities, 'ApplicationDescription', AppTitle);
      WriteValue(Capabilities, 'ApplicationIcon', '"' + ExePath + '",0');
      WriteValue(Capabilities + '\FileAssociations', '.pdf', ProgId);
      WriteValue('Software\RegisteredApplications', AppKey, Capabilities);
    except
      on E: Exception do
      begin
        PDFModernMessageDlg(Tr('Die Registrierung des PDF-Viewers ist fehlgeschlagen:') +
          sLineBreak + E.Message, mtError, [mbOK], 0);
        Exit;
      end;
    end;
  finally
    Reg.Free;
  end;

  // Windows ueber geaenderte Dateizuordnungen informieren.
  SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nil, nil);

  // Keine direkte Manipulation der geschuetzten Windows-UserChoice-Zuordnung.
  // Windows 10/11 verlangen eine bewusste Auswahl durch den Benutzer.
  ShowRegistrationInfoDialog(Self,
    ShellExecute(Handle, 'open', 'ms-settings:defaultapps', nil, nil,
      SW_SHOWNORMAL) > 32);
end;

procedure ShowRegistrationInfoDialog(AOwner: TForm; ASettingsOpened: Boolean);
var
  D: TViewerHelpForm;
  Header, Footer: TPanel;
  Content: TScrollBox;
  TitleLabel, SubTitle, Heading, BodyText, NoteText: TLabel;
  IconImage: TImage;
  CloseButton: TButton;
  Scale: Integer;

  function Px(V: Integer): Integer;
  begin
    Result := MulDiv(V, Scale, 96);
  end;

  function AddText(AParent: TWinControl; const AText: string;
    AX, AY, AW, AH, ASize: Integer; ABold: Boolean; AColor: TColor): TLabel;
  begin
    Result := TLabel.Create(D);
    Result.Parent := AParent;
    Result.SetBounds(Px(AX), Px(AY), Px(AW), Px(AH));
    Result.AutoSize := False;
    Result.WordWrap := True;
    Result.ShowAccelChar := False;
    Result.Caption := AText;
    Result.Font.Name := 'Segoe UI';
    Result.Font.Size := ASize;
    Result.Font.Color := AColor;
    if ABold then
      Result.Font.Style := [fsBold];
  end;

begin
  D := TViewerHelpForm.CreateNew(AOwner);
  try
    Scale := AOwner.CurrentPPI;
    if Scale < 96 then Scale := 96;
    D.Caption := Tr('PDF-Verknüpfung eingerichtet');
    D.Position := poOwnerFormCenter;
    D.BorderStyle := bsDialog;
    D.Font.Name := 'Segoe UI';
    D.Font.Size := 10;
    D.Color := clWhite;
    D.ClientWidth := Px(610);
    D.ClientHeight := Px(305);
    D.KeyPreview := True;

    Header := TPanel.Create(D);
    Header.Parent := D;
    Header.Align := alTop;
    Header.Height := Px(105);
    Header.BevelOuter := bvNone;
    Header.ParentBackground := False;
    Header.Color := RGB(19, 93, 169);

    IconImage := TImage.Create(D);
    IconImage.Parent := Header;
    IconImage.SetBounds(Px(24), Px(20), Px(50), Px(50));
    IconImage.Picture.Icon.Assign(Application.Icon);
    IconImage.Proportional := True;
    IconImage.Stretch := True;

    TitleLabel := AddText(Header, Tr('Registrierung erfolgreich'),
      100, 19, 475, 38, 18, True, clWhite);
    SubTitle := AddText(Header, 'FreePDF64-Viewer Portable',
      102, 58, 465, 25, 10, False, RGB(223, 238, 255));

    Footer := TPanel.Create(D);
    Footer.Parent := D;
    Footer.Align := alBottom;
    Footer.Height := Px(59);
    Footer.BevelOuter := bvNone;
    Footer.ParentBackground := False;
    Footer.Color := RGB(232, 241, 251);

    CloseButton := TButton.Create(D);
    CloseButton.Parent := Footer;
    CloseButton.SetBounds(Px(453), Px(11), Px(130), Px(35));
    CloseButton.Caption := 'OK';
    CloseButton.ModalResult := mrOk;
    CloseButton.Default := True;
    CloseButton.Cancel := True;

    Content := TScrollBox.Create(D);
    Content.Parent := D;
    Content.Align := alClient;
    Content.BorderStyle := bsNone;
    Content.Color := clWhite;
    Content.ParentBackground := False;
    Content.HorzScrollBar.Visible := False;
    Content.AutoScroll := True;
    D.HelpScroll := Content;

    Heading := AddText(Content, Tr('Der Viewer wurde in Windows registriert.'),
      27, 13, 550, 29, 13, True, RGB(24, 83, 150));
    if ASettingsOpened then
      BodyText := AddText(Content,
        Tr('Die Windows-Einstellungen für Standard-Apps wurden geöffnet.') +
        sLineBreak + Tr('Wählen Sie dort den FreePDF64-Viewer Portable für den Dateityp .pdf aus.'),
        27, 50, 545, 55, 11, False, RGB(44, 55, 70))
    else
      BodyText := AddText(Content,
        Tr('Öffnen Sie Windows-Einstellungen > Apps > Standard-Apps.') +
        sLineBreak + Tr('Wählen Sie dort den FreePDF64-Viewer Portable für den Dateityp .pdf aus.'),
        27, 73, 545, 85, 11, False, RGB(44, 55, 70));

    NoteText := AddText(Content,
      Tr('Wichtig: Erst nach Ihrer Bestätigung in Windows wird die Zuordnung wirksam.'),
      27, 111, 545, 42, 11, True, RGB(24, 83, 150));
    AddText(Content,
      Tr('Bei einer portablen Version muss die Verknüpfung nach dem Verschieben der EXE erneut eingerichtet werden.'),
      27, 157, 545, 48, 10, False, RGB(44, 55, 70));
    Content.VertScrollBar.Range := Px(213);
    D.ShowModal;
  finally
    D.Free;
  end;
end;

function TPDFTabsForm.IsWindowsStartEnabled: Boolean;
var
  Reg: TRegistry;
  Command: string;
begin
  Result := False;
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly('Software\\Microsoft\\Windows\\CurrentVersion\\Run') then
    begin
      if Reg.ValueExists('FreePDF64ViewerPortable') then
      begin
        Command := Reg.ReadString('FreePDF64ViewerPortable');
        Result := SameText(Command, '"' + ParamStr(0) + '" --autostart');
      end;
      Reg.CloseKey;
    end;
  finally
    Reg.Free;
  end;
end;

procedure TPDFTabsForm.SessionModeClick(Sender: TObject);
begin
  if Sender is TMenuItem then
    SetSessionMode(TMenuItem(Sender).Tag - 240);
end;

procedure TPDFTabsForm.SetSessionMode(Mode: Integer);
begin
  with TIniFile.Create(ViewerIniFileName) do
  try
    WriteInteger('Viewer', 'SessionRestoreMode', Mode);
  finally
    Free;
  end;
  FSessionRestoreMode := Mode;
  UpdateSessionMode;
end;

procedure TPDFTabsForm.UpdateSessionMode;
var
  I: Integer;
begin
  for I := 0 to 2 do
  begin
    if FSessionMenu <> nil then
      FSessionMenu.Items[I].Checked := I = FSessionRestoreMode;
    if FVCLRibbon <> nil then
      FVCLRibbon.SetCommandChecked(240 + I, I = FSessionRestoreMode);
  end;
end;

procedure TPDFTabsForm.ToggleWindowsStart(Sender: TObject);
var
  Reg: TRegistry;
  Enabled: Boolean;
begin
  Enabled := not IsWindowsStartEnabled;
  Reg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if not Reg.OpenKey('Software\\Microsoft\\Windows\\CurrentVersion\\Run', False) then
      raise Exception.Create('Der Windows-Autostart konnte nicht geöffnet werden.');
    try
      if Enabled then
        Reg.WriteString('FreePDF64ViewerPortable',
          '"' + ParamStr(0) + '" --autostart')
      else if Reg.ValueExists('FreePDF64ViewerPortable') then
        Reg.DeleteValue('FreePDF64ViewerPortable');
    finally
      Reg.CloseKey;
    end;
    FWindowsStartMenuItem.Checked := IsWindowsStartEnabled;
  except
    on E: Exception do
      PDFModernMessageDlg(Tr('Der Windows-Autostart konnte nicht geändert werden:') +
        sLineBreak + E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TPDFTabsForm.ToggleStartMinimized(Sender: TObject);
var
  Ini: TIniFile;
begin
  FStartMinimized := not FStartMinimized;
  FStartMinimizedMenuItem.Checked := FStartMinimized;
  Ini := TIniFile.Create(TabsIniFileName);
  try
    Ini.WriteBool('Viewer', 'BeimStartMinimieren', FStartMinimized);
  finally
    Ini.Free;
  end;
end;

function TPDFTabsForm.PrepareHiddenStartup: Boolean;
begin
  // Der Hauptfensterstart bleibt VCL-konform. Die Minimierung erfolgt
  // ueber die OnShow-Nachricht, nachdem die Startseite aufgebaut ist.
  Result := FStartupMinimizePending;
end;

procedure TPDFTabsForm.ApplyStartupMinimized(var Msg: TMessage);
begin
  if not FStartupMinimizePending then Exit;
  FStartupMinimizePending := False;
  HideAllAttachmentWindows;
  // Erst NACH OnShow minimieren: die VCL hat nun alle Child-Controls
  // und die Willkommensseite korrekt initialisiert.
  UpdateWelcomeView;
  WindowState := wsMinimized;
  ShowWindow(Handle, SW_MINIMIZE);
end;

procedure TPDFTabsForm.ToggleTrayMode(Sender: TObject);
var
  Ini: TIniFile;
begin
  FTrayEnabled := not FTrayEnabled;
  if FTrayMenuItem <> nil then FTrayMenuItem.Checked := FTrayEnabled;
  Ini := TIniFile.Create(TabsIniFileName);
  try
    Ini.WriteBool('Viewer', 'BeimSchliessenInTray', FTrayEnabled);
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.WMTrayCallback(var Msg: TMessage);
var
  P: TPoint;
begin
  case Msg.LParam of
    WM_LBUTTONDBLCLK, WM_LBUTTONUP: RestoreFromTray(nil);
    WM_RBUTTONUP, WM_CONTEXTMENU:
      begin
        GetCursorPos(P);
        SetForegroundWindow(Handle);
        FTrayPopup.Popup(P.X, P.Y);
        PostMessage(Handle, WM_NULL, 0, 0);
      end;
  end;
  Msg.Result := 0;
end;

procedure TPDFTabsForm.UpdateIntegratedOptionsVisibility;
var
  I: Integer;
  StandaloneViewer: Boolean;
begin
  if FOptionsMenu = nil then Exit;
  StandaloneViewer := not RunningAlongsideFreePDF64;
  // Sichtbarkeit immer in beide Richtungen setzen: Ein zuvor ausgeblendeter
  // Eintrag muss im eigenstaendigen Viewer wieder sichtbar werden.
  for I := 0 to FOptionsMenu.Count - 1 do
    FOptionsMenu.Items[I].Visible := StandaloneViewer or
      (FOptionsMenu.Items[I] = FLanguageMenu) or
      (FOptionsMenu.Items[I] = FDesignMenu) or
      (FOptionsMenu.Items[I] = FSessionMenu);
end;

procedure TPDFTabsForm.DesignClick(Sender: TObject);
var DesignN: Integer;
begin
  if not (Sender is TMenuItem) then Exit;
  if FDesignIndex = TMenuItem(Sender).Tag then Exit;
  if (TMenuItem(Sender).Tag < 0) or (TMenuItem(Sender).Tag > 6) or
     (TMenuItem(Sender).Tag = 2) or (TMenuItem(Sender).Tag = 4) then Exit;
  FDesignIndex := TMenuItem(Sender).Tag;
  // Die RadioItem-Gruppe ist gemeinsam auf derselben Menueebene.
  // Vorherige Markierung explizit entfernen und nur aktive setzen.
  for DesignN := 0 to 6 do
    FDesignItems[DesignN].Checked := (DesignN = FDesignIndex);
  with TIniFile.Create(TabsIniFileName) do
  try
    WriteInteger('Viewer', 'Design', FDesignIndex);
  finally
    Free;
  end;
  ApplyViewerDesign;
  if FVCLRibbon <> nil then
    case FDesignIndex of
      0: FVCLRibbon.SetSelectedDesign(153);
      1: FVCLRibbon.SetSelectedDesign(154);
      3: FVCLRibbon.SetSelectedDesign(155);
      5: FVCLRibbon.SetSelectedDesign(156);
      6: FVCLRibbon.SetSelectedDesign(157);
    end;
end;

procedure TPDFTabsForm.ApplyViewerDesign;
var
  BaseColor, HeaderColor, TextColor: TColor;
  TabIndex, ControlIndex: Integer;
begin
  // Aufwendige Palettenzuweisung ausschliesslich beim echten Wechsel.
  if FDesignHasBeenApplied and (FAppliedDesignIndex = FDesignIndex) then Exit;
  FAppliedDesignIndex := FDesignIndex;
  FDesignHasBeenApplied := True;
  SetPDFDialogDesign(FDesignIndex);
  // Keine Rekursion durch Komponenten und keine Aenderung am PDF-Renderer.
  // Standard (0) verwendet die bisherigen Originalfarben.
  if FDesignIndex = 0 then
  begin
    Color := clBtnFace;
    if FViewerHeader <> nil then FViewerHeader.Color := clBtnFace;
    if FEmptyTabStrip <> nil then FEmptyTabStrip.Color := clBtnFace;
    if FTabActionsPanel <> nil then FTabActionsPanel.Color := clBtnFace;
    // Auch Schriftfarben der Kopf- und Seitenleisten auf Standard zuruecksetzen.
    if FViewerHeader <> nil then
    begin
      FViewerHeader.Font.Color := clWindowText;
      FViewerHeader.Font.Style := [];
    end;
    if FTabActionsPanel <> nil then FTabActionsPanel.Font.Color := clWindowText;
    if FEmptyTabStrip <> nil then FEmptyTabStrip.Font.Color := clWindowText;
    if FWelcomePanel <> nil then FWelcomePanel.Font.Color := clWindowText;
    if FRecentScroll <> nil then FRecentScroll.Font.Color := clWindowText;
    if FWelcomePanel <> nil then FWelcomePanel.Color := RGB(248, 250, 253);
    if FRecentScroll <> nil then FRecentScroll.Color := RGB(248, 250, 253);
    if FWelcomeTitle <> nil then FWelcomeTitle.Font.Color := RGB(29, 45, 67);
    if FWelcomeHint <> nil then FWelcomeHint.Font.Color := RGB(94, 108, 126);
    if FLeftPDFOverlay <> nil then FLeftPDFOverlay.Color := clBtnFace;
    if FRightPDFOverlay <> nil then FRightPDFOverlay.Color := clBtnFace;
    if FSplitLeft <> nil then FSplitLeft.Color := clBtnFace;
    if FSplitRight <> nil then FSplitRight.Color := clBtnFace;
    if FRecentTitle <> nil then FRecentTitle.Font.Color := clWindowText;
    if FRecentClearButton <> nil then FRecentClearButton.Font.Color := clWindowText;
    if FWelcomeOpenButton <> nil then FWelcomeOpenButton.Font.Color := clWindowText;
    if FWelcomeWorkspaceButton <> nil then FWelcomeWorkspaceButton.Font.Color := clWindowText;
  end
  else
  begin
    case FDesignIndex of
      1: begin BaseColor := RGB(229, 236, 246); HeaderColor := RGB(225, 232, 241); TextColor := RGB(35, 48, 65); end;
      2: begin BaseColor := RGB(42, 45, 51); HeaderColor := RGB(54, 58, 65); TextColor := clWhite; end;
      3: begin BaseColor := RGB(192, 192, 192); HeaderColor := RGB(192, 192, 192); TextColor := clBlack; end;
      6: begin BaseColor := RGB(231,234,237); HeaderColor := RGB(216,221,225); TextColor := RGB(49,57,65); end;
      4: begin BaseColor := RGB(21, 22, 25); HeaderColor := RGB(34, 36, 40); TextColor := clWhite; end;
    else
      begin BaseColor := RGB(220, 233, 247); HeaderColor := RGB(190, 214, 237); TextColor := RGB(24, 55, 88); end;
    end;
    Color := BaseColor;
    if FViewerHeader <> nil then FViewerHeader.Color := HeaderColor;
    if FEmptyTabStrip <> nil then FEmptyTabStrip.Color := HeaderColor;
    if FTabActionsPanel <> nil then FTabActionsPanel.Color := HeaderColor;
    // Passende Schriftfarben fuer die Symbolleisten- und Startseitencontainer.
    // Nur Darstellung, keine Groessen oder Layoutpositionen veraendern.
    if FViewerHeader <> nil then FViewerHeader.Font.Color := TextColor;
    if FViewerHeader <> nil then
      if FDesignIndex <> 0 then FViewerHeader.Font.Style := [fsBold]
      else FViewerHeader.Font.Style := [];
    if FTabActionsPanel <> nil then FTabActionsPanel.Font.Color := TextColor;
    if FEmptyTabStrip <> nil then FEmptyTabStrip.Font.Color := TextColor;
    if FWelcomePanel <> nil then FWelcomePanel.Font.Color := TextColor;
    if FRecentScroll <> nil then FRecentScroll.Font.Color := TextColor;
    // Windows Klassik: Startseite wie die Zusatzfenster in hellem Grau.
    if FWelcomePanel <> nil then
      if FDesignIndex = 3 then FWelcomePanel.Color := RGB(232, 232, 232)
      else FWelcomePanel.Color := BaseColor;
    if FRecentScroll <> nil then
      if FDesignIndex = 3 then FRecentScroll.Color := RGB(232, 232, 232)
      else FRecentScroll.Color := BaseColor;
    if FLeftPDFOverlay <> nil then FLeftPDFOverlay.Color := BaseColor;
    if FRightPDFOverlay <> nil then FRightPDFOverlay.Color := BaseColor;
    if FSplitLeft <> nil then FSplitLeft.Color := BaseColor;
    if FSplitRight <> nil then FSplitRight.Color := BaseColor;
    if FWelcomeTitle <> nil then FWelcomeTitle.Font.Color := TextColor;
    if FWelcomeHint <> nil then FWelcomeHint.Font.Color := TextColor;
    if FRecentTitle <> nil then FRecentTitle.Font.Color := TextColor;
    if FRecentClearButton <> nil then FRecentClearButton.Font.Color := TextColor;
    if FWelcomeOpenButton <> nil then FWelcomeOpenButton.Font.Color := TextColor;
    if FWelcomeWorkspaceButton <> nil then FWelcomeWorkspaceButton.Font.Color := TextColor;
  end;
  // Klassische erhabene Rahmen nur fuer das Windows-Klassik-Design.
  // Bei allen anderen Designs die urspruenglichen flachen Rahmen verwenden.
  if FViewerHeader <> nil then
    if FDesignIndex = 3 then FViewerHeader.BevelOuter := bvRaised
    else FViewerHeader.BevelOuter := bvNone;
  if FTabActionsPanel <> nil then FTabActionsPanel.BevelOuter := bvNone;
  if (FTabSearchButton <> nil) and (FTabActionsPanel <> nil) then
    FTabSearchButton.Font.Color := FTabActionsPanel.Font.Color;
  if (FTabActionsPanel <> nil) and (FEmptyTabStrip <> nil) then
    FTabActionsPanel.Color := FEmptyTabStrip.Color;
  if FTabPrevButton <> nil then FTabPrevButton.Font.Color := FTabActionsPanel.Font.Color;
  if FTabNextButton <> nil then FTabNextButton.Font.Color := FTabActionsPanel.Font.Color;
  if FTabCountBadge <> nil then FTabCountBadge.Invalidate;
  // Der freie Bereich neben den Tabs darf auch im Klassik-Design
  // keinen eigenen erhabenen Rahmen erhalten.
  if FEmptyTabStrip <> nil then FEmptyTabStrip.BevelOuter := bvNone;
  // Auch die beiden Split-Ansichten erhalten im Klassik-Modus
  // eine dezente 3D-Einfassung; die PDF-Seiten selbst bleiben unberuehrt.
  if FLeftPDFOverlay <> nil then
    if FDesignIndex = 3 then FLeftPDFOverlay.BevelOuter := bvRaised
    else FLeftPDFOverlay.BevelOuter := bvNone;
  if FRightPDFOverlay <> nil then
    if FDesignIndex = 3 then FRightPDFOverlay.BevelOuter := bvRaised
    else FRightPDFOverlay.BevelOuter := bvNone;
  // Klassische 3D-Einfassung fuer den aeusseren Split-Container.
  if FSplitHost <> nil then
    if FDesignIndex = 3 then FSplitHost.BevelOuter := bvRaised
    else FSplitHost.BevelOuter := bvNone;
  // Trennbereich der Zweifensteransicht farblich angleichen.
  // Die aktiven Rahmen und die PDF-Ansichten bleiben unveraendert.
  if FSplitHost <> nil then
  begin
    if FDesignIndex = 0 then FSplitHost.Color := clBtnFace
    else FSplitHost.Color := Color;
  end;
  if FSplitDivider <> nil then
  begin
    case FDesignIndex of
      2: FSplitDivider.Color := RGB(91, 99, 111);
      3: FSplitDivider.Color := RGB(128, 128, 128);
      6: FSplitDivider.Color := RGB(177,187,195);
      4: FSplitDivider.Color := RGB(72, 76, 84);
      5: FSplitDivider.Color := RGB(114, 156, 196);
      1: FSplitDivider.Color := RGB(166, 183, 205);
    else
      FSplitDivider.Color := RGB(135, 150, 169);
    end;
  end;
  // Symbolleisten aller bereits geoeffneten PDFs mit umstellen.
  if FTabs <> nil then
    for TabIndex := 0 to FTabs.PageCount - 1 do
      for ControlIndex := 0 to FTabs.Pages[TabIndex].ControlCount - 1 do
        if FTabs.Pages[TabIndex].Controls[ControlIndex] is TPDFBrowserForm then
          TPDFBrowserForm(FTabs.Pages[TabIndex].Controls[ControlIndex]).ApplyToolbarDesign(FDesignIndex);
  // Die direkt in der Kopfzeile liegenden Schaltflaechen verwenden
  // dieselbe OwnerDraw-Palette wie die PDF-Symbolleiste.
  if FMainProgramButton is TPDFDesignButton then
    TPDFDesignButton(FMainProgramButton).SetDesign(FDesignIndex);
  if FTabTextSearchButton is TPDFDesignButton then
    TPDFDesignButton(FTabTextSearchButton).SetDesign(FDesignIndex);
  if FDesignIndex <> 0 then
  begin
    if FTabActionsPanel <> nil then FTabActionsPanel.Font.Style := [fsBold];
    if FEmptyTabStrip <> nil then FEmptyTabStrip.Font.Style := [fsBold];
  end
  else
  begin
    if FTabActionsPanel <> nil then FTabActionsPanel.Font.Style := [];
    if FEmptyTabStrip <> nil then FEmptyTabStrip.Font.Style := [];
  end;
  // 32cr: Registerkartensuche nur beim Designwechsel aktualisieren.
  if FTabSearchForm <> nil then
  begin
    if FDesignIndex = 0 then
    begin
      FTabSearchForm.Color := clBtnFace;
      FTabSearchForm.Font.Color := clWindowText;
      FTabSearchList.Color := clWindow;
      FTabSearchList.Font.Color := clWindowText;
      FTabSearchEdit.Color := clWindow;
      FTabSearchEdit.Font.Color := clWindowText;
    end
    else
    begin
      ApplyPDFDialogDesign(FTabSearchForm);
      if FDesignIndex = 1 then
      begin
        FTabSearchEdit.Color := RGB(249, 251, 254);
        FTabSearchEdit.Font.Color := RGB(35, 48, 65);
      end;
    end;
  end;
  // 32cy: Registerkarten-Vorschau nur bei einem echten Designwechsel
  // angleichen. Keine zusaetzliche Arbeit beim Tab-Wechsel oder Hover.
  if FTabPreviewForm <> nil then
  begin
    if FDesignIndex = 1 then
    begin
      FTabPreviewForm.Color := RGB(249, 251, 254);
      FTabPreviewTitle.Font.Color := RGB(35, 48, 65);
      FTabPreviewPath.Font.Color := RGB(35, 48, 65);
    end
    else if FDesignIndex = 0 then
    begin
      FTabPreviewForm.Color := clWhite;
      FTabPreviewTitle.Font.Color := clWindowText;
      FTabPreviewPath.Font.Color := clWindowText;
    end
    else
      ApplyPDFDialogDesign(FTabPreviewForm);
  end;
  // Bereits geoeffnete Zusatzfenster bei einem Designwechsel aktualisieren.
  for TabIndex := 0 to Screen.FormCount - 1 do
    if (Screen.Forms[TabIndex] is TPDFGlobalSearchForm) or
       (Screen.Forms[TabIndex].Caption = Tr('Dokumenteigenschaften')) or
       (Screen.Forms[TabIndex].Caption = Tr('Eingebettete PDF-Anlagen')) then
      ApplyPDFDialogDesign(Screen.Forms[TabIndex]);
  if FTabs <> nil then FTabs.Invalidate;
  if FEmptyTabStrip <> nil then FEmptyTabStrip.Invalidate;
  ApplyVCLRibbonDesign;
end;

procedure TPDFTabsForm.RememberLastZoom(Browser: TPDFBrowserForm);
var P: Integer;
begin
  if (Browser = nil) or Browser.IsBasicImage then Exit;
  P := Browser.CurrentPDFZoomPercent;
  if P <= 0 then Exit;
  case Browser.CurrentPDFZoomMode of
    0: FLastPDFZoom := -1;
    1: FLastPDFZoom := 0;
    4: FLastPDFZoom := -3;
  else FLastPDFZoom := EnsureRange(P, 8, 1000); end;
end;

procedure TPDFTabsForm.FillZoomCombos;
var
  Values, Defaults, Layouts: TArray<string>;
  I, J: Integer;
  HeightText, LastText, Selected: string;
begin
  if FVCLRibbon = nil then Exit;
  if SameText(PDFLanguage, 'en') then
  begin HeightText := 'Page height'; LastText := 'Last zoom'; end
  else begin HeightText := 'Seitenhöhe'; LastText := 'Letzte Vergrößerung'; end;
  SetLength(Values, 4 + Length(PDFZoomSteps));
  Values[0] := Tr('Seitenbreite'); Values[1] := Tr('Ganze Seite');
  Values[2] := Tr('Originalgröße (100 %)'); Values[3] := Tr('Benutzerdefiniert');
  Values[4] := HeightText;
  SetLength(Defaults, 4 + Length(PDFZoomSteps));
  Defaults[0] := Values[0]; Defaults[1] := Values[1];
  Defaults[2] := HeightText; Defaults[3] := LastText;
  J := 5;
  for I := Low(PDFZoomSteps) to High(PDFZoomSteps) do
  begin
    Defaults[4 + I] := IntToStr(PDFZoomSteps[I]) + ' %';
    if PDFZoomSteps[I] = 100 then Continue;
    Values[J] := Defaults[4 + I];
    Inc(J);
  end;
  Layouts := TArray<string>.Create('Automatisch', 'Einzelansicht', 'Doppelansicht', 'Seitenweise', 'Durchgehend');
  if SameText(PDFLanguage, 'en') then
    Layouts := TArray<string>.Create('Automatic', 'Single page', 'Two-page view', 'Single page scrolling', 'Continuous');
  FVCLRibbon.SetComboItems(244, Layouts);
  FVCLRibbon.SetComboValue(244, Layouts[EnsureRange(FDefaultLayout, 0, 4)]);
  FVCLRibbon.SetComboItems(115, Values);
  FVCLRibbon.SetComboItems(243, Defaults);
  case FDefaultZoom of
    -1: Selected := Defaults[0];
    -3: Selected := Defaults[2];
    -4: Selected := Defaults[3];
    8..1000: Selected := IntToStr(FDefaultZoom) + ' %';
  else Selected := Defaults[1]; end;
  FVCLRibbon.SetComboValue(243, Selected);
end;

procedure TPDFTabsForm.RefreshLanguage;
var
  I: Integer;
begin
  // Alle Hauptmenues samt Untermenues gemeinsam aktualisieren. Damit werden
  // auch Menuepunkte erfasst, die nicht zu den vier Standardmenues gehoeren.
  if FHelpMainMenu <> nil then
    for I := 0 to FHelpMainMenu.Items.Count - 1 do
      TranslatePDFMenu(FHelpMainMenu.Items[I]);

  // Hauptmenuebezeichnungen explizit aus der deutschen Referenz setzen.
  if FFileMenu <> nil then FFileMenu.Caption := Tr('Datei');
  if FEditMenu <> nil then
    if SameText(PDFLanguage, 'en') then FEditMenu.Caption := 'Tools'
    else FEditMenu.Caption := 'Werkzeuge';
  if FTabPreviewMenuItem <> nil then
  begin
    if SameText(PDFLanguage, 'en') then
      FTabPreviewMenuItem.Caption := 'Show Tab Previews'
    else
      FTabPreviewMenuItem.Caption := 'Registerkartenvorschau anzeigen';
  end;
  if FWorkspaceMenu <> nil then FWorkspaceMenu.Caption := Tr('Arbeitsbereiche');
  if FOptionsMenu <> nil then FOptionsMenu.Caption := Tr('Optionen');
  if FSplitViewMenuItem <> nil then
  begin
    if SameText(PDFLanguage, 'en') then
      FSplitViewMenuItem.Caption := 'Split view'
    else
      FSplitViewMenuItem.Caption := 'Ansicht teilen';
  end;
  if FVisualCompareMenuItem <> nil then
    if SameText(PDFLanguage, 'en') then
      FVisualCompareMenuItem.Caption := 'Compare PDFs visually...'
    else
      FVisualCompareMenuItem.Caption := 'PDFs visuell vergleichen...';
  if FLanguageMenu <> nil then FLanguageMenu.Caption := Tr('Sprache / Language');
  if FHelpRootMenuItem <> nil then FHelpRootMenuItem.Caption := Tr('Hilfe');
  if FDesignMenu <> nil then
  begin
    if SameText(PDFLanguage, 'en') then
      FDesignMenu.Caption := 'Theme'
    else
      FDesignMenu.Caption := 'Design';
    if PDFLanguage = 'en' then
    begin
      FDesignItems[0].Caption := 'Default';
      FDesignItems[1].Caption := 'Modern Light';
      FDesignItems[2].Caption := 'Modern Dark';
      FDesignItems[3].Caption := 'Classic Gray';
      FDesignItems[4].Caption := 'Black';
      FDesignItems[5].Caption := 'Classic Blue';
      FDesignItems[6].Caption := 'Ice Gray';
    end
    else
    begin
      FDesignItems[0].Caption := 'Standard';
      FDesignItems[1].Caption := 'Modern Hell';
      FDesignItems[2].Caption := 'Modern Dunkel';
      FDesignItems[3].Caption := 'Klassisch Grau';
      FDesignItems[4].Caption := 'Schwarz';
      FDesignItems[5].Caption := 'Klassisch Blau';
      FDesignItems[6].Caption := 'Eisgrau';
    end;
  end;
  if FUpdateManualMenuItem <> nil then
    if PDFLanguage = 'en' then FUpdateManualMenuItem.Caption := 'Check for updates...'
    else FUpdateManualMenuItem.Caption := 'Nach Updates suchen...';
  if FUpdateAutoMenuItem <> nil then
    if PDFLanguage = 'en' then FUpdateAutoMenuItem.Caption := 'Check for updates weekly'
    else FUpdateAutoMenuItem.Caption := 'Automatisch wöchentlich nach Updates suchen';

  // Nach dem Setzen der Hauptpunkte nochmals die jeweiligen Untermenues
  // durchlaufen, damit dynamisch geaenderte Beschriftungen nachziehen.
  if FFileMenu <> nil then TranslatePDFMenu(FFileMenu);
  if FEditMenu <> nil then TranslatePDFMenu(FEditMenu);
  if FWorkspaceMenu <> nil then TranslatePDFMenu(FWorkspaceMenu);
  if FOptionsMenu <> nil then TranslatePDFMenu(FOptionsMenu);
  if FHelpRootMenuItem <> nil then TranslatePDFMenu(FHelpRootMenuItem);

  // Abschließender Durchlauf über alle Hauptmenüs: erfasst auch Unterpunkte,
  // die von anderen Routinen nachträglich erzeugt oder geändert wurden.
  if FHelpMainMenu <> nil then
    for I := 0 to FHelpMainMenu.Items.Count - 1 do
      TranslatePDFMenu(FHelpMainMenu.Items[I]);

  if FTrayPopup <> nil then
    for I := 0 to FTrayPopup.Items.Count - 1 do
      TranslatePDFMenu(FTrayPopup.Items[I]);
  if FUpdateManualMenuItem <> nil then
    if PDFLanguage = 'en' then FUpdateManualMenuItem.Caption := 'Check for updates...'
    else FUpdateManualMenuItem.Caption := 'Nach Updates suchen...';
  if FUpdateAutoMenuItem <> nil then
    if PDFLanguage = 'en' then FUpdateAutoMenuItem.Caption := 'Check for updates weekly'
    else FUpdateAutoMenuItem.Caption := 'Automatisch wöchentlich nach Updates suchen';

  // Auch separat erzeugte, bereits geöffnete Dialoge und Hilfsfenster
  // aktualisieren (Dokumenteigenschaften, Textsuche, Anlagenfenster usw.).
  for I := 0 to Screen.FormCount - 1 do
  begin
    if Screen.Forms[I] <> nil then
    begin
      Screen.Forms[I].Caption := Tr(Screen.Forms[I].Caption);
      TranslatePDFControls(Screen.Forms[I]);
      if Screen.Forms[I] is TPDFBrowserForm then
        TPDFBrowserForm(Screen.Forms[I]).RefreshLanguage;
    end;
  end;
  if FTabSplitButton <> nil then
  begin
    if SameText(PDFLanguage, 'en') then
      FTabSplitButton.Hint := 'Split view / Close split view (select two tabs with Ctrl+Click).'
    else
      FTabSplitButton.Hint := 'Ansicht teilen / Teilung beenden (zwei Registerkarten mit Strg+Klick auswählen)';
  end;
  if FTabTextSearchButton <> nil then
    if SameText(PDFLanguage, 'en') then
      FTabTextSearchButton.Hint := 'Search text in the left PDF (Ctrl+F)'
    else
      FTabTextSearchButton.Hint := 'Text im linken PDF suchen (Strg+F)';
  if FLeftPDFOverlay <> nil then
    for I := 0 to FLeftPDFOverlay.ControlCount - 1 do
      if (FLeftPDFOverlay.Controls[I] is TButton) and
         (TButton(FLeftPDFOverlay.Controls[I]).Tag = 0) and
         (TButton(FLeftPDFOverlay.Controls[I]) <> FTabSplitButton) and
         (TButton(FLeftPDFOverlay.Controls[I]) <> FTabTextSearchButton) and
         (FLeftPDFOverlay.Controls[I] <> FSyncScrollButton) and
         (FLeftPDFOverlay.Controls[I] <> FSyncZoomButton) then
        if SameText(PDFLanguage, 'en') then
          TButton(FLeftPDFOverlay.Controls[I]).Hint := 'Show / hide thumbnails in the left PDF'
        else
          TButton(FLeftPDFOverlay.Controls[I]).Hint := 'Miniaturansicht links ein-/ausblenden';
  if FRightPDFOverlay <> nil then
    for I := 0 to FRightPDFOverlay.ControlCount - 1 do
      if FRightPDFOverlay.Controls[I] is TButton then
        with TButton(FRightPDFOverlay.Controls[I]) do
          if SameText(PDFLanguage, 'en') then
          begin
            if Tag = 1 then
            begin
              if Caption = '⌕' then Hint := 'Search text in the right PDF (Ctrl+F)'
              else Hint := 'Show / hide thumbnails in the right PDF';
            end
            else Hint := 'Close split view';
          end
          else
          begin
            if Tag = 1 then
            begin
              if Caption = '⌕' then Hint := 'Text im rechten PDF suchen (Strg+F)'
              else Hint := 'Miniaturansicht rechts ein-/ausblenden';
            end
            else Hint := 'Zweifensteransicht beenden';
          end;
  UpdateSplitSyncButtons;
  if FTabSearchButton <> nil then
    FTabSearchButton.Hint := Tr('Geöffnete Registerkarten suchen (Strg+Umsch+A)');
  if FGermanMenuItem <> nil then FGermanMenuItem.Checked := PDFLanguage = 'de';
  if FEnglishMenuItem <> nil then FEnglishMenuItem.Checked := PDFLanguage = 'en';

  // Startseite auch bei einem Sprachwechsel ohne Neustart aktualisieren.
  if FWelcomeHint <> nil then
    FWelcomeHint.Caption := Tr('PDFs und Bilder öffnen oder hierher ziehen (Strg+O)');
  if FWelcomeOpenButton <> nil then
  begin
    FWelcomeOpenButton.Caption := Tr('PDFs und Bilder öffnen...');
    FWelcomeOpenButton.Hint := Tr('Eine oder mehrere PDFs und Bilder öffnen (Strg+O)');
  end;
  if FWelcomeWorkspaceButton <> nil then
  begin
    FWelcomeWorkspaceButton.Caption := Tr('Arbeitsbereiche verwalten...');
    FWelcomeWorkspaceButton.Hint := Tr('Gespeicherte Arbeitsbereiche verwalten');
  end;

  // Hilfe bleibt rechts, unabhängig von der gewählten Sprache.
  AlignHelpMenuRight;
  DrawMenuBar(Handle);

  if FGlobalSearchForm <> nil then
  begin
    FGlobalSearchForm.Close;
    FreeAndNil(FGlobalSearchForm);
  end;
end;

procedure TPDFTabsForm.ChangeLanguageClick(Sender: TObject);
var
  NewLanguage: string;
  Answer: Integer;
begin
  if Sender = FGermanMenuItem then NewLanguage := 'de'
  else if Sender = FEnglishMenuItem then NewLanguage := 'en'
  else Exit;

  if SameText(PDFLanguage, NewLanguage) then Exit;
  // Alle Rueckfragen in der bisher aktiven Sprache anzeigen.
  // Die neue Sprache wird erst nach der Abfrage gespeichert.

  // Windows Task Dialog: moderner, systemeigener Dialog mit nativer
  // High-DPI-/4K-Skalierung. Kein eigenes Formular mit festen Pixelmassen.
  with TTaskDialog.Create(Self) do
  try
    Caption := 'FreePDF64-Viewer Portable';
    MainIcon := tdiInformation;
    CommonButtons := [tcbYes, tcbNo];
    DefaultButton := tcbYes;
    if SameText(PDFLanguage, 'en') then
    begin
      Title := 'Language change saved';
      Text := 'The new language will be applied after restarting the viewer.' +
        sLineBreak + sLineBreak + 'Would you like to restart now?';
      FooterText := 'Open documents will be checked for unsaved changes before closing.';
    end
    else
    begin
      Title := 'Spracheinstellung gespeichert';
      Text := 'Die neue Sprache wird nach einem Neustart des Viewers aktiviert.' +
        sLineBreak + sLineBreak + 'Möchten Sie das Programm jetzt neu starten?';
      FooterText := 'Vor dem Schließen werden offene Dokumente auf ungespeicherte Änderungen geprüft.';
    end;
    try
      if Execute then
        Answer := ModalResult
      else
        Answer := mrNo;
    except
      // Fallback fuer Umgebungen ohne TaskDialog-Unterstuetzung.
      if SameText(PDFLanguage, 'en') then
        Answer := MessageDlg('Restart now to apply the new language?',
          mtConfirmation, [mbYes, mbNo], 0)
      else
        Answer := MessageDlg('Jetzt neu starten, um die neue Sprache anzuwenden?',
          mtConfirmation, [mbYes, mbNo], 0);
    end;
  finally
    Free;
  end;

  if Answer <> mrYes then
  begin
    // Kein Neustart: Einstellung fuer den naechsten Programmstart speichern.
    SetPDFLanguage(NewLanguage);
    FGermanMenuItem.Checked := NewLanguage = 'de';
    FEnglishMenuItem.Checked := NewLanguage = 'en';
    Exit;
  end;
  // Die normale Schliessroutine prueft ungespeicherte PDF-Aenderungen
  // noch in der bisherigen Sprache.
  FPendingRestartLanguage := NewLanguage;
  FRestartRequested := True;
  FExitFromTray := True;
  Close;
  // Bei abgebrochenem Schliessen darf ein spaeteres Schliessen
  // nicht versehentlich einen Neustart ausloesen.
  FRestartRequested := False;
  FPendingRestartLanguage := '';
  FExitFromTray := False;
end;

constructor TPDFTabsForm.Create(AOwner: TComponent);
var
  Header: TPanel;
  HelpItem: TMenuItem;
  Ini: TIniFile;
  SearchArea: TPanel;
  TabHost: TPanel;
  Dpi: Integer;
  ButtonHeight: Integer;
  DesignI: Integer;
  StartImageStream: TResourceStream;
  StartImagePNG: TPngImage;
begin
  inherited CreateNew(AOwner);
  FRecentListDirty := True;
  for DesignI := 1 to ParamCount do
    if IsSupportedViewerFile(ParamStr(DesignI)) and
       FileExists(ExpandFileName(ParamStr(DesignI))) then
    begin
      FStartupDocumentPending := True;
      Break;
    end;
  KeyPreview := True;
  FNavigationEvents := TApplicationEvents.Create(Self);
  FNavigationEvents.OnMessage := NavigationApplicationMessage;
  OnKeyDown := ViewerKeyDown;
  Dpi := CurrentPPI;
  if Dpi < 96 then Dpi := 96;
  ButtonHeight := Max(MulDiv(26, Dpi, 96), Canvas.TextHeight('Ag') + MulDiv(10, Dpi, 96));
  PDFTabsWindow := Self;
  FPendingPDFDisposals := TList.Create;
  // WM_SIZE wird beim Maximieren/Wiederherstellen mehrfach ausgeloest.
  // Erst nach der letzten Groessenaenderung den PDF-Viewport aktualisieren.
  FWindowResizeTimer := TTimer.Create(Self);
  FWindowResizeTimer.Enabled := False;
  FWindowResizeTimer.Interval := 180;
  FWindowResizeTimer.OnTimer := WindowResizeSettled;
  FPDFDisposalTimer := TTimer.Create(Self);
  FPDFDisposalTimer.Enabled := False;
  FPDFDisposalTimer.Interval := 100;
  FPDFDisposalTimer.OnTimer := PDFDisposalTimerTick;
  FClosedPDFs := TStringList.Create;
  FSessionPDFs := TStringList.Create;
  LoadClosedPDFs;
  // Benannte Arbeitsbereiche werden bei Bedarf aus dem Ordner geladen.
  FRecentPDFs := TStringList.Create;
  LoadRecentPDFs;
  CleanupRecentThumbnails(False);
  InitializePDFLanguage(TabsIniFileName);
  FUpdateStartupTimer := TTimer.Create(Self);
  FUpdateStartupTimer.Enabled := False;
  FUpdateStartupTimer.Interval := 3500;
  FUpdateStartupTimer.OnTimer := UpdateStartupTick;
  // Eigenstaendiges Hilfe-Menue des portablen Viewers.
  FHelpMainMenu := TMainMenu.Create(Self);
  FHomeMenu := TMenuItem.Create(FHelpMainMenu);
  FHomeMenu.Caption := 'Home';
  FHomeMenu.OnClick := HomeMenuClick;
  FHelpMainMenu.Items.Add(FHomeMenu);
  FFileMenu := TMenuItem.Create(FHelpMainMenu);
  FFileMenu.Caption := Tr('Datei');
  FHelpMainMenu.Items.Add(FFileMenu);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := Tr('PDFs und Bilder öffnen...');
  HelpItem.ShortCut := ShortCut(Ord('O'), [ssCtrl]);
  HelpItem.OnClick := OpenPDFClick;
  FFileMenu.Add(HelpItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := Tr('PDF neu laden (Änderungen verwerfen)');
  HelpItem.OnClick := ReloadActivePDFClick;
  FFileMenu.Add(HelpItem);
  if RunningAlongsideFreePDF64 then
  begin
    HelpItem := TMenuItem.Create(FHelpMainMenu);
    HelpItem.Caption := '-';
    FFileMenu.Add(HelpItem);
    HelpItem := TMenuItem.Create(FHelpMainMenu);
    HelpItem.Caption := Tr('FreePDF64 öffnen');
    HelpItem.OnClick := OpenMainProgramClick;
    FFileMenu.Add(HelpItem);
  end;
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := '-';
  FFileMenu.Add(HelpItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := Tr('Beenden');
  HelpItem.ShortCut := ShortCut(VK_F4, [ssAlt]);
  HelpItem.OnClick := ExitFromTray;
  FFileMenu.Add(HelpItem);
  // Suchfunktionen gehoeren in Bearbeiten, nicht in Datei.
  // Vorbereitung der geteilten Ansicht. Bis zur Einbindung zweier
  // unabhaengiger PDF-Hosts bewusst deaktiviert (kein Schein-Feature).
  FSplitShiftTab := -1;
  FSplitLastSelectedTab := nil;
  FSplitSelectedTab := nil;
  FSplitViewMenuItem := TMenuItem.Create(FHelpMainMenu);
  FSplitViewMenuItem.Caption := 'Ansicht teilen';
  FSplitViewMenuItem.Enabled := False;
  FSplitViewMenuItem.OnClick := SplitMenuClick;
  // Der Menuepunkt wird weiter unten in Werkzeuge eingefuegt.
  FVisualCompareMenuItem := TMenuItem.Create(FHelpMainMenu);
  FVisualCompareMenuItem.Caption := 'PDFs visuell vergleichen...';
  // Beim Erzeugen ist noch keine Zweifensteransicht aktiv.
  FVisualCompareMenuItem.Enabled := False;
  FVisualCompareMenuItem.Visible := False;
  FVisualCompareMenuItem.OnClick := VisualCompareClick;
  FHelpMainMenu.Items.Add(FVisualCompareMenuItem);
  FEditMenu := TMenuItem.Create(FHelpMainMenu);
  FEditMenu.Caption := 'Werkzeuge';
  FEditMenu.OnClick := EditMenuClick;
  FHelpMainMenu.Items.Add(FEditMenu);
  // Geteilte Ansicht als eigener Abschnitt in Werkzeuge.
  FEditMenu.Add(FSplitViewMenuItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := '-';
  FEditMenu.Add(HelpItem);
  FLocalSearchMenuItem := TMenuItem.Create(FHelpMainMenu);
  FLocalSearchMenuItem.Caption := Tr('Text suchen');
  FLocalSearchMenuItem.ShortCut := ShortCut(Ord('F'), [ssCtrl]);
  FLocalSearchMenuItem.OnClick := LocalSearchMenuClick;
  FEditMenu.Add(FLocalSearchMenuItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  FGlobalSearchMenuItem := TMenuItem.Create(FHelpMainMenu);
  FGlobalSearchMenuItem.Caption := Tr('Globale PDF-Suche');
  FGlobalSearchMenuItem.ShortCut := ShortCut(Ord('F'), [ssCtrl, ssShift]);
  FGlobalSearchMenuItem.OnClick := GlobalSearchClick;
  FEditMenu.Add(FGlobalSearchMenuItem);
  // Trennlinie zwischen Suchfunktionen und PDF-Zusammenfuehrung.
  FEditMenu.Add(TMenuItem.Create(FHelpMainMenu));
  FEditMenu.Items[FEditMenu.Count - 1].Caption := '-';
  FMergePDFMenuItem := TMenuItem.Create(FHelpMainMenu);
  FMergePDFMenuItem.Caption := Tr('PDFs zusammenführen...');
  FMergePDFMenuItem.OnClick := MergePDFClick;
  FMergePDFMenuItem.Enabled := False;
  FEditMenu.Add(FMergePDFMenuItem);
  FEditMenu.Add(TMenuItem.Create(FHelpMainMenu));
  FEditMenu.Items[FEditMenu.Count - 1].Caption := '-';
  FTabPreviewMenuItem := TMenuItem.Create(FHelpMainMenu);
  FTabPreviewMenuItem.Caption := 'Registerkartenvorschau anzeigen';
  FTabPreviewMenuItem.OnClick := TabPreviewMenuClick;
  FEditMenu.Add(FTabPreviewMenuItem);
  with TIniFile.Create(TabsIniFileName) do
  try
    FTabPreviewEnabled := ReadBool('Viewer', 'TabPreviewEnabled', True);
  finally
    Free;
  end;
  FTabPreviewMenuItem.Checked := FTabPreviewEnabled;
  FLocalSearchMenuItem.Enabled := False;
  FGlobalSearchMenuItem.Enabled := False;
  FWorkspaceMenu := TMenuItem.Create(FHelpMainMenu);
  FWorkspaceMenu.Caption := Tr('Arbeitsbereiche');
  // Direkt rechts neben Datei, unabhaengig vom Erzeugungszeitpunkt.
  FHelpMainMenu.Items.Insert(FHelpMainMenu.Items.IndexOf(FFileMenu) + 1, FWorkspaceMenu);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := Tr('Arbeitsbereiche verwalten...');
  HelpItem.OnClick := ManageWorkspacesClick;
  FWorkspaceMenu.Add(HelpItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := Tr('Arbeitsbereich speichern...');
  HelpItem.OnClick := SaveWorkspaceClick;
  FWorkspaceMenu.Add(HelpItem);
  // Einstellungen in einem eigenen Hauptmenü bündeln.
  FOptionsMenu := TMenuItem.Create(FHelpMainMenu);
  FOptionsMenu.Caption := Tr('Optionen');
  FHelpMainMenu.Items.Add(FOptionsMenu);
  FOptionsMenu.Visible := True;
  // Umschaltbare Viewer-Farbdesigns; 0 bewahrt den bisherigen Zustand.
  FDesignMenu := TMenuItem.Create(FHelpMainMenu);
  FDesignMenu.Caption := 'Design';
  for DesignI := 0 to 6 do
  begin
    FDesignItems[DesignI] := TMenuItem.Create(FHelpMainMenu);
    FDesignItems[DesignI].Tag := DesignI;
    FDesignItems[DesignI].RadioItem := True;
    FDesignItems[DesignI].GroupIndex := 23;
    FDesignItems[DesignI].OnClick := DesignClick;
    // Designs 2 (Modern Dunkel) und 4 (Schwarz) bleiben intern reserviert.
    if (DesignI <> 2) and (DesignI <> 4) and (DesignI <> 6) then
      FDesignMenu.Add(FDesignItems[DesignI]);
  end;
  // Klassisch Grau und Eisgrau sind eigenstaendige Designs.
  // Zwei direkte Menueeintraege statt eines aufklappenden Untermenues:
  // Der Benutzer kann den gewuenschten Modus ohne automatische Navigation waehlen.
  // Design 3 behaelt die klassische 3D-Optik; Design 6 ist Eisgrau.
  FDesignItems[3].RadioItem := True;
  FDesignItems[3].AutoCheck := False;
  FDesignItems[6].RadioItem := True;
  FDesignItems[6].AutoCheck := False;
  FDesignItems[6].GroupIndex := 23;
  FDesignMenu.Insert(FDesignMenu.IndexOf(FDesignItems[3]) + 1, FDesignItems[6]);
  with TIniFile.Create(TabsIniFileName) do
  try
    FDesignIndex := ReadInteger('Viewer', 'Design', 0);
  finally
    Free;
  end;
  if (FDesignIndex < 0) or (FDesignIndex > 6) or (FDesignIndex = 2) or (FDesignIndex = 4) then
    FDesignIndex := 0;
  for DesignI := 0 to 6 do
    FDesignItems[DesignI].Checked := (DesignI = FDesignIndex);
  // Sprache: Windows-UI-Sprache beim ersten Start, danach INI-Auswahl.
  FLanguageMenu := TMenuItem.Create(FHelpMainMenu);
  FLanguageMenu.Caption := Tr('Sprache / Language');
  FOptionsMenu.Add(FLanguageMenu);
  FGermanMenuItem := TMenuItem.Create(FHelpMainMenu);
  FGermanMenuItem.Caption := Tr('Deutsch');
  FGermanMenuItem.RadioItem := True;
  FGermanMenuItem.GroupIndex := 1;
  FGermanMenuItem.OnClick := ChangeLanguageClick;
  FLanguageMenu.Add(FGermanMenuItem);
  FEnglishMenuItem := TMenuItem.Create(FHelpMainMenu);
  FEnglishMenuItem.Caption := 'English';
  FEnglishMenuItem.RadioItem := True;
  FEnglishMenuItem.GroupIndex := 1;
  FEnglishMenuItem.OnClick := ChangeLanguageClick;
  FLanguageMenu.Add(FEnglishMenuItem);
  FGermanMenuItem.Checked := PDFLanguage = 'de';
  FEnglishMenuItem.Checked := PDFLanguage = 'en';
  // Design direkt unterhalb der Sprachauswahl anzeigen.
  FOptionsMenu.Add(FDesignMenu);
  // Sprachwahl optisch von den restlichen Optionen trennen.
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := '-';
  FOptionsMenu.Add(HelpItem);
  // Programmstart: zusammengehörige Optionen direkt untereinander.
  FWindowsStartMenuItem := TMenuItem.Create(FHelpMainMenu);
  FWindowsStartMenuItem.Caption := Tr('Mit Windows starten');
  FWindowsStartMenuItem.OnClick := ToggleWindowsStart;
  FOptionsMenu.Add(FWindowsStartMenuItem);
  FStartMinimizedMenuItem := TMenuItem.Create(FHelpMainMenu);
  FStartMinimizedMenuItem.Caption := Tr('Beim Start minimieren');
  FStartMinimizedMenuItem.OnClick := ToggleStartMinimized;
  FOptionsMenu.Add(FStartMinimizedMenuItem);
  FSessionMenu := TMenuItem.Create(FHelpMainMenu);
  FSessionMenu.Caption := Tr('Sitzungswiederherstellung');
  FOptionsMenu.Add(FSessionMenu);
  for DesignI := 0 to 2 do
  begin
    HelpItem := TMenuItem.Create(FSessionMenu);
    case DesignI of
      0: HelpItem.Caption := Tr('Erneute Nachfrage');
      1: HelpItem.Caption := Tr('Automatisch wiederherstellen');
      2: HelpItem.Caption := Tr('Startseite ohne Nachfrage');
    end;
    HelpItem.Tag := 240 + DesignI;
    HelpItem.RadioItem := True;
    HelpItem.GroupIndex := 1;
    HelpItem.OnClick := SessionModeClick;
    FSessionMenu.Add(HelpItem);
  end;
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    FSessionRestoreMode := EnsureRange(Ini.ReadInteger('Viewer', 'SessionRestoreMode', 0), 0, 2);
    FDefaultZoom := Ini.ReadInteger('Viewer', 'DefaultZoom', 0);
    FDefaultLayout := EnsureRange(Ini.ReadInteger('Viewer', 'DefaultLayout', 0), 0, 4);
    FLastPDFZoom := Ini.ReadInteger('Viewer', 'LastPDFZoom', 0);
  finally
    Ini.Free;
  end;
  UpdateSessionMode;
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := '-';
  FOptionsMenu.Add(HelpItem);
  // Fensterverhalten beim Schließen.
  FTrayMenuItem := TMenuItem.Create(FHelpMainMenu);
  FTrayMenuItem.Caption := Tr('Beim Schließen in den Infobereich');
  FTrayMenuItem.AutoCheck := False;
  FTrayMenuItem.OnClick := ToggleTrayMode;
  FOptionsMenu.Add(FTrayMenuItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := '-';
  FOptionsMenu.Add(HelpItem);
  // Windows-Dateizuordnung.
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := Tr('PDF-Dateien mit dem FreePDF64-Viewer verknüpfen...');
  HelpItem.OnClick := PDFVerknuepfungClick;
  FOptionsMenu.Add(HelpItem);
  FHelpRootMenuItem := TMenuItem.Create(FHelpMainMenu);
  FHelpRootMenuItem.Caption := Tr('Hilfe');
  FHelpMainMenu.Items.Add(FHelpRootMenuItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := Tr('Funktionsübersicht');
  HelpItem.ShortCut := ShortCut(VK_F1, []);
  HelpItem.OnClick := ShowViewerHelp;
  FHelpRootMenuItem.Add(HelpItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := '-';
  FHelpRootMenuItem.Add(HelpItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := 'Nach Updates suchen...';
  HelpItem.OnClick := UpdateManualClick;
  FHelpRootMenuItem.Add(HelpItem);
  FUpdateManualMenuItem := HelpItem;
  FUpdateAutoMenuItem := TMenuItem.Create(FHelpMainMenu);
  FUpdateAutoMenuItem.Caption := 'Automatisch wöchentlich nach Updates suchen';
  FUpdateAutoMenuItem.OnClick := UpdateAutoClick;
  FHelpRootMenuItem.Add(FUpdateAutoMenuItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := '-';
  FHelpRootMenuItem.Add(HelpItem);
  HelpItem := TMenuItem.Create(FHelpMainMenu);
  HelpItem.Caption := Tr('Über FreePDF64-Viewer...');
  HelpItem.OnClick := ShowAboutViewer;
  FHelpRootMenuItem.Add(HelpItem);
  Ini := TIniFile.Create(TabsIniFileName);
  try
    FUpdateAutoMenuItem.Checked := Ini.ReadBool('Updates', 'Automatic', True);
    FTrayEnabled := Ini.ReadBool('Viewer', 'BeimSchliessenInTray', False);
    FStartMinimized := Ini.ReadBool('Viewer', 'BeimStartMinimieren', False);
  finally
    Ini.Free;
  end;
  FTrayMenuItem.Checked := FTrayEnabled;
  FWindowsStartMenuItem.Checked := IsWindowsStartEnabled;
  FStartMinimizedMenuItem.Checked := FStartMinimized;
  // Startverhalten gilt fuer jeden Programmstart, unabhaengig vom
  // Windows-Autostart. Die Tray-Option gilt ausschliesslich beim X.
  FStartupMinimizePending := FStartMinimized;
  // Beim Start aus FreePDF64 nur Sprache und Design unter Optionen anbieten.
  UpdateIntegratedOptionsVisibility;
  // Erst nach dem Ein-/Ausblenden von Optionen das fertige Menue zuweisen.
  // So wird die Rechtsbuendigkeit nicht durch einen spaeteren Neuaufbau
  // des Windows-Menues wieder verworfen.
  Menu := FHelpMainMenu;
  AlignHelpMenuRight;

  FTrayPopup := TPopupMenu.Create(Self);
  HelpItem := TMenuItem.Create(FTrayPopup);
  HelpItem.Caption := Tr('FreePDF64-Viewer anzeigen');
  HelpItem.Default := True;
  HelpItem.OnClick := RestoreFromTray;
  FTrayPopup.Items.Add(HelpItem);
  HelpItem := TMenuItem.Create(FTrayPopup);
  HelpItem.Caption := '-';
  FTrayPopup.Items.Add(HelpItem);
  HelpItem := TMenuItem.Create(FTrayPopup);
  HelpItem.Caption := Tr('FreePDF64-Viewer beenden');
  HelpItem.OnClick := ExitFromTray;
  FTrayPopup.Items.Add(HelpItem);
  FTabContextMenu := TPopupMenu.Create(Self);
  FTabContextMenu.OnPopup := TabContextPopup;
  FReopenClosedItem := TMenuItem.Create(FTabContextMenu);
  // Untermenü wird bei jedem Öffnen aus den letzten 20 PDFs aufgebaut.
  FTabContextMenu.Items.Add(FReopenClosedItem);
  // Normales Fenster, keine TopMost-Eigenschaft.
  FormStyle := fsNormal;
  BorderStyle := bsSizeable;
  Constraints.MinWidth := 450;
  Constraints.MinHeight := 300;
  PopupMode := pmNone;
  Caption := 'FreePDF64-Viewer Portable';
  Width := 1100;
  Height := 800;
  Position := poDesigned;
  DoubleBuffered := True;
  Header := TPanel.Create(Self);
  FViewerHeader := Header;
  Header.Parent := Self;
  Header.Align := alTop;
  Header.Height := 0;
  Header.Visible := False;
  Header.BevelOuter := bvNone;
  FWelcomePanel := TScrollBox.Create(Self);
  FWelcomePanel.Visible := not FStartupDocumentPending;
  FWelcomePanel.Parent := Self;
  FWelcomePanel.Align := alClient;
  FWelcomePanel.BorderStyle := bsNone;
  FWelcomePanel.AutoScroll := True;
  FWelcomePanel.VertScrollBar.Visible := True;
  FWelcomePanel.VertScrollBar.Tracking := True;
  FWelcomePanel.HorzScrollBar.Visible := False;
  FWelcomePanel.Color := RGB(248, 250, 253);
  FWelcomePanel.ParentBackground := False;
  // Auch ohne geöffnete PDF steht der vorhandene Wiederherstellungsverlauf
  // über das Kontextmenü zur Verfügung.
  FWelcomePanel.PopupMenu := FTabContextMenu;

  // Das Startbild ist als Ressource in der EXE eingebettet.
  FWelcomeImage := TImage.Create(Self);
  FWelcomeImage.Parent := FWelcomePanel;
  FWelcomeImage.PopupMenu := FTabContextMenu;
  FWelcomeImage.Proportional := True;
  FWelcomeImage.Stretch := True;
  FWelcomeImage.Center := True;
  FWelcomeImage.Transparent := True;
  try
    StartImageStream := TResourceStream.Create(HInstance,
      'VIEWER_STARTBILD', RT_RCDATA);
    try
      StartImagePNG := TPngImage.Create;
      try
        StartImagePNG.LoadFromStream(StartImageStream);
        FWelcomeImage.Picture.Assign(StartImagePNG);
      finally
        StartImagePNG.Free;
      end;
    finally
      StartImageStream.Free;
    end;
  except
    FWelcomeImage.Visible := False;
  end;

  FWelcomeTitle := TLabel.Create(Self);
  FWelcomeTitle.Parent := FWelcomePanel;
  FWelcomeTitle.PopupMenu := FTabContextMenu;
  FWelcomeTitle.AutoSize := True;
  FWelcomeTitle.Font.Size := 19;
  FWelcomeTitle.Font.Name := 'Segoe UI';
  FWelcomeTitle.Font.Color := RGB(29, 45, 67);
  FWelcomeTitle.Font.Style := [fsBold];
  FWelcomeTitle.Caption := Tr('Willkommen beim FreePDF64-Viewer Portable');

  FWelcomeHint := TLabel.Create(Self);
  FWelcomeHint.Parent := FWelcomePanel;
  FWelcomeHint.PopupMenu := FTabContextMenu;
  FWelcomeHint.AutoSize := True;
  FWelcomeHint.Font.Size := 11;
  FWelcomeHint.Font.Name := 'Segoe UI';
  FWelcomeHint.Font.Color := RGB(94, 108, 126);
  FWelcomeHint.Caption := Tr('PDFs und Bilder öffnen oder hierher ziehen (Strg+O)');

  FWelcomeOpenButton := TButton.Create(Self);
  FWelcomeOpenButton.Parent := FWelcomePanel;
  FWelcomeOpenButton.PopupMenu := FTabContextMenu;
  FWelcomeOpenButton.Caption := Tr('PDFs und Bilder öffnen...');
  FWelcomeOpenButton.Width := MulDiv(260, Dpi, 96);
  FWelcomeOpenButton.Height := MulDiv(36, Dpi, 96);
  FWelcomeOpenButton.Font.Name := 'Segoe UI';
  FWelcomeOpenButton.Font.Style := [fsBold];
  FWelcomeOpenButton.Hint := Tr('Eine oder mehrere PDFs und Bilder öffnen (Strg+O)');
  FWelcomeOpenButton.ShowHint := True;
  FWelcomeOpenButton.OnClick := OpenPDFClick;
  FWelcomeWorkspaceButton := TButton.Create(Self);
  FWelcomeWorkspaceButton.Parent := FWelcomePanel;
  FWelcomeWorkspaceButton.Caption := Tr('Arbeitsbereiche verwalten...');
  FWelcomeWorkspaceButton.Width := MulDiv(260, Dpi, 96);
  FWelcomeWorkspaceButton.Height := MulDiv(36, Dpi, 96);
  FWelcomeWorkspaceButton.Font.Name := 'Segoe UI';
  FWelcomeWorkspaceButton.Font.Style := [fsBold];
  FWelcomeWorkspaceButton.Hint := Tr('Gespeicherte Arbeitsbereiche verwalten');
  FWelcomeWorkspaceButton.ShowHint := True;
  FWelcomeWorkspaceButton.OnClick := ManageWorkspacesClick;
  FRecentTitle := TLabel.Create(Self);
  FRecentTitle.Parent := FWelcomePanel;
  FRecentTitle.Font.Name := 'Segoe UI';
  FRecentTitle.Font.Size := 12;
  FRecentTitle.Font.Style := [fsBold];
  FRecentTitle.Caption := Tr('Zuletzt geöffnete Dateien');

  FRecentScroll := TRecentPDFScrollBox.Create(Self);
  FRecentScroll.Parent := FWelcomePanel;
  FRecentScroll.BorderStyle := bsNone;
  FRecentScroll.Color := RGB(248, 250, 253);
  FRecentScroll.ParentBackground := False;
  // Nur die äußere Startseite scrollt. Die innere Liste darf beim
  // Umordnen von 10 Zeilen auf 2 Spalten keinen Scroll-Offset behalten.
  FRecentScroll.AutoScroll := False;
  FRecentScroll.VertScrollBar.Tracking := True;
  FRecentScroll.HorzScrollBar.Visible := False;
  FRecentScroll.VertScrollBar.Visible := False;

  FRecentClearButton := TButton.Create(Self);
  FRecentClearButton.Parent := FWelcomePanel;
  FRecentClearButton.Caption := Tr('Verlauf löschen');
  FRecentClearButton.OnClick := RecentPDFClear;

  FRecentPopup := TPopupMenu.Create(Self);
  HelpItem := TMenuItem.Create(FRecentPopup);
  HelpItem.Caption := Tr('Aus Liste entfernen');
  HelpItem.OnClick := RecentPDFRemove;
  FRecentPopup.Items.Add(HelpItem);
  HelpItem := TMenuItem.Create(FRecentPopup);
  HelpItem.Caption := Tr('Dateiordner öffnen');
  HelpItem.OnClick := RecentPDFShowFolder;
  FRecentPopup.Items.Add(HelpItem);
  HelpItem := TMenuItem.Create(FRecentPopup);
  HelpItem.OnClick := SendRecentByEmail;
  FRecentPopup.Items.Add(HelpItem);
  FWelcomePanel.OnResize := WelcomeResize;

  // Tabs und Bedienelemente teilen sich denselben horizontalen Bereich.
  // Rechts wird eine feste Spalte reserviert, ohne zusaetzliche Zeile.
  TabHost := TPanel.Create(Self);
  TabHost.Parent := Self;
  TabHost.Align := alClient;
  TabHost.BevelOuter := bvNone;
  // Test: Registerkarten-Container gepuffert zeichnen.
  TabHost.ParentDoubleBuffered := False;
  TabHost.DoubleBuffered := True;
  TabHost.Caption := '';
  // Eigener reservierter Bereich links: keine Ueberlagerung der ersten Registerkarte.
  FLeftPDFOverlay := TPanel.Create(Self);
  FLeftPDFOverlay.Parent := TabHost;
  // Overlay auf der vorhandenen PDF-Symbolleistenzeile, keine zusaetzliche
  // Kopfzeile und kein alLeft-Streifen. Die Tabs behalten ihre volle Breite.
  FLeftPDFOverlay.Align := alNone;
  FLeftPDFOverlay.SetBounds(2, 2,
    MulDiv(79, Dpi, 96), MulDiv(24, Dpi, 96));
  FLeftPDFOverlay.BevelOuter := bvNone;
  FLeftPDFOverlay.Caption := '';
  FLeftPDFOverlay.ParentBackground := False;
  FLeftPDFOverlay.Color := clBtnFace;
  FLeftPDFOverlay.Visible := False;
  FTabs := TPageControl.Create(Self);
  FTabs.Visible := False;
  FTabs.Parent := TabHost;
  // Das native Register-Control verarbeitet den freien Streifen selbst.
  // WM_CONTEXTMENU erfasst deshalb auch Rechtsklicks neben den Tabs.
  FOriginalTabsWindowProc := FTabs.WindowProc;
  FTabs.WindowProc := TabsWindowProc;
  Header.PopupMenu := FTabContextMenu;
  FTabs.DoubleBuffered := True;
  FTabs.Align := alClient;
  FDragTabIndex := -1;
  FDraggingTab := False;
  FDragTimer := TTimer.Create(Self);
  FDragTimer.Enabled := False;
  FDragTimer.Interval := 16;
  FDragTimer.OnTimer := DragTabTick;
  FTabs.OnMouseDown := TabMouseDown;
  FTabs.OnMouseUp := TabMouseUp;
  FTabs.ShowHint := False; // Pfad niemals als vererbbarer VCL-Hint
  FTabHintWindow := TTabSearchHintWindow.Create(Self);
  FHintTabIndex := -1;
  FTrackingTabsMouseLeave := False;
  FTabHintWatchTimer := TTimer.Create(Self);
  FTabHintWatchTimer.Enabled := False;
  FTabHintWatchTimer.Interval := 50;
  FTabHintWatchTimer.OnTimer := TabHintWatchTimerTick;
  FTabPreviewIndex := -1;
  FTabPreviewTimer := TTimer.Create(Self);
  FTabPreviewTimer.Interval := 75;
  FTabPreviewTimer.Enabled := False;
  FTabPreviewTimer.OnTimer := TabPreviewTimerTick;
  FHoverCloseTabIndex := -1;
  FTabs.OnMouseMove := TabsMouseMove;
  FTabs.OnMouseLeave := TabsMouseLeave;
  FTabs.OnChanging := TabsChanging;
  FTabs.OnChange := TabsChange;
  FTabs.OnResize := TabsResized;
  FTabs.OwnerDraw := True;
  FTabs.OnDrawTab := DrawPDFTab;
  // Die freie Registerleiste ist bei TPageControl nicht in allen
  // Windows/VCL-Versionen zuverlässig über dessen Mausereignisse erreichbar.
  // Ein eigenes Steuerelement deckt ausschließlich den freien Bereich ab.
  FEmptyTabStrip := TPanel.Create(Self);
  FEmptyTabStrip.Parent := FTabs;
  FEmptyTabStrip.BevelOuter := bvNone;
  FEmptyTabStrip.Caption := '';
  FEmptyTabStrip.ParentBackground := False;
  FEmptyTabStrip.Color := clBtnFace;
  FEmptyTabStrip.Cursor := crDefault;
  FEmptyTabStrip.OnMouseUp := EmptyTabStripMouseUp;
  UpdateEmptyTabStrip;
  // Hauptprogramm im selben Prozess sichtbar machen.
  FMainProgramButton := TPDFDesignButton.Create(Self);
  FMainProgramButton.Parent := Header;
  FMainProgramButton.Align := alLeft;
  FMainProgramButton.Width := Max(MulDiv(170, Dpi, 96),
    Canvas.TextWidth('FreePDF64 öffnen') + MulDiv(28, Dpi, 96));
  FMainProgramButton.Caption := Tr('FreePDF64 öffnen');
  FMainProgramButton.Hint := Tr('FreePDF64-Hauptprogramm öffnen');
  FMainProgramButton.ShowHint := True;
  FMainProgramButton.OnClick := OpenMainProgramClick;
  FMainProgramButton.Visible := False; // Portable: kein Hauptprogramm
  // Rechts im Tabstreifen: Pfeile | PDF-Anzahl | Suche.
  // Eigenes Overlay reserviert einen festen Bereich fuer die Bedienung.
  SearchArea := TPanel.Create(Self);
  SearchArea.Parent := TabHost;
  // Als Geschwister-Control liegt die Aktionsleiste oberhalb der nativen
  // Windows-UpDown-Pfeile des TPageControl.
  SearchArea.Align := alNone;
  SearchArea.Width := MulDiv(205, Dpi, 96);
  SearchArea.Height := MulDiv(27, Dpi, 96);
  SearchArea.BevelOuter := bvNone;
  SearchArea.ParentBackground := False;
  SearchArea.Color := clBtnFace;
  FTabActionsPanel := SearchArea;
  // Fester eigener Platz fuer den Split-Button, analog zu den Aktionen rechts.
  // Die Registerkarten beginnen rechts davon; kein Button liegt ueber Tab 1.
  FTabSplitButton := TOutlinedSplitButton.Create(Self);
  FTabSplitButton.Parent := FLeftPDFOverlay;
  FTabSplitButton.Align := alNone;
  // Gleiche Abmessungen wie der Button "PDF öffnen" in der Hauptsymbolleiste.
  FTabSplitButton.SetBounds(1, 1, MulDiv(32, Dpi, 96),
    MulDiv(28, Dpi, 96));
  // Orangefarbener Rahmen statt einer nicht zugänglichen TButton.Color-Eigenschaft.
  FTabSplitButton.Font.Style := [fsBold];
  FTabSplitButton.Visible := True;
  FTabSplitButton.Caption := '◫';
  FTabSplitButton.Hint := Tr('Ansicht teilen / Teilung beenden (zwei Registerkarten mit Strg+Klick auswählen)');
  if SameText(PDFLanguage, 'en') then
    FTabSplitButton.Hint := 'Split view / Close split view (select two tabs with Ctrl+Click).';
  FTabSplitButton.ShowHint := True;
  FTabSplitButton.OnClick := SplitMenuClick;
  FTabTextSearchButton := TPDFDesignButton.Create(Self);
  FTabTextSearchButton.Parent := FLeftPDFOverlay;
  FTabTextSearchButton.Align := alNone;
  FTabTextSearchButton.SetBounds(1 + MulDiv(25, Dpi, 96), 1,
    MulDiv(25, Dpi, 96), MulDiv(22, Dpi, 96));
  FTabTextSearchButton.Width := MulDiv(25, Dpi, 96);
  FTabTextSearchButton.Caption := '⌕';
  FTabTextSearchButton.Hint := 'Text im linken PDF suchen (Strg+F)';
  FTabTextSearchButton.ShowHint := True;
  FTabTextSearchButton.OnClick := LocalSearchMenuClick;
  FLeftPDFOverlay.BringToFront;
  FSplitButtonPopup := TPopupMenu.Create(Self);
  HelpItem := TMenuItem.Create(FSplitButtonPopup);
  HelpItem.Caption := 'Linke Ansicht schließen';
  HelpItem.OnClick := SplitPopupCloseLeft;
  FSplitButtonPopup.Items.Add(HelpItem);
  HelpItem := TMenuItem.Create(FSplitButtonPopup);
  HelpItem.Caption := 'Rechte Ansicht schließen';
  HelpItem.OnClick := SplitPopupCloseRight;
  FSplitButtonPopup.Items.Add(HelpItem);
  HelpItem := TMenuItem.Create(FSplitButtonPopup);
  HelpItem.Caption := '-';
  FSplitButtonPopup.Items.Add(HelpItem);
  HelpItem := TMenuItem.Create(FSplitButtonPopup);
  HelpItem.Caption := 'Tab-Positionen austauschen';
  HelpItem.OnClick := SplitPopupSwap;
  FSplitButtonPopup.Items.Add(HelpItem);
  FSplitButtonPopup.OnPopup := SplitButtonPopup;
  FTabSplitButton.PopupMenu := FSplitButtonPopup;
  FTabSplitButton.BringToFront;
  FTabNextButton := TTabChevronButton.Create(Self);
  FTabNextButton.Flat := True;
  FTabNextButton.Transparent := True;
  FTabNextButton.ParentFont := True;
  FTabNextButton.Parent := SearchArea;
  FTabNextButton.Align := alLeft;
  FTabNextButton.AlignWithMargins := True;
  FTabNextButton.Margins.SetBounds(0, 0, 0, 0);
  FTabNextButton.Width := MulDiv(25, Dpi, 96);
  FTabNextButton.Caption := '';
  TTabChevronButton(FTabNextButton).PointsRight := False;
  FTabNextButton.Font.Style := [fsBold];
  FTabNextButton.Font.Size := 13;
  FTabNextButton.Hint := '';
  FTabNextButton.ShowHint := False;
  FTabNextButton.OnClick := TabArrowClick;
  FTabPrevButton := TTabChevronButton.Create(Self);
  FTabPrevButton.Flat := True;
  FTabPrevButton.Transparent := True;
  FTabPrevButton.ParentFont := True;
  FTabPrevButton.Parent := SearchArea;
  FTabPrevButton.Align := alLeft;
  FTabPrevButton.AlignWithMargins := True;
  FTabPrevButton.Margins.SetBounds(0, 0, 0, 0);
  FTabPrevButton.Width := MulDiv(25, Dpi, 96);
  FTabPrevButton.Font.Style := [fsBold];
  FTabPrevButton.Font.Size := 13;
  FTabPrevButton.Caption := '';
  TTabChevronButton(FTabPrevButton).PointsRight := True;
  FTabPrevButton.Hint := '';
  FTabPrevButton.ShowHint := False;
  FTabPrevButton.OnClick := TabArrowClick;
  FTabSearchButton := TSpeedButton.Create(Self);
  FTabSearchButton.Flat := True;
  FTabSearchButton.Transparent := True;
  FTabSearchButton.ParentFont := True;
  FTabSearchButton.Parent := SearchArea;
  FTabSearchButton.Align := alRight;
  FTabSearchButton.Width := MulDiv(39, Dpi, 96);
  FTabSearchButton.Caption := '▤';
  FTabSearchButton.Font.Name := 'Segoe UI Symbol';
  FTabSearchButton.Font.Size := 10;
  FTabSearchButton.Hint := Tr('Geöffnete Registerkarten suchen (Strg+Umsch+A)');
  FTabSearchButton.ShowHint := True;
  FTabSearchButton.OnClick := TabSearchClick;
  FTabCountBadge := TPaintBox.Create(Self);
  FTabCountBadge.Parent := SearchArea;
  FTabCountBadge.Align := alClient;
  FTabCountBadge.Hint := Tr('Anzahl geöffneter PDF-Registerkarten');
  FTabCountBadge.ShowHint := True;
  FTabCountBadge.OnPaint := PaintTabCountBadge;
  PositionTabActions;
  FTabSearchForm := TForm.CreateNew(Self);
  FTabSearchForm.Scaled := False;
  // Suchfenster dem PDF-Anzeiger zuordnen, nicht dem FreePDF64-Hauptfenster.
  FTabSearchForm.PopupMode := pmExplicit;
  FTabSearchForm.PopupParent := Self;
  FTabSearchForm.BorderStyle := bsToolWindow;
  FTabSearchForm.Position := poDesigned;
  FTabSearchForm.Caption := Tr('PDF-Registerkartensuche');
  // Bei hoher DPI braucht die Suchliste mehr Platz für die Schrift.
  // Der Dialog wird explizit skaliert; die Fontgröße bleibt in Punkten.
  FTabSearchForm.Font.Assign(Self.Font);
  // Die Registerkartensuche braucht bei hoher DPI mehr nutzbare Flaeche.
  // Die Werte sind logische 96-DPI-Einheiten und werden genau einmal skaliert.
  FTabSearchForm.Font.Size := 9;
  // 32cv: Zielgroessen in physischen Pixeln, NICHT nochmals DPI-skalieren.
  // Die Schrift und die Kindsteuerelemente bleiben unabhaengig DPI-gerecht.
  if Dpi >= 192 then
  begin
    FTabSearchForm.ClientWidth := 720;
    FTabSearchForm.ClientHeight := 700;
  end
  else if Dpi >= 120 then
  begin
    FTabSearchForm.ClientWidth := 360;
    FTabSearchForm.ClientHeight := 360;
  end
  else
  begin
    FTabSearchForm.ClientWidth := 360;
    FTabSearchForm.ClientHeight := 360;
  end;
  // Kein automatisches Ausblenden bei Fokuswechsel: sonst oeffnet der
  // Bei Fokuswechsel ausserhalb der Suche ausblenden.
  // Klick auf die Lupe wird gesondert behandelt (Toggle).
  FTabSearchForm.OnDeactivate := TabSearchDeactivate;
  FTabSearchEdit := TEdit.Create(FTabSearchForm);
  FTabSearchEdit.Parent := FTabSearchForm;
  FTabSearchEdit.Align := alTop;
  FTabSearchEdit.ParentFont := True;
  FTabSearchEdit.AutoSize := False;
  FTabSearchEdit.Height := MulDiv(44, Dpi, 96);
  FTabSearchEdit.Font.Size := 10;
  FTabSearchEdit.TextHint := Tr('Dateiname eingeben...');
  FTabSearchEdit.OnChange := TabSearchChanged;
  FTabSearchEdit.OnKeyDown := TabSearchKeyDown;
  FTabSearchList := TTabSearchListBox.Create(FTabSearchForm);
  FTabSearchList.Parent := FTabSearchForm;
  FTabSearchList.Align := alClient;
  FTabSearchList.ParentFont := True;
  FTabSearchList.Font.Size := 10;
  FTabSearchHoverIndex := -1;
  FTabSearchList.Style := lbOwnerDrawFixed;
  FTabSearchList.OnDrawItem := TabSearchListDrawItem;
  FTabSearchList.OnMouseLeave := TabSearchListMouseLeave;
  FTabSearchList.ItemHeight := Max(MulDiv(32, Dpi, 96),
    FTabSearchList.Canvas.TextHeight('Ag') + MulDiv(8, Dpi, 96));
  FTabSearchList.OnMouseUp := TabSearchListMouseUp;
  FTabSearchList.OnMouseMove := TabSearchListMouseMove;
  FTabSearchList.OnKeyDown := TabSearchKeyDown;
  FTabSearchList.ShowHint := True;
  // 32cr: Die Registerkartensuche direkt in der aktiven Designpalette erzeugen.
  ApplyPDFDialogDesign(FTabSearchForm);
  if FDesignIndex = 1 then
  begin
    FTabSearchEdit.Color := RGB(249, 251, 254);
    FTabSearchEdit.Font.Color := RGB(35, 48, 65);
  end;
  FPendingExplorerFiles := TStringList.Create;
  FExplorerBatchTimer := TTimer.Create(Self);
  FExplorerBatchTimer.Enabled := False;
  FExplorerBatchTimer.Interval := 350;
  FExplorerBatchTimer.OnTimer := ExplorerBatchTimerTick;
  FCreatedPDFForegroundTimer := TTimer.Create(Self);
  FCreatedPDFForegroundTimer.Enabled := False;
  FCreatedPDFForegroundTimer.Interval := 450;
  FCreatedPDFForegroundTimer.OnTimer := CreatedPDFForegroundTimerTick;
  FDeferredActivePDF := nil;
  FInitialWindowOffscreen := False;
  FTabFitTimer := TTimer.Create(Self);
  FTabFitTimer.Enabled := False;
  FTabFitTimer.Interval := 75;
  FTabFitTimer.OnTimer := TabFitTimerTick;
  FActivationTimer := TTimer.Create(Self);
  FActivationTimer.Enabled := False;
  FActivationTimer.Interval := 250;
  FActivationTimer.OnTimer := ActivationTimerTick;
  LoadWindowSettings;
  OnClose := TabsFormClose;
  RefreshLanguage;
  ApplyViewerDesign;
  OnShow := TabsFormShow;
  with TIniFile.Create(TabsIniFileName) do
  try
    FRibbonPreferenceMinimized := ReadBool('Ribbon', 'MinimizedWithDocument', False);
  finally
    Free;
  end;
  FRibbonPreferenceTimer := TTimer.Create(Self);
  FRibbonPreferenceTimer.Interval := 600;
  FRibbonPreferenceTimer.OnTimer := RibbonPreferenceTimerTick;
  FRibbonPreferenceTimer.Enabled := True;
  // Alte Menüeinträge bleiben als Aktionshandler erhalten, werden aber nicht angezeigt.
  Menu := nil;
  DisableAlign;
  try
    FVCLRibbon := TFreePDFVCLRibbon.Create(Self);
    FVCLRibbon.BeginCommandUpdate;
    try
      FVCLRibbon.Parent := Self;
      FVCLRibbon.OnCommand := VCLRibbonCommand;
      FVCLRibbon.OnCollapseChanged := VCLRibbonCollapseChanged;
      // Beim Dateistart gleich die endgültige Dokumenthöhe verwenden.
      // Nur die echte Startseite beginnt immer eingeklappt.
      FVCLRibbon.Collapsed := not FStartupDocumentPending or FRibbonPreferenceMinimized;
      FLastRibbonDocumentView := FStartupDocumentPending;
      FillZoomCombos;
      FVCLRibbon.SetComboItems(172, ['1 pt', '2 pt', '3 pt', '5 pt',
        '8 pt', '12 pt']);
      FillRibbonFonts;
      FVCLRibbon.SetComboItems(175, ['8','10','12','14','16','18','20',
        '24','28','32','36','48','72']);
      FVCLRibbon.SetComboValue(115, Tr('Ganze Seite'));
      FVCLRibbon.SetMeasurementUnit(0);
      FVCLRibbon.SetComboValue(172, '5 pt');
      FVCLRibbon.SetComboValue(174, 'Arial');
      FVCLRibbon.SetComboValue(175, '12');
      FVCLRibbon.SetTabPreviewChecked(FTabPreviewEnabled);
      FLastOrangeTool := 0;
      FLastOrangeSave := False;
      FUnsavedRibbonTabs := TList.Create;
      FFinalStatusTimer := TTimer.Create(Self);
      FFinalStatusTimer.Interval := 400;
      FFinalStatusTimer.OnTimer := FinalStatusTick;
      UpdateFinalStatus;
      ApplyVCLRibbonDesign;
      UpdateWelcomeView; // synchronisiert auch die Befehlszustände
    finally
      FVCLRibbon.EndCommandUpdate;
    end;
  finally
    EnableAlign;
  end;
  // Breiten und DPI vor dem ersten sichtbaren Fensterdurchlauf vorbereiten.
  FVCLRibbon.PrepareInitialLayout;
end;

procedure TPDFTabsForm.PaintTabCountBadge(Sender: TObject);
var
  C: TCanvas;
  S: string;
  TextX, TextY: Integer;
begin
  if (FTabCountBadge = nil) or (FTabs = nil) or (FTabActionsPanel = nil) then Exit;
  C := FTabCountBadge.Canvas;
  C.Brush.Style := bsSolid;
  C.Brush.Color := FTabActionsPanel.Color;
  C.FillRect(FTabCountBadge.ClientRect);
  C.Brush.Style := bsClear;
  C.Font.Assign(FTabActionsPanel.Font);
  C.Font.Style := [fsBold];
  S := IntToStr(FTabs.PageCount);
  TextX := (FTabCountBadge.Width - C.TextWidth(S)) div 2;
  TextY := (FTabCountBadge.Height - C.TextHeight(S)) div 2;
  C.TextOut(TextX, TextY, S);
  C.Brush.Style := bsSolid;
end;

procedure TPDFTabsForm.LoadRecentPDFs;
var
  Ini: TIniFile;
  I, N: Integer;
  S: string;
begin
  FRecentPDFs.Clear;
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    N := EnsureRange(Ini.ReadInteger('RecentPDFs', 'Count', 0), 0, 15);
    for I := 1 to N do
    begin
      S := Trim(Ini.ReadString('RecentPDFs', 'File' + IntToStr(I), ''));
      if (S <> '') and (FRecentPDFs.IndexOf(S) < 0) then
        FRecentPDFs.Add(S);
    end;
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.SaveRecentPDFs;
var
  Ini: TIniFile;
  I: Integer;
begin
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    Ini.EraseSection('RecentPDFs');
    Ini.WriteInteger('RecentPDFs', 'Count', FRecentPDFs.Count);
    for I := 0 to FRecentPDFs.Count - 1 do
      Ini.WriteString('RecentPDFs', 'File' + IntToStr(I + 1), FRecentPDFs[I]);
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.RememberRecentPDF(const AFileName: string);
var
  I: Integer;
  S: string;
begin
  S := Trim(AFileName);
  if (S = '') or IsFreePDFTempAttachment(S) or
     not (IsSupportedViewerFile(S)) then Exit;
  S := ExpandFileName(S);
  for I := FRecentPDFs.Count - 1 downto 0 do
    if SameText(FRecentPDFs[I], S) then FRecentPDFs.Delete(I);
  FRecentPDFs.Insert(0, S);
  while FRecentPDFs.Count > 15 do FRecentPDFs.Delete(FRecentPDFs.Count - 1);
  if FMultiPDFLoadDepth > 0 then
    FMultiPDFRecentPending := True
  else
    SaveRecentPDFs;
  // Die unsichtbare Startseite nicht bei jedem Dokument neu aufbauen.
  FRecentListDirty := True;
end;

procedure TPDFTabsForm.CleanupRecentThumbnails(const AClearAll: Boolean);
var
  CacheDir, CacheFile: string;
  Search: TSearchRec;
  Cutoff: TDateTime;
begin
  // Ausschliesslich die vom Viewer erzeugten BMP-Vorschaubilder entfernen.
  // Andere Dateien und Unterordner im portablen Verzeichnis bleiben erhalten.
  CacheDir := ViewerDataFolder + 'Thumbnails';
  if not DirectoryExists(CacheDir) then Exit;
  Cutoff := Now - 30;
  if System.SysUtils.FindFirst(IncludeTrailingPathDelimiter(CacheDir) + '*.bmp', faAnyFile, Search) <> 0 then
    Exit;
  try
    repeat
      if (Search.Attr and faDirectory) <> 0 then Continue;
      if (not AClearAll) and
         (Search.TimeStamp >= Cutoff) then Continue;
      CacheFile := IncludeTrailingPathDelimiter(CacheDir) + Search.Name;
      try
        System.SysUtils.DeleteFile(CacheFile);
      except
        // Gesperrte oder schreibgeschuetzte Dateien nicht erzwingen.
      end;
    until System.SysUtils.FindNext(Search) <> 0;
  finally
    System.SysUtils.FindClose(Search);
  end;
end;

// TIFF-Vorschau ueber Windows GDI+ (wie in uPDFBrowserForm), ohne WICImage.
type
  TRecentGDIStartupInput = record
    GdiplusVersion: Cardinal;
    DebugEventCallback: Pointer;
    SuppressBackgroundThread: LongBool;
    SuppressExternalCodecs: LongBool;
  end;
function RecentGDIStartup(out Token: NativeUInt; const Input: TRecentGDIStartupInput;
  Output: Pointer): Integer; stdcall; external 'gdiplus.dll' name 'GdiplusStartup';
procedure RecentGDIShutdown(Token: NativeUInt); stdcall;
  external 'gdiplus.dll' name 'GdiplusShutdown';
function RecentGDILoadImage(Filename: PWideChar; out Image: Pointer): Integer;
  stdcall; external 'gdiplus.dll' name 'GdipLoadImageFromFile';
function RecentGDIDisposeImage(Image: Pointer): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipDisposeImage';
function RecentGDICreateHBitmap(Image: Pointer; out Bitmap: HBITMAP;
  Background: Cardinal): Integer; stdcall;
  external 'gdiplus.dll' name 'GdipCreateHBITMAPFromBitmap';

procedure TPDFTabsForm.LoadRecentThumbnail(const AFileName: string; AImage: TImage);
var
  Doc: TFreePDF64PDFiumCore;
  Bmp: TBitmap;
  CacheDir, CacheFile: string;
  Hash: UInt64;
  I: Integer;
  Key: string;
  Picture: TPicture;
  Token: NativeUInt;
  GImage: Pointer;
  HB: HBITMAP;
  Input: TRecentGDIStartupInput;
begin
  if (AImage = nil) or not FileExists(AFileName) then Exit;
  // Pfad und Änderungsdatum bilden den Cache-Schlüssel. Bei Änderungen
  // am Dokument wird eine neue Vorschau erzeugt.
  Key := LowerCase(AFileName) + ':' + IntToStr(FileAge(AFileName));
  Hash := UInt64($CBF29CE484222325);
  for I := 1 to Length(Key) do
    Hash := (Hash xor Ord(Key[I])) * UInt64($100000001B3);
  CacheDir := ViewerDataFolder + 'Thumbnails';
  CacheFile := IncludeTrailingPathDelimiter(CacheDir) + IntToHex(Hash, 16) + '.bmp';
  if FileExists(CacheFile) then
  begin
    try
      AImage.Picture.Bitmap.LoadFromFile(CacheFile);
      Exit;
    except
      // Beschädigten Cache-Eintrag neu erstellen.
    end;
  end;
  // Bildvorschauen ohne PDFium erzeugen; TIFF (auch mehrseitig) zeigt
  // die erste Seite. Derselbe BMP-Cache bleibt fuer alle Dateitypen nutzbar.
  if not SameText(ExtractFileExt(AFileName), '.pdf') then
  begin
    Bmp := TBitmap.Create;
    Picture := nil;
    Token := 0;
    GImage := nil;
    HB := 0;
    try
      Picture := TPicture.Create;
      try
        if SameText(ExtractFileExt(AFileName), '.tif') or
           SameText(ExtractFileExt(AFileName), '.tiff') then
        begin
          FillChar(Input, SizeOf(Input), 0);
          Input.GdiplusVersion := 1;
          if RecentGDIStartup(Token, Input, nil) <> 0 then
            raise Exception.Create('GDI+ initialization failed');
          if (RecentGDILoadImage(PWideChar(AFileName), GImage) <> 0) or
             (GImage = nil) then
            raise Exception.Create('TIFF image could not be loaded');
          if (RecentGDICreateHBitmap(GImage, HB, $FFFFFFFF) <> 0) or
             (HB = 0) then
            raise Exception.Create('TIFF bitmap could not be created');
          Bmp.Handle := HB;
          HB := 0;
          Picture.Assign(Bmp);
        end
        else
          Picture.LoadFromFile(AFileName);
        // Direkt in eine kleine Bitmap rendern, ohne eine zweite
        // Bitmap in Originalaufloesung anzulegen.
        Bmp.PixelFormat := pf24bit;
        Bmp.SetSize(240, 320);
        Bmp.Canvas.Brush.Color := clWhite;
        Bmp.Canvas.FillRect(Rect(0, 0, 240, 320));
        if (Picture.Width > 0) and (Picture.Height > 0) then
        begin
          if Int64(Picture.Width) * 320 > Int64(Picture.Height) * 240 then
            Bmp.Canvas.StretchDraw(Rect(0, (320 - MulDiv(Picture.Height, 240, Picture.Width)) div 2,
              240, (320 + MulDiv(Picture.Height, 240, Picture.Width)) div 2), Picture.Graphic)
          else
            Bmp.Canvas.StretchDraw(Rect((240 - MulDiv(Picture.Width, 320, Picture.Height)) div 2, 0,
              (240 + MulDiv(Picture.Width, 320, Picture.Height)) div 2, 320), Picture.Graphic);
        end;
        AImage.Picture.Bitmap.Assign(Bmp);
        try
          ForceDirectories(CacheDir);
          AImage.Picture.Bitmap.SaveToFile(CacheFile);
        except
        end;
      except
        // Nicht lesbare Bilder ohne Vorschau belassen.
      end;
    finally
      if HB <> 0 then DeleteObject(HB);
      if GImage <> nil then RecentGDIDisposeImage(GImage);
      if Token <> 0 then RecentGDIShutdown(Token);
      Picture.Free;
      Bmp.Free;
    end;
    Exit;
  end;
  Doc := nil;
  Bmp := TBitmap.Create;
  try
    try
      Doc := TFreePDF64PDFiumCore.Create;
      Doc.OpenFile(AFileName);
      if Doc.PageCount < 1 then Exit;
      Bmp.PixelFormat := pf24bit;
      Doc.RenderPage(0, Bmp, 72, 96);
      AImage.Picture.Bitmap.Assign(Bmp);
      try
        ForceDirectories(CacheDir);
        Bmp.SaveToFile(CacheFile);
      except
        // Ein schreibgeschützter USB-Stick darf die Anzeige nicht verhindern.
      end;
    except
      // Passwortgeschützte oder beschädigte PDFs ohne Vorschau anzeigen.
    end;
  finally
    Doc.Free;
    Bmp.Free;
  end;
end;

function TRecentPDFScrollBox.DoMouseWheel(Shift: TShiftState;
  WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  Outer: TWinControl;
  Step: Integer;
begin
  Outer := Parent;
  while (Outer <> nil) and not (Outer is TScrollBox) do
    Outer := Outer.Parent;
  if Outer is TScrollBox then
  begin
    Step := MulDiv(60, TScrollBox(Outer).CurrentPPI, 96);
    if WheelDelta > 0 then
      TScrollBox(Outer).VertScrollBar.Position :=
        Max(0, TScrollBox(Outer).VertScrollBar.Position - Step)
    else if WheelDelta < 0 then
      TScrollBox(Outer).VertScrollBar.Position :=
        TScrollBox(Outer).VertScrollBar.Position + Step;
    Result := True;
  end
  else
    Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
end;

function TPDFTabsForm.RecentPDFPageCount(const AFileName: string): Integer;
var
  Ini: TIniFile;
  Doc: TFreePDF64PDFiumCore;
  Key, Fingerprint: string;
  Hash: UInt64;
  I: Integer;
begin
  Result := 0;
  if not FileExists(AFileName) then Exit;
  Hash := UInt64($CBF29CE484222325);
  Key := LowerCase(AFileName);
  for I := 1 to Length(Key) do
    Hash := (Hash xor Ord(Key[I])) * UInt64($100000001B3);
  Key := IntToHex(Hash, 16);
  Fingerprint := IntToStr(FileAge(AFileName));
  Ini := TIniFile.Create(ViewerIniFileName);
  try
    if Ini.ReadString('RecentPDFPageCount', Key + '_Stamp', '') = Fingerprint then
    begin
      Result := Ini.ReadInteger('RecentPDFPageCount', Key, 0);
      if Result > 0 then Exit;
    end;
    // Keine PDFium-Dokumente waehrend des Starts fuer die Startseite
    // erzeugen. Ein nicht zwischengespeicherter Wert bleibt unbekannt.
    Result := 0;
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.RefreshRecentPDFList;
var
  I, Y, H, Dpi: Integer;
  Row: TPanel;
  Link, PathLabel, CountLabel: TLabel;
  PageTotal: Integer;
  Thumb: TImage;
  FileName: string;
begin
  if FRecentScroll = nil then Exit;
  FRecentScroll.DisableAlign;
  try
    while FRecentScroll.ControlCount > 0 do
      FRecentScroll.Controls[0].Free;
    Dpi := CurrentPPI;
    H := MulDiv(110, Dpi, 96);
    Y := 0;
    for I := 0 to FRecentPDFs.Count - 1 do
    begin
      FileName := FRecentPDFs[I];
      Row := TPanel.Create(Self);
      Row.Parent := FRecentScroll;
      Row.SetBounds(0, Y, Max(100, FRecentScroll.ClientWidth - MulDiv(20, Dpi, 96)), H);
      Row.Anchors := [akLeft, akTop, akRight];
      Row.BevelOuter := bvNone;
      Row.ParentBackground := False;
      // Alle zuletzt geöffneten PDFs erhalten dieselbe hellblaue Karte.
      Row.Color := RGB(246, 249, 253);
      Row.Tag := I;
      Row.OnContextPopup := RecentPDFContext;
      Thumb := TImage.Create(Self);
      Thumb.Parent := Row;
      Thumb.SetBounds(MulDiv(7,Dpi,96), MulDiv(4,Dpi,96),
        MulDiv(72,Dpi,96), MulDiv(100,Dpi,96));
      Thumb.Center := True;
      Thumb.Proportional := True;
      Thumb.Stretch := True;
      Thumb.Tag := I;
      Thumb.Hint := FileName;
      Thumb.ShowHint := True;
      Thumb.OnClick := RecentPDFClick;
      Thumb.OnContextPopup := RecentPDFContext;
      LoadRecentThumbnail(FileName, Thumb);
      if SameText(ExtractFileExt(FileName), '.pdf') then
        PageTotal := RecentPDFPageCount(FileName)
      else
        PageTotal := 0;
      if FileExists(FileName) then Thumb.Cursor := crHandPoint;
      Link := TLabel.Create(Self);
      Link.Parent := Row;
      Link.SetBounds(MulDiv(88,Dpi,96), MulDiv(25,Dpi,96),
        Row.Width - MulDiv(96,Dpi,96), MulDiv(22,Dpi,96));
      Link.Anchors := [akLeft, akTop, akRight];
      Link.AutoSize := False;
      Link.WordWrap := False;
      Link.EllipsisPosition := epEndEllipsis;
      Link.Font.Name := 'Segoe UI';
      Link.Font.Size := 10;
      Link.Font.Color := RGB(0, 99, 190);
      Link.Font.Style := [fsUnderline];
      Link.Caption := ExtractFileName(FileName);
      Link.Hint := FileName;
      Link.ShowHint := True;
      Link.Tag := I;
      Link.OnClick := RecentPDFClick;
      Link.OnContextPopup := RecentPDFContext;
      if FileExists(FileName) then Link.Cursor := crHandPoint
      else
      begin
        Link.Enabled := False;
        Link.Font.Color := clGrayText;
      end;
      PathLabel := TLabel.Create(Row);
      PathLabel.Name := 'RecentPathLabel';
      PathLabel.Parent := Row;
      PathLabel.SetBounds(MulDiv(88,Dpi,96), MulDiv(62,Dpi,96),
        Row.Width - MulDiv(96,Dpi,96), MulDiv(18,Dpi,96));
      PathLabel.Anchors := [akLeft, akTop, akRight];
      PathLabel.AutoSize := False;
      PathLabel.EllipsisPosition := epPathEllipsis;
      PathLabel.Font.Name := 'Segoe UI';
      PathLabel.Font.Size := 8;
      PathLabel.Font.Color := clGrayText;
      PathLabel.Caption := ExtractFilePath(FileName);
      PathLabel.Hint := FileName;
      PathLabel.ShowHint := True;
      PathLabel.Tag := I;
      PathLabel.OnContextPopup := RecentPDFContext;
      if PageTotal > 0 then
      begin
        CountLabel := TLabel.Create(Row);
        CountLabel.Name := 'RecentCountLabel';
        CountLabel.Parent := Row;
        CountLabel.SetBounds(MulDiv(88,Dpi,96), MulDiv(85,Dpi,96),
          Row.Width - MulDiv(96,Dpi,96), MulDiv(18,Dpi,96));
        CountLabel.Anchors := [akLeft, akTop, akRight];
        CountLabel.AutoSize := False;
        CountLabel.Font.Name := 'Segoe UI';
        CountLabel.Font.Size := 8;
        CountLabel.Font.Color := clGrayText;
        if SameText(PDFLanguage, 'en') then
        begin
          if PageTotal = 1 then CountLabel.Caption := '1 page'
          else CountLabel.Caption := IntToStr(PageTotal) + ' pages';
        end
        else if PageTotal = 1 then CountLabel.Caption := '1 Seite'
        else CountLabel.Caption := IntToStr(PageTotal) + ' Seiten';
        CountLabel.Tag := I;
        CountLabel.OnContextPopup := RecentPDFContext;
      end;
      Inc(Y, H + MulDiv(3,Dpi,96));
    end;
  finally
    FRecentScroll.EnableAlign;
  end;
  FRecentListDirty := False;
  FRecentClearButton.Enabled := FRecentPDFs.Count > 0;
  // Gesamthöhe für die äußere scrollbar nutzbar machen.
  if FWelcomePanel <> nil then WelcomeResize(nil);
end;

procedure TPDFTabsForm.RecentPDFClick(Sender: TObject);
var
  I: Integer;
  S: string;
  PDF: TPDFBrowserForm;
begin
  if not (Sender is TControl) then Exit;
  I := TControl(Sender).Tag;
  if (I < 0) or (I >= FRecentPDFs.Count) then Exit;
  S := FRecentPDFs[I];
  if not FileExists(S) then
  begin
    PDFModernMessageDlg(Tr('Diese Datei ist nicht mehr vorhanden:') + sLineBreak + S,
      mtInformation, [mbOK], 0);
    RefreshRecentPDFList;
    Exit;
  end;
  if ActivateExistingPDF(S) then Exit;
  PDF := TPDFBrowserForm.Create(nil);
      PDF.OnGlobalSearch := GlobalSearchClick;
  try
    PDF.PDFFileName := S;
    PDF.StandalonePDFMode := False;
    AddPDF(PDF);
    ActivatePDF(PDF);
  except
    PDF.Free;
    raise;
  end;
end;

procedure TPDFTabsForm.RecentPDFContext(Sender: TObject; MousePos: TPoint;
  var Handled: Boolean);
var
  P: TPoint;
begin
  if not (Sender is TControl) then Exit;
  FRecentPopupIndex := TControl(Sender).Tag;
  if (FRecentPopupIndex < 0) or (FRecentPopupIndex >= FRecentPDFs.Count) then Exit;
  P := TControl(Sender).ClientToScreen(MousePos);
  if SameText(PDFLanguage, 'en') then
    FRecentPopup.Items[FRecentPopup.Items.Count - 1].Caption := 'Send by email...'
  else FRecentPopup.Items[FRecentPopup.Items.Count - 1].Caption := 'Per E-Mail senden...';
  FRecentPopup.Popup(P.X, P.Y);
  Handled := True;
end;

procedure TPDFTabsForm.RecentPDFRemove(Sender: TObject);
begin
  if (FRecentPopupIndex < 0) or (FRecentPopupIndex >= FRecentPDFs.Count) then Exit;
  FRecentPDFs.Delete(FRecentPopupIndex);
  SaveRecentPDFs;
  RefreshRecentPDFList;
end;

procedure TPDFTabsForm.RecentPDFShowFolder(Sender: TObject);
var
  S: string;
begin
  if (FRecentPopupIndex < 0) or (FRecentPopupIndex >= FRecentPDFs.Count) then Exit;
  S := FRecentPDFs[FRecentPopupIndex];
  if DirectoryExists(ExtractFilePath(S)) then
    ShellExecute(Handle, 'open', 'explorer.exe',
      PChar('/select,"' + S + '"'), nil, SW_SHOWNORMAL)
  else
    PDFModernMessageDlg(Tr('Der Ordner ist nicht mehr vorhanden:') + sLineBreak +
      ExtractFilePath(S), mtInformation, [mbOK], 0);
end;

procedure TPDFTabsForm.RecentPDFClear(Sender: TObject);
begin
  if FRecentPDFs.Count = 0 then Exit;
  if PDFModernMessageDlg(Tr('Möchten Sie den Verlauf der zuletzt geöffneten Dateien löschen?'),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  FRecentPDFs.Clear;
  SaveRecentPDFs;
  CleanupRecentThumbnails(True);
  RefreshRecentPDFList;
end;

procedure TPDFTabsForm.WelcomeResize(Sender: TObject);
var
  C, Y, LogoSize, Gap, Available, ListTop, Dpi: Integer;
  ButtonWidth, TextWidth: Integer;
  MeasureBitmap: TBitmap;
  ColCount, CardWidth, CardHeight, CardGap, ListWidth, I, J: Integer;
  Card: TPanel;
  Child: TControl;
begin
  if (FWelcomePanel = nil) or not FWelcomePanel.Visible or
     FPreparingDocumentView then Exit;
  Dpi := CurrentPPI;
  C := FWelcomePanel.ClientWidth div 2;
  Gap := MulDiv(6, Dpi, 96);
  LogoSize := MulDiv(88, Dpi, 96);
  LogoSize := Min(LogoSize, Max(0, FWelcomePanel.ClientWidth - MulDiv(40,Dpi,96)));
  if not FWelcomeImage.Visible then LogoSize := 0;
  Y := MulDiv(8, Dpi, 96);
  FWelcomeImage.SetBounds(C - LogoSize div 2, Y, LogoSize, LogoSize);
  FWelcomeTitle.Left := C - FWelcomeTitle.Width div 2;
  FWelcomeTitle.Top := Y + LogoSize + Gap;
  FWelcomeHint.Left := C - FWelcomeHint.Width div 2;
  FWelcomeHint.Top := FWelcomeTitle.Top + FWelcomeTitle.Height + Gap;
  // Bei 4K/DPI-Skalierung muessen die nativen Button-Breiten zum
  // tatsaechlich gerenderten Text passen (nicht nur 260 Designpixel).
  // TPanel besitzt keine Canvas-Eigenschaft. Mit einem kleinen
  // Speicherbitmap messen wir die tatsaechlichen Textbreiten.
  MeasureBitmap := TBitmap.Create;
  try
    MeasureBitmap.SetSize(1, 1);
    MeasureBitmap.Canvas.Font.Assign(FWelcomeWorkspaceButton.Font);
    TextWidth := MeasureBitmap.Canvas.TextWidth(FWelcomeWorkspaceButton.Caption);
    ButtonWidth := Max(MulDiv(260, Dpi, 96),
      TextWidth + MulDiv(44, Dpi, 96));
    MeasureBitmap.Canvas.Font.Assign(FWelcomeOpenButton.Font);
    ButtonWidth := Max(ButtonWidth,
      MeasureBitmap.Canvas.TextWidth(FWelcomeOpenButton.Caption) + MulDiv(44, Dpi, 96));
  finally
    MeasureBitmap.Free;
  end;
  ButtonWidth := Min(ButtonWidth, Max(MulDiv(140, Dpi, 96),
    FWelcomePanel.ClientWidth - MulDiv(24, Dpi, 96)));
  FWelcomeOpenButton.Width := ButtonWidth;
  FWelcomeWorkspaceButton.Width := ButtonWidth;
  FWelcomeOpenButton.Height := MulDiv(36, Dpi, 96);
  FWelcomeWorkspaceButton.Height := MulDiv(36, Dpi, 96);
  FWelcomeOpenButton.Left := C - FWelcomeOpenButton.Width div 2;
  FWelcomeOpenButton.Top := FWelcomeHint.Top + FWelcomeHint.Height + Gap;
  FWelcomeWorkspaceButton.Left := C - FWelcomeWorkspaceButton.Width div 2;
  FWelcomeWorkspaceButton.Top := FWelcomeOpenButton.Top + FWelcomeOpenButton.Height + Gap;
  // Etwas mehr Abstand zwischen den Oeffnen-Schaltflaechen und dem Verlauf.
  ListTop := FWelcomeWorkspaceButton.Top + FWelcomeWorkspaceButton.Height + MulDiv(28,Dpi,96);
  // Breite Startseite: drei Spalten, mittlere: zwei, schmale: eine.
  ListWidth := Max(0, FWelcomePanel.ClientWidth - MulDiv(40,Dpi,96));
  CardGap := MulDiv(6,Dpi,96);
  CardHeight := MulDiv(110,Dpi,96);
  ColCount := 1;
  if ListWidth >= MulDiv(1050,Dpi,96) then ColCount := 3
  else if ListWidth >= MulDiv(650,Dpi,96) then ColCount := 2;
  CardWidth := Max(100, (ListWidth - (ColCount - 1) * CardGap) div ColCount);
  Available := ((FRecentPDFs.Count + ColCount - 1) div ColCount) *
    (CardHeight + CardGap) + MulDiv(6,Dpi,96);
  FRecentTitle.SetBounds(MulDiv(20,Dpi,96), ListTop,
    Max(0, FWelcomePanel.ClientWidth - MulDiv(190,Dpi,96)), MulDiv(23,Dpi,96));
  FRecentClearButton.SetBounds(Max(0, FWelcomePanel.ClientWidth - MulDiv(155,Dpi,96)),
    ListTop, MulDiv(135,Dpi,96), MulDiv(25,Dpi,96));
  FRecentScroll.SetBounds(MulDiv(20,Dpi,96), ListTop + MulDiv(29,Dpi,96),
    Max(0,FWelcomePanel.ClientWidth - MulDiv(40,Dpi,96)),
    Max(0,Available));
  // Vorhandene Karten beim Vergrößern/Verkleinern neu anordnen.
  // Kein Neuladen der PDF-Thumbnails bei jedem Resize.
  for I := 0 to FRecentScroll.ControlCount - 1 do
    if FRecentScroll.Controls[I] is TPanel then
    begin
      Card := TPanel(FRecentScroll.Controls[I]);
      Card.Anchors := [akLeft, akTop];
      Card.SetBounds((I mod ColCount) * (CardWidth + CardGap),
        (I div ColCount) * (CardHeight + CardGap), CardWidth, CardHeight);
      for J := 0 to Card.ControlCount - 1 do
      begin
        Child := Card.Controls[J];
        if Child is TLabel then
        begin
          Child.Anchors := [akLeft, akTop];
          // Pfad und Seitenanzahl verwenden dieselbe Schriftgröße, benötigen aber
          // getrennte Zeilen. Positionen nicht aus Font.Size ableiten.
          if Child.Name = 'RecentCountLabel' then
            Child.SetBounds(MulDiv(92,Dpi,96), MulDiv(85,Dpi,96),
              Max(MulDiv(30,Dpi,96), CardWidth - MulDiv(100,Dpi,96)),
              MulDiv(18,Dpi,96))
          else if Child.Name = 'RecentPathLabel' then
            Child.SetBounds(MulDiv(92,Dpi,96), MulDiv(62,Dpi,96),
              Max(MulDiv(30,Dpi,96), CardWidth - MulDiv(100,Dpi,96)),
              MulDiv(18,Dpi,96))
          else
            Child.SetBounds(MulDiv(92,Dpi,96), MulDiv(25,Dpi,96),
              Max(MulDiv(30,Dpi,96), CardWidth - MulDiv(100,Dpi,96)),
              MulDiv(22,Dpi,96));
        end;
      end;
    end;
  FWelcomePanel.VertScrollBar.Range := ListTop + MulDiv(29,Dpi,96) + Available + MulDiv(16,Dpi,96);
end;

procedure TPDFTabsForm.ApplyVCLRibbonDesign;
begin
  if FVCLRibbon <> nil then
  begin
    case FDesignIndex of
      1: FVCLRibbon.ApplyPalette(RGB(225,232,241), RGB(35,48,65), RGB(93,151,217));
      3: FVCLRibbon.ApplyPalette(RGB(192,192,192), RGB(30,30,30), RGB(115,155,198));
      6: FVCLRibbon.ApplyPalette(RGB(216,221,225), RGB(49,57,65), RGB(155,169,181));
      5: FVCLRibbon.ApplyPalette(RGB(190,214,237), RGB(24,55,88), RGB(61,125,198));
    else
      FVCLRibbon.ApplyPalette(RGB(238,240,244), RGB(38,43,52), RGB(119,162,212));
    end;
  end;
end;

procedure TPDFTabsForm.SaveRibbonPreference;
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(TabsIniFileName);
  try
    Ini.WriteBool('Ribbon', 'MinimizedWithDocument', FRibbonPreferenceMinimized);
  finally
    Ini.Free;
  end;
end;

procedure TPDFTabsForm.RibbonPreferenceTimerTick(Sender: TObject);
var
  CurrentMinimized: Boolean;
begin
  if FVCLRibbon = nil then Exit;
  SyncVCLRibbonCommands;
  if (FTabs = nil) or (FTabs.PageCount = 0) or FFullScreen then Exit;
  CurrentMinimized := FVCLRibbon.Collapsed;
  if CurrentMinimized <> FRibbonPreferenceMinimized then
  begin
    FRibbonPreferenceMinimized := CurrentMinimized;
    SaveRibbonPreference;
  end;
end;

procedure TPDFTabsForm.ComposeEmail(Files: TStrings);
type
  TMailFile = record
    Reserved, Flags, Position: Cardinal;
    PathName, FileName, FileType: Pointer;
  end;
  TMailMessage = record
    Reserved: Cardinal;
    Subject, NoteText, MessageType, DateReceived, ConversationID: Pointer;
    Flags: Cardinal;
    Originator: Pointer;
    RecipCount: Cardinal;
    Recips: Pointer;
    FileCount: Cardinal;
    FileDescs: Pointer;
  end;
  TSendMail = function(Session, UIParam: NativeUInt; var Msg: TMailMessage;
    Flags, Reserved: Cardinal): Cardinal; stdcall;
var
  Lib: HMODULE;
  SendMail: TSendMail;
  Msg: TMailMessage;
  Attachments: array of TMailFile;
  Paths: array of string;
  AnsiPaths: array of AnsiString;
  I, J: Integer;
  B: TPDFBrowserForm;
  Status: Cardinal;
  UnicodeMail: Boolean;
  function L(const DE, EN: string): string;
  begin
    if SameText(PDFLanguage, 'en') then Result := EN else Result := DE;
  end;
begin
  if (Files.Count = 0) or (FSplitHost <> nil) then Exit;
  for I := 0 to Files.Count - 1 do
  begin
    if not IsSupportedViewerFile(Files[I]) or not FileExists(Files[I]) then
    begin
      PDFModernMessageDlg(L('Datei fehlt oder wird nicht unterstützt:', 'File missing or unsupported:') + sLineBreak + Files[I], mtWarning, [mbOK], 0);
      Exit;
    end;
    for J := 0 to FTabs.PageCount - 1 do
    begin
      B := PDFInTab(FTabs.Pages[J]);
      if (B <> nil) and SameText(ExpandFileName(B.PDFFileName), ExpandFileName(Files[I])) and
        (B.HasUnsavedPDFChanges or B.HasUnsavedImageChanges) then
      begin
        PDFModernMessageDlg(L('Bitte speichern Sie zuerst die Änderungen oder wählen Sie die gespeicherte Kopie aus:',
          'Please save your changes first or select the saved copy:') + sLineBreak + Files[I], mtWarning, [mbOK], 0);
        Exit;
      end;
    end;
  end;
  Lib := LoadLibrary(PChar(IncludeTrailingPathDelimiter(GetEnvironmentVariable('SystemRoot')) + 'System32\mapi32.dll'));
  if Lib = 0 then
  begin
    PDFModernMessageDlg(L('Kein kompatibles E-Mail-Programm verfügbar.', 'No compatible email application available.'), mtWarning, [mbOK], 0);
    Exit;
  end;
  try
    SendMail := TSendMail(GetProcAddress(Lib, 'MAPISendMailW'));
    UnicodeMail := Assigned(SendMail);
    if not UnicodeMail then SendMail := TSendMail(GetProcAddress(Lib, 'MAPISendMail'));
    if not Assigned(SendMail) then
    begin
      PDFModernMessageDlg(L('Simple MAPI ist nicht verfügbar.', 'Simple MAPI is unavailable.'), mtWarning, [mbOK], 0);
      Exit;
    end;
    SetLength(Paths, Files.Count);
    SetLength(AnsiPaths, Files.Count);
    SetLength(Attachments, Files.Count);
    for I := 0 to Files.Count - 1 do
    begin
      Paths[I] := ExpandFileName(Files[I]);
      Attachments[I].Position := Cardinal($FFFFFFFF);
      if UnicodeMail then Attachments[I].PathName := PWideChar(Paths[I])
      else
      begin
        AnsiPaths[I] := AnsiString(Paths[I]);
        if string(AnsiPaths[I]) <> Paths[I] then
        begin
          PDFModernMessageDlg(L('Das E-Mail-Programm unterstützt diesen Unicode-Dateipfad nicht.',
            'The email application does not support this Unicode file path.'), mtWarning, [mbOK], 0);
          Exit;
        end;
        Attachments[I].PathName := PAnsiChar(AnsiPaths[I]);
      end;
    end;
    FillChar(Msg, SizeOf(Msg), 0);
    Msg.FileCount := Files.Count;
    Msg.FileDescs := @Attachments[0];
    // MAPI_LOGON_UI oder MAPI_DIALOG: Nie ohne Nachrichtendialog versenden.
    Status := SendMail(0, NativeUInt(Handle), Msg, $00000009, 0);
    if (Status <> 0) and (Status <> 1) then
      PDFModernMessageDlg(L('E-Mail konnte nicht geöffnet werden. Prüfen Sie Ihr Simple-MAPI-kompatibles E-Mail-Programm. Fehlercode: ',
        'Could not open email. Check your Simple MAPI-compatible email application. Error code: ') + IntToStr(Status), mtWarning, [mbOK], 0);
  finally
    FreeLibrary(Lib);
  end;
end;

procedure TPDFTabsForm.SendFilesByEmail(Sender: TObject);
var
  D: TOpenDialog;
  B: TPDFBrowserForm;
begin
  if FSplitHost <> nil then Exit;
  D := TOpenDialog.Create(Self);
  try
    if SameText(PDFLanguage, 'en') then
    begin
      D.Title := 'Select email attachments';
      D.Filter := 'PDF and image files|*.pdf;*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff';
    end
    else
    begin
      D.Title := 'E-Mail-Anhänge auswählen';
      D.Filter := 'PDFs und Bilder|*.pdf;*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff';
    end;
    D.Options := D.Options + [ofAllowMultiSelect, ofFileMustExist, ofPathMustExist, ofNoChangeDir];
    if (FTabs <> nil) and (FTabs.ActivePage <> nil) then
    begin
      B := PDFInTab(FTabs.ActivePage);
      if B <> nil then
      begin
        D.InitialDir := ExtractFileDir(B.PDFFileName);
        D.FileName := ExtractFileName(B.PDFFileName);
      end;
    end;
    if D.Execute then ComposeEmail(D.Files);
  finally
    D.Free;
  end;
end;

procedure TPDFTabsForm.SendRecentByEmail(Sender: TObject);
var
  Files: TStringList;
begin
  if (FRecentPopupIndex < 0) or (FRecentPopupIndex >= FRecentPDFs.Count) then Exit;
  Files := TStringList.Create;
  try
    Files.Add(FRecentPDFs[FRecentPopupIndex]);
    ComposeEmail(Files);
  finally
    Files.Free;
  end;
end;

procedure TPDFTabsForm.DispatchRibbonCommand(CommandId: Integer);
var
  ActiveBrowser: TPDFBrowserForm;
begin
  ActiveBrowser := nil;
  if (FTabs <> nil) and (FTabs.ActivePage <> nil) then
    ActiveBrowser := PDFInTab(FTabs.ActivePage);
  if FSplitHost <> nil then
  begin
    if FSplitActiveRight then
      ActiveBrowser := PDFInTab(FSplitRightTab)
    else
      ActiveBrowser := PDFInTab(FSplitLeftTab);
  end;
  // Geteilte Ansicht: Ribbon-Befehle sind auf Vergleich und Navigation
  // beschraenkt. Auch direkte Command-Aufrufe duerfen dies nicht umgehen.
  if (FSplitHost <> nil) and not (CommandId in
     [103, 166, 165, 116, 117, 119, 120, 210, 211]) then
    Exit;
  case CommandId of
    230: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.FocusAdjacentFormWidget(-1);
    231: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.FocusAdjacentFormWidget(1);
    232: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.ShowRequiredFieldsReport;
    237: SendFilesByEmail(Self);
    103: OpenPDFClick(Self);
    166: OpenPDFClick(Self);
    163: if ActiveBrowser <> nil then ReloadActivePDFClick(Self);
    164: if RunningAlongsideFreePDF64 then OpenMainProgramClick(Self);
    165: ExitFromTray(Self);
    167: HomeMenuClick(Self);
    104: if ActiveBrowser <> nil then
         begin
           if ActiveBrowser.IsBasicImage then
             ActiveBrowser.ExecuteRibbonImageCommand(208)
           else if ActiveBrowser.SaveUnsavedPDFChanges then
           begin
             if (FTabs <> nil) and (FTabs.ActivePage <> nil) and
                (FUnsavedRibbonTabs <> nil) then
               FUnsavedRibbonTabs.Remove(FTabs.ActivePage);
             UpdateFinalStatus;
           end;
         end;
    220: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.SavePDFAs;
    105: if ActiveBrowser <> nil then
         begin
           if ActiveBrowser.IsBasicImage then
             ActiveBrowser.ExecuteRibbonImageCommand(209)
           else
             ActiveBrowser.ExecuteRibbonPDFCommand(105);
         end;
    107: OpenWorkspaceClick(Self);
    108: ManageWorkspacesClick(Self);
    196: SaveWorkspaceClick(Self);
    -191, 191: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
                 ActiveBrowser.ExecuteRibbonPDFCommand(191);
    -192, 192: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
                 ActiveBrowser.ExecuteRibbonPDFCommand(192);
    210: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.RibbonShowPage(ActiveBrowser.WorkspacePage - 1);
    211: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.RibbonShowPage(ActiveBrowser.WorkspacePage + 1);
    201..209, 218, 219: if (ActiveBrowser <> nil) and ActiveBrowser.IsBasicImage then
                ActiveBrowser.ExecuteRibbonImageCommand(CommandId);
    110: LocalSearchMenuClick(Self);
    111: GlobalSearchClick(Self);
    114: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.TogglePageThumbnails;
    127: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.ShowCommentOverview;
    252..254, 245..247, 115, 123, 124, 126, 129, 130, 133, 134, 135, 137, 138,
    143, 145, 146, 168..184, 190, 193, 194, 214..217, 229, 233..236, 238, 239:
      if ActiveBrowser <> nil then
      begin
        ActiveBrowser.ExecuteRibbonPDFCommand(CommandId);
        if (FVCLRibbon <> nil) then
        begin
          if CommandId = 146 then
            FVCLRibbon.SetCommandSelected(146, ActiveBrowser.RibbonActiveToolCommand = 146);
          if CommandId in [181, 182, 183] then
            FVCLRibbon.SetMeasurementUnit(ActiveBrowser.WorkspaceMeasureUnit);
        end;
        if CommandId in [129, 130, 229, 233..236, 238, 239] then
          SyncVCLRibbonCommands;
      end;
    142: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage and
            (ActiveBrowser.FAttachmentsButton <> nil) then
           ActiveBrowser.FAttachmentsButton.Click;
    116: if ActiveBrowser <> nil then ActiveBrowser.ZoomPDF(True);
    117: if ActiveBrowser <> nil then ActiveBrowser.ZoomPDF(False);
    119: if FSplitViewMenuItem <> nil then FSplitViewMenuItem.Click;
    120: if FVisualCompareMenuItem <> nil then FVisualCompareMenuItem.Click;
    141: if (ActiveBrowser <> nil) and not ActiveBrowser.IsBasicImage then
           ActiveBrowser.ShowDocumentProperties;
    149: ShowViewerHelp(Self);
    150: ShowModernInfo(True);
    223: UpdateManualClick(Self);
    225: if not RunningAlongsideFreePDF64 then ToggleWindowsStart(Self);
    226: if not RunningAlongsideFreePDF64 then ToggleStartMinimized(Self);
    227: ToggleTrayMode(Self);
    240..242: SetSessionMode(CommandId - 240);
    228: if not RunningAlongsideFreePDF64 then PDFVerknuepfungClick(Self);
    224: if (FMergePDFMenuItem <> nil) and FMergePDFMenuItem.Enabled then
           MergePDFClick(Self);
    222: begin
           UpdateAutoClick(Self);
           if FVCLRibbon <> nil then
             FVCLRibbon.SetUpdateAutoChecked(FUpdateAutoMenuItem.Checked);
         end;
    // Vorhandene Ereignisroutinen erhalten INI-Speicherung, Designregeln und Neustartabfrage.
    153: if FDesignItems[0] <> nil then DesignClick(FDesignItems[0]);
    154: if FDesignItems[1] <> nil then DesignClick(FDesignItems[1]);
    155: if FDesignItems[3] <> nil then DesignClick(FDesignItems[3]);
    156: if FDesignItems[5] <> nil then DesignClick(FDesignItems[5]);
    157: if FDesignItems[6] <> nil then DesignClick(FDesignItems[6]);
    159: if FGermanMenuItem <> nil then ChangeLanguageClick(FGermanMenuItem);
    160: if FEnglishMenuItem <> nil then ChangeLanguageClick(FEnglishMenuItem);
  end;
end;

procedure TPDFTabsForm.VCLRibbonCollapseChanged(Sender: TObject);
begin
  if (FVCLRibbon = nil) or FRestoringLastSession or FPreparingDocumentView then Exit;
  // Die automatisch eingeklappte Startseite darf die gespeicherte
  // Ribbon-Einstellung fuer geoeffnete Dokumente nicht ueberschreiben.
  if (FTabs = nil) or (FTabs.PageCount = 0) then Exit;
  FRibbonPreferenceMinimized := FVCLRibbon.Collapsed;
  SaveRibbonPreference;
end;

procedure TPDFTabsForm.VCLRibbonCommand(Sender: TObject; CommandId: Integer;
  const Value: string);
var
  Browser: TPDFBrowserForm;
  Index: Integer;
begin
  if CommandId = 244 then
  begin
    if SameText(Value, 'Automatisch') then FDefaultLayout := 0
    else if SameText(Value, 'Einzelansicht') then FDefaultLayout := 1
    else if SameText(Value, 'Doppelansicht') then FDefaultLayout := 2
    else if SameText(Value, 'Seitenweise') then FDefaultLayout := 3
    else if SameText(Value, 'Durchgehend') then FDefaultLayout := 4
    else Exit;
    with TIniFile.Create(ViewerIniFileName) do
    try WriteInteger('Viewer', 'DefaultLayout', FDefaultLayout); finally Free; end;
    Exit;
  end;
  if CommandId = 243 then
  begin
    if SameText(Value, 'Seitenbreite') or SameText(Value, Tr('Seitenbreite')) then FDefaultZoom := -1
    else if SameText(Value, 'Ganze Seite') or SameText(Value, Tr('Ganze Seite')) then FDefaultZoom := 0
    else if SameText(Value, 'Seitenhöhe') then FDefaultZoom := -3
    else if SameText(Value, 'Letzte Vergrößerung') then FDefaultZoom := -4
    else if TryStrToInt(Trim(StringReplace(Value, '%', '', [rfReplaceAll])), Index) then FDefaultZoom := Index
    else Exit;
    with TIniFile.Create(ViewerIniFileName) do
    try WriteInteger('Viewer', 'DefaultZoom', FDefaultZoom); finally Free; end;
    Exit;
  end;
  Browser := nil;
  if (FTabs <> nil) and (FTabs.ActivePage <> nil) then
    Browser := PDFInTab(FTabs.ActivePage);
  if FSplitHost <> nil then
  begin
    if FSplitActiveRight then Browser := PDFInTab(FSplitRightTab)
    else Browser := PDFInTab(FSplitLeftTab);
    if not (CommandId in [115, 212, 213, 221]) then
    begin
      DispatchRibbonCommand(CommandId);
      if (CommandId in [181, 182, 183]) and (FVCLRibbon <> nil) then
        FVCLRibbon.SetMeasurementUnit(CommandId - 181);
      Exit;
    end;
  end;
  if CommandId = 213 then
  begin
    if (Browser <> nil) and not Browser.IsBasicImage then
    begin
      FVCLRibbon.SetPageStatus(Browser.WorkspacePage, Browser.GlobalPageCount);
      FVCLRibbon.SetZoomPercent(Browser.CurrentPDFZoomPercent, True, Browser.CurrentPDFZoomMode);
      FVCLRibbon.SetCommandEnabled(210, Browser.WorkspacePage > 1);
      FVCLRibbon.SetCommandEnabled(211,
        Browser.WorkspacePage < Browser.GlobalPageCount);
    end
    else
    begin
      FVCLRibbon.SetPageStatus(0, 0);
      FVCLRibbon.SetZoomPercent(0, False);
      FVCLRibbon.SetCommandEnabled(210, False);
      FVCLRibbon.SetCommandEnabled(211, False);
    end;
    Exit;
  end;
  if CommandId = 221 then
  begin
    if (Browser <> nil) and not Browser.IsBasicImage and
       TryStrToInt(Value, Index) then
      Browser.SetPDFZoomPercent(Index);
    if (Browser <> nil) and not Browser.IsBasicImage then
      FVCLRibbon.SetZoomPercent(Browser.CurrentPDFZoomPercent, True, Browser.CurrentPDFZoomMode);
    Exit;
  end;
  if CommandId = 212 then
  begin
    if (Browser <> nil) and not Browser.IsBasicImage and
       TryStrToInt(Value, Index) then
      Browser.RibbonShowPage(Index);
    if (Browser <> nil) and not Browser.IsBasicImage then
      FVCLRibbon.SetPageStatus(Browser.WorkspacePage, Browser.GlobalPageCount);
      FVCLRibbon.SetZoomPercent(Browser.CurrentPDFZoomPercent, True, Browser.CurrentPDFZoomMode);
    Exit;
  end;
  if CommandId in [115, 172, 174, 175] then
  begin
    if (Browser = nil) or Browser.IsBasicImage then Exit;
    Index := -1;
    // Die PDFium-Routine verarbeitet den ausgewählten Text und den Listenindex.
    case CommandId of
      115: if SameText(Value, Tr('Seitenbreite')) or SameText(Value, 'Seitenbreite') then Index := 0
           else if SameText(Value, Tr('Ganze Seite')) or SameText(Value, 'Ganze Seite') then Index := 1
           else if SameText(Value, Tr('Originalgröße (100 %)')) or SameText(Value, 'Originalgröße (100 %)') then Index := 2
           else if SameText(Value, Tr('Benutzerdefiniert')) or SameText(Value, 'Benutzerdefiniert') then Index := 3
           else if SameText(Value, 'Seitenhöhe') then Index := 4
           else if TryStrToInt(Trim(StringReplace(Value, '%', '', [rfReplaceAll])), Index) then
           begin Browser.SetPDFZoomPercent(Index); Exit; end;
      172: if SameText(Value, '1 pt') then Index := 0
           else if SameText(Value, '2 pt') then Index := 1
           else if SameText(Value, '3 pt') then Index := 2
           else if SameText(Value, '5 pt') then Index := 3
           else if SameText(Value, '8 pt') then Index := 4
           else if SameText(Value, '12 pt') then Index := 5;
      174: Index := Screen.Fonts.IndexOf(Value);
      175: Index := -1;
    end;
    Browser.SetRibbonSelection(CommandId, Index, Value);
    Exit;
  end;
  // PDF-spezifische Befehle für Bildregisterkarten sperren.
  if (Browser <> nil) and Browser.IsBasicImage and
     (((CommandId = -192) or (CommandId = -191)) or
      (CommandId in [110,111,114,123,124,126,127,133,134,135,
       137,138,141,142,143,145,146,163,168..184,190..194,214..217,252..254])) then Exit;
  if ((Browser = nil) or Browser.IsBasicImage) and
     (((CommandId = -192) or (CommandId = -191)) or
      (CommandId in [115,123,124,126,127,133,134,135,
       137,138,141,142,143,145,146,163,168..184,190..194,214..217,252..254])) then Exit;
  if CommandId = 197 then
  begin
    if FSplitHost <> nil then Exit;
    TabPreviewMenuClick(Self);
    FVCLRibbon.SetTabPreviewChecked(FTabPreviewEnabled);
    Exit;
  end;
  DispatchRibbonCommand(CommandId);
  // Werkzeugauswahl sofort nach dem Klick darstellen, ohne auf den
  // naechsten Status-/Timerdurchlauf zu warten.
  if (FVCLRibbon <> nil) and (Browser <> nil) and not Browser.IsBasicImage then
  begin
    if CommandId = 146 then
      FVCLRibbon.SetCommandSelected(146, Browser.RibbonActiveToolCommand = 146);
    if CommandId in [181, 182, 183] then
      FVCLRibbon.SetMeasurementUnit(Browser.WorkspaceMeasureUnit);
  end;
  SyncVCLRibbonCommands;
end;

procedure TPDFTabsForm.FillRibbonFonts;
var
  Fonts: TStringList;
  Names: TArray<string>;
  I: Integer;
begin
  if FVCLRibbon = nil then Exit;
  Fonts := TStringList.Create;
  try
    Fonts.Assign(Screen.Fonts);
    Fonts.Sort;
    SetLength(Names, Fonts.Count);
    for I := 0 to Fonts.Count - 1 do Names[I] := Fonts[I];
    FVCLRibbon.SetComboItems(174, Names);
  finally
    Fonts.Free;
  end;
end;

procedure TPDFTabsForm.FinalStatusTick(Sender: TObject);
var
  I, J: Integer;
  Found: Boolean;
begin
  if (FUnsavedRibbonTabs <> nil) and (FTabs <> nil) then
    for I := FUnsavedRibbonTabs.Count - 1 downto 0 do
    begin
      Found := False;
      for J := 0 to FTabs.PageCount - 1 do
        if FUnsavedRibbonTabs[I] = FTabs.Pages[J] then
        begin
          Found := True;
          Break;
        end;
      if not Found then FUnsavedRibbonTabs.Delete(I);
    end;
  UpdateFinalStatus;
end;

procedure TPDFTabsForm.UpdateFinalStatus;
var
  Browser: TPDFBrowserForm;
  Dirty: Boolean;
  ToolId: Integer;
begin
  if FVCLRibbon = nil then Exit;
  if FUpdateAutoMenuItem <> nil then
    FVCLRibbon.SetUpdateAutoChecked(FUpdateAutoMenuItem.Checked);
  Browser := nil;
  if (FTabs <> nil) and (FTabs.ActivePage <> nil) then
    Browser := PDFInTab(FTabs.ActivePage);
  Dirty := False;
  ToolId := 0;
  if (Browser <> nil) and not Browser.IsBasicImage then
  begin
    Dirty := Browser.HasUnsavedPDFChanges;
    ToolId := Browser.RibbonActiveToolCommand;
  end;
  // Ungespeicherten Zustand unabhängig von Ribbon- und Registerkartensichtbarkeit merken.
  // Ein vorübergehendes False beim Reaktivieren einer asynchron geladenen PDF
  // darf die Warnung nicht löschen. Erst erfolgreiches Speichern leert den Cache.
  if (FTabs <> nil) and (FTabs.ActivePage <> nil) and (Browser <> nil) and
     not Browser.IsBasicImage then
  begin
    if Dirty and (FUnsavedRibbonTabs.IndexOf(FTabs.ActivePage) < 0) then
      FUnsavedRibbonTabs.Add(FTabs.ActivePage);
    Dirty := Dirty or (FUnsavedRibbonTabs.IndexOf(FTabs.ActivePage) >= 0);
  end;
  FVCLRibbon.SetCommandEnabled(176, (Browser <> nil) and
    not Browser.IsBasicImage and (FSplitHost = nil) and (ToolId <> 135));
  FVCLRibbon.SetCommandOrange(146, False);
  FVCLRibbon.SetCommandSelected(146, ToolId = 146);
  FVCLRibbon.SetCommandOrange(229, ToolId = 229);
  FVCLRibbon.SetCommandOrange(104, Dirty);
  FVCLRibbon.SetCommandOrange(220, Dirty);
  FLastOrangeSave := Dirty;
  if (FLastOrangeTool <> 0) and (FLastOrangeTool <> ToolId) then
    FVCLRibbon.SetCommandOrange(FLastOrangeTool, False);
  if (ToolId <> 0) and (ToolId <> 146) then
    FVCLRibbon.SetCommandOrange(ToolId, True);
  FLastOrangeTool := ToolId;
  for var DrawId := 168 to 171 do
    FVCLRibbon.SetCommandSelected(DrawId, ToolId = DrawId);
  FVCLRibbon.SetCommandSelected(184, ToolId = 184);

end;

procedure TPDFTabsForm.SyncVCLRibbonCommands;
var
  Browser: TPDFBrowserForm;
  HasPDF, HasDocument: Boolean;
  I: Integer;
const
  PDFCommands: array[0..35] of Integer =
    (110,111,114,115,123,124,126,127,133,134,135,137,138,141,
     142,143,145,146,163,168,169,170,171,172,173,174,175,
     176,177,178,179,180,181,182,183,184);
begin
  if (FMultiPDFLoadDepth > 0) or (FVCLRibbon = nil) then Exit;
  FVCLRibbon.BeginCommandUpdate;
  try
    Browser := nil;
    if (FTabs <> nil) and (FTabs.ActivePage <> nil) then
      Browser := PDFInTab(FTabs.ActivePage);
    if FSplitHost <> nil then
    begin
      if FSplitActiveRight then Browser := PDFInTab(FSplitRightTab)
      else Browser := PDFInTab(FSplitLeftTab);
    end;
    HasDocument := Browser <> nil;
    HasPDF := HasDocument and not Browser.IsBasicImage;
    FVCLRibbon.SetDocumentTools(HasDocument and not HasPDF, HasPDF);
    FVCLRibbon.SetCommandEnabled(245, HasPDF);
    for I := 252 to 254 do FVCLRibbon.SetCommandEnabled(I, HasPDF);
    if HasPDF then
    begin
      FVCLRibbon.SetCommandSelected(252, fsBold in Browser.RibbonFontStyle);
      FVCLRibbon.SetCommandSelected(253, fsItalic in Browser.RibbonFontStyle);
      FVCLRibbon.SetCommandSelected(254, fsUnderline in Browser.RibbonFontStyle);
    end
    else
      for I := 252 to 254 do FVCLRibbon.SetCommandSelected(I, False);
    if not HasDocument then FFirstPDFRibbonSelected := False;
    if HasPDF and not FFirstPDFRibbonSelected then
    begin
      FFirstPDFRibbonSelected := True;
      FVCLRibbon.SelectTab(1);
    end;
    // Im Vergleichsmodus direkt den ENDGUELTIGEN Ribbon-Zustand setzen.
    // Kein vorheriges Aktivieren und anschliessendes Deaktivieren: verhindert Flackern.
    if FSplitHost <> nil then
    begin
      for I := Low(PDFCommands) to High(PDFCommands) do
        FVCLRibbon.SetCommandEnabled(PDFCommands[I], False);
      for I := 168 to 194 do FVCLRibbon.SetCommandEnabled(I, False);
      for I := 201 to 209 do FVCLRibbon.SetCommandEnabled(I, False);
      for I := 214 to 236 do FVCLRibbon.SetCommandEnabled(I, False);
      for I := 129 to 130 do FVCLRibbon.SetCommandEnabled(I, False);
      FVCLRibbon.SetCommandEnabled(104, False);
      FVCLRibbon.SetCommandEnabled(237, False);
      FVCLRibbon.SetCommandEnabled(238, False);
      FVCLRibbon.SetCommandEnabled(239, False);
      for I := 240 to 242 do FVCLRibbon.SetCommandEnabled(I, False);
      FVCLRibbon.SetCommandEnabled(105, False);
      FVCLRibbon.SetCommandEnabled(141, False);
      FVCLRibbon.SetCommandEnabled(142, False);
      FVCLRibbon.SetCommandEnabled(163, False);
      FVCLRibbon.SetCommandEnabled(220, False);
      FVCLRibbon.SetCommandEnabled(224, False);
      // Im reinen Vergleichsmodus sind diese globalen Ribbon-Optionen gesperrt.
      // Nicht ausblenden: Die Registerkartenanordnung bleibt stabil.
      FVCLRibbon.SetCommandEnabled(197, False); // Registerkartenvorschau
      for I := 153 to 157 do FVCLRibbon.SetCommandEnabled(I, False); // Design
      FVCLRibbon.SetCommandEnabled(159, False); // Deutsch
      FVCLRibbon.SetCommandEnabled(160, False); // English
      FVCLRibbon.SetCommandEnabled(149, False); // Funktionsübersicht
      FVCLRibbon.SetCommandEnabled(150, False); // Information
      FVCLRibbon.SetCommandEnabled(-191, False);
      FVCLRibbon.SetCommandEnabled(-192, False);
      FVCLRibbon.SetCommandEnabled(116, HasPDF);
      FVCLRibbon.SetCommandEnabled(117, HasPDF);
      FVCLRibbon.SetCommandEnabled(119, True);
      FVCLRibbon.SetCommandEnabled(120, HasPDF and
        (FVisualCompareMenuItem <> nil) and FVisualCompareMenuItem.Enabled);
      FVCLRibbon.SetCommandEnabled(210, HasPDF and (Browser.WorkspacePage > 1));
      FVCLRibbon.SetCommandEnabled(211, HasPDF and
        (Browser.WorkspacePage < Browser.GlobalPageCount));
      if HasPDF then
      begin
        FVCLRibbon.SetPageStatus(Browser.WorkspacePage, Browser.GlobalPageCount);
        FVCLRibbon.SetZoomPercent(Browser.CurrentPDFZoomPercent, True, Browser.CurrentPDFZoomMode);
      end
      else
      begin
        FVCLRibbon.SetPageStatus(0, 0);
        FVCLRibbon.SetZoomPercent(0, False);
      end;
      FVCLRibbon.SetCommandOrange(104, False);
      FVCLRibbon.SetCommandOrange(220, False);
      FVCLRibbon.SetCommandOrange(229, False);
      Exit;
    end;
    // Beim Verlassen der geteilten Ansicht alle gesperrten globalen
    // Optionen wieder freigeben (ohne Neuanlegen der Ribbon-Controls).
    case FDesignIndex of
      0: FVCLRibbon.SetSelectedDesign(153);
      1: FVCLRibbon.SetSelectedDesign(154);
      3: FVCLRibbon.SetSelectedDesign(155);
      5: FVCLRibbon.SetSelectedDesign(156);
      6: FVCLRibbon.SetSelectedDesign(157);
    end;
    FVCLRibbon.SetCommandEnabled(197, True);
    for I := 153 to 157 do FVCLRibbon.SetCommandEnabled(I, True);
    FVCLRibbon.SetCommandEnabled(159, True);
    FVCLRibbon.SetCommandEnabled(160, True);
    FVCLRibbon.SetCommandEnabled(149, True);
    FVCLRibbon.SetCommandEnabled(150, True);
    // Update-Register: im Vergleichsmodus deaktiviert (IDs 222/223),
    // nach dem Verlassen unabhaengig vom Dokumentstatus wieder freigeben.
    FVCLRibbon.SetCommandEnabled(222, True); // Woechentliche Updatepruefung
    FVCLRibbon.SetCommandEnabled(223, True); // Nach Updates suchen
    for I := Low(PDFCommands) to High(PDFCommands) do
      FVCLRibbon.SetCommandEnabled(PDFCommands[I], HasPDF and
        ((PDFCommands[I] <> 110) or not GlobalSearchOpen) and
        ((PDFCommands[I] <> 111) or not FLocalSearchOpen) and
        ((PDFCommands[I] <> 176) or (Browser.RibbonActiveToolCommand <> 135)));
    FVCLRibbon.SetCommandEnabled(-191, HasPDF); // Seiten als Bilder exportieren
    FVCLRibbon.SetCommandEnabled(-192, HasPDF); // Seiten als Text exportieren
    FVCLRibbon.SetCommandEnabled(229, HasPDF);
    for I := 230 to 236 do FVCLRibbon.SetCommandEnabled(I, HasPDF);
    FVCLRibbon.SetCommandEnabled(238, HasPDF);
    FVCLRibbon.SetCommandEnabled(239, HasPDF);
    for I := 240 to 242 do FVCLRibbon.SetCommandEnabled(I, True);
    UpdateSessionMode;
    FVCLRibbon.SetCommandEnabled(104, HasPDF); // Direkt speichern
    FVCLRibbon.SetCommandEnabled(220, HasPDF); // PDF speichern unter ...
    FVCLRibbon.SetCommandEnabled(224, HasPDF and (FTabs <> nil) and
      (FTabs.PageCount > 1) and (FSplitHost = nil)); // PDFs zusammenführen
    FVCLRibbon.SetStandaloneOptionsVisible(not RunningAlongsideFreePDF64);
    // Standalone-Optionen sind bei Integration in FreePDF64 deaktiviert.
    for I := 225 to 228 do
      FVCLRibbon.SetCommandEnabled(I, (I = 227) or not RunningAlongsideFreePDF64);
    if not RunningAlongsideFreePDF64 then
    begin
      FVCLRibbon.SetCommandChecked(225, (FWindowsStartMenuItem <> nil) and FWindowsStartMenuItem.Checked);
      FVCLRibbon.SetCommandChecked(226, FStartMinimized);
    end;
    FVCLRibbon.SetCommandChecked(227, FTrayEnabled);
    FVCLRibbon.SetCommandEnabled(237, True);
    FVCLRibbon.SetCommandEnabled(105, HasDocument); // Drucken
    FVCLRibbon.SetCommandEnabled(218, HasDocument and not HasPDF and
      (Browser.TIFFRibbonPageCount > 1) and (Browser.TIFFRibbonPageIndex > 0));
    FVCLRibbon.SetCommandEnabled(219, HasDocument and not HasPDF and
      (Browser.TIFFRibbonPageCount > 1) and
      (Browser.TIFFRibbonPageIndex + 1 < Browser.TIFFRibbonPageCount));
    FVCLRibbon.SetCommandEnabled(210, HasPDF and
      (Browser.WorkspacePage > 1));
    FVCLRibbon.SetCommandEnabled(211, HasPDF and
      (Browser.WorkspacePage < Browser.GlobalPageCount));
    if HasPDF then
      FVCLRibbon.SetPageStatus(Browser.WorkspacePage, Browser.GlobalPageCount)
    else FVCLRibbon.SetPageStatus(0, 0);
    if HasPDF then FVCLRibbon.SetZoomPercent(Browser.CurrentPDFZoomPercent, True, Browser.CurrentPDFZoomMode)
    else FVCLRibbon.SetZoomPercent(0, False);
    if HasPDF then FVCLRibbon.SetMeasurementUnit(Browser.WorkspaceMeasureUnit)
    else FVCLRibbon.SetMeasurementUnit(-1);
    for I := 214 to 217 do
      FVCLRibbon.SetCommandEnabled(I, HasPDF);
    if HasPDF then
    begin
      if Browser.WorkspaceTwoPage then
        FVCLRibbon.SetCommandText(215, 'Einzelansicht', 'Zur Einzelansicht wechseln')
      else
        FVCLRibbon.SetCommandText(215, 'Doppelansicht', 'Zur Doppelansicht wechseln');
      if Browser.WorkspaceContinuous then
        FVCLRibbon.SetCommandText(216, 'Seitenweise', 'Zur seitenweisen Ansicht wechseln')
      else
        FVCLRibbon.SetCommandText(216, 'Durchgehend', 'Zur durchgehenden Ansicht wechseln');
      if Browser.RibbonHandToolActive then
        FVCLRibbon.SetCommandText(217, 'Hand: Ein', 'Hand-Werkzeug ausschalten')
      else
        FVCLRibbon.SetCommandText(217, 'Hand-Werkzeug', 'PDF-Seite mit der Maus verschieben');
    end;
    FVCLRibbon.SetCommandEnabled(116, HasPDF);
    FVCLRibbon.SetCommandEnabled(117, HasPDF);
    FVCLRibbon.SetCommandEnabled(119, HasPDF and
      (FSplitViewMenuItem <> nil) and FSplitViewMenuItem.Enabled);
    FVCLRibbon.SetCommandEnabled(120, HasPDF and (FSplitHost <> nil) and
      (FVisualCompareMenuItem <> nil) and FVisualCompareMenuItem.Enabled);
    FVCLRibbon.SetCommandEnabled(129, HasPDF and Browser.CanRibbonUndo);
    FVCLRibbon.SetCommandEnabled(130, HasPDF and Browser.CanRibbonRedo);
    FVCLRibbon.SetCommandEnabled(194, HasPDF);
    // Grafikwerkzeuge nur auf Grafikregisterkarten aktivieren.
    // Die vorhandenen Grafikhandler werden direkt weiterverwendet.
    for I := 201 to 209 do
      FVCLRibbon.SetCommandEnabled(I, HasDocument and not HasPDF);
    // Orangen Speicherrahmen erst nach Aktualisierung von Befehlszuständen und Ribbon erneuern.
    // Jede Dokumentregisterkarte besitzt einen eigenen Änderungsstatus.
    FVCLRibbon.SetCommandOrange(104, HasPDF and (FSplitHost = nil) and
      (Browser <> nil) and Browser.HasUnsavedPDFChanges);
    FVCLRibbon.SetCommandOrange(220, HasPDF and (FSplitHost = nil) and
      (Browser <> nil) and Browser.HasUnsavedPDFChanges);
  finally
    FVCLRibbon.EndCommandUpdate;
  end;
end;

// Dokumentabhängige Befehle synchronisieren, ohne PDFium oder die alte Symbolleiste zu ändern.
// Undo/Redo bewusst unverändert lassen: Der tatsächliche Zustand wird in der
// PDFium-Ansicht verwaltet und darf nicht allein aus einem geöffneten Dokument abgeleitet werden.
procedure TPDFTabsForm.UpdateVCLRibbonVisibility(const AHasDocuments: Boolean);
begin
  if FVCLRibbon = nil then Exit;
  FVCLRibbon.Visible := not FFullScreen;
  if AHasDocuments then
  begin
    if not FLastRibbonDocumentView then
    begin
      FLastRibbonDocumentView := True;
      FVCLRibbon.Collapsed := FRibbonPreferenceMinimized;
    end;
  end
  else
  begin
    FLastRibbonDocumentView := False;
    FVCLRibbon.Collapsed := True;
  end;
  SyncVCLRibbonCommands;
end;

procedure TPDFTabsForm.UpdateWelcomeView;
var
  Empty, PrepareDocument: Boolean;
begin
  if (FTabs = nil) or (FWelcomePanel = nil) then Exit;
  if FMultiPDFLoadDepth > 0 then Exit;
  Empty := FTabs.PageCount = 0;
  PrepareDocument := not Empty and FWelcomePanel.Visible;
  if PrepareDocument then
  begin
    // Wie beim Dateistart zuerst die endgültige Dokumentoberfläche
    // vorbereiten. Die Startseite bleibt bis zum Layoutwechsel sichtbar.
    FPreparingDocumentView := True;
    DisableAlign;
    try
      if FVCLRibbon <> nil then FVCLRibbon.BeginCommandUpdate;
      try
        UpdateVCLRibbonVisibility(True);
        FTabs.Visible := True;
        if FTabSearchButton <> nil then FTabSearchButton.Enabled := True;
      finally
        if FVCLRibbon <> nil then FVCLRibbon.EndCommandUpdate;
      end;
      FWelcomePanel.Visible := False;
    finally
      try
        EnableAlign;
      finally
        FPreparingDocumentView := False;
      end;
    end;
    Exit;
  end;
  // Der optimierte Explorer-Direktstart benötigt keinen Startseitenwechsel.
  FWelcomePanel.Visible := Empty and not FStartupDocumentPending;
  FTabs.Visible := not Empty;
  UpdateVCLRibbonVisibility(not Empty or FStartupDocumentPending);
  if FTabSearchButton <> nil then FTabSearchButton.Enabled := not Empty;
  if Empty and not FStartupDocumentPending then
  begin
    FWelcomePanel.BringToFront;
    if FRecentListDirty then
      RefreshRecentPDFList
    else
      WelcomeResize(nil);
  end;
end;

procedure TPDFTabsForm.WMDropFiles(var Msg: TWMDropFiles);
var
  I, Count, Len: UINT;
  FileName: string;
  PDF: TPDFBrowserForm;
begin
  Count := DragQueryFile(Msg.Drop, $FFFFFFFF, nil, 0);
  try
    for I := 0 to Count - 1 do
    begin
      Len := DragQueryFile(Msg.Drop, I, nil, 0);
      SetLength(FileName, Len + 1);
      if Len > 0 then
        DragQueryFile(Msg.Drop, I, PChar(FileName), Len + 1);
      SetLength(FileName, Len);
      if (IsSupportedViewerFile(FileName)) and FileExists(FileName) then
      begin
        PDF := TPDFBrowserForm.Create(nil);
      PDF.OnGlobalSearch := GlobalSearchClick;
        try
          PDF.PDFFileName := FileName;
          PDF.StandalonePDFMode := False;
          AddPDF(PDF);
        except
          PDF.Free;
          raise;
        end;
      end;
    end;
  finally
    DragFinish(Msg.Drop);
  end;
end;

procedure TPDFTabsForm.UpdateTabCount;
begin
  if FMultiPDFLoadDepth > 0 then Exit;
  EditMenuClick(nil);
  UpdateWelcomeView;
  UpdateEmptyTabStrip;
  if FTabCountBadge <> nil then
    FTabCountBadge.Invalidate;
end;

procedure TPDFTabsForm.EditMenuClick(Sender: TObject);
var
  HasPDF: Boolean;
begin
  HasPDF := (FTabs <> nil) and (FTabs.PageCount > 0);
  if FLocalSearchMenuItem <> nil then
    FLocalSearchMenuItem.Enabled := HasPDF and not GlobalSearchOpen;
  if FGlobalSearchMenuItem <> nil then
    FGlobalSearchMenuItem.Enabled := HasPDF and not FLocalSearchOpen;
  if FTabTextSearchButton <> nil then
    FTabTextSearchButton.Enabled := HasPDF and not GlobalSearchOpen;
  if FMergePDFMenuItem <> nil then
    FMergePDFMenuItem.Enabled := HasPDF and (FTabs.PageCount > 1) and
      (FSplitHost = nil);
end;

procedure TPDFTabsForm.MergePDFClick(Sender: TObject);
var
  Files: TStringList;
begin
  Files := TStringList.Create;
  try
    GetOpenPDFFileNames(Files);
    MergeOpenPDFTabs(Self, Files);
  finally
    Files.Free;
  end;
end;

function TPDFTabsForm.GlobalSearchOpen: Boolean;
begin
  Result := (FGlobalSearchForm <> nil) and FGlobalSearchForm.Visible;
end;

procedure TPDFTabsForm.SearchWindowChanged(Sender: TObject);
begin
  EditMenuClick(nil);
  SyncVCLRibbonCommands;
end;

procedure TPDFTabsForm.LocalSearchMenuClick(Sender: TObject);
var
  Tab: TTabSheet;
  I: Integer;
begin
  if (FTabs = nil) or (FTabs.PageCount = 0) then Exit;
  Tab := FTabs.ActivePage;
  if (FSplitHost <> nil) and
     (FSplitActiveRight or
      ((Sender is TControl) and (TControl(Sender).Tag = 1))) then
    Tab := FSplitRightTab;
  if Tab = nil then Exit;
  if GlobalSearchOpen or FLocalSearchOpen then Exit;
  if PDFInTab(Tab) <> nil then
  begin
    FLocalSearchOpen := True;
    try
      SearchWindowChanged(Self);
      PDFInTab(Tab).ShowPDFSearch;
    finally
      FLocalSearchOpen := False;
      SearchWindowChanged(Self);
    end;
  end;
end;

procedure TPDFTabsForm.GlobalSearchClick(Sender: TObject);
begin
  if (FTabs = nil) or (FTabs.PageCount = 0) then Exit;
  if FLocalSearchOpen then Exit;
  if FGlobalSearchForm = nil then
  begin
    FGlobalSearchForm := TPDFGlobalSearchForm.CreateForTabs(Self, FTabs);
    FGlobalSearchForm.OnHide := SearchWindowChanged;
  end;
  FGlobalSearchForm.ShowSearch;
  SearchWindowChanged(Self);
end;

procedure TPDFTabsForm.TabSearchClick(Sender: TObject);
var
  P: TPoint;
  SearchDpi: Integer;
begin
  if FTabSearchForm.Visible then
  begin
    FTabSearchForm.Hide;
    Exit;
  end;
  // 32cv: Physische Zielgroesse bei jedem Oeffnen erneut anwenden.
  // Keine Multiplikation mit SearchDpi: das fuehrte zu uebergrossen Fenstern.
  SearchDpi := CurrentPPI;
  if SearchDpi < 96 then SearchDpi := 96;
  if SearchDpi >= 192 then
  begin
    FTabSearchForm.ClientWidth := 720;
    FTabSearchForm.ClientHeight := 700;
  end
  else
  begin
    FTabSearchForm.ClientWidth := 360;
    FTabSearchForm.ClientHeight := 360;
  end;
  FTabSearchEdit.Clear;
  TabSearchChanged(nil);
  P := FTabSearchButton.ClientToScreen(Point(FTabSearchButton.Width, FTabSearchButton.Height));
  FTabSearchForm.Left := EnsureRange(P.X - FTabSearchForm.Width,
    Screen.MonitorFromPoint(P).WorkareaRect.Left,
    Max(Screen.MonitorFromPoint(P).WorkareaRect.Left,
      Screen.MonitorFromPoint(P).WorkareaRect.Right - FTabSearchForm.Width));
  FTabSearchForm.Top := EnsureRange(P.Y,
    Screen.MonitorFromPoint(P).WorkareaRect.Top,
    Max(Screen.MonitorFromPoint(P).WorkareaRect.Top,
      Screen.MonitorFromPoint(P).WorkareaRect.Bottom - FTabSearchForm.Height));
  FTabSearchForm.Show;
  FTabSearchEdit.SetFocus;
end;

procedure TPDFTabsForm.TabSearchChanged(Sender: TObject);
var
  I: Integer;
  Tab: TTabSheet;
  Filter: string;
begin
  SetTabSearchHover(-1);
  Filter := Trim(FTabSearchEdit.Text);
  FTabSearchList.Items.BeginUpdate;
  try
    FTabSearchList.Clear;
    for I := 0 to FTabs.PageCount - 1 do
    begin
      Tab := FTabs.Pages[I];
      if (Filter = '') or (Pos(UpperCase(Filter), UpperCase(Tab.Caption)) > 0) then
        FTabSearchList.Items.AddObject(Tab.Caption, Tab);
    end;
    // Den aktiven PDF-Tab in der Suchliste vorauswaehlen.
    // Bei einem Filter ohne Treffer fuer den aktiven Tab den ersten Treffer nehmen.
    FTabSearchList.ItemIndex := -1;
    for I := 0 to FTabSearchList.Count - 1 do
      if FTabSearchList.Items.Objects[I] = FTabs.ActivePage then
      begin
        FTabSearchList.ItemIndex := I;
        Break;
      end;
    if (FTabSearchList.ItemIndex < 0) and (FTabSearchList.Count > 0) then
      FTabSearchList.ItemIndex := 0;
  finally
    FTabSearchList.Items.EndUpdate;
  end;
end;

procedure TPDFTabsForm.TabSearchListMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
begin
  if Button <> mbLeft then Exit;
  Index := FTabSearchList.ItemAtPos(Point(X, Y), True);
  if Index < 0 then Exit;
  FTabSearchList.ItemIndex := Index;
  TabSearchChoose(Sender);
end;

procedure TPDFTabsForm.SetTabSearchHover(Index: Integer);
var
  R: TRect;
  Old: Integer;
begin
  if FTabSearchHoverIndex = Index then Exit;
  Old := FTabSearchHoverIndex;
  FTabSearchHoverIndex := Index;
  if not FTabSearchList.HandleAllocated then Exit;
  if (Old >= 0) and (Old < FTabSearchList.Count) then
  begin
    R := FTabSearchList.ItemRect(Old);
    InvalidateRect(FTabSearchList.Handle, @R, False);
  end;
  if (Index >= 0) and (Index < FTabSearchList.Count) then
  begin
    R := FTabSearchList.ItemRect(Index);
    InvalidateRect(FTabSearchList.Handle, @R, False);
  end;
end;

procedure TPDFTabsForm.TabSearchListMouseLeave(Sender: TObject);
begin
  Application.CancelHint;
  FTabSearchList.Hint := '';
  SetTabSearchHover(-1);
end;

procedure TPDFTabsForm.TabSearchListDrawItem(Control: TWinControl;
  Index: Integer; Rect: TRect; State: TOwnerDrawState);
var
  C, F: COLORREF;
  R: TRect;
  S: string;
begin
  if (Index < 0) or (Index >= FTabSearchList.Count) then Exit;
  with FTabSearchList.Canvas do
  begin
    Font.Assign(FTabSearchList.Font);
    Brush.Style := bsSolid;
    if odSelected in State then
    begin
      Brush.Color := clHighlight;
      Font.Color := clHighlightText;
    end
    else
    begin
      Brush.Color := FTabSearchList.Color;
      if Index = FTabSearchHoverIndex then
      begin
        C := ColorToRGB(FTabSearchList.Color);
        F := ColorToRGB(FTabSearchList.Font.Color);
        Brush.Color := RGB((GetRValue(C)*7 + GetRValue(F)) div 8,
          (GetGValue(C)*7 + GetGValue(F)) div 8,
          (GetBValue(C)*7 + GetBValue(F)) div 8);
      end;
    end;
    FillRect(Rect);
    R := Rect;
    Inc(R.Left, MulDiv(5, FTabSearchForm.PixelsPerInch, 96));
    S := FTabSearchList.Items[Index];
    SetBkMode(Handle, TRANSPARENT);
    Winapi.Windows.DrawText(Handle, PChar(S), Length(S), R,
      DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
    if odFocused in State then DrawFocusRect(Rect);
  end;
end;

procedure TTabSearchHintWindow.ApplyHintFont;
begin
  Canvas.Font.Name := FHintFontName;
  Canvas.Font.Height := FHintFontHeight;
  Canvas.Font.Style := [];
  Canvas.Font.Color := FHintTextColor;
end;

function TTabSearchHintWindow.CalcHintRect(MaxWidth: Integer;
  const AHint: string; AData: TCustomData): TRect;
var
  Dpi: Integer;
  List: TTabSearchListBox;
begin
  Dpi := 96;
  FHintFontName := 'Segoe UI';
  FHintTextColor := clBlack;
  Color := clWhite;
  FMultiline := AData = nil;
  if FMultiline then
  begin
    Color := clWhite;
    FHintTextColor := clBlack;
    if Owner is TForm then
      Dpi := Max(96, TForm(Owner).CurrentPPI);
  end;
  if AData <> nil then
  begin
    List := TTabSearchListBox(AData);
    Dpi := Max(96, List.CurrentPPI);
    if (List.Owner is TForm) and (TForm(List.Owner).PopupParent <> nil) then
      Dpi := Max(96, TForm(List.Owner).PopupParent.CurrentPPI);
    FHintFontName := List.Font.Name;
    FHintTextColor := clBlack;
    Color := clWhite;
  end;
  FHintFontHeight := -MulDiv(8, Dpi, 72);
  FHintPadding := Max(2, MulDiv(2, Dpi, 96));
  ApplyHintFont;
  // Text mit derselben Schrift messen, die auch Paint verwendet.
  if FMultiline then
  begin
    Result := Rect(0, 0, Max(1, MaxWidth - 2 * FHintPadding - 2), 0);
    Winapi.Windows.DrawText(Canvas.Handle, PChar(AHint), Length(AHint),
      Result, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Inc(Result.Right, 2 * FHintPadding + 2);
    Inc(Result.Bottom, 2 * FHintPadding + 2);
  end
  else
    Result := Rect(0, 0,
      Canvas.TextWidth(AHint) + 2 * FHintPadding + 2,
      Canvas.TextHeight(AHint) + 2 * FHintPadding + 2);
  // Sehr lange Dateinamen auf die verfuegbare Monitorbreite begrenzen.
  if MaxWidth > 0 then
    Result.Right := Min(Result.Right, MaxWidth);
end;

procedure TTabSearchHintWindow.Paint;
var
  R: TRect;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := RGB(210, 210, 210);
  Canvas.FrameRect(ClientRect);
  ApplyHintFont;
  R := ClientRect;
  InflateRect(R, -FHintPadding, -FHintPadding);
  SetBkMode(Canvas.Handle, TRANSPARENT);
  if FMultiline then
    Winapi.Windows.DrawText(Canvas.Handle, PChar(Caption), Length(Caption),
      R, DT_WORDBREAK or DT_NOPREFIX or DT_END_ELLIPSIS)
  else
    Winapi.Windows.DrawText(Canvas.Handle, PChar(Caption), Length(Caption),
      R, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS);
end;

procedure TTabSearchListBox.CMHintShow(var Message: TCMHintShow);
begin
  inherited;
  if Message.HintInfo <> nil then
  begin
    Message.HintInfo^.HintWindowClass := TTabSearchHintWindow;
    Message.HintInfo^.HintData := Self;
    Message.HintInfo^.HintMaxWidth := Max(200,
      Screen.MonitorFromWindow(Handle).WorkareaRect.Width -
      MulDiv(24, CurrentPPI, 96));
  end;
end;

procedure TPDFTabsForm.TabSearchListMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
  Tab: TTabSheet;
  FullName: string;
begin
  Index := FTabSearchList.ItemAtPos(Point(X, Y), True);
  SetTabSearchHover(Index);
  if Index >= 0 then
  begin
    Tab := TTabSheet(FTabSearchList.Items.Objects[Index]);
    FullName := '';
    if Tab <> nil then
      FullName := ExtractFileName(Tab.Hint);
    if FullName = '' then
      FullName := FTabSearchList.Items[Index];
  end
  else
    FullName := '';

  if FTabSearchList.Hint <> FullName then
  begin
    FTabSearchList.Hint := FullName;
    // Bereits angezeigte Hinweise beim Wechsel auf einen anderen Eintrag aktualisieren.
    Application.CancelHint;
  end;
end;

procedure TPDFTabsForm.TabSearchChoose(Sender: TObject);
var
  Tab, PreviousTab: TTabSheet;
  J: Integer;
  PreviousPDF: TPDFBrowserForm;
begin
  if FTabSearchList.ItemIndex < 0 then Exit;
  Tab := TTabSheet(FTabSearchList.Items.Objects[FTabSearchList.ItemIndex]);
  FTabSearchForm.Hide;
  if (Tab <> nil) and (Tab.PageControl = FTabs) then
  begin
    PreviousTab := FTabs.ActivePage;
    // Bei einem Wechsel ueber die Lupensuche die Anlagenliste der
    // bisher aktiven PDF sofort ausblenden (vor dem Registerwechsel).
    if (PreviousTab <> nil) and (PreviousTab <> Tab) then
      for J := 0 to PreviousTab.ControlCount - 1 do
        if PreviousTab.Controls[J] is TPDFBrowserForm then
        begin
          PreviousPDF := TPDFBrowserForm(PreviousTab.Controls[J]);
          if IsWindow(PreviousPDF.AttachmentWindowHandle) then
            ShowWindow(PreviousPDF.AttachmentWindowHandle, SW_HIDE);
          Break;
        end;
    FTabs.ActivePage := Tab;
    // Registersuche: Anzeige explizit synchronisieren, auch wenn der
    // Reiter bereits aktiv ist und deshalb kein OnChange ausgeloest wird.
    // Keinen PDF-Ladevorgang synchron starten: das kann beim
    // anschliessenden Schliessen in die Freigabe hineinlaufen.
    if (Tab.PageControl = FTabs) and (PDFInTab(Tab) <> nil) then
      PDFInTab(Tab).Show;
    RefreshAttachmentPositions;
    // Laden erst nach der aktuellen UI-Nachricht; der Handler prueft
    // den dann tatsaechlich aktiven Tab und den Zerstoerungszustand.
    PostMessage(Handle, WM_APP + 193, 0, 0);
    FTabs.SetFocus;
  end;
end;

procedure TPDFTabsForm.TabSearchKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE:
      begin
        FTabSearchForm.Hide;
        Key := 0;
      end;
    VK_RETURN:
      begin
        TabSearchChoose(Sender);
        Key := 0;
      end;
    VK_DOWN:
      if Sender = FTabSearchEdit then
      begin
        if FTabSearchList.Count > 0 then FTabSearchList.SetFocus;
        Key := 0;
      end;
  end;
end;

procedure TPDFTabsForm.TabSearchDeactivate(Sender: TObject);
var
  CursorPos: TPoint;
  ButtonRect: TRect;
begin
  if (FTabSearchForm = nil) or not FTabSearchForm.Visible then
    Exit;

  // Beim Klick auf die Lupe nicht vorzeitig schliessen: Der folgende
  // OnClick-Handler soll die noch sichtbare Suche selbst ausblenden.
  GetCursorPos(CursorPos);
  ButtonRect.TopLeft := FTabSearchButton.ClientToScreen(Point(0, 0));
  ButtonRect.BottomRight := FTabSearchButton.ClientToScreen(
    Point(FTabSearchButton.Width, FTabSearchButton.Height));
  if PtInRect(ButtonRect, CursorPos) then
    Exit;

  FTabSearchForm.Hide;
end;

procedure TPDFTabsForm.WMViewerActivate(var Msg: TWMActivate);
begin
  inherited;
  if Msg.Active <> WA_INACTIVE then
  begin
    if (FTabSearchButton <> nil) and not FLocalTabSearchHotkeyRegistered then
      FLocalTabSearchHotkeyRegistered := RegisterHotKey(Handle,
        LOCAL_TAB_SEARCH_HOTKEY_ID, MOD_CONTROL or MOD_SHIFT or MOD_NOREPEAT,
        Ord('A'));
    if not FLocalTextSearchHotkeyRegistered then
      FLocalTextSearchHotkeyRegistered := RegisterHotKey(Handle,
        LOCAL_TEXT_SEARCH_HOTKEY_ID, MOD_CONTROL or MOD_NOREPEAT, Ord('F'));
  end
  else
  begin
    // Strg+Umsch+A bleibt registriert, wenn das Suchfenster den Fokus
    // bekommt. Sonst geht der zweite Tastendruck zum Schliessen verloren.
    if FLocalTextSearchHotkeyRegistered then
    begin
      UnregisterHotKey(Handle, LOCAL_TEXT_SEARCH_HOTKEY_ID);
      FLocalTextSearchHotkeyRegistered := False;
    end;
  end;
end;

procedure TPDFTabsForm.WMViewerHotKey(var Msg: TMessage);
var
  Tab: TTabSheet;
  I: Integer;
begin
  if (Msg.WParam = LOCAL_TAB_SEARCH_HOTKEY_ID) or
     (Msg.WParam = LOCAL_TEXT_SEARCH_HOTKEY_ID) then
  begin
    if Visible and
       ((GetForegroundWindow = Handle) or
        ((FTabSearchForm <> nil) and
         (GetForegroundWindow = FTabSearchForm.Handle))) then
    begin
      if Msg.WParam = LOCAL_TAB_SEARCH_HOTKEY_ID then
        TabSearchClick(FTabSearchButton)
      else
      begin
        Tab := FTabs.ActivePage;
        if Tab <> nil then
          for I := 0 to Tab.ControlCount - 1 do
            if Tab.Controls[I] is TPDFBrowserForm then
            begin
              LocalSearchMenuClick(Self);
              Break;
            end;
      end;
    end;
    Msg.Result := 0;
  end
  else
    inherited;
end;

destructor TPDFTabsForm.Destroy;
begin
  FreeAndNil(FNavigationEvents);
  FreeAndNil(FUnsavedRibbonTabs);
  if Assigned(FUpdateStartupTimer) then FUpdateStartupTimer.Enabled := False;
  SetTrayIcon(False);
  if FLocalTextSearchHotkeyRegistered then
  begin
    UnregisterHotKey(Handle, LOCAL_TEXT_SEARCH_HOTKEY_ID);
    FLocalTextSearchHotkeyRegistered := False;
  end;
  if FLocalTabSearchHotkeyRegistered then
  begin
    UnregisterHotKey(Handle, LOCAL_TAB_SEARCH_HOTKEY_ID);
    FLocalTabSearchHotkeyRegistered := False;
  end;
  FExplorerBatchTimer.Enabled := False;
  FActivationTimer.Enabled := False;
  // Vor dem Zerstoeren der Tabs alle eingebetteten PDF-Formulare
  // aus den Split-Panels in ihre urspruenglichen Tabs zurueckhaengen.
  // Sonst wird ein PDF-Formular beim Zerstoeren seines Parent-Panels
  // freigegeben und danach erneut ueber die Tab-Verwaltung angesprochen.
  if FSplitHost <> nil then
    StopSplit;
  // Vor dem Freigeben eingebetteter Formulare den Vollbildmodus beenden.
  if FFullScreen then ToggleFullScreen;
  RestoreInitialWindow;
  FDragTimer.Enabled := False;
  FreeAndNil(FDragBuffer);
  FPendingExplorerFiles.Free;
  FPDFDisposalTimer.Enabled := False;
  ClearAllPDFTabs;
  while FPendingPDFDisposals.Count > 0 do
  begin
    if IsFreePDFTempAttachment(TPDFBrowserForm(FPendingPDFDisposals[0]).PDFFileName) then
    begin
      // Dateiname vor dem Zerstoeren sichern.
      PDFDisposalTimerTick(Self);
    end
    else
    begin
      TObject(FPendingPDFDisposals[0]).Free;
      FPendingPDFDisposals.Delete(0);
    end;
  end;
  FPendingPDFDisposals.Free;
  if FTabs <> nil then
    FTabs.WindowProc := FOriginalTabsWindowProc;
  FSessionPDFs.Free;
  FClosedPDFs.Free;
  FRecentPDFs.Free;
  if PDFTabsWindow = Self then
    PDFTabsWindow := nil;
  inherited Destroy;
end;

procedure TPDFTabsForm.BringViewerToForeground;
begin
  // Explorer-Aufruf: Fenster sichtbar machen, ohne dauerhaft TopMost zu sein.
  if FInitialWindowOffscreen then
    RestoreInitialWindow;
  if IsIconic(Handle) then
    ShowWindow(Handle, SW_RESTORE)
  else if not Visible then
    Show;
  // Windows kann SetForegroundWindow bei fremden Prozessen verweigern.
  // Kurzes Anheben in der Z-Reihenfolge stellt die Sichtbarkeit sicher.
  SetWindowPos(Handle, HWND_TOPMOST, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  SetWindowPos(Handle, HWND_NOTOPMOST, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_SHOWWINDOW);
  BringToFront;
  SetForegroundWindow(Handle);
end;

procedure TPDFTabsForm.ShowCreatedPDFInForeground;
begin
  // Nach der PDF-Erstellung das Registerfenster auch dann sichtbar machen,
  // wenn FreePDF64 inzwischen wieder den Vordergrund erhalten hat.
  BringViewerToForeground;
end;

procedure TPDFTabsForm.RestoreInitialWindow;
begin
  if not FInitialWindowOffscreen then Exit;
  FInitialWindowOffscreen := False;
  FRestoringWindowSettings := True;
  try
    WindowState := wsNormal;
    SetBounds(FInitialWindowBounds.Left, FInitialWindowBounds.Top,
      FInitialWindowBounds.Right - FInitialWindowBounds.Left,
      FInitialWindowBounds.Bottom - FInitialWindowBounds.Top);
    if FInitialWindowMaximized then WindowState := wsMaximized;
  finally
    FRestoringWindowSettings := False;
  end;
  ShowWindow(Handle, SW_SHOWNORMAL);
  if FInitialWindowMaximized then ShowWindow(Handle, SW_SHOWMAXIMIZED);
  SetForegroundWindow(Handle);
end;

procedure TPDFTabsForm.ActivationTimerTick(Sender: TObject);
var
  FirstPDF: TPDFBrowserForm;
  FirstTab: TTabSheet;
  I: Integer;
begin
  if (FTabs = nil) or (FTabs.PageCount = 0) then
  begin
    FActivationTimer.Enabled := False;
    FDeferredActivePDF := nil;
    RestoreInitialWindow;
    Exit;
  end;
  FirstPDF := nil;
  FirstTab := FTabs.Pages[0];
  for I := 0 to FirstTab.ControlCount - 1 do
    if FirstTab.Controls[I] is TPDFBrowserForm then
    begin
      FirstPDF := TPDFBrowserForm(FirstTab.Controls[I]);
      Break;
    end;
  Inc(FActivationChecks);
  // Die erste PDF muss mindestens ihren ersten PDFium-Navigationsaufruf
  // erhalten haben, bevor wir zu einer anderen Registerkarte wechseln.
  if (FirstPDF <> nil) and (not FirstPDF.PDFNavigationSucceeded) and
     (FActivationChecks < 80) then
  begin
    FirstPDF.RequestPDFLoad;
    Exit;
  end;
  FActivationTimer.Enabled := False;
  // Die Startinitialisierung gilt nur fuer das erste PDF dieses Fensters.
  FFirstPDFInitialized := True;
  if (FDeferredActivePDF <> nil) and
     (FDeferredActivePDF.Parent is TTabSheet) and
     (TTabSheet(FDeferredActivePDF.Parent).PageControl = FTabs) then
  begin
    FAddingPDF := True;
    try
      FTabs.ActivePage := TTabSheet(FDeferredActivePDF.Parent);
    finally
      FAddingPDF := False;
    end;
    PostMessage(Handle, WM_APP + 193, 0, 0);
  end;
  FDeferredActivePDF := nil;
  FTabs.Invalidate;
  RestoreInitialWindow;
end;

procedure TPDFTabsForm.ClearAllPDFTabs;
var
  Tab: TTabSheet;
  I: Integer;
  PDF: TPDFBrowserForm;
  TempPDFFile: string;
begin
  if FTabs = nil then Exit;

  // Vor dem Schließen müssen alle Split-Verweise auf die alten
  // PDF-Formulare aufgelöst werden.
  if FSplitHost <> nil then
    StopSplit;
  if FSplitFocusTimer <> nil then
    FSplitFocusTimer.Enabled := False;
  FActivationTimer.Enabled := False;
  // Bereits vorgemerkte Freigaben nicht während des Registerabbaus ausführen.
  FPDFDisposalTimer.Enabled := False;
  FDeferredActivePDF := nil;
  FSplitAnchorTab := nil;
  FSplitSelectedTab := nil;
  FSplitLastSelectedTab := nil;
  FSplitShiftTab := -1;

  // Das Overlay ist Eigentum des Hauptformulars und darf beim
  // Freigeben der Registerkarten nicht mit zerstört werden.
  if FLeftPDFOverlay <> nil then
  begin
    FLeftPDFOverlay.Visible := False;
    FLeftPDFOverlay.Parent := FTabs;
  end;

  FAddingPDF := True;
  try
    while FTabs.PageCount > 0 do
    begin
      Tab := FTabs.Pages[FTabs.PageCount - 1];
      for I := Tab.ControlCount - 1 downto 0 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          PDF := TPDFBrowserForm(Tab.Controls[I]);
          TempPDFFile := PDF.PDFFileName;
          PDF.Hide;
          // Das PDF-Formular vor Tab.Free vom Tab trennen.
          // Die Freigabe erfolgt wie bei CloseActive verzögert auf dem UI-Thread.
          // Damit werden beim gleichzeitigen Schließen mehrerer PDFs keine
          // noch laufenden Ereignisse innerhalb des Tab-Abbaus zerstört.
          PDF.Parent := Self;
          FPendingPDFDisposals.Add(PDF);
        end;
      Tab.Free;
    end;
  finally
    FAddingPDF := False;
  end;
  // Erst nach dem vollständigen Entfernen aller Registerkarten freigeben.
  // Die bereits vorhandene Freigaberoutine übernimmt auch temporäre Anlagen.
  if FPendingPDFDisposals.Count > 0 then
    FPDFDisposalTimer.Enabled := True;
  UpdateTabCount;
end;

procedure TPDFTabsForm.GetOpenPDFFileNames(AFiles: TStrings);
var
  I: Integer;
  FileName: string;
begin
  if AFiles = nil then Exit;
  for I := 0 to FTabs.PageCount - 1 do
  begin
    FileName := FTabs.Pages[I].Hint;
    if SameText(ExtractFileExt(FileName), '.pdf') and FileExists(FileName) then
      AFiles.Add(FileName);
  end;
end;

procedure TPDFTabsForm.OpenMainProgramClick(Sender: TObject);
var
  MainExe: string;
  WorkDir: string;
  ExecResult: HINST;
begin
  // Nur die Hauptprogramm-EXE aus demselben Verzeichnis starten.
  MainExe := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'FreePDF64.exe';
  if not FileExists(MainExe) then
  begin
    PDFModernMessageDlg(Tr('FreePDF64.exe wurde im Viewer-Verzeichnis nicht gefunden.'),
      mtError, [mbOK], 0);
    Exit;
  end;
  if ActivateRunningMainProgram then Exit;
  WorkDir := ExtractFilePath(MainExe);
  ExecResult := ShellExecute(Handle, 'open', PChar(MainExe), nil,
    PChar(WorkDir), SW_SHOWNORMAL);
  if NativeInt(ExecResult) <= 32 then
    PDFModernMessageDlg(Tr('Das FreePDF64-Hauptprogramm konnte nicht gestartet werden.'),
      mtError, [mbOK], 0);
end;

function ConfirmPDFChangesModern(AOwner: TCustomForm; ACount: Integer; const AFiles: string): Integer;
var
  D: TForm;
  Head, Description: TLabel;
  FileList: TMemo;
  Footer: TPanel;
  B: TButton;
  P, Margin, ButtonW, ButtonH, Gap: Integer;

  procedure AddButton(const AText: string; AResult, ARight: Integer);
  begin
    B := TButton.Create(D);
    B.Parent := Footer;
    B.ParentFont := False;
    B.Font.Name := 'Segoe UI';
    B.Font.Size := 10;
    B.Caption := AText;
    B.ModalResult := AResult;
    B.SetBounds(ARight - ButtonW, (Footer.Height - ButtonH) div 2,
      ButtonW, ButtonH);
    B.Anchors := [akRight, akBottom];
    if AResult = mrYes then D.ActiveControl := B;
  end;
begin
  D := TForm.CreateNew(AOwner);
  try
    D.BorderStyle := bsDialog;
    D.Position := poOwnerFormCenter;
    D.Caption := Tr('Ungespeicherte PDF-Änderungen');
    D.Scaled := False;
    P := 96;
    if (AOwner <> nil) and (AOwner.CurrentPPI > 0) then
      P := AOwner.CurrentPPI
    else if Screen.PixelsPerInch > 0 then
      P := Screen.PixelsPerInch;
    if P < 96 then P := 96;
    D.PixelsPerInch := P;
    D.Font.Name := 'Segoe UI';
    D.Font.Size := 10;
    D.Color := clWhite;
    Margin := MulDiv(24, P, 96);
    Gap := MulDiv(12, P, 96);
    ButtonW := MulDiv(180, P, 96);
    ButtonH := MulDiv(40, P, 96);
    D.ClientWidth := MulDiv(720, P, 96);
    D.ClientHeight := MulDiv(405, P, 96);
    Head := TLabel.Create(D);
    Head.Parent := D;
    Head.ParentFont := False;
    Head.Font.Name := 'Segoe UI Semibold';
    Head.Font.Size := 13;
    Head.AutoSize := False;
    Head.SetBounds(Margin, Margin, D.ClientWidth - 2 * Margin,
      MulDiv(38, P, 96));
    Head.Font.Name := 'Segoe UI Semibold';
    Head.Font.Size := 13;
    Head.Font.Color := $00C47A20;
    Head.Caption := Tr('Änderungen vor dem Schließen speichern?');
    Description := TLabel.Create(D);
    Description.Parent := D;
    Description.ParentFont := False;
    Description.Font.Name := 'Segoe UI';
    Description.Font.Size := 10;
    Description.AutoSize := False;
    Description.WordWrap := True;
    Description.SetBounds(Margin, Head.Top + Head.Height + Gap,
      D.ClientWidth - 2 * Margin, MulDiv(72, P, 96));
    if SameText(PDFLanguage, 'en') then
      Description.Caption := Format(
        '%d PDF file(s) contain unsaved changes.' + sLineBreak +
        'Save the changes or close without saving:', [ACount])
    else
      Description.Caption := Format(
        '%d PDF-Datei(en) enthalten ungespeicherte Änderungen.' + sLineBreak +
        'Änderungen speichern oder ohne Speichern schließen:', [ACount]);
    FileList := TMemo.Create(D);
    FileList.Parent := D;
    FileList.ParentFont := False;
    FileList.Font.Name := 'Segoe UI';
    FileList.Font.Size := 10;
    FileList.SetBounds(Margin, Description.Top + Description.Height + Gap,
      D.ClientWidth - 2 * Margin, MulDiv(165, P, 96));
    FileList.ReadOnly := True;
    FileList.ScrollBars := ssVertical;
    FileList.TabStop := False;
    FileList.WordWrap := False;
    FileList.Lines.Text := AFiles;
    Footer := TPanel.Create(D);
    Footer.Parent := D;
    Footer.Align := alBottom;
    Footer.Height := MulDiv(70, P, 96);
    Footer.BevelOuter := bvNone;
    Footer.ParentBackground := False;
    Footer.Color := $00F8F1E8;
    AddButton(Tr('Abbrechen'), mrCancel, D.ClientWidth - Margin);
    AddButton(Tr('Nicht speichern'), mrNo,
      D.ClientWidth - Margin - ButtonW - Gap);
    AddButton(Tr('Alle speichern'), mrYes,
      D.ClientWidth - Margin - 2 * (ButtonW + Gap));
    // 32cy: Auch der Dialog fuer ungespeicherte PDFs ist in Modern Hell
    // vollstaendig in der gewaehlten Palette, einschliesslich Dateiliste.
    // Andere Designs und die Warn-/Schaltflaechenlogik bleiben unveraendert.
    if (AOwner is TPDFTabsForm) and
       (TPDFTabsForm(AOwner).FDesignIndex = 1) then
    begin
      D.Color := RGB(229, 236, 246);
      D.Font.Color := RGB(35, 48, 65);
      Description.Font.Color := RGB(35, 48, 65);
      FileList.Color := RGB(249, 251, 254);
      FileList.Font.Color := RGB(35, 48, 65);
      Footer.Color := RGB(225, 232, 241);
    end;
    D.ActiveControl := nil;
    Result := D.ShowModal;
  finally
    D.Free;
  end;
end;

function TPDFTabsForm.ConfirmCloseUnsavedPDFs(AOnlyActive: Boolean): Boolean;
var
  I, J, Count, Choice: Integer;
  FileNames: string;
  Tab: TTabSheet;
  PDF: TPDFBrowserForm;
begin
  Result := True;
  if FTabs = nil then Exit;
  Count := 0;
  FileNames := '';
  for I := 0 to FTabs.PageCount - 1 do
  begin
    Tab := FTabs.Pages[I];
    if AOnlyActive and (Tab <> FCloseTargetTab) and
       ((FCloseTargetTab <> nil) or (Tab <> FTabs.ActivePage)) then Continue;
    for J := 0 to Tab.ControlCount - 1 do
      if (Tab.Controls[J] is TPDFBrowserForm) and
        TPDFBrowserForm(Tab.Controls[J]).HasUnsavedPDFChanges then
      begin
        Inc(Count);
        FileNames := FileNames + ExtractFileName(
          TPDFBrowserForm(Tab.Controls[J]).PDFFileName) + sLineBreak;
      end;
  end;
  if Count = 0 then Exit;
  Choice := ConfirmPDFChangesModern(Self, Count, FileNames);
  if Choice = mrCancel then Exit(False);
  if Choice = mrNo then Exit(True);
  if Choice <> mrYes then Exit(False);
  for I := 0 to FTabs.PageCount - 1 do
  begin
    Tab := FTabs.Pages[I];
    if AOnlyActive and (Tab <> FCloseTargetTab) and
       ((FCloseTargetTab <> nil) or (Tab <> FTabs.ActivePage)) then Continue;
    for J := 0 to Tab.ControlCount - 1 do
      if Tab.Controls[J] is TPDFBrowserForm then
      begin
        PDF := TPDFBrowserForm(Tab.Controls[J]);
        if PDF.HasUnsavedPDFChanges and not PDF.SaveUnsavedPDFChanges then
          Exit(False);
      end;
  end;
end;

procedure TPDFTabsForm.TabsFormClose(Sender: TObject;
  var Action: TCloseAction);
begin
  if FTabs <> nil then RememberLastZoom(PDFInTab(FTabs.ActivePage));
  with TIniFile.Create(ViewerIniFileName) do
  try WriteInteger('Viewer', 'LastPDFZoom', FLastPDFZoom); finally Free; end;

  RibbonPreferenceTimerTick(nil);
  if FTrayEnabled and not FExitFromTray then
  begin
    SetTrayIcon(True);
    if FTrayVisible then
    begin
      SaveWindowSettings;
      HideAllAttachmentWindows;
      if FTabSearchForm <> nil then FTabSearchForm.Hide;
      // Sichtbares Hauptfenster und Taskleisteneintrag ausblenden.
      // Die Form bleibt bestehen und wird ueber das Tray-Icon restauriert.
      Hide;
      ShowWindow(Handle, SW_HIDE);
      Action := caNone;
      Exit;
    end;
  end;
  if not ConfirmCloseUnsavedPDFs(False) then
  begin
    Action := caNone;
    Exit;
  end;
  if FRestartRequested then
  begin
    // Erst NACH erfolgreicher Speicherabfrage die Zielsprache aktivieren.
    // Bei einem fehlgeschlagenen Neustart wird sie zurueckgesetzt.
    if FPendingRestartLanguage <> '' then
      SetPDFLanguage(FPendingRestartLanguage);
    // Der neue Prozess wartet auf die Freigabe des Single-Instance-Mutex.
    // Dadurch geht der Neustart auch bei langsamer PDF-Freigabe nicht verloren.
    if ShellExecute(Handle, 'open', PChar(ParamStr(0)), '--restart',
      PChar(ExtractFilePath(ParamStr(0))), SW_SHOWNORMAL) <= 32 then
    begin
      if FPendingRestartLanguage <> '' then
      begin
        if FPendingRestartLanguage = 'de' then
          SetPDFLanguage('en')
        else
          SetPDFLanguage('de');
      end;
      Action := caNone;
      PDFModernMessageDlg('Der Neustart konnte nicht gestartet werden. / Restart failed.',
        mtError, [mbOK], 0);
      Exit;
    end;
  end;
  SaveWorkspace;
  StopSplit;
  // Fenster zuerst ausblenden, dann die PDFium-Registerkarten
  // unsichtbar abbauen. Sonst flackert der Viewer bei vielen PDFs.
  SaveWindowSettings;
  HideAllAttachmentWindows;
  // Im Vollbild ist das PDF direkt dem Hauptfenster zugeordnet.
  // Vor ClearAllPDFTabs wieder in seine Registerkarte verschieben.
  if FFullScreen then ToggleFullScreen;
  Action := caHide;
  if FTabSearchForm <> nil then
    FTabSearchForm.Hide;
  Hide;
  ClearAllPDFTabs;
  if FExitFromTray or
     (PDFTabsExplorerOnlyProcess and not PDFTabsMainFormWasShown) then
  begin
    SetTrayIcon(False);
    Application.Terminate;
  end;
end;

procedure TPDFTabsForm.WMLoadActivePDF(var Msg: TMessage);
begin
  // Erst nach dem aktuellen Stapel von AddPDF-Aufrufen laden.
  // Dadurch wird nicht fuer jede kurzzeitig aktive Seite ein Browser gestartet.
  if not (csDestroying in ComponentState) then
    LoadSelectedPDF;
end;

function TPDFTabsForm.PDFInTab(ATab: TTabSheet): TPDFBrowserForm;
var I: Integer;
begin
  Result := nil;
  if ATab = nil then Exit;
  // Im Split sind die PDF-Formulare nicht mehr direkte Kinder ihrer Tabs.
  if (FSplitHost <> nil) then
  begin
    if ATab = FSplitLeftTab then
    begin
      for I := 0 to FSplitLeft.ControlCount - 1 do
        if FSplitLeft.Controls[I] is TPDFBrowserForm then
          Exit(TPDFBrowserForm(FSplitLeft.Controls[I]));
    end
    else if ATab = FSplitRightTab then
    begin
      for I := 0 to FSplitRight.ControlCount - 1 do
        if FSplitRight.Controls[I] is TPDFBrowserForm then
          Exit(TPDFBrowserForm(FSplitRight.Controls[I]));
    end;
  end;
  for I := 0 to ATab.ControlCount - 1 do
    if ATab.Controls[I] is TPDFBrowserForm then
    begin
      Result := TPDFBrowserForm(ATab.Controls[I]);
      Exit;
    end;
end;

procedure TPDFTabsForm.SetSplitPDFToolbars(APDF: TPDFBrowserForm;
  AShow: Boolean; var ATopWasVisible, ANavWasVisible: Boolean);
var
  I, J, K: Integer;
  TopBar: TComponent;
  Viewer: TWinControl;
  NavBar: TControl;
  HasPageEditor: Boolean;
begin
  if APDF = nil then Exit;
  // Die Registerkarten und das Hauptmenue bleiben unveraendert.
  // Nur die PDF-eigenen Symbolleisten werden im Split ausgeblendet.
  TopBar := APDF.FindComponent('PDFNavigationToolbar');
  if TopBar is TControl then
  begin
    if not AShow then ATopWasVisible := TControl(TopBar).Visible;
    TControl(TopBar).Visible := AShow and ATopWasVisible and
      not (APDF.TabbedPDFMode and (FVCLRibbon <> nil));
  end;

  // Die eigentliche PDFium-Leiste ist das obere Panel, das das Seitenfeld
  // (TEdit) enthaelt. Nicht einfach das erste alTop-Panel nehmen: davor kann
  // z.B. die Bearbeitungsleiste liegen. Sonst bleibt die Navigationsleiste
  // mit Seitenzahl, Vor/Zurueck, Zoom und Ansichtsmodus im linken Splitfenster
  // sichtbar, obwohl nur das kleine Split-Overlay stehen bleiben soll.
  for I := 0 to APDF.ControlCount - 1 do
    if Pos('TFreePDF64PDFiumView', APDF.Controls[I].ClassName) > 0 then
    begin
      Viewer := TWinControl(APDF.Controls[I]);
      for J := 0 to Viewer.ControlCount - 1 do
      begin
        NavBar := Viewer.Controls[J];
        if (NavBar is TPanel) and (NavBar.Align = alTop) and
           (NavBar.Height > 0) then
        begin
          HasPageEditor := False;
          for K := 0 to TWinControl(NavBar).ControlCount - 1 do
            if TWinControl(NavBar).Controls[K] is TEdit then
            begin
              HasPageEditor := True;
              Break;
            end;

          if HasPageEditor then
          begin
            if not AShow then ANavWasVisible := NavBar.Visible;
            NavBar.Visible := AShow and ANavWasVisible and
              not (APDF.TabbedPDFMode and (FVCLRibbon <> nil));
            Break;
          end;
        end;
      end;
      Break;
    end;

  // Auch die separat erzeugte PDFium-Bearbeitungsleiste darf im
  // Splitmodus nicht wieder auftauchen (z. B. nach Werkzeuge EIN/AUS).
  if APDF.TabbedPDFMode and (FVCLRibbon <> nil) then
    APDF.ApplyRibbonNavigationLayout;
  APDF.Realign;
  // Nach dem Rueckwechsel die Toolbar- und Viewer-Geometrie neu berechnen.
  // Die Controls wurden zuvor in einem nur halb so breiten Host angeordnet.
  if AShow then
  begin
    APDF.Perform(WM_SIZE, SIZE_RESTORED,
      MakeLParam(APDF.ClientWidth, APDF.ClientHeight));
    if TopBar is TWinControl then
      TWinControl(TopBar).Perform(WM_SIZE, SIZE_RESTORED,
        MakeLParam(TControl(TopBar).Width, TControl(TopBar).Height));
    APDF.Realign;
    APDF.Invalidate;
  end;
end;

procedure TPDFTabsForm.UpdateSplitBorders;
begin
  if (FSplitLeft = nil) or (FSplitRight = nil) then Exit;
  if FSplitActiveRight then
  begin
    FSplitLeft.Color := RGB(220, 225, 233);
    FSplitRight.Color := RGB(0, 96, 255);
  end
  else
  begin
    FSplitLeft.Color := RGB(0, 96, 255);
    FSplitRight.Color := RGB(220, 225, 233);
  end;
  // Rahmen sichtbar halten, auch nach Reparenting/Align und Zoom.
  FSplitLeft.Invalidate;
  FSplitRight.Invalidate;
end;

procedure TPDFTabsForm.UpdateSplitSyncButtons;
begin
  if FSyncScrollButton <> nil then
  begin
    FSyncScrollButton.Down := FSyncScrollEnabled;
    if FSyncScrollEnabled then FSyncScrollButton.Font.Style := [fsBold]
    else FSyncScrollButton.Font.Style := [];
    if SameText(PDFLanguage, 'en') then
      if FSyncScrollEnabled then FSyncScrollButton.Hint := 'Synchronized scrolling: on (click to turn off)'
      else FSyncScrollButton.Hint := 'Synchronized scrolling: off (click to turn on)'
    else
      if FSyncScrollEnabled then FSyncScrollButton.Hint := 'Synchrones Scrollen: ein (zum Ausschalten klicken)'
      else FSyncScrollButton.Hint := 'Synchrones Scrollen: aus (zum Einschalten klicken)';
  end;
  if FSyncZoomButton <> nil then
  begin
    FSyncZoomButton.Down := FSyncZoomEnabled;
    if FSyncZoomEnabled then FSyncZoomButton.Font.Style := [fsBold]
    else FSyncZoomButton.Font.Style := [];
    if SameText(PDFLanguage, 'en') then
      if FSyncZoomEnabled then FSyncZoomButton.Hint := 'Synchronized zoom: on (click to turn off)'
      else FSyncZoomButton.Hint := 'Synchronized zoom: off (click to turn on)'
    else
      if FSyncZoomEnabled then FSyncZoomButton.Hint := 'Synchroner Zoom: ein (zum Ausschalten klicken)'
      else FSyncZoomButton.Hint := 'Synchroner Zoom: aus (zum Einschalten klicken)';
  end;
end;

procedure TPDFTabsForm.VisualCompareClick(Sender: TObject);
var
  L, R: TPDFBrowserForm;
begin
  if FSplitHost = nil then
  begin
    if SameText(PDFLanguage, 'en') then
      MessageDlg('Open two PDFs in split view first.', mtInformation, [mbOK], 0)
    else
      MessageDlg('Öffnen Sie zuerst zwei PDFs in der Zweifensteransicht.', mtInformation, [mbOK], 0);
    Exit;
  end;
  L := PDFInTab(FSplitLeftTab);
  R := PDFInTab(FSplitRightTab);
  if (L = nil) or (R = nil) or not FileExists(L.PDFFileName) or
     not FileExists(R.PDFFileName) then Exit;
  try
    ShowPDFVisualComparison(Self, L.PDFFileName, R.PDFFileName,
      SameText(PDFLanguage, 'en'));
  except
    on E: Exception do MessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TPDFTabsForm.SplitSyncClick(Sender: TObject);
begin
  if Sender = FSyncScrollButton then FSyncScrollEnabled := not FSyncScrollEnabled
  else if Sender = FSyncZoomButton then FSyncZoomEnabled := not FSyncZoomEnabled;
  FSyncSampleValid := False;
  UpdateSplitSyncButtons;
end;

procedure TPDFTabsForm.CheckSplitSynchronization;
var
  L, R: TPDFBrowserForm;
  LX, LY, RX, RY: Integer;
  LZ, RZ: Double;
  LScroll, LZoom, RScroll, RZoom: Boolean;
  SourceIsRight: Boolean;
begin
  if (FSplitHost = nil) or (not FSyncScrollEnabled and not FSyncZoomEnabled) then Exit;
  L := PDFInTab(FSplitLeftTab);
  R := PDFInTab(FSplitRightTab);
  if (L = nil) or (R = nil) or not L.PDFNavigationSucceeded or
     not R.PDFNavigationSucceeded then
  begin
    FSyncSampleValid := False;
    Exit;
  end;

  LX := L.WorkspaceScrollX;
  LY := L.WorkspaceScrollY;
  LZ := L.WorkspaceZoom;
  RX := R.WorkspaceScrollX;
  RY := R.WorkspaceScrollY;
  RZ := R.WorkspaceZoom;

  if not FSyncSampleValid then
  begin
    FSyncLastX := LX;
    FSyncLastY := LY;
    FSyncLastZoom := LZ;
    FSyncRightLastX := RX;
    FSyncRightLastY := RY;
    FSyncRightLastZoom := RZ;
    FSyncSampleValid := True;
    Exit;
  end;

  LScroll := FSyncScrollEnabled and
    ((LX <> FSyncLastX) or (LY <> FSyncLastY));
  LZoom := FSyncZoomEnabled and (Abs(LZ - FSyncLastZoom) > 0.0001);
  RScroll := FSyncScrollEnabled and
    ((RX <> FSyncRightLastX) or (RY <> FSyncRightLastY));
  RZoom := FSyncZoomEnabled and (Abs(RZ - FSyncRightLastZoom) > 0.0001);

  // Wenn beide Seiten Änderungen melden, entscheidet der Fokus.
  // Ansonsten wird ausschließlich die tatsächlich geänderte Seite Quelle.
  SourceIsRight := (RScroll or RZoom) and not (LScroll or LZoom);
  if (RScroll or RZoom) and (LScroll or LZoom) then
    SourceIsRight := (GetFocus = R.Handle) or IsChild(R.Handle, GetFocus);

  if SourceIsRight then
  begin
    if RScroll or RZoom then
      L.ApplySplitSync(RZ, RZoom, RX, RY, RScroll);
  end
  else if LScroll or LZoom then
    R.ApplySplitSync(LZ, LZoom, LX, LY, LScroll);

  // Nach der Übertragung beide Ist-Werte erneut erfassen. So wird
  // eine programmatische Änderung nicht als Benutzereingriff zurückgespiegelt.
  FSyncLastX := L.WorkspaceScrollX;
  FSyncLastY := L.WorkspaceScrollY;
  FSyncLastZoom := L.WorkspaceZoom;
  FSyncRightLastX := R.WorkspaceScrollX;
  FSyncRightLastY := R.WorkspaceScrollY;
  FSyncRightLastZoom := R.WorkspaceZoom;
end;

procedure TPDFTabsForm.SplitFocusTimerTick(Sender: TObject);
var
  P: TPoint;
  W: HWND;
  DownNow: Boolean;
  I: Integer;
  LeftPDF, RightPDF: TPDFBrowserForm;
begin
  if (FSplitHost = nil) or (FSplitLeft = nil) or (FSplitRight = nil) then Exit;
  CheckSplitSynchronization;
  DownNow := (GetAsyncKeyState(VK_LBUTTON) and $8000) <> 0;
  if DownNow and not FSplitMouseWasDown then
  begin
    GetCursorPos(P);
    W := WindowFromPoint(P);
    // Auch Klicks auf die PDF-Kindcontrols aktivieren die entsprechende Seite.
    if (W = FSplitRight.Handle) or IsChild(FSplitRight.Handle, W) then
    begin
      if not FSplitActiveRight then
      begin
        FSplitActiveRight := True;
        UpdateSplitBorders;
        SyncVCLRibbonCommands;
      end;
    end
    else if (W = FSplitLeft.Handle) or IsChild(FSplitLeft.Handle, W) then
    begin
      if FSplitActiveRight then
      begin
        FSplitActiveRight := False;
        UpdateSplitBorders;
        SyncVCLRibbonCommands;
      end;
    end;
  end;
  FSplitMouseWasDown := DownNow;
  // Die Overlay-Schaltflaeche nur bei geschlossener Seitenleiste zeigen.
  // Das periodische Pruefen erfasst auch das Schliessen ueber das X
  // innerhalb der PDFium-Seitenleiste, ohne deren interne Events zu aendern.
  if FLeftPDFOverlay <> nil then
    for I := 0 to FLeftPDFOverlay.ControlCount - 1 do
      if (FLeftPDFOverlay.Controls[I] is TButton) and
         ((Pos('Miniaturansicht', TButton(FLeftPDFOverlay.Controls[I]).Hint) = 1) or
          (Pos('Show / hide thumbnails', TButton(FLeftPDFOverlay.Controls[I]).Hint) = 1)) then
      begin
        LeftPDF := PDFInTab(FSplitLeftTab);
        if LeftPDF <> nil then
          TButton(FLeftPDFOverlay.Controls[I]).Visible :=
            not LeftPDF.WorkspaceSidebarVisible;
        Break;
      end;
  // Bei geoeffneter Miniatur-Seitenleiste die Bediengruppe rechts oben
  // im jeweiligen PDF-Fenster anzeigen, statt sie ueber die Seitenleiste zu legen.
  LeftPDF := PDFInTab(FSplitLeftTab);
  if (LeftPDF <> nil) and (FLeftPDFOverlay <> nil) and (FSplitLeft <> nil) then
  begin
    if LeftPDF.WorkspaceSidebarVisible then
      FLeftPDFOverlay.Left := Max(FSplitLeft.BorderWidth + 2,
        FSplitLeft.ClientWidth - FLeftPDFOverlay.Width - FSplitLeft.BorderWidth - 4)
    else
      FLeftPDFOverlay.Left := FSplitLeft.BorderWidth + 2;
  end;
  RightPDF := PDFInTab(FSplitRightTab);
  if (RightPDF <> nil) and (FSplitRight <> nil) then
    for I := 0 to FSplitRight.ControlCount - 1 do
      if (FSplitRight.Controls[I] is TButton) and
         (TButton(FSplitRight.Controls[I]).Tag = 1) and
         (Pos('Text im rechten PDF suchen', TButton(FSplitRight.Controls[I]).Hint) = 1) then
      begin
        if RightPDF.WorkspaceSidebarVisible then
          TButton(FSplitRight.Controls[I]).Left := Max(FSplitRight.BorderWidth + 2,
            FSplitRight.ClientWidth - TButton(FSplitRight.Controls[I]).Width - FSplitRight.BorderWidth - 4)
        else
          TButton(FSplitRight.Controls[I]).Left := FSplitRight.BorderWidth + 2;
        Break;
      end;
  // Die rechte Bediengruppe als Einheit verschieben; keine verschachtelte
  // Wiederverwendung der Schleifenvariablen I.
  RightPDF := PDFInTab(FSplitRightTab);
  if (RightPDF <> nil) and (FRightPDFOverlay <> nil) and
     (FSplitRight <> nil) then
  begin
    if RightPDF.WorkspaceSidebarVisible then
      FRightPDFOverlay.Left := Max(FSplitRight.BorderWidth + 2,
        FSplitRight.ClientWidth - FRightPDFOverlay.Width -
        FSplitRight.BorderWidth - 4)
    else
      FRightPDFOverlay.Left := FSplitRight.BorderWidth + 2;
    for I := 0 to FRightPDFOverlay.ControlCount - 1 do
      if (FRightPDFOverlay.Controls[I] is TButton) and
         (Pos('Miniaturansicht',
           TButton(FRightPDFOverlay.Controls[I]).Hint) = 1) then
        TButton(FRightPDFOverlay.Controls[I]).Visible :=
          not RightPDF.WorkspaceSidebarVisible;
  end;
end;

procedure TPDFTabsForm.SplitThumbClick(Sender: TObject);
var
  PDF: TPDFBrowserForm;
begin
  PDF := nil;
  if (Sender is TControl) and (TControl(Sender).Tag = 1) then
  begin
    if FSplitRightTab <> nil then PDF := PDFInTab(FSplitRightTab);
    FSplitActiveRight := True;
  end
  else
  begin
    if FSplitLeftTab <> nil then PDF := PDFInTab(FSplitLeftTab);
    FSplitActiveRight := False;
  end;
  UpdateSplitBorders;
  if PDF <> nil then
  begin
    PDF.TogglePageThumbnails;
    if Sender is TButton then
      TButton(Sender).Visible := not PDF.WorkspaceSidebarVisible;
  end;
end;

procedure TPDFTabsForm.SplitPaneClick(Sender: TObject);
begin
  if FSplitActiveRight = (Sender = FSplitRight) then Exit;
  FSplitActiveRight := Sender = FSplitRight;
  UpdateSplitBorders;
  SyncVCLRibbonCommands;
end;

procedure TPDFTabsForm.StopSplit;
var
  L, R: TPDFBrowserForm;
  ReturnTab: TTabSheet;
  I: Integer;
begin
  if FSplitHost = nil then Exit;
  // Die zuletzt aktive Teilansicht wird wieder als volle Registerkarte gezeigt.
  if FSplitActiveRight then
    ReturnTab := FSplitRightTab
  else
    ReturnTab := FSplitLeftTab;

  FAddingPDF := True;
  try
    if FSplitFocusTimer <> nil then FSplitFocusTimer.Enabled := False;
    L := nil;
    R := nil;
    if FSplitLeft <> nil then
      for I := 0 to FSplitLeft.ControlCount - 1 do
        if FSplitLeft.Controls[I] is TPDFBrowserForm then
        begin
          L := TPDFBrowserForm(FSplitLeft.Controls[I]);
          Break;
        end;
    if FSplitRight <> nil then
      for I := 0 to FSplitRight.ControlCount - 1 do
        if FSplitRight.Controls[I] is TPDFBrowserForm then
        begin
          R := TPDFBrowserForm(FSplitRight.Controls[I]);
          Break;
        end;

    if (L <> nil) and (FSplitLeftTab <> nil) then
    begin
      L.Align := alNone;
      L.Parent := FSplitLeftTab;
      L.Align := alClient;
      L.Show;
    end;
    if (R <> nil) and (FSplitRightTab <> nil) then
    begin
      R.Align := alNone;
      R.Parent := FSplitRightTab;
      R.Align := alClient;
      R.Show;
    end;
    // DPI-Autoskalierung beim Umhaengen unterbinden und anschliessend
    // den urspruenglichen Zustand der PDF-Formulare wiederherstellen.
    if L <> nil then L.Scaled := FSplitLeftScaled;
    if R <> nil then R.Scaled := FSplitRightScaled;
    // Die Leisten erst NACH dem Entfernen des Split-Hosts und dem
    // Rueckwechsel auf die volle Tab-Breite wieder sichtbar machen.
    // Sonst berechnet die Toolbar ihre Anordnung mit halber Breite.
    FreeAndNil(FSplitFocusTimer);
    // Das Overlay gehoert Self; vor dem Freigeben des Split-Hosts
    // unbedingt aus dessen Control-Hierarchie herausnehmen.
    if FLeftPDFOverlay <> nil then
    begin
      FLeftPDFOverlay.Visible := False;
      FreeAndNil(FSyncScrollButton);
      FreeAndNil(FSyncZoomButton);
      FLeftPDFOverlay.Width := 2 + 3 * MulDiv(25, CurrentPPI, 96);
      // Der Miniaturbutton wird pro Split neu angelegt, beim Schliessen loeschen.
      for I := FLeftPDFOverlay.ControlCount - 1 downto 0 do
        if (FLeftPDFOverlay.Controls[I] is TButton) and
           ((Pos('Miniaturansicht', TButton(FLeftPDFOverlay.Controls[I]).Hint) = 1) or
          (Pos('Show / hide thumbnails', TButton(FLeftPDFOverlay.Controls[I]).Hint) = 1)) then
          FLeftPDFOverlay.Controls[I].Free;
      FLeftPDFOverlay.Parent := FTabs;
    end;
     FRightPDFOverlay := nil;
     FSyncScrollButton := nil;
     FSyncZoomButton := nil;
     FSyncSampleValid := False;
    FreeAndNil(FSplitHost);
    FSplitLeft := nil;
    FSplitRight := nil;
    FSplitDivider := nil;
    FSplitLeftTab := nil;
    FSplitRightTab := nil;

    // Die Doppelmarkierung ist nach dem Schliessen nicht mehr gueltig.
    FSplitAnchorTab := nil;
    FSplitSelectedTab := nil;
    FSplitShiftTab := -1;
    if (ReturnTab <> nil) and (ReturnTab.PageControl = FTabs) then
      FTabs.ActivePage := ReturnTab;
    FSplitLastSelectedTab := FTabs.ActivePage;
    FTabs.Realign;
    if (L <> nil) and (L.Parent <> nil) then L.Parent.Realign;
    if (R <> nil) and (R.Parent <> nil) then R.Parent.Realign;
    // Die Leisten zuerst wieder einblenden. Ein Layout bei noch
    // ausgeblendeter Navigation berechnet falsche Zeilenpositionen.
    SetSplitPDFToolbars(L, True, FSplitLeftTopBarVisible,
      FSplitLeftNavBarVisible);
    SetSplitPDFToolbars(R, True, FSplitRightTopBarVisible,
      FSplitRightNavBarVisible);
    if (FTabs.ActivePage <> nil) then
    begin
      FTabs.ActivePage.Realign;
      if (ReturnTab <> nil) and (ReturnTab.PageControl = FTabs) then
        for I := 0 to ReturnTab.ControlCount - 1 do
          if ReturnTab.Controls[I] is TPDFBrowserForm then
          begin
            TPDFBrowserForm(ReturnTab.Controls[I]).Align := alClient;
            TPDFBrowserForm(ReturnTab.Controls[I]).Realign;
            TPDFBrowserForm(ReturnTab.Controls[I]).Perform(
              WM_SIZE, SIZE_RESTORED,
              MakeLParam(ReturnTab.ClientWidth, ReturnTab.ClientHeight));
            Break;
          end;
    end;
  finally
    FAddingPDF := False;
  end;
  TFreePDF64PDFiumView.SetGlobalThumbnailSplitMode(False);
  if FSplitViewMenuItem <> nil then
    FSplitViewMenuItem.Checked := False;
  UpdateSplitMenuState;
  FTabs.Realign;
  // Erst nach dem vollstaendigen Rueckbau des Split-Hosts ist die
  // endgueltige Breite bekannt. Beide PDF-Viewer jetzt erneut layouten.
  if L <> nil then L.RefreshToolbarAfterSplit;
  if R <> nil then R.RefreshToolbarAfterSplit;
  FTabs.Invalidate;
end;

// Nur echte PDF-Register duerfen an der Zweifensteransicht teilnehmen.
function IsSplitPDFTab(const ATab: TTabSheet): Boolean;
begin
  Result := (ATab <> nil) and SameText(ExtractFileExt(ATab.Hint), '.pdf');
end;

procedure TPDFTabsForm.StartSplit(ALeft, ARight: TTabSheet);
var L, R: TPDFBrowserForm;
begin
  if (ALeft = nil) or (ARight = nil) or (ALeft = ARight) then Exit;
  if not IsSplitPDFTab(ALeft) or not IsSplitPDFTab(ARight) then Exit;
  StopSplit;
  L := PDFInTab(ALeft);
  R := PDFInTab(ARight);
  if (L = nil) or (R = nil) then Exit;
  TFreePDF64PDFiumView.SetGlobalThumbnailSplitMode(True);
  FSplitLeftScaled := L.Scaled;
  FSplitRightScaled := R.Scaled;
  L.Scaled := False;
  R.Scaled := False;
  FSplitLeftTab := ALeft;
  FSplitRightTab := ARight;
  FSplitAnchorTab := ALeft;
  FSplitSelectedTab := ARight;
  FAddingPDF := True;
  try FTabs.ActivePage := ALeft; finally FAddingPDF := False; end;
  FSplitHost := TPanel.Create(Self);
  FSplitHost.Parent := ALeft;
  FSplitHost.Align := alClient;
  FSplitHost.BevelOuter := bvNone;
  FSplitHost.Caption := '';
  FSplitHost.OnResize := SplitHostResized;
  FSplitLeft := TPanel.Create(Self);
  FSplitLeft.Parent := FSplitHost;
  FSplitLeft.Align := alLeft;
  FSplitLeft.Width := Max(100, FSplitHost.ClientWidth div 2);
  FSplitLeft.BevelOuter := bvNone;
  FSplitLeft.ParentBackground := False;
  FSplitLeft.BorderWidth := 2;
  FSplitLeft.Caption := '';
  FSplitLeft.OnClick := SplitPaneClick;
  FSplitDivider := TSplitter.Create(Self);
  FSplitDivider.Parent := FSplitHost;
  FSplitDivider.Align := alLeft;
  // Sichtbarer, mit der Maus verschiebbarer Mittel-Splitter.
  FSplitDivider.Width := Max(3, MulDiv(3, CurrentPPI, 96));
  FSplitDivider.MinSize := 100;
  FSplitDivider.Cursor := crHSplit;
  FSplitDivider.Beveled := False;
  FSplitDivider.Color := RGB(135, 150, 169);
  FSplitRight := TPanel.Create(Self);
  FSplitRight.Parent := FSplitHost;
  FSplitRight.Align := alClient;
  FSplitRight.BevelOuter := bvNone;
  FSplitRight.ParentBackground := False;
  FSplitRight.BorderWidth := 2;
  FSplitRight.Caption := '';
  FSplitRight.OnClick := SplitPaneClick;
  // Nur die neu angelegten Split-Container initialisieren; keine globale
  // Neuanwendung der Palette beim Wechsel in die Zweifensteransicht.
  if FDesignIndex in [3, 6] then
  begin
    FSplitLeft.Color := RGB(192, 192, 192);
    FSplitRight.Color := RGB(192, 192, 192);
    FSplitHost.BevelOuter := bvRaised;
  end
  else if FDesignIndex = 1 then
  begin
    FSplitLeft.Color := RGB(229, 236, 246);
    FSplitRight.Color := RGB(229, 236, 246);
  end
  else if FDesignIndex = 5 then
  begin
    FSplitLeft.Color := RGB(220, 233, 247);
    FSplitRight.Color := RGB(220, 233, 247);
  end;
  // Die VCL sortiert gleich ausgerichtete Controls nach ihrer Position.
  // Der Splitter muss rechts neben dem linken Panel beginnen, nicht bei x=0.
  FSplitLeft.Left := 0;
  FSplitDivider.Left := FSplitLeft.Width;
  FSplitDivider.Visible := True;
  L.Parent := FSplitLeft;
  L.Align := alClient;
  R.Parent := FSplitRight;
  R.Align := alClient;
   L.Show; R.Show;
   SetSplitPDFToolbars(L, False, FSplitLeftTopBarVisible,
     FSplitLeftNavBarVisible);
   SetSplitPDFToolbars(R, False, FSplitRightTopBarVisible,
     FSplitRightNavBarVisible);
  // Der Teilungsbutton wird ausserhalb der Teilung in die Hauptsymbolleiste
  // umgehaengt. Vor dem Einblenden des linken Overlays zurueckholen,
  // damit das Kontextmenue und die Schliessen-Funktion erhalten bleiben.
  if (FLeftPDFOverlay <> nil) and (FTabSplitButton <> nil) then
  begin
    FTabSplitButton.Parent := FLeftPDFOverlay;
    FTabSplitButton.SetBounds(1, 1,
      MulDiv(25, CurrentPPI, 96), MulDiv(22, CurrentPPI, 96));
    FTabSplitButton.Visible := True;
    FTabSplitButton.BringToFront;
  end;
  // Drei gleich hohe Buttons bilden im linken PDF-Fenster eine Einheit:
  // Ansicht teilen, Textsuche, Miniaturen. Keine weitere Kopfzeile.
  if FLeftPDFOverlay <> nil then
  begin
    FLeftPDFOverlay.Parent := FSplitLeft;
    FLeftPDFOverlay.ParentBackground := False;
    FLeftPDFOverlay.Color := clBtnFace;
    FLeftPDFOverlay.SetBounds(FSplitLeft.BorderWidth + 2,
      FSplitLeft.BorderWidth + 2, 2 + MulDiv(75, CurrentPPI, 96),
      2 + MulDiv(22, CurrentPPI, 96));
    // Nach dem Umhaengen alle Schaltflaechen mit derselben DPI-Basis
    // wie rechts ausrichten. Reparenting kann sonst VCL-Autoskalierung ausloesen.
    FLeftPDFOverlay.SetBounds(FSplitLeft.BorderWidth + 2,
      FSplitLeft.BorderWidth + 2, 2 + 3 * MulDiv(25, CurrentPPI, 96),
      2 + MulDiv(22, CurrentPPI, 96));

    if FTabTextSearchButton <> nil then
      FTabTextSearchButton.SetBounds(1 + MulDiv(25, CurrentPPI, 96), 1,
        MulDiv(25, CurrentPPI, 96), MulDiv(22, CurrentPPI, 96));
    FLeftPDFOverlay.Visible := True;
    FLeftPDFOverlay.BringToFront;
  end;
  // Zwei zuschaltbare Synchronisationsfunktionen, nur in der Zweifensteransicht.
  FSyncScrollButton := TSpeedButton.Create(FLeftPDFOverlay);
  FSyncScrollButton.Parent := FLeftPDFOverlay;
  FSyncScrollButton.SetBounds(1 + 3 * MulDiv(25, CurrentPPI, 96), 1,
    MulDiv(25, CurrentPPI, 96), MulDiv(22, CurrentPPI, 96));
  FSyncScrollButton.Caption := 'S';
  FSyncScrollButton.GroupIndex := 101;
  FSyncScrollButton.AllowAllUp := True;
  FSyncScrollButton.ShowHint := True;
  FSyncScrollButton.OnClick := SplitSyncClick;
  FSyncZoomButton := TSpeedButton.Create(FLeftPDFOverlay);
  FSyncZoomButton.Parent := FLeftPDFOverlay;
  FSyncZoomButton.SetBounds(1 + 4 * MulDiv(25, CurrentPPI, 96), 1,
    MulDiv(25, CurrentPPI, 96), MulDiv(22, CurrentPPI, 96));
  FSyncZoomButton.Caption := 'Z';
  FSyncZoomButton.GroupIndex := 102;
  FSyncZoomButton.AllowAllUp := True;
  FSyncZoomButton.ShowHint := True;
  FSyncZoomButton.OnClick := SplitSyncClick;
  FLeftPDFOverlay.Width := 2 + 5 * MulDiv(25, CurrentPPI, 96);
  FSyncSampleValid := False;
  UpdateSplitSyncButtons;
  // Kleine Overlay-Buttons links oben ueber jedem PDF statt einer
  // durchgehenden Miniatur-Symbolleiste. Sie verbrauchen keine PDF-Hoehe.
  // Dritter Button gehoert in dasselbe Panel wie Teilen und Suche.
  // Gleiche Groesse und identische obere Kante fuer alle drei.
  with TButton.Create(FLeftPDFOverlay) do
  begin
    Parent := FLeftPDFOverlay;
    Align := alNone;
    SetBounds(1 + MulDiv(50, CurrentPPI, 96), 1,
      MulDiv(25, CurrentPPI, 96),
      MulDiv(22, CurrentPPI, 96));
    Caption := '☷';
    Font.Style := [fsBold];
    Hint := 'Miniaturansicht links ein-/ausblenden';
    ShowHint := True;
    Tag := 0;
    OnClick := SplitThumbClick;
    BringToFront;
  end;
   // Rechte Ansicht: dieselbe kompakte Dreiergruppe wie links.
   // Ein gemeinsames Panel verhindert ungleichmaessige Abstaende und
   // Ueberlagerungen mit der Miniatur-Seitenleiste.
   FRightPDFOverlay := TPanel.Create(Self);
   FRightPDFOverlay.Parent := FSplitRight;
   FRightPDFOverlay.Align := alNone;
   FRightPDFOverlay.ParentBackground := False;
   FRightPDFOverlay.Color := clBtnFace;
   FRightPDFOverlay.BevelOuter := bvNone;
   FRightPDFOverlay.Caption := '';
   FRightPDFOverlay.SetBounds(FSplitRight.BorderWidth + 2,
     FSplitRight.BorderWidth + 2, 2 + 2 * MulDiv(25, CurrentPPI, 96),
     2 + MulDiv(22, CurrentPPI, 96));
   with TButton.Create(FRightPDFOverlay) do
   begin
     Parent := FRightPDFOverlay;
     SetBounds(1, 1,
       MulDiv(25, CurrentPPI, 96), MulDiv(22, CurrentPPI, 96));
     Caption := '⌕';
     Hint := 'Text im rechten PDF suchen (Strg+F)';
     ShowHint := True;
     Tag := 1;
     OnClick := LocalSearchMenuClick;
   end;
   with TButton.Create(FRightPDFOverlay) do
   begin
     Parent := FRightPDFOverlay;
     SetBounds(1 + MulDiv(25, CurrentPPI, 96), 1,
       MulDiv(25, CurrentPPI, 96), MulDiv(22, CurrentPPI, 96));
     Caption := '☷';
     Font.Style := [fsBold];
     Hint := 'Miniaturansicht rechts ein-/ausblenden';
     ShowHint := True;
     Tag := 1;
     OnClick := SplitThumbClick;
   end;
   FRightPDFOverlay.BringToFront;
  FSplitActiveRight := False;
  FSplitMouseWasDown := False;
  UpdateSplitBorders;
  RefreshLanguage;
  FSplitHost.BringToFront;
  FSplitHost.Realign;
  // Erst nach dem Layout ist die echte Breite des Tab-Inhalts bekannt.
  // Der linke Bereich belegt genau die halbe Restbreite neben dem Splitter.
  FSplitLeft.Width := Max(100,
    (FSplitHost.ClientWidth - FSplitDivider.Width) div 2);
  FSplitHost.Realign;
  // Explizite Position nach dem finalen Breitenabgleich; keine
  // BringToFront-Aufrufe, die die Align-Reihenfolge veraendern.
  FSplitDivider.Left := FSplitLeft.Left + FSplitLeft.Width;
  FSplitHost.Realign;
  FSplitDivider.Invalidate;
  FSplitFocusTimer := TTimer.Create(Self);
  FSplitFocusTimer.Interval := 25;
  FSplitFocusTimer.OnTimer := SplitFocusTimerTick;
  FSplitFocusTimer.Enabled := True;
  FSplitViewMenuItem.Checked := True;
  UpdateSplitMenuState;
  // Nach Reparenting, Sprachwechsel und finalem Layout die beiden
  // Miniaturansichten erneut schliessen. Ein spaeteres Layout darf
  // insbesondere rechts keinen zuvor gespeicherten Zustand aktivieren.
  TFreePDF64PDFiumView.SetGlobalThumbnailSplitMode(True);
  FTabs.Invalidate;
end;

procedure TPDFTabsForm.UpdateSplitMenuState;
begin

  if FSplitViewMenuItem = nil then Exit;

  // In der Zweifensteransicht nur die beiden relevanten Hauptmenues anzeigen.
  // Beim Verlassen werden die uebrigen Hauptmenues wieder eingeblendet.
  if FHomeMenu <> nil then FHomeMenu.Visible := FSplitHost = nil;
  if FFileMenu <> nil then FFileMenu.Visible := FSplitHost = nil;
  if FEditMenu <> nil then FEditMenu.Visible := FSplitHost = nil;
  if FWorkspaceMenu <> nil then FWorkspaceMenu.Visible := FSplitHost = nil;
  if FOptionsMenu <> nil then
    FOptionsMenu.Visible := FSplitHost = nil;
  if FHelpRootMenuItem <> nil then
    FHelpRootMenuItem.Visible := FSplitHost = nil;
  FSplitViewMenuItem.Visible := True;
  if FVisualCompareMenuItem <> nil then
    FVisualCompareMenuItem.Visible := FSplitHost <> nil;
  if FHomeMenu <> nil then FHomeMenu.Enabled := FSplitHost = nil;
  if FFileMenu <> nil then FFileMenu.Enabled := FSplitHost = nil;
  if FEditMenu <> nil then FEditMenu.Enabled := FSplitHost = nil;
  if FWorkspaceMenu <> nil then FWorkspaceMenu.Enabled := FSplitHost = nil;
  if FOptionsMenu <> nil then FOptionsMenu.Enabled := FSplitHost = nil;
  if FHelpRootMenuItem <> nil then
    FHelpRootMenuItem.Enabled := FSplitHost = nil;
  // Bei Rueckkehr zur normalen Ansicht den bisherigen Zustand der
  // einzelnen Bearbeiten-Funktionen wiederherstellen.
  if FFileMenu <> nil then
    if FFileMenu.Count > 1 then
      FFileMenu.Items[1].Enabled := FSplitHost = nil;
  EditMenuClick(nil);
  // Der visuelle Vergleich ist nur bei aktiver Zweifensteransicht moeglich.
  // Sein Menuezustand darf niemals von der Teilungsfunktion abweichen,
  // wenn diese selbst nicht zur Verfuegung steht.
  if FVisualCompareMenuItem <> nil then
    begin
      FVisualCompareMenuItem.Visible := FSplitHost <> nil;
      FVisualCompareMenuItem.Enabled := (FSplitHost <> nil) and
        FSplitViewMenuItem.Enabled;
    end;

  // Die Registerkartensuche ist in der Zweifensteransicht deaktiviert.
  // StartSplit und StopSplit rufen UpdateSplitMenuState auf, sodass der
  // Zustand beim Eintritt und Verlassen der Teilansicht sofort wechselt.
  if FTabSearchButton <> nil then
    FTabSearchButton.Enabled := (FSplitHost = nil);

  // Die Overlay-Buttons erst bei zwei gewaehlten Tabs einblenden.
  if FLeftPDFOverlay <> nil then
  begin
    if False then
    begin

      FLeftPDFOverlay.Parent := FTabs.ActivePage;

      // Unterhalb der PDF-Werkzeugleisten im grauen Dokumentbereich.


      FLeftPDFOverlay.SetBounds(MulDiv(4, CurrentPPI, 96),
        MulDiv(85, CurrentPPI, 96), 2 + 2 * MulDiv(25, CurrentPPI, 96),
        2 + MulDiv(22, CurrentPPI, 96));
      FTabSplitButton.SetBounds(1, 1, MulDiv(25, CurrentPPI, 96),
        MulDiv(22, CurrentPPI, 96));
      FTabTextSearchButton.SetBounds(1 + MulDiv(25, CurrentPPI, 96), 1,
        MulDiv(25, CurrentPPI, 96), MulDiv(22, CurrentPPI, 96));
    end;

    if (FSplitHost = nil) and (FLeftPDFOverlay.Parent = FTabs.ActivePage) then
      FLeftPDFOverlay.Top := MulDiv(85, CurrentPPI, 96);

    FLeftPDFOverlay.Visible := FSplitHost <> nil;

    if FLeftPDFOverlay.Visible then FLeftPDFOverlay.BringToFront;
  end;
  // Teilungsbutton nur bei zwei markierten Registerkarten in der
  // normalen PDF-Symbolleiste links vor "PDF öffnen" anzeigen.
  if (FTabSplitButton <> nil) and (FTabs.ActivePage <> nil) then
  begin
    // Bei laufender Teilung bleibt die Schaltfläche im linken PDF verfügbar.
    if FSplitHost <> nil then
    begin
      // In der Zweifensteransicht gehört der Teilungsbutton in das
      // linke Overlay, nicht in die Hauptsymbolleiste des PDF-Viewers.
      if FLeftPDFOverlay <> nil then
      begin
        if FTabSplitButton.Parent <> FLeftPDFOverlay then
          FTabSplitButton.Parent := FLeftPDFOverlay;
        FTabSplitButton.SetBounds(1, 1, MulDiv(25, CurrentPPI, 96),
          MulDiv(22, CurrentPPI, 96));
        FTabSplitButton.Visible := True;
        FTabSplitButton.BringToFront;
        FLeftPDFOverlay.Visible := True;
        FLeftPDFOverlay.BringToFront;
      end;
    end
    else if PDFInTab(FTabs.ActivePage) <> nil then
    begin

      PDFInTab(FTabs.ActivePage).PlaceSplitButton(FTabSplitButton,
        (FSplitAnchorTab <> nil) and (FSplitSelectedTab <> nil) and
        (FSplitAnchorTab <> FSplitSelectedTab) and
        (FSplitAnchorTab.PageControl = FTabs) and
        (FSplitSelectedTab.PageControl = FTabs) and
        IsSplitPDFTab(FSplitAnchorTab) and
        IsSplitPDFTab(FSplitSelectedTab));

    end;
  end;
  // Eine bereits offene Teilansicht muss immer wieder schliessbar sein.

  if FTabSplitButton <> nil then
  begin
    FTabSplitButton.Enabled := (FSplitHost <> nil) or
      ((FSplitAnchorTab <> nil) and (FSplitSelectedTab <> nil) and
       (FSplitAnchorTab <> FSplitSelectedTab) and
       (FSplitAnchorTab.PageControl = FTabs) and
       (FSplitSelectedTab.PageControl = FTabs));
  end;

  FSplitViewMenuItem.Enabled := (FSplitHost <> nil) or
    ((FSplitAnchorTab <> nil) and (FSplitSelectedTab <> nil) and
     (FSplitAnchorTab <> FSplitSelectedTab) and
     (FSplitAnchorTab.PageControl = FTabs) and
     (FSplitSelectedTab.PageControl = FTabs));
  // Nach der abschliessenden Aktualisierung der Teilungsfreigabe
  // auch den Vergleichsmenuepunkt synchron halten.
  if FVisualCompareMenuItem <> nil then
    begin
      FVisualCompareMenuItem.Visible := FSplitHost <> nil;
      FVisualCompareMenuItem.Enabled := (FSplitHost <> nil) and
        FSplitViewMenuItem.Enabled;
    end;
  SyncVCLRibbonCommands;
  // VCL kann beim Umschalten der Menuepunkte das native Menue neu aufbauen.
  // Danach die rechtsbuendige Position von "Hilfe" wiederherstellen.
  AlignHelpMenuRight;
end;

procedure TPDFTabsForm.SplitButtonPopup(Sender: TObject);
var
  I: Integer;
begin
  for I := 0 to FSplitButtonPopup.Items.Count - 1 do
    if FSplitButtonPopup.Items[I].Caption <> '-' then
      FSplitButtonPopup.Items[I].Enabled := FSplitHost <> nil;
end;

procedure TPDFTabsForm.SplitPopupCloseLeft(Sender: TObject);
begin
  if FSplitHost = nil then Exit;
  FSplitActiveRight := True;
  StopSplit;
end;

procedure TPDFTabsForm.SplitPopupCloseRight(Sender: TObject);
begin
  if FSplitHost = nil then Exit;
  FSplitActiveRight := False;
  StopSplit;
end;

procedure TPDFTabsForm.SplitPopupSwap(Sender: TObject);
var
  LeftTab, RightTab: TTabSheet;
  WasRight: Boolean;
begin
  if FSplitHost = nil then Exit;
  LeftTab := FSplitLeftTab;
  RightTab := FSplitRightTab;
  WasRight := FSplitActiveRight;
  StopSplit;
  StartSplit(RightTab, LeftTab);
  FSplitActiveRight := not WasRight;
  UpdateSplitBorders;
end;

procedure TPDFTabsForm.ReplaceSplitPane(ANewTab: TTabSheet);
var
  OldTab, LeftTab, RightTab: TTabSheet;
  WasRight: Boolean;
begin
  if not IsSplitPDFTab(ANewTab) then Exit;
  if (FSplitHost = nil) or (ANewTab = nil) or
     (ANewTab.PageControl <> FTabs) then Exit;
  WasRight := FSplitActiveRight;
  LeftTab := FSplitLeftTab;
  RightTab := FSplitRightTab;
  if WasRight then OldTab := RightTab else OldTab := LeftTab;
  if (ANewTab = OldTab) or
     (ANewTab = LeftTab) or (ANewTab = RightTab) then Exit;
  // Rueckhaengen verhindert verwaiste PDF-Fenster beim Austausch.
  StopSplit;
  if WasRight then RightTab := ANewTab else LeftTab := ANewTab;
  StartSplit(LeftTab, RightTab);
  FSplitActiveRight := WasRight;
  UpdateSplitBorders;
end;

procedure TPDFTabsForm.SplitMenuClick(Sender: TObject);
begin
  if FSplitHost <> nil then
    StopSplit
  else if (FSplitAnchorTab <> nil) and (FSplitSelectedTab <> nil) and
          (FSplitAnchorTab.PageControl = FTabs) and
          (FSplitSelectedTab.PageControl = FTabs) and
          (FSplitAnchorTab <> FSplitSelectedTab) and
          IsSplitPDFTab(FSplitAnchorTab) and
          IsSplitPDFTab(FSplitSelectedTab) then
    StartSplit(FSplitAnchorTab, FSplitSelectedTab);
end;

procedure TPDFTabsForm.BeginMultiPDFLoad;
begin
  if FMultiPDFLoadDepth = 0 then
  begin
    FMultiPDFLastPDF := nil;
    FMultiPDFRecentPending := False;
    HideAllAttachmentWindows;
  end;
  Inc(FMultiPDFLoadDepth);
end;

procedure TPDFTabsForm.EndMultiPDFLoad;
var
  PDF: TPDFBrowserForm;
begin
  if FMultiPDFLoadDepth <= 0 then Exit;
  Dec(FMultiPDFLoadDepth);
  if FMultiPDFLoadDepth <> 0 then Exit;
  PDF := FMultiPDFLastPDF;
  FMultiPDFLastPDF := nil;
  // Erst den Ziel-Tab wählen, dann die Oberfläche einmal aktualisieren.
  // Die endgültige Dokumentfläche muss vor dem ersten Rendern feststehen.
  try
    FMultiPDFLayoutPending := True;
    try
      if PDF <> nil then
        ActivatePDF(PDF, False);
      // Sichtbarkeit und Ribbon-Hoehe gemeinsam ausrichten.
      if (FWelcomePanel <> nil) and FWelcomePanel.Visible and
         (FTabs.PageCount > 0) then
      begin
        EditMenuClick(nil);
        UpdateWelcomeView;
      end
      else
      begin
        DisableAlign;
        try
          EditMenuClick(nil);
          UpdateWelcomeView;
        finally
          EnableAlign;
        end;
      end;
    finally
      FMultiPDFLayoutPending := False;
    end;
    UpdateEmptyTabStrip;
    if FTabCountBadge <> nil then FTabCountBadge.Invalidate;
    if PDF = nil then Exit;
    if PDF.IsBasicImage and (FVCLRibbon <> nil) and
       (FVCLRibbon.ActiveTabIndex <> 1) then
      FVCLRibbon.SelectTab(1);
    if not Visible then Show;
    PDF.Show;
    if not PDF.PDFNavigationSucceeded then
    begin
      PDF.RequestPDFLoadFast;
      // Der Hintergrundauftrag kann nach dem finalen Layout sofort starten.
      // Der vorhandene Timer bleibt fuer Uebernahme und Fallback erhalten.
      PDF.RefreshActiveTabPDF;
    end;
  finally
    // Den Verlauf erst nach der Ladeanforderung einmal speichern.
    if FMultiPDFRecentPending then
    begin
      FMultiPDFRecentPending := False;
      SaveRecentPDFs;
    end;
  end;
end;

procedure TPDFTabsForm.FinishStartupDocumentOpen;
begin
  FStartupDocumentPending := False;
  if (FTabs <> nil) and (FTabs.PageCount = 0) then
    UpdateWelcomeView;
end;

function TPDFTabsForm.ThumbDropOnTab(Sender: TObject; const P: TPoint;
  const Pages: TArray<Integer>): Boolean;
var
  Local: TPoint;
  Index, Choice: Integer;
  Dest: TPDFBrowserForm;
  Source: TFreePDF64PDFiumView;
  Msg: string;
begin
  Result := False;
  if not (Sender is TFreePDF64PDFiumView) or (FTabs = nil) then Exit;
  Local := FTabs.ScreenToClient(P);
  if not PtInRect(FTabs.ClientRect, Local) then Exit;
  Index := FTabs.IndexOfTabAt(Local.X, Local.Y);
  if (Index < 0) or (Index >= FTabs.PageCount) then Exit;
  Result := True;
  Source := TFreePDF64PDFiumView(Sender);
  Dest := PDFInTab(FTabs.Pages[Index]);
  if (Dest = nil) or (Dest.PDFiumView = Source) then Exit;
  if Dest.IsBasicImage or not Dest.PDFNavigationSucceeded or (Dest.PDFiumView = nil) then
  begin
    PDFModernMessageDlg(ViewerUpdateText(PDFLanguage = 'en', 'Open the destination PDF fully first.', 'Bitte öffnen Sie zuerst die Ziel-PDF vollständig.'), mtInformation, [mbOK], 0);
    Exit;
  end;
  if PDFLanguage = 'en' then
    Msg := Format('Transfer %d page(s) to %s?%sYes = copy, No = move, Cancel = no change.',
      [Length(Pages), ExtractFileName(Dest.PDFFileName), sLineBreak])
  else
    Msg := Format('%d Seite(n) nach %s übertragen?%sJa = kopieren, Nein = verschieben, Abbrechen = keine Änderung.',
      [Length(Pages), ExtractFileName(Dest.PDFFileName), sLineBreak]);
  Choice := PDFModernMessageDlg(Msg, mtConfirmation, [mbYes, mbNo, mbCancel], 0);
  if not (Choice in [mrYes, mrNo]) then Exit;
  if Choice = mrNo then
    if PDFModernMessageDlg(ViewerUpdateText(PDFLanguage = 'en',
      'Move pages and remove them from the source document?',
      'Seiten verschieben und aus dem Quelldokument entfernen?'),
      mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  try
    Source.TransferPagesTo(Dest.PDFiumView, Pages, Choice = mrNo);
    if FSplitHost = nil then ActivatePDF(Dest, True);
  except
    on E: Exception do PDFModernMessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

procedure TPDFTabsForm.AddPDF(APDF: TPDFBrowserForm);
var
  Tab: TTabSheet;
  Wnd: HWND;
  LockTabRedraw: Boolean;
begin
  if APDF = nil then Exit;
  APDF.OnThumbDrop := ThumbDropOnTab;
  // Beim Sammelimport wurden vorhandene Anlagenfenster bereits verborgen.
  if FMultiPDFLoadDepth = 0 then
    HideAllAttachmentWindows;
  // Die komplette synchrone Einbettung einschliesslich der ersten
  // PDF-Initialisierung atomar zeichnen. Eine Sperre nur um APDF.Show
  // ist zu kurz: ActivePage und RequestPDFLoad loesen weitere
  // Toolbar-Reflows aus, die sonst als Zwischenzeile sichtbar werden.
  // Nur die Registerkarten gegen Zwischenzeichnungen sperren.
  // Das Hauptfenster darf nicht mit WM_SETREDRAW behandelt werden:
  // sonst kann Windows das Taskleistensymbol grau darstellen.
  if (FDefaultZoom = -4) and not FRestoringLastSession then
    RememberLastZoom(PDFInTab(FTabs.ActivePage));
  LockTabRedraw := FTabs.Visible;
  if LockTabRedraw then
    SendMessage(FTabs.Handle, WM_SETREDRAW, 0, 0);
  try
    Tab := TTabSheet.Create(FTabs);
  Tab.DoubleBuffered := True;
  Tab.ControlStyle := Tab.ControlStyle + [csOpaque];
  Tab.PageControl := FTabs;
  Tab.DoubleBuffered := True;
  Tab.Caption := ExtractFileName(APDF.PDFFileName);
  RememberRecentPDF(APDF.PDFFileName);
  Tab.Hint := APDF.PDFFileName;
  Tab.ShowHint := False; // Kein geerbter Dateipfad-Hint im PDF-Inhaltsbereich
  // Jeder Oeffnungsweg (auch die DPR und FreePDF64) erhaelt den Such-Handler.
  if FDefaultZoom = -4 then APDF.InitialZoomChoice := FLastPDFZoom
  else APDF.InitialZoomChoice := FDefaultZoom;
  APDF.InitialLayoutChoice := FDefaultLayout;
  APDF.OnGlobalSearch := GlobalSearchClick;
  APDF.OnOpenPDF := OpenPDFClick;
  APDF.OnOpenWorkspaces := OpenWorkspaceClick;
  APDF.OnSaveWorkspace := SaveWorkspaceClick;
  APDF.TabbedPDFMode := True;
  APDF.BorderStyle := bsNone;
  APDF.Parent := Tab;
  APDF.Align := alClient;
  APDF.DisableAlign;
  try
    APDF.ApplyToolbarDesign(FDesignIndex);
    // Designwechsel darf die ausgeblendeten alten Navigationsleisten nicht zeigen.
    APDF.ApplyRibbonNavigationLayout;
  finally
    APDF.EnableAlign;
  end;
  // Lazy Loading: Alle Register anlegen, aber ausschliesslich das
  // jeweils aktive PDF initialisieren. Kein unsichtbarer Erst-Tab-Start.
  FAddingPDF := True;
  try
    if FMultiPDFLoadDepth = 0 then
      FTabs.ActivePage := Tab
    else
      FMultiPDFLastPDF := APDF;
  finally
    FAddingPDF := False;
  end;
  if FLeftPDFOverlay <> nil then
  begin
    FLeftPDFOverlay.Parent := Tab;
    FLeftPDFOverlay.SetBounds(MulDiv(4, CurrentPPI, 96),
      MulDiv(85, CurrentPPI, 96), MulDiv(79, CurrentPPI, 96),
      MulDiv(24, CurrentPPI, 96));
    FLeftPDFOverlay.Visible := False;
    FLeftPDFOverlay.BringToFront;
  end;
  // Erst jetzt sind Registerkarte und PDF-Formular vollständig zugeordnet.
  // Insbesondere beim Öffnen mehrerer PDFs aus FreePDF64 muss die
  // globale Suche sofort aktiviert werden, ohne vorherigen Tabwechsel.
  UpdateTabCount;
  if (FMultiPDFLoadDepth = 0) and APDF.IsBasicImage and
     (FVCLRibbon <> nil) and (FVCLRibbon.ActiveTabIndex <> 1) then
    FVCLRibbon.SelectTab(1);
  if (FMultiPDFLoadDepth = 0) and not Visible then
    Show;

  // Endgueltige Breite vor dem ersten sichtbaren Zeichnen festlegen.
  if FMultiPDFLoadDepth = 0 then
    APDF.Show;
  // Die automatische VCL-Ausrichtung genuegt; zusaetzliche Realign-
  // Durchlaeufe zeichnen die Symbolleiste unnoetig mehrfach.
  // Das erste PDF explizit anfordern: ein Tabwechsel-Ereignis
  // wird beim erstmaligen Anlegen nicht immer ausgeloest.

  if FMultiPDFLoadDepth = 0 then
    APDF.RequestPDFLoad;

  FFirstPDFInitialized := True;
  FDeferredActivePDF := nil;
  FActivationTimer.Enabled := False;

  if FMultiPDFLoadDepth = 0 then
    PostMessage(Handle, WM_APP + 193, 0, 0);

  if Assigned(PDFTabAttachmentsInitializer) then
    PDFTabAttachmentsInitializer(APDF.PDFFileName, APDF);
  // Auch ein waehrend der PDF-Initialisierung erzeugtes Anlagenfenster
  // soll erst durch einen ausdruecklichen Klick sichtbar werden.
  if FMultiPDFLoadDepth = 0 then
    HideAllAttachmentWindows
  else
  begin
    // Nur das neu hinzugekommene Fenster pruefen, nicht alle Tabs.
    Wnd := APDF.AttachmentWindowHandle;
    if IsWindow(Wnd) then
    begin
      ShowWindow(Wnd, SW_HIDE);
      SetWindowPos(Wnd, HWND_NOTOPMOST, 0, 0, 0, 0,
        SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
    end;
  end;


  if FMultiPDFLoadDepth = 0 then
    APDF.UpdateAttachmentWindowPosition;

  // Bei nur einer PDF darf das Fenster nicht ausserhalb des Monitors
  // verbleiben. Die erste Registerkarte ist bereits eingebettet und
  // sichtbar; fuer sie ist kein Registerwechsel abzuwarten.
  if (FTabs.PageCount = 1) and FInitialWindowOffscreen then
  begin
    FActivationTimer.Enabled := False;
    FDeferredActivePDF := nil;

    RestoreInitialWindow;

  end;
  finally
    if LockTabRedraw then
    begin
      SendMessage(FTabs.Handle, WM_SETREDRAW, 1, 0);
      if FMultiPDFLoadDepth = 0 then FTabs.Invalidate;
    end;
  end;
end;

procedure TPDFTabsForm.AddAttachmentPDF(APDF: TPDFBrowserForm; ASource: TPDFBrowserForm);
var
  SourceIndex: Integer;
begin
  SourceIndex := -1;
  if (ASource <> nil) and (ASource.Parent is TTabSheet) then
    if TTabSheet(ASource.Parent).PageControl = FTabs then
      SourceIndex := TTabSheet(ASource.Parent).PageIndex;
  AddPDF(APDF);
  if (SourceIndex >= 0) and (APDF.Parent is TTabSheet) then
  begin
    TTabSheet(APDF.Parent).PageIndex := SourceIndex + 1;
    UpdateEmptyTabStrip;
  end;
end;

procedure TPDFTabsForm.ActivatePDF(APDF: TPDFBrowserForm; APostLoad: Boolean);
begin
  if (APDF = nil) or not (APDF.Parent is TTabSheet) or
     (TTabSheet(APDF.Parent).PageControl <> FTabs) then Exit;
  FActivationTimer.Enabled := False;
  FDeferredActivePDF := nil;
  FFirstPDFInitialized := True;
  FAddingPDF := True;
  try
    FTabs.ActivePage := TTabSheet(APDF.Parent);
  finally
    FAddingPDF := False;
  end;
  if APostLoad then
    PostMessage(Handle, WM_APP + 193, 0, 0);
end;

procedure TPDFTabsForm.HideAllAttachmentWindows;
var
  I, J: Integer;
  Tab: TTabSheet;
  Wnd: HWND;
begin
  if FTabs = nil then Exit;
  for I := 0 to FTabs.PageCount - 1 do
  begin
    Tab := FTabs.Pages[I];
    for J := 0 to Tab.ControlCount - 1 do
      if Tab.Controls[J] is TPDFBrowserForm then
      begin
        Wnd := TPDFBrowserForm(Tab.Controls[J]).AttachmentWindowHandle;
        if IsWindow(Wnd) then
        begin
          ShowWindow(Wnd, SW_HIDE);
          SetWindowPos(Wnd, HWND_NOTOPMOST, 0, 0, 0, 0,
            SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
        end;
      end;
  end;
end;


procedure TPDFTabsForm.RefreshAttachmentPositions;
var
  I, J: Integer;
  Tab: TTabSheet;
begin
  if FTabs = nil then Exit;
  for I := 0 to FTabs.PageCount - 1 do
  begin
    Tab := FTabs.Pages[I];
    for J := 0 to Tab.ControlCount - 1 do
      if Tab.Controls[J] is TPDFBrowserForm then
      begin
        if Tab <> FTabs.ActivePage then
        begin
          // Die Anlagenliste gehoert zur vorherigen PDF und darf nicht
          // ueber der neu aktivierten Registerkarte sichtbar bleiben.
          if IsWindow(TPDFBrowserForm(Tab.Controls[J]).AttachmentWindowHandle) then
          begin
            ShowWindow(TPDFBrowserForm(Tab.Controls[J]).AttachmentWindowHandle,
              SW_HIDE);
            SetWindowPos(
              TPDFBrowserForm(Tab.Controls[J]).AttachmentWindowHandle,
              HWND_NOTOPMOST, 0, 0, 0, 0,
              SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
          end;
        end
        else
        begin

          TPDFBrowserForm(Tab.Controls[J]).RefreshActiveTabPDF;

          TPDFBrowserForm(Tab.Controls[J]).UpdateAttachmentWindowPosition;

        end;
      end;
  end;
end;

procedure TPDFTabsForm.ReloadActivePDFClick(Sender: TObject);
var
  Tab: TTabSheet;
  I: Integer;
begin
  if FTabs = nil then Exit;
  Tab := FTabs.ActivePage;
  if Tab = nil then Exit;
  for I := 0 to Tab.ControlCount - 1 do
    if Tab.Controls[I] is TPDFBrowserForm then
    begin
      TPDFBrowserForm(Tab.Controls[I]).ReloadCurrentPDF;
      Break;
    end;
end;

// Bildtyp anhand der Registerkarten-Metadaten bestimmen.
// Nicht die PDFFileName-Eigenschaft einer eventuell gerade wechselnden
// BrowserForm abfragen (Fehlerpfad LoadSelectedPDF/IsBasicImage).
function IsImageTabFile(const ATab: TTabSheet): Boolean;
var
  Ext: string;
begin
  Result := False;
  if ATab = nil then Exit;
  Ext := LowerCase(ExtractFileExt(ATab.Hint));
  Result := (Ext = '.jpg') or (Ext = '.jpeg') or
    (Ext = '.png') or (Ext = '.bmp') or (Ext = '.tif') or (Ext = '.tiff');
end;

procedure TPDFTabsForm.LoadSelectedPDF;
var
  I: Integer;
  Tab: TTabSheet;
begin
  if FAddingPDF or (FMultiPDFLoadDepth > 0) or (FTabs = nil) then Exit;
  Tab := FTabs.ActivePage;
  if Tab = nil then Exit;
  for I := 0 to Tab.ControlCount - 1 do
    if Tab.Controls[I] is TPDFBrowserForm then
    begin
      if IsImageTabFile(Tab) then
      begin
        if not TPDFBrowserForm(Tab.Controls[I]).Visible then
          TPDFBrowserForm(Tab.Controls[I]).Show;
        Exit;
      end;
      // Ein bisher inaktiver Tab kann noch unsichtbar sein. Der
      // Ladetimer wartet auf einen sichtbaren PDF-Browser.
      TPDFBrowserForm(Tab.Controls[I]).Show;
      if not TPDFBrowserForm(Tab.Controls[I]).PDFNavigationSucceeded then
        TPDFBrowserForm(Tab.Controls[I]).RequestPDFLoadFast;
      Break;
    end;
end;

function TPDFTabsForm.TabCloseRect(AIndex: Integer): TRect;
var
  R: TRect;
  Size, Padding: Integer;
begin
  Result := System.Types.Rect(0, 0, 0, 0);
  if (FTabs = nil) or (AIndex < 0) or (AIndex >= FTabs.PageCount) then Exit;
  R := FTabs.TabRect(AIndex);
  // Chrome-aehnliche 18px Klickflaeche, skaliert mit Monitor-DPI.
  Size := Max(18, MulDiv(18, CurrentPPI, 96));
  Padding := Max(5, MulDiv(6, CurrentPPI, 96));
  Result := System.Types.Rect(R.Right - Padding - Size,
    R.Top + (R.Bottom - R.Top - Size) div 2,
    R.Right - Padding,
    R.Top + (R.Bottom - R.Top - Size) div 2 + Size);
end;

procedure TPDFTabsForm.CloseTabAt(AIndex: Integer);
begin
  if FTabCloseInProgress then Exit;
  // Der Splitter gehoert ausschliesslich zur Zweifensteransicht.
  // Beim normalen Tab-Schliessen keine Split-Controls anfassen.
  if FSplitHost <> nil then
    StopSplit;
  if (AIndex < 0) or (AIndex >= FTabs.PageCount) then
  begin
    FCloseRestoreTab := nil;
    Exit;
  end;
  // Das X wird im WindowProc abgefangen, ohne den Zieltab zu aktivieren.
  try
    // Beim Schliessen eines noch nie angezeigten Tabs keine PDF-Ladung
    // durch den rein technischen Wechsel der aktiven Registerkarte ausloesen.
    // Die zu schliessende Registerkarte NICHT aktivieren: Bei noch nicht
    // geladenen PDFs kann der native Seitenwechsel eine Initialisierung
    // ausloesen, die mit der anschliessenden Freigabe kollidiert.
    FCloseTargetTab := FTabs.Pages[AIndex];
    try
      CloseActive(Self); // vorhandene Sicherheitsabfrage beibehalten
    finally
      FCloseTargetTab := nil;
    end;
  finally
    FCloseRestoreTab := nil;
  end;
end;

procedure TPDFTabsForm.TabMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin

  if Button = mbLeft then
  begin
    if FDragIgnoreUp then
    begin
      FDragIgnoreUp := False;
      Exit;
    end;
    if (ssShift in Shift) and (FSplitShiftTab >= 0) then
    begin
      if (FSplitAnchorTab <> nil) and
         (FSplitShiftTab < FTabs.PageCount) and
         (FSplitAnchorTab <> FTabs.Pages[FSplitShiftTab]) then
      begin
        if not IsSplitPDFTab(FSplitAnchorTab) or
           not IsSplitPDFTab(FTabs.Pages[FSplitShiftTab]) then
        begin
          FSplitShiftTab := -1;
          Exit;
        end;
        FSplitSelectedTab := FTabs.Pages[FSplitShiftTab];
        UpdateSplitMenuState;
        FTabs.Invalidate;
      end;
      FSplitShiftTab := -1;
      FCloseRestoreTab := nil;
      Exit;
    end;
    if FDraggingTab then
    begin
      FDragMouseX := X;
      DragTabTick(nil);
      FinishTabDrag(True);
      FCloseRestoreTab := nil;
      Exit;
    end;
    FDragTabIndex := -1;
    FDraggingTab := False;
    FCloseRestoreTab := nil;
    PostMessage(Handle, WM_APP + 193, 0, 0);
  end;
end;

procedure TPDFTabsForm.SplitHostResized(Sender: TObject);
var
  NewLeftWidth: Integer;
begin
  // Bei jeder Aenderung der Hostbreite die beiden PDF-Bereiche gleich breit
  // halten. Ein manuelles Verschieben des Splitters loest dieses Ereignis
  // nicht aus und bleibt daher bis zur naechsten Fenstergroessenaenderung erhalten.
  if (FSplitHost = nil) or (FSplitLeft = nil) or
     (FSplitDivider = nil) or (FSplitRight = nil) then Exit;
  NewLeftWidth := (FSplitHost.ClientWidth - FSplitDivider.Width) div 2;
  if NewLeftWidth < FSplitDivider.MinSize then Exit;
  if FSplitHost.ClientWidth - FSplitDivider.Width - NewLeftWidth <
     FSplitDivider.MinSize then Exit;
  if FSplitLeft.Width <> NewLeftWidth then
    FSplitLeft.Width := NewLeftWidth;
end;

procedure TPDFTabsForm.TabsResized(Sender: TObject);
begin
  // UpdateEmptyTabStrip positioniert die Aktionsbuttons bereits.
  UpdateEmptyTabStrip;
end;

procedure TPDFTabsForm.TabArrowClick(Sender: TObject);
var
  NewIndex: Integer;
begin
  if (FTabs = nil) or (FTabs.PageCount = 0) then Exit;

  // Der Wechsel loest TabsChange aus; dort erfolgt die PDF-Aktivierung.
  if Sender = FTabNextButton then
    NewIndex := Max(0, FTabs.ActivePageIndex - 1)
  else
    NewIndex := Min(FTabs.PageCount - 1, FTabs.ActivePageIndex + 1);

  if NewIndex = FTabs.ActivePageIndex then Exit;
  FTabs.ActivePageIndex := NewIndex;
  FTabs.Invalidate;
  // TabsChange fordert die PDF-Ladung bereits an. Kein zweiter Aufruf
  // waehrend der asynchronen Initialisierung durch die Pfeilnavigation.
  // Bei nativer Pfeilnavigation wird OnChange nicht in jedem Fall
  // erneut ausgeloest. Sicherstellen, dass die neue Seite geprueft wird.
  if (FTabFitTimer <> nil) and
     (FTabFitPendingPage <> FTabs.ActivePage) then
  begin
    FTabFitTimer.Enabled := False;
    FTabFitPendingPage := FTabs.ActivePage;
    FTabFitRetryCount := 0;
    FTabFitTimer.Enabled := True;
  end;
  // Nach dem VCL-Registerwechsel erneut im Nachrichtenzyklus pruefen.
  // Zu diesem Zeitpunkt ist auch das TabSheet sichtbar und bemessen.
  PostMessage(Handle, WM_APP + 193, 0, 0);
  RefreshAttachmentPositions;
  UpdateTabCount;
end;

procedure TPDFTabsForm.PositionTabActions;
var
  NeedArrows: Boolean;
  ArrowWidth, BarHeight, TopOffset, CountWidth, SearchWidth: Integer;
  NativeScroll: HWND;
  TabRect: TRect;
begin
  if (FMultiPDFLoadDepth > 0) or FMultiPDFLayoutPending or
     FPreparingDocumentView or
     (FTabActionsPanel = nil) or (FTabs = nil) then Exit;
  // Alle Abmessungen DPI-skaliert; kein ungenutzter Zwischenraum.
  ArrowWidth := MulDiv(21, CurrentPPI, 96);
  CountWidth := MulDiv(30, CurrentPPI, 96);
  SearchWidth := MulDiv(30, CurrentPPI, 96);
  NeedArrows := (FTabs.PageCount > 0) and
    (Int64(FTabs.PageCount) * MulDiv(120, CurrentPPI, 96) >
     Max(1, FTabs.ClientWidth - CountWidth - SearchWidth - MulDiv(8, CurrentPPI, 96)));
  FTabPrevButton.Visible := True;
  FTabNextButton.Visible := True;
  FTabPrevButton.Width := ArrowWidth;
  FTabNextButton.Width := ArrowWidth;
  FTabSearchButton.Width := SearchWidth;
  FTabActionsPanel.Width := CountWidth + SearchWidth + 2 * ArrowWidth;
  BarHeight := MulDiv(22, CurrentPPI, 96);
  TopOffset := MulDiv(2, CurrentPPI, 96);
  if FTabs.HandleAllocated and (FTabs.PageCount > 0) then
    if SendMessage(FTabs.Handle, TCM_GETITEMRECT, 0, LPARAM(@TabRect)) <> 0 then
    begin
      TopOffset := FTabs.Top + TabRect.Top;
      BarHeight := Max(1, TabRect.Bottom - TabRect.Top);
    end;
  if FEmptyTabStrip <> nil then
    FTabActionsPanel.Color := FEmptyTabStrip.Color;
  // Die Aktionsleiste ist ein Geschwister des TPageControl, damit das
  // native UpDown-Kindfenster sie nicht ueberzeichnen kann.
  // Keinesfalls alRight: das wuerde eine Spalte ueber die gesamte
  // Fensterhoehe reservieren und die PDF-Anzeige schmaler machen.
  // Die Bedienelemente liegen nur in der Kopfzeile des TabHosts.
  FTabActionsPanel.Align := alNone;
  FTabActionsPanel.SetBounds(
    Max(0, FTabActionsPanel.Parent.ClientWidth - FTabActionsPanel.Width),
    TopOffset, FTabActionsPanel.Width, BarHeight);
  // Die nativen Windows-Scrollpfeile nicht zusaetzlich anzeigen.
  // Scrollen erfolgt ueber die eigenen Schaltflaechen.
  if FTabs.HandleAllocated then
  begin
    NativeScroll := FindWindowEx(FTabs.Handle, 0, 'msctls_updown32', nil);
    if NativeScroll <> 0 then
      ShowWindow(NativeScroll, SW_HIDE);
  end;
  FTabActionsPanel.Visible := True;
  FTabActionsPanel.BringToFront;
  // Pfeilschaltflaechen bleiben auch an den Tab-Grenzen anklickbar.
  // TabArrowClick verhindert bereits einen Wechsel ausserhalb des Bereichs.
  FTabNextButton.Enabled := True;
  FTabPrevButton.Enabled := True;
end;

procedure TPDFTabsForm.UpdateEmptyTabStrip;
var
  R: TRect;
  LeftEdge, StripHeight: Integer;
  AvailableWidth, MaxTabWidth, NewTabWidth: Integer;
  ActionWidth, SafetyGap: Integer;
begin
  if (FMultiPDFLoadDepth > 0) or FMultiPDFLayoutPending or
     FPreparingDocumentView or
     (FTabs = nil) or (FEmptyTabStrip = nil) or FUpdatingTabLayout then Exit;
  FUpdatingTabLayout := True;
  try
    // Die Gesamtbreite der Tabs begrenzen, damit die Aktionsbuttons frei bleiben.
    SafetyGap := MulDiv(8, CurrentPPI, 96);
    ActionWidth := MulDiv(102, CurrentPPI, 96);
    AvailableWidth := Max(1, FTabs.ClientWidth - ActionWidth - SafetyGap);
    if FTabs.PageCount > 0 then
    begin
      MaxTabWidth := MulDiv(260, CurrentPPI, 96);
      // Auch bei vielen PDFs auf die verfuegbare Breite begrenzen.
      // Dadurch gibt es weder eine zusaetzliche Zeile/Spalte noch
      // verdeckte Tabs unter Pfeilen, Zaehler oder Suchbutton.
      NewTabWidth := Max(1, Min(MaxTabWidth,
        (AvailableWidth - MulDiv(4, CurrentPPI, 96)) div FTabs.PageCount));
      // Natives Fenster bei geänderter Registerkartenanzahl erhalten.
      // TabWidth einmal setzen, um den Steuerelementstil mit fester Breite festzulegen.
      if FTabs.TabWidth = 0 then
        FTabs.TabWidth := NewTabWidth
      else if SendMessage(FTabs.Handle, TCM_GETITEMRECT, 0, LPARAM(@R)) <> 0 then
      begin
        if (R.Right - R.Left <> NewTabWidth) and (R.Bottom > R.Top) then
          SendMessage(FTabs.Handle, TCM_SETITEMSIZE, 0,
            LPARAM(MakeLParam(NewTabWidth, R.Bottom - R.Top)));
      end;
    end;
  StripHeight := MulDiv(28, CurrentPPI, 96);
  LeftEdge := 0;
  if FTabs.PageCount > 0 then
  begin
    if SendMessage(FTabs.Handle, TCM_GETITEMRECT,
      WPARAM(FTabs.PageCount - 1), LPARAM(@R)) <> 0 then
    begin
      LeftEdge := R.Right + 1;
      StripHeight := R.Bottom;
    end;
  end;
  if StripHeight < 1 then Exit;
  PositionTabActions;

  // Bei zu vielen Registerkarten blendet Windows rechts die beiden
  // Navigationspfeile ein. Das Overlay darf diese nicht ueberdecken.
  // Sobald die letzte Registerkarte den rechten Rand erreicht oder
  // darueber hinausreicht, den freien Streifen ganz ausblenden.
  if (FTabs.PageCount > 0) and
     (LeftEdge >= FTabs.ClientWidth - ActionWidth - SafetyGap) then
  begin
    FEmptyTabStrip.Visible := False;
    Exit;
  end;

  FEmptyTabStrip.SetBounds(LeftEdge, 0,
    Max(0, FTabs.ClientWidth - LeftEdge - ActionWidth), StripHeight);
  FEmptyTabStrip.Visible := FEmptyTabStrip.Width > 0;
  if FEmptyTabStrip.Visible then
    FEmptyTabStrip.BringToFront;
  PositionTabActions;
  finally
    FUpdatingTabLayout := False;
  end;
end;

procedure TPDFTabsForm.EmptyTabStripMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  P: TPoint;
begin
  if Button <> mbRight then Exit;
  P := FEmptyTabStrip.ClientToScreen(Point(X, Y));
  FTabContextMenu.Popup(P.X, P.Y);
end;

procedure TPDFTabsForm.TabsWindowProc(var Msg: TMessage);
var
  P: TPoint;
  LocalP: TPoint;
  TabStripBottom: Integer;
  TabRect: TRect;
  CloseIndex: Integer;
  PaintDC: HDC;
  GapBrush: HBRUSH;
  GapRect, NextRect: TRect;
  I, GapWidth: Integer;
  GapColor: TColor;
  StripRegion, BodyRegion: HRGN;
  BodyRect: TRect;
  Diameter, StripBottom: Integer;
  DragBounds, UpdateBounds: TRect;
  PS: TPaintStruct;
begin
  // Animationsbilder einmalig zeichnen, ohne darunterliegende native Registerkartendarstellung.
  if FDraggingTab and (Msg.Msg = WM_PAINT) then
  begin
    DragBounds := TabDragBounds;
    if Winapi.Windows.GetUpdateRect(FTabs.Handle, @UpdateBounds, False) and
       (UpdateBounds.Left >= DragBounds.Left) and
       (UpdateBounds.Top >= DragBounds.Top) and
       (UpdateBounds.Right <= DragBounds.Right) and
       (UpdateBounds.Bottom <= DragBounds.Bottom) then
    begin
      PaintDC := Winapi.Windows.BeginPaint(FTabs.Handle, PS);
      try
        if PaintDC <> 0 then PaintTabDrag(PaintDC);
      finally
        Winapi.Windows.EndPaint(FTabs.Handle, PS);
      end;
      Msg.Result := 0;
      Exit;
    end;
  end;
  if Msg.Msg = WM_LBUTTONDOWN then FDragIgnoreUp := False;
  if FDraggingTab and (Msg.Msg = WM_LBUTTONUP) then
  begin
    FDragMouseX := SmallInt(LOWORD(Msg.LParam));
    DragTabTick(nil);
    FinishTabDrag(True);
    FCloseRestoreTab := nil;
    FOriginalTabsWindowProc(Msg);
    Exit;
  end;
  if FDraggingTab and ((Msg.Msg = WM_CANCELMODE) or
     ((Msg.Msg = WM_CAPTURECHANGED) and (HWND(Msg.LParam) <> FTabs.Handle))) then
    FinishTabDrag(False);
  // WM_MOUSELEAVE fuer das native TabControl explizit anfordern.
  // Das VCL-OnMouseLeave kommt bei TPageControl je nach Mausbewegung,
  // Kindfenster und Windows-Version nicht zuverlaessig an. Ohne diese
  // Nachricht kann unser eigener THintWindow am Mauszeiger stehenbleiben.
  if Msg.Msg = WM_MOUSEMOVE then
  begin
    if not FTrackingTabsMouseLeave then
    begin
      var TrackInfo: TTrackMouseEvent;
      TrackInfo.cbSize := SizeOf(TrackInfo);
      TrackInfo.dwFlags := TME_LEAVE;
      TrackInfo.hwndTrack := FTabs.Handle;
      TrackInfo.dwHoverTime := HOVER_DEFAULT;
      if TrackMouseEvent(TrackInfo) then
        FTrackingTabsMouseLeave := True;
    end;
  end
  else if Msg.Msg = WM_MOUSELEAVE then
  begin
    FTrackingTabsMouseLeave := False;
    TabsMouseLeave(FTabs);
  end;

  // Klick auf X vollständig abfangen, bevor das native Steuerelement eine Registerkarte auswählt.
  if (Msg.Msg = WM_CANCELMODE) or (Msg.Msg = WM_CAPTURECHANGED) then
    FPressedCloseTab := nil;
  if Msg.Msg = WM_LBUTTONUP then
  begin
    if FPressedCloseTab <> nil then
    begin
      LocalP := Point(SmallInt(LOWORD(Msg.LParam)),
                      SmallInt(HIWORD(Msg.LParam)));
      CloseIndex := FTabs.IndexOfTabAt(LocalP.X, LocalP.Y);
      if (CloseIndex < 0) or (CloseIndex >= FTabs.PageCount) then
        CloseIndex := -1
      else if (FTabs.Pages[CloseIndex] <> FPressedCloseTab) or
              not PtInRect(TabCloseRect(CloseIndex), LocalP) then
        CloseIndex := -1;
      FPressedCloseTab := nil;
      if GetCapture = FTabs.Handle then ReleaseCapture;
      FHoverCloseTabIndex := -1;
      Msg.Result := 0;
      if CloseIndex >= 0 then CloseTabAt(CloseIndex);
      // Nur den Kopfbereich neu zeichnen, auch bei abgebrochenem Schließen.
      if FTabs.HandleAllocated and (FTabs.PageCount > 0) then
      begin
        DragBounds := TabDragBounds;
        Winapi.Windows.InvalidateRect(FTabs.Handle, @DragBounds, False);
      end;
      Exit;
    end;
  end;
  if (Msg.Msg = WM_LBUTTONDOWN) or (Msg.Msg = WM_LBUTTONDBLCLK) then
  begin
    LocalP := Point(SmallInt(LOWORD(Msg.LParam)),
                    SmallInt(HIWORD(Msg.LParam)));
    CloseIndex := FTabs.IndexOfTabAt(LocalP.X, LocalP.Y);
    FCloseRestoreTab := nil;
    if (CloseIndex >= 0) and (CloseIndex < FTabs.PageCount) and
       PtInRect(TabCloseRect(CloseIndex), LocalP) then
    begin
      FPressedCloseTab := FTabs.Pages[CloseIndex];
      FDragTabIndex := -1;
      FSplitShiftTab := -1;
      SetCapture(FTabs.Handle);
      Msg.Result := 0;
      Exit;
    end;
  end;

  // Das native Windows-Tabcontrol verarbeitet den Mausklick selbst.
  // OnMouseDown/OnMouseUp werden bei einem Klick auf den Reiter nicht
  // zuverlaessig ausgeloest. Strg+Klick deshalb direkt hier abfangen,
  // bevor Windows die aktive Registerkarte wechselt (TabsChange wuerde
  // sonst die bestehende Split-Ansicht wieder schliessen).
  if (Msg.Msg = WM_LBUTTONDOWN) and (GetKeyState(VK_CONTROL) < 0) then
  begin
    LocalP := Point(SmallInt(LOWORD(Msg.LParam)),
                    SmallInt(HIWORD(Msg.LParam)));
    var TargetIndex: Integer;
    TargetIndex := FTabs.IndexOfTabAt(LocalP.X, LocalP.Y);
    if (TargetIndex >= 0) and (TargetIndex < FTabs.PageCount) then
    begin
      // Strg+Klick auf eine bereits markierte Registerkarte hebt die
      // Markierung wieder auf (ohne den aktiven Tab zu wechseln).
      if FSplitHost = nil then
      begin
        if FTabs.Pages[TargetIndex] = FSplitSelectedTab then
        begin
          FSplitSelectedTab := nil;
          UpdateSplitMenuState;
          FTabs.Invalidate;
          Msg.Result := 0;
          Exit;
        end;
        if FTabs.Pages[TargetIndex] = FSplitAnchorTab then
        begin
          FSplitAnchorTab := FSplitSelectedTab;
          FSplitSelectedTab := nil;
          UpdateSplitMenuState;
          FTabs.Invalidate;
          Msg.Result := 0;
          Exit;
        end;
        if FTabs.Pages[TargetIndex] = FTabs.ActivePage then
        begin
          FSplitAnchorTab := nil;
          FSplitSelectedTab := nil;
          UpdateSplitMenuState;
          FTabs.Invalidate;
          Msg.Result := 0;
          Exit;
        end;
      end;
      // Bilder niemals fuer eine Teilung markieren oder einsetzen.
      if not IsSplitPDFTab(FTabs.Pages[TargetIndex]) or
         ((FSplitHost = nil) and not IsSplitPDFTab(FTabs.ActivePage)) then
      begin
        Msg.Result := 0;
        Exit;
      end;
      // In einer bestehenden Teilung ersetzt Strg+Klick das aktive PDF.
      if FSplitHost <> nil then
      begin
        ReplaceSplitPane(FTabs.Pages[TargetIndex]);
        Msg.Result := 0;
        Exit;
      end;
      FSplitAnchorTab := FTabs.ActivePage;
      FSplitSelectedTab := FTabs.Pages[TargetIndex];
      UpdateSplitMenuState;
      FSplitShiftTab := -1;
      FTabs.Invalidate;
      Msg.Result := 0;
      Exit;
    end;
  end;
  // Normaler Klick beginnt stets eine neue Auswahl. Auch ein Klick auf
  // die bereits aktive Registerkarte loest kein OnChange aus; daher hier.
  if (Msg.Msg = WM_LBUTTONDOWN) and (GetKeyState(VK_CONTROL) >= 0) and
     (FSplitHost = nil) then
  begin
    LocalP := Point(SmallInt(LOWORD(Msg.LParam)),
                    SmallInt(HIWORD(Msg.LParam)));
    if FTabs.IndexOfTabAt(LocalP.X, LocalP.Y) >= 0 then
    begin
      FSplitAnchorTab := nil;
      FSplitSelectedTab := nil;
      UpdateSplitMenuState;
      FTabs.Invalidate;
    end;
  end;
  // TPageControl.OnDblClick ist protected. Den Doppelklick daher
  // direkt im bereits vorhandenen WindowProc-Hook behandeln.
  if Msg.Msg = WM_LBUTTONDBLCLK then
  begin
    LocalP := Point(SmallInt(LOWORD(Msg.LParam)),
                    SmallInt(HIWORD(Msg.LParam)));
    if FTabs.IndexOfTabAt(LocalP.X, LocalP.Y) >= 0 then
    begin
      // Doppelklick auf Registerkarten schliesst keine Dateien mehr.
      Msg.Result := 0;
      Exit;
    end;
  end;
  if (Msg.Msg = WM_CONTEXTMENU) or (Msg.Msg = WM_RBUTTONUP) then
  begin
    // WM_CONTEXTMENU kommt vom nativen Windows-Tabcontrol auch dann,
    // wenn der Mauszeiger rechts von der letzten Registerkarte steht.
    if Msg.Msg = WM_RBUTTONUP then
    begin
      LocalP := Point(SmallInt(LOWORD(Msg.LParam)),
                      SmallInt(HIWORD(Msg.LParam)));
      P := FTabs.ClientToScreen(LocalP);
    end
    else
    begin
      GetCursorPos(P);
      LocalP := FTabs.ScreenToClient(P);
    end;
    // Nur der obere Registerstreifen, nicht die PDF-Anzeigeflaeche.
    // Die native Tab-Steuerung liefert die untere Kante des ersten Reiters.
    // Kein Zugriff auf die protected Eigenschaft DisplayRect.
    TabStripBottom := MulDiv(30, Screen.PixelsPerInch, 96);
    if (FTabs.PageCount > 0) and
       (SendMessage(FTabs.Handle, TCM_GETITEMRECT, 0, LPARAM(@TabRect)) <> 0) then
      TabStripBottom := TabRect.Bottom;
    if (LocalP.X >= 0) and (LocalP.X < FTabs.ClientWidth) and
       (LocalP.Y >= 0) and (LocalP.Y < TabStripBottom) then
    begin
      FTabContextMenu.Popup(P.X, P.Y);
      Msg.Result := 0;
      Exit;
    end;
  end;
  FOriginalTabsWindowProc(Msg);
  // Native Trennlinien liegen ausserhalb der OwnerDraw-Rechtecke.
  // Nur die schmalen Zwischenraeume nach dem nativen Paint bereinigen.
  if (Msg.Msg = WM_PAINT) and (FTabs.PageCount > 0) and
     FTabs.HandleAllocated and (FEmptyTabStrip <> nil) then
  begin
    PaintDC := GetDC(FTabs.Handle);
    if PaintDC <> 0 then
    try
      GapColor := FEmptyTabStrip.Color;
      GapBrush := CreateSolidBrush(ColorToRGB(GapColor));
      if GapBrush <> 0 then
      try
        if FDesignIndex = 3 then
        begin
          // Klassisch Grau: native 3D-Rahmen ausserhalb der runden
          // Tab-Koerper entfernen, ohne deren Inhalt neu zu zeichnen.
          StripBottom := 0;
          for I := 0 to FTabs.PageCount - 1 do
            if SendMessage(FTabs.Handle, TCM_GETITEMRECT, WPARAM(I),
              LPARAM(@TabRect)) <> 0 then
              StripBottom := Max(StripBottom, TabRect.Bottom);
          StripBottom := Min(StripBottom, FTabs.ClientHeight);
          StripRegion := CreateRectRgn(0, 0, FTabs.ClientWidth, StripBottom);
          if StripRegion <> 0 then
          try
            GapWidth := Max(1, MulDiv(1, CurrentPPI, 192));
            for I := 0 to FTabs.PageCount - 1 do
            begin
              if SendMessage(FTabs.Handle, TCM_GETITEMRECT, WPARAM(I),
                LPARAM(@TabRect)) = 0 then Continue;
              BodyRect := TabRect;
              InflateRect(BodyRect, -GapWidth, 0);
              Dec(BodyRect.Bottom);
              if (BodyRect.Right <= BodyRect.Left) or
                 (BodyRect.Bottom <= BodyRect.Top) then Continue;
              Diameter := Min(BodyRect.Right - BodyRect.Left,
                BodyRect.Bottom - BodyRect.Top);
              // Koerper und den um ein Pixel versetzten Schatten erhalten.
              BodyRegion := CreateRoundRectRgn(BodyRect.Left, BodyRect.Top,
                BodyRect.Right, BodyRect.Bottom, Diameter, Diameter);
              if BodyRegion <> 0 then
              try
                CombineRgn(StripRegion, StripRegion, BodyRegion, RGN_DIFF);
                OffsetRgn(BodyRegion, 0, 1);
                CombineRgn(StripRegion, StripRegion, BodyRegion, RGN_DIFF);
              finally
                DeleteObject(BodyRegion);
              end;
            end;
            FillRgn(PaintDC, StripRegion, GapBrush);
          finally
            DeleteObject(StripRegion);
          end;
        end
        else
        begin
        GapWidth := Max(1, MulDiv(1, CurrentPPI, 96));
        for I := 0 to FTabs.PageCount - 1 do
        begin
          if SendMessage(FTabs.Handle, TCM_GETITEMRECT, WPARAM(I),
            LPARAM(@TabRect)) = 0 then Continue;
          GapRect := TabRect;
          GapRect.Left := TabRect.Right - GapWidth;
          GapRect.Right := TabRect.Right + GapWidth;
          if I < FTabs.PageCount - 1 then
            if SendMessage(FTabs.Handle, TCM_GETITEMRECT, WPARAM(I + 1),
              LPARAM(@NextRect)) <> 0 then
              if NextRect.Left >= TabRect.Right then
                GapRect.Right := NextRect.Left + GapWidth;
          GapRect.Top := Max(0, TabRect.Top);
          GapRect.Bottom := Min(FTabs.ClientHeight, TabRect.Bottom);
          GapRect.Left := Max(0, GapRect.Left);
          GapRect.Right := Min(FTabs.ClientWidth, GapRect.Right);
          if (GapRect.Right > GapRect.Left) and
             (GapRect.Bottom > GapRect.Top) then
            Winapi.Windows.FillRect(PaintDC, GapRect, GapBrush);
        end;
        end;
      finally
        DeleteObject(GapBrush);
      end;
    finally
      ReleaseDC(FTabs.Handle, PaintDC);
    end;
  end;
  if (Msg.Msg = WM_PAINT) and FDraggingTab then PaintTabDrag;
end;

procedure TPDFTabsForm.DrawPDFTab(Control: TCustomTabControl;
  TabIndex: Integer; const Rect: TRect; Active: Boolean);
begin
  if (TabIndex < 0) or (TabIndex >= FTabs.PageCount) then Exit;
  DrawTabBody(FTabs.Canvas, TabIndex, FTabs.TabRect(TabIndex), Active, False);
end;

procedure TPDFTabsForm.DrawTabBody(ACanvas: TCanvas; TabIndex: Integer;
  const Rect: TRect; Active, Floating: Boolean);
var
  R: TRect;
  S: string;
  VisualActive: Boolean;
  CloseR, TextR: TRect;
  CX, CY, Arm: Integer;
  Hovered: Boolean;
  SplitTab: Boolean;
  OldBkMode: Integer;
  BorderColor, FillColor, StripColor, ShadowColor: TColor;
  BodyR, ShadowR: TRect;
  Diameter, Gap, Lift: Integer;
begin
  if (TabIndex < 0) or (TabIndex >= FTabs.PageCount) then Exit;
  R := Rect;
  VisualActive := Active;
  // Während die erste PDF technisch aktiv bleibt, zeigen die Reiter
  // bereits den später vorgesehenen aktiven Tab an. Nur Darstellung.
  if (FDeferredActivePDF <> nil) and
     (FDeferredActivePDF.Parent is TTabSheet) and
     (FTabs.PageCount > 1) then
    VisualActive := FTabs.Pages[TabIndex] = TTabSheet(FDeferredActivePDF.Parent);
  // Beide fuer die Zweifensteransicht markierten Registerkarten
  // erhalten dieselbe aktive Darstellung des gewaehlten Designs.
  // Auch nach StartSplit und beim Austausch eines Teilfensters gilt
  // die Markierung fuer beide tatsaechlich angezeigten PDFs.
  if FSplitHost <> nil then
    SplitTab := (FTabs.Pages[TabIndex] = FSplitLeftTab) or
                (FTabs.Pages[TabIndex] = FSplitRightTab)
  else
    SplitTab := (FSplitAnchorTab <> nil) and
                (FSplitSelectedTab <> nil) and
                ((FTabs.Pages[TabIndex] = FSplitAnchorTab) or
                 (FTabs.Pages[TabIndex] = FSplitSelectedTab));
  VisualActive := VisualActive or SplitTab;
  // Native Elementgrenzen statt des vergrößerten Zeichenrechtecks der Auswahl verwenden.
  // Dieselbe Geometrie gilt für normale, aktive und geteilte Registerkarten.
  R := Rect;
  if VisualActive then
  begin
    if FDesignIndex = 6 then
    begin
      ACanvas.Brush.Color := RGB(198, 211, 225);
      ACanvas.Font.Color := RGB(49, 57, 65);
    end
    else if FDesignIndex = 3 then
    begin
      ACanvas.Brush.Color := RGB(230, 230, 230);
      ACanvas.Font.Color := clBlack;
    end
    else if FDesignIndex = 2 then
    begin
      ACanvas.Brush.Color := RGB(72, 83, 101);
      ACanvas.Font.Color := clWhite;
    end
    else if FDesignIndex = 4 then
    begin
      ACanvas.Brush.Color := RGB(53, 57, 65);
      ACanvas.Font.Color := clWhite;
    end
    else if FDesignIndex = 5 then
    begin
      ACanvas.Brush.Color := RGB(176, 207, 235);
      ACanvas.Font.Color := RGB(24, 55, 88);
    end
    else if FDesignIndex = 1 then
    begin
      ACanvas.Brush.Color := RGB(219, 232, 247);
      ACanvas.Font.Color := RGB(35, 48, 65);
    end
    else
    begin
      ACanvas.Brush.Color := RGB(211, 231, 249);
      ACanvas.Font.Color := RGB(25, 63, 99);
    end;
    ACanvas.Font.Style := [fsBold];
  end
  else
  begin
    if FDesignIndex = 6 then
    begin
      ACanvas.Brush.Color := RGB(231, 234, 237);
      ACanvas.Font.Color := RGB(49, 57, 65);
    end
    else if FDesignIndex = 3 then
    begin
      ACanvas.Brush.Color := RGB(212, 208, 200);
      ACanvas.Font.Color := clBlack;
    end
    else if FDesignIndex = 2 then
    begin
      ACanvas.Brush.Color := RGB(51, 55, 62);
      ACanvas.Font.Color := clWhite;
    end
    else if FDesignIndex = 4 then
    begin
      ACanvas.Brush.Color := RGB(30, 32, 37);
      ACanvas.Font.Color := clWhite;
    end
    else if FDesignIndex = 5 then
    begin
      ACanvas.Brush.Color := RGB(190, 214, 237);
      ACanvas.Font.Color := RGB(37, 70, 102);
    end
    else if FDesignIndex = 1 then
    begin
      ACanvas.Brush.Color := RGB(230, 236, 245);
      ACanvas.Font.Color := RGB(65, 79, 97);
    end
    else
    begin
      ACanvas.Brush.Color := RGB(229, 233, 238);
      ACanvas.Font.Color := RGB(69, 78, 88);
    end;
    ACanvas.Font.Style := [];
  end;
  // Native Registerkartenhöhe und Trefferprüfung beibehalten; nur den eingerückten Körper zeichnen.
  FillColor := ACanvas.Brush.Color;
  StripColor := clBtnFace;
  if FEmptyTabStrip <> nil then
    StripColor := FEmptyTabStrip.Color;
  Gap := Max(1, MulDiv(1, CurrentPPI, 192));
  Lift := 1;
  if Floating then Lift := Max(2, MulDiv(2, CurrentPPI, 96)); // One physical pixel: maximise body height without resizing tabs.
  BodyR := R;
  // Native Höhe bis auf einen kleinen Abstand für den Schatten nutzen.
  InflateRect(BodyR, -Gap, 0);
  Dec(BodyR.Bottom, Lift);
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := StripColor;
  if not FDraggingTab or (ACanvas = FTabs.Canvas) then ACanvas.FillRect(Rect);
  if (BodyR.Right <= BodyR.Left) or (BodyR.Bottom <= BodyR.Top) then Exit;
  Diameter := Min(BodyR.Right - BodyR.Left, BodyR.Bottom - BodyR.Top);
  if FDesignIndex in [2, 4] then
  begin
    ShadowColor := RGB(24, 26, 30);
    if VisualActive then BorderColor := RGB(133, 153, 179)
    else BorderColor := RGB(85, 90, 99);
  end
  else
  begin
    ShadowColor := RGB(170, 177, 185);
    if VisualActive then BorderColor := RGB(107, 142, 174)
    else BorderColor := RGB(177, 187, 195);
    if FDesignIndex = 3 then
    begin
      ShadowColor := RGB(155, 155, 155);
      BorderColor := RGB(115, 115, 115);
    end;
  end;
  ShadowR := BodyR;
  OffsetRect(ShadowR, 0, Lift);
  ACanvas.Pen.Style := psClear;
  ACanvas.Brush.Color := ShadowColor;
  ACanvas.RoundRect(ShadowR.Left, ShadowR.Top, ShadowR.Right,
    ShadowR.Bottom, Diameter, Diameter);
  ACanvas.Pen.Style := psSolid;
  ACanvas.Pen.Width := 1;
  ACanvas.Pen.Color := BorderColor;
  ACanvas.Brush.Color := FillColor;
  ACanvas.RoundRect(BodyR.Left, BodyR.Top, BodyR.Right,
    BodyR.Bottom, Diameter, Diameter);
  S := FTabs.Pages[TabIndex].Caption;
  CloseR := TabCloseRect(TabIndex);
  OffsetRect(CloseR, R.Left - FTabs.TabRect(TabIndex).Left,
    R.Top - FTabs.TabRect(TabIndex).Top);
  TextR := BodyR;
  Inc(TextR.Left, MulDiv(9, CurrentPPI, 96));
  TextR.Right := CloseR.Left - MulDiv(5, CurrentPPI, 96);
  // DrawText darf keine weisse Windows-Hintergrundflaeche hinter
  // der Beschriftung zeichnen. Die Tab-Farbe bleibt durchgehend sichtbar.
  if TextR.Right > TextR.Left then
  begin
  OldBkMode := SetBkMode(ACanvas.Handle, TRANSPARENT);
  try
    DrawText(ACanvas.Handle, PChar(S), Length(S), TextR,
      DT_SINGLELINE or DT_VCENTER or DT_CENTER or DT_END_ELLIPSIS or DT_NOPREFIX);
  finally
    SetBkMode(ACanvas.Handle, OldBkMode);
  end;
  end;
  // Chrome-aehnliches Schliessen-X: dezentes X, bei Hover runder
  // Hintergrund und Hand-Cursor. Der gesamte Bereich ist klickbar.
  if (CloseR.Left < BodyR.Left) or (CloseR.Right > BodyR.Right) then Exit;
  Hovered := (not FDraggingTab) and (TabIndex = FHoverCloseTabIndex);
  if Hovered then
  begin
    if FDesignIndex = 6 then
      ACanvas.Brush.Color := RGB(216, 221, 225)
    else if FDesignIndex = 3 then
      ACanvas.Brush.Color := RGB(192, 192, 192)
    else
      ACanvas.Brush.Color := RGB(204, 210, 218);
    ACanvas.Pen.Style := psClear;
    if FDesignIndex = 3 then
    begin
      ACanvas.FillRect(CloseR);
      DrawEdge(ACanvas.Handle, CloseR, EDGE_RAISED, BF_RECT);
    end
    else
    begin
      if FDesignIndex in [2, 4] then
        ACanvas.Brush.Color := RGB(100, 107, 119)
      else if FDesignIndex = 5 then
        ACanvas.Brush.Color := RGB(151, 188, 222);
      ACanvas.RoundRect(CloseR.Left, CloseR.Top, CloseR.Right,
        CloseR.Bottom, MulDiv(7, CurrentPPI, 96), MulDiv(7, CurrentPPI, 96));
    end;
    ACanvas.Pen.Style := psSolid;
  end;
  CX := (CloseR.Left + CloseR.Right) div 2;
  CY := (BodyR.Top + BodyR.Bottom) div 2;
  Arm := Max(2, MulDiv(3, CurrentPPI, 96));
  if FDesignIndex in [2, 4] then
    ACanvas.Pen.Color := clWhite
  else if Hovered then
    ACanvas.Pen.Color := RGB(35, 42, 50)
  else
    ACanvas.Pen.Color := RGB(93, 101, 111);
  ACanvas.Pen.Width := Max(1, MulDiv(1, CurrentPPI, 96));
  ACanvas.MoveTo(CX - Arm, CY - Arm);
  ACanvas.LineTo(CX + Arm, CY + Arm);
  ACanvas.MoveTo(CX + Arm, CY - Arm);
  ACanvas.LineTo(CX - Arm, CY + Arm);
end;

function TPDFTabsForm.TabDragBounds: TRect;
begin
  Result := System.Types.Rect(0, 0, 0, 0);
  if (FTabs.PageCount = 0) or not FTabs.HandleAllocated then Exit;
  Result.Bottom := FTabs.TabRect(0).Bottom;
  Result.Right := FTabs.ClientWidth;
  if FTabActionsPanel <> nil then
    Result.Right := Min(Result.Right, FTabActionsPanel.Left - FTabs.Left);
end;

procedure TPDFTabsForm.InvalidateTabDrag;
var
  R: TRect;
begin
  R := TabDragBounds;
  if (R.Right <= 0) or (R.Bottom <= 0) then Exit;
  InvalidateRect(FTabs.Handle, @R, False);
end;

procedure TPDFTabsForm.DragTabTick(Sender: TObject);
var
  I, Wanted, Delta, CenterX, Step, TabWidth: Integer;
  R: TRect;
  Changed: Boolean;
  NowTick: UInt64;
  Elapsed: Integer;
begin
  if not FDraggingTab then Exit;
  if (FDragTabIndex < 0) or (FDragTabIndex >= FTabs.PageCount) or
     (Length(FDragOffsets) <> FTabs.PageCount) then
  begin
    FinishTabDrag(False);
    Exit;
  end;
  R := FTabs.TabRect(FDragTabIndex);
  TabWidth := R.Right - R.Left;
  CenterX := FDragMouseX - FDragGrabX + TabWidth div 2;
  FDragTarget := FDragTabIndex;
  Changed := Sender = nil;
  for I := 0 to FTabs.PageCount - 1 do
  begin
    R := FTabs.TabRect(I);
    if (I < FDragTabIndex) and (CenterX < (R.Left + R.Right) div 2 + TabWidth div 6) then
    begin
      FDragTarget := I;
      Break;
    end;
    if (I > FDragTabIndex) and (CenterX > (R.Left + R.Right) div 2 - TabWidth div 6) then
      FDragTarget := I;
  end;
  // Mausereignisse aktualisieren nur das Ziel; der Timer verschiebt benachbarte Registerkarten.
  if Sender = nil then
  begin
    InvalidateTabDrag;
    UpdateWindow(FTabs.Handle);
    Exit;
  end;
  NowTick := GetTickCount64;
  if NowTick - FDragLastTick > 64 then
    Elapsed := 64
  else
    Elapsed := Integer(NowTick - FDragLastTick);
  FDragLastTick := NowTick;
  if Elapsed <= 0 then Exit;
  for I := 0 to FTabs.PageCount - 1 do
  begin
    Wanted := 0;
    if (I >= FDragTarget) and (I < FDragTabIndex) then Wanted := TabWidth;
    if (I <= FDragTarget) and (I > FDragTabIndex) then Wanted := -TabWidth;
    Delta := Wanted - FDragOffsets[I];
    if Delta <> 0 then
    begin
      Step := Min(Abs(Delta), Max(1, Round(Abs(Delta) *
        (1 - Exp(-Elapsed / 42.0)))));
      if Delta < 0 then Step := -Step;
      Inc(FDragOffsets[I], Step);
      Changed := True;
    end;
  end;
  if Changed then InvalidateTabDrag;
end;

procedure TPDFTabsForm.PaintTabDrag(ADestDC: HDC);
var
  R, Bounds: TRect;
  I, W, H, LeftX: Integer;
  DC: HDC;
begin
  if not FDraggingTab or (FDragTabIndex < 0) or
     (FDragTabIndex >= FTabs.PageCount) or
     (Length(FDragOffsets) <> FTabs.PageCount) then Exit;
  Bounds := TabDragBounds;
  H := Bounds.Bottom;
  W := Bounds.Right;
  if (W <= 0) or (H <= 0) then Exit;
  if FDragBuffer = nil then FDragBuffer := TBitmap.Create;
  if (FDragBuffer.Width <> W) or (FDragBuffer.Height <> H) then
    FDragBuffer.SetSize(W, H);
  FDragBuffer.Canvas.Font.Assign(FTabs.Font);
  FDragBuffer.Canvas.Brush.Color := FEmptyTabStrip.Color;
  FDragBuffer.Canvas.FillRect(System.Types.Rect(0, 0, W, H));
  for I := 0 to FTabs.PageCount - 1 do
    if I <> FDragTabIndex then
    begin
      R := FTabs.TabRect(I);
      OffsetRect(R, FDragOffsets[I], 0);
      DrawTabBody(FDragBuffer.Canvas, I, R, I = FTabs.ActivePageIndex, False);
    end;
  R := FTabs.TabRect(FDragTabIndex);
  LeftX := Max(0, Min(W - (R.Right - R.Left), FDragMouseX - FDragGrabX));
  OffsetRect(R, LeftX - R.Left, 0);
  DrawTabBody(FDragBuffer.Canvas, FDragTabIndex, R, True, True);
  DC := ADestDC;
  if DC = 0 then DC := GetDC(FTabs.Handle);
  if DC <> 0 then
  try
    BitBlt(DC, 0, 0, W, H, FDragBuffer.Canvas.Handle, 0, 0, SRCCOPY);
  finally
    if ADestDC = 0 then ReleaseDC(FTabs.Handle, DC);
  end;
end;

procedure TPDFTabsForm.FinishTabDrag(Commit: Boolean);
var
  Source, Target: Integer;
begin
  if not FDraggingTab then Exit;
  Source := FDragTabIndex;
  Target := FDragTarget;
  FDraggingTab := False;
  FDragIgnoreUp := True;
  FDragTabIndex := -1;
  FDragTimer.Enabled := False;
  SetLength(FDragOffsets, 0);
  FreeAndNil(FDragBuffer);
  if GetCapture = FTabs.Handle then ReleaseCapture;
  if Commit and (Source >= 0) and (Source < FTabs.PageCount) and
     (Target >= 0) and (Target < FTabs.PageCount) and (Source <> Target) then
    FTabs.Pages[Source].PageIndex := Target;
  FTabs.Invalidate;
end;

procedure TPDFTabsForm.TabsMouseMove(Sender: TObject;
  Shift: TShiftState; X, Y: Integer);
var
  TabIndex: Integer;
  HintText: string;
  P: TPoint;
  R: TRect;
begin
  if (FDragTabIndex >= 0) and (ssLeft in Shift) then
  begin
    if not FDraggingTab then
    begin
      if (Abs(X - FDragStartPoint.X) < GetSystemMetrics(SM_CXDRAG)) and
         (Abs(Y - FDragStartPoint.Y) < GetSystemMetrics(SM_CYDRAG)) then Exit;
      if FDragTabIndex >= FTabs.PageCount then Exit;
      R := FTabs.TabRect(FDragTabIndex);
      FDragGrabX := FDragStartPoint.X - R.Left;
      FDragTarget := FDragTabIndex;
      SetLength(FDragOffsets, FTabs.PageCount);
      FDraggingTab := True;
      TabsMouseLeave(Sender);
      SetCapture(FTabs.Handle);
      FDragLastTick := GetTickCount64;
      FDragTimer.Enabled := True;
    end;
    FDragMouseX := X;
    DragTabTick(nil);
    Exit;
  end;

  // Kein FTabs.Hint: Dieser wuerde auf die PDF-Navigationsleiste vererbt.
  TabIndex := FTabs.IndexOfTabAt(X, Y);
  if (TabIndex < 0) or (TabIndex >= FTabs.PageCount) then
  begin
    TabsMouseLeave(Sender);
    Exit;
  end;

  // Hover nur beim Ueberfahren der X-Klickflaeche aktualisieren.
  var NewHoverCloseTabIndex: Integer;
  NewHoverCloseTabIndex := -1;
  if PtInRect(TabCloseRect(TabIndex), Point(X, Y)) then
    NewHoverCloseTabIndex := TabIndex;
  if NewHoverCloseTabIndex <> FHoverCloseTabIndex then
  begin
    FHoverCloseTabIndex := NewHoverCloseTabIndex;
    FTabs.Invalidate;
  end;
  if FHoverCloseTabIndex >= 0 then
  begin
    FTabs.Cursor := crHandPoint;
    HideTabHint;
    FHintTabIndex := -1;
    Exit;
  end;
  FTabs.Cursor := crDefault;

  if TabIndex = FHintTabIndex then
    Exit;

  HideTabHint;
  FHintTabIndex := TabIndex;
  FTabPreviewIndex := TabIndex;
  FTabPreviewStarted := GetTickCount;
  if FTabPreviewEnabled then
    FTabPreviewTimer.Enabled := True
  else
  begin
    HintText := FTabs.Pages[TabIndex].Hint;
    if HintText = '' then Exit;
    HintText := ExtractFileName(HintText) + sLineBreak + ExtractFilePath(HintText);
    P := FTabs.ClientToScreen(Point(X, Y + MulDiv(20, CurrentPPI, 96)));
    R := FTabHintWindow.CalcHintRect(MulDiv(360, CurrentPPI, 96), HintText, nil);
    OffsetRect(R, P.X, P.Y);
    FTabHintWindow.ActivateHint(R, HintText);
    FTabHintWatchTimer.Enabled := True;
  end;
end;

procedure TPDFTabsForm.HideTabHint;
begin
  HideTabPreview;
  // THintWindow.Hide allein reicht in der aktuellen Konstellation nicht
  // immer aus, um das Popup-Fenster sofort vom Desktop zu entfernen.
  if Assigned(FTabHintWatchTimer) then
    FTabHintWatchTimer.Enabled := False;
  FHintTabIndex := -1;
  if Assigned(FTabHintWindow) then
  begin
    FTabHintWindow.Hide;
    if FTabHintWindow.HandleAllocated then
      Winapi.Windows.ShowWindow(FTabHintWindow.Handle, SW_HIDE);
  end;
end;

procedure TPDFTabsForm.HideTabPreview;
begin
  if FTabPreviewTimer <> nil then FTabPreviewTimer.Enabled := False;
  FTabPreviewIndex := -1;
  FTabPreviewRequested := '';
  if FTabPreviewForm <> nil then
  begin
    // SetWindowPos(SWP_SHOWWINDOW) aktualisiert den VCL-Zustand Visible nicht.
    // Natives HWND explizit ausblenden, damit die Vorschau zuverlässig verschwindet.
    if FTabPreviewForm.HandleAllocated then
      Winapi.Windows.ShowWindow(FTabPreviewForm.Handle, SW_HIDE);
    FTabPreviewForm.Hide;
  end;
end;

procedure TPDFTabsForm.TabPreviewMenuClick(Sender: TObject);
var
  Ini: TIniFile;
begin
  FTabPreviewEnabled := not FTabPreviewEnabled;
  FTabPreviewMenuItem.Checked := FTabPreviewEnabled;
  if FVCLRibbon <> nil then
    FVCLRibbon.SetTabPreviewChecked(FTabPreviewEnabled);
  Ini := TIniFile.Create(TabsIniFileName);
  try
    Ini.WriteBool('Viewer', 'TabPreviewEnabled', FTabPreviewEnabled);
  finally
    Ini.Free;
  end;
  HideTabHint;
end;

procedure TPDFTabsForm.TabPreviewTimerTick(Sender: TObject);
var
  P: TPoint;
  I: Integer;
  FileName, CacheDir, CacheFile, Key: string;
  Hash: UInt64;
  PreviewFile: string;
  PreviewCache: string;
  R: TRect;
  ScreenPos: TPoint;
  WorkArea: TRect;
  GraphicTab: TPDFBrowserForm;
  C: Integer;
begin
  if not FTabPreviewEnabled or (FTabs = nil) or
     (FTabPreviewIndex < 0) or (FTabPreviewIndex >= FTabs.PageCount) then
  begin
    HideTabPreview;
    Exit;
  end;
  GetCursorPos(P);
  P := FTabs.ScreenToClient(P);
  if FTabs.IndexOfTabAt(P.X, P.Y) <> FTabPreviewIndex then
  begin
    HideTabPreview;
    Exit;
  end;
  if GetTickCount - FTabPreviewStarted < 450 then Exit;
  FileName := FTabs.Pages[FTabPreviewIndex].Hint;
  if (FileName = '') or not FileExists(FileName) then
  begin
    HideTabPreview;
    Exit;
  end;
  // Grafikregisterkarten nutzen das bereits angezeigte Bild (inkl. TIFF-Seite
  // und Drehung), ohne PDFium zu starten oder die Originaldatei neu zu laden.
  GraphicTab := nil;
  for C := 0 to FTabs.Pages[FTabPreviewIndex].ControlCount - 1 do
    if FTabs.Pages[FTabPreviewIndex].Controls[C] is TPDFBrowserForm then
    begin
      GraphicTab := TPDFBrowserForm(FTabs.Pages[FTabPreviewIndex].Controls[C]);
      Break;
    end;
  if (GraphicTab <> nil) and not GraphicTab.IsBasicImage then GraphicTab := nil;
  Key := 'TabPreviewAspectV2:' + LowerCase(FileName) + ':' + IntToStr(FileAge(FileName));
  if GraphicTab <> nil then
    Key := Key + ':Graphic:' + GraphicTab.GraphicPreviewKey;
  Hash := UInt64($CBF29CE484222325);
  for I := 1 to Length(Key) do
    Hash := (Hash xor Ord(Key[I])) * UInt64($100000001B3);
  CacheDir := ViewerDataFolder + 'Thumbnails';
  CacheFile := IncludeTrailingPathDelimiter(CacheDir) + IntToHex(Hash, 16) + '.bmp';
  if (GraphicTab <> nil) and not FileExists(CacheFile) then
  begin
    // Nur einmal bei Bedarf eine maximal 200x200 grosse Vorschau erzeugen.
    // VCL-Grafikobjekte duerfen nicht aus dem PDF-Renderthread gelesen werden.
    try
      if not GraphicTab.SaveGraphicPreview(CacheFile) then Exit;
    except
      Exit; // Vorschau optional; niemals die Anzeige unterbrechen.
    end;
  end;
  if not FileExists(CacheFile) then
  begin
    if FTabPreviewRequested <> FileName then
    begin
      FTabPreviewRequested := FileName;
      PreviewFile := FileName;
      PreviewCache := CacheFile;
      TThread.CreateAnonymousThread(
        procedure
        var
          Doc: TFreePDF64PDFiumCore;
          Bmp: TBitmap;
          PageW, PageH: Single;
          RenderW, RenderH: Integer;
        begin
          Doc := nil;
          Bmp := TBitmap.Create;
          try
            try
              Doc := TFreePDF64PDFiumCore.Create;
              Doc.OpenFile(PreviewFile);
              if Doc.PageCount > 0 then
              begin
                Bmp.PixelFormat := pf24bit;
                // PDF-Seitenverhaeltnis wie bei den Miniaturansichten erhalten.
                if not Doc.PageSize(0, PageW, PageH) then Exit;
                if (PageW <= 0) or (PageH <= 0) then Exit;
                RenderW := 200;
                RenderH := Max(1, Round(RenderW * PageH / PageW));
                if RenderH > 200 then
                begin
                  RenderH := 200;
                  RenderW := Max(1, Round(RenderH * PageW / PageH));
                end;
                Doc.RenderPage(0, Bmp, RenderW, RenderH);
                ForceDirectories(ExtractFilePath(PreviewCache));
                Bmp.SaveToFile(PreviewCache + '.' + IntToStr(GetCurrentThreadId) + '.tmp.bmp');
                RenameFile(PreviewCache + '.' + IntToStr(GetCurrentThreadId) + '.tmp.bmp', PreviewCache);
              end;
            except
              // Die optionale Vorschau darf den Viewer nicht unterbrechen.
            end;
          finally
            Doc.Free;
            Bmp.Free;
          end;
        end).Start;
    end;
    Exit;
  end;
  if FTabPreviewForm = nil then
  begin
    FTabPreviewForm := TForm.CreateNew(Self);
    // Automatische VCL-Positionierung beim ersten Show verhindern.
    FTabPreviewForm.Position := poDesigned;
    FTabPreviewForm.BorderStyle := bsNone;
    FTabPreviewForm.FormStyle := fsStayOnTop;
    FTabPreviewForm.Width := MulDiv(152, CurrentPPI, 96);
    FTabPreviewForm.Height := MulDiv(210, CurrentPPI, 96);
    FTabPreviewForm.Color := clWhite;
    FTabPreviewTitle := TLabel.Create(FTabPreviewForm);
    FTabPreviewTitle.Parent := FTabPreviewForm;
    FTabPreviewTitle.SetBounds(MulDiv(8, CurrentPPI, 96), MulDiv(6, CurrentPPI, 96),
      FTabPreviewForm.Width - MulDiv(16, CurrentPPI, 96), MulDiv(20, CurrentPPI, 96));
    FTabPreviewTitle.AutoSize := False;
    FTabPreviewTitle.EllipsisPosition := epEndEllipsis;
    FTabPreviewImage := TImage.Create(FTabPreviewForm);
    FTabPreviewImage.Parent := FTabPreviewForm;
    FTabPreviewImage.SetBounds(MulDiv(8, CurrentPPI, 96), MulDiv(49, CurrentPPI, 96),
      FTabPreviewForm.Width - MulDiv(16, CurrentPPI, 96),
      FTabPreviewForm.Height - MulDiv(57, CurrentPPI, 96));
    FTabPreviewImage.Proportional := True;
    FTabPreviewImage.Center := True;
    FTabPreviewImage.Stretch := True;
    FTabPreviewPath := TLabel.Create(FTabPreviewForm);
    FTabPreviewPath.Parent := FTabPreviewForm;
    FTabPreviewPath.AutoSize := False;
    FTabPreviewPath.EllipsisPosition := epPathEllipsis;
    FTabPreviewPath.ShowHint := True;
    FTabPreviewPath.SetBounds(MulDiv(8, CurrentPPI, 96),
      MulDiv(27, CurrentPPI, 96),
      FTabPreviewForm.Width - MulDiv(16, CurrentPPI, 96), MulDiv(18, CurrentPPI, 96));
    // Neue Vorschau unmittelbar in der bereits aktiven Palette anlegen.
    if FDesignIndex = 1 then
    begin
      FTabPreviewForm.Color := RGB(249, 251, 254);
      FTabPreviewTitle.Font.Color := RGB(35, 48, 65);
      FTabPreviewPath.Font.Color := RGB(35, 48, 65);
    end
    else if FDesignIndex <> 0 then
      ApplyPDFDialogDesign(FTabPreviewForm);
  end;
  if not Winapi.Windows.IsWindowVisible(FTabPreviewForm.Handle) then
  begin
    try
      FTabPreviewImage.Picture.LoadFromFile(CacheFile);
    except
      Exit;
    end;
    // Kompakte Vorschau wie im Browser; Format an die erste PDF-Seite anpassen.
    if FTabPreviewImage.Picture.Width > FTabPreviewImage.Picture.Height then
    begin
      FTabPreviewForm.Width := MulDiv(200, CurrentPPI, 96);
      FTabPreviewForm.Height := MulDiv(166, CurrentPPI, 96);
    end
    else
    begin
      FTabPreviewForm.Width := MulDiv(152, CurrentPPI, 96);
      FTabPreviewForm.Height := MulDiv(210, CurrentPPI, 96);
    end;
    FTabPreviewTitle.SetBounds(MulDiv(8, CurrentPPI, 96), MulDiv(6, CurrentPPI, 96),
      FTabPreviewForm.Width - MulDiv(16, CurrentPPI, 96), MulDiv(20, CurrentPPI, 96));
    FTabPreviewImage.SetBounds(MulDiv(8, CurrentPPI, 96), MulDiv(49, CurrentPPI, 96),
      FTabPreviewForm.Width - MulDiv(16, CurrentPPI, 96),
      FTabPreviewForm.Height - MulDiv(57, CurrentPPI, 96));
    FTabPreviewPath.SetBounds(MulDiv(8, CurrentPPI, 96),
      MulDiv(27, CurrentPPI, 96),
      FTabPreviewForm.Width - MulDiv(16, CurrentPPI, 96), MulDiv(18, CurrentPPI, 96));
    FTabPreviewPath.Caption := ExtractFilePath(FileName);
    FTabPreviewPath.Hint := ExtractFilePath(FileName);
    FTabPreviewTitle.Caption := ExtractFileName(FileName);
    R := FTabs.TabRect(FTabPreviewIndex);
    ScreenPos := FTabs.ClientToScreen(Point(R.Left, R.Bottom));
    // Auf dem Monitor der Registerkarte unter dem Mauszeiger positionieren und an allen Rändern begrenzen.
    WorkArea := Screen.MonitorFromPoint(ScreenPos).WorkareaRect;
    // Die endgültigen Bildschirmkoordinaten direkt am HWND setzen, auch bei der
    // ersten Anzeige. Visible := True nicht vorher aufrufen, da die VCL sonst
    // das Popup bei der Erstpositionierung in die Monitorecke verschieben kann.
    SetWindowPos(FTabPreviewForm.Handle, HWND_TOPMOST,
      Max(WorkArea.Left, Min(ScreenPos.X, WorkArea.Right - FTabPreviewForm.Width)),
      Max(WorkArea.Top, Min(ScreenPos.Y, WorkArea.Bottom - FTabPreviewForm.Height)),
      FTabPreviewForm.Width, FTabPreviewForm.Height,
      SWP_NOACTIVATE or SWP_SHOWWINDOW);
  end;
  FTabPreviewTimer.Enabled := False;
  FTabHintWatchTimer.Enabled := True;
end;

procedure TPDFTabsForm.TabHintWatchTimerTick(Sender: TObject);
var
  CursorPos: TPoint;
  I: Integer;
  TabRect: TRect;
  TopLeft, BottomRight: TPoint;
  CursorOverTab: Boolean;
begin
  if (not Assigned(FTabHintWindow)) or (not Assigned(FTabs)) or
     (not FTabs.HandleAllocated) then
  begin
    HideTabHint;
    Exit;
  end;

  if not GetCursorPos(CursorPos) then Exit;
  CursorOverTab := False;
  for I := 0 to FTabs.PageCount - 1 do
  begin
    TabRect := FTabs.TabRect(I);
    TopLeft := FTabs.ClientToScreen(Point(TabRect.Left, TabRect.Top));
    BottomRight := FTabs.ClientToScreen(Point(TabRect.Right, TabRect.Bottom));
    TabRect := Rect(TopLeft.X, TopLeft.Y, BottomRight.X, BottomRight.Y);
    if PtInRect(TabRect, CursorPos) then
    begin
      CursorOverTab := True;
      Break;
    end;
  end;

  if not CursorOverTab then
  begin
    HideTabHint;
    if FHoverCloseTabIndex <> -1 then
    begin
      FHoverCloseTabIndex := -1;
      FTabs.Invalidate;
    end;
    FTabs.Cursor := crDefault;
    FTrackingTabsMouseLeave := False;
  end;
end;

procedure TPDFTabsForm.TabsMouseLeave(Sender: TObject);
begin
  HideTabHint;
  if FHoverCloseTabIndex <> -1 then
  begin
    FHoverCloseTabIndex := -1;
    FTabs.Invalidate;
  end;
  FTabs.Cursor := crDefault;
end;

procedure TPDFTabsForm.TabsChanging(Sender: TObject; var AllowChange: Boolean);
begin


end;

procedure TPDFTabsForm.TabFitTimerTick(Sender: TObject);
var
  PDF: TPDFBrowserForm;
begin
  FTabFitTimer.Enabled := False;
  if (FTabs = nil) or (FTabs.ActivePage = nil) or
     (FTabs.ActivePage <> FTabFitPendingPage) or
     ((FSplitHost <> nil) and FSplitHost.Visible) or FAddingPDF then
  begin
    FTabFitPendingPage := nil;
    FTabFitRetryCount := 0;
    Exit;
  end;

  // Kein erzwungenes Realign beim normalen Registerwechsel.
  // RefitPDFOnTabActivation prueft die Viewport-Groesse selbst.
  PDF := PDFInTab(FTabs.ActivePage);
  if IsImageTabFile(FTabs.ActivePage) then
  begin
    FTabFitPendingPage := nil;
    FTabFitRetryCount := 0;
    Exit;
  end;
  if (PDF = nil) or not PDF.PDFNavigationSucceeded then
  begin
    // Ein neu aktivierter Tab kann nach 75 ms noch asynchron laden.
    // Die Anpassung nicht verwerfen, sondern begrenzt nachholen.
    Inc(FTabFitRetryCount);
    if FTabFitRetryCount < 40 then
      FTabFitTimer.Enabled := True
    else
    begin
      FTabFitPendingPage := nil;
      FTabFitRetryCount := 0;
    end;
    Exit;
  end;

  FTabFitPendingPage := nil;
  FTabFitRetryCount := 0;
  PDF.RefitPDFOnTabActivation;
end;

procedure TPDFTabsForm.TabsChange(Sender: TObject);
var
  TabIndex, ControlIndex: Integer;
  Tab: TTabSheet;
begin
  // Technischer Registerwechsel beim Schliessen: keine Initialisierung
  // oder Anzeige eines bislang ungeladenen PDF-Viewers.
  if FTabCloseInProgress or FAddingPDF or (FMultiPDFLoadDepth > 0) then Exit;

  // Bildregister sind eigenstaendige Bildansichten. Beim Wechsel keine
  // PDF-spezifischen Aktualisierungen, Ladeauftraege oder Refit-Timer ausfuehren.
  // Die vorhandene TImage-Instanz bleibt dabei im jeweiligen Tab erhalten.
  if (FTabs <> nil) and (FTabs.ActivePage <> nil) and
     IsImageTabFile(FTabs.ActivePage) then
  begin
    if FActivationTimer <> nil then FActivationTimer.Enabled := False;
    FDeferredActivePDF := nil;
    if FTabFitTimer <> nil then FTabFitTimer.Enabled := False;
    FTabFitPendingPage := nil;
    FTabFitRetryCount := 0;
    for TabIndex := 0 to FTabs.PageCount - 1 do
    begin
      Tab := FTabs.Pages[TabIndex];
      if Tab <> FTabs.ActivePage then
        for ControlIndex := 0 to Tab.ControlCount - 1 do
          if Tab.Controls[ControlIndex] is TPDFBrowserForm then
            TPDFBrowserForm(Tab.Controls[ControlIndex]).HideLoadingHintForInactiveTab;
    end;
    if (PDFInTab(FTabs.ActivePage) <> nil) and
       not PDFInTab(FTabs.ActivePage).Visible then
      PDFInTab(FTabs.ActivePage).Show;
    FSplitLastSelectedTab := FTabs.ActivePage;
    UpdateSplitMenuState;
    UpdateWelcomeView;
    SyncVCLRibbonCommands;
    UpdateFinalStatus;
    Exit;
  end;

  // Fallback fuer native Windows-Tabcontrols: Der Reiterwechsel kann
  // stattfinden, ohne dass FTabs.WindowProc ein WM_LBUTTONDOWN sieht.
  // OnChange wird jedoch nach der nativen Auswahl ausgeloest.
  if not FAddingPDF then
  begin
    if (GetKeyState(VK_CONTROL) < 0) and
       (FSplitLastSelectedTab <> nil) and
       (FSplitLastSelectedTab.PageControl = FTabs) and
       (FTabs.ActivePage <> nil) and
       (FTabs.ActivePage <> FSplitLastSelectedTab) then
    begin
      Tab := FTabs.ActivePage;
      if not IsSplitPDFTab(FSplitLastSelectedTab) or
         not IsSplitPDFTab(Tab) then
      begin
        FSplitLastSelectedTab := Tab;
        FSplitAnchorTab := nil;
        FSplitSelectedTab := nil;
        UpdateSplitMenuState;
        Exit;
      end;
      FSplitAnchorTab := FSplitLastSelectedTab;
      FSplitSelectedTab := Tab;
      UpdateSplitMenuState;
      // Die erste Registerkarte bleibt aktiv; beide werden gleich markiert.
      FAddingPDF := True;
      try FTabs.ActivePage := FSplitAnchorTab;
      finally FAddingPDF := False; end;
      FTabs.Invalidate;
      Exit;
    end;
    FSplitLastSelectedTab := FTabs.ActivePage;
    if (FSplitHost = nil) and (GetKeyState(VK_CONTROL) >= 0) then
    begin
      FSplitAnchorTab := FTabs.ActivePage;
      FSplitSelectedTab := nil;
      UpdateSplitMenuState;
      FTabs.Invalidate;
    end;
  end;

  // Ein normaler Tabwechsel beendet die geteilte Ansicht sicher.
  if (FSplitHost <> nil) and (FTabs.ActivePage <> FSplitLeftTab) then
    StopSplit;
  // Beim Wechsel ALLE Popups der inaktiven PDF-Tabs sofort entfernen.
  // WS_POPUP-Fenster werden sonst unabhaengig von den Tabs angezeigt.
  for TabIndex := 0 to FTabs.PageCount - 1 do
  begin
    Tab := FTabs.Pages[TabIndex];
    if Tab = FTabs.ActivePage then Continue;
    for ControlIndex := 0 to Tab.ControlCount - 1 do
      if Tab.Controls[ControlIndex] is TPDFBrowserForm then
        TPDFBrowserForm(Tab.Controls[ControlIndex]).HideLoadingHintForInactiveTab;
  end;
  if not FAddingPDF then
  begin
    FActivationTimer.Enabled := False;
    FDeferredActivePDF := nil;
  end;
  if (FLeftPDFOverlay <> nil) then
  begin
    if FTabs.ActivePage <> nil then
    begin
      // Overlay direkt im aktiven PDF-Inhaltsbereich, nicht auf der Toolbar.

      FLeftPDFOverlay.Parent := FTabs.ActivePage;

      // Unter den beiden PDF-Werkzeugleisten, nicht auf deren Buttons.
      FLeftPDFOverlay.SetBounds(MulDiv(4, CurrentPPI, 96),
        MulDiv(85, CurrentPPI, 96), MulDiv(79, CurrentPPI, 96),
        MulDiv(24, CurrentPPI, 96));


      FLeftPDFOverlay.BringToFront;

    end
    else
      FLeftPDFOverlay.Visible := False;
  end;

  UpdateSplitMenuState;

  // Beim Mehrfachimport wurden inaktive Tabs absichtlich noch nicht
  // initialisiert. Beim ersten Anwählen muss deshalb der Viewer erzeugt
  // und das PDF-Laden für genau diesen Tab angefordert werden.
  // Bereits erfolgreich geladene PDFs werden nicht erneut geladen.
  if (not FAddingPDF) and (FTabs.ActivePage <> nil) then
    for ControlIndex := 0 to FTabs.ActivePage.ControlCount - 1 do
      if FTabs.ActivePage.Controls[ControlIndex] is TPDFBrowserForm then
      begin
        with TPDFBrowserForm(FTabs.ActivePage.Controls[ControlIndex]) do
        begin
          // Bereits initialisierte Viewer beim Tabwechsel nicht erneut
          // sichtbar schalten oder einen Ladevorgang anfordern.
          if not Visible then
            Show;
          if not PDFNavigationSucceeded then
            RequestPDFLoadFast;
        end;
        Break;
      end;

  RefreshAttachmentPositions;

  UpdateWelcomeView;

  // Erst nach der Aktivierung und dem VCL-Align die Ziel-PDF pruefen.
  // Bei unveraendertem Zoom wird kein Seitenlayout neu aufgebaut.
  // Wiederholte OnChange-Ereignisse derselben Registerkarte duerfen
  // die ausstehende Anpassung nicht staendig neu verzögern.
  if not (FTabFitTimer.Enabled and
          (FTabFitPendingPage = FTabs.ActivePage)) then
  begin
    FTabFitTimer.Enabled := False;
    FTabFitPendingPage := nil;
    if (FTabs.ActivePage <> nil) and
       ((FSplitHost = nil) or not FSplitHost.Visible) and
       (PDFInTab(FTabs.ActivePage) <> nil) then
    begin
      FTabFitPendingPage := FTabs.ActivePage;
      FTabFitRetryCount := 0;
      FTabFitTimer.Enabled := True;
    end;
  end;

  // Nur noch ungeladene PDFs an den asynchronen Lader uebergeben.
  // Ein bereits geladener Tab benoetigt keinen weiteren Lade-Post.
  if (FTabs.ActivePage <> nil) and
     (PDFInTab(FTabs.ActivePage) <> nil) and
     (not PDFInTab(FTabs.ActivePage).PDFNavigationSucceeded) then
    PostMessage(Handle, WM_APP + 193, 0, 0); // Tastaturwechsel.

end;

procedure TPDFTabsForm.WindowMoved(var Msg: TWMMove);
begin
  inherited;
  RememberNormalBounds;
  if WindowState <> wsMinimized then
    RefreshAttachmentPositions;
end;

procedure TPDFTabsForm.WindowResizeSettled(Sender: TObject);
var
  I: Integer;
  Tab: TTabSheet;
  PDF: TPDFBrowserForm;
begin
  FWindowResizeTimer.Enabled := False;
  if (WindowState = wsMinimized) or FFullScreen or (FTabs = nil) then Exit;

  // Im Split-Modus liegen die PDF-Formulare in den beiden Host-Panels.
  if (FSplitHost <> nil) and FSplitHost.Visible then
  begin
    if FSplitLeft <> nil then
      for I := 0 to FSplitLeft.ControlCount - 1 do
        if FSplitLeft.Controls[I] is TPDFBrowserForm then
        begin
          PDF := TPDFBrowserForm(FSplitLeft.Controls[I]);
          PDF.RefreshPDFViewport;
          Break;
        end;
    if FSplitRight <> nil then
      for I := 0 to FSplitRight.ControlCount - 1 do
        if FSplitRight.Controls[I] is TPDFBrowserForm then
        begin
          PDF := TPDFBrowserForm(FSplitRight.Controls[I]);
          PDF.RefreshPDFViewport;
          Break;
        end;
    Exit;
  end;

  Tab := FTabs.ActivePage;
  if Tab = nil then Exit;
  for I := 0 to Tab.ControlCount - 1 do
    if Tab.Controls[I] is TPDFBrowserForm then
    begin
      TPDFBrowserForm(Tab.Controls[I]).RefreshPDFViewport;
      Break;
    end;
end;

procedure TPDFTabsForm.WindowSized(var Msg: TWMSize);
begin
  inherited;
  RememberNormalBounds;
  if Msg.SizeType = SIZE_MINIMIZED then
  begin
    FWindowResizeTimer.Enabled := False;
    HideAllAttachmentWindows;
  end
  else
  begin
    RefreshAttachmentPositions;
    if (FTabs <> nil) and (FTabs.ActivePage <> nil) and
       (FWindowResizeTimer <> nil) then
    begin
      FWindowResizeTimer.Enabled := False;
      FWindowResizeTimer.Enabled := True;
    end;
  end;
end;

procedure TPDFTabsForm.TabContextPopup(Sender: TObject);
var
  I: Integer;
  Item: TMenuItem;
begin
  // Gemeinsamen Verlauf vor jeder Anzeige neu einlesen.
  LoadClosedPDFs;
  FReopenClosedItem.Clear;
  FReopenClosedItem.Caption := Tr('Geschlossene PDFs wieder öffnen');
  FReopenClosedItem.Enabled := FClosedPDFs.Count > 0;
  for I := FClosedPDFs.Count - 1 downto 0 do
  begin
    Item := TMenuItem.Create(FReopenClosedItem);
    Item.Caption := ExtractFileName(FClosedPDFs[I]);
    Item.Hint := FClosedPDFs[I];
    Item.Tag := I;
    Item.OnClick := ReopenSelectedClosedPDF;
    FReopenClosedItem.Add(Item);
  end;
end;

procedure TPDFTabsForm.ReopenSelectedClosedPDF(Sender: TObject);
var
  Index: Integer;
  FileName: string;
begin
  if not (Sender is TMenuItem) then Exit;
  Index := TMenuItem(Sender).Tag;
  if (Index < 0) or (Index >= FClosedPDFs.Count) then Exit;
  // Bestehende Wiederherstellungsroutine weiterverwenden.
  // Erst nach erfolgreichem Öffnen wird der Eintrag entfernt.
  FileName := FClosedPDFs[Index];
  FClosedPDFs.Delete(Index);
  FClosedPDFs.Add(FileName);
  ReopenLastClosedPDF(Sender);
end;

procedure TPDFTabsForm.ReopenLastClosedPDF(Sender: TObject);
var
  FileName: string;
  PDF: TPDFBrowserForm;
begin
  if FClosedPDFs.Count = 0 then Exit;
  FileName := FClosedPDFs[FClosedPDFs.Count - 1];
  if not FileExists(FileName) then
  begin
    // Fehlenden Eintrag auch dauerhaft aus der Wiederherstellungsliste entfernen.
    UpdateClosedPDFHistory(FileName, False);
    PDFModernMessageDlg(Tr('Die PDF-Datei existiert nicht mehr und wurde aus der Liste entfernt:') +
      sLineBreak + FileName, mtWarning, [mbOK], 0);
    Exit;
  end;
  PDF := TPDFBrowserForm.Create(nil);
      PDF.OnGlobalSearch := GlobalSearchClick;
  try
    PDF.PDFFileName := FileName;
    PDF.StandalonePDFMode := False;
    AddPDF(PDF);
    UpdateClosedPDFHistory(FileName, False);
    BringViewerToForeground;
  except
    PDF.Free;
    raise;
  end;
end;

procedure TPDFTabsForm.CMDialogKey(var Message: TCMDialogKey);
var
  Tab: TTabSheet;
  I: Integer;
  PDF: TPDFBrowserForm;
begin
  // TAB wechselt in der Zweifensteransicht direkt zwischen den PDF-Fenstern.
  if (FSplitHost <> nil) and (Message.CharCode = VK_TAB) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    FSplitActiveRight := not FSplitActiveRight;
    UpdateSplitBorders;
    if FSplitActiveRight then
      PDF := PDFInTab(FSplitRightTab)
    else
      PDF := PDFInTab(FSplitLeftTab);
    if (PDF <> nil) and PDF.CanFocus then PDF.SetFocus;
    Message.Result := 1;
    Exit;
  end;
  if (Message.CharCode = VK_TAB) or (Message.CharCode = VK_SPACE) then
  begin
    if FTabs <> nil then
    begin
      Tab := FTabs.ActivePage;
      if Tab <> nil then
        for I := 0 to Tab.ControlCount - 1 do
          if (Tab.Controls[I] is TPDFBrowserForm) and
             TPDFBrowserForm(Tab.Controls[I]).HandleFormDialogKey(Message.CharCode) then
          begin
            Message.Result := 1;
            Exit;
          end;
    end;
  end;
  inherited;
end;

procedure TPDFTabsForm.NavigationApplicationMessage(var Msg: TMsg;
  var Handled: Boolean);
var
  Tab: TTabSheet;
  PDF: TPDFBrowserForm;
  C: TWinControl;
  K: Word;
begin
  if Handled or (Msg.message <> WM_KEYDOWN) then Exit;
  if (Msg.wParam = VK_ESCAPE) and FDraggingTab then
  begin
    FinishTabDrag(False);
    Handled := True;
    Exit;
  end;
  if not (Msg.wParam in [VK_HOME, VK_END, VK_PRIOR, VK_NEXT]) then Exit;
  K := Word(Msg.wParam);
  if not HandleAllocated or (GetForegroundWindow <> Handle) or
     not Enabled or (FTabs = nil) then Exit;
  if (Msg.hwnd <> Handle) and not IsChild(Handle, Msg.hwnd) then Exit;
  if (GetKeyState(VK_MENU) < 0) or (GetKeyState(VK_SHIFT) < 0) or
     ((GetKeyState(VK_CONTROL) < 0) and not (K in [VK_HOME, VK_END])) then Exit;
  C := FindControl(Msg.hwnd);
  if C = nil then C := Screen.ActiveControl;
  while C <> nil do
  begin
    if (C is TCustomEdit) or (C is TCustomComboBox) or
       (C is TCustomRichEdit) or (C is TCustomListBox) or
       (C is TCustomTreeView) then Exit;
    C := C.Parent;
  end;
  Tab := FTabs.ActivePage;
  if FSplitHost <> nil then
    if FSplitActiveRight then Tab := FSplitRightTab else Tab := FSplitLeftTab;
  PDF := PDFInTab(Tab);
  if PDF <> nil then Handled := PDF.NavigateByKey(K);
end;

function TPDFTabsForm.IsShortCut(var Message: TWMKey): Boolean;
var
  Tab: TTabSheet;
  I: Integer;
  PDF: TPDFBrowserForm;
begin
  // Auch dann umschalten, wenn der PDF-Viewer selbst den Tastaturfokus hat.
  if (FSplitHost <> nil) and (Message.CharCode = VK_TAB) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    FSplitActiveRight := not FSplitActiveRight;
    UpdateSplitBorders;
    if FSplitActiveRight then
      PDF := PDFInTab(FSplitRightTab)
    else
      PDF := PDFInTab(FSplitLeftTab);
    if (PDF <> nil) and PDF.CanFocus then PDF.SetFocus;
    Exit(True);
  end;

  // ESC bricht eine vorbereitete Zweifenster-Auswahl ab, ohne Tabs zu schliessen.
  if (Message.CharCode = VK_ESCAPE) and (FSplitHost = nil) and
     (FSplitAnchorTab <> nil) and (FSplitSelectedTab <> nil) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
     (GetKeyState(VK_SHIFT) >= 0) then
  begin
    FSplitSelectedTab := nil;
    FSplitAnchorTab := FTabs.ActivePage;
    UpdateSplitMenuState;
    FTabs.Invalidate;
    Exit(True);
  end;

  // ESC entfernt zuerst Suchmarkierungen, statt die PDF-Registerkarte zu schliessen.
  if (Message.CharCode = VK_ESCAPE) and not FFullScreen and
     (GetForegroundWindow = Handle) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
     (GetKeyState(VK_SHIFT) >= 0) then
  begin
    Tab := FTabs.ActivePage;
    if Tab <> nil then
      for I := 0 to Tab.ControlCount - 1 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          PDF := TPDFBrowserForm(Tab.Controls[I]);
          if PDF.HasPDFSearchHighlights then
          begin
            PDF.ClearPDFSearchHighlights;
            Exit(True);
          end;
          Break;
        end;
  end;
  if (Message.CharCode = VK_F1) and (GetForegroundWindow = Handle) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
     (GetKeyState(VK_SHIFT) >= 0) then
  begin
    ShowViewerHelp(Self);
    Exit(True);
  end;
  if (Message.CharCode = Ord('W')) and (GetForegroundWindow = Handle) and
     (GetKeyState(VK_CONTROL) < 0) and (GetKeyState(VK_MENU) >= 0) and
     (GetKeyState(VK_SHIFT) >= 0) then
  begin
    CloseActive(Self);
    Exit(True);
  end;
  // Im Vollbild ist das PDF-Formular direkt an Self angehaengt,
  // nicht mehr an das TabSheet. Deshalb separat behandeln.
  if FFullScreen and (FFullScreenPDF <> nil) and
     (GetForegroundWindow = Handle) and (GetKeyState(VK_CONTROL) < 0) and
     (GetKeyState(VK_MENU) >= 0) and
     (Message.CharCode in [VK_OEM_PLUS, VK_ADD, VK_OEM_MINUS, VK_SUBTRACT]) then
  begin
    FFullScreenPDF.ZoomPDF(Message.CharCode in [VK_OEM_PLUS, VK_ADD]);
    Exit(True);
  end;
  // Browser-typischer Zoom: Strg+Plus, Strg+Minus und Ziffernblock.
  if (GetForegroundWindow = Handle) and (GetKeyState(VK_CONTROL) < 0) and
     (GetKeyState(VK_MENU) >= 0) and
     (Message.CharCode in [VK_OEM_PLUS, VK_ADD, VK_OEM_MINUS, VK_SUBTRACT]) then
  begin
    Tab := FTabs.ActivePage;
    if Tab <> nil then
      for I := 0 to Tab.ControlCount - 1 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          PDF := TPDFBrowserForm(Tab.Controls[I]);
          PDF.ZoomPDF(Message.CharCode in [VK_OEM_PLUS, VK_ADD]);
          Exit(True);
        end;
  end;
  // F11 auch dann erfassen, wenn eine Schaltfläche oder PDF-Seite den Fokus hat.
  if (Message.CharCode = VK_F11) and (GetForegroundWindow = Handle) then
  begin
    ToggleFullScreen;
    Exit(True);
  end;
  // ESC verlässt im Vollbild zuerst den Vollbildmodus, statt den Tab zu schließen.
  if (Message.CharCode = VK_ESCAPE) and FFullScreen and
     (GetForegroundWindow = Handle) then
  begin
    ToggleFullScreen;
    Exit(True);
  end;
  // F3/Shift+F3 zentral behandeln, auch wenn eine Toolbar-Schaltfläche
  // oder die Registerkarte den Tastaturfokus hat.
  if (Message.CharCode = VK_F3) and (GetForegroundWindow = Handle) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    // Im geteilten Modus ist das PDF unter dem aktiven Teilfenster
    // massgeblich; die PDF-Formulare liegen dort nicht direkt im Tab.
    if FSplitHost <> nil then
    begin
      if FSplitActiveRight then
        PDF := PDFInTab(FSplitRightTab)
      else
        PDF := PDFInTab(FSplitLeftTab);
      if PDF <> nil then
      begin
        if GetKeyState(VK_SHIFT) < 0 then
          PDF.NextPDFSearchMatch(-1)
        else
          PDF.NextPDFSearchMatch(1);
        Exit(True);
      end;
    end;
    Tab := FTabs.ActivePage;
    if Tab <> nil then
      for I := 0 to Tab.ControlCount - 1 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          PDF := TPDFBrowserForm(Tab.Controls[I]);
          if GetKeyState(VK_SHIFT) < 0 then
            PDF.NextPDFSearchMatch(-1)
          else
            PDF.NextPDFSearchMatch(1);
          Exit(True);
        end;
  end;
  // Nur die aktive PDF-Anzeige darf diese Kürzel behandeln.
  // Keine globale Registrierung für Strg+A: so bleibt das Hauptprogramm unabhängig.
  if (GetForegroundWindow = Handle) and
     (GetKeyState(VK_CONTROL) < 0) and
     (GetKeyState(VK_MENU) >= 0) and
     (Message.CharCode in [Ord('A'), Ord('C'), Ord('F')]) then
  begin
    // In Eingabefeldern haben Strg+A/Strg+C die normalen Windows-Funktionen.
    if (Message.CharCode in [Ord('A'), Ord('C')]) and
       (Screen.ActiveControl is TCustomEdit) then
      Exit(inherited IsShortCut(Message));
    // Strg+A bleibt für die übliche Funktion "Alles auswählen" reserviert.
    // Nur Strg+Umschalt+A öffnet die Registerkartensuche.
    if Message.CharCode = Ord('A') then
    begin
      if GetKeyState(VK_SHIFT) < 0 then
      begin
        // Bei erfolgreicher Hotkey-Registrierung verarbeitet WM_HOTKEY
        // die Kombination auch bei Fokus im separaten Suchfenster.
        if not FLocalTabSearchHotkeyRegistered then
          TabSearchClick(FTabSearchButton);
        Exit(True);
      end;
      Tab := FTabs.ActivePage;
      if Tab <> nil then
        for I := 0 to Tab.ControlCount - 1 do
          if Tab.Controls[I] is TPDFBrowserForm then
          begin
            TPDFBrowserForm(Tab.Controls[I]).SelectAllPDFText;
            Exit(True);
          end;
      Exit(True);
    end;
    if Message.CharCode = Ord('C') then
    begin
      Tab := FTabs.ActivePage;
      if Tab <> nil then
        for I := 0 to Tab.ControlCount - 1 do
          if Tab.Controls[I] is TPDFBrowserForm then
          begin
            TPDFBrowserForm(Tab.Controls[I]).CopyPDFText;
            Exit(True);
          end;
      Exit(True);
    end;
    if GetKeyState(VK_SHIFT) < 0 then
      Exit(inherited IsShortCut(Message));
    Tab := FTabs.ActivePage;
    if Tab <> nil then
      for I := 0 to Tab.ControlCount - 1 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          PDF := TPDFBrowserForm(Tab.Controls[I]);
          LocalSearchMenuClick(Self);
          Exit(True);
        end;
  end;
  Result := inherited IsShortCut(Message);
end;

procedure TPDFTabsForm.WMRefreshAfterFullScreen(var Msg: TMessage);
var
  Tab: TTabSheet;
  I: Integer;
begin
  // Erst nach der Wiederherstellung der Fenster-/Tab-Geometrie rendern.
  if FFullScreen then
  begin
    if FFullScreenPDF <> nil then
      FFullScreenPDF.RefreshPDFViewport;
    Exit;
  end;
  Tab := FTabs.ActivePage;
  if Tab = nil then Exit;
  for I := 0 to Tab.ControlCount - 1 do
    if Tab.Controls[I] is TPDFBrowserForm then
    begin
      TPDFBrowserForm(Tab.Controls[I]).RefreshPDFViewport;
      Break;
    end;
end;

procedure TPDFTabsForm.ToggleFullScreen;
var
  M: TMonitor;
  I: Integer;
  Tab: TTabSheet;
  PDF: TPDFBrowserForm;
begin
  // Beim F11-Wechsel werden Parent, Tabs, Toolbar und Fensterrahmen
  // mehrfach geaendert. Die Zwischenzustaende nicht sichtbar zeichnen.
  SendMessage(Handle, WM_SETREDRAW, 0, 0);
  try
    if not FFullScreen then
  begin
    FFullScreenBounds := BoundsRect;
    FFullScreenWindowState := WindowState;
    FFullScreenBorderStyle := BorderStyle;
    FFullScreenTabsVisible := FTabs.Visible;
    FFullScreenEmptyStripVisible := FEmptyTabStrip.Visible;
    FFullScreenPDF := nil;
    FFullScreenPDFTab := nil;
    Tab := FTabs.ActivePage;
    if Tab <> nil then
      for I := 0 to Tab.ControlCount - 1 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          FFullScreenPDF := TPDFBrowserForm(Tab.Controls[I]);
          FFullScreenPDFTab := Tab;
          Break;
        end;
    if FFullScreenPDF = nil then Exit;
    M := Screen.MonitorFromWindow(Handle);
    if M = nil then M := Screen.PrimaryMonitor;
    FFullScreen := True;
    // Das PageControl samt Reiterleiste komplett ausblenden. Ein
    // TabHeight von 1 laesst bei 4K/DPI einen sichtbaren Rest stehen.
    PDF := FFullScreenPDF;
    // Die VCL darf das eingebettete PDF-Formular beim Wechsel
    // zwischen TabSheet und Hauptfenster nicht erneut skalieren.
    // Sonst werden Toolbar-Schriften und Schaltflaechen nach F11 kleiner.
    FFullScreenPDFScaled := PDF.Scaled;
    PDF.Scaled := False;
    PDF.DisableAlign;
    try
      PDF.Align := alNone;
      PDF.Parent := Self;
    finally
      PDF.EnableAlign;
    end;
    FViewerHeader.Visible := False;
    FEmptyTabStrip.Visible := False;
    FTabs.Visible := False;
    WindowState := wsNormal;
    BorderStyle := bsNone;
    SetBounds(M.BoundsRect.Left, M.BoundsRect.Top,
      M.BoundsRect.Right - M.BoundsRect.Left,
      M.BoundsRect.Bottom - M.BoundsRect.Top);
    PDF.Align := alClient;
    PDF.BringToFront;
    PDF.SetFullScreenDisplay(True);
    // Erst nach dem Reparenting sind die neuen Clientmasse stabil.
    PostMessage(Handle, WM_APP + 210, 0, 0);
  end
  else
  begin
    FFullScreen := False;
    PDF := FFullScreenPDF;
    if (PDF <> nil) and (FFullScreenPDFTab <> nil) then
    begin
      PDF.SetFullScreenDisplay(False);
      PDF.DisableAlign;
      try
        PDF.Align := alNone;
        PDF.Parent := FFullScreenPDFTab;
        PDF.Align := alClient;
      finally
        PDF.EnableAlign;
      end;
      // Erst nach dem Rueckwechsel den urspruenglichen Zustand
      // wiederherstellen. Keine weitere DPI-Konvertierung ausloesen.
      PDF.Scaled := FFullScreenPDFScaled;
    end;
    BorderStyle := FFullScreenBorderStyle;
    FViewerHeader.Visible := True;
    FEmptyTabStrip.Visible := FFullScreenEmptyStripVisible;
    FTabs.Visible := FFullScreenTabsVisible;
    BoundsRect := FFullScreenBounds;
    WindowState := FFullScreenWindowState;
    // Nach dem Reparenting und der Rueckkehr zu den normalen Bounds
    // sind die Clientmasse erst im naechsten Nachrichtenzyklus stabil.
    PostMessage(Handle, WM_APP + 210, 0, 0);
    FFullScreenPDF := nil;
    FFullScreenPDFTab := nil;
  end;
  finally
    SendMessage(Handle, WM_SETREDRAW, 1, 0);
    // Erst die fertige Vollbild-/Normalansicht neu zeichnen.
    RedrawWindow(Handle, nil, 0,
      RDW_INVALIDATE or RDW_ALLCHILDREN or RDW_NOERASE or RDW_UPDATENOW);
  end;
end;

procedure TPDFTabsForm.ViewerKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  Tab: TTabSheet;
  I: Integer;
  PDF: TPDFBrowserForm;
begin
  if (Key = VK_F8) and
     ((Shift = []) or (Shift = [ssShift])) then
  begin
    Tab := FTabs.ActivePage;
    if Tab <> nil then
      for I := 0 to Tab.ControlCount - 1 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          if ssShift in Shift then
            TPDFBrowserForm(Tab.Controls[I]).FocusAdjacentFormWidget(-1)
          else
            TPDFBrowserForm(Tab.Controls[I]).FocusAdjacentFormWidget(1);
          Key := 0;
          Exit;
        end;
  end;
  if (Key = VK_F7) and (Shift = []) then
  begin
    Tab := FTabs.ActivePage;
    if Tab <> nil then
      for I := 0 to Tab.ControlCount - 1 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          TPDFBrowserForm(Tab.Controls[I]).ShowRequiredFieldsReport;
          Key := 0;
          Exit;
        end;
  end;
  if (Key = Ord('F')) and (Shift = [ssCtrl, ssShift]) then
  begin
    GlobalSearchClick(Self);
    Key := 0;
    Exit;
  end;
  if (Key = VK_F1) and (Shift = []) then
  begin
    ShowViewerHelp(Self);
    Key := 0;
    Exit;
  end;
  // Strg+D oeffnet den vorhandenen PDFium-Dialog fuer Dokumenteigenschaften.
  if (Key = Ord('D')) and (Shift = [ssCtrl]) then
  begin
    Tab := FTabs.ActivePage;
    if (FSplitHost <> nil) and FSplitActiveRight then
      Tab := FSplitRightTab;
    PDF := PDFInTab(Tab);
    if PDF <> nil then
      PDF.ShowDocumentProperties;
    Key := 0;
    Exit;
  end;
  if (Key = Ord('S')) and (Shift = [ssCtrl]) then
  begin
    Tab := FTabs.ActivePage;
    if (FSplitHost <> nil) and FSplitActiveRight then
      Tab := FSplitRightTab;
    PDF := PDFInTab(Tab);
    if PDF <> nil then PDF.SaveUnsavedPDFChanges;
    Key := 0;
    Exit;
  end;
  if (Key = Ord('W')) and (Shift = [ssCtrl]) then
  begin
    CloseActive(Self);
    Key := 0;
    Exit;
  end;
  if (Key = Ord('O')) and (Shift = [ssCtrl]) then
  begin
    OpenPDFClick(Self);
    Key := 0;
    Exit;
  end;
  if (Key = VK_F11) and (Shift = []) then
  begin
    ToggleFullScreen;
    Key := 0;
    Exit;
  end;
  if (Key = VK_ESCAPE) and FFullScreen then
  begin
    ToggleFullScreen;
    Key := 0;
    Exit;
  end;
  if (Key = VK_ESCAPE) and (Shift = []) and (FSplitHost = nil) and
     (FSplitAnchorTab <> nil) and (FSplitSelectedTab <> nil) then
  begin
    FSplitSelectedTab := nil;
    FSplitAnchorTab := FTabs.ActivePage;
    UpdateSplitMenuState;
    FTabs.Invalidate;
    Key := 0;
    Exit;
  end;
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Tab := FTabs.ActivePage;
    if Tab <> nil then
      for I := 0 to Tab.ControlCount - 1 do
        if Tab.Controls[I] is TPDFBrowserForm then
        begin
          PDF := TPDFBrowserForm(Tab.Controls[I]);
          if PDF.HasPDFSearchHighlights then
          begin
            PDF.ClearPDFSearchHighlights;
            Key := 0;
            Exit;
          end;
          Break;
        end;
  end;
  if (Key <> VK_ESCAPE) or (Shift <> []) then Exit;
  // Erst eine sichtbare Anlagenliste schließen, danach den PDF-Tab.
  Tab := FTabs.ActivePage;
  if Tab = nil then Exit;
  for I := 0 to Tab.ControlCount - 1 do
    if Tab.Controls[I] is TPDFBrowserForm then
    begin
      PDF := TPDFBrowserForm(Tab.Controls[I]);
      if (PDF.AttachmentWindowHandle <> 0) and
         IsWindow(PDF.AttachmentWindowHandle) and
         IsWindowVisible(PDF.AttachmentWindowHandle) then
      begin
        ShowWindow(PDF.AttachmentWindowHandle, SW_HIDE);
        SetWindowPos(PDF.AttachmentWindowHandle, HWND_NOTOPMOST,
          0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
        Key := 0;
        Exit;
      end;
      Break;
    end;
  CloseActive(Self);
  Key := 0;
end;

procedure TPDFTabsForm.PDFDisposalTimerTick(Sender: TObject);
var
  PDF: TPDFBrowserForm;

  TempPDFFile: string;
  ButtonAncestor: TWinControl;
begin
  FPDFDisposalTimer.Enabled := False;
  if FTabCloseInProgress then
  begin
    if FPendingPDFDisposals.Count > 0 then
      FPDFDisposalTimer.Enabled := True;
    Exit;
  end;
  if FPendingPDFDisposals.Count = 0 then Exit;

  PDF := TPDFBrowserForm(FPendingPDFDisposals[0]);
  FPendingPDFDisposals.Delete(0);
  TempPDFFile := PDF.PDFFileName;

  try


    // Der gemeinsame Split-Button darf nicht mit der Toolbar des
    // zu zerstoerenden PDF-Formulars freigegeben werden.
    if (FTabSplitButton <> nil) and (FLeftPDFOverlay <> nil) then
    begin
      ButtonAncestor := FTabSplitButton.Parent;
      while (ButtonAncestor <> nil) and (ButtonAncestor <> PDF) do
        ButtonAncestor := ButtonAncestor.Parent;

      if ButtonAncestor = PDF then
      begin

        FTabSplitButton.Parent := FLeftPDFOverlay;

      end;
    end;
    PDF.Free;


    if IsFreePDFTempAttachment(TempPDFFile) then
      ReleasePDFAttachmentTemp(TempPDFFile);
  finally
    if FPendingPDFDisposals.Count > 0 then
      FPDFDisposalTimer.Enabled := True;
  end;
end;

procedure TPDFTabsForm.HomeMenuClick(Sender: TObject);
var
  Question: string;
begin
  // Die Startseite wird bereits angezeigt: nichts schliessen.
  if (FTabs = nil) or (FTabs.PageCount = 0) or FTabCloseInProgress then Exit;

  if SameText(PDFLanguage, 'en') then
    Question := 'Do you want to close all open tabs and return to the start page?'
  else
    Question := 'Möchten Sie alle geöffneten Registerkarten schließen ' +
      'und zur Startseite zurückkehren?';

  if PDFModernMessageDlg(Question, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  // Die bestehende Speicherabfrage bietet Speichern, Nicht speichern
  // und Abbrechen. Bei Abbrechen oder Speicherfehler bleibt alles offen.
  if not ConfirmCloseUnsavedPDFs(False) then Exit;

  if FTabSearchForm <> nil then FTabSearchForm.Hide;
  HideAllAttachmentWindows;
  ClearAllPDFTabs;
  UpdateWelcomeView;
end;

procedure TPDFTabsForm.CloseActive(Sender: TObject);
var
  Tab: TTabSheet;
  PDF: TPDFBrowserForm;
  I: Integer;
  ClosedIndex, NextIndex: Integer;
  KeepTab: TTabSheet;
  OldUpdatingTabLayout: Boolean;

begin

  if FTabCloseInProgress then Exit;
  FTabCloseInProgress := True;
  try
  if (FCloseTargetTab <> nil) and (FCloseTargetTab.PageControl = FTabs) then
    Tab := FCloseTargetTab
  else
    Tab := FTabs.ActivePage;
  if Tab = nil then Exit;

  if not ConfirmCloseUnsavedPDFs(True) then
  begin
    if (FCloseRestoreTab <> nil) and
       (FCloseRestoreTab.PageControl = FTabs) then
      FTabs.ActivePage := FCloseRestoreTab;
    Exit;
  end;

  // Beim Schliessen per X auf einem inaktiven Tab die zuvor sichtbare
  // PDF erhalten. Beim Schliessen des aktiven Tabs bleibt die Nachbarwahl.
  if (FTabs.ActivePage <> Tab) then
    KeepTab := FTabs.ActivePage
  else if (FCloseRestoreTab <> nil) and (FCloseRestoreTab <> Tab) and
          (FCloseRestoreTab.PageControl = FTabs) then
    KeepTab := FCloseRestoreTab
  else
    KeepTab := nil;
  ClosedIndex := Tab.PageIndex;
  OldUpdatingTabLayout := FUpdatingTabLayout;
  FUpdatingTabLayout := True;
  DisableAlign;
  FTabs.DisableAlign;
  try
  // Ein noch ausstehender Wechsel darf nicht auf ein geschlossenes PDF zeigen.
  FActivationTimer.Enabled := False;
  FDeferredActivePDF := nil;
  PDF := nil;
  for I := 0 to Tab.ControlCount - 1 do
    if Tab.Controls[I] is TPDFBrowserForm then
    begin
      PDF := TPDFBrowserForm(Tab.Controls[I]);
      Break;
    end;
  if PDF <> nil then
  begin
    if Tab = FTabs.ActivePage then RememberLastZoom(PDF);
    if (PDF.PDFFileName <> '') and not IsFreePDFTempAttachment(PDF.PDFFileName) then
    begin

      UpdateClosedPDFHistory(PDF.PDFFileName, True);

    end;
    // Vor dem Entfernen des Parent unsichtbar machen. Sonst wird
    // das eingebettete Formular kurz ein eigenstaendiges Fenster
    // und kann das Registerkartenfenster nach hinten verdraengen.

    PDF.Hide;

    // Das sichtbare Register sofort entfernen; PDFium wird erst nach
    // Rueckkehr zur Windows-Nachrichtenschleife auf dem UI-Thread freigegeben.
    // Niemals VCL/PDFium-Controls in einem Worker-Thread zerstoeren.
    // Ein eingebettetes Formular darf bis zu seiner Freigabe nicht
    // ohne übergeordnetes Fenster bleiben (VCL: InvalidOperation).
    // Verstecktes PDF-Formular vom Parent loesen.
    // Bei einer VCL-Ausnahme auf das bisherige Verhalten zurueckfallen.

    // Eingebettete, noch nie aktivierte PDF-Formulare nicht parentlos machen:
    // Parent := nil kann einen Handle-Wechsel und VCL-Nachrichten ausloesen,
    // waehrend die PDF-Ansicht noch nicht initialisiert wurde.
    // Bis zur verzoegerten Freigabe bleibt Self ein gueltiger Parent.
    PDF.Parent := Self;
    PDF.Visible := False;
    if FPendingPDFDisposals.IndexOf(PDF) < 0 then
      FPendingPDFDisposals.Add(PDF);
    FPDFDisposalTimer.Enabled := True;

    // Temporaere Anlagen erst beim tatsaechlichen Freigeben bereinigen.

  end;

  // Reparatur: Das Overlay ist mit Self als Owner erstellt, kann aber
  // als Child des zu schliessenden Tabs durch Tab.Free mitzerstoert werden.
  // Vor dem Freigeben an das langlebige PageControl umhaengen.
  if (FLeftPDFOverlay <> nil) and (FLeftPDFOverlay.Parent = Tab) then
  begin

    FLeftPDFOverlay.Visible := False;
    FLeftPDFOverlay.Parent := FTabs;

  end;
  // Zielseite aktivieren, solange die zu schliessende Seite noch lebt.
  // FAddingPDF verhindert die normale, hier unerwuenschte Wechsel-Nacharbeit.
  if (FTabs.PageCount > 1) and (FTabs.ActivePage = Tab) then
  begin
    if KeepTab <> nil then
      NextIndex := KeepTab.PageIndex
    else if ClosedIndex < FTabs.PageCount - 1 then
      NextIndex := ClosedIndex + 1
    else
      NextIndex := ClosedIndex - 1;

    FAddingPDF := True;
    try
      FTabs.ActivePageIndex := NextIndex;
    finally
      FAddingPDF := False;
    end;

  end;
  // Vor Tab.Free alle Verweise auf die Seite entfernen.
  // Nur Zeiger vergleichen, keine möglicherweise ungültigen Objekte dereferenzieren.

  if FSplitLeftTab = Tab then
  begin
    FSplitLeftTab := nil;

  end;
  if FSplitRightTab = Tab then
  begin
    FSplitRightTab := nil;

  end;
  if FSplitAnchorTab = Tab then
  begin
    FSplitAnchorTab := nil;

  end;
  if FSplitSelectedTab = Tab then
  begin
    FSplitSelectedTab := nil;

  end;
  if FSplitLastSelectedTab = Tab then
  begin
    FSplitLastSelectedTab := nil;

  end;
  if FFullScreenPDFTab = Tab then
  begin
    FFullScreenPDFTab := nil;

  end;


  Tab.Free;
  finally
    try
      FTabs.EnableAlign;
    finally
      try
        EnableAlign;
      finally
        FUpdatingTabLayout := OldUpdatingTabLayout;
      end;
    end;
  end;

  UpdateTabCount;

  if FTabs.PageCount > 0 then
  begin
    // Rechten Nachbarn bevorzugen. Nach Tab.Free rueckt er auf
    // den bisherigen Index nach. Nur beim letzten Tab nach links.
    if KeepTab <> nil then
      NextIndex := KeepTab.PageIndex
    else if ClosedIndex < FTabs.PageCount then
      NextIndex := ClosedIndex
    else
      NextIndex := FTabs.PageCount - 1;
    if FTabs.ActivePageIndex <> NextIndex then
    begin
      FAddingPDF := True;
      try
        FTabs.ActivePageIndex := NextIndex;
      finally
        FAddingPDF := False;
      end;
    end;

    // Keine PDF-Initialisierung innerhalb des Schliessereignisses.
    // PDFium/VCL kann dabei noch Nachrichten der entfernten Registerkarte
    // verarbeiten. Die Anzeige erfolgt nach Rueckkehr zur Message-Queue
    // ueber die bereits vorhandene WM_APP + 193-Aktivierung.
    // Falls das Overlay zum Schutz vor Tab.Free umgehaengt wurde,
    // nach dem Seitenwechsel wieder an die aktive, lebende Seite binden.
    // Beim Schliessen kein Overlay auf die neue Seite umhaengen:
    // das erzeugt VCL-Parent/Resize-Nachrichten, waehrend Tab.Free
    // und die Seitenaktivierung noch abgewickelt werden.
    // Das Overlay bleibt voruebergehend am langlebigen FTabs.
    // Die normale Aktivierungsnachricht richtet die PDF-Ansicht ein.
    if KeepTab = nil then
    begin
      PostMessage(Handle, WM_APP + 193, 0, 0);
      RefreshAttachmentPositions;
    end;

    // Beim Schliessen eines inaktiven Tabs keinen Fokus erzwingen.
    if (KeepTab = nil) and Visible and HandleAllocated then
    begin
      BringToFront;
      SetForegroundWindow(Handle);
    end;
  end;
  if FTabs.PageCount = 0 then
  begin
    FFirstPDFInitialized := False;
    if PDFTabsExplorerOnlyProcess then
    begin
      if PDFTabsMainFormWasShown then
        Hide
      else
        Close;
    end
    else if Application.MainForm = Self then
      UpdateWelcomeView
    else
      Hide;
  end;

  finally
    FTabCloseInProgress := False;
  end;
end;

procedure TPDFTabsForm.TabDoubleClick(Sender: TObject);
var
  P: TPoint;
  TabIndex: Integer;
begin
  // Nur Doppelklick direkt auf einem Register, nicht auf der freien Leiste.
  GetCursorPos(P);
  P := FTabs.ScreenToClient(P);
  TabIndex := FTabs.IndexOfTabAt(P.X, P.Y);
  if (TabIndex < 0) or (TabIndex >= FTabs.PageCount) then Exit;
  FTabs.ActivePageIndex := TabIndex;
  CloseActive(Sender);
end;

procedure TPDFTabsForm.TabMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin

  if Button = mbLeft then
  begin
    FSplitShiftTab := -1;
    if not (ssShift in Shift) then
      FSplitLastSelectedTab := FTabs.ActivePage;
    if ssShift in Shift then
    begin
      FSplitShiftTab := FTabs.IndexOfTabAt(X, Y);
      if not IsSplitPDFTab(FSplitAnchorTab) or
         (FSplitShiftTab < 0) or
         not IsSplitPDFTab(FTabs.Pages[FSplitShiftTab]) then
        FSplitShiftTab := -1;
      FSplitAnchorTab := FTabs.ActivePage;
      FDragTabIndex := -1;
      Exit;
    end;
    FDragTabIndex := FTabs.IndexOfTabAt(X, Y);
    if (FDragTabIndex >= 0) and
       PtInRect(TabCloseRect(FDragTabIndex), Point(X, Y)) then
    begin
      // Fallback, falls das native MouseDown nicht ueber den WindowProc-Hook
      // erfasst wurde. Eine bereits gesicherte Referenz niemals ueberschreiben.
      if (FCloseRestoreTab = nil) and (FTabs.ActivePage <> nil) and
         (FTabs.Pages[FDragTabIndex] <> FTabs.ActivePage) then
        FCloseRestoreTab := FTabs.ActivePage;
      FDragTabIndex := -1;
    end
    else
      FCloseRestoreTab := nil;
    FDragStartPoint := Point(X, Y);
    FDraggingTab := False;
    Exit;
  end;
  if Button <> mbMiddle then Exit;
  for I := 0 to FTabs.PageCount - 1 do
    if PtInRect(FTabs.TabRect(I), Point(X, Y)) then
    begin
      FAddingPDF := True;
      try
        FTabs.ActivePageIndex := I;
      finally
        FAddingPDF := False;
      end;
      CloseActive(Sender);
      Break;
    end;
end;

procedure ShowEmptyPDFViewer;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  CmdLine: string;
begin
  // Vom Hauptprogramm aus einen unabhaengigen Viewer starten. Dieser
  // ueberlebt das Beenden des Hauptprogramms (auch ohne geoeffnete PDF).
  if not PDFTabsExplorerOnlyProcess and
     ((PDFTabsWindow = nil) or not PDFTabsWindow.Visible) then
  begin
    CmdLine := '"' + ParamStr(0) + '" --viewer-empty';
    FillChar(SI, SizeOf(SI), 0);
    SI.cb := SizeOf(SI);
    FillChar(PI, SizeOf(PI), 0);
    if CreateProcess(PChar(ParamStr(0)), PChar(CmdLine), nil, nil,
      False, 0, nil, nil, SI, PI) then
    begin
      CloseHandle(PI.hThread);
      CloseHandle(PI.hProcess);
      Exit;
    end;
    PDFModernMessageDlg(Tr('Der eigenständige PDF-Anzeiger konnte nicht gestartet werden.'),
      mtError, [mbOK], 0);
    Exit;
  end;
  if PDFTabsWindow = nil then
    PDFTabsWindow := TPDFTabsForm.Create(Application);
  if not PDFTabsWindow.Visible then
  begin
    PDFTabsWindow.Show;
  end
  else
  begin
    if PDFTabsWindow.WindowState = wsMinimized then
      PDFTabsWindow.WindowState := wsNormal;
    PDFTabsWindow.BringToFront;
  end;
end;

procedure ShowPDFInTabs(APDF: TPDFBrowserForm);
var
  I, J: Integer;
  Existing: TPDFBrowserForm;
  Tab: TTabSheet;
  RequestedFile, RequestedSearch: string;
begin
  if APDF = nil then Exit;
  if PDFTabsWindow = nil then
    PDFTabsWindow := TPDFTabsForm.Create(Application);

  // Zentraler Einstieg fuer ALLE Aufrufer: vorhandenes Viewerfenster
  // wiederverwenden und bereits geoeffnete PDF-Dateien aktivieren.
  RequestedFile := ExpandFileName(APDF.PDFFileName);
  RequestedSearch := APDF.SearchTerm;
  Existing := nil;
  if PDFTabsWindow.FTabs <> nil then
    for I := 0 to PDFTabsWindow.FTabs.PageCount - 1 do
    begin
      Tab := PDFTabsWindow.FTabs.Pages[I];
      if SameText(ExpandFileName(Tab.Hint), RequestedFile) then
      begin
        for J := 0 to Tab.ControlCount - 1 do
          if Tab.Controls[J] is TPDFBrowserForm then
          begin
            Existing := TPDFBrowserForm(Tab.Controls[J]);
            Break;
          end;
        if Existing <> nil then Break;
      end;
    end;

  if Existing <> nil then
  begin
    PDFTabsWindow.ActivatePDF(Existing);
    if RequestedSearch <> '' then
      Existing.SearchTerm := RequestedSearch;
    // Der uebergebene Formularentwurf wird nicht mehr benoetigt.
    APDF.Free;
  end
  else
    PDFTabsWindow.AddPDF(APDF);

  // Auch beim Aufruf aus Hauptprogramm/Suche den PDF-Anzeiger aktivieren.
  // Keine dauerhafte TopMost-Einstellung: andere Fenster bleiben nutzbar.
  if not PDFTabsWindow.FInitialWindowOffscreen then
  begin
    if IsIconic(PDFTabsWindow.Handle) then
      ShowWindow(PDFTabsWindow.Handle, SW_RESTORE);
    PDFTabsWindow.BringToFront;
    SetForegroundWindow(PDFTabsWindow.Handle);
  end;
end;

end.
