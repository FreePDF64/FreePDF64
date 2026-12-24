//
// Programmname: FreePDF64
//
// Zweck dieses Programms:
// Erstellung von PDF/PS/JPEG/TIFF/TXT-Dateien aus u.a. Postscript-Dateien.
// Goodie: Die zu erzeugenden Dateien werden in das Eingabeverzeichnis
// gedruckt (über FreePDF64 Postscript-Drucker) oder kopiert und sind nach Erstellung als
// PDF-Datei(en) oder im anderen gewünschten Format im Zielverzeichnis!
//
// Was braucht man außer 'FreePDF64' noch:
// - GhostScript
// - PDFium
// - ExifTool
// - QPDF
//
// Angefangen im:    Dezember 2021
// Programmiert mit: Embarcadero Delphi 13.1 Community Edition
//
// Hinweis: Wenn ein Formular erzeugt wird und seine Eigenschaft
// Visible auf True gesetzt ist, werden die folgenden
// Ereignisse in der angegebenen Reihenfolge ausgelöst:
// 1.  OnCreate
// 2.  OnShow        -> Form erscheint
// 3.  OnPaint
// 4.  OnActivate
// 5.  OnResize
// 6.  ARBEITEN MIT DEM PROGRAMM
// 7.  PROGRAMM BEENDEN
// 8.  OnCloseQuery
// 9.  OnClose
// 10. OnHide        -> Form verschwindet
// 11. OnDestroy
//

unit FreePDF64_Unit;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.CommCtrl,
  Winapi.UxTheme,
  Winapi.Dwmapi,
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  System.Variants,
  System.Classes,
  System.Types,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Dialogs,
  Vcl.StdCtrls,
  Vcl.Samples.Gauges,
  Vcl.ComCtrls,
  Vcl.Buttons,
  Vcl.ExtCtrls,
  LMDControl,
  LMDShList,
  LMDShMisc,
  IniFiles,
  LMDCustomComponent,
  LMDShBase,
  LMDShItem,
  LMDShController,
  LMDShFolder,
  Vcl.ToolWin,
  LMDShTree,
  LMDShActions,
  System.Actions,
  Vcl.ActnList,
  System.ImageList,
  Vcl.ImgList,
  LMDShConsoleView,
  LMDShDlg,
  LMDShCombo,
  LMDShDriveListBox,
  Vcl.Menus, LMDShListDlg, uFreePDFZipList, uFreePDFOneDrive,
  uFreePDFDirectorySizes,
  LMDShConsts,
  ShellAPI,
  FileCtrl,
  System.UITypes,
  TlHelp32,
  Printers,
  Registry,
  WinSpool,
  ShlObj,
  LMDUnicodeDialogs,
  ActiveX,
  ComObj, MMSystem, JPEG, GDIPAPI, GDIPOBJ,
  Vcl.VirtualImageList, Vcl.BaseImageCollection, Vcl.ImageCollection,
  Vcl.AppEvnts, System.Win.TaskbarCore, Vcl.Taskbar,
  LMDVersionInfo, Vcl.OleCtrls, SHDocVw, Winapi.PsAPI;

const
  WM_TASKBAREVENT = WM_USER + 1; // Taskbar message
  OneKB = 1024;
  OneMB = OneKB * OneKB;
  OneGB = OneKB * OneMB;
  OneTB = Int64(OneKB) * OneGB;

  FOLDERID_UserProfiles: TGUID = '{0762D272-C50A-4BB0-A382-697DCD729B80}';
  FOLDERID_ProgramFiles: TGUID = '{905E63B6-CDF3-4F11-8E03-FFB7CFB0FCB3}';
  FOLDERID_ProgramFilesX86: TGUID = '{7C5A40EF-A0FB-4BFC-874A-C0F2E0B9FA8E}';

  WM_START_IN_TRAY = WM_APP + 100;
  WM_ACTIVATE_FREEPDF_MAIN = WM_APP + 194;
  FP_MAIN_HOTKEY_ID = 1;
  FP_HOTKEY_NOREPEAT = $4000; // MOD_NOREPEAT, auch bei aelteren Delphi-Headers
  FP_MAIN_HOTKEY_INI = 'Global Show Hotkey';
  FP_MAIN_HOTKEY_CAPTION = 'Globaler Hotkey: Strg+Alt+F';

type
  TProcessMemoryCountersEx2 = record
    cb: DWORD;
    PageFaultCount: DWORD;
    PeakWorkingSetSize: NativeUInt;
    WorkingSetSize: NativeUInt;
    QuotaPeakPagedPoolUsage: NativeUInt;
    QuotaPagedPoolUsage: NativeUInt;
    QuotaPeakNonPagedPoolUsage: NativeUInt;
    QuotaNonPagedPoolUsage: NativeUInt;
    PagefileUsage: NativeUInt;
    PeakPagefileUsage: NativeUInt;
    PrivateUsage: NativeUInt;
    PrivateWorkingSetSize: NativeUInt;
    SharedCommitUsage: NativeUInt;
  end;

type
  TExecuteWaitEvent = procedure(const ProcessInfo: TProcessInformation;
    var ATerminate: Boolean) of object;

type
  TByteStringFormat = (bsfDefault, bsfBytes, bsfKB, bsfMB, bsfGB, bsfTB);

type
  TAutorunKind = (akUserRun, akRun);

type
  TFileBasicInfo = record
    CreationTime: TFileTime;
    LastAccessTime: TFileTime;
    LastWriteTime: TFileTime;
    ChangeTime: TFileTime;
    FileAttributes: Cardinal;
  end;

type
  TClickSplitter = class(TSplitter)
  end;

  IFolderStatusJob = interface
    procedure Execute;
    function TryRead(out FileCount, DirCount: Integer; out TotalSize: Int64;
      out Success: Boolean; out SizeValues: TSizeColumnValues;
      out DirectoryNames: TArray<string>): Boolean;
  end;

  IDriveLabelJob = interface
    procedure Execute;
    function TryRead(out Name: string): Boolean;
  end;

  IDriveSpaceJob = interface
    procedure Execute;
    function TryRead(out VolumeName: string; out FreeBytes, TotalBytes: Int64;
      out HaveSpace: Boolean): Boolean;
  end;

  TFreePDF64_Form = class(TForm)
    TopPanel: TPanel;
    PanelBottom: TPanel;
    Btn_View: TSpeedButton;
    Btn_NewFolder: TSpeedButton;
    Btn_Move: TSpeedButton;
    Btn_Delete: TSpeedButton;
    PDFPanel: TPanel;
    StatusBar1: TStatusBar;
    Memo1: TMemo;
    BottomPanel: TPanel;
    ToolBar1: TToolBar;
    StartBoxBtn: TToolButton;
    StartBoxMenu: TMenuItem;
    StartBoxTrayMenu: TMenuItem;
    Splitter1: TSplitter;
    BackBtn: TToolButton;
    FwdBtn: TToolButton;
    ActionList1: TActionList;
    LMDShellFolderBackward1: TLMDShellFolderBackward;
    LMDShellFolderForward1: TLMDShellFolderForward;
    LMDShellFolderUpLevel1: TLMDShellFolderUpLevel;
    LMDShellListCopy1: TLMDShellEditCopy;
    LMDShellListCopyFileNameAsText1: TLMDShellEditCopyFileNameAsText;
    LMDShellListCopyPathNameAsText1: TLMDShellEditCopyPathNameAsText;
    LMDShellListCut1: TLMDShellEditCut;
    LMDShellListDelete1: TLMDShellEditDelete;
    LMDShellListInvertSelection1: TLMDShellEditInvertSelection;
    LMDShellListPaste1: TLMDShellEditPaste;
    LMDShellListReName1: TLMDShellEditRename;
    LMDShellListSelectAll1: TLMDShellEditSelectAll;
    LMDShellListShowProperties1: TLMDShellEditShowProperties;
    LMDShellOpenDosWindow1: TLMDShellOpenDosWindow;
    LMDShellMapDrive1: TLMDShellMapDrive;
    LMDShellUnMapDrive1: TLMDShellUnMapDrive;
    LMDShellEditOpen1: TLMDShellEditOpen;
    LMDShellEditOpen2: TLMDShellEditOpen;
    LMDShellDiskCopy1: TLMDShellDiskCopy;
    LMDShellDiskFormat1: TLMDShellDiskFormat;
    LMDShellDiskLabelEdit1: TLMDShellDiskLabelEdit;
    LMDShellFindComputer1: TLMDShellFindComputer;
    LMDShellFindFiles1: TLMDShellFindFiles;
    LMDShellRun1: TLMDShellRun;
    LMDShellMailTo1: TLMDShellMailTo;
    LMDShellEditCopyFiles1: TLMDShellEditCopyFiles;
    LMDShellEditMoveFiles1: TLMDShellEditMoveFiles;
    MainMenu1: TMainMenu;
    Dateien1: TMenuItem;
    Eigenschaften1: TMenuItem;
    Speichern1: TMenuItem;
    Exit1: TMenuItem;
    LMDShellFolder1: TLMDShellFolder;
    Hilfe1: TMenuItem;
    ber1: TMenuItem;
    PDFPRNPSanzeigen1: TMenuItem;
    Editor1: TMenuItem;
    NeuerOrdner1: TMenuItem;
    Loeschen1: TMenuItem;
    Optionen1: TMenuItem;
    Allemarkieren1: TMenuItem;
    Aktualisieren1: TMenuItem;
    Ansicht1: TMenuItem;
    N2: TMenuItem;
    ShowFolders1: TMenuItem;
    Btn_Rename: TSpeedButton;
    Umbenennen1: TMenuItem;
    Gitternetzlinien1: TMenuItem;
    N4: TMenuItem;
    Bewegen1: TMenuItem;
    Btn_Copy: TSpeedButton;
    VersteckteDateienanzeigen1: TMenuItem;
    Systemdateienanzeigen1: TMenuItem;
    TatsaechlicheNamen1: TMenuItem;
    Einstellungen1: TMenuItem;
    N5: TMenuItem;
    N6: TMenuItem;
    Editoraufrufen1: TMenuItem;
    Logdatei: TMenuItem;
    Logdateiansehen1: TMenuItem;
    N8: TMenuItem;
    PropertiesBtn: TToolButton;
    FavPopUp: TPopupMenu;
    MarkEntf: TMenuItem;
    Allelschen1: TMenuItem;
    Anleitung1: TMenuItem;
    Anderes1: TMenuItem;
    Systemsteuerungaufrufen1: TMenuItem;
    LMDShellAppletLoader1: TLMDShellAppletLoader;
    PrinterSetupDialog1: TPrinterSetupDialog;
    ConfigBtn: TButton;
    Netzwerk1: TMenuItem;
    N7: TMenuItem;
    PfadimExplorerffnen1: TMenuItem;
    Splitter2: TSplitter;
    LMDShellFolder2: TLMDShellFolder;
    PanelR: TPanel;
    Splitter3: TSplitter;
    Merge: TMenuItem;
    N1: TMenuItem;
    Drucker1: TMenuItem;
    Papierkorb1: TMenuItem;
    NLtrennen: TMenuItem;
    NLverbinden: TMenuItem;
    PopupMenu3: TPopupMenu;
    Wiederherstellen2: TMenuItem;
    N12: TMenuItem;
    Einstellungenndern2: TMenuItem;
    Beenden2: TMenuItem;
    FreePDFHowTo1: TMenuItem;
    HilfezudenEinstellungen1: TMenuItem;
    VerbindenBt: TToolButton;
    BtnEditor: TSpeedButton;
    Kopieren1: TMenuItem;
    Favoritenspeichern1: TMenuItem;
    Panel_Left: TPanel;
    LMDShellTree1: TLMDShellTree;
    ListBoxL: TListBox;
    Panel2: TPanel;
    DoppelK: TMenuItem;
    AngleichenTB: TToolButton;
    TauschenTB: TToolButton;
    Logdateilschen1: TMenuItem;
    History1: TMenuItem;
    N3: TMenuItem;
    N9: TMenuItem;
    Positionspeichern1: TMenuItem;
    Formatverz: TMenuItem;
    LogBt: TToolButton;
    Action1: TAction;
    PDF_Erstellung: TButton;
    FormatBtn: TSpeedButton;
    N10: TMenuItem;
    Autostart: TMenuItem;
    Panel_Right: TPanel;
    Panel3: TPanel;
    LMDShellTree2: TLMDShellTree;
    Splitter4: TSplitter;
    PanelLMDShellList2: TPanel;
    LMDShellList2: TLMDShellList;
    ListBoxR: TListBox;
    FavLbR: TListBox;
    RefreshBt: TToolButton;
    ProgressBar1: TProgressBar;
    StatusBar_Right: TStatusBar;
    WZSTTB: TToolButton;
    Wasserzeichen1: TMenuItem;
    CopyTo: TMenuItem;
    MoveTo: TMenuItem;
    N14: TMenuItem;
    Logdateiansehen2: TMenuItem;
    Verbinden1: TMenuItem;
    TaskManager1: TMenuItem;
    AbbrechenPn: TPanel;
    ExtractBtn: TToolButton;
    Sendenan1: TMenuItem;
    MailBtn: TToolButton;
    FolderBtn: TToolButton;
    ImageCollection1: TImageCollection;
    VirtualImageList1: TVirtualImageList;
    ToolbarImageList: TVirtualImageList;
    N15: TMenuItem;
    Formatverz_Date: TMenuItem;
    InsUnterverzeichnisbeimErstellen1: TMenuItem;
    Splash1: TMenuItem;
    TrayIcon1: TTrayIcon;
    InDenTray: TMenuItem;
    berFreePDF641: TMenuItem;
    N13: TMenuItem;
    N16: TMenuItem;
    KlickaufX: TMenuItem;
    Status1: TMenuItem;
    PDFdecrypt: TToolButton;
    LMDOpenDialog1: TLMDOpenDialog;
    MonitorBtn: TBitBtn;
    StatusBitBtn: TBitBtn;
    HTMLBtn: TToolButton;
    ExtrahiereBilder1: TMenuItem;
    KonvertierezuHTML1: TMenuItem;
    Passwortschutzentfernen1: TMenuItem;
    PDFInfoBtn: TToolButton;
    PDFInfoanzeigen1: TMenuItem;
    PDFAttachment: TToolButton;
    PDFAnlagenanzeigenextrahieren1: TMenuItem;
    LMDOpenDialog2: TLMDOpenDialog;
    Kommandozeilenfensterffnen1: TMenuItem;
    ToolButton2: TToolButton;
    PDFFontsBtn: TToolButton;
    N18: TMenuItem;
    est1: TMenuItem;
    N19: TMenuItem;
    N31: TMenuItem;
    Image1: TImage;
    SearchBtn: TToolButton;
    Suche2: TMenuItem;
    Schnellsuche1: TMenuItem;
    Suche3: TMenuItem;
    SuchemitAltF71: TMenuItem;
    ImageList1: TImageList;
    Formatverz_OnlyDate: TMenuItem;
    ResizeEqual: TMenuItem;
    Nullstellung: TMenuItem;
    PanelL: TPanel;
    Image2: TImage;
    LMDShellList1: TLMDShellList;
    FavLbL: TListBox;
    StatusBar_Left: TStatusBar;
    Panel1: TPanel;
    QuellBtn: TSpeedButton;
    ComboBoxL: TComboBox;
    Quelllabel: TPanel;
    FavLinks: TSpeedButton;
    Panel4: TPanel;
    ComboBoxR: TComboBox;
    FavRechts: TSpeedButton;
    ZielBtn: TSpeedButton;
    Ziellabel: TPanel;
    AbfrageaufeinneuesUpdate1: TMenuItem;
    LMDVersionInfo1: TLMDVersionInfo;
    Feedback1: TMenuItem;
    PDF_Kompress: TToolButton;
    PDFInformationenanzeigen1: TMenuItem;
    VerwendeteSchriftartenauflisten1: TMenuItem;
    PDFkomprimieren1: TMenuItem;
    LMDShellRestartDialog1: TLMDShellRestartDialog;
    ToolButton1: TToolButton;
    ToolButton7: TToolButton;
    MemoBtnSlot: TToolButton;
    MemoBtnHost: TPanel;
    MemoBtnFace: TPanel;
    MemoBtn: TSpeedButton;
    SuchenHistorylschen1: TMenuItem;
    Systray_Taskleiste: TMenuItem;
    PaneloverPrgB: TPanel;
    VirtualImageList2: TVirtualImageList;
    ShowNetworkShares: TMenuItem;
    AutoFormat: TMenuItem;
    Bereinigung1: TMenuItem;
    N20: TMenuItem;
    N21: TMenuItem;
    PDFWerkzeuge1: TMenuItem;
    PortMonitorlogansehen1: TMenuItem;
    LogundStatusinformationen1: TMenuItem;
    Netzlaufwerk1: TMenuItem;
    Oberflche1: TMenuItem;
    PDFErstellung1: TMenuItem;
    Programmfenster1: TMenuItem;
    Dateisystem1: TMenuItem;
    WindowsIntegration1: TMenuItem;
    PortMonitorLoglschen1: TMenuItem;
    Timer3: TTimer;
    LetztenPDFPrfberichtanzeigen1: TMenuItem;
    N11: TMenuItem;
    N17: TMenuItem;
    PDFPrfberichtPDFprfen1: TMenuItem;
    N22: TMenuItem;
    PrüfBtn: TToolButton;
    ToolButtonPDFViewer: TToolButton;
    function IsShortCut(var Message: TWMKey): Boolean; override;
    procedure StartBoxClick(Sender: TObject);
    procedure BackBtnClick(Sender: TObject);
    procedure FwdBtnClick(Sender: TObject);
    procedure Speichern1Click(Sender: TObject);
    procedure ber1Click(Sender: TObject);
    procedure Aktualisieren1Click(Sender: TObject);
    procedure ShowFolders1Click(Sender: TObject);
    procedure UpdateTreeFolderLinks;
    procedure Gitternetzlinien1Click(Sender: TObject);
    procedure VersteckteDateienanzeigen1Click(Sender: TObject);
    procedure Systemdateienanzeigen1Click(Sender: TObject);
    procedure TatsaechlicheNamen1Click(Sender: TObject);
    procedure Einstellungen1Click(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure PDF_ErstellungClick(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure Editor1Click(Sender: TObject);
    procedure FreePDF64inibearbeiten1Click(Sender: TObject);
    procedure Editoraufrufen1Click(Sender: TObject);
    procedure LogdateiClick(Sender: TObject);
    procedure Logdateiansehen1Click(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure AddFavoriteLClick(Sender: TObject);
    procedure FavLinksClick(Sender: TObject);
    procedure MarkEntfClick(Sender: TObject);
    procedure Allelschen1Click(Sender: TObject);
    procedure Anleitung1Click(Sender: TObject);
    procedure LMDShellTree1Change(Sender: TObject; Node: TTreeNode);
    procedure LMDShellTreeExpanded(Sender: TObject; Node: TTreeNode);
    procedure BtnEditorClick(Sender: TObject);
    procedure FormatBtnClick(Sender: TObject);
    procedure Favoritenspeichern1Click(Sender: TObject);
    procedure Systemsteuerungaufrufen1Click(Sender: TObject);
    procedure ConfigBtnClick(Sender: TObject);
    procedure Netzwerk1Click(Sender: TObject);
    procedure PfadimExplorerffnen1Click(Sender: TObject);
    procedure MergeClick(Sender: TObject);
    procedure LMDShellFolder1Change(Sender: TObject);
    procedure MonitoringBtnClick(Sender: TObject);
    procedure Drucker1Click(Sender: TObject);
    procedure Papierkorb1Click(Sender: TObject);
    procedure FreePDFHowTo1Click(Sender: TObject);
    procedure HilfezudenEinstellungen1Click(Sender: TObject);
    procedure Beenden2Click(Sender: TObject);
    procedure FavLbLClick(Sender: TObject);
    procedure VerbindenBtClick(Sender: TObject);
    procedure AddFavoriteRClick(Sender: TObject);
    procedure FavRechtsClick(Sender: TObject);
    procedure FavLbRClick(Sender: TObject);
    procedure FavLbLMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure FavLbRMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure LMDShellFolder2Change(Sender: TObject);
    procedure Bewegen1Click(Sender: TObject);
    procedure NeuerOrdner1Click(Sender: TObject);
    procedure Loeschen1Click(Sender: TObject);
    procedure Kopieren1Click(Sender: TObject);
    procedure ZipPackClick(Sender: TObject);
    procedure ZipUnpackClick(Sender: TObject);
    procedure FavLbLMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure FavLbRMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure LMDShellTree2Change(Sender: TObject; Node: TTreeNode);
    procedure DoppelKClick(Sender: TObject);
    procedure LMDShellList1DblClick(Sender: TObject);
    procedure LMDShellList1KeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure LMDShellList2KeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure AngleichenTBClick(Sender: TObject);
    procedure TauschenTBClick(Sender: TObject);
    procedure ComboBoxLDropDown(Sender: TObject);
    procedure ComboBoxRDropDown(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure LMDShellList1Enter(Sender: TObject);
    procedure LMDShellList2Enter(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure Logdateilschen1Click(Sender: TObject);
    procedure History1Click(Sender: TObject);
    procedure Positionspeichern1Click(Sender: TObject);
    procedure Exit1Click(Sender: TObject);
    procedure FormatverzClick(Sender: TObject);
    procedure AutostartClick(Sender: TObject);
    procedure SplDblClick(Sender: TObject);
    procedure SplDblClick3(Sender: TObject);
    procedure PropertiesBtnClick(Sender: TObject);
    procedure berwachung1Click(Sender: TObject);
    procedure ZiellabelMouseEnter(Sender: TObject);
    procedure QuelllabelMouseEnter(Sender: TObject);
    procedure RefreshBtClick(Sender: TObject);
    procedure LMDShellList2SelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure LMDShellList1SelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure Btn_DeleteClick(Sender: TObject);
    procedure DeleteSelectionPermanent; 
    procedure PanelRResize(Sender: TObject);
    procedure PanelLResize(Sender: TObject);
    procedure WZSTTBClick(Sender: TObject);
    procedure Wasserzeichen1Click(Sender: TObject);
    procedure Verbinden1Click(Sender: TObject);
    procedure Allemarkieren1Click(Sender: TObject);
    procedure LMDShellList1Change(Sender: TObject; Item: TListItem;
      Change: TItemChange);
    procedure TaskManager1Click(Sender: TObject);
    procedure AbbrechenPnClick(Sender: TObject);
    procedure ExtractBtnClick(Sender: TObject);
    procedure Btn_ViewClick(Sender: TObject);
    procedure Sendenan1Click(Sender: TObject);
    procedure FolderBtnClick(Sender: TObject);
    procedure QuellBtnClick(Sender: TObject);
    procedure ZielBtnClick(Sender: TObject);
    procedure QuellBtnMouseEnter(Sender: TObject);
    procedure ZielBtnMouseEnter(Sender: TObject);
    procedure PDF_ErstellungMouseLeave(Sender: TObject);
    procedure FeedbackClick(Sender: TObject);
    procedure Formatverz_DateClick(Sender: TObject);
    procedure Btn_RenameClick(Sender: TObject);
    procedure Splash1Click(Sender: TObject);
    procedure TrayIcon1Click(Sender: TObject);
    procedure InDenTrayClick(Sender: TObject);
    procedure berFreePDF641Click(Sender: TObject);
    procedure Einstellungenndern2Click(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure KlickaufXClick(Sender: TObject);
    procedure PDFdecryptClick(Sender: TObject);
    procedure MonitorBtnClick(Sender: TObject);
    procedure MonitorBtnMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure StatusBitBtnClick(Sender: TObject);
    procedure Status1Click(Sender: TObject);
    procedure Statusinformationen1Click(Sender: TObject);
    procedure LMDShellList1Click(Sender: TObject);
    procedure LMDShellTree1Click(Sender: TObject);
    procedure LMDShellTree2Click(Sender: TObject);
    procedure LMDShellList2Click(Sender: TObject);
    procedure FormClick(Sender: TObject);
    procedure Memo1Click(Sender: TObject);
    procedure MainMenu1Change(Sender: TObject; Source: TMenuItem;
      Rebuild: Boolean);
    procedure HTMLBtnClick(Sender: TObject);
    procedure PDFInfoBtnClick(Sender: TObject);
    procedure PDFAttachmentClick(Sender: TObject);
    procedure PDFFontsBtnClick(Sender: TObject);
    procedure MonitorBtnMouseEnter(Sender: TObject);
    procedure TrayIcon1MouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ComboBoxLCloseUp(Sender: TObject);
    procedure ComboBoxRCloseUp(Sender: TObject);
    procedure Image1Click(Sender: TObject);
    procedure Image1ContextPopup(Sender: TObject; MousePos: TPoint;
      var Handled: Boolean);
    procedure Image2ContextPopup(Sender: TObject; MousePos: TPoint;
      var Handled: Boolean);
    procedure Image2Click(Sender: TObject);
    procedure SearchBtnClick(Sender: TObject);
    procedure Schnellsuche1Click(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure LMDShellList2Change(Sender: TObject; Item: TListItem;
      Change: TItemChange);
    procedure Formatverz_OnlyDateClick(Sender: TObject);
    procedure ResizeEqualClick(Sender: TObject);
    procedure NullstellungClick(Sender: TObject);
    procedure Btn_ViewMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_ViewMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_RenameMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_CopyMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_MoveMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_NewFolderClick(Sender: TObject);
    procedure Btn_NewFolderMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_DeleteMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_DeleteMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_NewFolderMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure BtnEditorMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Btn_RenameMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure FormatBtnMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure FormatBtnMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure BtnEditorMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure AbfrageaufeinneuesUpdate1Click(Sender: TObject);
    procedure PDF_KompressClick(Sender: TObject);
    procedure PDFFuehrerscheinClick(Sender: TObject);
    procedure PDFLetztenPruefberichtClick(Sender: TObject);
    procedure Memo1KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure LogBtMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure MemoBtnClick(Sender: TObject);
    procedure Memo1MouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure Memo1ContextPopup(Sender: TObject; MousePos: TPoint;
      var Handled: Boolean);
    procedure SuchenHistorylschen1Click(Sender: TObject);
    procedure Systray_TaskleisteClick(Sender: TObject);
    procedure LMDShellList1MouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure LMDShellList2MouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ZiellabelClick(Sender: TObject);
    procedure QuelllabelClick(Sender: TObject);
    procedure Logdateiansehen2Click(Sender: TObject);
    procedure LMDShellList1FilterItem(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
    procedure LMDShellList2FilterItem(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
    procedure LMDShellTree1FilterItem(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
    procedure LMDShellTree2FilterItem(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
    procedure ShowNetworkSharesClick(Sender: TObject);
    procedure LMDShellList1InfoTip(Sender: TObject; Item: TListItem;
      var InfoTip: string);
    procedure LMDShellList2InfoTip(Sender: TObject; Item: TListItem;
      var InfoTip: string);
    procedure AutoFormatClick(Sender: TObject);
    procedure PortMonitorlogansehen1Click(Sender: TObject);
    procedure Btn_RenameMouseEnter(Sender: TObject);
    procedure ShellListEditing(Sender: TObject; Item: TListItem;
      var AllowEdit: Boolean);
    procedure LMDShellTree1Editing(Sender: TObject; Node: TTreeNode;
      var AllowEdit: Boolean);
    procedure LMDShellTree2Editing(Sender: TObject; Node: TTreeNode;
      var AllowEdit: Boolean);
    procedure PortMonitorLoglschen1Click(Sender: TObject);
    procedure Timer3Timer(Sender: TObject);
    procedure LetztenPDFPrfberichtanzeigen1Click(Sender: TObject);
    procedure PDFPrfberichtPDFprfen1Click(Sender: TObject);
    procedure PrüfBtnClick(Sender: TObject);
    procedure ToolButtonPDFViewerMouseDown(Sender: TObject;
      Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure FreePDF64Viewerffnen1Click(Sender: TObject);
    private
      { Private-Deklarationen }
      FZipPilotActive: Boolean;
      FZipExitPaintLocked: Boolean;
      FZipKeyEvents: TApplicationEvents;
      FZipViews: array[1..2] of TFreePDFZipList;
      FNormalParentPending: array[1..2] of Boolean;
      FParentOrderPending: array[1..2] of Boolean;
      FZipDisabledControls: TList<TControl>;
      FZipDisabledMenus: TList<TMenuItem>;
      FQuickPanel: TPanel;
      FQuickEdit: TEdit;
      FQuickCount: TLabel;
      FQuickPrev, FQuickNext: TSpeedButton;
      FQuickList: TLMDShellList;
      FQuickZip: TFreePDFZipList;
      FQuickClosing: Boolean;
      FFavoritePopup, FFavoriteFooter, FFavoriteSeparator: array[1..2] of TPanel;
      FFavoriteBottomLine: array[1..2] of TPanel;
      FFavoriteAdd: array[1..2] of TSpeedButton;
      FHistoryOldWndProc: array[1..2] of TWndMethod;
      FHistoryAccepted: array[1..2] of Boolean;
      FFavoriteAcceptedEnter: Boolean;
      FFavoriteCtrlClickSide, FFavoriteCtrlClickIndex: Integer;
      FDriveBars: array[1..2] of TScrollBox;
      FFolderTabPanel: array[1..2] of TPanel;
      FFolderTabsMultiLine: Boolean;
      FFolderTabsMultiLineMenu: TMenuItem;
      FFolderTabLayoutTimer: TTimer;
      FFolderTabLayoutSides: Integer;
      FFolderTabLayoutUpdating: Boolean;
      FFolderTabs: array[1..2] of TTabControl;
      FFolderTabPaths: array[1..2] of TStringList;
      FFolderTabIconCache: TDictionary<string, Integer>;
      FSystemSmallImageList: HIMAGELIST;
      FFolderTabNames: array[1..2] of TStringList;
      FFolderTabIndex: array[1..2] of Integer;
      FFolderTabBusy: Boolean;
      FFolderTabDirtyPaths: array[1..2] of TStringList;
      FNavigationVisualSides, FNavigationVisualHold: Integer;
      FNavigationVisualPending: Boolean;
      FFolderTabMenu: array[1..2] of TPopupMenu;
      FFolderTabMenuFixedCount: array[1..2] of Integer;
      FFolderTabListPopup: array[1..2] of TPopupMenu;
      FFolderTabMenuIndex: array[1..2] of Integer;
      FFolderTabDragIndex: array[1..2] of Integer;
      FFolderTabDragStart: array[1..2] of TPoint;
      FFolderTabClickIndex: array[1..2] of Integer;
      FStartupBottomCollapsed: Boolean;
      FDriveButtons: array[1..2, 0..26] of TSpeedButton;
      FDriveInfo: array[1..2] of TLabel;
      FDriveRoots: array[1..2] of string;
      FDriveMask: DWORD;
      FDriveOfflineMask: DWORD;
      FDrivePaintMask: DWORD;
      FDriveMulti: array[1..2] of Boolean;
      FSelectionCaptionPending: Boolean;
      FDriveProbeTick: UInt64;
      FDriveMenuActive: Boolean;
      FDriveSelectionBusy: Boolean;
      FPaneTabFocusSwitch: Boolean;
      FPrinterStatusName: string;
      FPrinterStatusKnown: Boolean;
      FDriveTimer: TTimer;
      FDriveLabelJobs: array[0..25] of IDriveLabelJob;
      FDriveLabels: array[0..25] of string;
      FDriveLabelTicks: array[0..25] of UInt64;
      FDriveSpaceJobs: array[0..25] of IDriveSpaceJob;
      FDriveSpaceText: array[0..25] of string;
      FDriveSpaceTicks: array[0..25] of UInt64;
      wcActive, wcPrevious: TWinControl;
      FActualNames: Boolean;
      FSortColumn, FSortColumn2: Integer;
      FSortAscending, FSortAscending2: Boolean;
      FDirectoryNavigation1: Boolean;
      FExplicitExit: Boolean;
      FList1OldWndProc, FList2OldWndProc: TWndMethod;
      FSelectAfterDeleteIndex: Integer;
      FDeleteSelectionList: TLMDShellList;
      FDeleteSelectionOldCount, FDeleteExpectedCount, FDeleteLastCount: Integer;
      FDeleteSelectionPath: string;
      FDeleteCursorName, FDeleteNextName, FDeletePreviousName: string;
      FDeleteNextIndex, FDeletePreviousIndex: Integer;
      FDeleteRestorePending: Boolean;
      FDeleteSelectionChecks, FDeleteStableChecks: Integer;
      FDeleteSelectionTimer: TTimer;
      FDeleteTreeRedrawTimer: TTimer;
      FDeleteTreeRedrawSide: Integer;
      FParentDummy: string;
      FStartupParentTimer: TTimer;
      FStartupParentPath: array[1..2] of string;
      FParentBusy: Boolean;
      FParentInputBusy: Boolean;
      FParentNavigationList: TLMDShellList;
      FParentColumnWidths: array[1..4] of Integer;
      FStableWidths: array[1..2, 0..4] of Integer;
      FSizeColumnValues: array[1..2] of TSizeColumnValues;
      FSizeColumnDirty: array[1..2] of Boolean;
      FSizeColumnPPI, FSizeColumnWidth: array[1..2] of Integer;
      FSizeColumnFont: array[1..2] of HFONT;
      FSizeColumnPath: array[1..2] of string;
      FHeaderTracking: array[1..2] of Boolean;
      FListSubclassHandle1, FListSubclassHandle2: HWND;
      FFitColumns: Boolean;
      FColumnGuardActive: Boolean;
      FStatusUpdatePending: Boolean;
      FRefreshDepth: Integer;
      FZipSyncPath, FZipSyncStamp: array[1..2] of string;
      FZipSyncUntil: array[1..2] of UInt64;
      FZipSyncHandle: array[1..2] of HWND;
      FFolderChangeActive1, FFolderChangeActive2: Boolean;
      FFolderRedrawLocked: array[1..2] of Boolean;
      FColumnQuietUntil: array[1..2] of UInt64;
      FFastNavigationPaint: array[1..2] of Boolean;
      // Kurzlebige, nicht besitzende Momentaufnahme nach der Namensgruppierung.
      FVerifiedNavOrder: array[1..2] of TArray<Pointer>;
      FVerifiedNavNames: array[1..2] of TArray<string>;
      FVerifiedNavCache: array[1..2] of Pointer;
      FVerifiedNavPath: array[1..2] of string;
      FVerifiedNavDescending: array[1..2] of Boolean;
      FColumnQuietTimer: TTimer;
      FColumnLayoutPendingSides: Integer;
      FListInputUntil: array[1..2] of UInt64;
      FSelectionFolder, FSelectionDisplay, FReturnChild, FReturnDisplay: array[1..2] of string;
      FCenterSearchResult: array[1..2] of Boolean;
      FMarkedPaths: array[1..2] of TDictionary<string, Byte>;
      FShiftArrowMode: array[1..2] of TShiftArrowMarkMode;
      FMarkedFolderPath: array[1..2] of string;
      FMarkedDrawKnown, FMarkedDrawValue: array[1..2] of Boolean;
      FMarkedDrawIndex: array[1..2] of Integer;
      FMouseDownFocusIndex: array[1..2] of Integer;
      FStatusUpdateSides: Integer;
      FStatusJobs: array[1..2] of IFolderStatusJob;
      FStatusJobPath: array[1..2] of string;
      FStatusJobHidden, FStatusJobSystem, FStatusJobPending: array[1..2] of Boolean;
      FStatusRevision, FStatusJobRevision: array[1..2] of UInt64;
      FStatusJobTimer: TTimer;
      FStatusBaseValid: array[1..2] of Boolean;
      FStatusBasePath: array[1..2] of string;
      FStatusBaseFileCount, FStatusBaseDirCount: array[1..2] of Integer;
      FStatusBaseBytes: array[1..2] of UInt64;
      FStatusBaseDirectoryNames: array[1..2] of TArray<string>;
      FStatusBaseHidden, FStatusBaseSystem: array[1..2] of Boolean;
      FOneDriveRoots: TStringList;
      FOneDriveTimer: TTimer;
      FOneDrivePath: array[1..2] of string;
      FOneDriveWidth: array[1..2] of Integer;
      FOneDriveRows: array[1..2] of TOneDriveRows;
      FOneDrivePaintValid: array[1..2] of Boolean;
      FOneDriveJob: array[1..2] of IOneDriveJob;
      FOneDriveRevision, FOneDriveJobRevision, FOneDriveLastProbe: array[1..2] of UInt64;
      FOneDriveTop, FOneDriveCount, FOneDrivePage: array[1..2] of Integer;
      FActiveListSide: Integer;
      FExplorerDropHandles: array[1..2] of HWND;
      FExplorerDropPaths: TStringList;
      FExplorerDropDest: string;
      FExplorerDropMove: Boolean;
      FExplorerOle: Boolean;
      FStartupActiveListSide: Integer;
      FParentFailed: Boolean;
      FFolderSortPending1, FFolderSortPending2: Boolean;
      FNormalSortBusy: array[1..2] of Boolean;
      FTextPreviewSource: TLMDShellList;
      FZipTextPreviewSide: Integer;
      FInfoPreviewSource: TLMDShellList;
      FInfoPreviewName: string;
      FFolderOrder1, FFolderOrder2: TArray<string>;
      FFolderOrderPath1, FFolderOrderPath2: string;
      FDirectorySizes: TDictionary<string, string>;
      FDirectorySizeValues: array[1..2] of TDictionary<string, TDirectorySizeUpdate>;
      FDirectorySizesMenu: TMenuItem;
      FDirectorySizeJobs: array[1..2] of IDirectorySizeJob;
      FDirectorySizeTimer: TTimer;
      FDirectorySizeWidthMayShrink: array[1..2] of Boolean;
      FFormattedSizes: TDictionary<Int64, string>;
      FNavigationAttrs: array[1..2] of TDictionary<string, DWORD>;
      FNavigationAttrPath: array[1..2] of string;
      FNavigationAttrCount: array[1..2] of Integer;
      FNavigationAttrTick: array[1..2] of UInt64;
      FZipMeta: array[1..2] of TDictionary<string, string>;
      FZipMetaPath: array[1..2] of string;
      FZipMetaFolder, FZipMetaEntry: array[1..2] of string;
      FDirectorySizeGeneration1, FDirectorySizeGeneration2: UInt64;
      FDirectorySizePath1, FDirectorySizePath2: string;
      FBottomCollapsed: Boolean;
      FBottomSavedHeight: Integer;
      FBottomPreviewActive: Boolean;
      FBottomPreviewHeight: Integer;
      FBottomToggle: TSpeedButton;
      FInitialTrayRestore: Boolean;
      FRestoringMainWindow: Boolean;
      FMainHotkeyHandle: HWND;
      FMainHotkeyMenu: TMenuItem;
      FMainWasMinimized: Boolean;
      FSearchPreviewWindow: HWND;
      FSearchPreviewPID: DWORD;
      FSearchRequestBusy: Boolean;
      FMemoSearchPanel: TPanel;
      FMemoSearchEdit: TEdit;
      FMemoSearchCount: TLabel;
      FMemoSearchPrev, FMemoSearchNext: TSpeedButton;
      FMemoSearchTimer: TTimer;
      FMemoSearchHits: TList<Integer>;
      FMemoSearchIndex: Integer;
      FMemoSearchDirty: Boolean;
      FMemoOldWndProc: TWndMethod;
      FMemoZoomWheelRemainder: Integer;
      FMemoPreviewStream: TFileStream;
      FMemoPreviewRoot: string;
      FMemoPreviewSize, FMemoPreviewPage, FMemoPreviewPages: Int64;
      FMemoPreviewBOM: Integer;
      FMemoPreviewEncoding: TEncoding;
      FMemoPreviewLoading: Boolean;
      FMemoPreviewScrollBusy, FMemoPreviewScrollFailed: Boolean;
      FMemoPreviewKeepSearchView: Boolean;
      FMemoPreviewFirstChars: Integer;
      FMemoPreviewFirstText, FMemoPreviewNextText: string;
      FMemoPreviewWindowStart, FMemoPreviewWindowSplit,
        FMemoPreviewWindowEnd: Int64;
      FMemoPreviewPercent: Integer;
      FMemoPageJump: TSpeedButton;
      procedure MemoPreviewClear(UpdateControls: Boolean = True);
      procedure LoadMemoFilePreview(const FileName: string; var TempRoot: string);
      function MemoPreviewBoundary(Page: Int64): Int64;
      procedure MemoPreviewShowPage(Page: Int64; AutoDirection: Integer = 0);
      function MemoPreviewScrollDirection(const Msg: TMessage): Integer;
      function MemoPreviewAtScrollEdge(Direction: Integer; CheckFileEnd: Boolean = False): Boolean;
      procedure MemoPreviewUpdateControls;
      procedure MemoPreviewUpdatePosition;
      procedure MemoPreviewPageClick(Sender: TObject);
      function MemoPreviewKey(Key: Word; Shift: TShiftState): Boolean;
      function MemoSearchOwnsFocus: Boolean;
      function MemoSearchKey(Key: Word; Shift: TShiftState): Boolean;
      procedure InitMemoSearch;
      procedure EnableMemoBufferedPainting;
      procedure MemoSearchOpen;
      procedure MemoSelectAndScroll(AStart, AEnd: Integer);
      procedure MemoScrollPage(AKey: Word);
      procedure MemoZoomWheel(Delta: Integer);
      procedure RestoreMainWindow(ForceNormal: Boolean);
      function RegisterMainHotkey: Boolean;
      procedure UnregisterMainHotkey;
      procedure MainHotkeyClick(Sender: TObject);
      procedure MainHotkeyWindowProc(var Msg: TMessage);
      procedure BeginMainRestore(Buffered: Boolean; out Wnd: HWND; out Cloaked: Boolean);
      procedure PaintRestoredMainWindow(Cloaked: Boolean);
      procedure EndMainRestore(Wnd: HWND; Cloaked: Boolean);
      procedure WMSize(var Message: TWMSize); message WM_SIZE;
      procedure MemoSearchClear(ReturnFocus: Boolean);
      procedure MemoSearchChanged(Sender: TObject);
      procedure MemoSearchMemoWndProc(var Msg: TMessage);
      procedure MemoSearchTimerTick(Sender: TObject);
      procedure MemoSearchFind(Direction: Integer);
      procedure MemoSearchArrowClick(Sender: TObject);
      procedure MemoSearchClearClick(Sender: TObject);
      function MarkedItemKey(AFolder: TLMDShellFolder; AList: TLMDShellList;
        AIndex: Integer): string;
      procedure ToggleMarkedItem(AList: TLMDShellList; AFolder: TLMDShellFolder;
        ASide, AIndex: Integer);
      procedure MarkAllItems(AList: TLMDShellList; AFolder: TLMDShellFolder;
        ASide: Integer);
      procedure ClearMarkedItems(AList: TLMDShellList; ASide: Integer);
      procedure PruneMissingMarkedItems(AList: TLMDShellList);
      procedure ApplyMarkedSelection(AList: TLMDShellList; AFolder: TLMDShellFolder; ASide: Integer);
      procedure MarkRange(AList: TLMDShellList; AFolder: TLMDShellFolder;
        ASide, ACurrentIndex, ATargetIndex: Integer; AArrowStep: Boolean = False);
      procedure ApplyMarkedItemDraw(AList: TLMDShellList; AFolder: TLMDShellFolder;
        ASide: Integer; var Msg: TMessage);
      procedure InitExplorerDrop;
      procedure DoneExplorerDrop;
      procedure WMExplorerDrop(var Msg: TMessage); message WM_APP + 177;
      procedure ZipApplicationMessage(var Msg: TMsg; var Handled: Boolean);
      procedure RememberZipSync(ASide: Integer; const Path, Stamp: string);
      function ZipSyncCurrent(ASide: Integer): Boolean;
      function IgnoreZipSyncNotification(ASide: Integer; AMessage: Cardinal): Boolean;
      procedure ZipExitRequest(Sender: TObject);
      procedure ZipPathChanged(Sender: TObject);
      procedure ZipClosePane(ASide: Integer; Navigate: Boolean);
      procedure SaveZipColumnWidths(ASide: Integer);
      procedure LoadZipColumnWidths(ASide: Integer);
      procedure ZipTestGuard;
      procedure ChangeArchivePaneLocations(Exchange: Boolean);
      procedure ZipPreviewCommand(EditMode: Boolean);
      function TransferDragSide(AControl: TObject): Integer;
      function TransferDragTarget(Sender, Source: TObject; X, Y: Integer): string;
      function TryShellDrag(AList: TLMDShellList; ASide: Integer;
        Button: TMouseButton; Shift: TShiftState; X, Y: Integer): Boolean;
      procedure TransferDragMouseDown(Sender: TObject; Button: TMouseButton;
        Shift: TShiftState; X, Y: Integer);
      procedure TransferDragOver(Sender, Source: TObject; X, Y: Integer;
        State: TDragState; var Accept: Boolean);
      procedure TransferDragDrop(Sender, Source: TObject; X, Y: Integer);
      procedure ZipCopyOut(AMove: Boolean = False);
      procedure ZipCopyIn(AMove: Boolean);
      procedure ZipModify(CreateFolder: Boolean);
      procedure ZipOpenFile(Sender: TObject);
      procedure UpdateZipNormalCommands;
      procedure WMSelectionCaption(var Msg: TMessage); message WM_APP + 200;
      procedure WMApplyMenuRightJustify(var Msg: TMessage); message WM_APP + 201;
      procedure WMNormalParentSelection(var Msg: TMessage); message WM_APP + 199;
      procedure WMNormalParentOrder(var Msg: TMessage); message WM_APP + 203;
      procedure WMZipExit(var Msg: TMessage); message WM_APP + 198;
      procedure RestartNormalClick(Sender: TObject);
      procedure QuickOpen(AList: TLMDShellList; const Initial: string);
      procedure QuickClose(ReturnFocus: Boolean);
      procedure QuickFind(Direction: Integer);
      procedure QuickChange(Sender: TObject);
      procedure QuickArrowClick(Sender: TObject);
      procedure QuickExit(Sender: TObject);
      procedure QuickKey(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure QuickKeyPress(Sender: TObject; var Key: Char);
      function QuickInput(AList: TLMDShellList; var Msg: TMessage): Boolean;
      procedure LoadZipMeta(AList: TLMDShellList);
      procedure NavigateRootL;
      procedure NavigateRootR;
      procedure InitDriveBars;
      procedure InitFolderTabs;
      procedure QueueFolderTabLayout(Sender: TObject);
      procedure FolderTabLayoutTick(Sender: TObject);
      procedure UpdateFolderTabLayout(Sides: Integer);
      procedure FolderTabsMultiLineClick(Sender: TObject);
      procedure CaptureFolderTabState(Side, Index: Integer);
      procedure RestoreFolderTabState(Side, Index: Integer);
      procedure SaveFolderTabs(Ini: TIniFile);
      procedure LoadFolderTabs;
      procedure ToggleBottomDetails(Sender: TObject);
      procedure ExpandBottomDetails;
      function FolderTabLocked(Side, Index: Integer): Boolean;
      procedure SyncFolderTab(Side: Integer);
      function FolderTabVisualCaption(Side, Index: Integer): string;
      procedure ApplyFolderTabVisual(Side, Index: Integer);
      procedure QueueFolderTabVisual(Side, Index: Integer);
      procedure QueueNavigationVisuals(Side: Integer);
      procedure PostNavigationVisuals;
      procedure WMNavigationVisuals(var Msg: TMessage); message WM_APP + 202;
      procedure FolderTabChange(Sender: TObject);
      procedure FolderTabDraw(Control: TCustomTabControl; TabIndex: Integer;
        const Rect: TRect; Active: Boolean);
      function FolderTabImageIndex(const Path: string): Integer;
      procedure UpdateFolderTabImages(Side: Integer; Index: Integer = -1);
      function FitFolderTabCaption(Side: Integer; const Caption: string): string;
      function FolderTabDefaultCaption(const Path: string): string;
      function FolderTabAt(T: TTabControl; X, Y: Integer): Integer;
      function FolderTabEmptyAt(T: TTabControl; X, Y: Integer): Boolean;
      procedure FolderTabMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
      procedure FolderTabMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
      procedure FolderTabMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
      procedure FolderTabMenuClick(Sender: TObject);
      procedure FillFolderTabList(Side: Integer; Menu: TMenuItem;
        KeepCount: Integer = 0);
      procedure FolderTabListClick(Sender: TObject);
      procedure MoveFolderTabToOtherSide(Side, Index: Integer);
      procedure FolderTabCommand(Side, Command: Integer);
      function SwitchFolderTab(Side, Index: Integer): Boolean;
      procedure LayoutDriveBar(Side: Integer);
      procedure DriveBarResize(Sender: TObject);
      procedure RebuildDriveBars(AMask: DWORD);
      procedure DriveBarClick(Sender: TObject);
      procedure SelectDrive(Side, Index: Integer);
      procedure ShowDriveChoice(Side: Integer);
      procedure RefreshDriveLabels(Mask: DWORD; Refresh: Boolean);
      function DriveChoiceCaption(Index: Integer): string;
      procedure DriveBarMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
      procedure NormalizeDriveSelection;
      function DriveBarMask: DWORD;
      procedure DriveBarTick(Sender: TObject);
      procedure UpdateDriveBarView(Side: Integer; NavigationOnly: Boolean);
      function DriveSpaceCaption(const Root: string): string;
      procedure ApplyShellListFilter(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
      procedure TrackReturnFolder(Side: Integer; AFolder: TLMDShellFolder);
      procedure RestoreReturnFolder(Side: Integer);
      procedure ColumnQuietTimerTick(Sender: TObject);
      procedure SetSizeColumnValues(Side: Integer; const Path: string;
        const Values: TSizeColumnValues);
      procedure UpdateSizeColumn(AList: TLMDShellList; Side: Integer);
      procedure ResetDirectorySizes(AList: TLMDShellList; AFolder: TLMDShellFolder;
        var APath: string; var AGeneration: UInt64; Force: Boolean = False);
      procedure CaptureFolderOrder(AList: TLMDShellList; AFolder: TLMDShellFolder;
        var Msg: TMessage; var AOrder: TArray<string>; var APath: string);
      procedure DeleteTreeRedrawTimerTick(Sender: TObject);
      procedure BeginDeleteSelection(AList: TLMDShellList;
        const DeleteRows: TArray<Integer>; CursorIndex: Integer);
      procedure DeleteFileSelection(AList: TLMDShellList; Permanent: Boolean);
      function FileOperationRows(AList: TLMDShellList; Folder: TLMDShellFolder;
        Side: Integer): TArray<Integer>;
      function CollectOperationPaths(AList: TLMDShellList; const Rows: TArray<Integer>;
        Paths: TStrings): Boolean;
      function CollectPaneTransfer(AList: TLMDShellList; Folder: TLMDShellFolder;
        Side: Integer; Paths: TStrings; out Rows: TArray<Integer>;
        out Captions, MarkKeys: TArray<string>): Boolean;
      procedure FinishTransferCursor(AList: TLMDShellList; const Rows: TArray<Integer>;
        const Captions: TArray<string>; const Completed: TArray<Boolean>;
        AMove, RefreshSource: Boolean);
      procedure TransferMainSelection(AList, ATargetList: TLMDShellList;
        ASource, ADest: TLMDShellFolder; AMove: Boolean; const ATargetPath: string = '');
      procedure ExecutePaneTransfer(AMove: Boolean);
      procedure FinishDeleteSelection(AList: TLMDShellList);
      procedure EnsureDeleteCursor;
      procedure DeleteSelectionTimerTick(Sender: TObject);
      procedure RegroupNormalAfterNavigation(AList: TLMDShellList; AFolder: TLMDShellFolder;
        AAllowVerifiedSkip: Boolean = False);
      procedure ClearVerifiedNavOrder(Side: Integer);
      procedure QueueNormalParentOrder(ASide: Integer);
      procedure CheckNormalParentOrder(ASide: Integer);
      procedure InitParentDummy;
      procedure EnsureStartupParentEntry(ASide: Integer);
      procedure StartupParentTimerTick(Sender: TObject);
      procedure ParentBeforeCount(AList: TLMDShellList; AFolder: TLMDShellFolder; var Msg: TMessage;
        ARegroupOnly: Boolean = False; AOrderChanged: PBoolean = nil;
        AAllowVerifiedSkip: Boolean = False);
      function ParentInput(AList: TLMDShellList; var Msg: TMessage): Boolean;
      procedure ParentNavigate(AList: TLMDShellList);
      procedure HandleListMouseDown(AList: TLMDShellList; ASide: Integer; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
      procedure HandleListKeyDown(AList: TLMDShellList; AFolder: TLMDShellFolder; ASide: Integer; var Key: Word; Shift: TShiftState);
      function NormalColumnSort(AList: TLMDShellList; AFolder: TLMDShellFolder;
        ASide: Integer; AOldProc: TWndMethod; var Msg: TMessage): Boolean;
      procedure List1WindowProc(var Msg: TMessage);
      procedure List2WindowProc(var Msg: TMessage);
      procedure ClearNavigationAttributes(Side: Integer);
      function TryNavigationAttributes(Side: Integer; const ItemPath: string;
        Build: Boolean; out Attr: DWORD): Boolean;
      function DirectorySizeKey(AList: TLMDShellList; const Caption: string): string;
      procedure RequestDirectorySize(AList: TLMDShellList; var Key: Word);
      procedure RequestAllDirectorySizes(AList: TLMDShellList);
      procedure DirectorySizesMenuClick(Sender: TObject);
      procedure StartDirectorySizeJob(Side: Integer; const Tasks: TArray<TDirectorySizeTask>);
      procedure CancelDirectorySizes(Side: Integer);
      procedure DirectorySizeTick(Sender: TObject);
      procedure SetFolderStatusBase(Side: Integer; const Path: string;
        FileCount, DirCount: Integer; TotalSize: Int64; const DirectoryNames: TArray<string>);
      procedure UpdateDirectorySizeStatus(Side: Integer);
      procedure DrawSizeCell(AList: TLMDShellList; var Msg: TMessage);
      function FormattedFileSize(Bytes: Int64): string;
      function MarkedForDrawing(AList: TLMDShellList; AFolder: TLMDShellFolder;
        ASide, AIndex: Integer): Boolean;
      function FreePDF64Speicher: UInt64;
      procedure StatusBarAnpassen;
      procedure FitShellListColumns(AList: TLMDShellList);
      function FolderPaintLocked(ASide: Integer): Boolean;
      function OneDriveColumnTransition(ASide: Integer): Boolean;
      function FolderColumnQuietDelay(ASide: Integer): Cardinal;
      procedure UpdateOneDrivePane(AList: TLMDShellList; ASide: Integer; Header: HWND);
      procedure ClearOneDriveRows(ASide: Integer);
      procedure OneDriveTimerTick(Sender: TObject);
      procedure RedrawOneDriveChanges(AList: TLMDShellList;
        const OldRows, NewRows: TOneDriveRows);
      function CaptureOneDriveRows(AList: TLMDShellList; ASide, First, Last: Integer;
        out Rows: TOneDriveRows): Boolean;
      function OneDriveRowState(ASide, Index: Integer; const Caption: string): TOneDriveState;
      procedure DrawOneDriveCell(AList: TLMDShellList; ASide: Integer; var Msg: TMessage);
      procedure RestoreStableInfoColumns(AList: TLMDShellList);
      procedure EnsureListSubclass(AList: TLMDShellList);
      procedure WMFreePDFHelp(var Msg: TMessage); message WM_HELP;
      procedure WMZipPilot(var Msg: TMessage); message WM_APP + 197;
      procedure WMDriveChoice(var Msg: TMessage); message WM_APP + 195;
      procedure WMDriveNavigate(var Msg: TMessage); message WM_APP + 196;
      procedure WMTransferButton(var Msg: TMessage); message WM_APP + 176;
      procedure WMFitShellListColumns(var Msg: TMessage); message WM_APP + 173;
      procedure RequestFolderStatus(Side: Integer);
      procedure StartFolderStatus(Side: Integer);
      procedure FolderStatusTick(Sender: TObject);
      procedure WMUpdateFolderStatus(var Msg: TMessage); message WM_APP + 175;

      procedure WMStartInTray(var Msg: TMessage); message WM_START_IN_TRAY;
      procedure WMActivateFreePDFMain(var Msg: TMessage); message WM_ACTIVATE_FREEPDF_MAIN;
      procedure WMSearchCopyData(var Msg: TMessage); message WM_COPYDATA;
      function GoToSearchZipResult(const APath: string; Side: Integer; IsDir: Boolean): Boolean;
      procedure RestoreSearchPreviewWindow;
      function SearchPreviewWindowValid: Boolean;

      procedure ApplyActualName(ShellItem: TLMDCustomShellItem);
    public
      { Public-Deklarationen }
      PDF_UeberwachungsDatei: string;
      FormLoaded: Boolean;
      procedure UpdatePrinterStatus(RefreshPrinter: Boolean = False);
      function GoToSearchResult(const APath: string; ASide: Integer = 0): Boolean;
      procedure RefreshTransferList(AList: TLMDShellList);
      procedure RefreshZipCopyTarget(AList: TLMDShellList; AFolder: TLMDShellFolder;
        const Dest: string; Targets: TStrings);
      procedure RefreshSearchTransfer(const Dest: string; Paths: TStrings; AMove: Boolean);
      procedure AllesSpeichern;
      procedure SaveCounter;
      procedure FavClose;
      procedure HistoryWindowProc(Side: Integer; var Msg: TMessage);
      procedure HistoryLeftWindowProc(var Msg: TMessage);
      procedure HistoryRightWindowProc(var Msg: TMessage);
      procedure HistoryCloseUp(Side: Integer);
      procedure HistoryDropDown(Side: Integer);
      procedure InitFavoritePopups;
      function FavoritePopupVisible(Side: Integer): Boolean;
      procedure HideFavoritePopup(Side: Integer);
      procedure LayoutFavorites(Side: Integer);
      procedure ToggleFavoritePopup(Side: Integer);
      function FavoriteNavigateKey(Key: Word): Boolean;
      procedure OpenFavoriteInNewTab(Side, Index: Integer);
      procedure ShowBottomPreview;
      procedure LayoutMemoButton;
      procedure SetMemoButtonVisible(AVisible: Boolean);
      function PreviewSearchText(const Source: string): Boolean;
      procedure PlaySoundFile(FileName: string);
      procedure WMSysCommand(var Message: TWMSysCommand); message WM_SYSCOMMAND;
      procedure WMSettingChange(var Message: TMessage); message WM_SETTINGCHANGE;
      procedure WMQueryEndSession(var Msg: TWMQueryEndSession); message WM_QUERYENDSESSION;
      procedure ActiveControlChanged(Sender: TObject);
      procedure PDFVerknuepfungClick(Sender: TObject);
    protected
      procedure CreateWnd; override;
    published
      { Doppelclick auf Splitter }
      property OnDblClick;
  end;

var
  FreePDF64_Form: TFreePDF64_Form;
  // Globale Variablen
  Left, Top, Width, Height: Integer;
  AP4, AP5, AP6, Editor, Ghostscript, ViewJPEG, QPDF, STA1, STA2, Auswahl,
    ExifTool, GE, Versch3, Versch5, A_S, B_Z, Ziel, AP3,
    MERGEDATEI, Ziel2, MonitoringFile, StartFolder, Text_FormatBtn, PDFA_1,
    PDFX_1: String;
  ParaJN, Versch1, Vol1, Vol2, PDFPanelH, Counter: Integer;
  ABBRUCH, LI, RE, LF, RF, Versch6, Versch7, Versch8, Versch9, Versch10,
    Versch11, Do1, In1, Überwachung_Erstellung, Links, Rechts,
    Windows_Session_End, FAbbrechen, Splash, Tray1, Popup_Aufruf,
    ShowVomTray, Suche_ItemAnzeigen, Info_Anzeigen: Boolean;
  Baum: Byte;
  Hochkommata: String[1];
  KnownNetworkDrives: array['A'..'Z'] of string;
  HinweisAutoFormat: Boolean = True;
  // Verhindert, dass Auswahl-/Tastaturereignisse den PDF-Prüfbericht schließen.
  PDFReportActive: Boolean = False;
  PDFImageCreationOK: Boolean = False;
  PDFImageConversionActive: Boolean = False;


function SearchZipPreview(const Source: string; out Root: string): string;
procedure SearchZipImage(const Source: string);
procedure OpenSearchEditor(const Source: string; const AEditor: string = '');
procedure SearchZipCleanup(const Root: string);
function SearchZipTempRoot: string;
procedure SearchZipPDF(const Source: string);
procedure SearchZipRemove(Paths: TStrings);
function SearchZipExtract(const Source, Root: string): string;
function SplitSearchArchivePath(const P: string; out Archive, Entry: string): Boolean;
function GetSearchFileInfo(const ExePath, Source: string): string;
procedure NotifyEditedSearchArchive(SenderWnd: HWND; const Source: string);

implementation

uses
  Einstellungen_Unit, Encrypt_Unit, DokuInfo_Unit,
  Seiten_Unit, Favoriten_Unit, Favoriten2_Unit, Auswahl_Unit,
  Info_Unit, FreePDF64_Notify_Unit, Einstellungen_Hilfe_Unit,
  Wasserzeichen_Unit, Zusatz_Unit, Splashscreen_Unit,
  Dateianlage_Unit, Status_Unit, Anleitung_Unit, uFreePDFSearchProcess,
  uFreePDFFileConflict, FreePDF64PrinterConfig, uPortableViewerLauncher, System.Rtti, System.TypInfo, System.Zip, System.IOUtils, System.Hash, System.NetEncoding, System.JSON, uFreePDFImagePDF, uFreePDFFontAnalysis, uFreePDFTextAnalysis, uFreePDFDocumentTools, OfficeLauncher; 

{$R *.DFM}
{$R FreePDF64.res}

var
  GDriveProbeBusy: array[0..25] of Integer;
  GDriveProbeState: array[0..25] of Integer;
  GExplorerSystemFilesKnown: Boolean = False;
  GExplorerSystemFilesValue: Boolean = False;

function IsZipTempPath(const Path: string): Boolean; forward;
function StableStartupFolder: string; forward;
function SafeSavedFolder(Ini: TIniFile; Side: Integer; const Path,
  Fallback: string): string; forward;


// Schneller, vergleichbarer Snapshot der obersten Verzeichnisebene bzw. des
// ZIP-Archivs. Keine Shell-Objekte, keine rekursive Aufzaehlung, keine Inhalte.
function ReadZipSyncStamp(const Path: string; out Stamp: string): Boolean;
var
  FD: TWin32FindData;
  Data: WIN32_FILE_ATTRIBUTE_DATA;
  H: THandle;
  Names: TStringList;
  N, Drive: string;
  function AttributesKey(Attr, SizeHigh, SizeLow: DWORD; const Created, Written: TFileTime): string;
  begin
    Result := IntToHex(Attr, 8) + IntToHex(SizeHigh, 8) + IntToHex(SizeLow, 8) +
      IntToHex(Created.dwHighDateTime, 8) + IntToHex(Created.dwLowDateTime, 8) +
      IntToHex(Written.dwHighDateTime, 8) + IntToHex(Written.dwLowDateTime, 8);
  end;
begin
  Result := False; Stamp := '';
  Drive := ExtractFileDrive(Path);
  // Keine zusaetzlichen synchronen Netzlaufwerkabfragen.
  if (Length(Drive) <> 2) or (Length(Path) <= 2) or
     (GetDriveType(PChar(Drive + '\')) <> DRIVE_FIXED) then Exit;
  if not GetFileAttributesEx(PChar(Path), GetFileExInfoStandard, @Data) then Exit;
  if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) = 0 then
  begin
    Stamp := 'F|' + AttributesKey(Data.dwFileAttributes, Data.nFileSizeHigh, Data.nFileSizeLow,
      Data.ftCreationTime, Data.ftLastWriteTime);
    Exit(True);
  end;
  Names := TStringList.Create;
  try
    Names.CaseSensitive := True;
    H := Winapi.Windows.FindFirstFile(PChar(IncludeTrailingPathDelimiter(Path) + '*'), FD);
    if H = INVALID_HANDLE_VALUE then
    begin
      if GetLastError = ERROR_FILE_NOT_FOUND then begin Stamp := 'D|'; Result := True; end;
      Exit;
    end;
    try
      repeat
        N := string(PChar(@FD.cFileName[0]));
        if (N <> '.') and (N <> '..') then
          Names.Add(N + #1 + AttributesKey(FD.dwFileAttributes, FD.nFileSizeHigh, FD.nFileSizeLow,
            FD.ftCreationTime, FD.ftLastWriteTime));
        // Auf sehr grossen Verzeichnissen bleibt die normale Shell-Verarbeitung aktiv.
        if Names.Count > 4096 then Exit;
      until not Winapi.Windows.FindNextFile(H, FD);
      if GetLastError <> ERROR_NO_MORE_FILES then Exit;
    finally Winapi.Windows.FindClose(H); end;
    Names.Sort;
    Stamp := 'D|' + Names.Text;
    Result := True;
  finally Names.Free; end;
end;

type
  TFolderStripTabControl = class(TTabControl)
  private
    FOnLayoutChanged: TNotifyEvent;
    FLastLayoutWidth: Integer;
    procedure DrawTabSeparators(DC: HDC; RightEdge, BottomEdge: Integer);
  protected
    procedure WndProc(var Message: TMessage); override;
    procedure WMPaint(var Message: TWMPaint); message WM_PAINT;
  public
    function TabDisplayRight: Integer;
    function PartialTabAt(X, Y: Integer): Integer;
    property OnLayoutChanged: TNotifyEvent read FOnLayoutChanged write FOnLayoutChanged;
  end;

  TDriveTreeAccess = class(TLMDShellTree);
  TShellListDragAccess = class(TLMDShellList);
  TFileDragSource = class(TInterfacedObject, IDropSource)
  public
    function QueryContinueDrag(fEscapePressed: BOOL; grfKeyState: Longint): HResult; stdcall;
    function GiveFeedback(dwEffect: Longint): HResult; stdcall;
  end;
  TExplorerDropTarget = class(TInterfacedObject, IDropTarget)
  private
    FOwner: TFreePDF64_Form;
    FSide: Integer;
    FHasFiles: Boolean;
    function TargetPath(const Pt: TPoint): string;
    function AllowedEffect(Keys, Effects: Longint; const Pt: TPoint): Longint;
  public
    constructor Create(AOwner: TFreePDF64_Form; ASide: Integer);
    function DragEnter(const dataObj: IDataObject; grfKeyState: Longint;
      pt: TPoint; var dwEffect: Longint): HResult; stdcall;
    function DragOver(grfKeyState: Longint; pt: TPoint;
      var dwEffect: Longint): HResult; stdcall;
    function DragLeave: HResult; stdcall;
    function Drop(const dataObj: IDataObject; grfKeyState: Longint;
      pt: TPoint; var dwEffect: Longint): HResult; stdcall;
  end;

  TDriveChoiceForm = class(TForm)
  public
    Choices: TListBox;
    DriveIcons: TImageList;
    DriveIconIndices: array[1..27] of Integer;
    IconInset, IconGap: Integer;
    SelectedCommand: Integer;
    procedure ChoiceDrawItem(Control: TWinControl; Index: Integer;
      Rect: TRect; State: TOwnerDrawState);
    procedure ChoiceLabelsTick(Sender: TObject);
    procedure ConfirmChoice;
    procedure CMDialogKey(var Msg: TCMDialogKey); message CM_DIALOGKEY;
    procedure ChoiceKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ChoiceMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure ChoiceDeactivate(Sender: TObject);
  end;

  TFPListSubclassProc = function(hWnd: HWND; uMsg: UINT; wParam: WPARAM;
    lParam: LPARAM; uIdSubclass, dwRefData: NativeUInt): LRESULT; stdcall;

  TFolderTabItem = record
    mask: UINT;
    dwState: UINT;
    dwStateMask: UINT;
    pszText: PWideChar;
    cchTextMax: Integer;
    iImage: Integer;
    lParam: LPARAM;
  end;

  TDriveSpaceJob = class(TInterfacedObject, IDriveSpaceJob)
  private
    FRoot, FVolumeName: string;
    FFreeBytes, FTotalBytes: Int64;
    FHaveSpace: Boolean;
    FDone: Integer;
  public
    constructor Create(const Root: string);
    procedure Execute;
    function TryRead(out VolumeName: string; out FreeBytes, TotalBytes: Int64;
      out HaveSpace: Boolean): Boolean;
  end;

  TDriveLabelJob = class(TInterfacedObject, IDriveLabelJob)
  private
    FIndex, FDone: Integer;
    FName: string;
  public
    constructor Create(Index: Integer);
    procedure Execute;
    function TryRead(out Name: string): Boolean;
  end;

  TFolderStatusJob = class(TInterfacedObject, IFolderStatusJob)
  private
    FPath: string;
    FShowHidden, FShowSystem, FSuccess: Boolean;
    FDone, FFileCount, FDirCount: Integer;
    FTotalSize: Int64;
    FSizeValues: TSizeColumnValues;
    FDirectoryNames: TArray<string>;
  public
    constructor Create(const Path: string; ShowHidden, ShowSystem: Boolean);
    procedure Execute;
    function TryRead(out FileCount, DirCount: Integer; out TotalSize: Int64;
      out Success: Boolean; out SizeValues: TSizeColumnValues;
      out DirectoryNames: TArray<string>): Boolean;
  end;

function FPSetWindowSubclass(hWnd: HWND; pfnSubclass: TFPListSubclassProc;
  uIdSubclass, dwRefData: NativeUInt): BOOL; stdcall;
  external 'comctl32.dll' name 'SetWindowSubclass';

function FPRemoveWindowSubclass(hWnd: HWND; pfnSubclass: TFPListSubclassProc;
  uIdSubclass: NativeUInt): BOOL; stdcall;
  external 'comctl32.dll' name 'RemoveWindowSubclass';

function FPDefSubclassProc(hWnd: HWND; uMsg: UINT; wParam: WPARAM;
  lParam: LPARAM): LRESULT; stdcall;
  external 'comctl32.dll' name 'DefSubclassProc';

function FPSetListWindowTheme(hWnd: HWND; pszSubAppName, pszSubIdList: PWideChar): HRESULT; stdcall;
  external 'uxtheme.dll' name 'SetWindowTheme';

// Vorwärtsdeklaration, da die Routine bereits in den
// Verzeichniswechsel- und Menü-Handlern verwendet wird.


// Liefert den Beginn der kuenstlichen Scrollrinne, sonst 0 (native Scrollbar).
function PaintEmptyListScrollGutter(hWnd: HWND; Dpi: UINT): Integer;
var
  SI: TScrollInfo;
  CR: TRect;
  Gutter: Integer;
  DC: HDC;
  OldPen: HPEN;
  Pen: HPEN;
  HasScroll: Boolean;
begin
  Result := 0;
  if not IsWindow(hWnd) then Exit;

  ZeroMemory(@SI, SizeOf(SI));
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
  HasScroll := GetScrollInfo(hWnd, SB_VERT, SI) and
    (SI.nPage > 0) and
    ((SI.nMax - SI.nMin + 1) > Integer(SI.nPage));

  // Bei echtem Scrollbedarf zeichnet Windows den nativen Scrollbalken.
  if HasScroll then Exit;
  if not GetClientRect(hWnd, CR) then Exit;

  Gutter := GetSystemMetricsForDpi(SM_CXVSCROLL, Dpi);
  if (Gutter <= 0) or (CR.Right - CR.Left <= Gutter) then Exit;

  // Nur die leere Scrollleistenrinne zeichnen: kein Thumb und keine Pfeile.
  CR.Left := CR.Right - Gutter;
  Result := CR.Left;
  DC := GetDC(hWnd);
  if DC = 0 then Exit;
  try
    FillRect(DC, CR, GetSysColorBrush(COLOR_BTNFACE));
    Pen := CreatePen(PS_SOLID, 1, GetSysColor(COLOR_3DSHADOW));
    if Pen <> 0 then
    begin
      OldPen := SelectObject(DC, Pen);
      MoveToEx(DC, CR.Left, CR.Top, nil);
      LineTo(DC, CR.Left, CR.Bottom);
      SelectObject(DC, OldPen);
      DeleteObject(Pen);
    end;
  finally
    ReleaseDC(hWnd, DC);
  end;
end;

// ZIP-Listen erhalten dieselbe leere Scrollleistenrinne wie normale Listen.
function FreePDF64ZipGutterSubclass(hWnd: HWND; uMsg: UINT; wParam: WPARAM;
  lParam: LPARAM; uIdSubclass, dwRefData: NativeUInt): LRESULT; stdcall;
begin
  if uMsg = WM_NCDESTROY then
    FPRemoveWindowSubclass(hWnd, FreePDF64ZipGutterSubclass, uIdSubclass);
  Result := FPDefSubclassProc(hWnd, uMsg, wParam, lParam);
  if uMsg = WM_PAINT then
    PaintEmptyListScrollGutter(hWnd, GetDpiForWindow(hWnd));
end;

function BlockRootBackspace(AList: TLMDShellList; AFolder: TLMDShellFolder;
  AMsg: UINT; AKey: WPARAM): Boolean;
var
  P, D: string;
begin
  Result := False;
  if not ((AMsg = WM_KEYDOWN) or (AMsg = WM_KEYUP) or
    (AMsg = WM_CHAR) or (AMsg = CN_KEYDOWN) or
    (AMsg = CN_KEYUP) or (AMsg = CN_CHAR)) or (AKey <> VK_BACK) then Exit;
  if (AList = nil) or (AFolder = nil) then Exit;
  if AList.IsEditing or not Assigned(AFolder.ActiveFolder) then Exit;
  P := ExcludeTrailingPathDelimiter(AFolder.ActiveFolder.PathName);
  D := ExtractFileDrive(P);
  Result := (D <> '') and SameText(P, D);
end;

// Cursorposition der inaktiven Liste anzeigen, ohne eine Auswahl zu setzen.
procedure PaintInactiveListCursor(AWnd: HWND; APaintRegion: HRGN;
  GutterLeft: Integer);
var
  Index: LRESULT;
  R, Client: TRect;
  DC: HDC;
begin
  if (APaintRegion = 0) or (GetFocus = AWnd) then Exit;
  Index := SendMessage(AWnd, LVM_GETNEXTITEM, High(NativeUInt), LVNI_FOCUSED);
  if Index < 0 then Exit;
  R.Left := LVIR_BOUNDS;
  if SendMessage(AWnd, LVM_GETITEMRECT, WPARAM(Index), LPARAM(@R)) = 0 then Exit;
  if not GetClientRect(AWnd, Client) then Exit;
  if (R.Top < Client.Top) or (R.Bottom > Client.Bottom) then Exit;
  R.Left := Client.Left;
  R.Right := Client.Right;
  // Die native Scrollbar liegt bereits ausserhalb des ClientRect.
  // Nur die kuenstliche Scrollrinne muss explizit ausgespart werden.
  if GutterLeft > Client.Left then
    R.Right := Min(R.Right, GutterLeft);
  InflateRect(R, -1, 0);
  if R.Right <= R.Left then Exit;
  DC := GetDC(AWnd);
  if DC = 0 then Exit;
  try
    // XOR-Rahmen nur dort zeichnen, wo Windows den Hintergrund neu gemalt hat.
    if SelectClipRgn(DC, APaintRegion) > NULLREGION then
      DrawFocusRect(DC, R);
  finally
    ReleaseDC(AWnd, DC);
  end;
end;

function FreePDF64ListSubclass(hWnd: HWND; uMsg: UINT; wParam: WPARAM;
  lParam: LPARAM; uIdSubclass, dwRefData: NativeUInt): LRESULT; stdcall;
var
  Form: TFreePDF64_Form;
  Side, Col: Integer;
  QuietUntil: UInt64;
  HeaderHandle: Winapi.Windows.HWND;
  NM: PNMHdr;
  ColumnMask: PCardinal;
  ColumnWidthPtr: PInteger;
  OriginalColumnWidth: Integer;
  HotIndex, FocusIndex: LRESULT;
  MouseOverItem: Boolean;
  PaintRegion: HRGN;
  GutterLeft: Integer;
begin
  Form := TFreePDF64_Form(Pointer(dwRefData));
  if (Form = nil) then
  begin
    Result := FPDefSubclassProc(hWnd, uMsg, wParam, lParam);
    Exit;
  end;

  if uIdSubclass = $F64001 then
    Side := 1
  else
    Side := 2;

  case uMsg of
    WM_KILLFOCUS, WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN:
      Form.FShiftArrowMode[Side] := samIdle;
  end;
  // Nur Nebenarbeiten zurueckstellen, niemals Eingabe oder Neuzeichnung.
  case uMsg of
    WM_MOUSEWHEEL, WM_MOUSEHWHEEL, WM_VSCROLL, WM_HSCROLL, WM_KEYDOWN:
      Form.FListInputUntil[Side] := GetTickCount64 + 120;
  end;
  // Eine schnelle Eingabe nach dem Loeschen hat Vorrang vor spaeten
  // Shell-Updates; der Timer darf dann den Cursor nicht mehr versetzen.
  if (uMsg = WM_KEYDOWN) or (uMsg = WM_LBUTTONDOWN) or
     (uMsg = WM_RBUTTONDOWN) or (uMsg = WM_MBUTTONDOWN) then
    if Assigned(Form.FDeleteSelectionTimer) and Form.FDeleteSelectionTimer.Enabled then
      Form.FDeleteRestorePending := False;

  // Backspace im Stammverzeichnis vor der nativen LMD-Verarbeitung sperren.
  if ((Side = 1) and BlockRootBackspace(Form.LMDShellList1,
      Form.LMDShellFolder1, uMsg, wParam)) or
     ((Side = 2) and BlockRootBackspace(Form.LMDShellList2,
      Form.LMDShellFolder2, uMsg, wParam)) then
  begin
    Result := 0;
    Exit;
  end;

  // LMD baut die Spalten schon vor OnChange neu auf. Zwischen den
  // einzelnen Schritten darf weder Liste noch Header neu zeichnen.
  if (uMsg = WM_NCDESTROY) then
  begin
    Form.FColumnQuietUntil[Side] := 0;
    Form.FFastNavigationPaint[Side] := False;
    Form.ClearVerifiedNavOrder(Side);
    Form.FFolderRedrawLocked[Side] := False;
    Form.ClearOneDriveRows(Side);
  end;
  if (uMsg = WM_SETREDRAW) and (wParam <> 0) and
     Form.FolderPaintLocked(Side) then
  begin
    Result := 0;
    Exit;
  end;
  // Bei einem Wechsel mit/ohne Statusspalte auch den ersten nativen
  // Mengenwechsel sperren, falls LMD ihn vor OnChange sendet.
  if Form.FormLoaded and not Form.FFitColumns and
     (((uMsg = LVM_FIRST + 26) or (uMsg = LVM_FIRST + 96)) or
      ((uMsg = LVM_SETITEMCOUNT) and not Form.FFolderRedrawLocked[Side] and
       Form.OneDriveColumnTransition(Side))) and
     not Form.FHeaderTracking[Side] and
     (Form.FParentNavigationList = nil) and
     (Form.FFolderRedrawLocked[Side] or IsWindowVisible(hWnd)) then
  begin
    if not Assigned(Form.FColumnQuietTimer) then
    begin
      Form.FColumnQuietTimer := TTimer.Create(Form);
      Form.FColumnQuietTimer.Enabled := False;
      Form.FColumnQuietTimer.Interval := 15;
      Form.FColumnQuietTimer.OnTimer := Form.ColumnQuietTimerTick;
    end;
    QuietUntil := GetTickCount64 + Form.FolderColumnQuietDelay(Side);
    // Eine noch laufende laengere Sperre (z.B. Elternnavigation) nie kuerzen.
    if QuietUntil > Form.FColumnQuietUntil[Side] then
      Form.FColumnQuietUntil[Side] := QuietUntil;
    Form.FColumnQuietTimer.Enabled := True;
    if not Form.FFolderRedrawLocked[Side] then
    begin
      Form.FFolderRedrawLocked[Side] := True;
      FPDefSubclassProc(hWnd, WM_SETREDRAW, 0, 0);
      HeaderHandle := SendMessage(hWnd, LVM_GETHEADER, 0, 0);
      if HeaderHandle <> 0 then
        SendMessage(HeaderHandle, WM_SETREDRAW, 0, 0);
    end;
  end;
  if ((uMsg = WM_PAINT) or (uMsg = WM_ERASEBKGND)) and
     Form.FolderPaintLocked(Side) then
  begin
    if uMsg = WM_PAINT then
    begin
      ValidateRect(hWnd, nil);
      Result := 0;
    end
    else
      Result := 1; // Hintergrund erst mit der fertigen Liste zeichnen.
    Exit;
  end;

  // Die reine Statusspalte ist fest und nimmt nicht an LMD-AutoSize teil.
  if Form.FormLoaded and not Form.FFitColumns and (wParam = 5) then
  begin
    if uMsg = LVM_SETCOLUMNWIDTH then
    begin
      Result := 1;
      Exit;
    end;
    if ((uMsg = LVM_FIRST + 26) or (uMsg = LVM_FIRST + 96)) and
       (lParam <> 0) and ((PCardinal(lParam)^ and $0002) <> 0) then
    begin
      ColumnWidthPtr := PInteger(NativeUInt(lParam) + 8);
      OriginalColumnWidth := ColumnWidthPtr^;
      ColumnWidthPtr^ := Form.FOneDriveWidth[Side];
      try
        Result := FPDefSubclassProc(hWnd, uMsg, wParam, lParam);
      finally
        ColumnWidthPtr^ := OriginalColumnWidth;
      end;
      Exit;
    end;
  end;

  // Die native ListView-Nachricht abfangen. SendMessage-Aufrufe der
  // LMD-Komponente umgehen den VCL-WindowProc-Hook und muessen deshalb
  // direkt am nativen Fenster kontrolliert werden.
  if (uMsg = LVM_SETCOLUMNWIDTH) and
     (Form.FormLoaded or Form.FColumnGuardActive) and
     not Form.FFitColumns and not Form.FHeaderTracking[Side] and
     (wParam <= 4) then
  begin
    Col := Integer(wParam);
    if Form.FStableWidths[Side, Col] > 0 then
    begin
      Result := 1;
      Exit;
    end;
  end;

  // Beide Zeichensatzvarianten von LVM_SETCOLUMN abfangen.
  // LVM_FIRST + 26 = LVM_SETCOLUMNA, LVM_FIRST + 96 = LVM_SETCOLUMNW.
  // LVM_INSERTCOLUMN wird bewusst nicht abgefangen.
  if ((uMsg = LVM_FIRST + 26) or (uMsg = LVM_FIRST + 96)) and
     (Form.FormLoaded or Form.FColumnGuardActive) and
     not Form.FFitColumns and not Form.FHeaderTracking[Side] and
     (wParam >= 1) and (wParam <= 4) and (lParam <> 0) then
  begin
    ColumnMask := PCardinal(lParam);
    Col := Integer(wParam);
    if ((ColumnMask^ and $0002) <> 0) and
       (Form.FStableWidths[Side, Col] > 0) then
    begin
      ColumnWidthPtr := PInteger(NativeUInt(lParam) + 8);
      OriginalColumnWidth := ColumnWidthPtr^;
      ColumnWidthPtr^ := Form.FStableWidths[Side, Col];
      try
        Result := FPDefSubclassProc(hWnd, uMsg, wParam, lParam);
      finally
        ColumnWidthPtr^ := OriginalColumnWidth;
      end;
      Exit;
    end;
  end;

  // Header-Dragging nativ erkennen, damit manuelle Breitenänderungen
  // weiterhin erlaubt und anschließend als neue Sollbreite gespeichert werden.
  if (uMsg = WM_NOTIFY) and (lParam <> 0) then
  begin
    NM := PNMHdr(lParam);
    if ((NM^.code = HDN_BEGINTRACKA) or (NM^.code = HDN_BEGINTRACKW) or
        (NM^.code = HDN_DIVIDERDBLCLICKA) or (NM^.code = HDN_DIVIDERDBLCLICKW)) and
       (NM^.hwndFrom = Winapi.Windows.HWND(SendMessage(hWnd, LVM_GETHEADER, 0, 0))) and
       ((PInteger(NativeUInt(lParam) + SizeOf(TNMHdr))^ = 5) or
        (PInteger(NativeUInt(lParam) + SizeOf(TNMHdr))^ = 1)) then
    begin
      Result := 1;
      Exit;
    end;
    HeaderHandle := 0;
    if (NM^.code = HDN_BEGINTRACKA) or (NM^.code = HDN_BEGINTRACKW) or
       (NM^.code = HDN_ENDTRACKA) or (NM^.code = HDN_ENDTRACKW) then
      HeaderHandle := SendMessage(hWnd, LVM_GETHEADER, 0, 0);
    if (HeaderHandle <> 0) and (NM^.hwndFrom = HeaderHandle) then
    begin
      if (NM^.code = HDN_BEGINTRACKA) or (NM^.code = HDN_BEGINTRACKW) then
        Form.FHeaderTracking[Side] := True;
      Result := FPDefSubclassProc(hWnd, uMsg, wParam, lParam);
      if (NM^.code = HDN_ENDTRACKA) or (NM^.code = HDN_ENDTRACKW) then
      begin
        for Col := 0 to 4 do
          Form.FStableWidths[Side, Col] :=
            SendMessage(hWnd, LVM_GETCOLUMNWIDTH, Col, 0);
        Form.FHeaderTracking[Side] := False;
        PostMessage(Form.Handle, WM_APP + 173, Side, 0);
      end;
      Exit;
    end;
  end;

  // HotItem auch bei direkter Anforderung durch LMD unterbinden.
  if uMsg = LVM_SETEXTENDEDLISTVIEWSTYLE then
    lParam := lParam and not NativeInt($000000C8);
  if uMsg = LVM_FIRST + 60 then
    wParam := High(NativeUInt);
  // Vor dem Zeichnen den HotItem-Zustand entfernen, nicht erst danach.
  if uMsg = WM_PAINT then
  begin
    if FPDefSubclassProc(hWnd, LVM_FIRST + 61, 0, 0) <> -1 then
      FPDefSubclassProc(hWnd, LVM_FIRST + 60, High(NativeUInt), 0);
    PaintRegion := 0;
    if GetFocus <> hWnd then
      PaintRegion := CreateRectRgn(0, 0, 0, 0);
    try
      if PaintRegion <> 0 then
        if GetUpdateRgn(hWnd, PaintRegion, False) <= NULLREGION then
        begin
          DeleteObject(PaintRegion);
          PaintRegion := 0;
        end;
      Result := FPDefSubclassProc(hWnd, uMsg, wParam, lParam);
      GutterLeft := PaintEmptyListScrollGutter(hWnd, Form.CurrentPPI);
      PaintInactiveListCursor(hWnd, PaintRegion, GutterLeft);
    finally
      if PaintRegion <> 0 then DeleteObject(PaintRegion);
    end;
    Exit;
  end;
  if (uMsg = LVM_SETITEMCOUNT) or (uMsg = $289E) then
    Form.ClearOneDriveRows(Side);
  Result := FPDefSubclassProc(hWnd, uMsg, wParam, lParam);
  if Form.FormLoaded and not (csDestroying in Form.ComponentState) and
     ((uMsg = WM_SETFONT) or (uMsg = $02E3)) then
  begin
    Form.FSizeColumnDirty[Side] := True;
    PostMessage(Form.Handle, WM_APP + 173, Side, 0);
  end;
  // LMD kann nach dem Setzen der Anzahl bzw. bei einer spaeten
  // Shell-Aktualisierung (auch ohne Anzahlwechsel) erneut sortieren.
  // Erst nach Rueckkehr aus LMD pruefen, nicht mitten im Cache-Aufbau.
  if (uMsg = LVM_SETITEMCOUNT) or (uMsg = $289E) then
    Form.QueueNormalParentOrder(Side);
  // Die native Hover-Zeichnung besitzt einen eigenen Mauszustand.
  // Nur bei freier Mausbewegung zuruecksetzen, niemals beim Ziehen.
  MouseOverItem := (uMsg = WM_MOUSEMOVE) or (uMsg = WM_MOUSEHOVER);
  if MouseOverItem and ((wParam and $0073) = 0) and
     (GetCapture <> hWnd) then
  begin
    FPDefSubclassProc(hWnd, WM_MOUSELEAVE, 0, 0);
    HotIndex := FPDefSubclassProc(hWnd, LVM_FIRST + 61, 0, 0);
    if HotIndex >= 0 then
    begin
      FPDefSubclassProc(hWnd, LVM_FIRST + 60, High(NativeUInt), 0);
      FPDefSubclassProc(hWnd, LVM_REDRAWITEMS, NativeUInt(HotIndex), HotIndex);
    end;
  end;

  if (uMsg = WM_SETFOCUS) or (uMsg = WM_KILLFOCUS) then
  begin
    if Form.FPaneTabFocusSwitch then
    begin
      // Nur den eigenen Cursorrahmen aktualisieren. Die native Liste
      // zeichnet die von ihr geänderten Auswahlzustände selbst neu.
      FocusIndex := FPDefSubclassProc(hWnd, LVM_GETNEXTITEM,
        High(NativeUInt), LVNI_FOCUSED);
      if FocusIndex >= 0 then
        FPDefSubclassProc(hWnd, LVM_REDRAWITEMS, NativeUInt(FocusIndex), FocusIndex);
    end
    else
      InvalidateRect(hWnd, nil, False);
  end;
end;


// Beim automatischen Anzeigen einer erzeugten PDF darf der gestartete
// Viewer die Vordergrundaktivierung von FreePDF64 übernehmen.
// Keine Wartezeit, kein erneutes Aktivieren des FreePDF64-Hauptfensters.
// Navigationseintrag: niemals das echte Elternverzeichnis als Shell-Objekt
// registrieren. Ein eigener leerer temporärer Ordner dient als Platzhalter.
procedure OpenCreatedPDFInViewer(const AFileName: string);
begin
  AllowSetForegroundWindow(DWORD(-1));
  OpenPDFPortable(AFileName);
end;

procedure TFreePDF64_Form.DeleteTreeRedrawTimerTick(Sender: TObject);
begin
  FDeleteTreeRedrawTimer.Enabled := False;
  case FDeleteTreeRedrawSide of
    1:
      begin
        LMDShellTree1.Perform(WM_SETREDRAW, 1, 0);
        LMDShellTree1.Invalidate;
      end;
    2:
      begin
        LMDShellTree2.Perform(WM_SETREDRAW, 1, 0);
        LMDShellTree2.Invalidate;
      end;
  end;
  FDeleteTreeRedrawSide := 0;
end;

procedure TFreePDF64_Form.BeginDeleteSelection(AList: TLMDShellList;
  const DeleteRows: TArray<Integer>; CursorIndex: Integer);
var Folder: TLMDShellFolder; I: Integer; Deleting: TArray<Boolean>;
begin
  if not Assigned(FDeleteSelectionTimer) then
  begin
    FDeleteSelectionTimer := TTimer.Create(Self);
    FDeleteSelectionTimer.Enabled := False;
    FDeleteSelectionTimer.Interval := 50;
    FDeleteSelectionTimer.OnTimer := DeleteSelectionTimerTick;
  end;
  FDeleteSelectionTimer.Enabled := False;
  FDeleteSelectionList := AList;
  FDeleteSelectionOldCount := AList.Items.Count;
  FDeleteLastCount := FDeleteSelectionOldCount;
  FDeleteExpectedCount := Max(0, FDeleteSelectionOldCount - Length(DeleteRows));
  // LVNI_FOCUSED ist der Cursor, nicht das erste rot markierte Objekt.
  FSelectAfterDeleteIndex := CursorIndex;
  if (FSelectAfterDeleteIndex < 0) and Assigned(AList.Selected) then
    FSelectAfterDeleteIndex := AList.Selected.Index;
  FDeleteCursorName := '';
  FDeleteNextName := '';
  FDeletePreviousName := '';
  FDeleteNextIndex := -1;
  FDeletePreviousIndex := -1;
  FDeleteRestorePending := True;
  if (FSelectAfterDeleteIndex >= 0) and
     (FSelectAfterDeleteIndex < AList.Items.Count) then
  begin
    FDeleteCursorName := AList.Items[FSelectAfterDeleteIndex].Caption;
    SetLength(Deleting, AList.Items.Count);
    for I in DeleteRows do
      if (I >= 0) and (I < Length(Deleting)) then Deleting[I] := True;
    // Falls der Cursor selbst geloescht wird: naechster noch vorhandener
    // Eintrag, sonst der vorherige. Bei Mehrfachloeschung nach Namen suchen.
    for I := FSelectAfterDeleteIndex + 1 to High(Deleting) do
      if not Deleting[I] then
      begin FDeleteNextName := AList.Items[I].Caption; FDeleteNextIndex := I; Break; end;
    for I := FSelectAfterDeleteIndex - 1 downto 0 do
      if not Deleting[I] then
      begin FDeletePreviousName := AList.Items[I].Caption; FDeletePreviousIndex := I; Break; end;
  end;
  FDeleteSelectionChecks := 0;
  FDeleteStableChecks := 0;
  FDeleteSelectionPath := '';
  if AList = LMDShellList1 then Folder := LMDShellFolder1
  else Folder := LMDShellFolder2;
  if Assigned(Folder.ActiveFolder) then FDeleteSelectionPath := Folder.ActiveFolder.PathName;
end;

procedure TFreePDF64_Form.FinishDeleteSelection(AList: TLMDShellList);
var WasSwitch: Boolean;
begin
  // Fokus unmittelbar nach dem Windows-Loeschvorgang zurueckgeben.
  // Nicht erst auf asynchrone Shell-Benachrichtigungen warten.
  if (Screen.ActiveForm = Self) and AList.CanFocus and not AList.Focused then
  begin
    WasSwitch := FPaneTabFocusSwitch;
    FPaneTabFocusSwitch := True;
    try
      AList.SetFocus;
    finally
      FPaneTabFocusSwitch := WasSwitch;
    end;
  end;
  EnsureDeleteCursor;
  if Assigned(FDeleteSelectionTimer) then FDeleteSelectionTimer.Enabled := True;
end;

procedure TFreePDF64_Form.EnsureDeleteCursor;
var Index: Integer; L: TLMDShellList; State: TLVItem; Current: string;
  function FindName(const Name: string): Integer;
  var I: Integer;
  begin
    Result := -1;
    if Name = '' then Exit;
    if (FSelectAfterDeleteIndex >= 0) and (FSelectAfterDeleteIndex < L.Items.Count) and
       (L.Items[FSelectAfterDeleteIndex].Caption = Name) then Exit(FSelectAfterDeleteIndex);
    for I := 0 to L.Items.Count - 1 do
      if L.Items[I].Caption = Name then Exit(I);
  end;
begin
  L := FDeleteSelectionList;
  if not FDeleteRestorePending or not Assigned(L) or not L.Focused or
     (Screen.ActiveForm <> Self) or L.IsEditing or (L.Items.Count = 0) then Exit;

  // Existiert der urspruengliche Cursor-Eintrag noch, bleibt er aktiv,
  // auch wenn davor mehrere rot markierte Eintraege verschwunden sind.
  Index := ListView_GetNextItem(L.Handle, -1, LVNI_FOCUSED);
  if (Index >= 0) and (Index < L.Items.Count) then
    Current := L.Items[Index].Caption
  else Current := '';
  if (FDeleteCursorName <> '') and (Current = FDeleteCursorName) and
     ((ListView_GetItemState(L.Handle, Index, LVIS_SELECTED) and LVIS_SELECTED) <> 0) then Exit;

  Index := FindName(FDeleteCursorName);
  if Index < 0 then Index := FindName(FDeleteNextName);
  if Index < 0 then Index := FindName(FDeletePreviousName);
  if Index < 0 then Index := EnsureRange(FSelectAfterDeleteIndex, 0, L.Items.Count - 1);
  Inc(FRefreshDepth);
  try
    State := Default(TLVItem);
    State.stateMask := LVIS_SELECTED;
    SendMessage(L.Handle, LVM_SETITEMSTATE, WPARAM(-1), LPARAM(@State));
    State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
    State.state := State.stateMask;
    SendMessage(L.Handle, LVM_SETITEMSTATE, WPARAM(Index), LPARAM(@State));
    SendMessage(L.Handle, LVM_ENSUREVISIBLE, WPARAM(Index), 0);
  finally
    Dec(FRefreshDepth);
  end;
  L.Invalidate;
end;

procedure TFreePDF64_Form.DeleteSelectionTimerTick(Sender: TObject);
var
  Side: Integer;
  Folder: TLMDShellFolder;
begin
  if not Assigned(FDeleteSelectionTimer) then Exit;
  Inc(FDeleteSelectionChecks);
  if not Assigned(FDeleteSelectionList) or (csDestroying in ComponentState) then
  begin
    FDeleteSelectionTimer.Enabled := False;
    Exit;
  end;
  if FDeleteSelectionList = LMDShellList1 then
  begin Folder := LMDShellFolder1; Side := 1; end
  else begin Folder := LMDShellFolder2; Side := 2; end;

  // Ein spaetes Shell-Update darf weder einen anderen Tab noch ein
  // inzwischen aktiviertes Dateifenster beeinflussen.
  if Assigned(FZipViews[Side]) or not Assigned(Folder.ActiveFolder) or
     not SameText(FDeleteSelectionPath, Folder.ActiveFolder.PathName) then
  begin
    FDeleteSelectionTimer.Enabled := False;
    Exit;
  end;
  // Mehrere Shell-Meldungen koennen die Liste stufenweise aktualisieren.
  // Erst bei kompletter Aktualisierung bzw. nach dem Zeitlimit aufhoeren.
  if FDeleteSelectionList.Items.Count <> FDeleteLastCount then
  begin
    FDeleteLastCount := FDeleteSelectionList.Items.Count;
    FDeleteStableChecks := 0;
    EnsureDeleteCursor;
  end
  else Inc(FDeleteStableChecks);
  if ((FDeleteLastCount > FDeleteExpectedCount) or (FDeleteStableChecks < 2)) and
     (FDeleteSelectionChecks < 60) then Exit;

  FDeleteSelectionTimer.Enabled := False;
  EnsureDeleteCursor;
  PruneMissingMarkedItems(FDeleteSelectionList);
end;

procedure TFreePDF64_Form.WMStartInTray(var Msg: TMessage);
begin
  // Eine bereits angeforderte Wiederherstellung nicht nachträglich verstecken.
  if FInitialTrayRestore and not FRestoringMainWindow then Hide;
end;

// Dauerhafter Speicherort für den zuletzt erstellten PDF-Prüfbericht.
function PdfLastReportFileName: string;
begin
  Result := ExtractFilePath(Application.ExeName) + 'Letzter_PDF_Pruefbericht.txt';
end;

// Schnelles Anhängen an das Memo.
// AppendMemoText(... kopiert bei jedem Aufruf
// den kompletten bisherigen Inhalt und wird bei großen Logs zunehmend langsam.
procedure AppendMemoText(const S: string);
var
  P: Integer;
begin
  if S = '' then
    Exit;

  P := FreePDF64_Form.Memo1.GetTextLen;
  FreePDF64_Form.Memo1.SelStart := P;
  FreePDF64_Form.Memo1.SelLength := 0;
  FreePDF64_Form.Memo1.SelText := S;
  FreePDF64_Form.Memo1.SelStart := P + Length(S);
end;


type
  TPdfToolResult = record
    Started: Boolean;
    ExitCode: Cardinal;
    OutputText: string;
    ErrorText: string;
  end;

// Quotiert genau ein Argument für die Windows-CreateProcess-Kommandozeile.
function PdfQuoteArg(const Value: string): string;
var
  I, SlashCount: Integer;
  C: Char;
begin
  Result := '"';
  SlashCount := 0;
  for I := 1 to Length(Value) do
  begin
    C := Value[I];
    if C = '\' then
      Inc(SlashCount)
    else
    begin
      if C = '"' then
        Result := Result + StringOfChar('\', SlashCount * 2 + 1) + '"'
      else
        Result := Result + StringOfChar('\', SlashCount) + C;
      SlashCount := 0;
    end;
  end;
  Result := Result + StringOfChar('\', SlashCount * 2) + '"';
end;

// Startet ein Hilfsprogramm, protokolliert stdout/stderr und wartet maximal 60 s.
// Args muss bereits korrekt quotierte Kommandozeilenargumente enthalten.
function RunPdfTool(const ExePath, Args: string;
  out ToolResult: TPdfToolResult): Boolean;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  SA: TSecurityAttributes;
  LogHandle, NullHandle: THandle;
  TempPathBuf: array[0..MAX_PATH] of Char;
  TempFileBuf: array[0..MAX_PATH] of Char;
  CmdLine, LogPath: string;
  WaitRes: DWORD;
  Err: DWORD;
  SL: TStringList;
begin
  Result := False;
  ToolResult.Started := False;
  ToolResult.ExitCode := Cardinal(-1);
  ToolResult.OutputText := '';
  ToolResult.ErrorText := '';

  if not FileExists(ExePath) then
  begin
    ToolResult.ErrorText := 'Programm nicht gefunden: ' + ExePath;
    Exit;
  end;

  if GetTempPath(Length(TempPathBuf), PChar(@TempPathBuf[0])) = 0 then
  begin
    ToolResult.ErrorText := 'Temporäres Verzeichnis konnte nicht ermittelt werden.';
    Exit;
  end;

  if GetTempFileName(PChar(@TempPathBuf[0]), 'FP6', 0, PChar(@TempFileBuf[0])) = 0 then
  begin
    ToolResult.ErrorText := 'Temporäre Protokolldatei konnte nicht erstellt werden.';
    Exit;
  end;

  LogPath := string(PChar(@TempFileBuf[0]));
  LogHandle := INVALID_HANDLE_VALUE;
  NullHandle := INVALID_HANDLE_VALUE;
  try
    FillChar(SA, SizeOf(SA), 0);
    SA.nLength := SizeOf(SA);
    SA.bInheritHandle := True;

    LogHandle := CreateFile(PChar(LogPath), GENERIC_WRITE,
      FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, CREATE_ALWAYS,
      FILE_ATTRIBUTE_TEMPORARY, 0);
    if LogHandle = INVALID_HANDLE_VALUE then
    begin
      ToolResult.ErrorText := 'Protokolldatei konnte nicht geöffnet werden.';
      Exit;
    end;

    NullHandle := CreateFile('NUL', GENERIC_READ,
      FILE_SHARE_READ or FILE_SHARE_WRITE, @SA, OPEN_EXISTING,
      FILE_ATTRIBUTE_NORMAL, 0);
    if NullHandle = INVALID_HANDLE_VALUE then
    begin
      ToolResult.ErrorText := 'NUL-Eingabe konnte nicht geöffnet werden.';
      Exit;
    end;

    FillChar(SI, SizeOf(SI), 0);
    FillChar(PI, SizeOf(PI), 0);
    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESTDHANDLES;
    SI.hStdInput := NullHandle;
    SI.hStdOutput := LogHandle;
    SI.hStdError := LogHandle;

    CmdLine := PdfQuoteArg(ExePath);
    if Args <> '' then
      CmdLine := CmdLine + ' ' + Args;
    UniqueString(CmdLine);

    if not CreateProcess(PChar(ExePath), PChar(CmdLine), nil, nil, True,
      CREATE_NO_WINDOW, nil, PChar(ExtractFilePath(ExePath)), SI, PI) then
    begin
      Err := GetLastError;
      ToolResult.ErrorText := 'Programmstart fehlgeschlagen: ' +
        SysErrorMessage(Err);
      Exit;
    end;

    ToolResult.Started := True;
    try
      WaitRes := WaitForSingleObject(PI.hProcess, 60000);
      if WaitRes = WAIT_TIMEOUT then
      begin
        TerminateProcess(PI.hProcess, 124);
        WaitForSingleObject(PI.hProcess, 5000);
        ToolResult.ErrorText := 'Zeitüberschreitung (60 Sekunden).';
        ToolResult.ExitCode := 124;
      end
      else if WaitRes = WAIT_OBJECT_0 then
      begin
        if not GetExitCodeProcess(PI.hProcess, ToolResult.ExitCode) then
        begin
          Err := GetLastError;
          ToolResult.ErrorText := 'Exitcode nicht lesbar: ' +
            SysErrorMessage(Err);
        end;
      end
      else
      begin
        ToolResult.ErrorText := 'Fehler beim Warten auf das Hilfsprogramm.';
      end;
    finally
      CloseHandle(PI.hThread);
      CloseHandle(PI.hProcess);
    end;
  finally
    if NullHandle <> INVALID_HANDLE_VALUE then CloseHandle(NullHandle);
    if LogHandle <> INVALID_HANDLE_VALUE then CloseHandle(LogHandle);

    if FileExists(LogPath) then
    begin
      SL := TStringList.Create;
      try
        try
          // ExifTool und andere Werkzeuge können je nach Version/Umgebung
          // UTF-8 oder die Windows-Systemcodierung ausgeben. UTF-8 zuerst
          // versuchen und bei einem Lese-/Codierungsfehler auf ANSI wechseln.
          try
            SL.LoadFromFile(LogPath, TEncoding.UTF8);
          except
            SL.Clear;
            SL.LoadFromFile(LogPath, TEncoding.Default);
          end;
          ToolResult.OutputText := SL.Text;
        except
          ToolResult.OutputText := '';
          if ToolResult.ErrorText <> '' then
            ToolResult.ErrorText := ToolResult.ErrorText + sLineBreak;
          ToolResult.ErrorText := ToolResult.ErrorText +
            'Protokolldatei konnte nicht gelesen werden: ' + LogPath;
        end;
      finally
        SL.Free;
      end;
      DeleteFile(LogPath);
    end;
  end;

  Result := ToolResult.Started and (ToolResult.ErrorText = '');
end;

// Anzeige der Arbeitsspeicherbelegung von FreePDF64
function TFreePDF64_Form.FreePDF64Speicher: UInt64;
type
  TProcessMemoryCountersEx2 = record
    cb: DWORD;
    PageFaultCount: DWORD;
    PeakWorkingSetSize: NativeUInt;
    WorkingSetSize: NativeUInt;
    QuotaPeakPagedPoolUsage: NativeUInt;
    QuotaPagedPoolUsage: NativeUInt;
    QuotaPeakNonPagedPoolUsage: NativeUInt;
    QuotaNonPagedPoolUsage: NativeUInt;
    PagefileUsage: NativeUInt;
    PeakPagefileUsage: NativeUInt;
    PrivateUsage: NativeUInt;
    PrivateWorkingSetSize: NativeUInt;
    SharedCommitUsage: NativeUInt;
  end;

var
  Snapshot: THandle;
  ProcEntry: TProcessEntry32;
  ProcessHandle: THandle;
  PMC: TProcessMemoryCountersEx2;
begin
  Result := 0;

  Snapshot := CreateToolhelp32Snapshot(
    TH32CS_SNAPPROCESS, 0);

  if Snapshot = INVALID_HANDLE_VALUE then
    Exit;

  try
    ProcEntry.dwSize := SizeOf(ProcEntry);

    if Process32First(Snapshot, ProcEntry) then
    repeat
      if SameText(
        ExtractFileName(ProcEntry.szExeFile),
        'FreePDF64.exe') then
      begin
        ProcessHandle := OpenProcess(
          PROCESS_QUERY_INFORMATION or PROCESS_VM_READ,
          False,
          ProcEntry.th32ProcessID);

        if ProcessHandle <> 0 then
        try
          FillChar(PMC, SizeOf(PMC), 0);
          PMC.cb := SizeOf(PMC);

          if GetProcessMemoryInfo(
            ProcessHandle,
            @PMC,
            PMC.cb) then
            Inc(Result, PMC.PrivateWorkingSetSize);
        finally
          CloseHandle(ProcessHandle);
        end;
      end;
    until not Process32Next(Snapshot, ProcEntry);
  finally
    CloseHandle(Snapshot);
  end;
end;

// Klick auf Splitter2 registrieren
procedure Register;
begin
  RegisterComponents('Samples', [TClickSplitter]);
end;

procedure TFreePDF64_Form.ActiveControlChanged(Sender: TObject);
begin
  wcPrevious := wcActive;
  wcActive := FreePDF64_Form.ActiveControl;
  if FormLoaded then UpdateZipNormalCommands;
end;

// Doppelklick auf Splitter2
procedure TFreePDF64_Form.SplDblClick(Sender: TObject);

  procedure HideImage(img: TImage; showList: TLMDShellList);
  begin
    img.Visible := False;
    img.Picture := nil;
    showList.Visible := True;
  end;

begin
  // JPEG-Fenster schließen
  if Image1.Visible then
    HideImage(Image1, LMDShellList2)
  else if Image2.Visible then
    HideImage(Image2, LMDShellList1);

  // Splitter soll sich in der Mitte befinden
  PanelR.Width := (PanelL.Width + PanelR.Width) div 2;

  FitShellListColumns(LMDShellList1);
  FitShellListColumns(LMDShellList2);

  Sleep(100);
//  RefreshBt.Click;
end;

// Doppelklick auf Splitter3
procedure TFreePDF64_Form.SplDblClick3(Sender: TObject);
begin
  if not FileExists(IncludeTrailingBackslash
    (ExtractFilePath(Application.ExeName)) + 'FreePDF64.ini') then
    Exit;

  PDFPanel.Height := PDFPanelH;

  Sleep(100);
  RefreshBt.Click
end;

procedure TFreePDF64_Form.Status1Click(Sender: TObject);
begin
  // Form soll mittig angezeigt werden.
  if not Assigned(Status_Form) then
    Application.CreateForm(TStatus_Form, Status_Form);
  Status_Form.Position := poMainFormCenter;
  Status_Form.ShowModal;
end;

procedure QL;
var
  s: String;
begin
  s := 'Quelle - ' + FreePDF64_Notify.MonitoringFolder.Text + '*.*';
  if (FreePDF64_Form.Quelllabel.Caption = s) and
    (FreePDF64_Form.MonitorBtn.ImageIndex = 54) then
    FreePDF64_Form.Quelllabel.Font.Color := clRed
  else
    FreePDF64_Form.Quelllabel.Font.Color := clWindowText
end;

procedure ZL;
var
  s: String;
begin
  s := 'Ziel - ' + FreePDF64_Notify.MonitoringFolder.Text + '*.*';
  if (FreePDF64_Form.Ziellabel.Caption = s) and
    (FreePDF64_Form.MonitorBtn.ImageIndex = 54) then
    FreePDF64_Form.Ziellabel.Font.Color := clRed
  else
    FreePDF64_Form.Ziellabel.Font.Color := clWindowText
end;

procedure TFreePDF64_Form.StatusBitBtnClick(Sender: TObject);
begin
  FavClose;

  // Was war die letzte aktive Komponente?
  if Assigned(wcPrevious) then
  begin
    if (wcPrevious = LMDShellList1) and LMDShellList1.CanFocus then
      LMDShellList1.SetFocus
    else if (wcPrevious = LMDShellList2) and LMDShellList2.CanFocus then
      LMDShellList2.SetFocus;
  end;

  // Form soll mittig angezeigt werden.
  if not Assigned(Status_Form) then
    Application.CreateForm(TStatus_Form, Status_Form);
  Status_Form.Position := poMainFormCenter;
  Status_Form.ShowModal;
end;

procedure TFreePDF64_Form.Statusinformationen1Click(Sender: TObject);
begin
  // Form soll mittig angezeigt werden.
  if not Assigned(Status_Form) then
    Application.CreateForm(TStatus_Form, Status_Form);
  Status_Form.Position := poScreenCenter;
  Status_Form.ShowModal;
end;

function UniInputQuery(const ACaption, APrompt: string;
                       var Value: string;
                       const AHint: string = '';
                       const MultiLine: Boolean = False;
                       const Password: Boolean = False;
                       ACenterControl: TWinControl = nil;
                       ASelectionLength: Integer = -1;
                       AWidthDU: Integer = 193;
                       ACompactVertical: Boolean = False): Boolean;
const
  SOK     = 'OK';
  SCancel = 'Abbrechen';

  function DUx(Form: TForm; v: Integer): Integer;
  begin
    Result := MulDiv(v, Form.Canvas.TextWidth('0'), 4);
  end;

  function DUy(Form: TForm; v: Integer): Integer;
  begin
    Result := MulDiv(v, Form.Canvas.TextHeight('0'), 8);
  end;

  procedure CenterOnMain(Form: TForm);
  var
    X, Y: Integer;
    P: TPoint;
    R: TRect;
  begin
    if Assigned(ACenterControl) then
    begin
      P := ACenterControl.ClientToScreen(Point(0, 0));
      X := P.X + (ACenterControl.ClientWidth - Form.Width) div 2;
      Y := P.Y + (ACenterControl.ClientHeight - Form.Height) div 2;
      R := Screen.MonitorFromPoint(P).WorkareaRect;
      if X + Form.Width > R.Right then X := R.Right - Form.Width;
      if Y + Form.Height > R.Bottom then Y := R.Bottom - Form.Height;
      if X < R.Left then X := R.Left;
      if Y < R.Top then Y := R.Top;
      Form.Position := poDesigned;
    end
    else
    begin
      X := Application.MainForm.Left +
           (Application.MainForm.Width - Form.Width) div 2;
      Y := Application.MainForm.Top +
           (Application.MainForm.Height - Form.Height) div 2;
      if X < 0 then X := 0;
      if X + Form.Width > Screen.Width then X := Screen.Width - Form.Width;
      if Y < 0 then Y := 0;
      if Y + Form.Height > Screen.Height then Y := Screen.Height - Form.Height;
    end;
    Form.SetBounds(X, Y, Form.Width, Form.Height);
  end;

var
  Form: TForm;
  Prompt: TLabel;
  Edit: TWinControl;
  BtnTop, BtnW, BtnH: Integer;
begin
  Result := False;

  Form := TForm.Create(Application);
  try
    Form.BorderStyle := bsDialog;
    Form.Caption := ACaption;
    Form.Canvas.Font := Form.Font;

    // Basisgröße
    Form.ClientWidth  := DUx(Form, AWidthDU);
    Form.ClientHeight := DUy(Form, If MultiLine then 110 else 70);

    CenterOnMain(Form);

    // Prompt
    Prompt := TLabel.Create(Form);
    Prompt.Parent := Form;
    Prompt.AutoSize := True;
    Prompt.Left := DUx(Form, 8);
    Prompt.Top := DUy(Form, 8);
    Prompt.Caption := APrompt;
    if AHint <> '' then
    begin
      Prompt.ShowHint := True;
      Prompt.Hint := AHint;
      Prompt.Cursor := crHandPoint;
    end;

    // Edit / Memo
    if MultiLine then
    begin
      var Memo := TMemo.Create(Form);
      Edit := Memo;
      Memo.ScrollBars := ssVertical;
      Memo.WordWrap := True;
      Memo.Lines.Text := Value;
    end
    else
    begin
      var E := TEdit.Create(Form);
      Edit := E;
      E.Text := Value;
      E.MaxLength := 255;
      if Password then
        E.PasswordChar := '*';
    end;

    Edit.Parent := Form;
    Edit.Left := Prompt.Left;
    Edit.Top := DUy(Form, If MultiLine then 28 else 22);

    Edit.Width := Form.ClientWidth - 2 * Prompt.Left;
    if MultiLine then
      Edit.Height := DUy(Form, 60);

    // Button
    BtnTop := DUy(Form, If MultiLine then 95 else 48);
    if ACompactVertical and not MultiLine then
    begin
      BtnTop := Edit.Top + Edit.Height + DUy(Form, 8);
      Form.ClientHeight := BtnTop + DUy(Form, 22);
      CenterOnMain(Form);
    end;

    BtnW   := DUx(Form, 50);
    BtnH   := DUy(Form, 14);

    with TButton.Create(Form) do
    begin
      Parent := Form;
      Caption := SOK;
      ModalResult := mrOk;
      Default := True;
      SetBounds(DUx(Form, 38) + (Form.ClientWidth - DUx(Form, 193)) div 2, BtnTop, BtnW, BtnH);
    end;

    with TButton.Create(Form) do
    begin
      Parent := Form;
      Caption := SCancel;
      ModalResult := mrCancel;
      Cancel := True;
      SetBounds(DUx(Form, 102) + (Form.ClientWidth - DUx(Form, 193)) div 2, BtnTop, BtnW, BtnH);
    end;

    // Ergebnis
    Form.ActiveControl := Edit;
    if not MultiLine then
    begin
      if ASelectionLength >= 0 then
      begin
        TEdit(Edit).AutoSelect := False;
        TEdit(Edit).SelStart := 0;
        TEdit(Edit).SelLength := ASelectionLength;
      end
      else
        TEdit(Edit).SelectAll;
    end;
    if Form.ShowModal = mrOk then
    begin
      if MultiLine then
        Value := TMemo(Edit).Lines.Text
      else
        Value := TEdit(Edit).Text;

      Result := True;
    end;
  finally
    Form.Free;
  end;
end;

// Größe der Datei angeben
function MyFileSize(const FileName: string): Int64;
var
  Data: WIN32_FILE_ATTRIBUTE_DATA;
begin
  Result := 0;
  // GetFileAttributesEx ist für eine einzelne Datei schneller als FindFirst,
  // da keine Suchstruktur aufgebaut werden muss.
  if GetFileAttributesEx(PChar(FileName), GetFileExInfoStandard, @Data) then
    Result := (Int64(Data.nFileSizeHigh) shl 32) or Data.nFileSizeLow;
end; { MyFileSize }

// Prozentualen Anteil der ersten Datei an der zweiten Datei ermitteln.
// Wird für die Anzeige der PDF-Komprimierung verwendet.
function FileSizePercent(const NumeratorFile, DenominatorFile: string): Integer;
var
  Numerator, Denominator: Int64;
  Value: Double;
begin
  Numerator := MyFileSize(NumeratorFile);
  Denominator := MyFileSize(DenominatorFile);

  if Denominator <= 0 then
    Exit(0);

  Value := (Numerator / Denominator) * 100.0;
  if Value <= 0 then
    Exit(0);
  if Value >= MaxInt then
    Exit(MaxInt);

  Result := Round(Value);
end;

// MessageDlg zentriert
function MessageDlgCenter(const Msg: string; DlgType: TMsgDlgType;
  Buttons: TMsgDlgButtons): Integer;
var
  R: TRect;
begin
  if not Assigned(Screen.ActiveForm) then
  begin
    Result := MessageDlg(Msg, DlgType, Buttons, 0);
  end
  else
  begin
    with CreateMessageDialog(Msg, DlgType, Buttons) do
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

// Nativer Windows-Dialog für den administrativen Ordnerzugriff.
function ConfirmAdminFolderAccess(const Path: string; OwnerWnd: HWND): Boolean;
var
  Dialog: TTaskDialog;
  AdminButton: TTaskDialogButtonItem;
begin
  Dialog := TTaskDialog.Create(nil);
  try
    Dialog.Caption := 'FreePDF64 - Zugriff verweigert';
    Dialog.Title := 'Für diesen Ordner fehlen Zugriffsrechte.';
    Dialog.Text := Path + sLineBreak + sLineBreak +
      'FreePDF64 kann mit Administratorrechten neu gestartet werden.';
    Dialog.MainIcon := tdiWarning;
    Dialog.CommonButtons := [tcbCancel];
    Dialog.DefaultButton := tcbCancel;
    Dialog.Flags := [tfAllowDialogCancellation, tfPositionRelativeToWindow];
    AdminButton := TTaskDialogButtonItem(Dialog.Buttons.Add);
    AdminButton.Caption := 'Als Administrator';
    AdminButton.ModalResult := mrYes;
    AdminButton.ElevationRequired := True;
    Result := Dialog.Execute(OwnerWnd) and (Dialog.ModalResult = mrYes);
  finally
    Dialog.Free;
  end;
end;

// Way to convert size in bytes to KB, MB, GB
function FormatByteString(Bytes: UInt64;
  Format: TByteStringFormat = bsfDefault): string;
begin
  if Format = bsfDefault then
    if      Bytes < OneKB then Format := bsfBytes
    else if Bytes < OneMB then Format := bsfKB
    else if Bytes < OneGB then Format := bsfMB
    else if Bytes < OneTB then Format := bsfGB
    else                     Format := bsfTB;

  case Format of
    bsfBytes: Result := System.SysUtils.Format('%d Bytes', [Bytes]);
    bsfKB:    Result := System.SysUtils.Format('%.2n KB', [Bytes / OneKB]);
    bsfMB:    Result := System.SysUtils.Format('%.2n MB', [Bytes / OneMB]);
    bsfGB:    Result := System.SysUtils.Format('%.2n GB', [Bytes / OneGB]);
    bsfTB:    Result := System.SysUtils.Format('%.2n TB', [Bytes / OneTB]);
  end;
end;

// Create Process and Wait for Exit
function RunProcess(FileName: string; ShowCmd: DWORD; wait: Boolean;
  ProcID: PDWORD): Longword;
var
  StartupInfo: TStartupInfo;
  ProcessInfo: TProcessInformation;
begin
  Result := WAIT_FAILED;
  FillChar(StartupInfo, SizeOf(StartupInfo), 0);
  FillChar(ProcessInfo, SizeOf(ProcessInfo), 0);

  if Trim(FileName) = '' then
    Exit;

  StartupInfo.cb := SizeOf(StartupInfo);
  StartupInfo.dwFlags := STARTF_USESHOWWINDOW or STARTF_FORCEONFEEDBACK;
  StartupInfo.wShowWindow := ShowCmd;
  if not CreateProcess(nil, PChar(FileName), nil, nil, False,
    CREATE_NEW_CONSOLE or NORMAL_PRIORITY_CLASS, nil, nil, StartupInfo,
    ProcessInfo) then
    Exit
  else
  begin
    if not wait then
    begin
      if ProcID <> NIL then
        ProcID^ := ProcessInfo.dwProcessId;
      // Handles werden auch bei asynchronem Start sofort geschlossen.
      // Der Prozess selbst läuft unabhängig davon weiter.
      CloseHandle(ProcessInfo.hProcess);
      CloseHandle(ProcessInfo.hThread);
      ProcessInfo.hProcess := 0;
      ProcessInfo.hThread := 0;
      Result := WAIT_FAILED;
      Exit;
    end;
    WaitForSingleObject(ProcessInfo.hProcess, INFINITE);
    GetExitCodeProcess(ProcessInfo.hProcess, Result);
  end;
  if ProcessInfo.hProcess <> 0 then
    CloseHandle(ProcessInfo.hProcess);
  if ProcessInfo.hThread <> 0 then
    CloseHandle(ProcessInfo.hThread);
end;

procedure TFreePDF64_Form.WZSTTBClick(Sender: TObject);
var
  I: Integer;
  F: TextFile;
  WZST, WZST2, Zeile, QpdfPath, OutputFile, TempFile: String;
  ProcID, Code: Cardinal;
  G: TGUID;
  Created: Boolean;
begin
  FavClose;

  // Gibt das Steuerelement an, das momentan den Eingabefokus hat
  if Screen.ActiveControl = LMDShellList2 then
  begin
    MessageDlgCenter
      ('PDF Wasserzeichen/Stempel einfügen: Bitte PDF-Datei(en) aus dem Quellverzeichnis auswählen!',
      mtInformation, [mbOk]);
    Exit;
  end;

  if not LMDShellList1.Focused or (LMDShellList1.SelCount = 0) then Exit;

  Wasserzeichen_Form.Caption := 'Wasserzeichen/Stempel: ' +
    IntToStr(LMDShellList1.SelCount) + ' Datei(en) markiert';

  QpdfPath := Einstellungen_Form.Edit4.Text;
  if not FileExists(QpdfPath) then
  begin
    MessageDlgCenter('qpdf.exe wurde nicht gefunden. Bitte den Pfad in den Einstellungen prüfen.',
      mtError, [mbOK]);
    Exit;
  end;

  if LMDShellList1.Focused and (LMDShellList1.SelCount > 0) then
  begin
    // Form soll mittig angezeigt werden.
    Wasserzeichen_Form.Position := poMainFormCenter;
    if Wasserzeichen_Form.ShowModal <> mrOk then Exit;
    ABBRUCH := False;

    if Wasserzeichen_Form.bgWatermark.Checked then
    begin
      WZST := '--underlay';
      WZST2 := 'WZ_'
    end
    else
    begin
      WZST := '--overlay';
      WZST2 := 'ST_';
    end;
  end;

  // Wenn Abbrechen geklickt wurde...
  if (ABBRUCH = True) or (Wasserzeichen_Form.Edit1.Text = '') then
    Exit
  else
  begin
    if LMDShellList1.Focused and Assigned(LMDShellList1.Selected) then
    begin
      // Verzeichnis erstellen der gewünschten Endung (\PDF)
      if System.SysUtils.ForceDirectories
        (IncludeTrailingBackslash(Wasserzeichen_Form.Edit2.Text)) then
        // Wenn mehrere Dateien markiert sind...
        for I := 0 to LMDShellList1.SelCount - 1 do
        begin
          Memo1.Lines.Clear;
          // AP3: Welche PDF-Datei(en) soll ein Wasserzeichen erhalten?
          AP3 := LMDShellList1.SelectedItems[I].PathName;

          if Uppercase(ExtractFileExt(AP3)) <> ('.PDF') then
          begin
            MessageDlgCenter
              ('PDF Wasserzeichen/Stempel einfügen: Bitte PDF-Datei(en) aus dem Quellverzeichnis auswählen!',
              mtInformation, [mbOk]);
            Exit;
          end;

          OutputFile := IncludeTrailingBackslash(Wasserzeichen_Form.Edit2.Text) +
            WZST2 + ExtractFileName(AP3);
          if SameText(ExpandFileName(OutputFile), ExpandFileName(AP3)) or
             SameText(ExpandFileName(OutputFile), ExpandFileName(Wasserzeichen_Form.Edit1.Text)) then
          begin
            MessageDlgCenter('Die Zieldatei darf keine der beiden Quelldateien überschreiben.',
              mtError, [mbOK]);
            Continue;
          end;
          if CreateGUID(G) <> 0 then
            raise Exception.Create('Temporärer Dateiname konnte nicht erstellt werden.');
          TempFile := IncludeTrailingPathDelimiter(ExtractFilePath(ExpandFileName(OutputFile))) +
            '~fp64-' + GUIDToString(G) + '.tmp';
          // Die erste Seite der Vorlage wie bisher auf alle Dokumentseiten anwenden.
          // qpdf erhält die PDF-Seiten als Vektor-/Textinhalte.
          Zeile := PdfQuoteArg(QpdfPath) + ' ' + PdfQuoteArg(AP3) + ' ' + WZST +
            ' ' + PdfQuoteArg(Wasserzeichen_Form.Edit1.Text) +
            ' --from= --repeat=1 -- ' + PdfQuoteArg(TempFile);
          Created := False;
          Code := Cardinal(-1);
          try
            ProcID := 0;
            Code := RunProcess(Zeile, SW_HIDE, True, @ProcID);
            if ((Code = 0) or (Code = 3)) and FileExists(TempFile) and
              (MyFileSize(TempFile) > 0) then
              Created := MoveFileEx(PChar(TempFile), PChar(OutputFile),
                MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH);
          finally
            if FileExists(TempFile) then DeleteFile(TempFile);
          end;
          if not Created then
            MessageDlgCenter('Wasserzeichen/Stempel konnte nicht erstellt werden: ' +
              ExtractFileName(AP3) + sLineBreak +
              'Bitte PDF-Dateien, Kennwortschutz und Zielverzeichnis prüfen. (qpdf: ' +
              UIntToStr(Code) + ')', mtError, [mbOK])
          else
          begin
            AppendMemoText(PdfQuoteArg(QpdfPath) + ' ' + PdfQuoteArg(AP3) +
              ' ' + WZST + ' ' + PdfQuoteArg(Wasserzeichen_Form.Edit1.Text) +
              ' --from= --repeat=1 -- ' + PdfQuoteArg(OutputFile));
            if Code = 3 then
              AppendMemoText(sLineBreak + 'Hinweis: qpdf meldet Warnungen. Bitte die Ausgabe prüfen.');
            // Bis hierhin...

            // FreePDF64Log.txt
            if Logdatei.Checked then
            begin
              // Logdatei (FreePDF64Log.txt) öffnen/beschreiben etc.
              AssignFile(F, PChar(ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt'));
              try
                Append(F);
              except
                Rewrite(F)
              end;
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                ' =======> WZ/STEMPEL'));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                ' -              Befehle: ' + Zeile));
              if Code = 3 then
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' - Hinweis: qpdf meldet Warnungen. Bitte die Ausgabe prüfen.'));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                ' -           Quelldatei: ' + AP3));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                ' -           Dateigröße: ' +
                FormatByteString(MyFileSize(AP3))));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                ' -          WZ/ST-Datei: ' + Wasserzeichen_Form.Edit1.Text));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                ' -            Zieldatei: ' + IncludeTrailingBackslash
                (Wasserzeichen_Form.Edit2.Text) + WZST2 +
                ExtractFileName(AP3)));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                ' -           Dateigröße: ' +
                FormatByteString(MyFileSize(IncludeTrailingBackslash
                (Wasserzeichen_Form.Edit2.Text) + WZST2 +
                ExtractFileName(AP3)))));
              Closefile(F);

            end;
            // Ende von FreePDF64Log.txt

            // Anzeige unabhängig davon, ob die Protokollierung aktiviert ist.
            if Einstellungen_Form.AnzeigenCB.Checked and FileExists(OutputFile) then
              OpenCreatedPDFInViewer(OutputFile);
            ProgressBar1.Position := 100;
          end;
          if Einstellungen_Form.SystemklangCB.Checked then
            PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\confirmation.wav');
        end;
    end;
    // LMDShellList1.ClearSelection;
  end;
  ProgressBar1.Position := 0;

  LMDShellList1.SetFocus;
end;

// Ausgabe Consolelog -> Memofenster
procedure GetDosOutput(Output: TMemo; CommandLine: String; Work: String);
var
  SA: TSecurityAttributes;
  SI: TStartupInfo;
  PI: TProcessInformation;
  StdOutPipeRead, StdOutPipeWrite: THandle;
  WasOK: Boolean;
  Buffer: array [0 .. 255] of AnsiChar;
  BytesRead: Cardinal;
  WorkDir: string;
  ProcessCreated: Boolean;
begin
  // Memo-Inhalt-Schriftfarbe auf Weiss setzen
  FreePDF64_Form.Memo1.Font.Color := clWhite;

  StdOutPipeRead := 0;
  StdOutPipeWrite := 0;
  FillChar(SI, SizeOf(SI), 0);
  FillChar(PI, SizeOf(PI), 0);

  FillChar(SA, SizeOf(SA), 0);
  SA.nLength := SizeOf(SA);
  SA.bInheritHandle := True;
  SA.lpSecurityDescriptor := nil;

  ProcessCreated := False;
  if not CreatePipe(StdOutPipeRead, StdOutPipeWrite, @SA, 0) then
  begin
    FreePDF64_Form.Memo1.Font.Color := clBlack;
    Exit;
  end;

  try
    // Das Leseende darf nicht an den gestarteten Prozess vererbt werden.
    // Dadurch kann ReadFile zuverlässig EOF erkennen, sobald der Prozess
    // sein Ausgaberohr geschlossen hat.
    SetHandleInformation(StdOutPipeRead, HANDLE_FLAG_INHERIT, 0);

    SI.cb := SizeOf(SI);
    SI.dwFlags := STARTF_USESHOWWINDOW or STARTF_USESTDHANDLES;
    SI.wShowWindow := SW_HIDE;
    SI.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
    SI.hStdOutput := StdOutPipeWrite;
    SI.hStdError := StdOutPipeWrite;

    WorkDir := Work;
    ProcessCreated := CreateProcess(nil, PChar('cmd.exe /C ' + CommandLine),
      nil, nil, True, 0, nil, PChar(WorkDir), SI, PI);

    // Das Schreibende wird im Elternprozess nicht mehr benötigt.
    CloseHandle(StdOutPipeWrite);
    StdOutPipeWrite := 0;

    if ProcessCreated then
    begin
      try
        repeat
          WasOK := ReadFile(StdOutPipeRead, Buffer, SizeOf(Buffer) - 1,
            BytesRead, nil);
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
        PI.hThread := 0;
        PI.hProcess := 0;
      end;
    end;
  finally
    if StdOutPipeWrite <> 0 then
      CloseHandle(StdOutPipeWrite);
    if StdOutPipeRead <> 0 then
      CloseHandle(StdOutPipeRead);
  end;

  // Memo-Inhalt-Schriftfarbe wieder auf Schwarz setzen
  FreePDF64_Form.Memo1.Font.Color := clBlack;
end;

// Anlage(n) einer PDF-Datei hinzufügen
function TextHoehe(Font: TFont; Text: String): Integer;
var
  B: TBitMap;
begin
  B := TBitMap.Create;
  B.Canvas.Font := Font;
  Result := B.Canvas.TextHeight(Text);
  B.Free;
end;

// Aufruf spezieller Ordner, wie z.B. die Netzwerkumgebung, „Eigene Dateien".
// Nachfolgende Procedure öffnet einen solchen virtuellen Dialog:
// CSIDL_Controls  für "Systemsteuerung",
// CSIDL_Printers  für "Drucker",
// CSIDL_Drives	   für "Arbeitsplatz",
// CSIDL_Network   für "Netzwerkumgebung".
// CSIDL_BITBUCKET für "Papierkorb"
// ....
// Weitere Konstanten stehen in der Unit ShlObj.
procedure ShowSpecialFolder(const AFolder: Integer);
var
  ItemIDList: PItemIDList;
  ShExInfo: ShellExecuteInfo;
begin
  ShGetSpecialFolderLocation(Application.Handle, AFolder, ItemIDList);
  FillChar(ShExInfo, SizeOf(ShExInfo), 0);
  with ShExInfo do
  begin
    cbSize := SizeOf(ShExInfo);
    nShow := SW_Show;
    fMask := see_Mask_IDList;
    lpIDList := ItemIDList;
  end;
  ShellExecuteEx(@ShExInfo);
end;

// Programm in den Autostart...
function CreateAutorunEntry(const AName, AFilename: string;
  const AKind: TAutorunKind): Boolean;
var
  Reg: TRegistry;
begin
  Result := False;
  Reg := TRegistry.Create;
  try
    if AKind = akUserRun then
      Reg.Rootkey := HKEY_CURRENT_USER
    else
      Reg.Rootkey := HKEY_LOCAL_MACHINE;

    case AKind of
      akRun, akUserRun:
        Result := Reg.OpenKey
          ('\Software\Microsoft\Windows\CurrentVersion\Run', True);
    end;
    Reg.WriteString(AName, AFilename);
  finally
    Reg.Free;
  end;
end;

// Schnelles Autosize (Ein- und danach sofort wieder Ausschalten) beider Namen-Spalten
procedure TFreePDF64_Form.AutoFormatClick(Sender: TObject);
begin
  AutoFormat.Checked := Not AutoFormat.Checked;
  if AutoFormat.Checked then
    HinweisAutoFormat := True
  else
    HinweisAutoFormat := False;
end;

procedure TFreePDF64_Form.ResizeEqualClick(Sender: TObject);
begin
  ResizeEqual.Checked := Not ResizeEqual.Checked;
  if ResizeEqual.Checked and FormLoaded then
    PostMessage(Handle, WM_APP + 173, 0, 0);
end;

procedure TFreePDF64_Form.NavigateRootL;
begin
  FavClose;

  LMDShellList1.Perform(WM_SETREDRAW, 0, 0);
  try
    LMDShellFolder1.ChDir(IncludeTrailingBackslash
      (ExtractFileDrive(LMDShellFolder1.ActiveFolder.PathName)));
  finally
    LMDShellList1.Perform(WM_SETREDRAW, 1, 0);
    LMDShellList1.Invalidate;
    LMDShellList1.Update;
  end;

  if LMDShellList1.Selected = NIL then
    LMDShellList1.ItemIndex := 0;
  LMDShellList1.SetFocus;
end;

procedure TFreePDF64_Form.NavigateRootR;
begin
  FavClose;
  LMDShellList2.Perform(WM_SETREDRAW, 0, 0);
  try
    LMDShellFolder2.ChDir(IncludeTrailingBackslash
      (ExtractFileDrive(LMDShellFolder2.ActiveFolder.PathName)));
  finally
    LMDShellList2.Perform(WM_SETREDRAW, 1, 0);
    LMDShellList2.Invalidate;
    LMDShellList2.Update;
  end;

  if LMDShellList2.Selected = NIL then
    LMDShellList2.ItemIndex := 0;
  LMDShellList2.SetFocus;
end;

procedure TFreePDF64_Form.AutostartClick(Sender: TObject);
var
  Reg: TRegistry;
begin
  Autostart.Checked := Not Autostart.Checked;
  if Autostart.Checked then
    // Ab in den Autostart nach HKCU: \Software\Microsoft\Windows\CurrentVersion\Run
    CreateAutorunEntry(Application.Title, ParamStr(0), akUserRun)
  else
  // sonst Registry-Eintrag wieder löschen...
  begin
    Reg := TRegistry.Create;
    try
      Reg.Rootkey := HKEY_CURRENT_USER;
      Reg.OpenKey('\Software\Microsoft\Windows\CurrentVersion\Run\', False);
      Reg.DeleteValue('FreePDF64');
      Reg.CloseKey;
    finally
      Reg.Free;
    end;
  end;
end;

procedure TFreePDF64_Form.WMFreePDFHelp(var Msg: TMessage);
begin
  // Auch native Hilfe-Nachrichten nach der Menuebedienung behandeln.
  Msg.Result := 1;
  if FormLoaded and not TransferUIActive and
    ((Screen.ActiveForm = Self) or (GetActiveWindow = Handle)) then
    Anleitung1Click(Self);
end;

procedure TFreePDF64_Form.Anleitung1Click(Sender: TObject);
begin
  if not Assigned(Anleitung_Form) then
    Application.CreateForm(TAnleitung_Form, Anleitung_Form);
  Anleitung_Form.Position := poMainFormCenter;
  Anleitung_Form.PrepareForShow;
  Anleitung_Form.ShowModal;
end;

procedure TFreePDF64_Form.Favoritenspeichern1Click(Sender: TObject);
var
  IniDat: TIniFile;
  IniFile: String;
  I, j: Integer;
begin
  IniFile := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
  IniDat := TIniFile.Create(IniFile);
  with IniDat do
  begin
    // Favoritenliste schreiben.
    IniDat.EraseSection('Favorites Left');
    for I := 1 to ListBoxL.Items.Count do
      IniDat.WriteString('Favorites Left', IntToStr(I - 1),
        ListBoxL.Items[I - 1]);
    // Favoritenliste Rechts schreiben.
    IniDat.EraseSection('Favorites Right');
    for j := 1 to ListBoxR.Items.Count do
      IniDat.WriteString('Favorites Right', IntToStr(j - 1),
        ListBoxR.Items[j - 1]);
  end;
  // Speicher wird wieder freigeben
  IniDat.Free;
end;

procedure TFreePDF64_Form.FormDestroy(Sender: TObject);
var
  IniDat: TIniFile;
  IniFile: String;
  I: Integer;
begin
  FormLoaded := False;
  FreeAndNil(FStartupParentTimer);
  if Assigned(FHistoryOldWndProc[1]) then
    ComboBoxL.WindowProc := FHistoryOldWndProc[1];
  if Assigned(FHistoryOldWndProc[2]) then
    ComboBoxR.WindowProc := FHistoryOldWndProc[2];
  if HandleAllocated then RemoveProp(Handle, PChar(SearchMainMarker));
  UnregisterMainHotkey;
  ReleaseStartBox;
  MemoPreviewClear(False);
  if Assigned(FMemoOldWndProc) then
  begin
    Memo1.WindowProc := FMemoOldWndProc;
    Memo1.OnChange := nil;
  end;
  if Assigned(FMemoSearchEdit) then FMemoSearchEdit.OnChange := nil;
  FreeAndNil(FMemoSearchTimer);
  FreeAndNil(FMemoSearchHits);
  DoneExplorerDrop;
  QuickClose(False);
  FreeAndNil(FZipKeyEvents);
  SaveZipColumnWidths(1);
  SaveZipColumnWidths(2);
  FreeAndNil(FZipViews[1]);
  FreeAndNil(FZipViews[2]);
  FreeAndNil(FZipDisabledControls);
  FreeAndNil(FZipDisabledMenus);
  FreeAndNil(FDriveTimer);
  FreeAndNil(FFolderTabLayoutTimer);
  FreeAndNil(FOneDriveTimer);
  FreeAndNil(FOneDriveRoots);
  for I := 1 to 2 do
  begin
    FOneDriveJob[I] := nil;
    FOneDriveRows[I] := nil;
    FOneDrivePath[I] := '';
  end;
  FreeAndNil(FStatusJobTimer);
  for I := 1 to 2 do FStatusJobs[I] := nil;
  for I := 0 to 25 do
  begin
    FDriveLabelJobs[I] := nil;
    FDriveSpaceJobs[I] := nil;
  end;
  FreeAndNil(FFolderTabIconCache);
  FSystemSmallImageList := 0; // Die Windows-Shell-Bildliste ist systemverwaltet.
  for I := 1 to 2 do
  begin
    FFolderTabs[I] := nil;
    FreeAndNil(FFolderTabPanel[I]);
    FreeAndNil(FFolderTabPaths[I]);
    FreeAndNil(FFolderTabNames[I]);
    FreeAndNil(FFolderTabDirtyPaths[I]);
  end;
  EndSearchShellGuard;
  FreeAndNil(FColumnQuietTimer);
  FreeAndNil(FDirectorySizeTimer);
  for I := 1 to 2 do
    if Assigned(FDirectorySizeJobs[I]) then
    begin
      FDirectorySizeJobs[I].Cancel;
      FDirectorySizeJobs[I] := nil;
    end;
  FreeAndNil(FDirectorySizes);
  for I := 1 to 2 do FreeAndNil(FDirectorySizeValues[I]);
  FreeAndNil(FFormattedSizes);
  for I := 1 to 2 do ClearNavigationAttributes(I);
  FreeAndNil(FZipMeta[1]);
  FreeAndNil(FZipMeta[2]);
  FreeAndNil(FMarkedPaths[1]);
  FreeAndNil(FMarkedPaths[2]);
  if FParentDummy <> '' then RemoveDir(FParentDummy);
  // Native Subclass-Hooks vor dem Freigeben der Komponenten entfernen.
  if LMDShellList1.HandleAllocated then
    FPRemoveWindowSubclass(LMDShellList1.Handle, FreePDF64ListSubclass, $F64001);
  if LMDShellList2.HandleAllocated then
    FPRemoveWindowSubclass(LMDShellList2.Handle, FreePDF64ListSubclass, $F64002);

  // Vor dem Freigeben der Komponenten die originalen Handler herstellen.
  if Assigned(FList1OldWndProc) then
    LMDShellList1.WindowProc := FList1OldWndProc;
  if Assigned(FList2OldWndProc) then
    LMDShellList2.WindowProc := FList2OldWndProc;

  // Der eigenstaendige Viewer darf keine Hauptprogramm-Daten
  // mit seinem (ggf. veralteten) Zustand ueberschreiben.
  if FindCmdLineSwitch('viewer-independent', ['-'], True) or
     FindCmdLineSwitch('viewer-empty', ['-'], True) then
  begin
    Screen.OnActiveControlChange := nil;
    Exit;
  end;
  try
    Favoritenspeichern1Click(Self);
    IniFile := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
    IniDat := TIniFile.Create(IniFile);
    // Speichere beim Beenden des Programmes in die 'FreePDF64.ini'
    with IniDat do
    begin
      // Verlauf FreePDF64 schreiben.
      IniDat.EraseSection('History');
      if ComboBoxL.Items.Count > 0 then
        for I := 1 to ComboBoxL.Items.Count do
          WriteString('History', 'History Left' + IntToStr(I - 1),
            ComboBoxL.Items[I - 1]);
      if ComboBoxR.Items.Count > 0 then
        for I := 1 to ComboBoxR.Items.Count do
          WriteString('History', 'History Right' + IntToStr(I - 1),
            ComboBoxR.Items[I - 1]);
    end;
    // Speicher wird wieder freigeben
    IniDat.Free;
  except
    ShowMessage('Fehler festgestellt!');
  end;
  Screen.OnActiveControlChange := NIL;
end;

function TFreePDF64_Form.IsShortCut(var Message: TWMKey): Boolean;
begin
  // F1 vor der kontextsensitiven VCL-Hilfe abfangen.
  if FormLoaded and (Message.CharCode = VK_F1) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = []) then
  begin
    if not TransferUIActive and ((Screen.ActiveForm = Self) or
      (GetActiveWindow = Handle)) and
      ((NativeUInt(Message.KeyData) and $40000000) = 0) then
      Anleitung1Click(Self);
    Exit(True);
  end;
  // Bei aktiver Memo-Suche keine Datei- oder Menübefehle aus dem
  // Suchfeld bzw. Memo auslösen. F1 bleibt wie bisher verfügbar.
  if StartBoxHasFocus then Exit(False);
  if MemoSearchOwnsFocus then Exit(False);
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (Message.CharCode = VK_RETURN) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssAlt]) then
  begin
    if ((ActiveControl = LMDShellList1) and not LMDShellList1.IsEditing) or
       ((ActiveControl = LMDShellList2) and not LMDShellList2.IsEditing) then
    begin
      if (NativeUInt(Message.KeyData) and $40000000) = 0 then
        PropertiesBtnClick(Self);
      Exit(True);
    end;
    if (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) and
       FZipViews[FActiveListSide].ListView.Focused then Exit(True);
    Exit(False);
  end;
  // Registerkarte vor der Menue-Shortcut-Verarbeitung schliessen.
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (FActiveListSide in [1, 2]) and (Message.CharCode = Ord('W')) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssCtrl]) and
    (ActiveControl <> FQuickEdit) then
  begin
    FolderTabCommand(FActiveListSide, 2);
    Exit(True);
  end;
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (Message.CharCode = VK_RETURN) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = []) then
  begin
    if Assigned(FZipViews[1]) and FZipViews[1].ListView.Focused then
    begin FZipViews[1].ActivateItem; Exit(True); end;
    if Assigned(FZipViews[2]) and FZipViews[2].ListView.Focused then
    begin FZipViews[2].ActivateItem; Exit(True); end;
  end;
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (Message.CharCode in [VK_F3, VK_F4]) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = []) and
    (FActiveListSide in [1, 2]) and Assigned(FZipViews[FActiveListSide]) and
    FZipViews[FActiveListSide].ListView.Focused then
  begin
    ZipPreviewCommand(Message.CharCode = VK_F4);
    Exit(True);
  end;
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) and
    FZipViews[FActiveListSide].ListView.Focused and
    (((Message.CharCode in [VK_F5, VK_F6]) and (KeyDataToShiftState(Message.KeyData) * [ssShift,ssCtrl,ssAlt] = [])) or
     ((Message.CharCode = VK_F9) and (KeyDataToShiftState(Message.KeyData) * [ssShift,ssCtrl,ssAlt] = [ssAlt]))) then
  begin ZipCopyOut(Message.CharCode = VK_F6); Exit(True); end;
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) and
    FZipViews[FActiveListSide].ListView.Focused and
    (Message.CharCode in [VK_F7, VK_F8, VK_DELETE]) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = []) then
  begin ZipModify(Message.CharCode = VK_F7); Exit(True); end;
  // ZIP-Auswahl vor der Menue-Shortcut-Verarbeitung behandeln.
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (Message.CharCode = Ord('A')) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssCtrl]) then
  begin
    if Assigned(FZipViews[1]) and FZipViews[1].ListView.Focused then
    begin FZipViews[1].SelectArchiveItems; Exit(True); end;
    if Assigned(FZipViews[2]) and FZipViews[2].ListView.Focused then
    begin FZipViews[2].SelectArchiveItems; Exit(True); end;
  end;
  // Strg+A in normalen Dateilisten fuer die dauerhafte Markierung abfangen.
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (Message.CharCode = Ord('A')) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssCtrl]) then
  begin
    if LMDShellList1.Focused and not LMDShellList1.IsEditing then
    begin
      MarkAllItems(LMDShellList1, LMDShellFolder1, 1);
      Exit(True);
    end;
    if LMDShellList2.Focused and not LMDShellList2.IsEditing then
    begin
      MarkAllItems(LMDShellList2, LMDShellFolder2, 2);
      Exit(True);
    end;
  end;
  // Schnellsuche zentral behandeln, bevor Menue-Shortcuts ausgewertet werden.
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (Message.CharCode = Ord('F')) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssShift, ssCtrl]) then
  begin
    if not LMDShellList1.IsEditing and not LMDShellList2.IsEditing then
    begin
      if Assigned(FQuickList) then
      begin
        if FQuickEdit.CanFocus then FQuickEdit.SetFocus;
        Exit(True);
      end;
      if LMDShellList2.Focused or
        (not LMDShellList1.Focused and (FActiveListSide = 2)) then
        QuickOpen(LMDShellList2, '')
      else
        QuickOpen(LMDShellList1, '');
      Exit(True);
    end;
  end;
  if FormLoaded and Assigned(FQuickList) and (Screen.ActiveForm = Self) and
    (Message.CharCode = VK_F3) then
  begin
    if KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [] then
    begin QuickFind(1); Exit(True); end;
    if KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssShift] then
    begin QuickFind(-1); Exit(True); end;
  end;
  // Erst nach vollstaendiger Initialisierung auf die Laufwerksleisten zugreifen.
  if FormLoaded and (Screen.ActiveForm = Self) and not TransferUIActive and
    (Message.CharCode in [VK_F1, VK_F2]) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssAlt]) then
  begin
    if Assigned(FDriveTimer) and not FDriveMenuActive and
      not LMDShellList1.IsEditing and not LMDShellList2.IsEditing then
    begin
      PostMessage(Handle, WM_APP + 195, Message.CharCode - VK_F1 + 1, 0);
      Exit(True);
    end;
  end;
  if (Message.CharCode = VK_DELETE) and
    (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = [ssShift]) and
    ((LMDShellList1.Focused and not LMDShellList1.IsEditing) or
     (LMDShellList2.Focused and not LMDShellList2.IsEditing)) then
  begin
    DeleteSelectionPermanent;
    Exit(True);
  end;
  if (KeyDataToShiftState(Message.KeyData) * [ssShift, ssCtrl, ssAlt] = []) and
    ((LMDShellList1.Focused and not LMDShellList1.IsEditing) or
     (LMDShellList2.Focused and not LMDShellList2.IsEditing)) then
  begin
    case Message.CharCode of
      VK_F5: Kopieren1Click(Self);
      VK_F6: Bewegen1Click(Self);
      VK_F7: Btn_NewFolderClick(Self);
      VK_F8, VK_DELETE: Btn_DeleteClick(Self);
    else
      Exit(inherited IsShortCut(Message));
    end;
    Exit(True);
  end;
  Result := inherited IsShortCut(Message);
end;

// Schnellsuche ausschließlich in den bereits angezeigten Einträgen.
function TFreePDF64_Form.QuickInput(AList: TLMDShellList; var Msg: TMessage): Boolean;
var C: Char;
begin
  Result := False;
  if (Msg.Msg <> WM_CHAR) or not FormLoaded or TransferUIActive or
     AList.IsEditing or not AList.Focused then Exit;
  C := Char(Msg.WParam and $FFFF);
  if (C <= ' ') or (C = #127) or (GetKeyState(VK_CONTROL) < 0) or
     (GetKeyState(VK_MENU) < 0) then Exit;
  QuickOpen(AList, C);
  Msg.Result := 0;
  Result := True;
end;

procedure TFreePDF64_Form.QuickOpen(AList: TLMDShellList; const Initial: string);
var W, H, M, CW, BW, Side: Integer;
    Host: TWinControl;
begin
  if not FormLoaded or TransferUIActive or AList.IsEditing then Exit;
  if Assigned(FQuickList) then QuickClose(False);
  if not Assigned(FQuickPanel) then
  begin
    FQuickPanel := TPanel.Create(Self);
    FQuickPanel.Visible := False;
    FQuickPanel.BevelOuter := bvRaised;
    FQuickPanel.Caption := '';
    FQuickEdit := TEdit.Create(FQuickPanel);
    FQuickEdit.Parent := FQuickPanel;
    FQuickEdit.OnChange := QuickChange;
    FQuickEdit.OnExit := QuickExit;
    FQuickEdit.OnKeyDown := QuickKey;
    FQuickEdit.OnKeyPress := QuickKeyPress;
    FQuickEdit.TextHint := 'Schnellsuche';
    FQuickCount := TLabel.Create(FQuickPanel);
    FQuickCount.Parent := FQuickPanel;
    FQuickCount.AutoSize := False;
    FQuickCount.Alignment := taCenter;
    FQuickCount.Layout := tlCenter;
    FQuickPrev := TSpeedButton.Create(FQuickPanel);
    FQuickPrev.Parent := FQuickPanel;
    FQuickPrev.Caption := #$2191;
    FQuickPrev.Hint := 'Vorheriger Treffer (Umschalt+F3)';
    FQuickPrev.ShowHint := True;
    FQuickPrev.Tag := -1;
    FQuickPrev.OnClick := QuickArrowClick;
    FQuickNext := TSpeedButton.Create(FQuickPanel);
    FQuickNext.Parent := FQuickPanel;
    FQuickNext.Caption := #$2193;
    FQuickNext.Hint := 'Nächster Treffer (F3)';
    FQuickNext.ShowHint := True;
    FQuickNext.Tag := 1;
    FQuickNext.OnClick := QuickArrowClick;
  end;
  FQuickList := AList;
  if AList = LMDShellList1 then Side := 1 else Side := 2;
  FQuickZip := FZipViews[Side];
  Host := AList;
  if Assigned(FQuickZip) then Host := FQuickZip.ListView;
  FQuickPanel.Align := alNone;
  FQuickPanel.Parent := Host.Parent;
  FQuickPanel.Font.Assign(AList.Font);
  M := ScaleValue(5);
  H := FQuickEdit.Height + 2*M;
  W := Host.Width;
  CW := ScaleValue(80);
  BW := ScaleValue(26);
  FQuickPanel.Anchors := [akLeft, akRight, akBottom];
  FQuickPanel.SetBounds(Host.Left, Host.Top + Host.Height - H, W, H);
  FQuickEdit.SetBounds(M, M, System.Math.Max(1, W-CW-2*BW-5*M), FQuickEdit.Height);
  FQuickEdit.Anchors := [akLeft, akTop, akRight];
  FQuickCount.SetBounds(W-CW-2*BW-3*M, M, CW, H-2*M);
  FQuickCount.Anchors := [akTop, akRight];
  FQuickPrev.SetBounds(W-2*BW-2*M, M, BW, H-2*M);
  FQuickPrev.Anchors := [akTop, akRight];
  FQuickNext.SetBounds(W-BW-M, M, BW, H-2*M);
  FQuickNext.Anchors := [akTop, akRight];
  FQuickPanel.Align := alBottom;
  FQuickPanel.Visible := True;
  FQuickPanel.BringToFront;
  FQuickEdit.Text := Initial;
  FQuickEdit.SetFocus;
  FQuickEdit.SelStart := Length(Initial);
  QuickFind(0);
end;

procedure TFreePDF64_Form.QuickClose(ReturnFocus: Boolean);
var A: TLMDShellList; Z: TFreePDFZipList;
begin
  if FQuickClosing or not Assigned(FQuickList) then Exit;
  FQuickClosing := True;
  try
    A := FQuickList;
    Z := FQuickZip;
    FQuickList := nil;
    FQuickZip := nil;
    if ReturnFocus then
      if Assigned(Z) then begin if Z.ListView.CanFocus then Z.ListView.SetFocus; end
      else if A.CanFocus then A.SetFocus;
    FQuickPanel.Visible := False;
    FQuickPanel.Align := alNone;
    FQuickPanel.Parent := Self;
  finally
    FQuickClosing := False;
  end;
end;

procedure TFreePDF64_Form.QuickExit(Sender: TObject);
begin
  QuickClose(False);
end;

procedure TFreePDF64_Form.QuickChange(Sender: TObject);
begin
  QuickFind(0);
end;

procedure TFreePDF64_Form.QuickArrowClick(Sender: TObject);
begin
  if Assigned(FQuickList) then QuickFind(TSpeedButton(Sender).Tag);
end;

procedure TFreePDF64_Form.QuickFind(Direction: Integer);
var A: TLMDShellList; I, N, Current, Target, Rank, First, Last, Next, Prev: Integer;
    Q: string; Item: TListItem;
begin
  A := FQuickList;
  if not Assigned(A) then Exit;
  if Assigned(FQuickZip) then
  begin
    FQuickCount.Caption := FQuickZip.FindName(FQuickEdit.Text, Direction);
    Exit;
  end;
  Q := UpperCase(FQuickEdit.Text);
  if Q = '' then begin FQuickCount.Caption := ''; Exit; end;
  Current := A.ItemIndex;
  N := 0; First := -1; Last := -1; Next := -1; Prev := -1; Rank := 0;
  for I := 0 to A.Items.Count-1 do
    if (A.Items[I].Caption <> '..') and (Pos(Q, UpperCase(A.Items[I].Caption)) > 0) then
    begin
      Inc(N);
      if First < 0 then First := I;
      Last := I;
      if (I > Current) and (Next < 0) then Next := I;
      if I < Current then Prev := I;
    end;
  if N = 0 then begin FQuickCount.Caption := '0 / 0'; Exit; end;
  Target := First;
  if Direction > 0 then begin if Next >= 0 then Target := Next; end
  else if Direction < 0 then begin Target := Last; if Prev >= 0 then Target := Prev; end;
  for I := 0 to Target do
    if (A.Items[I].Caption <> '..') and (Pos(Q, UpperCase(A.Items[I].Caption)) > 0) then Inc(Rank);
  Item := A.Items[Target];
  A.ClearSelection;
  A.ItemIndex := Target;
  A.Selected := Item;
  Item.Selected := True;
  Item.Focused := True;
  Item.MakeVisible(False);
  FQuickCount.Caption := Format('%d / %d', [Rank, N]);
end;

procedure TFreePDF64_Form.QuickKey(Sender: TObject; var Key: Word; Shift: TShiftState);
var A: TLMDShellList; Z: TFreePDFZipList;
begin
  case Key of
    VK_UP: begin Key := 0; QuickFind(-1); end;
    VK_DOWN: begin Key := 0; QuickFind(1); end;
    VK_F3:
      if Shift * [ssCtrl, ssAlt] = [] then
      begin
        Key := 0;
        if ssShift in Shift then QuickFind(-1) else QuickFind(1);
      end;
    VK_ESCAPE: begin Key := 0; QuickClose(True); end;
    VK_RETURN:
      begin
        Key := 0;
        A := FQuickList;
        if not Assigned(A) or (FQuickEdit.Text = '') or (FQuickCount.Caption = '0 / 0') then Exit;
        Z := FQuickZip;
        QuickClose(True);
        if Assigned(Z) then Z.ActivateItem else A.Open;
      end;
  end;
end;

procedure TFreePDF64_Form.QuickKeyPress(Sender: TObject; var Key: Char);
begin
  if Key in [#13, #27] then Key := #0;
end;

procedure TFreePDF64_Form.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if StartBoxHasFocus then Exit;
  if MemoSearchOwnsFocus then Exit;
  if Assigned(FQuickList) and (ActiveControl = FQuickEdit) then Exit;
  if FormLoaded and not TransferUIActive and (FActiveListSide in [1,2]) and
     ((ActiveControl = LMDShellList1) or (ActiveControl = LMDShellList2) or
      (ActiveControl = FFolderTabs[FActiveListSide]) or
      (Assigned(FZipViews[FActiveListSide]) and
       (ActiveControl = FZipViews[FActiveListSide].ListView))) and
     (ssCtrl in Shift) and not (ssAlt in Shift) then
  begin
    if (Shift = [ssCtrl]) and (Key in [Ord('T'), Ord('W')]) then
    begin
      if Key = Ord('T') then FolderTabCommand(FActiveListSide, 1)
      else FolderTabCommand(FActiveListSide, 2);
      Key := 0; Exit;
    end;
    if Key = VK_TAB then
    begin
      if ssShift in Shift then FolderTabCommand(FActiveListSide, 4)
      else FolderTabCommand(FActiveListSide, 3);
      Key := 0; Exit;
    end;
  end;
  if (Key = Ord('F')) and (Shift = [ssCtrl, ssShift]) and
     FormLoaded and not TransferUIActive then
  begin
    Schnellsuche1Click(Self); Key := 0; Exit;
  end;
  if Assigned(FZipViews[1]) or Assigned(FZipViews[2]) then
  begin
    if (Key = Ord('A')) and (Shift * [ssShift, ssCtrl, ssAlt] = [ssCtrl]) then
    begin
      if Assigned(FZipViews[1]) and (ActiveControl = FZipViews[1].ListView) then
      begin Key := 0; FZipViews[1].SelectArchiveItems; Exit; end;
      if Assigned(FZipViews[2]) and (ActiveControl = FZipViews[2].ListView) then
      begin Key := 0; FZipViews[2].SelectArchiveItems; Exit; end;
      if (ActiveControl = LMDShellList1) or (ActiveControl = LMDShellList2) then
      begin Key := 0; Allemarkieren1Click(Sender); Exit; end;
    end;
    if (Key in [VK_F3, VK_F4]) and (Shift = []) and
       (FActiveListSide in [1, 2]) and Assigned(FZipViews[FActiveListSide]) and
       FZipViews[FActiveListSide].ListView.Focused then
    begin
      ZipPreviewCommand(Key = VK_F4); Key := 0; Exit;
    end;
    if not TransferUIActive and (Key in [VK_F7, VK_F8, VK_DELETE]) and
       (Shift = []) and (FActiveListSide in [1,2]) and
       Assigned(FZipViews[FActiveListSide]) and FZipViews[FActiveListSide].ListView.Focused then
    begin
      ZipModify(Key = VK_F7); Key := 0; Exit;
    end;
    if Key = VK_TAB then
    begin
      Key := 0;
      if ((ActiveControl = LMDShellList1) or
          (Assigned(FZipViews[1]) and (ActiveControl = FZipViews[1].ListView))) then
      begin
        if Assigned(FZipViews[2]) then FZipViews[2].ListView.SetFocus
        else if LMDShellList2.CanFocus then LMDShellList2.SetFocus;
      end else begin
        if Assigned(FZipViews[1]) then FZipViews[1].ListView.SetFocus
        else if LMDShellList1.CanFocus then LMDShellList1.SetFocus;
      end;
    end
    else if (FActiveListSide in [1, 2]) and Assigned(FZipViews[FActiveListSide]) then
    begin
      if not (Key in [VK_UP,VK_DOWN,VK_LEFT,VK_RIGHT,VK_HOME,VK_END,VK_PRIOR,VK_NEXT,VK_BACK,VK_RETURN,VK_ESCAPE,VK_SHIFT,VK_CONTROL,VK_SPACE]) then Key := 0;
      Exit;
    end;
    if Key = 0 then Exit;
  end;
  if (Key = Ord('F')) and (Shift = [ssCtrl, ssShift]) then
  begin
    if (ActiveControl = LMDShellList1) and not LMDShellList1.IsEditing then
    begin Key := 0; QuickOpen(LMDShellList1, ''); Exit; end;
    if (ActiveControl = LMDShellList2) and not LMDShellList2.IsEditing then
    begin Key := 0; QuickOpen(LMDShellList2, ''); Exit; end;
  end;
  if (Key <> VK_TAB) or (Shift * [ssCtrl, ssAlt] <> []) then Exit;
  if LMDShellList1.IsEditing or LMDShellList2.IsEditing then Exit;
  if (ActiveControl = LMDShellList1) and LMDShellList2.CanFocus then
  begin
    Key := 0;
    LMDShellList2.SetFocus;
    NormalizeDriveSelection;
  end
  else if (ActiveControl = LMDShellList2) and LMDShellList1.CanFocus then
  begin
    Key := 0;
    LMDShellList1.SetFocus;
    NormalizeDriveSelection;
  end;
end;

// List all files in a directory: Ergebnis ist in RESULT
function ExplorerShowsSystemFiles: Boolean; forward;
function SystemFilesEnabled: Boolean; forward;

function SplitZipPath(const P: string; out Archive, Entry: string): Boolean; forward;
function ZipFolder(AList: TLMDShellList): Boolean; forward;
procedure ReadZipFolderStatus(const Path: string; out FileCount, DirCount: Integer;
  out TotalSize: Int64); forward;

procedure ScanFolderStatus(const Path: string; ShowHidden, ShowSystem: Boolean;
  out FileCount, DirCount: Integer; out TotalSize: Int64;
  out SizeValues: TSizeColumnValues; out DirectoryNames: TArray<string>);
var
  SR: TSearchRec;
  SearchResult: Integer;
  Names: TList<string>;
begin
  FileCount := 0;
  DirCount := 0;
  TotalSize := 0;
  SizeValues := Default(TSizeColumnValues);
  DirectoryNames := nil;
  SearchResult := FindFirst(IncludeTrailingPathDelimiter(Path) + '*', faAnyFile, SR);
  if SearchResult <> 0 then Exit;
  Names := nil;
  try
    Names := TList<string>.Create;
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      if not ShowHidden and ((SR.Attr and $02) <> 0) then Continue;
      if not ShowSystem and ((SR.Attr and $04) <> 0) then Continue;
      if (SR.Attr and faDirectory) <> 0 then
      begin
        Inc(DirCount);
        Names.Add(SR.Name);
      end
      else
      begin
        Inc(FileCount);
        Inc(TotalSize, SR.Size);
        if SR.Size >= 0 then IncludeSizeColumnValue(SizeValues, UInt64(SR.Size));
      end;
    until FindNext(SR) <> 0;
    DirectoryNames := Names.ToArray;
  finally
    Names.Free;
    FindClose(SR);
  end;
end;

procedure ReadFolderStatus(const Path: string; out FileCount, DirCount: Integer;
  out TotalSize: Int64; out SizeValues: TSizeColumnValues;
  out DirectoryNames: TArray<string>);
begin
  ScanFolderStatus(Path, FreePDF64_Form.VersteckteDateienanzeigen1.Checked,
    SystemFilesEnabled, FileCount, DirCount, TotalSize, SizeValues, DirectoryNames);
end;

constructor TFolderStatusJob.Create(const Path: string; ShowHidden, ShowSystem: Boolean);
begin
  inherited Create;
  FPath := Path;
  FShowHidden := ShowHidden;
  FShowSystem := ShowSystem;
end;

procedure TFolderStatusJob.Execute;
begin
  try
    try
      ScanFolderStatus(FPath, FShowHidden, FShowSystem, FFileCount, FDirCount, FTotalSize,
        FSizeValues, FDirectoryNames);
      FSuccess := True;
    except
      FSuccess := False;
    end;
  finally
    InterlockedExchange(FDone, 1);
  end;
end;

function TFolderStatusJob.TryRead(out FileCount, DirCount: Integer; out TotalSize: Int64;
  out Success: Boolean; out SizeValues: TSizeColumnValues;
  out DirectoryNames: TArray<string>): Boolean;
begin
  Result := InterlockedCompareExchange(FDone, 0, 0) <> 0;
  if not Result then Exit;
  FileCount := FFileCount;
  DirCount := FDirCount;
  TotalSize := FTotalSize;
  Success := FSuccess;
  SizeValues := FSizeValues;
  DirectoryNames := FDirectoryNames;
end;

function NewFolderStatusJob(const Path: string; ShowHidden, ShowSystem: Boolean): IFolderStatusJob;
var Job: IFolderStatusJob; Worker: TThread;
begin
  Job := TFolderStatusJob.Create(Path, ShowHidden, ShowSystem);
  Worker := TThread.CreateAnonymousThread(
    procedure
    begin
      Job.Execute;
    end);
  Worker.Start;
  Result := Job;
end;

procedure TFreePDF64_Form.Verbinden1Click(Sender: TObject);
begin
  Popup_Aufruf := True;
  Merge.Click;
end;

procedure TFreePDF64_Form.VerbindenBtClick(Sender: TObject);
begin
  FavClose;

  // Letzte aktive Dateiliste wieder fokussieren.
  if Assigned(wcActive) then
  begin
    if wcActive.Name = 'LMDShellList1' then
      LMDShellList1.SetFocus
    else if wcActive.Name = 'LMDShellList2' then
      LMDShellList2.SetFocus;
  end;

  Merge.Click;
end;

procedure SB_Left(AForce: Boolean = False);
var Path, NewText: string; FileCount, DirCount: Integer; TotalSize: Int64;
  SizeValues: TSizeColumnValues; DirectoryNames: TArray<string>;
begin
  // Verzeichniszaehlung waehrend eines Transfers zurueckstellen.
  if TransferUIActive and not AForce then Exit;
  Inc(FreePDF64_Form.FStatusRevision[1]);
  FreePDF64_Form.FStatusJobPending[1] := False;
  FreePDF64_Form.FStatusBaseValid[1] := False;
  if Assigned(FreePDF64_Form.FZipViews[1]) then
  begin
    NewText := FreePDF64_Form.FZipViews[1].StatusText;
    if FreePDF64_Form.StatusBar_Left.SimpleText <> NewText then
      FreePDF64_Form.StatusBar_Left.SimpleText := NewText;
    Exit;
  end;
  if not Assigned(FreePDF64_Form.LMDShellFolder1.ActiveFolder) then Exit;
  Path := FreePDF64_Form.LMDShellFolder1.ActiveFolder.PathName;
  if ZipFolder(FreePDF64_Form.LMDShellList1) then
    ReadZipFolderStatus(Path, FileCount, DirCount, TotalSize)
  else
  begin
    ReadFolderStatus(Path, FileCount, DirCount, TotalSize, SizeValues, DirectoryNames);
    FreePDF64_Form.SetSizeColumnValues(1, Path, SizeValues);
    FreePDF64_Form.SetFolderStatusBase(1, Path, FileCount, DirCount, TotalSize, DirectoryNames);
    Exit;
  end;
  NewText := 'Datei(en)/Verzeichnis(se): ' +
    IntToStr(FileCount) + '/' + IntToStr(DirCount) + ' - ' +
    IntToStr(FileCount) + ' Datei(en) in ' + FormatByteString(TotalSize);
  if FreePDF64_Form.StatusBar_Left.SimpleText <> NewText then
    FreePDF64_Form.StatusBar_Left.SimpleText := NewText;
end;

procedure SB_Right(AForce: Boolean = False);
var Path, NewText: string; FileCount, DirCount: Integer; TotalSize: Int64;
  SizeValues: TSizeColumnValues; DirectoryNames: TArray<string>;
begin
  // Verzeichniszaehlung waehrend eines Transfers zurueckstellen.
  if TransferUIActive and not AForce then Exit;
  Inc(FreePDF64_Form.FStatusRevision[2]);
  FreePDF64_Form.FStatusJobPending[2] := False;
  FreePDF64_Form.FStatusBaseValid[2] := False;
  if Assigned(FreePDF64_Form.FZipViews[2]) then
  begin
    NewText := FreePDF64_Form.FZipViews[2].StatusText;
    if FreePDF64_Form.StatusBar_Right.SimpleText <> NewText then
      FreePDF64_Form.StatusBar_Right.SimpleText := NewText;
    Exit;
  end;
  if not Assigned(FreePDF64_Form.LMDShellFolder2.ActiveFolder) then Exit;
  Path := FreePDF64_Form.LMDShellFolder2.ActiveFolder.PathName;
  if ZipFolder(FreePDF64_Form.LMDShellList2) then
    ReadZipFolderStatus(Path, FileCount, DirCount, TotalSize)
  else
  begin
    ReadFolderStatus(Path, FileCount, DirCount, TotalSize, SizeValues, DirectoryNames);
    FreePDF64_Form.SetSizeColumnValues(2, Path, SizeValues);
    FreePDF64_Form.SetFolderStatusBase(2, Path, FileCount, DirCount, TotalSize, DirectoryNames);
    Exit;
  end;
  NewText := 'Datei(en)/Verzeichnis(se): ' +
    IntToStr(FileCount) + '/' + IntToStr(DirCount) + ' - ' +
    IntToStr(FileCount) + ' Datei(en) in ' + FormatByteString(TotalSize);
  if FreePDF64_Form.StatusBar_Right.SimpleText <> NewText then
    FreePDF64_Form.StatusBar_Right.SimpleText := NewText;
end;

procedure TFreePDF64_Form.ApplyActualName(ShellItem: TLMDCustomShellItem);
var
  P, N: string;
  Ctx: TRttiContext;
  NameField, ExtField: TRttiField;
begin
  if not FActualNames or not Assigned(ShellItem) then Exit;
  if ShellItem.DisplayName = '..' then Exit;
  P := ShellItem.PathName;
  // Nur physische Pfade, keine Laufwerkswurzeln oder virtuellen Shell-Objekte.
  if (Length(P) < 3) or (P[2] <> ':') or (P[3] <> '\') then Exit;
  N := ExtractFileName(ExcludeTrailingPathDelimiter(P));
  if (N = '') or (Length(ExcludeTrailingPathDelimiter(P)) <= 2) then Exit;
  if (ShellItem.DisplayName = N) and (ShellItem.ExtDisplayName = N) then Exit;
  Ctx := TRttiContext.Create;
  try
    try
      NameField := Ctx.GetType(ShellItem.ClassType).GetField('FDisplayName');
      ExtField := Ctx.GetType(ShellItem.ClassType).GetField('FExtDisplayName');
      if (NameField = nil) or (ExtField = nil) then Exit;
      NameField.SetValue(ShellItem, TValue.From<string>(N));
      ExtField.SetValue(ShellItem, TValue.From<string>(N));
    except
      on E: Exception do OutputDebugString(PChar('FreePDF64 actual name: ' + E.Message));
    end;
  finally
    Ctx.Free;
  end;
end;

function ExplorerShowsSystemFiles: Boolean;
var
  Reg: TRegistry;
begin
  if GExplorerSystemFilesKnown then Exit(GExplorerSystemFilesValue);
  Result := False;
  Reg := TRegistry.Create(KEY_READ);
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(
      '\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced') then
      if Reg.ValueExists('ShowSuperHidden') then
        Result := Reg.ReadInteger('ShowSuperHidden') = 1;
  finally
    Reg.Free;
  end;
  GExplorerSystemFilesValue := Result;
  GExplorerSystemFilesKnown := True;
end;

function SystemFilesEnabled: Boolean;
begin
  // Das Menüelement wird dynamisch in FormCreate angelegt. Während der
  // frühen LMD-Initialisierung kann es noch nil sein.
  Result := Assigned(FreePDF64_Form) and
    Assigned(FreePDF64_Form.Systemdateienanzeigen1) and
    FreePDF64_Form.Systemdateienanzeigen1.Checked and
    ExplorerShowsSystemFiles;
end;

procedure TFreePDF64_Form.VersteckteDateienanzeigen1Click(Sender: TObject);
var
  ListOptions1, ListOptions2: TLMDShellListOptions;
  TreeOptions1, TreeOptions2: TLMDShellTreeOptions;
  FolderPath1, FolderPath2: string;
  List1HadFocus, List2HadFocus: Boolean;
begin
  // Aktuelle Verzeichnisse und Fokus sichern. Das Setzen der LMD-Options
  // kann die Shell-Listen intern neu initialisieren (bis hin zu "Mein PC").
  FolderPath1 := LMDShellFolder1.ActiveFolder.PathName;
  FolderPath2 := LMDShellFolder2.ActiveFolder.PathName;
  List1HadFocus := LMDShellList1.Focused;
  List2HadFocus := LMDShellList2.Focused;

  VersteckteDateienanzeigen1.Checked := not VersteckteDateienanzeigen1.Checked;

  // Jede Komponente behält ihre eigenen Optionen; nur das Hidden-Flag ändern.
  ListOptions1 := LMDShellList1.Options;
  ListOptions2 := LMDShellList2.Options;
  TreeOptions1 := LMDShellTree1.Options;
  TreeOptions2 := LMDShellTree2.Options;

  if VersteckteDateienanzeigen1.Checked then
  begin
    Include(ListOptions1, loShowHidden);
    Include(ListOptions2, loShowHidden);
    Include(TreeOptions1, toShowHidden);
    Include(TreeOptions2, toShowHidden);
  end
  else
  begin
    Exclude(ListOptions1, loShowHidden);
    Exclude(ListOptions2, loShowHidden);
    Exclude(TreeOptions1, toShowHidden);
    Exclude(TreeOptions2, toShowHidden);
  end;

  LMDShellList1.Options := ListOptions1;
  LMDShellList2.Options := ListOptions2;
  LMDShellTree1.Options := TreeOptions1;
  LMDShellTree2.Options := TreeOptions2;

  // Ursprüngliche Verzeichnisse wiederherstellen.
  if (FolderPath1 <> '') and DirectoryExists(FolderPath1) then
    LMDShellFolder1.ChDir(FolderPath1);
  if (FolderPath2 <> '') and DirectoryExists(FolderPath2) then
    LMDShellFolder2.ChDir(FolderPath2);

  // Die beiden Anzeigeoptionen muessen unabhaengig bleiben. Das Aendern
  // von loShowHidden/toShowHidden kann den LMD-Filter intern neu aufbauen;
  // deshalb den kombinierten Filterzustand danach explizit erneut setzen.
  LMDShellList1.Filtered := FActualNames or not ShowNetworkShares.Checked or
    not SystemFilesEnabled;
  LMDShellList2.Filtered := FActualNames or not ShowNetworkShares.Checked or
    not SystemFilesEnabled;
  LMDShellTree1.Filtered := FActualNames or not ShowNetworkShares.Checked or
    not SystemFilesEnabled;
  LMDShellTree2.Filtered := FActualNames or not ShowNetworkShares.Checked or
    not SystemFilesEnabled;

  LMDShellFolder1.ActiveFolder.Refresh;
  LMDShellFolder2.ActiveFolder.Refresh;
  LMDShellList1.RefreshData;
  LMDShellList2.RefreshData;
  Application.ProcessMessages;



  // Vollstaendige Tree-Aktualisierung nach dem Optionswechsel.
  LMDShellTree1.Refresh;
  LMDShellTree2.Refresh;
  Application.ProcessMessages;

  // Fokus der zuvor aktiven Dateiliste beibehalten.
  if List1HadFocus then
    LMDShellList1.SetFocus
  else if List2HadFocus then
    LMDShellList2.SetFocus;

  SB_Left;
  SB_Right;
end;

procedure TFreePDF64_Form.Systemdateienanzeigen1Click(Sender: TObject);
var
  FolderPath1, FolderPath2: string;
begin
  // Beide Seiten unabhaengig sichern, da ein Shell-Refresh die Tree-Auswahl
  // auf den Root-/Desktop-Knoten zuruecksetzen kann.
  FolderPath1 := LMDShellFolder1.ActiveFolder.PathName;
  FolderPath2 := LMDShellFolder2.ActiveFolder.PathName;
  // AutoCheck ist bewusst False: Der Zustand wird hier explizit umgeschaltet.
  // Ausschalten muss jederzeit moeglich sein, unabhaengig von Windows.
  if Systemdateienanzeigen1.Checked then
    Systemdateienanzeigen1.Checked := False
  else
  begin
    // Einschalten ist nur moeglich, wenn Windows die Anzeige erlaubt.
    if not ExplorerShowsSystemFiles then
    begin
      MessageDlgCenter('Systemdateien werden nur entsprechend der Einstellung in den' + #13 +
                       'Ordneroptionen des Datei-Explorers angezeigt. Die Ansicht muss' + #13 +
                       'dort aktiviert sein, damit diese hier auch sichtbar sind.',
                       mtInformation, [mbOk]);
      Exit;
    end;
    Systemdateienanzeigen1.Checked := True;
  end;

  LMDShellList1.Filtered := FActualNames or not ShowNetworkShares.Checked or not SystemFilesEnabled;
  LMDShellList2.Filtered := FActualNames or not ShowNetworkShares.Checked or not SystemFilesEnabled;
  LMDShellTree1.Filtered := FActualNames or not ShowNetworkShares.Checked or not SystemFilesEnabled;
  LMDShellTree2.Filtered := FActualNames or not ShowNetworkShares.Checked or not SystemFilesEnabled;

  LMDShellList1.Perform(WM_SETREDRAW, 0, 0);
  LMDShellList2.Perform(WM_SETREDRAW, 0, 0);
  LMDShellTree1.Perform(WM_SETREDRAW, 0, 0);
  LMDShellTree2.Perform(WM_SETREDRAW, 0, 0);
  try
    // Pfade nach dem Umschalten explizit wiederherstellen.
    if (FolderPath1 <> '') and DirectoryExists(FolderPath1) then
      LMDShellFolder1.ChDir(FolderPath1);
    if (FolderPath2 <> '') and DirectoryExists(FolderPath2) then
      LMDShellFolder2.ChDir(FolderPath2);

    Application.ProcessMessages;

    LMDShellFolder1.ActiveFolder.Refresh;
    LMDShellFolder2.ActiveFolder.Refresh;

    LMDShellList1.RefreshData;
    LMDShellList2.RefreshData;

    // Die LMD-Shell uebernimmt Eintraege teilweise erst nach dem Refresh
    // ueber Nachrichten. Erst diese abarbeiten, dann die fertigen Listen filtern.
    Application.ProcessMessages;



    // Vollstaendige Tree-Aktualisierung nach dem Optionswechsel.
    LMDShellTree1.Refresh;
    LMDShellTree2.Refresh;
    Application.ProcessMessages;

    SB_Left;
    SB_Right;
  finally
    LMDShellTree1.Perform(WM_SETREDRAW, 1, 0);
    LMDShellTree2.Perform(WM_SETREDRAW, 1, 0);
    LMDShellList1.Perform(WM_SETREDRAW, 1, 0);
    LMDShellList2.Perform(WM_SETREDRAW, 1, 0);

    LMDShellTree1.Invalidate;
    LMDShellTree2.Invalidate;
    LMDShellList1.Invalidate;
    LMDShellList2.Invalidate;

    LMDShellTree1.Update;
    LMDShellTree2.Update;
    LMDShellList1.Update;
    LMDShellList2.Update;
  end;
end;

procedure TFreePDF64_Form.TatsaechlicheNamen1Click(Sender: TObject);
var
  Ini: TIniFile;
  NewValue: Boolean;
begin
  NewValue := not TatsaechlicheNamen1.Checked;
  Ini := TIniFile.Create(IncludeTrailingBackslash(ExtractFilePath(Application.ExeName)) + 'FreePDF64.ini');
  try
    Ini.WriteBool('Folder', 'ActualNames', NewValue);
    TatsaechlicheNamen1.Checked := NewValue;
  finally
    Ini.Free;
  end;

  MessageDlgCenter('Diese Einstellung wird automatisch in der FreePDF64.ini' + #13 +
                   'gespeichert und beim nächsten Programmstart übernommen.',
                    mtInformation, [mbOK]);
end;

// Aufruf der Github-Release-Seite von FreePDF64
procedure TFreePDF64_Form.AbfrageaufeinneuesUpdate1Click(Sender: TObject);
var
  Datum: String;
begin
  Datum := '24.12.2026';
  Delete(Datum, 11, 9); // Entfernt die letzten 9 Zeichen
  if MessageDlgCenter('Aktuell genutzt wird:' + ' Version ' +
    LMDVersionInfo1.ProductVersion + ' - 64 bit (' + Datum + ')' +
    #13 + #13 +
    'Mit Klick auf [ Ja ] geht es weiter zur FreePDF64-Releaseseite!',
    mtInformation, [mbYes, mbNo]) = mrYes then
    ShellExecute(Application.Handle, 'open',
      PChar('https://github.com/FreePDF64/FreePDF64/releases'), NIL, NIL,
      SW_NORMAL);
end;

// Wasserzeichen...
procedure TFreePDF64_Form.Wasserzeichen1Click(Sender: TObject);
begin
  WZSTTB.Click;
end;

procedure TFreePDF64_Form.ZiellabelClick(Sender: TObject);
begin
  ParentNavigate(LMDShellList2);
end;

// Abfrage auf :: am Anfang von LMDShellFolder.ActiveFolder.DisplayName
function StartsWithColons(const AText: string): Boolean;
begin
  Result := (Length(AText) > 0) and (AText[1] = ':') and (AText[2] = ':');
end;

procedure TFreePDF64_Form.LMDShellTree2Change(Sender: TObject; Node: TTreeNode);
begin
  // JPEG-Fenster schließen
  if Image2.Visible then
  begin
    Image2.Visible := False;
    Image2.Picture := NIL;
    LMDShellList1.Visible := True;
  end;
end;

procedure TFreePDF64_Form.LMDShellTree2Click(Sender: TObject);
begin
  FavClose;
  LMDShellList2.SetFocus;
end;

procedure TFreePDF64_Form.ShellListEditing(Sender: TObject; Item: TListItem;
  var AllowEdit: Boolean);
begin
  AllowEdit := False;
end;

procedure TFreePDF64_Form.LMDShellTree1Editing(Sender: TObject; Node: TTreeNode;
  var AllowEdit: Boolean);
begin
  AllowEdit := False;
end;

procedure TFreePDF64_Form.LMDShellTree2Editing(Sender: TObject; Node: TTreeNode;
  var AllowEdit: Boolean);
begin
  AllowEdit := False;
end;

procedure TFreePDF64_Form.BackBtnClick(Sender: TObject);
begin
  if not FormLoaded or TransferUIActive or not (FActiveListSide in [1,2]) then Exit;
  if Assigned(FZipViews[FActiveListSide]) then Exit;
  FavClose;
  if FActiveListSide = 1 then
    LMDShellFolder1.GoBack(-1)
  else
    LMDShellFolder2.GoBack(-1);
end;

procedure TFreePDF64_Form.FwdBtnClick(Sender: TObject);
begin
  if not FormLoaded or TransferUIActive or not (FActiveListSide in [1,2]) then Exit;
  if Assigned(FZipViews[FActiveListSide]) then Exit;
  FavClose;
  if FActiveListSide = 1 then
    LMDShellFolder1.GoForward(-1)
  else
    LMDShellFolder2.GoForward(-1);
end;

procedure TFreePDF64_Form.Beenden2Click(Sender: TObject);
begin
  Exit1.Click;
end;

procedure TFreePDF64_Form.FolderBtnClick(Sender: TObject);
begin
  FavClose;
  ShowFolders1.Click;
end;

// Wird für "Send To..." benötigt
function GetFileListDataObject(const Directory: string; Files: TStrings)
  : IDataObject;
type
  PArrayOfPItemIDList = ^TArrayOfPItemIDList;
  TArrayOfPItemIDList = Array [0 .. 0] of PItemIDList;
var
  Malloc: IMalloc;
  Root: IShellFolder;
  FolderPidl: PItemIDList;
  Folder: IShellFolder;
  p: PArrayOfPItemIDList;
  chEaten: ULONG;
  dwAttributes: ULONG;
  FileCount: Integer;
  I: Integer;
begin
  Result := NIL;
  if Files.Count = 0 then
    Exit;
  OleCheck(SHGetMalloc(Malloc));
  OleCheck(SHGetDesktopFolder(Root));
  OleCheck(Root.ParseDisplayName(0, NIL, PWideChar(WideString(Directory)),
    chEaten, FolderPidl, dwAttributes));
  try
    OleCheck(Root.BindToObject(FolderPidl, NIL, IShellFolder, Pointer(Folder)));
    FileCount := Files.Count;
    p := AllocMem(SizeOf(PItemIDList) * FileCount);
    try
      for I := 0 to FileCount - 1 do
      begin
        OleCheck(Folder.ParseDisplayName(0, NIL, PWideChar(WideString(Files[I])
          ), chEaten, p^[I], dwAttributes));
      end;
      OleCheck(Folder.GetUIObjectOf(0, FileCount, p^[0], IDataObject, NIL,
        Pointer(Result)));
    finally
      for I := 0 to FileCount - 1 do
      begin
        // if p^[i] &lt;&gt; nil then
        if p^[I] <> NIL then
          Malloc.Free(p^[I]);
      end;
      FreeMem(p);
    end;
  finally
    Malloc.Free(FolderPidl);
  end;
end;

// Senden an... es wird die Microsoft-Funktion "Send To…" simuliert
procedure TFreePDF64_Form.Sendenan1Click(Sender: TObject);
var
  SelFileList: TStrings;
  DataObject: IDataObject;
  Effect, I: Integer;
  CLSID_SendMail: TGUID;
  DT: IDropTarget;
  p: TPoint;
  F: TextFile;
  m: Array [0 .. 255] of String;
begin
  FavClose;

  // Was war die letzte aktive Komponente?
  if wcActive.Name = 'LMDShellList1' then
    LMDShellList1.SetFocus
  else if wcActive.Name = 'LMDShellList2' then
    LMDShellList2.SetFocus;

  if (LMDShellList1.Focused and (LMDShellList1.SelCount = 0)) or
    (LMDShellList2.Focused and (LMDShellList2.SelCount = 0)) then
  begin
    MessageDlgCenter
      ('Markierte Datei(en) versenden: Bitte Datei(en) auswählen!',
      mtInformation, [mbOk]);
    Exit;
  end;

  Memo1.Lines.Clear;

  CLSID_SendMail := StringToGUID('{9E56BE60-C50F-11CF-9A2C-00A0C90A90CE}');
  // Wenn eine Datei ausgewählt ist, dann...
  if LMDShellList1.Focused and (LMDShellList1.SelCount > 0) then
    with LMDShellList1 do
    begin
      SelFileList := TStringList.Create;
      try
        SelFileList.Capacity := SelCount;
        for I := 0 to SelCount - 1 do
        begin
          SelFileList.Add(ExtractFileName(SelectedItems[I].PathName));
          m[I] := ExtractFileName(SelectedItems[I].PathName);
          AppendMemoText('Senden folgender Datei(en): '
            + IncludeTrailingBackslash(LMDShellFolder1.ActiveFolder.PathName) +
            SelectedItems[I].DisplayName + #13);
        end;
        DataObject := GetFileListDataObject
          (LMDShellFolder1.ActiveFolder.PathName, SelFileList);
      finally
        SelFileList.Free;
      end;
      Effect := DROPEFFECT_NONE;
      CoCreateInstance(CLSID_SendMail, NIL, CLSCTX_ALL, IDropTarget, DT);
      DT.DragEnter(DataObject, MK_LBUTTON, p, Effect);
      DT.Drop(DataObject, MK_LBUTTON, p, Effect);
    end;

  if LMDShellList2.Focused and (LMDShellList2.SelCount > 0) then
    with LMDShellList2 do
    begin
      SelFileList := TStringList.Create;
      try
        SelFileList.Capacity := SelCount;
        for I := 0 to SelCount - 1 do
        begin
          SelFileList.Add(ExtractFileName(SelectedItems[I].PathName));
          m[I] := ExtractFileName(SelectedItems[I].PathName);
          AppendMemoText('Senden folgender Datei(en): '
            + IncludeTrailingBackslash(LMDShellFolder2.ActiveFolder.PathName) +
            SelectedItems[I].DisplayName + #13);
        end;
        DataObject := GetFileListDataObject
          (LMDShellFolder2.ActiveFolder.PathName, SelFileList);
      finally
        SelFileList.Free;
      end;
      Effect := DROPEFFECT_NONE;
      CoCreateInstance(CLSID_SendMail, NIL, CLSCTX_ALL, IDropTarget, DT);
      DT.DragEnter(DataObject, MK_LBUTTON, p, Effect);
      DT.Drop(DataObject, MK_LBUTTON, p, Effect);
    end;

  // FreePDF64Log.txt
  if Logdatei.Checked then
  begin
    // Logdatei (FreePDF64Log.txt) öffnen/beschreiben etc.
    AssignFile(F, PChar(ExtractFilePath(Application.ExeName) +
      'FreePDF64Log.txt'));
    try
      Append(F);
    except
      Rewrite(F)
    end;
    if LMDShellList1.Focused and (LMDShellList1.SelCount > 0) then
    begin
      for I := 0 to LMDShellList1.SelCount - 1 do
      begin
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' ==========> SENDEN VON: ' + IncludeTrailingBackslash
          (LMDShellFolder1.ActiveFolder.PathName) + m[I]));
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' -           Dateigröße: ' + FormatByteString
          (MyFileSize(LMDShellList1.SelectedItems[I].PathName))));
      end;
      Closefile(F)
    end
    else if LMDShellList2.Focused and (LMDShellList2.SelCount > 0) then
    begin
      for I := 0 to LMDShellList2.SelCount - 1 do
      begin
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' ==========> SENDEN VON: ' + IncludeTrailingBackslash
          (LMDShellFolder2.ActiveFolder.PathName) + m[I]));
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' -           Dateigröße: ' + FormatByteString
          (MyFileSize(LMDShellList2.SelectedItems[I].PathName))));
      end;
      Closefile(F);
    end;
  end;
end;

// Ausgeblendete Bäume nicht an jedem Verzeichniswechsel beteiligen.
procedure TFreePDF64_Form.UpdateTreeFolderLinks;
begin
  if LMDShellTree1.Visible and Panel_Left.Visible then
  begin
    if LMDShellTree1.Folder <> LMDShellFolder1 then
      LMDShellTree1.Folder := LMDShellFolder1;
  end
  else if Assigned(LMDShellTree1.Folder) then
    LMDShellTree1.Folder := nil;
  if LMDShellTree2.Visible and Panel_Right.Visible then
  begin
    if LMDShellTree2.Folder <> LMDShellFolder2 then
      LMDShellTree2.Folder := LMDShellFolder2;
  end
  else if Assigned(LMDShellTree2.Folder) then
    LMDShellTree2.Folder := nil;
end;

// Baumansichten durchschalten
procedure TFreePDF64_Form.ShowFolders1Click(Sender: TObject);
begin
  FavClose;

  // Rechter Panel gleich linker Panel
  Panel_Right.Width := Panel_Left.Width;

  // Beide Baumansichten nicht sichtbar? Dann linke Baumansicht einschalten
  if not LMDShellTree1.Visible and not LMDShellTree2.Visible then
  begin
    LMDShellTree1.Visible := True;
    Splitter1.Visible := True;
    Panel_Left.Visible := True;
    Panel2.Visible := True;
    Splitter4.Visible := False;
    Panel_Right.Visible := False;
    Panel3.Visible := False;
    Baum := 1;
  end
  else
    // Linke Baumansicht sichtbar? Dann beide Baumansichten einschalten
    if LMDShellTree1.Visible and not LMDShellTree2.Visible then
    begin
      LMDShellTree1.Visible := True;
      LMDShellTree2.Visible := True;
      Splitter1.Visible := True;
      Splitter4.Visible := True;
      Panel_Left.Visible := True;
      Panel_Right.Visible := True;
      Panel2.Visible := True;
      Panel3.Visible := True;
      Baum := 2;
    end
    else
      // Beide Baumansichten sichtbar? Dann beide Baumansichten abschalten
      if LMDShellTree1.Visible and LMDShellTree2.Visible then
      begin
        LMDShellTree1.Visible := False;
        LMDShellTree2.Visible := False;
        Splitter1.Visible := False;
        Splitter4.Visible := False;
        Panel_Left.Visible := False;
        Panel_Right.Visible := False;
        Panel2.Visible := False;
        Panel3.Visible := False;
        Baum := 3;
      end;
  UpdateTreeFolderLinks;
end;

// Favoritenliste schließen!
procedure TFreePDF64_Form.FavClose;
begin
  HideFavoritePopup(1);
  HideFavoritePopup(2);
end;

// Alle wichtigen Einstellungen in die FreePDF64.ini abspeichern...
procedure TFreePDF64_Form.SaveCounter;
var
  IniDat: TIniFile;
begin
  // Viewer-Prozesse haben eine eigene (ggf. veraltete) Counter-Kopie.
  // Ausschliesslich das Hauptprogramm darf [Start] Counter schreiben.
  if FindCmdLineSwitch('viewer-independent', ['-'], True) or
     FindCmdLineSwitch('viewer-empty', ['-'], True) then
    Exit;

  IniDat := TIniFile.Create(ExtractFilePath(Application.ExeName) +
    'FreePDF64.ini');
  try
    IniDat.WriteInteger('Start', 'Counter', Counter);
  finally
    IniDat.Free;
  end;
end;

procedure TFreePDF64_Form.AllesSpeichern;
var
  I: Integer;
  IniDat: TIniFile;
  IniFile: String;

  function PersistentPath(Side: Integer; const Current, Previous: string): string;
  var J: Integer; Candidate: string;
  begin
    if not IsZipTempPath(Current) then Exit(Current);
    if Assigned(FFolderTabPaths[Side]) then
      for J := 0 to FFolderTabPaths[Side].Count-1 do
      begin
        Candidate := FFolderTabPaths[Side][J];
        if (Candidate <> '') and not IsZipTempPath(Candidate) and
           DirectoryExists(Candidate) then Exit(Candidate);
      end;
    Result := SafeSavedFolder(IniDat, Side, Previous, StableStartupFolder);
  end;
begin
  // Eigenstaendige Viewer duerfen die Hauptprogramm-Einstellungen nicht
  // mit veralteten Werten ueberschreiben (insbesondere [Start] Counter).
  if FindCmdLineSwitch('viewer-independent', ['-'], True) or
     FindCmdLineSwitch('viewer-empty', ['-'], True) then
    Exit;

  IniFile := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
  IniDat := TIniFile.Create(IniFile);
  // Speichere beim Beenden des Programmes wichtige Daten in die 'FreePDF64.ini'
  with IniDat do
  begin
    WriteInteger('Position', 'Left', FreePDF64_Form.Left);
    WriteInteger('Position', 'Top', FreePDF64_Form.Top);
    WriteInteger('Position', 'Width', FreePDF64_Form.Width);
    WriteInteger('Position', 'Height', FreePDF64_Form.Height);
    WriteInteger('Position', 'Left Tree Width', Panel_Left.Width);
    WriteInteger('Position', 'Right Panel Width', PanelR.Width);
    if FBottomCollapsed then
      WriteInteger('Position', 'Memo Panel Height', FBottomSavedHeight)
    else if FBottomPreviewActive then
      WriteInteger('Position', 'Memo Panel Height', FBottomPreviewHeight)
    else
      WriteInteger('Position', 'Memo Panel Height', PDFPanel.Height);
    WriteBool('Position', 'Bottom Collapsed', FBottomCollapsed);
    WriteInteger('Position', 'Memo Font Size', Memo1.Font.Size);
    A_S := IncludeTrailingBackslash(PersistentPath(1,
      LMDShellFolder1.ActiveFolder.PathName, ReadString('Folder', 'Left', A_S)));
    B_Z := IncludeTrailingBackslash(PersistentPath(2,
      LMDShellFolder2.ActiveFolder.PathName, ReadString('Folder', 'Target', B_Z)));
    SaveFolderTabs(IniDat);
    WriteBool('Folder', 'MultiLineTabs', FFolderTabsMultiLine);
    WriteString('Folder', 'Left', A_S);
    WriteString('Folder', 'Target', B_Z);
    WriteBool('Folder', 'Gridlines', LMDShellList1.GridLines);
    WriteBool('Folder', 'Gridlines', LMDShellList2.GridLines);
    WriteBool('Folder', 'ResizeEqual', ResizeEqual.Checked);
    WriteBool('Folder', 'ShowHidden', VersteckteDateienanzeigen1.Checked);
    WriteBool('Folder', 'ShowSystemFiles', Systemdateienanzeigen1.Checked);
    WriteBool('Folder', 'ActualNames', TatsaechlicheNamen1.Checked);
    // Counter wird separat mit SaveCounter gesichert.
    WriteInteger('Start', 'ActiveList', FActiveListSide);
    WriteInteger('Start', 'Sort ColumnL', FSortColumn);
    WriteInteger('Start', 'Sort ColumnR', FSortColumn2);
    WriteBool('Start', 'SortDir ColumnL', FSortAscending);
    WriteBool('Start', 'SortDir ColumnR', FSortAscending2);

    WriteBool('Start', 'Logdatei', Logdatei.Checked);
    DeleteKey('Start', 'Rename by double-clicking');
    WriteBool('Start', 'ShowNetworkShares Button', ShowNetworkShares.Checked);
    WriteInteger('Start', 'ShowFolders', Baum);
    WriteBool('Start', 'System Tray', InDenTray.Checked);
    WriteBool('Start', 'System Tray/Taskbar', Systray_Taskleiste.Checked);
    WriteBool('Start', 'Splashscreen', Splash1.Checked);
    WriteBool('Start', 'Minimize', KlickaufX.Checked);
    WriteBool('Start', 'Autostart', Autostart.Checked);
    WriteBool('Start', 'Create with DoubleClick', DoppelK.Checked);
    WriteBool('Start', 'Format selection based on ext.', AutoFormat.Checked);
    WriteBool('Start', 'Create Formatfolder', Formatverz.Checked);
    WriteBool('Start', 'Create Formatfolder with Date',
      Formatverz_Date.Checked);
    WriteBool('Start', 'Create Formatfolder only Date',
      Formatverz_OnlyDate.Checked);
    WriteString('Start', 'Watermark/Stamp', Wasserzeichen_Form.Edit1.Text);
    WriteBool('Start', 'Watermark bg', Wasserzeichen_Form.bgWatermark.Checked);
    WriteBool('Start', 'Stamp fg', Wasserzeichen_Form.vgStamp.Checked);
    // Linke, rechte Column-Breite schreiben
    WriteInteger('Start', 'ColumnsL Width1', SendMessage(LMDShellList1.Handle, LVM_GETCOLUMNWIDTH, 1, 0));
    WriteInteger('Start', 'ColumnsL Width2', SendMessage(LMDShellList1.Handle, LVM_GETCOLUMNWIDTH, 2, 0));
    WriteInteger('Start', 'ColumnsL Width3', SendMessage(LMDShellList1.Handle, LVM_GETCOLUMNWIDTH, 3, 0));
    WriteInteger('Start', 'ColumnsL Width4', MulDiv(SendMessage(LMDShellList1.Handle, LVM_GETCOLUMNWIDTH, 4, 0), 96, LMDShellList1.CurrentPPI));
    WriteInteger('Start', 'ColumnsR Width1', SendMessage(LMDShellList2.Handle, LVM_GETCOLUMNWIDTH, 1, 0));
    WriteInteger('Start', 'ColumnsR Width2', SendMessage(LMDShellList2.Handle, LVM_GETCOLUMNWIDTH, 2, 0));
    WriteInteger('Start', 'ColumnsR Width3', SendMessage(LMDShellList2.Handle, LVM_GETCOLUMNWIDTH, 3, 0));
    WriteInteger('Start', 'ColumnsR Width4', MulDiv(SendMessage(LMDShellList2.Handle, LVM_GETCOLUMNWIDTH, 4, 0), 96, LMDShellList2.CurrentPPI));
  end;
  // Speicher wird wieder freigeben
  IniDat.Free;
end;

procedure TFreePDF64_Form.Speichern1Click(Sender: TObject);
begin
  if FileExists(IncludeTrailingBackslash(ExtractFilePath(Application.ExeName)) +
    'FreePDF64.ini') then
    if MessageDlgCenter('Alle Einstellungen speichern?' + #13 + #13 +
      'Gespeichert wird alles, außer den Favoriten und der History!' + #13
      + 'Diese werden automatisch beim Beenden von FreePDF64 gespeichert.',
      mtInformation, [mbYes, mbNo]) = mrYes then
      AllesSpeichern;
end;

// Gespeichert wird nur die Position des Fensters
procedure TFreePDF64_Form.Positionspeichern1Click(Sender: TObject);
var
  IniDat: TIniFile;
  IniFile: String;
begin
  if MessageDlgCenter('Nur Fensterposition speichern?', mtInformation, [mbYes, mbNo]
    ) = mrYes then
  begin
    IniFile := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
    IniDat := TIniFile.Create(IniFile);
    // Speichere beim Beenden des Programmes wichtige Daten in die 'FreePDF64.ini'
    with IniDat do
    begin
      WriteInteger('Position', 'Left', FreePDF64_Form.Left);
      WriteInteger('Position', 'Top', FreePDF64_Form.Top);
    end;
    // Speicher wird wieder freigeben
    IniDat.Free;
  end;
end;

procedure TFreePDF64_Form.StartBoxClick(Sender: TObject);
begin
  if not FormLoaded or TransferUIActive or (Application.ModalLevel > 0) then Exit;
  if not Visible or (WindowState = wsMinimized) or IsIconic(Handle) then
    RestoreMainWindow(False);
  FavClose;
  ToggleStartBox(Self, StartBoxBtn);
end;

// Windows-Eigenschaften (Toolbar, Menü, Alt+Eingabetaste).
procedure TFreePDF64_Form.PropertiesBtnClick(Sender: TObject);
var L: TLMDShellList; Info: TShellExecuteInfo; Archive: string;
begin
  if not FormLoaded or TransferUIActive or not (FActiveListSide in [1,2]) then Exit;
  if Assigned(FZipViews[FActiveListSide]) then
  begin
    FavClose;
    Archive := FZipViews[FActiveListSide].ArchivePath;
    ZeroMemory(@Info, SizeOf(Info));
    Info.cbSize := SizeOf(Info);
    Info.Wnd := Handle;
    Info.fMask := SEE_MASK_INVOKEIDLIST or SEE_MASK_FLAG_NO_UI;
    Info.lpVerb := 'properties';
    Info.lpFile := PChar(Archive);
    Info.nShow := SW_SHOWNORMAL;
    if not ShellExecuteEx(@Info) then
      MessageDlgCenter('Archiveigenschaften konnten nicht geöffnet werden: ' +
        SysErrorMessage(GetLastError), mtWarning, [mbOK]);
    Exit;
  end;
  if FActiveListSide = 1 then L := LMDShellList1 else L := LMDShellList2;
  if L.IsEditing or not Assigned(L.Selected) or
     (L.Selected.Caption = '..') or not Assigned(L.SelectedItem) then Exit;
  FavClose;
  if L.CanFocus then L.SetFocus;
  if L.Focused then L.ShowProperties;
end;

procedure TFreePDF64_Form.PrüfBtnClick(Sender: TObject);
begin
  PDFFuehrerscheinClick(Sender);
end;

procedure TFreePDF64_Form.QuelllabelClick(Sender: TObject);
begin
  ParentNavigate(LMDShellList1);
end;

procedure TFreePDF64_Form.QuelllabelMouseEnter(Sender: TObject);
begin
  if Assigned(FZipViews[1]) then
    ZipPathChanged(FZipViews[1])
  else
    Quelllabel.Hint := IncludeTrailingBackslash(LMDShellFolder1.ActiveFolder.PathName);
end;

procedure TFreePDF64_Form.ZiellabelMouseEnter(Sender: TObject);
begin
  if Assigned(FZipViews[2]) then
    ZipPathChanged(FZipViews[2])
  else
    Ziellabel.Hint := IncludeTrailingBackslash(LMDShellFolder2.ActiveFolder.PathName);
end;

function PDFCreationSelectionCount(AList: TLMDShellList): Integer;
begin
  Result := Integer(SendMessage(AList.Handle, LVM_GETSELECTEDCOUNT, 0, 0));
  // Der Elternordner steht stets an Index 0; keine Bereichsauswahl durchlaufen.
  if (Result > 0) and (AList.Items.Count > 0) and
     ((ListView_GetItemState(AList.Handle, 0, LVIS_SELECTED) and LVIS_SELECTED) <> 0) and
     (AList.Items[0].Caption = '..') then Dec(Result);
end;

procedure CenterSearchListItem(AList: TLMDShellList; AIndex: Integer);
var
  R: TRect;
  TopIndex, PageCount, TargetTop: Integer;
begin
  if not AList.HandleAllocated or (AIndex < 0) then Exit;
  SendMessage(AList.Handle, LVM_ENSUREVISIBLE, AIndex, 0);
  PageCount := Integer(SendMessage(AList.Handle, LVM_GETCOUNTPERPAGE, 0, 0));
  if PageCount <= 1 then Exit;
  TopIndex := Integer(SendMessage(AList.Handle, LVM_GETTOPINDEX, 0, 0));
  TargetTop := AIndex - PageCount div 2;
  if TargetTop < 0 then TargetTop := 0;
  R := Default(TRect);
  R.Left := LVIR_BOUNDS;
  if SendMessage(AList.Handle, LVM_GETITEMRECT, AIndex, LPARAM(@R)) <> 0 then
    if R.Bottom > R.Top then
      SendMessage(AList.Handle, LVM_SCROLL, 0,
        (TargetTop - TopIndex) * (R.Bottom - R.Top));
end;

function TFreePDF64_Form.GoToSearchResult(const APath: string; ASide: Integer): Boolean;
var
  Side, I: Integer;
  L: TLMDShellList;
  Folder: TLMDShellFolder;
  Target, ParentPath, Child: string;
  function FindTarget: Integer;
  var J: Integer;
  begin
    Result := -1;
    for J := 0 to L.Items.Count - 1 do
      if SameText(L.Items[J].Caption, Child) then
        Exit(J);
  end;
begin
  Result := False;
  Target := ExcludeTrailingPathDelimiter(APath);
  ParentPath := ExtractFilePath(Target);
  Child := ExtractFileName(Target);
  if (Child = '') or not DirectoryExists(ParentPath) then Exit;
  Side := ASide;
  if not (Side in [1,2]) then Side := FActiveListSide;
  if Side = 2 then
  begin
    L := LMDShellList2;
    Folder := LMDShellFolder2;
  end
  else
  begin
    Side := 1;
    L := LMDShellList1;
    Folder := LMDShellFolder1;
  end;
  ZipClosePane(Side, False);
  Suche_ItemAnzeigen := True;
  try
    Folder.ChDir(ParentPath);
    if not Assigned(Folder.ActiveFolder) then Exit;
    if not SameText(ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName),
      ExcludeTrailingPathDelimiter(ParentPath)) then Exit;
    I := FindTarget;
    // Nur bei fehlendem Treffer die Liste synchron neu einlesen.
    if I < 0 then
    begin
      Suche_ItemAnzeigen := True;
      Inc(FRefreshDepth);
      try
        L.RefreshData;
      finally
        Dec(FRefreshDepth);
      end;
      I := FindTarget;
    end;
    ClearMarkedItems(L, Side);
    if L.CanFocus then L.SetFocus;
    if I >= 0 then
    begin
      L.ItemIndex := I;
      L.Selected := L.Items[I];
      L.Items[I].Focused := True;
      L.Items[I].MakeVisible(False);
    end;
    // Nach der verzögerten Gruppierung die Auswahl erneut sicherstellen.
    FReturnChild[Side] := Child;
    FReturnDisplay[Side] := '';
    FCenterSearchResult[Side] := True;
    FStatusUpdateSides := FStatusUpdateSides or Side;
    PostMessage(Handle, WM_APP + 173, Side, 0);
    L.Invalidate;
    Result := True; // Verzeichnis geöffnet; ggf. nachgelagerte Auswahl
  finally
    Suche_ItemAnzeigen := False;
  end;
end;

procedure TFreePDF64_Form.RefreshTransferList(AList: TLMDShellList);
var
  Side: Integer;
  FolderPath: string;
begin
  if (FRefreshDepth <> 0) or not Assigned(AList) then Exit;
  if AList = LMDShellList1 then Side := 1 else Side := 2;

  // Keine synchrone Vollaktualisierung der TLMDShellList nach einem
  // Datei-Transfer: RefreshData liest bei grossen Verzeichnissen alle
  // Shell-Eintraege erneut im UI-Thread ein und blockiert dadurch das Fenster.
  // Stattdessen die Windows-Shell asynchron ueber den geaenderten Ordner
  // informieren. ObserveChanges der zugeordneten LMDShellFolder-Komponente
  // verarbeitet die Benachrichtigung und aktualisiert die sichtbare Liste.
  FolderPath := '';
  if Side = 1 then
  begin
    if Assigned(LMDShellFolder1.ActiveFolder) then
      FolderPath := LMDShellFolder1.ActiveFolder.PathName;
  end
  else
  begin
    if Assigned(LMDShellFolder2.ActiveFolder) then
      FolderPath := LMDShellFolder2.ActiveFolder.PathName;
  end;

  if (FolderPath <> '') and DirectoryExists(FolderPath) then
  begin
    SHChangeNotify(SHCNE_UPDATEDIR, SHCNF_PATHW or SHCNF_FLUSHNOWAIT,
      PWideChar(FolderPath), nil);

  end
  else
  begin
    // Nur fuer nicht mehr aufloesbare/virtuelle Ordner bleibt der
    // bisherige Aktualisierungspfad als Rueckfall erhalten.
    Inc(FRefreshDepth);
    try
      AList.RefreshData;
    finally
      Dec(FRefreshDepth);
    end;

  end;

  FStatusUpdateSides := FStatusUpdateSides and not Side;
  if Side = 1 then SB_Left else SB_Right;
  if Side = 1 then
    PDF_Erstellung.Caption := 'Markiert: ' + IntToStr(PDFCreationSelectionCount(AList)) + ' => Erstellung starten!';
end;

// Nach erfolgreicher Aktualisierung sind nachgelieferte LMD-Nachrichten
// redundant, solange Pfad, Fenster und tatsaechliche Dateimetadaten gleich sind.
procedure TFreePDF64_Form.RememberZipSync(ASide: Integer; const Path, Stamp: string);
var L: TLMDShellList; Current: string;
begin
  FZipSyncUntil[ASide] := 0;
  FZipSyncStamp[ASide] := '';
  if (Stamp = '') or not ReadZipSyncStamp(Path, Current) or (Current <> Stamp) then Exit;
  if ASide = 1 then L := LMDShellList1 else L := LMDShellList2;
  if not L.HandleAllocated then Exit;
  FZipSyncPath[ASide] := ExcludeTrailingPathDelimiter(Path);
  FZipSyncStamp[ASide] := Stamp;
  FZipSyncHandle[ASide] := L.Handle;
  FZipSyncUntil[ASide] := GetTickCount64 + 12000;
end;

function TFreePDF64_Form.ZipSyncCurrent(ASide: Integer): Boolean;
var L: TLMDShellList; D: TLMDShellFolder;
begin
  Result := False;
  if FZipSyncUntil[ASide] = 0 then Exit;
  if ASide = 1 then begin L := LMDShellList1; D := LMDShellFolder1; end
  else begin L := LMDShellList2; D := LMDShellFolder2; end;
  if (GetTickCount64 <= FZipSyncUntil[ASide]) and L.HandleAllocated and
     (L.Handle = FZipSyncHandle[ASide]) and Assigned(D.ActiveFolder) then
    Result := SameText(ExcludeTrailingPathDelimiter(D.ActiveFolder.PathName), FZipSyncPath[ASide]);
  if not Result then
  begin
    FZipSyncUntil[ASide] := 0;
    FZipSyncStamp[ASide] := '';
  end;
end;

function TFreePDF64_Form.IgnoreZipSyncNotification(ASide: Integer; AMessage: Cardinal): Boolean;
var Current: string;
begin
  Result := False;
  if AMessage <> $289E then Exit; // dieselbe LMD-Nachricht wie beim Transfer-ShellGuard
  if not ZipSyncCurrent(ASide) then Exit;
  if ReadZipSyncStamp(FZipSyncPath[ASide], Current) and (Current = FZipSyncStamp[ASide]) then
    Result := True
  else
  begin
    FZipSyncUntil[ASide] := 0;
    FZipSyncStamp[ASide] := '';
  end;
end;

// Gezielte Shell-Aktualisierung: nur die bearbeiteten Zielpfade neu
// aufloesen. Die vorhandenen LMD-Cache-Methoden verwalten deren Lebensdauer.
procedure TFreePDF64_Form.RefreshZipCopyTarget(AList: TLMDShellList;
  AFolder: TLMDShellFolder; const Dest: string; Targets: TStrings);
var
  Side, SortCol, I: Integer;
  CreateDeadline: UInt64;
  Ctx: TRttiContext;
  BeforePaths, AfterPaths, ChangedPaths: TDictionary<string, Byte>;
  P, FocusName, SyncStamp: string;
  CountMsg: TMessage;
  IsVisible, Success, Ascending: Boolean;
  State: TLVItem;
  SelectedNames: TDictionary<string, Byte>;
  function ReadCache(Paths: TDictionary<string, Byte>): Boolean;
  var F: TRttiField; Cache, Obj: TObject; Raw: TList;
      J: Integer; Item: TLMDCustomShellItem; Key: string;
  begin
    Result := False;
    Paths.Clear;
    F := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
    if F = nil then Exit;
    Cache := F.GetValue(AList).AsObject;
    if Cache = nil then Exit;
    F := Ctx.GetType(Cache.ClassType).GetField('FList');
    if F = nil then Exit;
    Obj := F.GetValue(Cache).AsObject;
    if not (Obj is TList) then Exit;
    Raw := TList(Obj);
    if Raw.Count <> AList.Items.Count then Exit;
    for J := 0 to Raw.Count - 1 do
    begin
      if not (TObject(Raw[J]) is TLMDCustomShellItem) then Exit;
      Item := TLMDCustomShellItem(Raw[J]);
      if Item.DisplayName = '..' then Continue;
      Key := LowerCase(ExcludeTrailingPathDelimiter(Item.PathName));
      if (Key = '') or Paths.ContainsKey(Key) then Exit;
      Paths.Add(Key, 0);
    end;
    Result := True;
  end;
  function ValidateCache: Boolean;
  var Key, Target: string; A: DWORD; WantVisible: Boolean;
  begin
    Result := False;
    if not ReadCache(AfterPaths) then Exit;
    for Key in BeforePaths.Keys do
      if not ChangedPaths.ContainsKey(Key) and not AfterPaths.ContainsKey(Key) then Exit;
    for Target in Targets do
    begin
      Key := LowerCase(ExcludeTrailingPathDelimiter(Target));
      A := GetFileAttributes(PChar(Target));
      WantVisible := (A <> INVALID_FILE_ATTRIBUTES);
      if WantVisible and not SystemFilesEnabled and ((A and FILE_ATTRIBUTE_SYSTEM) <> 0) then
        WantVisible := False;
      if WantVisible and not VersteckteDateienanzeigen1.Checked and ((A and FILE_ATTRIBUTE_HIDDEN) <> 0) then
        WantVisible := False;
      if AfterPaths.ContainsKey(Key) <> WantVisible then Exit;
    end;
    Result := True;
  end;
  function VisibleDetailsCurrent: Boolean;
  var J, First, Last: Integer; Target: string; Data: WIN32_FILE_ATTRIBUTE_DATA;
      DisplaySize, ActualSize: Int64; DisplayDate: TDateTime;
      LocalTime: TFileTime; UTCST, LocalST, LegacyST: TSystemTime; Row: TListItem;
      LocalDelta, UTCDelta, LegacyDelta: Double;
  begin
    Result := True;
    // Nur sichtbare Dateien pruefen; keine teuren Shell-Details fuer alle
    // virtuellen Eintraege materialisieren. Verdeckte Erweiterungen und
    // nicht numerische Shell-Angaben werden nicht als Fehler gewertet.
    First := Max(0, Integer(SendMessage(AList.Handle, LVM_GETTOPINDEX, 0, 0)));
    Last := Min(AList.Items.Count - 1, First +
      Integer(SendMessage(AList.Handle, LVM_GETCOUNTPERPAGE, 0, 0)));
    for J := First to Last do
    begin
      Row := AList.Items[J];
      Target := IncludeTrailingPathDelimiter(Dest) + Row.Caption;
      if not ChangedPaths.ContainsKey(LowerCase(Target)) then Continue;
      if not GetFileAttributesEx(PChar(Target), GetFileExInfoStandard, @Data) then Continue;
      if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then Continue;
      ActualSize := (Int64(Data.nFileSizeHigh) shl 32) or Data.nFileSizeLow;
      if Row.SubItems.Count > 0 then
        if TryStrToInt64(Trim(Row.SubItems[0]), DisplaySize) and
           not SameText(ExtractFileExt(Target), '.zip') then
          if DisplaySize <> ActualSize then Exit(False);
      if Row.SubItems.Count > 2 then
        if TryStrToDateTime(Row.SubItems[2], DisplayDate) and
           FileTimeToSystemTime(Data.ftLastWriteTime, UTCST) then
        begin
          // FILETIME ist UTC. FileTimeToLocalFileTime allein verwendet den
          // aktuellen Zeitzonen-/Sommerzeitoffset, nicht zwingend den Offset
          // am Dateidatum. Eine Sommerdatei im Winter kann deshalb um eine
          // Stunde abweichen. Die Anzeige selbst wird hier nicht veraendert.
          UTCDelta := Abs(DisplayDate - SystemTimeToDateTime(UTCST)) * 86400.0;
          LocalDelta := 1.0E20;
          if SystemTimeToTzSpecificLocalTime(nil, UTCST, LocalST) then
            LocalDelta := Abs(DisplayDate - SystemTimeToDateTime(LocalST)) * 86400.0;
          LegacyDelta := 1.0E20;
          if FileTimeToLocalFileTime(Data.ftLastWriteTime, LocalTime) and
             FileTimeToSystemTime(LocalTime, LegacyST) then
            LegacyDelta := Abs(DisplayDate - SystemTimeToDateTime(LegacyST)) * 86400.0;
          // Nur tatsaechlich berechnete Zeitdarstellungen akzeptieren; keine
          // pauschale Toleranz von einer Stunde. 61 s fuer Anzeige ohne Sekunden.
          if (LocalDelta > 61) and (UTCDelta > 61) and (LegacyDelta > 61) then
            Exit(False);
        end;
    end;
  end;
  function ApplyTargetChanges: Boolean;
  var
    Field: TRttiField;
    Cache, Obj: TObject;
    Raw: TList;
    M, InsertMethod, DeleteMethod: TRttiMethod;
    Params: TArray<TRttiParameter>;
    OldItems: TDictionary<string, TLMDCustomShellItem>;
    NewItems: TArray<TLMDCustomShellItem>;
    NewItem, OldItem: TLMDCustomShellItem;
    Target, Key: string;
    J, K, Index, PreviousCount: Integer;
    Attr: DWORD;
    Accept, OldFound: Boolean;
  begin
    Result := False;
    if not AList.HandleAllocated or
       ((GetWindowLong(AList.Handle, GWL_STYLE) and LVS_OWNERDATA) = 0) or
       not ReadCache(BeforePaths) then
      Exit;
    Field := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
    if Field = nil then Exit;
    Cache := Field.GetValue(AList).AsObject;
    if Cache = nil then Exit;
    Field := Ctx.GetType(Cache.ClassType).GetField('FList');
    if Field = nil then Exit;
    Obj := Field.GetValue(Cache).AsObject;
    if not (Obj is TList) then Exit;
    Raw := TList(Obj);
    if Raw.Count <> AList.Items.Count then Exit;
    // Nur kompatible LMD-Signaturen verwenden, keine Pointer-Loeschung direkt
    // in FList. Insert/Delete bleiben fuer die Besitzverwaltung zustaendig.
    InsertMethod := nil; DeleteMethod := nil;
    for M in Ctx.GetType(Cache.ClassType).GetMethods do
    begin
      if (M.Name <> 'Insert') and (M.Name <> 'Delete') then Continue;
      Params := M.GetParameters;
      if Length(Params) = 0 then Continue;
      if not Assigned(Params[0].ParamType) then Continue;
      if not SameText(Params[0].ParamType.Name, 'Integer') then Continue;
      if (M.Name = 'Insert') and (Length(Params) = 2) then
      begin
        if Assigned(Params[1].ParamType) and
           SameText(Params[1].ParamType.Name, 'TLMDCustomShellItem') then InsertMethod := M;
      end
      else if (M.Name = 'Delete') and (Length(Params) = 1) then DeleteMethod := M;
    end;
    if not Assigned(InsertMethod) or not Assigned(DeleteMethod) then
      Exit;
    OldItems := TDictionary<string, TLMDCustomShellItem>.Create;
    try
      for J := 0 to Raw.Count - 1 do
      begin
        OldItem := TLMDCustomShellItem(Raw[J]);
        if OldItem.DisplayName = '..' then Continue;
        OldItems.Add(LowerCase(ExcludeTrailingPathDelimiter(OldItem.PathName)), OldItem);
      end;
      SetLength(NewItems, Targets.Count);
      try
        // Erst alle Ersatzobjekte vorbereiten. Bei fehlgeschlagener Aufloesung
        // bleibt der bisherige Cache vollstaendig unangetastet.
        for J := 0 to Targets.Count - 1 do
        begin
          Target := ExcludeTrailingPathDelimiter(Targets[J]);
          Key := LowerCase(Target);
          if not SameText(ExcludeTrailingPathDelimiter(ExtractFilePath(Target)),
             ExcludeTrailingPathDelimiter(Dest)) then
            Exit;
          ChangedPaths.AddOrSetValue(Key, 0);
          Attr := GetFileAttributes(PChar(Target));
          if Attr = INVALID_FILE_ATTRIBUTES then
          begin
            if not (GetLastError in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND]) then
              Exit;
            Continue;
          end;
          if ((Attr and FILE_ATTRIBUTE_HIDDEN) <> 0) and not VersteckteDateienanzeigen1.Checked then Continue;
          if ((Attr and FILE_ATTRIBUTE_SYSTEM) <> 0) and not SystemFilesEnabled then Continue;
          NewItem := AFolder.CreateShellItem(Target);
          if NewItem = nil then Exit;
          // CreateShellItem muss ein eigenstaendiges Objekt liefern.
          if Raw.IndexOf(Pointer(NewItem)) >= 0 then
            Exit;
          for K := 0 to J - 1 do
            if NewItems[K] = NewItem then
              Exit;
          NewItems[J] := NewItem;
          if not SameText(ExcludeTrailingPathDelimiter(NewItem.PathName), Target) then
            Exit;
          Accept := True;
          if AList.Filtered then ApplyShellListFilter(AList, NewItem, Accept);
          if not Accept then FreeAndNil(NewItems[J]);
          if GetTickCount64 > CreateDeadline then Exit;
        end;
        for J := 0 to Targets.Count - 1 do
        begin
          Key := LowerCase(ExcludeTrailingPathDelimiter(Targets[J]));
          OldFound := OldItems.TryGetValue(Key, OldItem);
          if OldFound then
          begin
            Index := Raw.IndexOf(Pointer(OldItem));
            if Index < 0 then Exit;
          end
          else Index := Raw.Count;
          PreviousCount := Raw.Count;
          NewItem := NewItems[J];
          if Assigned(NewItem) then
          begin
            try
              InsertMethod.Invoke(Cache, [TValue.From<Integer>(Index),
                TValue.From<TLMDCustomShellItem>(NewItem)]);
            finally
              // Sobald der Cache das Objekt enthaelt, darf der lokale
              // Abschluss es auch bei einer Ausnahme nicht freigeben.
              if Raw.IndexOf(Pointer(NewItem)) >= 0 then NewItems[J] := nil;
            end;
            if (Raw.Count <> PreviousCount + 1) or (Raw[Index] <> Pointer(NewItem)) then
              Exit;
            if OldFound then Inc(Index);
          end;
          if OldFound then
          begin
            if Raw[Index] <> Pointer(OldItem) then
              Exit;
            PreviousCount := Raw.Count;
            DeleteMethod.Invoke(Cache, [TValue.From<Integer>(Index)]);
            if (Raw.Count <> PreviousCount - 1) or (Raw.IndexOf(Pointer(OldItem)) >= 0) then
              Exit;
          end;
        end;
        if AList.Items.Count <> Raw.Count then
          AList.Items.Count := Raw.Count;
        if AList.Items.Count <> Raw.Count then
          Exit;
        // LMD-Sortierung fuer alle Spalten, danach die bekannte Ordner-/Datei-
        // Gruppierung. Keine eigene Sortierung nach Dateimetadaten erfinden.
        if (SortCol >= 0) and (SortCol <= 4) and (SortCol < TShellListDragAccess(AList).Columns.Count) then
        begin
          AList.SortColumn(SortCol);
          if Ascending then AList.SortDirection := sdAscending
          else AList.SortDirection := sdDescending;
        end;
        CountMsg := Default(TMessage);
        ParentBeforeCount(AList, AFolder, CountMsg, True);
        if AList.Items.Count > 0 then
          SendMessage(AList.Handle, LVM_REDRAWITEMS, 0, AList.Items.Count - 1);
        if not ValidateCache then
          Exit;
        Result := VisibleDetailsCurrent;
      finally
        for J := 0 to High(NewItems) do NewItems[J].Free;
      end;
    finally OldItems.Free; end;
  end;
begin
  if not Assigned(AFolder.ActiveFolder) or
     not SameText(ExcludeTrailingPathDelimiter(AFolder.ActiveFolder.PathName),
       ExcludeTrailingPathDelimiter(Dest)) then Exit;
  if AList = LMDShellList1 then Side := 1 else Side := 2;
  if Side = 1 then begin SortCol := FSortColumn; Ascending := FSortAscending; end
  else begin SortCol := FSortColumn2; Ascending := FSortAscending2; end;
  FZipSyncUntil[Side] := 0;
  FZipSyncStamp[Side] := '';
  SyncStamp := '';
  ReadZipSyncStamp(ExcludeTrailingPathDelimiter(Dest), SyncStamp);
  BeforePaths := TDictionary<string, Byte>.Create;
  AfterPaths := TDictionary<string, Byte>.Create;
  ChangedPaths := TDictionary<string, Byte>.Create;
  SelectedNames := TDictionary<string, Byte>.Create;
  Ctx := TRttiContext.Create;
  Inc(FRefreshDepth);
  try
    FocusName := '';
    I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_SELECTED));
    while (I >= 0) and (I < AList.Items.Count) do
    begin
      SelectedNames.AddOrSetValue(AList.Items[I].Caption, 0);
      I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, I, LVNI_SELECTED));
    end;
    I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_FOCUSED));
    if (I >= 0) and (I < AList.Items.Count) then FocusName := AList.Items[I].Caption;
    IsVisible := AList.HandleAllocated and IsWindowVisible(AList.Handle);
    if IsVisible then SendMessage(AList.Handle, WM_SETREDRAW, 0, 0);
    try
      try
        CreateDeadline := GetTickCount64 + 6000;
        if not Assigned(Targets) then Success := False
        else if Targets.Count = 0 then Success := True
        else Success := ApplyTargetChanges;
      except
        on E: Exception do Success := False;
      end;
      // Nur bei unklarer Cache-Zuordnung oder abweichenden Metadaten auf
      // die vollstaendige LMD-Aktualisierung zurueckfallen.
      if not Success then AList.RefreshData;
      CheckNormalParentOrder(Side);
      // Indexverschiebungen duerfen den Cursor/Markierungen nicht bewegen.
      State := Default(TLVItem);
      State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
      SendMessage(AList.Handle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
      I := 0;
      while (I < AList.Items.Count) and ((SelectedNames.Count > 0) or (FocusName <> '')) do
      begin
        P := AList.Items[I].Caption;
        State.state := 0;
        if SelectedNames.ContainsKey(P) then
        begin State.state := LVIS_SELECTED; SelectedNames.Remove(P); end;
        if (FocusName <> '') and SameText(P, FocusName) then
        begin State.state := State.state or LVIS_FOCUSED; FocusName := ''; end;
        if State.state <> 0 then SendMessage(AList.Handle, LVM_SETITEMSTATE, I, LPARAM(@State));
        Inc(I);
      end;
    finally
      if IsVisible then SendMessage(AList.Handle, WM_SETREDRAW, 1, 0);
      AList.Invalidate;
    end;
    FColumnQuietUntil[Side] := 0;
    Perform(WM_APP + 173, Side, 0);
    if Side = 1 then
    begin
      SB_Left(True);
      PDF_Erstellung.Caption := 'Markiert: ' +
        IntToStr(PDFCreationSelectionCount(AList)) + ' => Erstellung starten!';
    end
    else SB_Right(True);
    FStatusUpdateSides := FStatusUpdateSides and not Side;
    if Success then RememberZipSync(Side, ExcludeTrailingPathDelimiter(Dest), SyncStamp);
  finally
    Dec(FRefreshDepth);
    Ctx.Free;
    BeforePaths.Free; AfterPaths.Free; ChangedPaths.Free; SelectedNames.Free;
  end;
end;

procedure TFreePDF64_Form.RefreshSearchTransfer(const Dest: string;
  Paths: TStrings; AMove: Boolean);
var
  I: Integer;
  LeftPath, RightPath, SourcePath, TargetPath: string;
  LeftDirty, RightDirty: Boolean;
  function NormalPath(const P: string): string;
  begin
    Result := ExcludeTrailingPathDelimiter(P);
  end;
begin
  LeftPath := '';
  RightPath := '';
  if Assigned(LMDShellFolder1.ActiveFolder) then
    LeftPath := NormalPath(LMDShellFolder1.ActiveFolder.PathName);
  if Assigned(LMDShellFolder2.ActiveFolder) then
    RightPath := NormalPath(LMDShellFolder2.ActiveFolder.PathName);
  TargetPath := NormalPath(Dest);
  LeftDirty := (LeftPath <> '') and SameText(LeftPath, TargetPath);
  RightDirty := (RightPath <> '') and SameText(RightPath, TargetPath);
  if AMove then
    for I := 0 to Paths.Count - 1 do
    begin
      SourcePath := NormalPath(ExtractFileDir(Paths[I]));
      LeftDirty := LeftDirty or ((LeftPath <> '') and SameText(LeftPath, SourcePath));
      RightDirty := RightDirty or ((RightPath <> '') and SameText(RightPath, SourcePath));
    end;
  if LeftDirty then RefreshTransferList(LMDShellList1);
  if RightDirty then RefreshTransferList(LMDShellList2);
end;

procedure TFreePDF64_Form.RefreshBtClick(Sender: TObject);
  procedure RefreshPane(Side: Integer; L: TLMDShellList);
  begin
    if Assigned(FZipViews[Side]) then
    begin
      if Sender <> RefreshBt then Exit;
      try
        FZipViews[Side].ReloadAfterTransfer;
      except
        on E: Exception do
          MessageDlgCenter('Archiv konnte nicht aktualisiert werden: ' + E.Message,
            mtWarning, [mbOK]);
      end;
    end
    else
    begin
      if Sender = RefreshBt then
      begin
        if Side = 1 then
          ResetDirectorySizes(L, LMDShellFolder1, FDirectorySizePath1, FDirectorySizeGeneration1, True)
        else
          ResetDirectorySizes(L, LMDShellFolder2, FDirectorySizePath2, FDirectorySizeGeneration2, True);
        PostMessage(Handle, WM_APP + 173, Side, 0);
      end;
      L.RefreshData;
    end;
  end;
begin
  if not FormLoaded or TransferUIActive or FFolderTabBusy or FZipPilotActive then Exit;
  FavClose;
  if Sender = RefreshBt then QuickClose(False);
  Inc(FRefreshDepth);
  try
    RefreshPane(1, LMDShellList1);
    RefreshPane(2, LMDShellList2);
  finally
    Dec(FRefreshDepth);
  end;
  SB_Left;
  SB_Right;
end;

procedure TFreePDF64_Form.Systemsteuerungaufrufen1Click(Sender: TObject);
begin
  LMDShellAppletLoader1.Applet := cplControlPanel;
  LMDShellAppletLoader1.Execute;
end;

procedure TFreePDF64_Form.Systray_TaskleisteClick(Sender: TObject);
begin
  if Systray_Taskleiste.Checked then
    Systray_Taskleiste.Checked := False
  else
    Systray_Taskleiste.Checked := True;
end;

procedure TFreePDF64_Form.TaskManager1Click(Sender: TObject);
begin
  ShellExecute(Handle, 'open', 'taskmgr.exe', nil, nil, SW_SHOWNORMAL);
end;

// Nur fuer Fensteraktionen mit mindestens einer Archivansicht.
// Beide Pfade vor der ersten Navigation sichern, damit ein Tausch auch
// mit zwei Archiven/Unterordnern funktioniert.
procedure TFreePDF64_Form.ChangeArchivePaneLocations(Exchange: Boolean);
var
  Paths: array[1..2] of string;
  States: array[1..2] of TStringList;
  WasZip, Attempted: array[1..2] of Boolean;
  Side, ActiveSide, Target: Integer;
  PaintLocked: Boolean;
  ErrorText: string;
  F: TLMDShellFolder;
  L: TLMDShellList;
  function FolderFor(A: Integer): TLMDShellFolder;
  begin
    if A = 1 then Result := LMDShellFolder1 else Result := LMDShellFolder2;
  end;
  function ListFor(A: Integer): TLMDShellList;
  begin
    if A = 1 then Result := LMDShellList1 else Result := LMDShellList2;
  end;
  procedure ApplyLocation(Dest, Source: Integer; CopyMarks: Boolean);
  var F: TLMDShellFolder; M: TMessage; State: TStringList; SameArchive: Boolean; I: Integer;
  begin
    F := FolderFor(Dest);
    SameArchive := False;
    if WasZip[Source] and Assigned(FZipViews[Dest]) then
      SameArchive := SameText(FZipViews[Dest].ArchivePath, Paths[Source]);
    if not SameArchive then
    begin
      ZipClosePane(Dest, False);
      if not Assigned(F.ActiveFolder) or not SameText(
        ExcludeTrailingPathDelimiter(F.ActiveFolder.PathName),
        ExcludeTrailingPathDelimiter(Paths[Source])) then
        F.ChDir(Paths[Source]);
      if not Assigned(F.ActiveFolder) or not SameText(
        ExcludeTrailingPathDelimiter(F.ActiveFolder.PathName),
        ExcludeTrailingPathDelimiter(Paths[Source])) then
        raise Exception.Create('Verzeichnis nicht erreichbar: ' + Paths[Source]);
      if WasZip[Source] then
      begin
        M := Default(TMessage);
        M.WParam := Dest;
        WMZipPilot(M);
      end;
    end;
    if WasZip[Source] then
    begin
      if not Assigned(FZipViews[Dest]) then
        raise Exception.Create('Archiv nicht verfügbar: ' + Paths[Source]);
      State := TStringList.Create;
      try
        // Beim Angleichen keine roten Markierungen duplizieren.
        if CopyMarks then State.Assign(States[Source])
        else
          for I := 0 to Min(4, States[Source].Count - 1) do
            State.Add(States[Source][I]);
        FZipViews[Dest].LoadTabState(State);
        ZipPathChanged(FZipViews[Dest]);
      finally
        State.Free;
      end;
    end;
  end;
begin
  if not FormLoaded or TransferUIActive or FFolderTabBusy or FZipPilotActive or
     not (FActiveListSide in [1,2]) then Exit;
  ActiveSide := FActiveListSide;
  Target := 3 - ActiveSide;
  States[1] := nil; States[2] := nil;
  Attempted[1] := False; Attempted[2] := False;
  ErrorText := '';
  try
    for Side := 1 to 2 do
    begin
      States[Side] := TStringList.Create;
      WasZip[Side] := Assigned(FZipViews[Side]);
      if WasZip[Side] then
      begin
        Paths[Side] := FZipViews[Side].ArchivePath;
        FZipViews[Side].SaveTabState(States[Side]);
      end
      else
      begin
        F := FolderFor(Side);
        if not Assigned(F.ActiveFolder) then Exit;
        Paths[Side] := F.ActiveFolder.PathName;
      end;
      if Paths[Side] = '' then Exit;
    end;
    for Side := 1 to 2 do
      if WasZip[Side] and (Exchange or (Side = ActiveSide)) and
         not FileExists(Paths[Side]) then
      begin
        MessageDlgCenter('Archiv nicht verfügbar: ' + Paths[Side], mtWarning, [mbOK]);
        Exit;
      end;
    FavClose;
    QuickClose(False);
    // Vor einer Navigation den bisherigen Zustand gesperrter Tabs erhalten.
    for Side := 1 to 2 do
      if (Exchange or (Side = Target)) and Assigned(FFolderTabPaths[Side]) and
         FolderTabLocked(Side, FFolderTabIndex[Side]) then
        CaptureFolderTabState(Side, FFolderTabIndex[Side]);
    Inc(FNavigationVisualHold);
    PaintLocked := HandleAllocated and LockWindowUpdate(Handle);
    FFolderTabBusy := True;
    try
      try
        if Exchange then
        begin
          Attempted[1] := True;
          ApplyLocation(1, 2, True);
          Attempted[2] := True;
          ApplyLocation(2, 1, True);
        end
        else
        begin
          Attempted[Target] := True;
          ApplyLocation(Target, ActiveSide, False);
        end;
      except
        on E: Exception do
        begin
          ErrorText := E.Message;
          // Nach einem Fehlschlag die bereits geänderten Seiten zurücksetzen.
          for Side := 1 to 2 do
            if Attempted[Side] then
              try
                ApplyLocation(Side, Side, True);
              except
                on R: Exception do ErrorText := ErrorText + sLineBreak +
                  'Rückkehr zur vorherigen Ansicht: ' + R.Message;
              end;
        end;
      end;
    finally
      FFolderTabBusy := False;
      try
        for Side := 1 to 2 do
          if Attempted[Side] then SyncFolderTab(Side);
        FActiveListSide := ActiveSide;
        if Assigned(FZipViews[ActiveSide]) then
        begin
          if FZipViews[ActiveSide].ListView.CanFocus then
            FZipViews[ActiveSide].ListView.SetFocus;
        end
        else
        begin
          L := ListFor(ActiveSide);
          if L.CanFocus then L.SetFocus;
        end;
        UpdateZipNormalCommands;
        SB_Left;
        SB_Right;
      finally
        if PaintLocked then
        begin
          LockWindowUpdate(0);
          RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_FRAME or RDW_ALLCHILDREN);
        end;
        Dec(FNavigationVisualHold);
        PostNavigationVisuals;
      end;
    end;
    if ErrorText <> '' then MessageDlgCenter(ErrorText, mtWarning, [mbOK]);
  finally
    States[2].Free;
    States[1].Free;
  end;
end;

// Fenster angleichen
procedure TFreePDF64_Form.AngleichenTBClick(Sender: TObject);
begin
  if not FormLoaded or TransferUIActive then Exit;
  if Assigned(FZipViews[1]) or Assigned(FZipViews[2]) then
  begin
    ChangeArchivePaneLocations(False);
    Exit;
  end;
  FavClose;
  if  Quelllabel.Color <> clBtnFace then
  begin
    LMDShellList2.Perform(WM_SETREDRAW, 0, 0);
    try
      LMDShellFolder2.ChDir(LMDShellFolder1.ActiveFolder.PathName)
    finally
      LMDShellList2.Perform(WM_SETREDRAW, 1, 0);
      LMDShellList2.Invalidate;
      LMDShellList2.Update;
    end;
  end else
  begin
    LMDShellList1.Perform(WM_SETREDRAW, 0, 0);
    try
    LMDShellFolder1.ChDir(LMDShellFolder2.ActiveFolder.PathName);
    finally
      LMDShellList1.Perform(WM_SETREDRAW, 1, 0);
      LMDShellList1.Invalidate;
      LMDShellList1.Update;
    end;
  end;

  SB_Left;
  SB_Right;
end;

// Fenster tauschen
procedure TFreePDF64_Form.TauschenTBClick(Sender: TObject);
var
  L, R: String;
begin
  if not FormLoaded or TransferUIActive then Exit;
  if Assigned(FZipViews[1]) or Assigned(FZipViews[2]) then
  begin
    ChangeArchivePaneLocations(True);
    Exit;
  end;
  FavClose;
  L := LMDShellFolder1.ActiveFolder.PathName;
  R := LMDShellFolder2.ActiveFolder.PathName;

  LMDShellList1.Perform(WM_SETREDRAW, 0, 0);
  try
    LMDShellFolder1.ChDir(R);
  finally
    LMDShellList1.Perform(WM_SETREDRAW, 1, 0);
    LMDShellList1.Invalidate;
    LMDShellList1.Update;
  end;

  LMDShellList2.Perform(WM_SETREDRAW, 0, 0);
  try
    LMDShellFolder2.ChDir(L);
  finally
    LMDShellList2.Perform(WM_SETREDRAW, 1, 0);
    LMDShellList2.Invalidate;
    LMDShellList2.Update;
  end;

  SB_Left;
  SB_Right;
end;

procedure TFreePDF64_Form.StatusBarAnpassen;
var
  TextBreite, Rand: Integer;
  S: string;
begin
  Rand := ScaleValue(22);

  S := StatusBar1.Panels[1].Text;

  TextBreite := StatusBar1.Canvas.TextWidth(S) + Rand;

  StatusBar1.Panels[1].Width := TextBreite;
  StatusBar1.Panels[0].Width := StatusBar1.ClientWidth - TextBreite;
end;

procedure TFreePDF64_Form.Timer3Timer(Sender: TObject);
var
  MB: Double;
begin
  if TransferUIActive then Exit;
  if Assigned(FZipViews[1]) then SB_Left;
  if Assigned(FZipViews[2]) then SB_Right;
  MB := FreePDF64Speicher / 1048576.0;
  StatusBar1.Panels[1].Text := Format('FreePDF64-RAM: %.1f MB', [MB]);
  StatusBarAnpassen;
end;

procedure TFreePDF64_Form.ToolButtonPDFViewerMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  // Linke Maustaste: den externen portablen Viewer öffnen.
  if Button = mbLeft then
    OpenPortableViewer
  // Rechte Maustaste: PDF-Verknüpfung einrichten.
  else if Button = mbRight then
    PDFVerknuepfungClick(Sender);
end;

procedure TFreePDF64_Form.Schnellsuche1Click(Sender: TObject);
begin
  if not FormLoaded or TransferUIActive then Exit;
  if LMDShellList1.IsEditing or LMDShellList2.IsEditing then Exit;
  if Assigned(FQuickList) then
  begin
    if FQuickEdit.CanFocus then FQuickEdit.SetFocus;
    Exit;
  end;
  if LMDShellList2.Focused or
    (not LMDShellList1.Focused and (FActiveListSide = 2)) then
    QuickOpen(LMDShellList2, '')
  else
    QuickOpen(LMDShellList1, '');
end;

procedure TFreePDF64_Form.SearchBtnClick(Sender: TObject);
var C: TSearchContext; Folder: TLMDShellFolder;
begin
  if not FormLoaded or TransferUIActive then Exit;
  if FBottomPreviewActive and SearchPreviewWindowValid then
  begin
    MemoBtnClick(Self);
    Exit;
  end;
  C := Default(TSearchContext);
  C.Side := FActiveListSide;
  if C.Side = 2 then Folder := LMDShellFolder2
  else begin C.Side := 1; Folder := LMDShellFolder1; end;
  if Assigned(FZipViews[C.Side]) then
    C.Path := IncludeTrailingBackslash(FZipViews[C.Side].ArchivePath) +
      StringReplace(FZipViews[C.Side].InnerPath, '/', '\', [rfReplaceAll])
  else if Assigned(Folder.ActiveFolder) then
    C.Path := Folder.ActiveFolder.PathName;
  if C.Path = '' then C.Path := ExtractFilePath(Application.ExeName);
  C.Editor := Einstellungen_Form.Edit2.Text;
  C.MonitorPath := FreePDF64_Notify.MonitoringFolder.Text;
  C.ExifTool := ExifTool;
  C.FallbackPath := Ziel;
  C.Sound := Einstellungen_Form.SystemklangCB.Checked;
  C.Grid := Gitternetzlinien1.Checked;
  try StartSearchProcess(C);
  except on E: Exception do MessageDlgCenter('Suchfenster konnte nicht gestartet werden: ' + E.Message, mtError, [mbOK]); end;
end;

// Ist Verzeichnis leer?
// Anlage(n) der markierten PDF-Datei anzeigen und ins Zielverzeichnis extrahieren
procedure TFreePDF64_Form.PDFAttachmentClick(Sender: TObject);
var
  PDFDatei, Anlagenziel: string;
  ShellList: TLMDShellList;
  Lines: TStringList;
  Stats: TPDFExtractResult;
  OldCursor: TCursor;
  F: TextFile;
  J: Integer;

  procedure Log(const S: string);
  begin
    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + S));
  end;

begin
  if PDFImageConversionActive or TransferUIActive then Exit;
  FavClose;
  if Assigned(wcActive) then
  begin
    if wcActive.Name = 'LMDShellList1' then LMDShellList1.SetFocus
    else if wcActive.Name = 'LMDShellList2' then LMDShellList2.SetFocus;
  end;
  if LMDShellList1.Focused then ShellList := LMDShellList1
  else ShellList := LMDShellList2;

  PDFDatei := '';
  if (ShellList.SelCount = 1) and Assigned(ShellList.SelectedItem) then
    PDFDatei := ShellList.SelectedItem.PathName;
  if not SameText(ExtractFileExt(PDFDatei), '.pdf') or not FileExists(PDFDatei) then
  begin
    MessageDlgCenter('PDF-Anlagen: Bitte EINE PDF-Datei auswählen!', mtInformation, [mbOk]);
    Exit;
  end;
  // Wie bisher: Anlagen-Ordner neben der ausgewählten PDF. Das in den
  // Einstellungen hinterlegte Zielverzeichnis wird dadurch nicht verändert.
  Anlagenziel := IncludeTrailingPathDelimiter(ExtractFilePath(PDFDatei)) + 'Anlagen';
  Lines := TStringList.Create;
  OldCursor := Screen.Cursor;
  Stats := Default(TPDFExtractResult);
  try
    Screen.Cursor := crHourGlass;
    try
      Stats := PDFiumAttachments(PDFDatei, Anlagenziel, Lines);
    except
      on E: Exception do
      begin
        Inc(Stats.Failed);
        Lines.Add('Fehler bei der Anlagenextraktion: ' + E.Message);
      end;
    end;
    Memo1.Lines.Assign(Lines);
    if Logdatei.Checked then
    begin
      AssignFile(F, PChar(ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt'));
      try Append(F) except Rewrite(F) end;
      try
        Log(' =======> ANLAGE(N) SPEICHERN');
        Log(' -              Befehle: PDFium: "' + PDFDatei + '" -> "' + Anlagenziel + '"');
        Log(' -           Quelldatei: ' + PDFDatei);
        Log(' -      Zielverzeichnis: ' + Anlagenziel);
        for J := 0 to Lines.Count - 1 do Log(' - ' + Lines[J]);
      finally
        CloseFile(F);
      end;
    end;
  finally
    Screen.Cursor := OldCursor;
    Lines.Free;
  end;
  ExpandBottomDetails;
  Memo1.Perform(EM_LineScroll, 0, -Memo1.Lines.Count - 1);
  MemoSearchOpen;
  if Stats.Failed > 0 then
    MessageDlgCenter('Anlagenprüfung/Extraktion nicht vollständig. Bitte die Ausgabe prüfen.',
      mtWarning, [mbOk])
  else if Stats.Saved = 0 then
    MessageDlgCenter('Die PDF enthält keine extrahierbaren Dateianlagen.', mtInformation, [mbOk])
  else if Einstellungen_Form.SystemklangCB.Checked then
    PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\confirmation.wav');
end;

// Informationen über jegliche Art von Datei (auch PDF) anzeigen
procedure TFreePDF64_Form.PDFInfoBtnClick(Sender: TObject);
var
  Work, Befehlszeile, SelFile, SelPath: String;
  ShellList: TLMDShellList;
  ShellFolder: TLMDShellFolder;

  function ActiveList: TLMDShellList;
  begin
    if LMDShellList1.Focused then Result := LMDShellList1
    else Result := LMDShellList2;
  end;

  function ActiveFolder: TLMDShellFolder;
  begin
    if LMDShellList1.Focused then Result := LMDShellFolder1
    else Result := LMDShellFolder2;
  end;

begin
  Info_Anzeigen := True;
  FavClose;
  Memo1.Clear;

  // Fokus wiederherstellen
  if wcActive.Name = 'LMDShellList1' then LMDShellList1.SetFocus
  else if wcActive.Name = 'LMDShellList2' then LMDShellList2.SetFocus;

  // ExifTool vorhanden?
  if not FileExists(ExifTool) then
  begin
    MessageDlgCenter(
      'Achtung: Die Datei "exiftool.exe" fehlt im Ordner "' +
      IncludeTrailingBackslash(Einstellungen_Form.Edit8.Text) + '"!',
      mtError, [mbOk]);
    Exit;
  end;

  // aktive Liste + Ordner bestimmen
  ShellList   := ActiveList;
  ShellFolder := ActiveFolder;

  if ShellList.SelCount <> 1 then
  begin
    MessageDlgCenter(
      'Datei/Ordnerinformationen anzeigen: Bitte EINE Datei/Ordner auswählen!',
      mtInformation, [mbOk]);
    Exit;
  end;

  // Datei + Pfad
  SelFile := ShellList.Selected.Caption;
  SelPath := IncludeTrailingBackslash(ShellFolder.ActiveFolder.PathName);
  Work    := ExtractFilePath(ShellFolder.ActiveFolder.PathName);

  // UI: Fortschrittsanzeige
  PaneloverPrgB.Visible := True;
  if DirectoryExists(SelPath + SelFile) then
    PaneloverPrgB.Caption := '[' + SelPath + SelFile + ']'
  else
  PaneloverPrgB.Caption := SelPath + SelFile;

  // ExifTool-Befehlszeile
  Befehlszeile :=
    ExifTool + ' -L ' + GE +
    ' -g1 -charset filename=cp1252 -a -All:All -e "' +
    SelPath + SelFile + '"';

  // DOS-Ausgabe in Memo
  GetDosOutput(Memo1, Befehlszeile, Work);

  // Memo nach oben scrollen
  Memo1.Perform(EM_LineScroll, 0, -Memo1.Lines.Count - 1);

  if Memo1.Lines.Count > 0 then
  begin
    ShowBottomPreview;

    // Buttons unsichtbar machen...
    PDF_Erstellung.Visible := False;
    FormatBtn.Visible      := False;
    PanelBottom.Visible    := False;
    FInfoPreviewSource := ShellList;
    FInfoPreviewName := SelFile;
    SetMemoButtonVisible(True);
    MemoSearchOpen;
  end;

  SetMemoButtonVisible(True);
  Info_Anzeigen   := False;
end;

procedure TFreePDF64_Form.PDFFontsBtnClick(Sender: TObject);
var
  ShellList: TLMDShellList;
  SelFile: string;
  PDFDatei: String;
  FontLines: TStringList;
  OldCursor: TCursor;

  function ActiveList: TLMDShellList;
  begin
    if LMDShellList1.Focused then Result := LMDShellList1
    else Result := LMDShellList2;
  end;

  function ActiveFolder: TLMDShellFolder;
  begin
    if LMDShellList1.Focused then Result := LMDShellFolder1
    else Result := LMDShellFolder2;
  end;

  function SelectedPDF: string;
  begin
    if (ActiveList.SelCount <> 1) or not Assigned(ActiveList.Selected) then Exit('');
    Result := IncludeTrailingBackslash(ActiveFolder.ActiveFolder.PathName) +
              ActiveList.Selected.Caption;
    if UpperCase(ExtractFileExt(Result)) <> '.PDF' then Result := '';
  end;

begin
  if PDFImageConversionActive then Exit;
  FavClose;

  // Fokus wiederherstellen
  if Assigned(wcActive) then
  begin
    if wcActive.Name = 'LMDShellList1' then LMDShellList1.SetFocus
    else if wcActive.Name = 'LMDShellList2' then LMDShellList2.SetFocus;
  end;

  Memo1.Clear;

  // PDF-Datei bestimmen
  PDFDatei := SelectedPDF;
  if PDFDatei = '' then
  begin
    MessageDlgCenter(
      'PDF Schriftarten aufgelisten: Bitte EINE PDF-Datei auswählen!',
      mtInformation, [mbOk]);
    Exit;
  end;

  ShellList := ActiveList;
  SelFile := ShellList.Selected.Caption;

  // Schriftarten direkt mit PDFium auswerten, ohne externen Prozess.
  FontLines := TStringList.Create;
  OldCursor := Screen.Cursor;
  try
    Screen.Cursor := crHourGlass;
    try
      ReadPDFDocumentFonts(PDFDatei, FontLines);
    except
      on E: Exception do
      begin
        FontLines.Clear;
        FontLines.Add('Schriftartenanalyse nicht möglich: ' + E.Message);
      end;
    end;
    Memo1.Font.Color := clBlack;
    Memo1.Lines.Assign(FontLines);
  finally
    Screen.Cursor := OldCursor;
    FontLines.Free;
  end;
  Memo1.Perform(EM_LineScroll, 0, -Memo1.Lines.Count - 1);

  PaneloverPrgB.Visible := True;
  PaneloverPrgB.Caption := PDFDatei;

  // Memo-Höhe anpassen
  if Memo1.Lines.Count > 0 then
  begin
    ShowBottomPreview;

    // Buttons unsichtbar machen...
    PDF_Erstellung.Visible := False;
    FormatBtn.Visible      := False;
    PanelBottom.Visible    := False;
    FInfoPreviewSource := ShellList;
    FInfoPreviewName := SelFile;
    SetMemoButtonVisible(True);
    MemoSearchOpen;
  end;

  SetMemoButtonVisible(True);
end;

// PDF Passwortschutz entfernen
procedure TFreePDF64_Form.PDFdecryptClick(Sender: TObject);
var
  PDFDatei, Zeile, Zeile2, EndPDF, Ziel, s: String;
  ProcID: Cardinal;
  F: TextFile;

  function ActiveList: TLMDShellList;
  begin
    if LMDShellList1.Focused then Result := LMDShellList1
    else Result := LMDShellList2;
  end;

  function ActiveFolder: TLMDShellFolder;
  begin
    if LMDShellList1.Focused then Result := LMDShellFolder1
    else Result := LMDShellFolder2;
  end;

  function SelectedPDF: string;
  begin
    if ActiveList.SelCount <> 1 then Exit('');
    Result := IncludeTrailingBackslash(ActiveFolder.ActiveFolder.PathName) +
              ActiveList.Selected.Caption;
    if UpperCase(ExtractFileExt(Result)) <> '.PDF' then Result := '';
  end;

  procedure Log(const S: string);
  begin
    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + S));
  end;

  procedure ShowPDF(const FileName: string);
  begin
    if Einstellungen_Form.AnzeigenCB.Checked then
    begin
      // Keine feste Wartezeit vor dem Viewer-Start: Der aufrufende Ablauf
      // hat die Verarbeitung bereits abgeschlossen.
      OpenCreatedPDFInViewer(FileName);

      Application.ProcessMessages;
    end;
  end;

begin
  FavClose;

  // Fokus wiederherstellen
  if wcActive.Name = 'LMDShellList1' then LMDShellList1.SetFocus
  else if wcActive.Name = 'LMDShellList2' then LMDShellList2.SetFocus;

  // PDF-Datei bestimmen
  PDFDatei := SelectedPDF;
  if PDFDatei = '' then
  begin
    MessageDlgCenter(
      'PDF Passwortschutz entfernen: Bitte EINE PDF-Datei auswählen!',
      mtInformation, [mbOk]);
    Exit;
  end;

  // Zielverzeichnis erstellen
  if ForceDirectories(IncludeTrailingBackslash(ActiveFolder.ActiveFolder.PathName) + 'Decrypt PDF') then
    Ziel := IncludeTrailingBackslash(ActiveFolder.ActiveFolder.PathName) + 'Decrypt PDF';

  // QPDF-Befehl
  EndPDF := IncludeTrailingBackslash(Ziel) + ExtractFileName(PDFDatei);
  Zeile  := Einstellungen_Form.Edit4.Text + ' --decrypt "' + PDFDatei + '" "' + EndPDF + '"';

  // Versuch ohne Passwort
  ProcID := 0;
  if RunProcess(Zeile, SW_HIDE, True, @ProcID) = 0 then
  begin
    Memo1.Lines.Text := Zeile;

    if Logdatei.Checked then
    begin
      AssignFile(F, PChar(ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt'));
      try Append(F) except Rewrite(F) end;

      Log(' =======> PASSWORT ENTFERNEN');
      Log(' -              Befehle: ' + Zeile);
      Log(' -           Quelldatei: ' + PDFDatei);
      Log(' -           Dateigröße: ' + FormatByteString(MyFileSize(PDFDatei)));
      Log(' -            Zieldatei: ' + EndPDF);
      Log(' -           Dateigröße: ' + FormatByteString(MyFileSize(EndPDF)));

      CloseFile(F);

      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\confirmation.wav');

      ShowPDF(EndPDF);
    end;

    Exit;
  end;

  // Passwort erforderlich
  if Einstellungen_Form.SystemklangCB.Checked then
    PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\alert.wav');

  if not UniInputQuery('Datei: ' + ExtractFileName(PDFDatei),
                       'Eingabe vom Passwort erforderlich:', s) then Exit;

  // QPDF mit Passwort
  Zeile2 := Einstellungen_Form.Edit4.Text +
            ' --decrypt --password="' + s + '" "' + PDFDatei + '" "' + EndPDF + '"';

  ProcID := 0;
  if RunProcess(Zeile2, SW_HIDE, True, @ProcID) = 0 then
  begin
    Memo1.Lines.Text := Zeile2;

    if Logdatei.Checked then
    begin
      AssignFile(F, PChar(ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt'));
      try Append(F) except Rewrite(F) end;

      Log(' =======> PASSWORT ENTFERNEN');
      Log(' -              Befehle: ' + Zeile2);
      Log(' -           Quelldatei: ' + PDFDatei);
      Log(' -           Dateigröße: ' + FormatByteString(MyFileSize(PDFDatei)));
      Log(' -            Zieldatei: ' + EndPDF);
      Log(' -           Dateigröße: ' + FormatByteString(MyFileSize(EndPDF)));

      CloseFile(F);

      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\confirmation.wav');

      ShowPDF(EndPDF);
    end;
  end
  else
  begin
    if Einstellungen_Form.SystemklangCB.Checked then
      PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\alert.wav');

    ShowMessage('Passwort falsch - bitte erneut versuchen...');
  end;
end;

// Liest das /Info-Wörterbuch gezielt aus, statt die gesamte PDF als JSON auszugeben.
procedure AppendQpdfDocumentInfo(const ExePath, PdfFile: string; Report: TStrings);
var
  Tool: TPdfToolResult;
  Root: TJSONValue;
  Objects, Entry, Info: TJSONObject;
  V: TJSONValue;
  Pair: TJSONPair;
  Ref, ObjectArg, Value: string;
  P, ObjNo, GenNo: Integer;

  function ReadObjects(const Arg: string): TJSONObject;
  var
    Arr: TJSONValue;
  begin
    Result := nil;
    FreeAndNil(Root);
    if not RunPdfTool(ExePath, '--json=2 --json-key=qpdf --json-object=' +
      Arg + ' ' + PdfQuoteArg(PdfFile), Tool) or (Tool.ExitCode <> 0) then
      raise Exception.Create('qpdf konnte die Dokumentdaten nicht lesen. ' +
        Tool.ErrorText);
    Root := TJSONObject.ParseJSONValue(Tool.OutputText);
    if not (Root is TJSONObject) then
      raise Exception.Create('Ungültige JSON-Ausgabe.');
    Arr := TJSONObject(Root).GetValue('qpdf');
    if not (Arr is TJSONArray) or (TJSONArray(Arr).Count < 2) or
      not (TJSONArray(Arr).Items[1] is TJSONObject) then
      raise Exception.Create('qpdf JSON-Format nicht unterstützt.');
    Result := TJSONObject(TJSONArray(Arr).Items[1]);
  end;

  function GetObject(Parent: TJSONObject; const Key: string): TJSONObject;
  var Item: TJSONValue;
  begin
    Result := nil;
    if Parent = nil then Exit;
    Item := Parent.GetValue(Key);
    if Item is TJSONObject then Result := TJSONObject(Item);
  end;

begin
  if not FileExists(ExePath) then
  begin
    Report.Add('   Status: NICHT VERFÜGBAR - qpdf.exe fehlt');
    Exit;
  end;
  Root := nil;
  try
    try
      Objects := ReadObjects('trailer');
      Entry := GetObject(GetObject(Objects, 'trailer'), 'value');
      if Entry = nil then raise Exception.Create('PDF-Trailer nicht gefunden.');
      V := Entry.GetValue('/Info');
      Info := nil;
      if V is TJSONObject then
        Info := TJSONObject(V)
      else if V is TJSONString then
      begin
        Ref := V.Value;
        P := Pos(' ', Ref);
        if (P <= 1) or not Ref.EndsWith(' R') or
          not TryStrToInt(Copy(Ref, 1, P - 1), ObjNo) or
          not TryStrToInt(Copy(Ref, P + 1, Length(Ref) - P - 2), GenNo) or
          (ObjNo <= 0) or (GenNo < 0) then
          raise Exception.Create('Ungültige Referenz auf PDF-Dokumentdaten.');
        ObjectArg := IntToStr(ObjNo) + ',' + IntToStr(GenNo);
        Objects := ReadObjects(ObjectArg);
        Info := GetObject(GetObject(Objects, 'obj:' + Ref), 'value');
        if Info = nil then raise Exception.Create('Info-Wörterbuch nicht gefunden.');
      end
      else if (V <> nil) and not (V is TJSONNull) then
        raise Exception.Create('Unbekanntes Format der PDF-Dokumentdaten.');
      Report.Add('   Status: OK - Dokumentdaten ausgelesen');
      if Info <> nil then
        for Pair in Info do
        begin
          Value := Pair.JsonValue.Value;
          if Pair.JsonValue is TJSONString then
          begin
            if Value.StartsWith('u:') then Delete(Value, 1, 2)
            else if Value.StartsWith('b:') then Value := '[Binärdaten: ' + Copy(Value, 3, MaxInt) + ']';
          end
          else if (Pair.JsonValue is TJSONArray) or (Pair.JsonValue is TJSONObject) then
            Value := Pair.JsonValue.ToJSON;
          Report.Add('   ' + Copy(Pair.JsonString.Value, 2, MaxInt) + ': ' + Value);
        end
      else
        Report.Add('   Kein Info-Wörterbuch vorhanden.');
    except
      on E: Exception do Report.Add('   WARNUNG: ' + E.Message);
    end;
    // Seitenanzahl unabhängig vom Info-Wörterbuch ermitteln.
    if RunPdfTool(ExePath, '--show-npages ' + PdfQuoteArg(PdfFile), Tool) and
      (Tool.ExitCode = 0) and TryStrToInt(Trim(Tool.OutputText), P) then
      Report.Add('   Seitenanzahl: ' + IntToStr(P))
    else
      Report.Add('   Seitenanzahl: nicht zuverlässig ermittelt');
  finally
    Root.Free;
  end;
end;

procedure TFreePDF64_Form.PDFFuehrerscheinClick(Sender: TObject);
var
  ShellList: TLMDShellList;
  ShellFolder: TLMDShellFolder;
  PdfFile, QpdfExe, GhostscriptExe, ExifToolExe: string;
  TempDir, OptimizedDir, OptimizedFile: string;
  QRes, GSRes,
    VerifyRes, ExifRes: TPdfToolResult;
  InfoLines: TStringList;
  Report: TStringList;
  I: Integer;
  AttachmentStats: TPDFExtractResult;
  QStatus, TextStatus: string;
  Args: string;
  SourceSize, OutputSize: Int64;
  Answer: Integer;
  WaitForm: TForm;
  WaitLabel: TLabel;
  WaitPPI: Integer;

  function ActiveList: TLMDShellList;
  begin
    if LMDShellList1.Focused then Result := LMDShellList1
    else Result := LMDShellList2;
  end;

  function ActiveFolder: TLMDShellFolder;
  begin
    if LMDShellList1.Focused then Result := LMDShellFolder1
    else Result := LMDShellFolder2;
  end;

  function MakeTempDir: string;
  begin
    Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) +
      'FreePDF64_PDFCheck_' + IntToStr(GetTickCount64);
    if not ForceDirectories(Result) then
      Result := IncludeTrailingPathDelimiter(ExtractFilePath(Application.ExeName)) +
        'FreePDF64_PDFCheck_' + IntToStr(GetTickCount64);
    ForceDirectories(Result);
  end;

begin
  if PDFImageConversionActive then Exit;
  FavClose;

  // Den zuvor aktiven Dateibereich wieder fokussieren.
  if Assigned(wcActive) then
  begin
    if wcActive.Name = 'LMDShellList1' then LMDShellList1.SetFocus
    else if wcActive.Name = 'LMDShellList2' then LMDShellList2.SetFocus;
  end;

  if (ActiveList.SelCount <> 1) or not Assigned(ActiveList.Selected) then
  begin
    MessageDlgCenter(
      'PDF-Prüfbericht: Bitte genau eine PDF-Datei auswählen.',
      mtInformation, [mbOK]);
    Exit;
  end;

  PdfFile := IncludeTrailingPathDelimiter(ActiveFolder.ActiveFolder.PathName) +
    ActiveList.Selected.Caption;
  if not SameText(ExtractFileExt(PdfFile), '.pdf') or not FileExists(PdfFile) then
  begin
    MessageDlgCenter('PDF-Prüfbericht: Bitte eine PDF-Datei auswählen.',
      mtInformation, [mbOK]);
    Exit;
  end;

  // Werkzeugpfade aus den vorhandenen FreePDF64-Einstellungen übernehmen.
  QpdfExe        := Einstellungen_Form.Edit4.Text;
  GhostscriptExe := Einstellungen_Form.Edit1.Text;
  ExifToolExe    := ExifTool;
  if (ExifToolExe = '') or not FileExists(ExifToolExe) then
    ExifToolExe := IncludeTrailingPathDelimiter(Einstellungen_Form.Edit8.Text) + 'exiftool.exe';
  if (ExifToolExe <> '') and not FileExists(ExifToolExe) and
    (ExtractFilePath(ExifToolExe) = '') then
    ExifToolExe := IncludeTrailingPathDelimiter(ExtractFilePath(Application.ExeName)) + ExifToolExe;

  // Bei einer relativen Einstellung den Anwendungsordner als Basis verwenden.
  if (QpdfExe <> '') and not FileExists(QpdfExe) and
    not (ExtractFilePath(QpdfExe) <> '') then
    QpdfExe := ExtractFilePath(Application.ExeName) + QpdfExe;
  TempDir := MakeTempDir;

  Report := nil;
  InfoLines := nil;
  WaitForm := nil;
  try
    Report := TStringList.Create;
    InfoLines := TStringList.Create;
    // Temporäres Wartefenster direkt im Code erstellen – keine separate Form nötig.
    WaitForm := TForm.CreateNew(Self);
    WaitForm.Caption := 'Bitte warten';
    WaitForm.BorderStyle := bsDialog;
    WaitForm.Position := poOwnerFormCenter;
    WaitForm.PopupMode := pmExplicit;
    WaitForm.PopupParent := Self;
    WaitForm.Scaled := True;
    WaitForm.BorderIcons := [];
    WaitForm.FormStyle := fsStayOnTop;
    WaitForm.HandleNeeded;
    WaitPPI := WaitForm.CurrentPPI;
    if WaitPPI <= 0 then WaitPPI := 96;
    WaitForm.Font.Name := 'Segoe UI';
    WaitForm.Font.Size := 10;
    WaitForm.ClientWidth := MulDiv(400, WaitPPI, 96);
    WaitForm.ClientHeight := MulDiv(105, WaitPPI, 96);

    WaitLabel := TLabel.Create(WaitForm);
    WaitLabel.Parent := WaitForm;
    WaitLabel.Caption :=
      'Der PDF-Prüfbericht wird erstellt.' + sLineBreak +
      'Bitte warten. Dieser Vorgang kann einige Zeit dauern.';
    WaitLabel.Left := MulDiv(16, WaitPPI, 96);
    WaitLabel.Top := MulDiv(20, WaitPPI, 96);
    WaitLabel.AutoSize := True;
    // Auch bei abweichenden Systemschriftgrößen ausreichend Platz lassen.
    if WaitForm.ClientWidth < WaitLabel.Left * 2 + WaitLabel.Width then
      WaitForm.ClientWidth := WaitLabel.Left * 2 + WaitLabel.Width;
    if WaitForm.ClientHeight < WaitLabel.Top * 2 + WaitLabel.Height then
      WaitForm.ClientHeight := WaitLabel.Top * 2 + WaitLabel.Height;

    WaitForm.Show;
    WaitForm.Update;
    WaitLabel.Update;
    Application.ProcessMessages;

    Report.Add('FreePDF64 – PDF-Prüfbericht');
    Report.Add('===========================');
    Report.Add('');
    Report.Add('Prüfdatum: ' + DateTimeToStr(Now));
    Report.Add('Datei: ' + PdfFile);
    Report.Add('Dateigröße: ' + FormatByteString(MyFileSize(PdfFile)));
    Report.Add('');
    Report.Add('Hinweis: Die Prüfung erkennt typische technische Auffälligkeiten,');
    Report.Add('ist aber keine Garantie für vollständige Fehlerfreiheit oder Sicherheit.');

    Report.Add('');
    // 1. qpdf: PDF-Struktur prüfen.
    if FileExists(QpdfExe) then
    begin
      RunPdfTool(QpdfExe, '--check ' + PdfQuoteArg(PdfFile), QRes);
      if not QRes.Started or (QRes.ErrorText <> '') then
        QStatus := 'NICHT GEPRÜFT'
      else
        case QRes.ExitCode of
          0: QStatus := 'OK – qpdf meldet keine Fehler/Warnungen';
          2: QStatus := 'FEHLER – qpdf meldet einen Struktur-/Verarbeitungsfehler';
          3: QStatus := 'WARNUNG – qpdf meldet Warnungen';
        else
          QStatus := 'UNBEKANNT – Exitcode ' + UIntToStr(QRes.ExitCode);
        end;
    end
    else
    begin
      QRes.Started := False;
      QRes.ExitCode := Cardinal(-1);
      QRes.OutputText := '';
      QRes.ErrorText := 'qpdf.exe nicht gefunden: ' + QpdfExe;
      QStatus := 'NICHT GEPRÜFT';
    end;
    Report.Add('1. PDF-Struktur: ' + QStatus);
    if QRes.ErrorText <> '' then Report.Add('   ' + QRes.ErrorText);
    if Trim(QRes.OutputText) <> '' then
    begin
      InfoLines.Text := TrimRight(QRes.OutputText);
      for I := 0 to InfoLines.Count - 1 do
      begin
        if (Pos('WARNING:', UpperCase(InfoLines[I])) > 0) or
          (Pos('ERROR:', UpperCase(InfoLines[I])) > 0) or
          (Pos('operation succeeded with warnings', LowerCase(InfoLines[I])) > 0) or
          (Pos('operation succeeded', LowerCase(InfoLines[I])) > 0) then
          Report.Add('   ' + Trim(InfoLines[I]));
      end;
    end;

    Report.Add('');
    // 2. PDFium: Seitenzahl und Dokumenteigenschaften.
    try
      AppendPDFiumDocumentInfo(PdfFile, Report);
    except
      on E: Exception do
        Report.Add('2. Dokumentinformationen: NICHT GEPRÜFT – ' + E.Message);
    end;

    Report.Add('');
    // 3. PDFium: Textebene direkt im Dokument prüfen (keine temporäre TXT-Datei).
    try
      if PDFHasText(PdfFile) then
        TextStatus := 'Text extrahierbar'
      else
        TextStatus := 'Kein verwertbarer Text extrahiert – Scan oder Sonderfall möglich';
    except
      on E: Exception do
        TextStatus := 'Prüfung fehlgeschlagen oder nicht möglich – ' + E.Message;
    end;
    Report.Add('3. Textebene: ' + TextStatus + ' (PDFium)');

    // 4. PDFium: Anlagen im Dokument und in Seitenkommentaren auflisten.
    Report.Add('');
    Report.Add('4. Eingebettete Dateianlagen');
    InfoLines.Clear;
    try
      AttachmentStats := PDFiumAttachments(PdfFile, '', InfoLines);
      for I := 0 to InfoLines.Count - 1 do
        Report.Add('   ' + InfoLines[I]);
      if AttachmentStats.Failed > 0 then
        Report.Add('   Hinweis: Die Anlagenprüfung war nicht vollständig.');
    except
      on E: Exception do
        Report.Add('   Anlagenprüfung nicht möglich: ' + E.Message);
    end;

    // 5. PDFium: Schriftarten und Einbettungsstatus rein lesend auswerten.
    Report.Add('');
    Report.Add('5. PDF-Fonts (Schriftarten)');
    InfoLines.Clear;
    try
      ReadPDFDocumentFonts(PdfFile, InfoLines);
      for I := 0 to InfoLines.Count - 1 do
        Report.Add('   ' + InfoLines[I]);
    except
      on E: Exception do
        Report.Add('   Schriftartenprüfung nicht möglich: ' + E.Message);
    end;

    Report.Add('');
    // 6. PDF-Dokumentdaten inklusive benutzerdefinierter Info-Einträge.
    Report.Add('6. Dokumentdaten - qpdf');
    AppendQpdfDocumentInfo(QpdfExe, PdfFile, Report);

    // 7. ExifTool: PDF-Metadaten auslesen (nur lesender Zugriff auf die Quelldatei).
    // -G1 zeigt die Metadatengruppe, -a auch doppelte Tags, -s die Tag-Namen
    // und -u zus䴺lich unbekannte Tags. UTF-8 wird für die Ausgabe angefordert.
    Report.Add('');
    Report.Add('7. Metadaten (ExifTool)');
    if FileExists(ExifToolExe) then
    begin
      // Same ExifTool options as the working PDFInfoBtnClick direct call.
      // -L, -g1, cp1252 filename encoding, all metadata tags, duplicate tags,
      // and no composite tags. PdfQuoteArg safely quotes the full file path.
      RunPdfTool(ExifToolExe,
        '-L -g1 -charset filename=cp1252 -a -All:All -e ' +
        PdfQuoteArg(PdfFile), ExifRes);

      if ExifRes.Started and (ExifRes.ErrorText = '') and
        (ExifRes.ExitCode = 0) then
      begin
        if Trim(ExifRes.OutputText) <> '' then
        begin
          Report.Add('   Wesentliche Metadaten:');
          InfoLines.Text := TrimRight(ExifRes.OutputText);
          for I := 0 to InfoLines.Count - 1 do
            Report.Add('   ' + InfoLines[I]);
        end
        else
          Report.Add('ExifTool hat keine Metadaten ausgegeben.');
      end
      else
      begin
        Report.Add('Metadaten konnten nicht erfolgreich ausgelesen werden.');
        if ExifRes.ErrorText <> '' then
          Report.Add('Hinweis: ' + ExifRes.ErrorText);
        if Trim(ExifRes.OutputText) <> '' then
        begin
          InfoLines.Text := TrimRight(ExifRes.OutputText);
          for I := 0 to InfoLines.Count - 1 do
            Report.Add('   ' + InfoLines[I]);
        end;
        if ExifRes.Started and (ExifRes.ExitCode <> 0) then
          Report.Add('Exitcode: ' + UIntToStr(ExifRes.ExitCode));
      end;
    end
    else
    begin
      Report.Add('NICHT GEPR܆T: exiftool.exe wurde nicht gefunden.');
      Report.Add('Gesuchter Pfad: ' + ExifToolExe);
      Report.Add('ExifTool-Verzeichnis in den Einstellungen prüfen.');
    end;

    Report.Add('');
    Report.Add('Empfehlung: Warnungen im Kontext bewerten. Ein erfolgreicher Strukturcheck');
    Report.Add('beweist weder Barrierefreiheit noch PDF/A-Konformität oder Virenfreiheit.');
    Report.Add('Metadaten, Signaturen und sichtbare Inhalte werden nicht automatisch entfernt.');

    PaneloverPrgB.Visible := True;
    PaneloverPrgB.Caption := 'PDF-Prüfbericht';
    Memo1.Lines.Assign(Report);
    PDFReportActive := True;
    Memo1.Perform(EM_LineScroll, 0, -Memo1.Lines.Count - 1);
    ShowBottomPreview;

    // Wartefenster schließen, sobald der Prüfbericht angezeigt wird.
    if Assigned(WaitForm) then
      WaitForm.Hide;

    PDF_Erstellung.Visible := False;
    FormatBtn.Visible := False;
    PanelBottom.Visible := False;
    SetMemoButtonVisible(True);

    // Ghostscript-Optimierung als separate, ausdrücklich bestätigte Aktion.
    if FileExists(GhostscriptExe) then
    begin

      Answer := MessageDlg(
        'Prüfung abgeschlossen!' + sLineBreak + sLineBreak +
        'Möchtest du zusätzlich eine optimierte KOPIE der PDF-Datei' + sLineBreak +
        'mit Ghostscript erstellen?' + sLineBreak + sLineBreak +
        'Dabei wird die PDF-Datei technisch neu aufbereitet. Je nach' + sLineBreak +
        'Inhalt kann die Dateigröße reduziert und die interne PDF-Struktur' + sLineBreak +
        'verbessert werden. Eine Behebung aller Prüfprobleme ist jedoch' + sLineBreak +
        'nicht garantiert.' + sLineBreak + sLineBreak +
        'Die Originaldatei bleibt unverändert. Beim Optimieren können' + sLineBreak +
        'sich die Darstellung, die Druckqualität oder bestimmte PDF-' + sLineBreak +
        'Funktionen verändern. Prüfe daher die erstellte Kopie anschließend.',
           mtConfirmation, [mbYes, mbNo], 0);

      if Answer = mrYes then
      begin
        OptimizedDir := IncludeTrailingPathDelimiter(ExtractFilePath(PdfFile)) +
          'FreePDF64_Optimiert';
        if not ForceDirectories(OptimizedDir) then
        begin
          AppendMemoText(#13#10#13#10 + 'Ghostscript-Optimierung abgebrochen: ' +
            'Ausgabeordner konnte nicht erstellt werden: ' + OptimizedDir);
          Exit;
        end;
        OptimizedFile := IncludeTrailingPathDelimiter(OptimizedDir) +
          ChangeFileExt(ExtractFileName(PdfFile), '') + '_optimiert.pdf';

        // Eine alte Ausgabe entfernen, damit niemals ein veraltetes Ergebnis
        // fälschlich als frisch optimiert und nachgeprüft gemeldet wird.
        if FileExists(OptimizedFile) and not DeleteFile(OptimizedFile) then
        begin
          AppendMemoText(#13#10#13#10 + 'Ghostscript-Optimierung abgebrochen: ' +
            'Vorhandene Ausgabedatei kann nicht überschrieben werden: ' + OptimizedFile);
          Exit;
        end;

        RunPdfTool(GhostscriptExe,
          '-sDEVICE=pdfwrite -dCompatibilityLevel=1.4 -dPDFSETTINGS=/ebook ' +
          '-dNOPAUSE -dBATCH -dSAFER -sOutputFile=' + PdfQuoteArg(OptimizedFile) +
          ' ' + PdfQuoteArg(PdfFile), GSRes);

        if GSRes.Started and (GSRes.ErrorText = '') and (GSRes.ExitCode = 0) and
          FileExists(OptimizedFile) and (MyFileSize(OptimizedFile) > 0) then
        begin
          AppendMemoText(#13#10#13#10 + 'Ghostscript-Optimierung: ERFOLGREICH' +
            #13#10 + 'Ausgabedatei: ' + OptimizedFile);

          // qpdf-Nachprüfung wird nur auf der frisch erzeugten Ausgabedatei ausgeführt.
          if FileExists(QpdfExe) then
          begin
            RunPdfTool(QpdfExe, '--check ' + PdfQuoteArg(OptimizedFile), VerifyRes);
            AppendMemoText(#13#10#13#10 + 'qpdf-Nachprüfung der optimierten Datei: ');
            if not VerifyRes.Started or (VerifyRes.ErrorText <> '') then
              AppendMemoText('NICHT ERFOLGREICH AUSGEFÜHRT')
            else
              case VerifyRes.ExitCode of
                0: AppendMemoText('BESTANDEN – qpdf meldet keine Fehler/Warnungen (Exitcode 0)');
                2: AppendMemoText('FEHLGESCHLAGEN – qpdf meldet einen Fehler (Exitcode 2)');
                3: AppendMemoText('WARNUNGEN – qpdf meldet Warnungen (Exitcode 3)');
              else
                AppendMemoText('UNBEKANNTES ERGEBNIS – Exitcode ' + UIntToStr(VerifyRes.ExitCode));
              end;
            if VerifyRes.ErrorText <> '' then
              AppendMemoText(#13#10 + VerifyRes.ErrorText);
            if Trim(VerifyRes.OutputText) <> '' then
              AppendMemoText(#13#10 + Trim(VerifyRes.OutputText));
          end
          else
            AppendMemoText(#13#10#13#10 +
              'qpdf-Nachprüfung NICHT DURCHGEFÜHRT: qpdf.exe nicht gefunden: ' + QpdfExe);

          SourceSize := MyFileSize(PdfFile);
          OutputSize := MyFileSize(OptimizedFile);
          AppendMemoText(#13#10#13#10 + 'Dateigrößenvergleich:' +
            #13#10 + 'Original (unverändert): ' + FormatByteString(SourceSize) +
            #13#10 + 'Optimierte Kopie: ' + FormatByteString(OutputSize));
          if SourceSize > 0 then
            AppendMemoText(#13#10 + 'Größenänderung: ' +
              IntToStr(Round((SourceSize - OutputSize) * 100.0 / SourceSize)) + '%');
          AppendMemoText(#13#10 +
            'Hinweis: qpdf prüft die PDF-Struktur, garantiert aber keine vollständige PDF-Standardkonformität.');
        end
        else
        begin
          AppendMemoText(#13#10#13#10 + 'Ghostscript-Optimierung fehlgeschlagen.');
          if GSRes.ErrorText <> '' then AppendMemoText(#13#10 + GSRes.ErrorText);
          if Trim(GSRes.OutputText) <> '' then AppendMemoText(#13#10 + GSRes.OutputText);
        end;
      end;
    end;

    // Bericht dauerhaft sichern, damit er später über das Menü
    // erneut zur Nachkontrolle geöffnet werden kann.
    try
      Memo1.Lines.SaveToFile(PdfLastReportFileName, TEncoding.UTF8);
    except
      AppendMemoText(#13#10#13#10 +
        'Hinweis: Der Prüfbericht konnte nicht dauerhaft gespeichert werden.');
    end;

    Memo1.Perform(EM_LineScroll, 0, Memo1.Lines.Count);
    MessageDlgCenter('PDF-Prüfbericht abgeschlossen!', mtInformation, [mbOK]);
  finally
    if Assigned(WaitForm) then
      WaitForm.Free;
    Report.Free;
    InfoLines.Free;
    // Temporäre Dateien/Ordner nach dem Bericht entfernen.
    try
      RemoveDir(TempDir);
    except
      // Temporäre Reste dürfen die Anwendung nicht beeinträchtigen.
    end;
  end;
  MemoSearchOpen;
end;

procedure TFreePDF64_Form.PDFLetztenPruefberichtClick(Sender: TObject);
var
  ReportFile: string;
begin
  ReportFile := PdfLastReportFileName;
  if not FileExists(ReportFile) then
  begin
    MessageDlgCenter(
      'Es wurde noch kein gespeicherter PDF-Prüfbericht gefunden.',
      mtInformation, [mbOK]);
    Exit;
  end;

  try
    Memo1.Lines.LoadFromFile(ReportFile, TEncoding.UTF8);
  except
    on E: Exception do
    begin
      MessageDlgCenter('Der gespeicherte Prüfbericht konnte nicht gelesen werden:' +
        sLineBreak + E.Message, mtError, [mbOK]);
      Exit;
    end;
  end;

  PDFReportActive := True;
  ShowBottomPreview;
  SetMemoButtonVisible(True);
  PDF_Erstellung.Visible := False;
  FormatBtn.Visible := False;
  PanelBottom.Visible := False;

  PaneloverPrgB.Visible := True;
  PaneloverPrgB.Caption := ReportFile;

  Memo1.Perform(EM_LineScroll, 0, -Memo1.Lines.Count - 1);
  MemoSearchOpen;
end;

procedure TFreePDF64_Form.PDFPrfberichtPDFprfen1Click(Sender: TObject);
begin
  PDFFuehrerscheinClick(Sender);
end;

procedure TFreePDF64_Form.LetztenPDFPrfberichtanzeigen1Click(Sender: TObject);
begin
  PDFLetztenPruefberichtClick(Sender);
end;

procedure TFreePDF64_Form.PDF_KompressClick(Sender: TObject);
var
  PDFDatei, QPDF_ExtractFile, Zeile, EndPDF, Ziel: String;
  ProcID: Cardinal;
  F: TextFile;
  Komprimierung: Integer;

  function ActiveList: TLMDShellList;
  begin
    if LMDShellList1.Focused then Result := LMDShellList1
    else Result := LMDShellList2;
  end;

  function ActiveFolder: TLMDShellFolder;
  begin
    if LMDShellList1.Focused then Result := LMDShellFolder1
    else Result := LMDShellFolder2;
  end;

  function SelectedPDF: string;
  begin
    if ActiveList.SelCount <> 1 then Exit('');
    Result := IncludeTrailingBackslash(ActiveFolder.ActiveFolder.PathName) +
              ActiveList.Selected.Caption;
    if UpperCase(ExtractFileExt(Result)) <> '.PDF' then Result := '';
  end;

  procedure Log(const S: string);
  begin
    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + S));
  end;

  procedure ShowPDF(const FileName: string);
  begin
    if Einstellungen_Form.AnzeigenCB.Checked then
    begin
      // Keine feste Wartezeit vor dem Viewer-Start.
      OpenCreatedPDFInViewer(Filename);

      Application.ProcessMessages;
    end;
  end;

begin
  FavClose;

  // Fokus wiederherstellen
  if wcActive.Name = 'LMDShellList1' then LMDShellList1.SetFocus
  else if wcActive.Name = 'LMDShellList2' then LMDShellList2.SetFocus;

  // PDF-Datei bestimmen
  PDFDatei := SelectedPDF;
  if PDFDatei = '' then
  begin
    MessageDlgCenter(
      'PDF komprimieren: Bitte EINE PDF-Datei auswählen!',
      mtInformation, [mbOk]);
    Exit;
  end;

  // Zielverzeichnis erstellen
  if ForceDirectories(IncludeTrailingBackslash(ActiveFolder.ActiveFolder.PathName) + 'Komprimierte PDF') then
    Ziel := IncludeTrailingBackslash(ActiveFolder.ActiveFolder.PathName) + 'Komprimierte PDF';

  // QPDF-Pfad
  QPDF_ExtractFile := 'K_' + ExtractFileName(PDFDatei);
  EndPDF := IncludeTrailingBackslash(Ziel) + QPDF_ExtractFile;

  Zeile := Einstellungen_Form.Edit4.Text +
           ' --optimize-images --object-streams=generate --compression-level=9 ' +
           '--recompress-flate "' + PDFDatei + '" "' + EndPDF + '"';

  // Starte die Erstellung
  ProcID := 0;
  if RunProcess(Zeile, SW_HIDE, True, @ProcID) = 0 then
  begin
    Memo1.Lines.Text := Zeile;

    if Logdatei.Checked then
    begin
      AssignFile(F, PChar(ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt'));
      try Append(F) except Rewrite(F) end;

      Komprimierung := 100 - FileSizePercent(EndPDF, PDFDatei);

      Log(' =======> PDF-KOMPRIMIERUNG');
      Log(' -              Befehle: ' + Zeile);
      Log(' -           Quelldatei: ' + PDFDatei);
      Log(' -           Dateigröße: ' + FormatByteString(MyFileSize(PDFDatei)));
      Log(' -            Zieldatei: ' + EndPDF);
      Log(' -           Dateigröße: ' + FormatByteString(MyFileSize(EndPDF)) +
          ' (um ' + IntToStr(Komprimierung) + '% komprimiert)');

      CloseFile(F);

      AppendMemoText(#13#13 +
        'Ergebnis: "' + ExtractFileName(PDFDatei) + '" wurde um ' +
        IntToStr(Komprimierung) + '% komprimiert -> "' +
        ExtractFileName(EndPDF) + '"');

      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\confirmation.wav');

      ShowPDF(EndPDF);
    end;
  end;
end;

procedure TFreePDF64_Form.Image1Click(Sender: TObject);
begin
  if Image1.Proportional then
    Image1.Proportional := False
  else
    Image1.Proportional := True;
end;

procedure TFreePDF64_Form.InDenTrayClick(Sender: TObject);
begin
  if InDenTray.Checked then
    InDenTray.Checked := False
  else
    InDenTray.Checked := True;
end;

procedure TFreePDF64_Form.Splash1Click(Sender: TObject);
begin
  if Splash1.Checked then
  begin
    Splash1.Checked := False;
    Tray1 := True;
  end
  else
  begin
    Splash1.Checked := True;
    Tray1 := False;
  end;
end;

// Hauptfenster bei der Wiederherstellung fertig zeichnen, bevor Windows
// die Zwischenzustände anzeigt. Keine systemweite Änderung der Animationen.
procedure TFreePDF64_Form.BeginMainRestore(Buffered: Boolean;
  out Wnd: HWND; out Cloaked: Boolean);
const
  MainCloakAttribute = 13; // DWMWA_CLOAK (Windows 8 und neuer)
var
  CloakValue: BOOL;
begin
  Wnd := Handle;
  Cloaked := False;
  FRestoringMainWindow := True;
  if Buffered then
  begin
    CloakValue := True;
    Cloaked := DwmSetWindowAttribute(Wnd, MainCloakAttribute,
      @CloakValue, SizeOf(CloakValue)) >= 0;
  end;
end;

procedure TFreePDF64_Form.PaintRestoredMainWindow(Cloaked: Boolean);
begin
  if not FormLoaded or IsIconic(Handle) then Exit;
  Realign;
  Perform(WM_APP + 173, 0, 0);
  if FStatusUpdatePending then Perform(WM_APP + 175, 0, 0);
  RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or
    RDW_FRAME or RDW_ALLCHILDREN or RDW_UPDATENOW);
  if Cloaked then DwmFlush;
end;

procedure TFreePDF64_Form.EndMainRestore(Wnd: HWND; Cloaked: Boolean);
const
  MainCloakAttribute = 13;
var
  CloakValue: BOOL;
begin
  try
    if Cloaked and IsWindow(Wnd) then
    begin
      CloakValue := False;
      DwmSetWindowAttribute(Wnd, MainCloakAttribute,
        @CloakValue, SizeOf(CloakValue));
    end;
  finally
    FRestoringMainWindow := False;
    ShowVomTray := False;
  end;
end;

procedure TFreePDF64_Form.RestoreMainWindow(ForceNormal: Boolean);
var
  NeedsPainting, Cloaked: Boolean;
  Wnd: HWND;
begin
  if FRestoringMainWindow then Exit;
  // Den schnellen, bereits bewährten späteren Tray-Aufruf beibehalten.
  NeedsPainting := FInitialTrayRestore or (not TrayIcon1.Visible and
    (IsIconic(Handle) or (WindowState = wsMinimized) or not Visible));
  FInitialTrayRestore := False;
  BeginMainRestore(NeedsPainting, Wnd, Cloaked);
  try
    // OnShow darf den bereits geladenen Zustand nicht ein zweites Mal aufbauen.
    ShowVomTray := FormLoaded;
    // Bei einer normalen Taskleisten-Wiederherstellung die vorherige
    // Fensterposition und den maximierten Zustand Windows überlassen.
    if IsIconic(Wnd) and Visible and not TrayIcon1.Visible and not ForceNormal then
      Winapi.Windows.ShowWindow(Wnd, SW_RESTORE)
    else if ForceNormal or (WindowState = wsMinimized) then
      WindowState := wsNormal;
    Show;
    if NeedsPainting then PaintRestoredMainWindow(Cloaked);
  finally
    EndMainRestore(Wnd, Cloaked);
  end;

  TrayIcon1.Visible := False;
  Application.BringToFront;
  BringToFront;
  SetForegroundWindow(Handle);
end;

// Ein eigenes, unsichtbares Nachrichtenfenster bleibt bei einer
// Neuerzeugung des Hauptfenster-Handles gueltig (DPI, Fensterstil usw.).
function TFreePDF64_Form.RegisterMainHotkey: Boolean;
begin
  if FMainHotkeyHandle <> 0 then Exit(True);
  Result := False;
  try
    FMainHotkeyHandle := AllocateHWnd(MainHotkeyWindowProc);
    if FMainHotkeyHandle = 0 then Exit;
    Result := RegisterHotKey(FMainHotkeyHandle, FP_MAIN_HOTKEY_ID,
      MOD_CONTROL or MOD_ALT or FP_HOTKEY_NOREPEAT, Ord('F'));
  except
    Result := False;
  end;
  if not Result then UnregisterMainHotkey;
end;

procedure TFreePDF64_Form.UnregisterMainHotkey;
begin
  if FMainHotkeyHandle = 0 then Exit;
  UnregisterHotKey(FMainHotkeyHandle, FP_MAIN_HOTKEY_ID);
  DeallocateHWnd(FMainHotkeyHandle);
  FMainHotkeyHandle := 0;
end;

procedure TFreePDF64_Form.MainHotkeyWindowProc(var Msg: TMessage);
var Dialog: TCustomForm;
begin
  if (Msg.Msg <> WM_HOTKEY) or (Msg.WParam <> FP_MAIN_HOTKEY_ID) then
  begin
    Msg.Result := DefWindowProc(FMainHotkeyHandle, Msg.Msg, Msg.WParam, Msg.LParam);
    Exit;
  end;
  Msg.Result := 0;
  if (FMainHotkeyHandle = 0) or not FormLoaded or FExplicitExit or
     (csDestroying in ComponentState) or FRestoringMainWindow then Exit;
  try
    // Ein bereits geoeffneter modaler Dialog bleibt im Vordergrund;
    // das deaktivierte Hauptfenster darf ihm nicht den Fokus entziehen.
    if Application.ModalLevel > 0 then
    begin
      Dialog := Screen.ActiveForm;
      if Assigned(Dialog) and (Dialog <> Self) and Dialog.Visible then
      begin
        Dialog.BringToFront;
        SetForegroundWindow(Dialog.Handle);
      end;
      Exit;
    end;
    // Keine unnoetige Neuzeichnung oder Fokusverschiebung im Vordergrund.
    if Visible and not TrayIcon1.Visible and (WindowState <> wsMinimized) and
       not IsIconic(Handle) and (GetForegroundWindow = Handle) then Exit;
    // Dieselbe optimierte Routine wie fuer Taskleiste und Infobereich.
    RestoreMainWindow(False);
  except
    Application.HandleException(Self);
  end;
end;

procedure TFreePDF64_Form.MainHotkeyClick(Sender: TObject);
var Ini: TIniFile;
begin
  if FMainHotkeyHandle <> 0 then
  begin
    UnregisterMainHotkey;
    FMainHotkeyMenu.Checked := False;
  end
  else
  begin
    FMainHotkeyMenu.Checked := RegisterMainHotkey;
    if not FMainHotkeyMenu.Checked then
    begin
      FMainHotkeyMenu.Caption := FP_MAIN_HOTKEY_CAPTION + ' (nicht verfügbar)';
      MessageDlgCenter('Strg+Alt+F ist bereits belegt oder kann nicht registriert werden.',
        mtInformation, [mbOK]);
      Exit;
    end;
  end;
  FMainHotkeyMenu.Caption := FP_MAIN_HOTKEY_CAPTION;
  // Nur diese bewusst geaenderte Option sofort sichern; keine
  // Fensterpositionen, Registerkarten oder anderen Optionen ueberschreiben.
  Ini := TIniFile.Create(ExtractFilePath(Application.ExeName) + 'FreePDF64.ini');
  try
    Ini.WriteBool('Start', FP_MAIN_HOTKEY_INI, FMainHotkeyMenu.Checked);
  finally
    Ini.Free;
  end;
end;

// Einfacher Klick auf TrayIcon
procedure TFreePDF64_Form.TrayIcon1Click(Sender: TObject);
begin
  RestoreMainWindow(True);
end;

procedure TFreePDF64_Form.TrayIcon1MouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  MZiel: String;
begin
  if not FreePDF64_Notify.Ziel_FestCB.Checked then
    MZiel := Ziel
  else
    MZiel := FreePDF64_Notify.ZielEdit.Text;

  // MITTLERE MAUSTASTE ? Suchefenster öffnen
  if Button = mbMiddle then
  begin
    SearchBtn.Click;
    Exit;
  end;

  // Normales Rechtsklick ? PopupMenu öffnen mit richtigen Verzeichnisse
  if Button = mbRight then
  begin
    if MonitorBtn.ImageIndex = 54 then
      PopupMenu3.Items.Items[0].ImageIndex := 4
    else
      PopupMenu3.Items.Items[0].ImageIndex := 5;
    PopupMenu3.Items.Items[1].Caption := IncludeTrailingBackslash(FreePDF64_Notify.MonitoringFolder.Text);
    PopupMenu3.Items.Items[2].Caption := IncludeTrailingBackslash(MZiel);
  end;
end;

// Kopieren
procedure TFreePDF64_Form.Btn_CopyMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if not PtInRect(Btn_Copy.ClientRect, Point(X, Y)) then Exit;
  if Button = mbLeft then PostMessage(Handle, WM_APP + 176, 1, 0)
  else if Button = mbRight then PostMessage(Handle, WM_APP + 176, 2, 0);
end;

// Bewegen/Verschieben
procedure TFreePDF64_Form.Btn_MoveMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if not PtInRect(Btn_Move.ClientRect, Point(X, Y)) then Exit;
  if Button = mbLeft then PostMessage(Handle, WM_APP + 176, 3, 0)
  else if Button = mbRight then PostMessage(Handle, WM_APP + 176, 4, 0);
end;

procedure TFreePDF64_Form.WMTransferButton(var Msg: TMessage);
begin
  Btn_Copy.Invalidate;
  Btn_Move.Invalidate;
  case Msg.WParam of
    1: if (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) then ZipCopyOut else Kopieren1.Click;
    2: CopyTo.Click;
    3: if (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) then ZipCopyOut(True) else Bewegen1.Click;
    4: MoveTo.Click;
  end;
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

procedure ReadZipFolderStatus(const Path: string; out FileCount, DirCount: Integer;
  out TotalSize: Int64);
var
  Archive, Entry, Prefix, N, Rest, Child: string;
  Z: TZipFile;
  Names: TArray<string>;
  I, SlashPos: Integer;
  H: TZipHeader;
  Dirs: TStringList;
begin
  FileCount := 0;
  DirCount := 0;
  TotalSize := 0;
  Archive := '';
  Entry := '';
  if not SplitZipPath(Path, Archive, Entry) then
  begin
    Archive := ExcludeTrailingPathDelimiter(Path);
    if not (SameText(ExtractFileExt(Archive), '.zip') and FileExists(Archive)) then Exit;
    Entry := '';
  end;
  if IsReadOnlyArchive(Archive) then Exit;
  Prefix := StringReplace(Entry, '/', '\', [rfReplaceAll]);
  Prefix := ExcludeTrailingPathDelimiter(Prefix);
  if Prefix <> '' then Prefix := IncludeTrailingPathDelimiter(Prefix);
  Dirs := TStringList.Create;
  Z := TZipFile.Create;
  try
    Dirs.CaseSensitive := False;
    Dirs.Sorted := True;
    Dirs.Duplicates := dupIgnore;
    Z.Open(Archive, zmRead);
    Names := Z.FileNames;
    for I := 0 to High(Names) do
    begin
      N := StringReplace(Names[I], '/', '\', [rfReplaceAll]);
      if not N.StartsWith(Prefix, True) then Continue;
      Rest := Copy(N, Length(Prefix) + 1, MaxInt);
      if Rest = '' then Continue;
      SlashPos := Pos('\', Rest);
      if SlashPos > 0 then
      begin
        Child := Copy(Rest, 1, SlashPos - 1);
        if Child <> '' then Dirs.Add(Child);
        Continue;
      end;
      if (Rest <> '') and (Rest[Length(Rest)] = '\') then
      begin
        Delete(Rest, Length(Rest), 1);
        if Rest <> '' then Dirs.Add(Rest);
        Continue;
      end;
      Inc(FileCount);
      H := Z.FileInfo[I];
      Inc(TotalSize, Int64(H.UncompressedSize64));
    end;
    DirCount := Dirs.Count;
  except
    FileCount := 0;
    DirCount := 0;
    TotalSize := 0;
  end;
  Z.Free;
  Dirs.Free;
end;

function SafeZipName(const N: string): Boolean; forward;
procedure RewriteZipEntries(Paths: TStrings; const AddArchive, AddEntry: string); forward;

procedure TFreePDF64_Form.Btn_NewFolderClick(Sender: TObject);
var
  Folder: TLMDShellFolder;
  CenterControl: TWinControl;
  AList: TLMDShellList;
  J: Integer;
  PreviousIndex: Integer;
  Item: TListItem;
  BasePath, NewName, NewPath: string;
  I: Integer;
  Err: Cardinal;
  Archive, Entry, Candidate, N, RawName: string;
  InZip, Exists: Boolean;
  Z: TZipFile;
  Paths: TStringList;
begin
  if (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) then
  begin ZipModify(True); Exit; end;
  if LMDShellTree1.Focused or LMDShellList1.Focused then
    Folder := LMDShellFolder1
  else if LMDShellTree2.Focused or LMDShellList2.Focused then
    Folder := LMDShellFolder2
  else if FActiveListSide = 2 then
    Folder := LMDShellFolder2
  else
    Folder := LMDShellFolder1;
  if not Assigned(Folder.ActiveFolder) then Exit;
  BasePath := Folder.ActiveFolder.PathName;
  if Folder = LMDShellFolder1 then AList := LMDShellList1 else AList := LMDShellList2;
  InZip := ZipFolder(AList);
  if not InZip and not DirectoryExists(BasePath) then Exit;
  Archive := ''; Entry := '';
  if InZip then
  begin
    Archive := ExcludeTrailingPathDelimiter(BasePath);
    if IsReadOnlyArchive(Archive) then begin ShowMessage('Dieses Archiv ist schreibgeschützt.'); Exit; end;
    if not (SameText(ExtractFileExt(Archive), '.zip') and FileExists(Archive)) then
      if not SplitZipPath(ExcludeTrailingPathDelimiter(BasePath), Archive, Entry) then Exit;
    if IsReadOnlyArchive(Archive) then begin ShowMessage('Dieses Archiv ist schreibgeschützt.'); Exit; end;
    if Entry <> '' then Entry := IncludeTrailingPathDelimiter(Entry);
  end;
  BasePath := IncludeTrailingPathDelimiter(BasePath);
  NewName := 'Neuer Ordner';
  I := 2;
  while FileExists(BasePath + NewName) or DirectoryExists(BasePath + NewName) do
  begin
    NewName := 'Neuer Ordner (' + IntToStr(I) + ')';
    Inc(I);
  end;
  if InZip then
  begin
    Z := TZipFile.Create;
    try
      try
        Z.Open(Archive, zmRead);
        repeat
          Candidate := Entry + NewName;
          Exists := False;
          for RawName in Z.FileNames do
          begin
            N := ExcludeTrailingPathDelimiter(StringReplace(RawName, '/', '\', [rfReplaceAll]));
            if SameText(N, Candidate) or SameText(Copy(N,1,Length(Candidate)+1), Candidate+'\') then
            begin Exists := True; Break; end;
          end;
          if Exists then begin NewName := 'Neuer Ordner (' + IntToStr(I) + ')'; Inc(I); end;
        until not Exists;
      except
        on E: Exception do begin ShowMessage(E.Message); Exit; end;
      end;
    finally Z.Free; end;
  end;
  if Folder = LMDShellFolder1 then CenterControl := LMDShellList1
  else CenterControl := LMDShellList2;
  AList := TLMDShellList(CenterControl);
  PreviousIndex := -1;
  Item := AList.ItemFocused;
  if Assigned(AList.Selected) and
     ((Item = nil) or not Item.Selected) then
    Item := AList.Selected;
  if Assigned(Item) then PreviousIndex := Item.Index;
  if not UniInputQuery('Neuer Ordner', 'Ordnername:', NewName, '', False, False, CenterControl) then
  begin
    // Auswahl und Tastaturfokus ohne Aktualisierung der Liste wiederherstellen.
    if AList.CanFocus then AList.SetFocus;
    if AList.Items.Count > 0 then
    begin
      if (PreviousIndex < 0) or (PreviousIndex >= AList.Items.Count) then
        PreviousIndex := 0;
      Item := AList.Items[PreviousIndex];
      if not Item.Selected then Item.Selected := True;
      Item.Focused := True;
    end;
    Exit;
  end;
  if (NewName = '') or (NewName = '.') or (NewName = '..') or
     (NewName <> Trim(NewName)) or (Copy(NewName, Length(NewName), 1) = '.') or
     (Pos('\', NewName) > 0) or (Pos('/', NewName) > 0) or
     (Pos(':', NewName) > 0) then
  begin
    ShowMessage('Ungültiger Verzeichnisname.');
    Exit;
  end;
  NewPath := BasePath + NewName;
  if InZip then
  begin
    if not SafeZipName(Entry + NewName) then begin ShowMessage('Ungültiger Verzeichnisname.'); Exit; end;
    Paths := TStringList.Create;
    try
      try
        RewriteZipEntries(Paths, Archive, Entry + NewName);
      except
        on E: Exception do begin ShowMessage(E.Message); Exit; end;
      end;
    finally Paths.Free; end;
  end
  else if not Winapi.Windows.CreateDirectory(PChar(NewPath), nil) then
  begin
    Err := GetLastError;
    ShowMessage('Ordner konnte nicht erstellt werden: ' + SysErrorMessage(Err));
    Exit;
  end;
  RefreshBtClick(Sender);
  if AList.CanFocus then AList.SetFocus;
  for I := 0 to AList.Items.Count - 1 do
    if SameText(AList.Items[I].Caption, NewName) then
    begin
      for J := 0 to AList.Items.Count - 1 do
        if J <> I then AList.Items[J].Selected := False;
      AList.ItemIndex := I;
      AList.Selected := AList.Items[I];
      AList.Items[I].Selected := True;
      AList.Items[I].Focused := True;
      AList.Items[I].MakeVisible(False);
      Break;
    end;
end;

procedure TFreePDF64_Form.Btn_NewFolderMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Btn_NewFolder.Flat := True;
end;

procedure TFreePDF64_Form.Btn_NewFolderMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Btn_NewFolder.Flat := False;
end;

// Ermittlung des Betriebssystems
function OperatingSystemDisplayName: string;

  function GetWMIObject(const objectName: string): IDispatch;
  var
    chEaten: Integer;
    BindCtx: IBindCtx;
    Moniker: IMoniker;
  begin
    OleCheck(CreateBindCtx(0, BindCtx));
    OleCheck(MkParseDisplayName(BindCtx, PChar(objectName), chEaten, Moniker));
    OleCheck(Moniker.BindToObject(BindCtx, nil, IDispatch, Result));
  end;

  function VarToString(const Value: OleVariant): string;
  begin
    if VarIsStr(Value) then
    begin
      Result := Trim(Value);
    end
    else
    begin
      Result := '';
    end;
  end;

  function FullVersionString(const Item: OleVariant): string;
  var
    Caption, ServicePack, Version: string;
  begin
    Caption := VarToString(Item.Caption);
    ServicePack := VarToString(Item.CSDVersion);
    Version := VarToString(Item.Version);
    Result := Caption;
    if ServicePack <> '' then
    begin
      Result := Result + ' ' + ServicePack;
    end;
  end;

var
  objWMIService: OleVariant;
  colItems: OleVariant;
  Item: OleVariant;
  oEnum: IEnumvariant;
  iValue: Longword;
begin
  Try
    objWMIService := GetWMIObject('winmgmts:\\localhost\root\cimv2');
    colItems := objWMIService.ExecQuery
      ('SELECT Caption, CSDVersion, Version FROM Win32_OperatingSystem',
      'WQL', 0);
    oEnum := IUnknown(colItems._NewEnum) as IEnumvariant;
    if oEnum.Next(1, Item, iValue) = 0 then
    begin
      Result := FullVersionString(Item);
      Exit;
    end;
  Except
    // yes, I know this is nasty, but come what may I want to use the fallback code below should the WMI code fail
  End;
  (* Fallback, relies on the deprecated function GetVersionEx, reports erroneous values
    when manifest does not contain supportedOS matching the executing system *)
  Result := TOSVersion.ToString;
end;

procedure TFreePDF64_Form.Btn_RenameClick(Sender: TObject);
var
  OldPath, NewPath, NewName: string;
  Err: Cardinal;
  TreeSide, SelectionLength, I, J: Integer;
  CenterControl: TWinControl;
  TargetList: TLMDShellList;
begin
  OldPath := '';
  CenterControl := LMDShellList1;
  TargetList := nil;
  TreeSide := 0;
  if LMDShellList1.Focused and Assigned(LMDShellList1.Selected) then
  begin
    if LMDShellList1.Selected.Caption = '..' then Exit;
    OldPath := LMDShellList1.SelectedItem.PathName;
    TargetList := LMDShellList1;
  end
  else if LMDShellList2.Focused and Assigned(LMDShellList2.Selected) then
  begin
    if LMDShellList2.Selected.Caption = '..' then Exit;
    OldPath := LMDShellList2.SelectedItem.PathName;
    CenterControl := LMDShellList2;
    TargetList := LMDShellList2;
  end
  else if LMDShellTree1.Focused and Assigned(LMDShellTree1.Selected) then
  begin
    OldPath := LMDShellFolder1.ActiveFolder.PathName;
    TreeSide := 1;
  end
  else if LMDShellTree2.Focused and Assigned(LMDShellTree2.Selected) then
  begin
    OldPath := LMDShellFolder2.ActiveFolder.PathName;
    TreeSide := 2;
    CenterControl := LMDShellList2;
  end;
  if not (FileExists(OldPath) or DirectoryExists(OldPath)) then Exit;
  OldPath := ExcludeTrailingPathDelimiter(OldPath);
  NewName := ExtractFileName(OldPath);
  if (NewName = '') or (Pos(':', NewName) > 0) then Exit;
  SelectionLength := Length(NewName);
  if not DirectoryExists(OldPath) then
  begin
    var Ext := ExtractFileExt(NewName);
    if (Ext <> '') and (Length(Ext) < Length(NewName)) then
      SelectionLength := Length(NewName) - Length(Ext);
  end;
  if not UniInputQuery('Umbenennen', 'Neuer Name:', NewName, '', False, False,
    CenterControl, SelectionLength) then Exit;
  if NewName = ExtractFileName(OldPath) then Exit;
  if (NewName = '') or (NewName = '.') or (NewName = '..') or
     (NewName <> Trim(NewName)) or (Copy(NewName, Length(NewName), 1) = '.') or
     (Pos('\', NewName) > 0) or (Pos('/', NewName) > 0) or
     (Pos(':', NewName) > 0) then
  begin
    ShowMessage('Ungültiger Datei- oder Verzeichnisname.');
    Exit;
  end;

  NewPath := ExtractFilePath(OldPath) + NewName;
  if not Winapi.Windows.MoveFile(PChar(OldPath), PChar(NewPath)) then
  begin
    Err := GetLastError;
    ShowMessage('Umbenennen fehlgeschlagen: ' + SysErrorMessage(Err));
    Exit;
  end;

  if not (FileExists(NewPath) or DirectoryExists(NewPath)) then
  begin
    ShowMessage('Das Umbenennen wurde nicht bestätigt. Die Auswahl bleibt unverändert.');
    Exit;
  end;

  if TreeSide = 1 then LMDShellFolder1.ChDir(NewPath);
  if TreeSide = 2 then LMDShellFolder2.ChDir(NewPath);

  RefreshBtClick(Sender);

  // Den nativen ListView-Fokus genauso setzen wie bei "Neuer Ordner".
  // ItemIndex, Selected und Focused müssen auf denselben Eintrag zeigen,
  // damit die nächste Cursortaste von der umbenannten Datei aus weitergeht.
  if Assigned(TargetList) and (TreeSide = 0) then
  begin
    if TargetList.CanFocus then TargetList.SetFocus;
    for I := 0 to TargetList.Items.Count - 1 do
      if SameText(TargetList.Items[I].Caption, NewName) then
      begin
        for J := 0 to TargetList.Items.Count - 1 do
          if J <> I then TargetList.Items[J].Selected := False;
        TargetList.ItemIndex := I;
        TargetList.Selected := TargetList.Items[I];
        TargetList.Items[I].Selected := True;
        TargetList.Items[I].Focused := True;
        TargetList.Items[I].MakeVisible(False);
        Break;
      end;
  end;
end;

procedure TFreePDF64_Form.Btn_RenameMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Btn_Rename.Flat := True;
end;

procedure TFreePDF64_Form.Btn_RenameMouseEnter(Sender: TObject);
begin
  Btn_Rename.Hint := 'Datei oder Verzeichnis umbenennen (F2)';
end;

procedure TFreePDF64_Form.Btn_RenameMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Btn_Rename.Flat := False;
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

// JPEG richtig drehen!
procedure RotateJPEGImage(const AFilename: string; AImage: TImage);
var
  GPImage: TGPImage;
  GPGraphics: TGPGraphics;
  pPropItem: PPropertyItem;
  BufferSize: Cardinal;
  Orientation: Byte;
  RotateType: TRotateFlipType;
  w, h: Integer;
  Ratio: Double;
begin
  GPImage := TGPImage.Create(AFilename);
  try
    BufferSize := GPImage.GetPropertyItemSize(PropertyTagOrientation);
    if BufferSize > 0 then
    begin
      GetMem(pPropItem, BufferSize);
      GPImage.GetPropertyItem(PropertyTagOrientation, BufferSize, pPropItem);
      Orientation := PByte(pPropItem.Value)^;
      case Orientation of
        1:
          RotateType := RotateNoneFlipNone; // Horizontal - No rotation required
        2:
          RotateType := RotateNoneFlipX;
        3:
          RotateType := Rotate180FlipNone;
        4:
          RotateType := Rotate180FlipX;
        5:
          RotateType := Rotate90FlipX;
        6:
          RotateType := Rotate90FlipNone;
        7:
          RotateType := Rotate270FlipX;
        8:
          RotateType := Rotate270FlipNone;
      else
        RotateType := RotateNoneFlipNone; // Unknown rotation?
      end;
      if RotateType <> RotateNoneFlipNone then
        GPImage.RotateFlip(RotateType);
    end;

    // Berechne das Verhältnis für die Anzeige
    Ratio := GPImage.GetWidth / AImage.Width;
    if Ratio < GPImage.GetHeight / AImage.Height then
      Ratio := GPImage.GetHeight / AImage.Height;
    w := Round(GPImage.GetWidth / Ratio);
    h := Round(GPImage.GetHeight / Ratio);

    // Lösche das aktuelle Bild in der TImage-Komponente
    AImage.Picture.Assign(nil);
    AImage.Width := w;
    AImage.Height := h;

    // Zeichne das gedrehte Bild auf die TImage-Komponente
    GPGraphics := TGPGraphics.Create(AImage.Canvas.Handle);
    try
      GPGraphics.DrawImage(GPImage, 0, 0, w, h);
    finally
      GPGraphics.Free;
    end;
  finally
    GPImage.Free;
  end;
end;

// PS/PDF-Dateien anschauen mit Ghostscript oder...
// ZIP-Pfade nur akzeptieren, wenn das Archiv physisch existiert.
function SplitZipPath(const P: string; out Archive, Entry: string): Boolean;
var I: Integer; N, Candidate, LowerPath: string;
begin
  Result := False;
  Archive := ''; Entry := '';
  N := StringReplace(P, '/', '\', [rfReplaceAll]);
  LowerPath := LowerCase(N);
  if (Pos('.zip\', LowerPath) = 0) and (Pos('.tar\', LowerPath) = 0) and
     (Pos('.tgz\', LowerPath) = 0) and (Pos('.gz\', LowerPath) = 0) then Exit;
  for I := 1 to Length(N) do
    if N[I] = '\' then
    begin
      Candidate := Copy(N, 1, I-1);
      if IsSupportedArchive(Candidate) and FileExists(Candidate) then
      begin
        Archive := Candidate;
        Entry := Copy(N, I+1, MaxInt);
        Result := Entry <> '';
        Exit;
      end;
    end;
end;

function ZipFolder(AList: TLMDShellList): Boolean;
var P, A, E: string; F: TLMDShellFolder;
begin
  if AList = FreePDF64_Form.LMDShellList1 then F := FreePDF64_Form.LMDShellFolder1
  else F := FreePDF64_Form.LMDShellFolder2;
  Result := False;
  if not Assigned(F.ActiveFolder) then Exit;
  P := ExcludeTrailingPathDelimiter(F.ActiveFolder.PathName);
  Result := (IsSupportedArchive(P) and FileExists(P)) or SplitZipPath(P,A,E);
end;

const
  ZipCleanupSuffix = '.FreePDF64-cleanup';
  ZipCleanupHeader = 'FreePDF64 ZIP cleanup v2:';

{ Nur echte, von FreePDF64 erzeugte GUID-Verzeichnisse direkt unter TEMP.
  Unterverzeichnisse werden fuer die Registerkarten ebenfalls erkannt. }
function ZipTempRootOfPath(const Path: string): string;
var Base, P, N, Prefix, Id: string; I: Integer; G: TGUID;
begin
  Result := '';
  if (Path = '') or StartsText('::', Path) then Exit;
  try
    Base := IncludeTrailingPathDelimiter(ExpandFileName(TPath.GetTempPath));
    P := ExcludeTrailingPathDelimiter(ExpandFileName(Path));
    if not StartsText(Base, P) then Exit;
    N := Copy(P, Length(Base)+1, MaxInt);
    I := Pos('\', N);
    if I > 0 then N := Copy(N, 1, I-1);
    Prefix := 'FreePDF64-ZIP-';
    if not StartsText(Prefix, N) then Prefix := 'FreePDF64-Search-';
    if not StartsText(Prefix, N) then Exit;
    Id := Copy(N, Length(Prefix)+1, MaxInt);
    if Length(Id) <> 38 then Exit;
    G := StringToGUID(Id);
    if not SameText(GUIDToString(G), Id) then Exit;
    Result := Base + N;
  except
    // Kein gueltiger, verwalteter Temp-Pfad.
  end;
end;

function IsZipTempPath(const Path: string): Boolean;
begin
  Result := ZipTempRootOfPath(Path) <> '';
end;

function StableStartupFolder: string;
begin
  Result := IncludeTrailingBackslash(GetEnvironmentVariable('SystemDrive'));
  if (Length(Result) <> 3) or
     (GetDriveType(PChar(Result)) <> DRIVE_FIXED) then
    Result := IncludeTrailingBackslash(ExtractFileDrive(ParamStr(0)));
  if (Length(Result) <> 3) or
     (GetDriveType(PChar(Result)) <> DRIVE_FIXED) then
    Result := ExtractFilePath(ParamStr(0));
end;

function SafeSavedFolder(Ini: TIniFile; Side: Integer; const Path,
  Fallback: string): string;
var I, N: Integer; Section, Candidate: string;
begin
  if (Path <> '') and not IsZipTempPath(Path) then Exit(Path);
  // Bei einem alten Temp-Startpfad einen erreichbaren anderen Tab bevorzugen.
  Section := 'FolderTabs' + IntToStr(Side);
  N := EnsureRange(Ini.ReadInteger(Section, 'Count', 0), 0, 1000);
  for I := 0 to N-1 do
  begin
    Candidate := Ini.ReadString(Section, 'Path' + IntToStr(I), '');
    if (Candidate <> '') and not IsZipTempPath(Candidate) and
       DirectoryExists(Candidate) then Exit(Candidate);
  end;
  if (Fallback <> '') and not IsZipTempPath(Fallback) then Exit(Fallback);
  Result := StableStartupFolder;
end;

// Eine separate Markierung kollidiert weder mit Archivdateinamen noch
// mit der Uebergabe an den portablen Viewer.
procedure MarkZipRoot(const Root: string; Owner: DWORD);
begin
  TFile.WriteAllText(Root + ZipCleanupSuffix,
    ZipCleanupHeader + IntToStr(Int64(Owner)), TEncoding.ASCII);
end;

procedure ReleaseZipRootForExternalUse(const Root: string);
var Marker: string; Attr, ErrorCode: DWORD;
begin
  if Root = '' then Exit;
  Marker := Root + ZipCleanupSuffix;
  Attr := GetFileAttributes(PChar(Marker));
  if Attr = INVALID_FILE_ATTRIBUTES then
  begin
    ErrorCode := GetLastError;
    if (ErrorCode = ERROR_FILE_NOT_FOUND) or (ErrorCode = ERROR_PATH_NOT_FOUND) then Exit;
    RaiseLastOSError(ErrorCode);
  end;
  if not System.SysUtils.DeleteFile(Marker) then RaiseLastOSError;
end;

// Keine Junctions/Symlinks bei einer nachtraeglichen rekursiven Loeschung
// verfolgen. Der normale Transfer bleibt von der Zusatzpruefung unberuehrt.
function ZipTreeSafeForCleanup(const Path: string): Boolean;
var Attr: DWORD; SR: TSearchRec; Code: Integer; Child: string;
begin
  Result := False;
  Attr := GetFileAttributes(PChar(Path));
  if (Attr = INVALID_FILE_ATTRIBUTES) or
     ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then Exit;
  if (Attr and FILE_ATTRIBUTE_DIRECTORY) = 0 then Exit(True);
  Code := System.SysUtils.FindFirst(IncludeTrailingPathDelimiter(Path) + '*', faAnyFile, SR);
  if Code <> 0 then Exit(Code = ERROR_FILE_NOT_FOUND);
  try
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        Child := IncludeTrailingPathDelimiter(Path) + SR.Name;
        if not ZipTreeSafeForCleanup(Child) then Exit;
      end;
      Code := System.SysUtils.FindNext(SR);
    until Code <> 0;
    Result := Code = ERROR_NO_MORE_FILES;
  finally System.SysUtils.FindClose(SR); end;
end;

procedure DeleteZipRoot(const Root: string);
var Attr: DWORD;
begin
  if (Root = '') or not SameText(ZipTempRootOfPath(Root),
    ExcludeTrailingPathDelimiter(Root)) then Exit;
  try
    Attr := GetFileAttributes(PChar(Root));
    if (Attr <> INVALID_FILE_ATTRIBUTES) and
       ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then Exit;
    if TDirectory.Exists(Root) then
    begin
      if not FileExists(Root + ZipCleanupSuffix) and
         not ZipTreeSafeForCleanup(Root) then Exit;
      TDirectory.Delete(Root, True);
    end;
    ReleaseZipRootForExternalUse(Root);
  except
    on E: Exception do
      try
        // Nur ausdruecklich zur Loeschung freigegebene Ordner vormerken.
        if DirectoryExists(Root) then MarkZipRoot(Root, 0);
        TFile.AppendAllText(TPath.Combine(ExtractFilePath(ParamStr(0)),
          'FreePDF_Error.log'), DateTimeToStr(Now) + ' ZIP: ' + Root +
          ' - ' + E.Message + sLineBreak, TEncoding.UTF8);
      except
        OutputDebugString(PChar('FreePDF64 ZIP: ' + Root + ' - ' + E.Message));
      end;
  end;
end;

function ZipCleanupOwnerGone(Owner: Integer): Boolean;
var H: THandle;
begin
  if Owner = 0 then Exit(True); // explizite Loeschfreigabe
  if Owner < 0 then Exit(False);
  H := OpenProcess(SYNCHRONIZE, False, DWORD(Owner));
  if H = 0 then Exit(GetLastError = ERROR_INVALID_PARAMETER);
  try
    Result := WaitForSingleObject(H, 0) = WAIT_OBJECT_0;
  finally CloseHandle(H); end;
end;

function ReadZipCleanupMarker(const Name: string; out Value: string): Boolean;
var Attr: DWORD; Stream: TFileStream; Bytes: TBytes;
begin
  Result := False;
  Value := '';
  Attr := GetFileAttributes(PChar(Name));
  if (Attr = INVALID_FILE_ATTRIBUTES) or
     ((Attr and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) <> 0) then Exit;
  Stream := TFileStream.Create(Name, fmOpenRead or fmShareDenyWrite);
  try
    if (Stream.Size <= 0) or (Stream.Size > 128) then Exit;
    SetLength(Bytes, Integer(Stream.Size));
    Stream.ReadBuffer(Bytes[0], Length(Bytes));
    Value := TEncoding.ASCII.GetString(Bytes);
    Result := True;
  finally Stream.Free; end;
end;

procedure RetryPendingZipCleanup;
begin
  TThread.CreateAnonymousThread(
    procedure
    var R, Marker, Value: string; Owner: Integer; Pending: Boolean; Attr: DWORD;
    begin
      try
        for R in TDirectory.GetDirectories(TPath.GetTempPath, 'FreePDF64-*') do
          try
            if not SameText(ZipTempRootOfPath(R), R) then Continue;
            Attr := GetFileAttributes(PChar(R));
            if (Attr = INVALID_FILE_ATTRIBUTES) or
               ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then Continue;
            Pending := False;
            Marker := R + ZipCleanupSuffix;
            if ReadZipCleanupMarker(Marker, Value) then
            begin
              if StartsText(ZipCleanupHeader, Value) and
                 TryStrToInt(Copy(Value, Length(ZipCleanupHeader)+1, MaxInt), Owner) then
                Pending := ZipCleanupOwnerGone(Owner);
            end
            else if not FileExists(Marker) then
              if ReadZipCleanupMarker(TPath.Combine(R, '.FreePDF64-delete-pending'), Value) then
                Pending := Value = 'FreePDF64 ZIP cleanup v1';
            // Unmarkierte alte Ordner und bewusst behaltene Editor-/Viewer-
            // Dateien niemals allein anhand des Namens automatisch entfernen.
            if Pending and ZipTreeSafeForCleanup(R) then DeleteZipRoot(R);
          except
            on E: Exception do OutputDebugString(PChar(E.Message));
          end;
        // Nach einem Absturz zwischen Ordner- und Markerloeschung kann nur
        // noch die kleine Markierungsdatei existieren.
        for Marker in TDirectory.GetFiles(TPath.GetTempPath, 'FreePDF64-*' + ZipCleanupSuffix) do
        try
          R := Copy(Marker, 1, Length(Marker)-Length(ZipCleanupSuffix));
          if SameText(ZipTempRootOfPath(R), R) and not DirectoryExists(R) and
             ReadZipCleanupMarker(Marker, Value) and StartsText(ZipCleanupHeader, Value) and
             TryStrToInt(Copy(Value, Length(ZipCleanupHeader)+1, MaxInt), Owner) then
            if ZipCleanupOwnerGone(Owner) then System.SysUtils.DeleteFile(Marker);
        except
          on E: Exception do OutputDebugString(PChar(E.Message));
        end;
      except
        on E: Exception do OutputDebugString(PChar(E.Message));
      end;
    end).Start;
end;

function ZipTempRoot: string;
var G: TGUID;
begin
  if CreateGUID(G) <> 0 then
    raise Exception.Create('Temporärer ZIP-Name konnte nicht erstellt werden.');
  Result := TPath.Combine(TPath.GetTempPath, 'FreePDF64-ZIP-' + GUIDToString(G));
  if not ForceDirectories(Result) then RaiseLastOSError;
  try
    MarkZipRoot(Result, GetCurrentProcessId);
  except
    DeleteZipRoot(Result);
    raise;
  end;
end;

function SearchZipTempRoot: string;
begin
  Result := ZipTempRoot;
end;

function SafeZipName(const N: string): Boolean;
var Part, Base: string; C: Char;
begin
  Result := False;
  if (N = '') or (N[1] = '\') or (Pos(':',N)>0) then Exit;
  for C in N do if (Ord(C)<32) or CharInSet(C, ['<','>','"','|']) then Exit;
  for Part in N.Split(['\']) do
  begin
    if (Part = '') or (Part = '.') or (Part = '..') or
       (Part[Length(Part)] = '.') or (Part[Length(Part)] = ' ') or
       (Pos('*',Part)>0) or (Pos('?',Part)>0) then Exit;
    Base := UpperCase(Part);
    if Pos('.',Base)>0 then Base := Copy(Base,1,Pos('.',Base)-1);
    Base := TrimRight(Base);
    if (Base='CON') or (Base='PRN') or (Base='AUX') or (Base='NUL') or
       (Base='CONIN$') or (Base='CONOUT$') then Exit;
    // Nur reservierte Geraetenamen sperren, keine normalen COM-/LPT-Praefixe.
    if Length(Base) = 4 then
      if ((Copy(Base,1,3)='COM') or (Copy(Base,1,3)='LPT')) and
         CharInSet(Base[4], ['0'..'9', #$00B9, #$00B2, #$00B3]) then Exit;
  end;
  Result := True;
end;

type
  TZipSelectionReader = class
  private
    FZip: TZipFile;
    FReadOnly: TFreePDFReadArchive;
    FNames: TStringList;
    FRawNames: TArray<string>;
    FArchive: string;
    FDeferredEntries: TDictionary<string, Integer>;
    FDeferredMaterialized: TDictionary<string, Boolean>;
    FDeferredChildren: TObjectDictionary<string, TStringList>;
    FDeferredRoot: string;
    function EntrySize(Index: Integer): UInt64;
    procedure ExtractReadOnly(Index: Integer; const OutputName: string);
    procedure EnsureArchive(const A: string);
    procedure AddDeferredEntry(const Path: string; EntryIndex: Integer);
    procedure DeferredProgress(Sender: TObject; FileName: string; Header: TZipHeader; Position: Int64);
  public
    constructor Create;
    destructor Destroy; override;
    function Extract(const P, Root: string; Deferred: Boolean = False): string;
    procedure MaterializeEntry(const Path: string);
    procedure ListDeferredChildren(const Path: string; Names: TStrings);
    procedure CountSelection(const A, E: string; Seen: TStringList;
      var Files, Folders: Int64; var Total: UInt64);
  end;

constructor TZipSelectionReader.Create;
begin
  inherited;
  FZip := TZipFile.Create;
  FNames := TStringList.Create;
  FNames.CaseSensitive := False;
  FNames.Duplicates := dupAccept;
end;

destructor TZipSelectionReader.Destroy;
begin
  FDeferredChildren.Free;
  FDeferredMaterialized.Free;
  FDeferredEntries.Free;
  FNames.Free;
  FReadOnly.Free;
  FZip.Free;
  inherited;
end;

procedure TZipSelectionReader.EnsureArchive(const A: string);
var I: Integer;
begin
  if SameText(FArchive, A) then Exit;
  if Assigned(FReadOnly) then FreeAndNil(FReadOnly)
  else if FArchive <> '' then FZip.Close;
  FArchive := '';
  FNames.Sorted := False;
  FNames.Clear;
  FRawNames := nil;
  if IsReadOnlyArchive(A) then
  begin
    FReadOnly := TFreePDFReadArchive.Create(A);
    try
      SetLength(FRawNames, FReadOnly.Count);
      FNames.Capacity := Length(FRawNames);
      for I := 0 to High(FRawNames) do
      begin
        if TransferPreparationCancelled then Abort;
        FRawNames[I] := StringReplace(FReadOnly[I].Name, '/', '\', [rfReplaceAll]);
        FNames.AddObject(ExcludeTrailingPathDelimiter(FRawNames[I]), TObject(NativeInt(I)));
      end;
      FNames.Sorted := True;
      FArchive := A;
    except
      FreeAndNil(FReadOnly);
      FRawNames := nil;
      raise;
    end;
    Exit;
  end;
  FZip.Open(A, zmRead);
  try
    // FileNames ist eine Array-Eigenschaft; nur einmal pro Archiv abfragen.
    FRawNames := FZip.FileNames;
    FNames.Capacity := Length(FRawNames);
    for I := 0 to High(FRawNames) do
    begin
      if TransferPreparationCancelled then Abort;
      FRawNames[I] := StringReplace(FRawNames[I], '/', '\', [rfReplaceAll]);
      FNames.AddObject(ExcludeTrailingPathDelimiter(FRawNames[I]), TObject(NativeInt(I)));
    end;
    FNames.Sorted := True;
    FArchive := A;
  except
    FZip.Close;
    FRawNames := nil;
    raise;
  end;
end;

function TZipSelectionReader.EntrySize(Index: Integer): UInt64;
begin
  if Assigned(FReadOnly) then Result := FReadOnly[Index].Size
  else Result := FZip.FileInfo[Index].UncompressedSize64;
end;

procedure TZipSelectionReader.ExtractReadOnly(Index: Integer; const OutputName: string);
begin
  FReadOnly.Extract(Index, OutputName,
    procedure(Position, Total: Int64)
    begin
      if TransferPreparationCancelled then Abort;
      ReportZipTransferPreparation(Position, Total);
    end);
end;

// Die Auswahlzaehlung verwendet denselben Metadatenindex wie das Entpacken.
// Keine erneute Archivoeffnung fuer jede einzelne Datei.
procedure TZipSelectionReader.CountSelection(const A, E: string; Seen: TStringList;
  var Files, Folders: Int64; var Total: UInt64);
var J: Integer; Prefix: string;
  procedure AddFolder(const Name: string);
  begin
    if Seen.IndexOf(Name) < 0 then
    begin
      Seen.Add(Name);
      Inc(Folders);
    end;
  end;
  procedure CountEntry(Index: Integer);
  var K, I: Integer; N: string;
  begin
    K := NativeInt(FNames.Objects[Index]);
    N := FRawNames[K];
    if SameText(N, E) then
    begin
      Inc(Files);
      Inc(Total, EntrySize(K));
      Exit;
    end;
    if not SameText(Copy(N, 1, Length(Prefix)), Prefix) then Exit;
    AddFolder(E);
    for I := Length(Prefix) + 1 to Length(N) do
      if N[I] = '\' then AddFolder(Copy(N, 1, I-1));
    if (N <> '') and (N[Length(N)] <> '\') then
    begin
      Inc(Files);
      Inc(Total, EntrySize(K));
    end;
  end;
begin
  EnsureArchive(A);
  Seen.Clear;
  Prefix := E + '\';
  if FNames.Find(E, J) then
  begin
    while (J > 0) and SameText(FNames[J-1], E) do Dec(J);
    while (J < FNames.Count) and SameText(FNames[J], E) do
    begin CountEntry(J); Inc(J); end;
  end;
  FNames.Find(Prefix, J);
  while (J > 0) and SameText(Copy(FNames[J-1], 1, Length(Prefix)), Prefix) do Dec(J);
  while (J < FNames.Count) and SameText(Copy(FNames[J], 1, Length(Prefix)), Prefix) do
  begin CountEntry(J); Inc(J); end;
end;

// Nur den Namensbaum aufbauen, ohne Nutzdaten zu entpacken. Auch implizite
// Verzeichnisse abbilden; mehrdeutige Datei-/Ordnernamen weiterhin ablehnen.
procedure TZipSelectionReader.AddDeferredEntry(const Path: string; EntryIndex: Integer);
var Key, ParentPath, ParentKey: string; OldIndex: Integer; Children: TStringList;
begin
  if TransferPreparationCancelled then Abort;
  Key := LowerCase(Path);
  if FDeferredEntries.TryGetValue(Key, OldIndex) then
  begin
    if (EntryIndex >= 0) or (OldIndex >= 0) then
      raise Exception.Create('Mehrdeutiger ZIP-Eintrag: ' + Path);
    Exit;
  end;
  ParentPath := ExtractFileDir(Path);
  if not SameText(Path, FDeferredRoot) then
  begin
    AddDeferredEntry(ParentPath, -1);
    ParentKey := LowerCase(ParentPath);
    if not FDeferredChildren.TryGetValue(ParentKey, Children) then
    begin
      Children := TStringList.Create;
      FDeferredChildren.Add(ParentKey, Children);
    end;
    Children.Add(ExtractFileName(Path));
  end;
  FDeferredEntries.Add(Key, EntryIndex);
end;

procedure TZipSelectionReader.DeferredProgress(Sender: TObject; FileName: string;
  Header: TZipHeader; Position: Int64);
begin
  ReportZipTransferPreparation(Position, Header.UncompressedSize64);
end;

procedure TZipSelectionReader.MaterializeEntry(const Path: string);
var Index: Integer; Key: string;
begin
  if TransferPreparationCancelled then Abort;
  Key := LowerCase(Path);
  if not FDeferredEntries.TryGetValue(Key, Index) then
    raise Exception.Create('ZIP-Eintrag nicht gefunden: ' + Path);
  if FDeferredMaterialized.ContainsKey(Key) and FileExists(Path) then Exit;
  if Index < 0 then
  begin
    if not ForceDirectories(Path) then
      raise Exception.Create('ZIP-TEMP-Verzeichnis konnte nicht erstellt werden: ' + Path);
    Exit;
  end;
  if not ForceDirectories(ExtractFileDir(Path)) then
    raise Exception.Create('ZIP-TEMP-Verzeichnis konnte nicht erstellt werden: ' + Path);
  if FileExists(Path) then raise Exception.Create('Mehrdeutiger ZIP-Eintrag: ' + Path);
  if Assigned(FReadOnly) then ExtractReadOnly(Index, Path)
  else
  begin
    FZip.OnProgress := DeferredProgress;
    try
      FZip.Extract(Index, ExtractFileDir(Path), False);
    finally
      FZip.OnProgress := nil;
    end;
  end;
  if not FileExists(Path) then raise Exception.Create('ZIP-Entpacken fehlgeschlagen: ' + Path);
  FDeferredMaterialized.AddOrSetValue(Key, True);
  if TransferPreparationCancelled then Abort;
end;

procedure TZipSelectionReader.ListDeferredChildren(const Path: string; Names: TStrings);
var Children: TStringList;
begin
  if FDeferredChildren.TryGetValue(LowerCase(Path), Children) then
    Names.Assign(Children)
  else
    Names.Clear;
end;

function TZipSelectionReader.Extract(const P, Root: string; Deferred: Boolean): string;
var A,E,N,Raw,OutName,Prefix: string; J,K: Integer; Found,IsDir: Boolean;
  procedure ExtractEntry(Index: Integer);
  begin
    if TransferPreparationCancelled then Abort;
    K := NativeInt(FNames.Objects[Index]);
    Raw := FRawNames[K];
    IsDir := (Raw <> '') and (Raw[Length(Raw)] = '\');
    N := ExcludeTrailingPathDelimiter(Raw);
    if not SafeZipName(N) then raise Exception.Create('Unsicherer ZIP-Pfad: '+N);
    OutName := TPath.Combine(Root, ExtractFileName(E)+Copy(N,Length(E)+1,MaxInt));
    if Deferred then
    begin
      if IsDir then AddDeferredEntry(OutName, -1) else AddDeferredEntry(OutName, K);
    end
    else if IsDir then ForceDirectories(OutName)
    else
    begin
      ForceDirectories(ExtractFileDir(OutName));
      if FileExists(OutName) then raise Exception.Create('Mehrdeutiger ZIP-Eintrag: '+N);
      if Assigned(FReadOnly) then ExtractReadOnly(K, OutName)
      else FZip.Extract(K, ExtractFileDir(OutName), False);
      if not FileExists(OutName) then raise Exception.Create('ZIP-Entpacken fehlgeschlagen: '+N);
    end;
    Found := True;
  end;
begin
  if not SplitZipPath(P,A,E) then
    raise Exception.Create('ZIP-Eintrag kann nicht eindeutig aufgelöst werden: ' + P);
  E := ExcludeTrailingPathDelimiter(E);
  if not SafeZipName(E) then raise Exception.Create('Unsicherer ZIP-Pfad: '+E);
  EnsureArchive(A);
  Result := TPath.Combine(Root, ExtractFileName(E));
  if Deferred then
  begin
    if FDeferredEntries = nil then FDeferredEntries := TDictionary<string, Integer>.Create;
    if FDeferredMaterialized = nil then FDeferredMaterialized := TDictionary<string, Boolean>.Create;
    FDeferredMaterialized.Clear;
    if FDeferredChildren = nil then
      FDeferredChildren := TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
    FDeferredEntries.Clear;
    FDeferredChildren.Clear;
    FDeferredRoot := Result;
  end;
  Found := False;
  if FNames.Find(E,J) then
  begin
    while (J > 0) and SameText(FNames[J-1],E) do Dec(J);
    while (J < FNames.Count) and SameText(FNames[J],E) do
    begin ExtractEntry(J); Inc(J); end;
  end;
  Prefix := E+'\';
  FNames.Find(Prefix,J);
  while (J > 0) and SameText(Copy(FNames[J-1],1,Length(Prefix)),Prefix) do Dec(J);
  while (J < FNames.Count) and SameText(Copy(FNames[J],1,Length(Prefix)),Prefix) do
  begin ExtractEntry(J); Inc(J); end;
  if not Found then raise Exception.Create('ZIP-Eintrag nicht gefunden: '+E);
end;

// Der vorherige Eintrag wird erst entfernt, nachdem TransferOne beendet ist.
// Bei einem Lesefehler/Sperre bleibt er fuer die abschliessende Root-Bereinigung
// erhalten. So belegt eine grosse Mehrfachauswahl nicht komplett den TEMP-Platz.
function PrepareNextZipTransfer(Reader: TZipSelectionReader; const Source, Root: string;
  var Index: Integer; Deferred: Boolean = False): string;
var Previous: string;
begin
  if Index > 0 then
  begin
    Previous := TPath.Combine(Root, IntToStr(Index - 1));
    try
      if TDirectory.Exists(Previous) then TDirectory.Delete(Previous, True);
    except
      on E: Exception do OutputDebugString(PChar('ZIP TEMP: ' + E.Message));
    end;
  end;
  if TransferPreparationCancelled then Abort;
  Result := Reader.Extract(Source, TPath.Combine(Root, IntToStr(Index)), Deferred);
  Inc(Index);
end;

// Einzeldateien fuer F3/F4 ohne sortierten Archivindex extrahieren.
function ExtractZipPreviewFile(const P, Root: string): string;
var
  A, E, N: string;
  Z: TZipFile;
  R: TFreePDFReadArchive;
  Names: TArray<string>;
  I, EntryIndex: Integer;
begin
  if not SplitZipPath(P, A, E) then
    raise Exception.Create('ZIP-Eintrag kann nicht eindeutig aufgelöst werden: ' + P);
  if not SafeZipName(E) then
    raise Exception.Create('Unsicherer ZIP-Pfad: ' + E);
  if IsReadOnlyArchive(A) then
  begin
    R := TFreePDFReadArchive.Create(A);
    try
      EntryIndex := -1;
      for I := 0 to R.Count-1 do
        if SameText(StringReplace(R[I].Name, '/', '\', [rfReplaceAll]), E) then
        begin
          if EntryIndex >= 0 then raise Exception.Create('Mehrdeutiger Archiveintrag: ' + E);
          EntryIndex := I;
        end;
      if EntryIndex < 0 then raise Exception.Create('Datei im Archiv nicht gefunden: ' + E);
      Result := TPath.Combine(Root, ExtractFileName(E));
      R.Extract(EntryIndex, Result);
    finally R.Free; end;
    Exit;
  end;
  Z := TZipFile.Create;
  try
    Z.Open(A, zmRead);
    Names := Z.FileNames;
    EntryIndex := -1;
    for I := 0 to High(Names) do
    begin
      N := StringReplace(Names[I], '/', '\', [rfReplaceAll]);
      if not SameText(N, E) then Continue;
      if EntryIndex >= 0 then
        raise Exception.Create('Mehrdeutiger ZIP-Eintrag: ' + E);
      EntryIndex := I;
    end;
    if EntryIndex < 0 then
      raise Exception.Create('ZIP-Datei nicht gefunden: ' + E);
    Result := TPath.Combine(Root, ExtractFileName(E));
    Z.Extract(EntryIndex, Root, False);
    if not FileExists(Result) then
      raise Exception.Create('ZIP-Entpacken fehlgeschlagen: ' + E);
  finally
    Z.Free;
  end;
end;

function ZipPreviewPath(const P: string; out Root: string): string; overload;
var A,E,R: string;
begin
  Root := '';
  Result := P;
  if not SplitZipPath(P,A,E) then Exit;
  R := ZipTempRoot;
  Root := R;
  try
    Result := ExtractZipPreviewFile(P,R);
    if not FileExists(Result) then raise Exception.Create('Bitte eine Datei auswählen.');
  except
    DeleteZipRoot(R);
    raise;
  end;
end;

procedure OpenZipPDFPreview(const Source: string); forward;

procedure SearchZipImage(const Source: string);
begin
  OpenZipPDFPreview(Source);
end;

// Arbeitskopien erst nach ausdrücklicher Freigabe des Benutzers löschen.
function ZipFileDigest(const Name: string): string;
begin
  Result := THashSHA2.GetHashStringFromFile(Name);
end;

procedure ReplaceEditedZipEntry(const Archive, Entry, Edited, OriginalDigest: string);
var Z, OutZip: TZipFile; Empty: TMemoryStream; Names: TStringList;
  Root, Tmp, Raw, N, F: string; I, Found: Integer; G: TGUID;
  ArchiveLock: THandle;
begin
  Root := ''; Tmp := ''; Z := nil; OutZip := nil; Empty := nil; Names := nil;
  ArchiveLock := LockArchiveMutation;
  try
    if ZipFileDigest(Archive) <> OriginalDigest then
      raise Exception.Create('Das ZIP-Archiv wurde zwischenzeitlich geändert.');
    Root := ZipTempRoot;
    CreateGUID(G); Tmp := Archive + '.' + GUIDToString(G) + '.tmp';
    Z := TZipFile.Create; OutZip := TZipFile.Create;
    Empty := TMemoryStream.Create; Names := TStringList.Create;
    Names.Sorted := True; Names.CaseSensitive := False; Names.Duplicates := dupError;
    Z.Open(Archive, zmRead); OutZip.Open(Tmp, zmWrite); Found := 0;
    for I := 0 to Z.FileCount - 1 do
    begin
      Raw := StringReplace(Z.FileNames[I], '/', '\', [rfReplaceAll]);
      N := ExcludeTrailingPathDelimiter(Raw);
      if not SafeZipName(N) then raise Exception.Create('Unsicherer ZIP-Eintrag: ' + N);
      Names.Add(N);
      if Raw[Length(Raw)] = '\' then
        OutZip.Add(Empty, StringReplace(Raw, '\', '/', [rfReplaceAll]), zcStored)
      else if SameText(N, Entry) then
      begin
        Inc(Found); OutZip.Add(Edited, StringReplace(Raw, '\', '/', [rfReplaceAll]));
      end
      else
      begin
        F := TPath.Combine(Root, ExtractFileName(N));
        Z.Extract(I, Root, False);
        OutZip.Add(F, StringReplace(Raw, '\', '/', [rfReplaceAll]));
        if not System.SysUtils.DeleteFile(F) then RaiseLastOSError;
      end;
    end;
    OutZip.Close; Z.Close;
    if Found <> 1 then raise Exception.Create('ZIP-Eintrag nicht eindeutig gefunden.');
    if ZipFileDigest(Archive) <> OriginalDigest then
      raise Exception.Create('Das ZIP-Archiv wurde zwischenzeitlich geändert.');
    if not Winapi.Windows.MoveFileEx(PChar(Tmp), PChar(Archive), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
    Tmp := '';
    if Assigned(FreePDF64_Form) then
    begin FreePDF64_Form.FZipMetaPath[1] := ''; FreePDF64_Form.FZipMetaPath[2] := ''; end;
  finally
    Names.Free; Empty.Free; OutZip.Free; Z.Free;
    if Tmp <> '' then System.SysUtils.DeleteFile(Tmp);
    try DeleteZipRoot(Root); finally UnlockArchiveMutation(ArchiveLock); end;
  end;
end;

procedure OpenSearchEditor(const Source: string; const AEditor: string);
var Root, FileName, Args, Editor, Archive, Entry, Before, ArchiveDigest, WorkDir: string;
  Info: TShellExecuteInfo; Answer: Integer; Keep: Boolean;
begin
  Editor := AEditor;
  if (Editor = '') and Assigned(Einstellungen_Form) then Editor := Einstellungen_Form.Edit2.Text;
  if Editor = '' then Editor := 'notepad.exe';
  Root := ''; Keep := False;
  try
  try
    if SplitZipPath(Source, Archive, Entry) and not IsReadOnlyArchive(Archive) then
      ArchiveDigest := ZipFileDigest(Archive);
    FileName := ZipPreviewPath(Source, Root);
    Args := '"' + FileName + '"';
    if Root = '' then
    begin
      ShellExecute(Application.Handle, 'open', PChar(Editor), PChar(Args), nil, SW_SHOWNORMAL);
      Exit;
    end;
    Before := ZipFileDigest(FileName);
    ZeroMemory(@Info, SizeOf(Info)); Info.cbSize := SizeOf(Info);
    Info.fMask := SEE_MASK_NOCLOSEPROCESS or SEE_MASK_FLAG_NO_UI;
    Info.Wnd := Application.Handle; Info.lpVerb := 'open';
    Info.lpFile := PChar(Editor); Info.lpParameters := PChar(Args); Info.nShow := SW_SHOWNORMAL;
    WorkDir := ExtractFileDir(Archive);
    Info.lpDirectory := PChar(WorkDir);
    // Ab jetzt hat der externe Editor die Datei; auch ein Absturz darf
    // diese Arbeitskopie nicht automatisch zur Loeschung freigeben.
    ReleaseZipRootForExternalUse(Root);
    if not ShellExecuteEx(@Info) then RaiseLastOSError;
    if Info.hProcess <> 0 then CloseHandle(Info.hProcess);
    Keep := True;
    if MessageDlg('Bitte speichern und schließen Sie die Datei im Editor. Erst danach mit OK bestätigen.' + sLineBreak +
      'Arbeitskopie: ' + FileName, mtInformation, [mbOK, mbCancel], 0) <> mrOK then
    begin
      // X oder Abbrechen bedeutet nicht automatisch, dass der Editor fertig
      // ist. Erst eine ausdrueckliche Freigabe erlaubt die normale Kontrolle.
      if MessageDlg('Arbeitskopie behalten?' + sLineBreak +
        'Ja oder Abbrechen: Die Arbeitskopie bleibt erhalten.' + sLineBreak +
        'Nein: Nur wählen, wenn die Datei im Editor bereits geschlossen wurde.' + sLineBreak +
        FileName, mtConfirmation, [mbYes, mbNo, mbCancel], 0) <> mrNo then Exit;
    end;
    if ZipFileDigest(FileName) <> Before then
    begin
      if IsReadOnlyArchive(Archive) then
      begin
        MessageDlg('Das Archiv bleibt unverändert. Die bearbeitete Arbeitskopie bleibt erhalten:' + sLineBreak +
          FileName, mtInformation, [mbOK], 0);
        Exit;
      end;
      Answer := MessageDlg('Änderungen in das ZIP-Archiv übernehmen?' + sLineBreak +
        'Nein verwirft die Änderungen; Abbrechen behält die Arbeitskopie.', mtConfirmation, [mbYes, mbNo, mbCancel], 0);
      if Answer = mrCancel then Exit;
      if Answer = mrYes then ReplaceEditedZipEntry(Archive, Entry, FileName, ArchiveDigest);
    end;
    Keep := False;
  except
    on E: Exception do MessageDlg(E.Message + sLineBreak + 'Arbeitskopie: ' + FileName, mtError, [mbOK], 0);
  end;
  finally
    if not Keep then DeleteZipRoot(Root);
  end;
end;

// Die Freigabe liegt als NTFS-Datenstrom an genau dieser Vorschau-PDF.
// Ohne Freigabe darf der Viewer die Datei nicht löschen.
procedure OpenZipPDFPreview(const Source: string);
const
  Consent = 'FreePDF64 ZIP preview delete v1';
var
  PDF, Root: string;
  Stream: TFileStream;
  Bytes: TBytes;
begin
  if not MatchText(ExtractFileExt(Source), ['.pdf', '.bmp', '.jpg', '.jpeg', '.png', '.tif', '.tiff']) then Exit;
  Root := '';
  try
    PDF := ZipPreviewPath(Source, Root);
    if Root = '' then
    begin
      OpenPDFPortable(PDF);
      Exit;
    end;
    Bytes := TEncoding.ASCII.GetBytes(Consent);
    Stream := TFileStream.Create(PDF + ':FreePDF64ZipPreview', fmCreate);
    try
      Stream.WriteBuffer(Bytes[0], Length(Bytes));
    finally
      Stream.Free;
    end;
    ReleaseZipRootForExternalUse(Root);
    if OpenTemporaryPDFPortable(PDF) then Root := '';
  finally
    DeleteZipRoot(Root);
  end;
end;

function SearchZipPreview(const Source: string; out Root: string): string;
begin
  Result := ZipPreviewPath(Source, Root);
end;

procedure SearchZipCleanup(const Root: string);
begin
  DeleteZipRoot(Root);
end;

procedure SearchZipPDF(const Source: string);
begin
  OpenZipPDFPreview(Source);
end;

function SearchZipExtract(const Source, Root: string): string;
var Reader: TZipSelectionReader;
begin
  Reader := TZipSelectionReader.Create;
  try
    Result := Reader.Extract(Source, Root);
  finally
    Reader.Free;
  end;
end;

procedure RewriteZipEntries(Paths: TStrings; const AddArchive, AddEntry: string);
var Archive, A, E, N, Raw, Root, Tmp, F, P: string;
  Z, OutZip: TZipFile; Names, Targets: TStringList;
  I: Integer; G: TGUID; Age: TDateTime; Size: Int64;
  IsDir, Skip: Boolean; Empty: TMemoryStream;
  ArchiveLock: THandle;
  function ArchiveSize: Int64;
  var S: TFileStream;
  begin
    S := TFileStream.Create(Archive, fmOpenRead or fmShareDenyNone);
    try Result := S.Size; finally S.Free; end;
  end;
begin
  if (Paths.Count = 0) and (AddEntry = '') then Exit;
  Archive := AddArchive; Root := ''; Tmp := '';
  Z := nil; OutZip := nil; Names := nil; Targets := nil; Empty := nil;
  ArchiveLock := LockArchiveMutation;
  try
    Targets := TStringList.Create;
    Names := TStringList.Create;
    Names.Sorted := True; Names.CaseSensitive := False; Names.Duplicates := dupError;
    for P in Paths do
    begin
      if not SplitZipPath(P, A, E) then raise Exception.Create('ZIP-Pfad ungueltig.');
      E := ExcludeTrailingPathDelimiter(E);
      if not SafeZipName(E) then raise Exception.Create('Unsicherer ZIP-Pfad.');
      if Archive = '' then Archive := A;
      if not SameText(A, Archive) then raise Exception.Create('Mehrere Archive nicht unterstuetzt.');
      Targets.Add(E);
    end;
    if IsReadOnlyArchive(Archive) then raise Exception.Create('Dieses Archiv ist schreibgeschützt.');
    Age := TFile.GetLastWriteTimeUtc(Archive); Size := ArchiveSize;
    Root := ZipTempRoot;
    CreateGUID(G); Tmp := Archive + '.' + GUIDToString(G) + '.tmp';
    Z := TZipFile.Create; OutZip := TZipFile.Create; Empty := TMemoryStream.Create;
    Z.Open(Archive, zmRead); OutZip.Open(Tmp, zmWrite);
    for I := 0 to Z.FileCount - 1 do
    begin
      ReportArchiveProgress(Z.FileNames[I], I, Z.FileCount);
      Raw := StringReplace(Z.FileNames[I], '/', '\', [rfReplaceAll]);
      N := ExcludeTrailingPathDelimiter(Raw);
      if not SafeZipName(N) then raise Exception.Create('Unsicherer ZIP-Eintrag: ' + N);
      Names.Add(N);
      if (AddEntry <> '') and (SameText(N, AddEntry) or
        SameText(Copy(N, 1, Length(AddEntry)+1), AddEntry+'\')) then
        raise Exception.Create('Ordner bereits vorhanden.');
      Skip := False;
      for E in Targets do
        if (N = E) or (Copy(N,1,Length(E)+1) = E+'\') then
        begin Skip := True; Break; end;
      if Skip then Continue;
      IsDir := Raw[Length(Raw)] = '\';
      if IsDir then OutZip.Add(Empty, StringReplace(Raw,'\','/',[rfReplaceAll]), zcStored)
      else
      begin
        F := TPath.Combine(Root, ExtractFileName(N));
        Z.Extract(I, Root, False);
        if not FileExists(F) then raise Exception.Create('ZIP-Entpacken fehlgeschlagen.');
        OutZip.Add(F, StringReplace(N,'\','/',[rfReplaceAll]));
        if not System.SysUtils.DeleteFile(F) then RaiseLastOSError;
      end;
    end;
    if AddEntry <> '' then
    begin
      Empty.Clear;
      OutZip.Add(Empty, StringReplace(AddEntry, '\', '/', [rfReplaceAll]) + '/', zcStored);
    end;
    OutZip.Close; Z.Close;
    ReportArchiveProgress('', 1, 1);
    if TransferPreparationCancelled then Abort;
    if (TFile.GetLastWriteTimeUtc(Archive) <> Age) or (ArchiveSize <> Size) then
      raise Exception.Create('ZIP-Archiv wurde zwischenzeitlich geaendert.');
    if not Winapi.Windows.MoveFileEx(PChar(Tmp), PChar(Archive), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
    Tmp := '';
    if Assigned(FreePDF64_Form) then
    begin FreePDF64_Form.FZipMetaPath[1] := ''; FreePDF64_Form.FZipMetaPath[2] := ''; end;
  finally
    OutZip.Free; Z.Free; Names.Free; Targets.Free; Empty.Free;
    if Tmp <> '' then System.SysUtils.DeleteFile(Tmp);
    try DeleteZipRoot(Root); finally UnlockArchiveMutation(ArchiveLock); end;
  end;
end;

procedure SearchZipRemove(Paths: TStrings);
begin
  RewriteZipEntries(Paths, '', '');
end;

function SplitSearchArchivePath(const P: string; out Archive, Entry: string): Boolean;
begin
  Result := SplitZipPath(P, Archive, Entry);
end;

function GetSearchFileInfo(const ExePath, Source: string): string;
var R: TPdfToolResult;
begin
  if not RunPdfTool(ExePath, '-L -g1 -charset filename=cp1252 -a -All:All -e ' +
    PdfQuoteArg(Source), R) then
    raise Exception.Create(Trim(R.ErrorText + sLineBreak + R.OutputText));
  Result := R.OutputText;
end;

procedure NotifyEditedSearchArchive(SenderWnd: HWND; const Source: string);
var A, E: string;
begin
  if SplitZipPath(Source, A, E) then
  begin
    SHChangeNotify(SHCNE_UPDATEITEM, SHCNF_PATHW, PChar(A), nil);
    SendSearchRequest(SenderWnd, SearchRequestRefresh, 'A' + A, False);
  end;
end;

procedure TFreePDF64_Form.ZipOpenFile(Sender: TObject);
var P, Root, LocalName, A, E, WorkDir: string; Info: TShellExecuteInfo;
  procedure WatchProcess(H: THandle; const Dir: string);
  begin
    TThread.CreateAnonymousThread(
      procedure
      begin
        try
          if WaitForSingleObject(H, INFINITE) = WAIT_OBJECT_0 then
            DeleteZipRoot(Dir);
        finally CloseHandle(H); end;
      end).Start;
  end;
begin
  if not (Sender is TFreePDFZipList) then Exit;
  P := TFreePDFZipList(Sender).FocusedFilePath;
  if P = '' then Exit;
  Root := '';
  try
    LocalName := ZipPreviewPath(P, Root);
    if MatchText(ExtractFileExt(P), ['.pdf', '.bmp', '.jpg', '.jpeg', '.png', '.tif', '.tiff']) then
    begin
      DeleteZipRoot(Root); Root := ''; OpenZipPDFPreview(P); Exit;
    end;
    ZeroMemory(@Info, SizeOf(Info)); Info.cbSize := SizeOf(Info);
    Info.fMask := SEE_MASK_NOCLOSEPROCESS or SEE_MASK_FLAG_NO_UI;
    Info.Wnd := Handle; Info.lpVerb := 'open'; Info.lpFile := PChar(LocalName);
    WorkDir := ExtractFilePath(ParamStr(0));
    if SplitZipPath(P, A, E) then WorkDir := ExtractFileDir(A);
    Info.lpDirectory := PChar(WorkDir); Info.nShow := SW_SHOWNORMAL;
    ReleaseZipRootForExternalUse(Root);
    if not ShellExecuteEx(@Info) then RaiseLastOSError;
    if Info.hProcess <> 0 then WatchProcess(Info.hProcess, Root);
    // Ohne Prozesshandle keine sichere automatische Loeschung.
    Root := '';
  except
    on E: Exception do
    begin
      DeleteZipRoot(Root);
      MessageDlg(E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

// Gemeinsame Dekodierung für normale Textdateien und ZIP-Textvorschauen.
function MemoPreviewEncoding(const TextBytes: TBytes; Sample: Boolean;
  out BOMSize: Integer): TEncoding;
var
  TextEncoding: TEncoding;
  I, Pairs, LEText, BEText, Count, Lead, Needed: Integer;
  UTF8Valid: Boolean;

  function IsASCIITextByte(B: Byte): Boolean;
  begin
    Result := (B in [9, 10, 12, 13]) or ((B >= 32) and (B <= 126));
  end;
begin
  TextEncoding := nil;
  BOMSize := TEncoding.GetBufferEncoding(TextBytes, TextEncoding);
  if BOMSize > 0 then Exit(TextEncoding);

  // Unicode-Text ohne BOM (z. B. manche Protokolle oder Registry-Exporte)
  // an einem eindeutigen Nullbyte-Muster erkennen. Kein reines Raten bei
  // kurzen Dateien oder zufälligen Nullbytes in Binärdaten.
  if (Length(TextBytes) and 1) = 0 then
  begin
    Pairs := Min(Length(TextBytes) div 2, 4096);
    if Pairs >= 4 then
    begin
      LEText := 0;
      BEText := 0;
      for I := 0 to Pairs - 1 do
      begin
        if (TextBytes[2*I + 1] = 0) and IsASCIITextByte(TextBytes[2*I]) then
          Inc(LEText);
        if (TextBytes[2*I] = 0) and IsASCIITextByte(TextBytes[2*I + 1]) then
          Inc(BEText);
      end;
      if (LEText * 4 >= Pairs * 3) and (BEText * 8 <= Pairs) then
        Exit(TEncoding.Unicode);
      if (BEText * 4 >= Pairs * 3) and (LEText * 8 <= Pairs) then
        Exit(TEncoding.BigEndianUnicode);
    end;
  end;
  Count := Length(TextBytes);
  // Bei einer Stichprobe kann das letzte UTF-8-Zeichen unvollständig sein.
  if Sample and (Count > 0) then
  begin
    Lead := Count - 1;
    while (Lead > 0) and ((TextBytes[Lead] and $C0) = $80) and
      (Count - Lead < 4) do Dec(Lead);
    Needed := 1;
    if (TextBytes[Lead] >= $C2) and (TextBytes[Lead] <= $DF) then Needed := 2
    else if (TextBytes[Lead] >= $E0) and (TextBytes[Lead] <= $EF) then Needed := 3
    else if (TextBytes[Lead] >= $F0) and (TextBytes[Lead] <= $F4) then Needed := 4;
    if Count - Lead < Needed then Count := Lead;
  end;
  UTF8Valid := Count = 0;
  if Count > 0 then
    UTF8Valid := Winapi.Windows.MultiByteToWideChar(CP_UTF8,
      MB_ERR_INVALID_CHARS, PAnsiChar(@TextBytes[0]), Count, nil, 0) > 0;
  if UTF8Valid then Result := TEncoding.UTF8
  else Result := TEncoding.ANSI;
end;

const
  MemoPreviewBlockBytes = 128 * 1024;

procedure TFreePDF64_Form.MemoPreviewClear(UpdateControls: Boolean);
var
  Root: string;
begin
  FreeAndNil(FMemoPreviewStream);
  Root := FMemoPreviewRoot;
  FMemoPreviewRoot := '';
  FMemoPreviewSize := 0;
  FMemoPreviewPage := 0;
  FMemoPreviewPages := 0;
  FMemoPreviewBOM := 0;
  FMemoPreviewEncoding := nil;
  FMemoPreviewFirstChars := 0;
  FMemoPreviewWindowStart := 0;
  FMemoPreviewWindowSplit := 0;
  FMemoPreviewWindowEnd := 0;
  FMemoPreviewPercent := 0;
  FMemoPreviewFirstText := '';
  FMemoPreviewNextText := '';
  FMemoPreviewScrollFailed := False;
  FMemoPreviewKeepSearchView := False;
  if UpdateControls then MemoPreviewUpdateControls;
  DeleteZipRoot(Root);
end;

function TFreePDF64_Form.MemoPreviewBoundary(Page: Int64): Int64;
var
  P, DataSize: Int64;
  B: Byte;
  CP, UnitSize, ScanLen, I: Integer;
  Prev, Next: Word;
  Scan: TBytes;
  AtLineStart: Boolean;

  function ReadByteAt(Pos: Int64): Byte;
  begin
    FMemoPreviewStream.Position := Pos;
    FMemoPreviewStream.ReadBuffer(Result, SizeOf(Result));
  end;

  function ReadWordAt(Pos: Int64): Word;
  var
    A, C: Byte;
  begin
    A := ReadByteAt(Pos);
    C := ReadByteAt(Pos + 1);
    if CP = 1201 then Result := (Word(A) shl 8) or C
    else Result := (Word(C) shl 8) or A;
  end;

begin
  if Page <= 0 then Exit(FMemoPreviewBOM);
  DataSize := FMemoPreviewSize - FMemoPreviewBOM;
  // Erst prüfen, dann multiplizieren: auch bei großen Dateioffsets sicher.
  if Page > (DataSize - 1) div MemoPreviewBlockBytes then
    Exit(FMemoPreviewSize);
  P := Int64(FMemoPreviewBOM) + Page * MemoPreviewBlockBytes;
  CP := FMemoPreviewEncoding.CodePage;
  if CP = CP_UTF8 then
  begin
    // Grenzen nie mitten in einer UTF-8-Sequenz setzen.
    while P < FMemoPreviewSize do
    begin
      B := ReadByteAt(P);
      if (B and $C0) <> $80 then Break;
      Inc(P);
      if P - FMemoPreviewBOM - Page * MemoPreviewBlockBytes >= 3 then Break;
    end;
  end;
  UnitSize := 1;
  if (CP = 1200) or (CP = 1201) then UnitSize := 2
  else if (CP = 12000) or (CP = 12001) then UnitSize := 4;
  if (UnitSize = 2) and (P + 1 < FMemoPreviewSize) then
  begin
    Prev := ReadWordAt(P - 2);
    Next := ReadWordAt(P);
    // UTF-16-Surrogatpaar und CR/LF zusammenhalten.
    if ((Prev >= $D800) and (Prev <= $DBFF) and
        (Next >= $DC00) and (Next <= $DFFF)) or
       ((Prev = 13) and (Next = 10)) then Inc(P, 2);
  end
  else if (UnitSize = 1) and (P < FMemoPreviewSize) and
     (ReadByteAt(P - 1) = 13) and (ReadByteAt(P) = 10) then Inc(P);
  if P > FMemoPreviewSize then P := FMemoPreviewSize;

  // Die Grenze nach Möglichkeit auf einen echten Zeilenanfang legen.
  // Maximal 4 KiB zusätzlich lesen, auch bei sehr langen Zeilen.
  if P < FMemoPreviewSize then
  begin
    AtLineStart := False;
    if UnitSize = 1 then
    begin
      B := ReadByteAt(P - 1);
      AtLineStart := (B = 10) or (B = 13);
    end
    else if UnitSize = 2 then
    begin
      Prev := ReadWordAt(P - 2);
      AtLineStart := (Prev = 10) or (Prev = 13);
    end;
    if not AtLineStart and (UnitSize in [1, 2]) then
    begin
      ScanLen := 4096;
      if FMemoPreviewSize - P < ScanLen then
        ScanLen := Integer(FMemoPreviewSize - P);
      SetLength(Scan, ScanLen);
      FMemoPreviewStream.Position := P;
      if ScanLen > 0 then FMemoPreviewStream.ReadBuffer(Scan[0], ScanLen);
      I := 0;
      while I + UnitSize <= ScanLen do
      begin
        if UnitSize = 1 then Next := Scan[I]
        else if CP = 1201 then Next := (Word(Scan[I]) shl 8) or Scan[I + 1]
        else Next := (Word(Scan[I + 1]) shl 8) or Scan[I];
        if Next = 10 then
        begin
          Inc(P, I + UnitSize);
          Break;
        end;
        Inc(I, UnitSize);
      end;
    end;
  end;
  Result := P;
end;

procedure TFreePDF64_Form.MemoPreviewShowPage(Page: Int64;
  AutoDirection: Integer);
var
  FirstText, NextText: string;
  WindowStart, WindowSplit, WindowEnd: Int64;
  OldTop, OldSelStart, OldSelEnd, OldFirstChars, ShiftChars,
    NewTop, SelStart, SelEnd, NewLength, TargetLine, FirstLine: Integer;

  function ReadPart(A, B: Int64): string;
  var
    Bytes: TBytes;
    Lines: TStringList;
  begin
    // Nur einen begrenzten Abschnitt lesen; keine Ganzdatei im Speicher.
    SetLength(Bytes, Integer(B - A));
    FMemoPreviewStream.Position := A;
    if Length(Bytes) > 0 then FMemoPreviewStream.ReadBuffer(Bytes[0], Length(Bytes));
    Lines := TStringList.Create;
    try
      Lines.Text := FMemoPreviewEncoding.GetString(Bytes);
      Result := Lines.Text;
    finally
      Lines.Free;
    end;
  end;

begin
  if not Assigned(FMemoPreviewStream) then Exit;
  if (Page < 0) or (Page >= FMemoPreviewPages) then Exit;
  if FMemoPreviewStream.Size <> FMemoPreviewSize then
    raise EStreamError.Create('Die Datei wurde in der Zwischenzeit geändert. Bitte Vorschau neu öffnen.');

  // Zwei benachbarte Abschnitte im Memo halten. Beim Wechsel bleibt einer
  // davon erhalten; dadurch lässt sich die sichtbare Textposition übernehmen.
  OldFirstChars := FMemoPreviewFirstChars;
  OldTop := 0;
  OldSelStart := 0;
  OldSelEnd := 0;
  if AutoDirection <> 0 then
  begin
    FirstLine := Integer(Memo1.Perform(EM_GETFIRSTVISIBLELINE, 0, 0));
    OldTop := Max(0, Integer(Memo1.Perform(EM_LINEINDEX, WPARAM(FirstLine), 0)));
    OldSelStart := Memo1.SelStart;
    OldSelEnd := OldSelStart + Memo1.SelLength;
  end;
  // Bei einem automatischen Wechsel nur den neuen Abschnitt nachladen.
  // Der überlappende Abschnitt liegt bereits dekodiert im Speicher.
  WindowStart := MemoPreviewBoundary(Page);
  WindowSplit := MemoPreviewBoundary(Page + 1);
  WindowEnd := WindowSplit;
  if AutoDirection > 0 then
    FirstText := FMemoPreviewNextText
  else
    FirstText := ReadPart(WindowStart, WindowSplit);
  NextText := '';
  if Page < FMemoPreviewPages - 1 then
  begin
    WindowEnd := MemoPreviewBoundary(Page + 2);
    if AutoDirection < 0 then NextText := FMemoPreviewFirstText
    else NextText := ReadPart(WindowSplit, WindowEnd);
  end;

  FMemoPreviewLoading := True;
  FMemoPreviewKeepSearchView := True;
  Memo1.Perform(WM_SETREDRAW, 0, 0);
  try
    Memo1.Text := FirstText + NextText;
    FMemoPreviewPage := Page;
    FMemoPreviewWindowStart := WindowStart;
    FMemoPreviewWindowSplit := WindowSplit;
    FMemoPreviewWindowEnd := WindowEnd;
    FMemoPreviewFirstChars := Length(FirstText);
    FMemoPreviewFirstText := FirstText;
    FMemoPreviewNextText := NextText;
    FMemoPreviewScrollFailed := False;
    if AutoDirection = 0 then
      MemoSelectAndScroll(0, 0)
    else
    begin
      if AutoDirection > 0 then ShiftChars := -OldFirstChars
      else ShiftChars := FMemoPreviewFirstChars;
      NewLength := Memo1.GetTextLen;
      NewTop := EnsureRange(OldTop + ShiftChars, 0, NewLength);
      SelStart := OldSelStart + ShiftChars;
      SelEnd := OldSelEnd + ShiftChars;
      if (SelStart < 0) or (SelEnd > NewLength) then
      begin
        SelStart := NewTop;
        SelEnd := NewTop;
      end;
      // Zeichenoffset auf die umgebrochenen Zeilen des neuen Fensters abbilden.
      TargetLine := Integer(Memo1.Perform(EM_LINEFROMCHAR, WPARAM(NewTop), 0));
      Memo1.Perform(EM_SETSEL, WPARAM(SelStart), LPARAM(SelEnd));
      FirstLine := Integer(Memo1.Perform(EM_GETFIRSTVISIBLELINE, 0, 0));
      if TargetLine >= 0 then
        Memo1.Perform(EM_LINESCROLL, 0, LPARAM(TargetLine - FirstLine));
    end;
  finally
    Memo1.Perform(WM_SETREDRAW, 1, 0);
    FMemoPreviewLoading := False;
    RedrawWindow(Memo1.Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_FRAME);
  end;
  MemoPreviewUpdateControls;
end;

procedure TFreePDF64_Form.LoadMemoFilePreview(const FileName: string; var TempRoot: string);
var
  Stream: TFileStream;
  Bytes: TBytes;
  TextEncoding: TEncoding;
  BOMSize, ReadSize: Integer;
  FileSize: Int64;
  Lines: TStringList;
begin
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    FileSize := Stream.Size;
    ReadSize := MemoPreviewBlockBytes;
    if FileSize < ReadSize then ReadSize := Integer(FileSize);
    SetLength(Bytes, ReadSize);
    if ReadSize > 0 then Stream.ReadBuffer(Bytes[0], ReadSize);
    TextEncoding := MemoPreviewEncoding(Bytes, FileSize > ReadSize, BOMSize);
    MemoPreviewClear;
    if FileSize <= ReadSize then
    begin
      // Kleine Dateien: unveränderte vollständige Vorschau und Suche.
      Lines := TStringList.Create;
      FMemoPreviewLoading := True;
      try
        if ReadSize > BOMSize then
          Lines.Text := TextEncoding.GetString(Bytes, BOMSize, ReadSize - BOMSize)
        else Lines.Clear;
        Memo1.Lines.Assign(Lines);
      finally
        FMemoPreviewLoading := False;
        Lines.Free;
      end;
      Exit;
    end;

    FMemoPreviewStream := Stream;
    Stream := nil;
    FMemoPreviewRoot := TempRoot;
    TempRoot := '';
    FMemoPreviewSize := FileSize;
    FMemoPreviewEncoding := TextEncoding;
    FMemoPreviewBOM := BOMSize;
    FMemoPreviewPages := (FileSize - BOMSize - 1) div MemoPreviewBlockBytes + 1;
    try
      // Ein vollständig in die vorige Seite verschobenes Zeichen darf
      // keine leere letzte Seite erzeugen.
      if (FMemoPreviewPages > 1) and
         (MemoPreviewBoundary(FMemoPreviewPages - 1) >= FileSize) then
        Dec(FMemoPreviewPages);
      MemoPreviewShowPage(0);
    except
      MemoPreviewClear;
      raise;
    end;
  finally
    Stream.Free;
  end;
end;

procedure TFreePDF64_Form.MemoPreviewUpdateControls;
var
  Paged: Boolean;
begin
  if not Assigned(FMemoPageJump) or (csDestroying in ComponentState) then Exit;
  Paged := Assigned(FMemoPreviewStream);
  FMemoPageJump.Visible := Paged;
  if Paged then
  begin
    FMemoSearchEdit.TextHint := 'Im angezeigten Text suchen';
    MemoPreviewUpdatePosition;
  end
  else
    FMemoSearchEdit.TextHint := 'Im Ausgabebereich suchen';
end;

procedure TFreePDF64_Form.MemoPreviewUpdatePosition;
var
  FirstLine, TopChar, RemainingChars: Integer;
  BytePos: Double;
  S: string;
begin
  if (csDestroying in ComponentState) or not Assigned(FMemoPageJump) or
     not Assigned(FMemoPreviewStream) or FMemoPreviewLoading or
     not Memo1.HandleAllocated or (FMemoPreviewSize <= FMemoPreviewBOM) then Exit;
  FirstLine := Integer(Memo1.Perform(EM_GETFIRSTVISIBLELINE, 0, 0));
  TopChar := Max(0, Integer(Memo1.Perform(EM_LINEINDEX, WPARAM(FirstLine), 0)));
  // Die native Scrollposition bezieht sich nur auf das geladene Textfenster.
  // Zeichenposition auf die tatsächlichen Dateigrenzen interpolieren.
  if (FMemoPreviewPage = 0) and (TopChar = 0) then
    FMemoPreviewPercent := 0
  else if (FMemoPreviewWindowEnd >= FMemoPreviewSize) and
          MemoPreviewAtScrollEdge(1, True) then
    FMemoPreviewPercent := 100
  else
  begin
    if TopChar <= FMemoPreviewFirstChars then
      BytePos := FMemoPreviewWindowStart +
        (FMemoPreviewWindowSplit - FMemoPreviewWindowStart) *
        (TopChar / Max(1, FMemoPreviewFirstChars))
    else
    begin
      RemainingChars := Length(FMemoPreviewNextText);
      BytePos := FMemoPreviewWindowSplit +
        (FMemoPreviewWindowEnd - FMemoPreviewWindowSplit) *
        (Min(TopChar - FMemoPreviewFirstChars, RemainingChars) /
          Max(1, RemainingChars));
    end;
    FMemoPreviewPercent := EnsureRange(Integer(Round(
      100.0 * (BytePos - FMemoPreviewBOM) /
      (FMemoPreviewSize - FMemoPreviewBOM))), 0, 99);
  end;
  S := IntToStr(FMemoPreviewPercent) + ' %';
  if FMemoPageJump.Caption <> S then FMemoPageJump.Caption := S;
end;

procedure TFreePDF64_Form.MemoPreviewPageClick(Sender: TObject);
var
  N, TargetChar, TargetLine, FirstLine: Integer;
  Page, TargetByte, DataSize: Int64;
  S: string;
begin
  if TransferUIActive or not Assigned(FMemoPreviewStream) then Exit;
  S := IntToStr(FMemoPreviewPercent);
  if not InputQuery('Dateiposition', 'Gehe zu (0 bis 100 %):', S) then Exit;
  if not TryStrToInt(Trim(S), N) or (N < 0) or (N > 100) then
  begin
    MessageDlgCenter('Bitte einen Wert von 0 bis 100 eingeben.', mtInformation, [mbOK]);
    Exit;
  end;
  try
    if N = 100 then
    begin
      MemoPreviewShowPage(FMemoPreviewPages - 1);
      MemoSelectAndScroll(Memo1.GetTextLen, Memo1.GetTextLen);
    end
    else
    begin
      DataSize := FMemoPreviewSize - FMemoPreviewBOM;
      // Ganzzahlberechnung ohne Überlauf bei großen Dateien.
      TargetByte := FMemoPreviewBOM + (DataSize div 100) * N +
        ((DataSize mod 100) * N) div 100;
      Page := Min((TargetByte - FMemoPreviewBOM) div MemoPreviewBlockBytes,
        FMemoPreviewPages - 1);
      if (Page > 0) and (MemoPreviewBoundary(Page) > TargetByte) then Dec(Page);
      MemoPreviewShowPage(Page);
      if TargetByte <= FMemoPreviewWindowSplit then
        TargetChar := Round(FMemoPreviewFirstChars *
          (Max(Int64(0), TargetByte - FMemoPreviewWindowStart) /
          Max(Int64(1), FMemoPreviewWindowSplit - FMemoPreviewWindowStart)))
      else
        TargetChar := FMemoPreviewFirstChars + Round(Length(FMemoPreviewNextText) *
          (Min(TargetByte, FMemoPreviewWindowEnd) - FMemoPreviewWindowSplit) /
          Max(Int64(1), FMemoPreviewWindowEnd - FMemoPreviewWindowSplit));
      TargetChar := EnsureRange(TargetChar, 0, Memo1.GetTextLen);
      Memo1.Perform(EM_SETSEL, WPARAM(TargetChar), LPARAM(TargetChar));
      TargetLine := Integer(Memo1.Perform(EM_LINEFROMCHAR, WPARAM(TargetChar), 0));
      FirstLine := Integer(Memo1.Perform(EM_GETFIRSTVISIBLELINE, 0, 0));
      if TargetLine >= 0 then
        Memo1.Perform(EM_LINESCROLL, 0, LPARAM(TargetLine - FirstLine));
    end;
    MemoPreviewUpdatePosition;
    if Memo1.CanFocus then Memo1.SetFocus;
  except
    on E: Exception do MessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

function TFreePDF64_Form.MemoPreviewKey(Key: Word; Shift: TShiftState): Boolean;
var
  N: Int64;
begin
  Result := False;
  if not Assigned(FMemoPreviewStream) or TransferUIActive then Exit;
  N := FMemoPreviewPage;
  if (Shift = [ssCtrl]) and (Key in [VK_PRIOR, VK_NEXT]) then
  begin
    if Key = VK_PRIOR then Dec(N) else Inc(N);
  end
  else if (Shift = []) and (Key in [VK_HOME, VK_END]) and
     (Memo1.Focused or (Assigned(FMemoSearchEdit) and FMemoSearchEdit.Focused
       and (FMemoSearchEdit.GetTextLen = 0))) then
  begin
    if Key = VK_HOME then N := 0 else N := FMemoPreviewPages - 1;
  end
  else Exit;
  Result := True;
  try
    if (N >= 0) and (N < FMemoPreviewPages) and (N <> FMemoPreviewPage) then
      MemoPreviewShowPage(N);
    if (Shift = []) and (Key = VK_HOME) then MemoSelectAndScroll(0, 0);
    if (Shift = []) and (Key = VK_END) then
      MemoSelectAndScroll(Memo1.GetTextLen, Memo1.GetTextLen);
    MemoPreviewUpdatePosition;
  except
    on E: Exception do MessageDlg(E.Message, mtError, [mbOK], 0);
  end;
end;

// F3 aus den Suchergebnissen: eine Textvorschau ohne Verzeichniswechsel.
function TFreePDF64_Form.PreviewSearchText(const Source: string): Boolean;
var
  Root, LocalName: string;
begin
  Result := False;
  if TransferUIActive or DirectoryExists(Source) or
     MatchText(ExtractFileExt(Source), ['.pdf', '.bmp', '.jpg', '.jpeg',
       '.png', '.tif', '.tiff']) then Exit;
  // ZIP-Archive sind Binärdateien und keine Memo-Textvorschau.
  if IsSupportedArchive(Source) then
    raise Exception.Create('Archive können nicht als Text angezeigt werden.');
  Root := '';
  try
    LocalName := ZipPreviewPath(Source, Root);
    if not FileExists(LocalName) then Exit;
    LoadMemoFilePreview(LocalName, Root);

    FavClose;
    if TrayIcon1.Visible or FInitialTrayRestore or not Visible or
       (WindowState = wsMinimized) or IsIconic(Handle) then
      RestoreMainWindow(False)
    else
    begin
      Show;
      BringToFront;
    end;
    PDFReportActive := False;
    FTextPreviewSource := nil;
    FZipTextPreviewSide := 0;
    FInfoPreviewSource := nil;
    FInfoPreviewName := '';
    MemoSearchClear(False);
    PaneloverPrgB.Visible := True;
    PaneloverPrgB.Caption := Source;
    ShowBottomPreview;
    PDF_Erstellung.Visible := False;
    FormatBtn.Visible := False;
    PanelBottom.Visible := False;
    SetMemoButtonVisible(True);
    MemoSelectAndScroll(0, 0);
    MemoSearchOpen;
    Result := True;
  finally
    DeleteZipRoot(Root);
  end;
end;

procedure TFreePDF64_Form.ZipPreviewCommand(EditMode: Boolean);
var Paths: TStringList; P, Root, LocalName: string;
begin
  if not (FActiveListSide in [1, 2]) or not Assigned(FZipViews[FActiveListSide]) then Exit;
  Paths := TStringList.Create;
  try
    FZipViews[FActiveListSide].SelectedFilePaths(Paths);
    for P in Paths do
    try
      if EditMode then OpenSearchEditor(P)
      else if IsSupportedArchive(P) then
      begin
        MessageDlgCenter('Archive können nicht als Text angezeigt werden.',
          mtInformation, [mbOK]);
        Break;
      end
      else if MatchText(ExtractFileExt(P), ['.pdf', '.bmp', '.jpg', '.jpeg', '.png', '.tif', '.tiff']) then
        OpenZipPDFPreview(P)
      else
      begin
        Root := '';
        try
          LocalName := ZipPreviewPath(P, Root);
    MemoSearchClear(False);
    LoadMemoFilePreview(LocalName, Root);

    if Memo1.Lines.Count > 0 then
    begin
      PaneloverPrgB.Visible := True;
      PaneloverPrgB.Caption := P;

      ShowBottomPreview;

      PDF_Erstellung.Visible := False;
      FormatBtn.Visible      := False;
      PanelBottom.Visible    := False;

      SetMemoButtonVisible(True);
      FTextPreviewSource := nil;
      FZipTextPreviewSide := FActiveListSide;
      MemoSearchOpen;
    end
;
          Break; // Wie im normalen Dateifenster nur eine Textvorschau.
        finally DeleteZipRoot(Root); end;
      end;
    except
      on E: Exception do MessageDlg(E.Message, mtError, [mbOK], 0);
    end;
  finally Paths.Free; end;
end;

procedure TFreePDF64_Form.Btn_ViewClick(Sender: TObject);
var
  I, Side: Integer;
  Param, Path: string;
  PreviewSource: TLMDShellList;
  PreviewFolder: TLMDShellFolder;
  Rows: TArray<Integer>;
  Paths: TStringList;
  PreviewRoot, OriginalPath: string;
begin
  if (FActiveListSide in [1, 2]) and Assigned(FZipViews[FActiveListSide]) then
  begin ZipPreviewCommand(False); Exit; end;
  if LMDShellList1.Focused then
  begin
    Side := 1;
    PreviewSource := LMDShellList1;
    PreviewFolder := LMDShellFolder1;
  end
  else if LMDShellList2.Focused then
  begin
    Side := 2;
    PreviewSource := LMDShellList2;
    PreviewFolder := LMDShellFolder2;
  end
  else
    Exit;
  if PreviewSource.IsEditing then Exit;

  // Rote Markierungen haben Vorrang vor dem blauen Cursor.
  // FileOperationRows schliesst den kuenstlichen Eltern-Eintrag bereits aus.
  Rows := FileOperationRows(PreviewSource, PreviewFolder, Side);
  if Length(Rows) = 0 then
  begin
    if Assigned(FMarkedPaths[Side]) and (FMarkedPaths[Side].Count > 0) then Exit;
    I := ListView_GetNextItem(PreviewSource.Handle, -1, LVNI_FOCUSED);
    if (I < 0) or (I >= PreviewSource.Items.Count) then Exit;
    if PreviewSource.Items[I].Caption = '..' then Exit;
    SetLength(Rows, 1);
    Rows[0] := I;
  end;
  Paths := TStringList.Create;
  try
    if not CollectOperationPaths(PreviewSource, Rows, Paths) then Exit;
    // Verzeichnisse (auch in einer Mehrfachmarkierung) nie als Datei laden.
    for I := Paths.Count - 1 downto 0 do
      if (Paths[I] = '') or
         (ExtractFileName(ExcludeTrailingPathDelimiter(Paths[I])) = '..') or
         DirectoryExists(Paths[I]) then
        Paths.Delete(I);
    if Paths.Count = 0 then Exit;
    Auswahl := Paths[0];

    // ZIP-Dateien niemals als Text laden (auch nicht bei großen Archiven).
    if IsSupportedArchive(Auswahl) then
    begin
      MessageDlgCenter('Archive mit Enter öffnen.', mtInformation, [mbOK]);
      Exit;
    end;

    PreviewRoot := '';
    OriginalPath := Auswahl;
    try
    try
      if not MatchText(ExtractFileExt(Auswahl), ['.pdf', '.bmp', '.jpg', '.jpeg', '.png', '.tif', '.tiff']) then
        Auswahl := ZipPreviewPath(Auswahl, PreviewRoot);
      if ZipFolder(PreviewSource) and not MatchText(ExtractFileExt(Auswahl), ['.pdf', '.bmp', '.jpg', '.jpeg', '.png', '.tif', '.tiff']) and not FileExists(Auswahl) then
        raise Exception.Create('ZIP-Pfad nicht auflösbar: ' + Auswahl);
    except
      on E: Exception do begin MessageDlg(E.Message, mtError, [mbOK], 0); Exit; end;
    end;

    // Bilder wie PDFs im portablen Viewer anzeigen.
    if MatchText(ExtractFileExt(OriginalPath), ['.bmp', '.jpg', '.jpeg', '.png', '.tif', '.tiff']) then
    begin
      for Path in Paths do
        OpenZipPDFPreview(Path);
      Exit;
    end;

    // Alle markierten PDFs ueber die vorhandene Viewer-Weiterleitung oeffnen.
    if SameText(ExtractFileExt(Auswahl), '.pdf') then
    begin
      for Path in Paths do
        OpenZipPDFPreview(Path);
      Exit;
    end;

    if (Uppercase(ExtractFileExt(Auswahl)) = ('.PRN')) or
      (Uppercase(ExtractFileExt(Auswahl)) = ('.PS')) then
    begin
      Ghostscript := Einstellungen_Form.Edit1.Text;

      Param := '-dSAFER -dBATCH -r120 -dAutoRotatePages=/PageByPage "' +
        Auswahl + '"';

      ShellExecute(
        Application.Handle,
        'open',
        PChar(Ghostscript),
        PChar(Param),
        '',
        SW_HIDE
      );

      MessageDlgCenter('Anzeigen beendet!', mtInformation, [mbOk]);
      KillTask(Ghostscript);
    end
    else
    begin
      try
        MemoSearchClear(False);
        LoadMemoFilePreview(Auswahl, PreviewRoot);
      except
        on E: Exception do
        begin
          MessageDlg(E.Message, mtError, [mbOK], 0);
          Exit;
        end;
      end;

      if Memo1.Lines.Count > 0 then
      begin
        PaneloverPrgB.Visible := True;
        PaneloverPrgB.Caption := OriginalPath;

        ShowBottomPreview;

        PDF_Erstellung.Visible := False;
        FormatBtn.Visible      := False;
        PanelBottom.Visible    := False;

        SetMemoButtonVisible(True);
        FZipTextPreviewSide := 0;
        FTextPreviewSource := PreviewSource;
        MemoSearchOpen;
      end
      else
      begin
        if FBottomPreviewActive or
           (not FBottomCollapsed and (PDFPanel.Height > PDFPanelH)) then
          MemoBtnClick(Sender);
      end;
    end;
    finally
      DeleteZipRoot(PreviewRoot);
    end;
  finally
    Paths.Free;
  end;
end;

procedure TFreePDF64_Form.Btn_ViewMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Btn_View.Flat := True;
end;

procedure TFreePDF64_Form.Btn_ViewMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  Btn_View.Flat := False;
end;

// Rechtsklick auf TImage
procedure TFreePDF64_Form.Image1ContextPopup(Sender: TObject; MousePos: TPoint;
  var Handled: Boolean);
begin
  Auswahl := LMDShellList1.SelectedItem.PathName;
  RotateJPEGImage(Auswahl, Image1);
end;

procedure TFreePDF64_Form.Image2Click(Sender: TObject);
begin
  if Image2.Proportional then
    Image2.Proportional := False
  else
    Image2.Proportional := True;
end;

procedure TFreePDF64_Form.Image2ContextPopup(Sender: TObject; MousePos: TPoint;
  var Handled: Boolean);
begin
  Auswahl := LMDShellList2.SelectedItem.PathName;
  RotateJPEGImage(Auswahl, Image2);
end;

procedure TFreePDF64_Form.Btn_DeleteClick(Sender: TObject);
var
  Liste: TLMDShellList;
  Paths: TStringList;
  I: Integer;
  P, A, E: string;
begin
  if (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) then
  begin ZipModify(False); Exit; end;
  if (Assigned(FZipViews[1]) or Assigned(FZipViews[2])) and
     not ((LMDShellList1.Focused and not Assigned(FZipViews[1])) or
          (LMDShellList2.Focused and not Assigned(FZipViews[2]))) then Exit;
  // Der Löschen-Button kann den Fokus von der Dateiliste übernehmen.
  Liste := nil;
  if LMDShellList1.Focused then
    Liste := LMDShellList1
  else if LMDShellList2.Focused then
    Liste := LMDShellList2
  else if wcPrevious = LMDShellList1 then
    Liste := LMDShellList1
  else if wcPrevious = LMDShellList2 then
    Liste := LMDShellList2;

  if (Liste = nil) or Liste.IsEditing then Exit;

  if ZipFolder(Liste) then
  begin
    if Liste = LMDShellList1 then ApplyMarkedSelection(Liste, LMDShellFolder1, 1)
    else ApplyMarkedSelection(Liste, LMDShellFolder2, 2);
    if Liste.SelCount = 0 then Exit;
    Paths := TStringList.Create;
    try
      for I := 0 to Liste.SelCount - 1 do
      begin
        P := Liste.SelectedItems[I].PathName;
        if SplitZipPath(P, A, E) and SafeZipName(ExcludeTrailingPathDelimiter(E)) then
          Paths.Add(P);
      end;
      if Paths.Count = 0 then Exit;
      if MessageDlg('Ausgewählte Einträge endgültig aus dem ZIP-Archiv löschen?',
        mtWarning, [mbYes, mbNo], 0, mbYes) <> mrYes then Exit;
      try
        SearchZipRemove(Paths);
        RefreshBtClick(Sender);
        if Liste.CanFocus then Liste.SetFocus;
      except
        on Ex: Exception do ShowMessage(Ex.Message);
      end;
    finally Paths.Free; end;
    Exit;
  end;

  DeleteFileSelection(Liste, False);
end;

procedure TFreePDF64_Form.Btn_DeleteMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Btn_Delete.Flat := True;
end;

procedure TFreePDF64_Form.Btn_DeleteMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Btn_Delete.Flat := False;
end;

procedure TFreePDF64_Form.AbbrechenPnClick(Sender: TObject);
begin
  AbbrechenPn.BevelOuter := BvLowered;
  if FAbbrechen = True then
    FAbbrechen := False
  else
    FAbbrechen := True;
end;

procedure TFreePDF64_Form.Aktualisieren1Click(Sender: TObject);
begin
  RefreshBt.Click;
end;

// CBN_CLOSEUP wird auch bei Abbruch gesendet. Nur eine von Windows
// bestaetigte Auswahl darf die aktuelle ZIP-Ansicht verlassen.
procedure TFreePDF64_Form.HistoryWindowProc(Side: Integer; var Msg: TMessage);
begin
  if Msg.Msg = CN_COMMAND then
    case HiWord(Msg.WParam) of
      CBN_DROPDOWN, CBN_SELENDCANCEL: FHistoryAccepted[Side] := False;
      CBN_SELENDOK: FHistoryAccepted[Side] := True;
    end;
  FHistoryOldWndProc[Side](Msg);
end;

procedure TFreePDF64_Form.HistoryLeftWindowProc(var Msg: TMessage);
begin
  HistoryWindowProc(1, Msg);
end;

procedure TFreePDF64_Form.HistoryRightWindowProc(var Msg: TMessage);
begin
  HistoryWindowProc(2, Msg);
end;

procedure TFreePDF64_Form.HistoryCloseUp(Side: Integer);
var
  Box: TComboBox;
  Folder: TLMDShellFolder;
  L: TLMDShellList;
  Index: Integer;
  Path: string;
  Accepted: Boolean;
begin
  Accepted := FHistoryAccepted[Side];
  FHistoryAccepted[Side] := False;
  if not FormLoaded or TransferUIActive or FFolderTabBusy or
     (csDestroying in ComponentState) then Exit;
  if Side = 1 then
  begin
    Box := ComboBoxL;
    Folder := LMDShellFolder1;
    L := LMDShellList1;
  end
  else
  begin
    Box := ComboBoxR;
    Folder := LMDShellFolder2;
    L := LMDShellList2;
  end;
  try
    Index := Box.ItemIndex;
    if not Accepted or (Index < 0) or (Index >= Box.Items.Count) then Exit;
    Path := Box.Items[Index];
    // Den Pfad vor ChDir sichern: das Change-Ereignis kann die History aendern.
    if not System.SysUtils.DirectoryExists(Path) then
    begin
      Box.Items.Delete(Index);
      Exit;
    end;
    ZipClosePane(Side, False);
    L.Perform(WM_SETREDRAW, 0, 0);
    try
      Folder.ChDir(Path);
    finally
      L.Perform(WM_SETREDRAW, 1, 0);
      L.Invalidate;
      L.Update;
    end;
  finally
    // Bei Abbruch oder ungueltigem Ziel im bisherigen Archiv bleiben.
    if Assigned(FZipViews[Side]) then
    begin
      if FZipViews[Side].ListView.CanFocus then FZipViews[Side].ListView.SetFocus;
    end
    else if L.CanFocus then L.SetFocus;
  end;
end;

procedure TFreePDF64_Form.ComboBoxLCloseUp(Sender: TObject);
begin
  HistoryCloseUp(1);
end;

procedure TFreePDF64_Form.ComboBoxRCloseUp(Sender: TObject);
begin
  HistoryCloseUp(2);
end;

procedure TFreePDF64_Form.HistoryDropDown(Side: Integer);
var
  Box: TComboBox;
  Folder: TLMDShellFolder;
  s: string;
begin
  FavClose;
  FHistoryAccepted[Side] := False;
  if Side = 1 then
  begin
    Box := ComboBoxL;
    Folder := LMDShellFolder1;
  end
  else
  begin
    Box := ComboBoxR;
    Folder := LMDShellFolder2;
  end;
  // Die History enthaelt Verzeichnisse, keine Archiv-Unterordner.
  if Assigned(FZipViews[Side]) then
    s := ExtractFileDir(FZipViews[Side].ArchivePath)
  else
  begin
    if not Assigned(Folder.ActiveFolder) then Exit;
    if StartsWithColons(Folder.ActiveFolder.PathName) then
      s := Folder.ActiveFolder.DisplayName
    else
      s := Folder.ActiveFolder.PathName;
  end;
  if (s <> '') and not IsZipTempPath(s) and (Box.Items.IndexOf(s) = -1) then
    Box.Items.Insert(0, s);
end;

procedure TFreePDF64_Form.ComboBoxLDropDown(Sender: TObject);
begin
  HistoryDropDown(1);
end;

procedure TFreePDF64_Form.ComboBoxRDropDown(Sender: TObject);
begin
  HistoryDropDown(2);
end;

procedure TFreePDF64_Form.ConfigBtnClick(Sender: TObject);
begin
  FavClose;

  // Was war die letzte aktive Komponente?
  if Assigned(wcPrevious) then
  begin
    if (wcPrevious = LMDShellList1) and LMDShellList1.CanFocus then
      LMDShellList1.SetFocus
    else if (wcPrevious = LMDShellList2) and LMDShellList2.CanFocus then
      LMDShellList2.SetFocus;
  end;

  Einstellungen_Form.Position := poMainFormCenter;
  Einstellungen1.Click;
  UpdatePrinterStatus;
end;

procedure TFreePDF64_Form.DoppelKClick(Sender: TObject);
begin
  DoppelK.Checked := Not DoppelK.Checked;
end;

procedure TFreePDF64_Form.FormatverzClick(Sender: TObject);
begin
  Formatverz.Checked := NOT Formatverz.Checked;
  Formatverz_Date.Checked := False;
  Formatverz_OnlyDate.Checked := False;
end;

procedure TFreePDF64_Form.Formatverz_DateClick(Sender: TObject);
begin
  Formatverz_Date.Checked := NOT Formatverz_Date.Checked;
  Formatverz.Checked := False;
  Formatverz_OnlyDate.Checked := False;
end;

procedure TFreePDF64_Form.Formatverz_OnlyDateClick(Sender: TObject);
begin
  Formatverz_OnlyDate.Checked := NOT Formatverz_OnlyDate.Checked;
  Formatverz_Date.Checked := False;
  Formatverz.Checked := False;
end;

procedure TFreePDF64_Form.Drucker1Click(Sender: TObject);
begin
  ShowSpecialFolder(CSIDL_PRINTERS);
end;

procedure TFreePDF64_Form.ber1Click(Sender: TObject);
begin
  if not Assigned(Info_Form) then
    Application.CreateForm(TInfo_Form, Info_Form);
  Info_Form.Position := poScreenCenter;
  Info_Form.ShowModal;
end;

procedure TFreePDF64_Form.berFreePDF641Click(Sender: TObject);
begin
  FreePDF64_Form.ber1.Click
end;

procedure TFreePDF64_Form.berwachung1Click(Sender: TObject);
begin
  // Form soll mittig angezeigt werden.
  FreePDF64_Notify.Position := poScreenCenter;
  FreePDF64_Notify.ShowModal;
end;

// Bestätigung vor dem Kopieren oder Bewegen zwischen den Dateilisten.
function CollectTransferPathsFast(AList: TLMDShellList; Paths: TStrings;
  const Rows: TArray<Integer> = nil): Boolean; forward;

// Nur Metadaten lesen; ZIP-Dateien werden für die Zählung nicht entpackt.
function TransferCountSummary(Paths: TStrings; Totals: TTransferTotals): string;
var
  Files, Folders, Unknown: Int64;
  Total: UInt64;
  P, A, E: string;
  Reader: TZipSelectionReader;
  Seen: TStringList;
  procedure CountFile(SizeHigh, SizeLow: DWORD);
  begin
    Inc(Files);
    Inc(Total, (UInt64(SizeHigh) shl 32) + SizeLow);
  end;

  // Die Windows-Verzeichnisaufzaehlung liefert Attribute und Dateigroesse
  // bereits mit. Nur die direkt ausgewaehlten Objekte einzeln abfragen;
  // innerhalb eines Ordners keine zweite Metadatenabfrage pro Eintrag.
  procedure CountDirectory(const Name: string; Attr: DWORD);
  var H: THandle; Data: TWin32FindData; Prefix, ChildName: string;
    StartFiles, StartFolders, StartUnknown: Int64; StartBytes: UInt64;
    Stats: TTransferSize;
  begin
    StartFiles := Files; StartFolders := Folders; StartUnknown := Unknown;
    StartBytes := Total;
    Inc(Folders);
    try
      // Offline-Ordner und nicht freigegebene Reparse-Points wie bisher
      // nicht betreten. Die Schutzpruefung des Transfers bleibt unveraendert.
      if ((Attr and FILE_ATTRIBUTE_OFFLINE) <> 0) or
         not TransferPathSupported(Name, Attr) then
      begin Inc(Unknown); Exit; end;
      Prefix := IncludeTrailingPathDelimiter(Name);
      H := Winapi.Windows.FindFirstFile(PChar(Prefix + '*'), Data);
      if H = INVALID_HANDLE_VALUE then
      begin
        if GetLastError <> ERROR_FILE_NOT_FOUND then Inc(Unknown);
        Exit;
      end;
      try
        repeat
          ChildName := string(PChar(@Data.cFileName[0]));
          if (ChildName <> '.') and (ChildName <> '..') then
          begin
            if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
              CountDirectory(Prefix + ChildName, Data.dwFileAttributes)
            else
              CountFile(Data.nFileSizeHigh, Data.nFileSizeLow);
          end;
        until not Winapi.Windows.FindNextFile(H, Data);
        if GetLastError <> ERROR_NO_MORE_FILES then Inc(Unknown);
      finally
        Winapi.Windows.FindClose(H);
      end;
    finally
      // Nur die bereits ermittelten Teilbaumgrößen übernehmen. Bei einem
      // atomaren Ordner-Move kann der Fortschritt sofort aktualisiert werden.
      if Assigned(Totals) then
      begin
        Stats.Files := Files - StartFiles;
        Stats.Folders := Folders - StartFolders;
        Stats.Bytes := Total - StartBytes;
        Stats.Complete := Unknown = StartUnknown;
        Totals.Subtrees.AddOrSetValue(LowerCase(ExcludeTrailingPathDelimiter(Name)), Stats);
      end;
    end;
  end;

  procedure CountDisk(const Name: string);
  var Data: WIN32_FILE_ATTRIBUTE_DATA;
  begin
    if not GetFileAttributesEx(PChar(Name), GetFileExInfoStandard, @Data) then
    begin Inc(Unknown); Exit; end;
    if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
      CountDirectory(Name, Data.dwFileAttributes)
    else
      CountFile(Data.nFileSizeHigh, Data.nFileSizeLow);
  end;
begin
  Files := 0; Folders := 0; Unknown := 0; Total := 0;
  Reader := nil;
  Seen := TStringList.Create;
  try
    Seen.Sorted := True; Seen.CaseSensitive := True;
    for P in Paths do
    begin
      if (ExtractFileName(ExcludeTrailingPathDelimiter(P)) = '..') or (P = '') then Continue;
      if not SplitZipPath(P, A, E) then begin CountDisk(P); Continue; end;
      try
        if Reader = nil then Reader := TZipSelectionReader.Create;
        Reader.CountSelection(A, ExcludeTrailingPathDelimiter(E), Seen,
          Files, Folders, Total);
      except
        Inc(Unknown);
        FreeAndNil(Reader);
      end;
    end;
  finally
    Reader.Free;
    Seen.Free;
  end;
  if Assigned(Totals) then
  begin
    Totals.Summary.Files := Files;
    Totals.Summary.Folders := Folders;
    Totals.Summary.Bytes := Total;
    Totals.Summary.Complete := Unknown = 0;
  end;
  Result := Format('Dateien: %d  |  Verzeichnisse: %d  |  Gesamtgröße: %s',
    [Files, Folders, FormatByteString(Total)]);
  if Unknown > 0 then Result := Result + sLineBreak + 'Zählung teilweise unvollständig.';
end;

// Transferdialog: Quell- und Zielverzeichnis in derselben Reihenfolge wie F5/F6.
function ConfirmZipTransfer(const ACaption, ASummary, ASource: string;
  var ADest: string; AReadOnly: Boolean): Boolean;
var
  Dlg: TForm;
  Info, Prompt: TLabel;
  SourceEdit, Edit: TEdit;
  OK, Cancel: TButton;
  PPI, W, Y: Integer;
  function S(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, PPI, 96);
  end;
begin
  Dlg := TForm.CreateNew(Application.MainForm);
  try
    Dlg.Caption := ACaption;
    Dlg.BorderStyle := bsDialog;
    Dlg.BorderIcons := [biSystemMenu];
    Dlg.Position := poOwnerFormCenter;
    Dlg.PopupMode := pmExplicit;
    Dlg.PopupParent := Application.MainForm;
    Dlg.Scaled := True;
    Dlg.HandleNeeded;
    PPI := Dlg.CurrentPPI;
    if PPI <= 0 then PPI := 96;
    Dlg.Font.Assign(FreePDF64_Form.LMDShellList1.Font);
    if FreePDF64_Form.LMDShellList1.CurrentPPI > 0 then
      Dlg.Font.Height := MulDiv(FreePDF64_Form.LMDShellList1.Font.Height,
        PPI, FreePDF64_Form.LMDShellList1.CurrentPPI);
    W := S(500);
    Dlg.ClientWidth := W;
    Info := TLabel.Create(Dlg);
    Info.Parent := Dlg;
    Info.AutoSize := False;
    Info.WordWrap := True;
    Info.ShowAccelChar := False;
    Info.SetBounds(S(12), S(12), W-S(24), S(18));
    Info.Caption := ASummary;
    Info.AutoSize := True;
    Y := Info.Top + Info.Height + S(12);
    Prompt := TLabel.Create(Dlg);
    Prompt.Parent := Dlg;
    Prompt.Caption := 'Quellverzeichnis:';
    Prompt.SetBounds(S(12), Y, W-S(24), S(18));
    SourceEdit := TEdit.Create(Dlg);
    SourceEdit.Parent := Dlg;
    SourceEdit.SetBounds(S(12), Prompt.Top + Prompt.Height + S(6), W-S(24), S(26));
    SourceEdit.Text := ASource;
    SourceEdit.ReadOnly := True;
    SourceEdit.Hint := ASource;
    SourceEdit.ShowHint := True;
    Y := SourceEdit.Top + SourceEdit.Height + S(10);
    Prompt := TLabel.Create(Dlg);
    Prompt.Parent := Dlg;
    Prompt.Caption := 'Zielverzeichnis:';
    Prompt.SetBounds(S(12), Y, W-S(24), S(18));
    Edit := TEdit.Create(Dlg);
    Edit.Parent := Dlg;
    Edit.SetBounds(S(12), Prompt.Top + Prompt.Height + S(6), W-S(24), S(26));
    Edit.Text := ADest;
    Edit.ReadOnly := AReadOnly;
    Edit.Hint := ADest;
    Edit.ShowHint := True;
    OK := TButton.Create(Dlg);
    OK.Parent := Dlg;
    OK.SetBounds(W-S(208), Edit.Top + Edit.Height + S(16), S(94), S(28));
    OK.Caption := 'OK';
    OK.Default := True;
    OK.ModalResult := mrOk;
    Cancel := TButton.Create(Dlg);
    Cancel.Parent := Dlg;
    Cancel.SetBounds(W-S(106), Edit.Top + Edit.Height + S(16), S(94), S(28));
    Cancel.Caption := 'Abbrechen';
    Cancel.Cancel := True;
    Cancel.ModalResult := mrCancel;
    Dlg.ClientHeight := OK.Top + OK.Height + S(12);
    Dlg.ActiveControl := OK;
    Result := Dlg.ShowModal = mrOk;
    if Result then ADest := Edit.Text;
  finally
    Dlg.Free;
  end;
end;

function ConfirmFileTransfer(Paths: TStrings;
  ASource, ADest: TLMDShellFolder; const AAction: string;
  Totals: TTransferTotals; const ATargetPath: string = ''): Boolean;
var
  Dlg: TForm;
  Footer: TPanel;
  BtnOK, BtnCancel: TButton;
  ItemText, Summary: string;
  PPI, W: Integer;

  function S(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, PPI, 96);
  end;

  procedure AddLabel(const AText: string; Y, H: Integer; Bold: Boolean);
  var
    L: TLabel;
  begin
    L := TLabel.Create(Dlg);
    L.Parent := Dlg;
    L.AutoSize := False;
    L.WordWrap := True;
    L.ShowAccelChar := False;
    L.SetBounds(S(12), S(Y), W - S(24), S(H));
    L.Caption := AText;
    if Bold then
      L.Font.Style := [fsBold];
  end;

  procedure AddPath(const AText: string; Y: Integer);
  var
    E: TEdit;
  begin
    E := TEdit.Create(Dlg);
    E.Parent := Dlg;
    E.SetBounds(S(12), S(Y), W - S(24), S(26));
    E.ReadOnly := True;
    E.Text := AText;
    E.Hint := AText;
    E.ShowHint := True;
  end;

begin
  Result := False;
  if (Paths.Count = 0) or not Assigned(ASource.ActiveFolder) or
    not Assigned(ADest.ActiveFolder) then Exit;

  if Paths.Count = 1 then
    ItemText := AAction + ' von "' + ExtractFileName(ExcludeTrailingPathDelimiter(Paths[0])) + '"'
  else
    ItemText := AAction + ' von ' + IntToStr(Paths.Count) + ' markierten Einträgen';

  Summary := TransferCountSummary(Paths, Totals);

  Dlg := TForm.CreateNew(Application.MainForm);
  try
    Dlg.Caption := 'FreePDF64 - ' + AAction;
    Dlg.BorderStyle := bsDialog;
    Dlg.BorderIcons := [biSystemMenu];
    Dlg.Position := poOwnerFormCenter;
    Dlg.PopupMode := pmExplicit;
    Dlg.PopupParent := Application.MainForm;
    Dlg.Scaled := True;
    Dlg.Color := clBtnFace;
    Dlg.HandleNeeded;
    PPI := Dlg.CurrentPPI;
    if PPI <= 0 then
      PPI := 96;
    Dlg.Font.Assign(FreePDF64_Form.LMDShellList1.Font);
    if FreePDF64_Form.LMDShellList1.CurrentPPI > 0 then
      Dlg.Font.Height := MulDiv(FreePDF64_Form.LMDShellList1.Font.Height, PPI, FreePDF64_Form.LMDShellList1.CurrentPPI);
    W := S(500);
    Dlg.ClientWidth := W;
    Dlg.ClientHeight := S(244);

    AddLabel(ItemText, 10, 36, True);
    AddLabel('Quellverzeichnis:', 48, 18, False);
    AddPath(ASource.ActiveFolder.PathName, 67);
    AddLabel('Zielverzeichnis:', 96, 18, False);
    if ATargetPath <> '' then AddPath(ATargetPath, 115)
    else AddPath(ADest.ActiveFolder.PathName, 115);
    AddLabel(Summary, 146, 54, False);

    Footer := TPanel.Create(Dlg);
    Footer.Parent := Dlg;
    Footer.Align := alBottom;
    Footer.Height := S(38);
    Footer.BevelOuter := bvNone;
    Footer.ParentBackground := False;
    Footer.Color := clBtnFace;

    BtnOK := TButton.Create(Dlg);
    BtnOK.Parent := Footer;
    BtnOK.SetBounds(W - S(208), S(5), S(94), S(28));
    BtnOK.Caption := 'OK';
    BtnOK.ModalResult := mrOk;

    BtnCancel := TButton.Create(Dlg);
    BtnCancel.Parent := Footer;
    BtnCancel.SetBounds(W - S(106), S(5), S(94), S(28));
    BtnCancel.Caption := 'Abbrechen';
    BtnCancel.ModalResult := mrCancel;
    BtnCancel.Cancel := True;
    BtnOK.Default := True;
    Dlg.ActiveControl := BtnOK;
    Result := Dlg.ShowModal = mrOk;
  finally
    Dlg.Free;
  end;
end;

// Die virtuelle LMD-Liste verwendet einen eigenen Shell-Item-Cache.
// Namen dienen nur zur eindeutigen Zuordnung, Pfade kommen weiterhin vom ShellItem.
function CollectTransferPathsFast(AList: TLMDShellList; Paths: TStrings;
  const Rows: TArray<Integer>): Boolean;
var
  Ctx: TRttiContext;
  F: TRttiField;
  Cache, Obj: TObject;
  Raw: TList;
  Names: TDictionary<string, TLMDCustomShellItem>;
  Item, Previous: TLMDCustomShellItem;
  I, J, Expected: Integer;
  P: string;
  procedure AddName(const N: string; AItem: TLMDCustomShellItem);
  begin
    if N = '' then Exit;
    if Names.TryGetValue(N, Previous) then
    begin
      if Previous <> AItem then Names.AddOrSetValue(N, nil);
    end
    else Names.Add(N, AItem);
  end;
begin
  Result := False;
  if Length(Rows) > 0 then Expected := Length(Rows)
  else Expected := AList.SelCount;
  Ctx := TRttiContext.Create;
  Names := TDictionary<string, TLMDCustomShellItem>.Create;
  try
    try
      F := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
      if F = nil then Exit;
      Cache := F.GetValue(AList).AsObject;
      if Cache = nil then Exit;
      F := Ctx.GetType(Cache.ClassType).GetField('FList');
      if F = nil then Exit;
      Obj := F.GetValue(Cache).AsObject;
      if not (Obj is TList) then Exit;
      Raw := TList(Obj);
      if Raw.Count <> AList.Items.Count then Exit;
      for I := 0 to Raw.Count - 1 do
      begin
        Item := TLMDCustomShellItem(Raw[I]);
        if Item = nil then Exit;
        AddName(Item.DisplayName, Item);
        AddName(Item.ExtDisplayName, Item);
      end;

      if Length(Rows) > 0 then
      begin
        for J := 0 to High(Rows) do
        begin
          I := Rows[J];
          if (I < 0) or (I >= AList.Items.Count) then Exit;
          if not Names.TryGetValue(AList.Items[I].Caption, Item) then Exit;
          if Item = nil then Exit;
          P := Item.PathName;
          if P = '' then Exit;
          Paths.Add(P);
        end;
      end
      else
        for I := 0 to AList.Items.Count - 1 do
          if (SendMessage(AList.Handle, LVM_GETITEMSTATE, WPARAM(I),
            LPARAM(LVIS_SELECTED)) and LVIS_SELECTED) <> 0 then
          begin
            if not Names.TryGetValue(AList.Items[I].Caption, Item) then Exit;
            if Item = nil then Exit;
            P := Item.PathName;
            if P = '' then Exit;
            Paths.Add(P);
          end;
      Result := Paths.Count = Expected;
    except
      Result := False;
    end;
  finally
    Names.Free;
    Ctx.Free;
    if not Result then Paths.Clear;
  end;
end;

function TFreePDF64_Form.FileOperationRows(AList: TLMDShellList;
  Folder: TLMDShellFolder; Side: Integer): TArray<Integer>;
var I, Count: Integer; Key: string; UseMarks: Boolean;
begin
  UseMarks := Assigned(FMarkedPaths[Side]) and (FMarkedPaths[Side].Count > 0);
  SetLength(Result, AList.Items.Count);
  Count := 0;
  if UseMarks then
  begin
    for I := 0 to AList.Items.Count - 1 do
    begin
      Key := MarkedItemKey(Folder, AList, I);
      if (Key <> '') and FMarkedPaths[Side].ContainsKey(Key) then
      begin Result[Count] := I; Inc(Count); end;
    end;
  end
  else
  begin
    I := ListView_GetNextItem(AList.Handle, -1, LVNI_SELECTED);
    while (I >= 0) and (I < AList.Items.Count) do
    begin
      if AList.Items[I].Caption <> '..' then begin Result[Count] := I; Inc(Count); end;
      I := ListView_GetNextItem(AList.Handle, I, LVNI_SELECTED);
    end;
  end;
  SetLength(Result, Count);
end;

function TFreePDF64_Form.CollectOperationPaths(AList: TLMDShellList;
  const Rows: TArray<Integer>; Paths: TStrings): Boolean;
var I, Count, SelectedIndex, SavedCursor: Integer; SavedSelection: TArray<Integer>;
  State: TLVItem; ShellItem: TLMDCustomShellItem; Collected, WasVisible: Boolean;
begin
  Result := False;
  Paths.Clear;
  Count := Length(Rows);
  if Count = 0 then Exit;
    // Normalfall: die Pfade aus der roten Markierung lesen, ohne die
    // native ListView-Auswahl fuer den Windows-Dialog umzustellen.
    Collected := False;
    // Einzeldatei ohne rote Markierungen direkt aus der Shell lesen.
    if (Count = 1) and (AList.SelCount = 1) and
       ((ListView_GetItemState(AList.Handle, Rows[0], LVIS_SELECTED) and LVIS_SELECTED) <> 0) then
    begin
      ShellItem := AList.SelectedItem;
      if Assigned(ShellItem) and
         ((ShellItem.DisplayName = AList.Items[Rows[0]].Caption) or
          (ShellItem.ExtDisplayName = AList.Items[Rows[0]].Caption)) then
      begin Paths.Add(ShellItem.PathName); Collected := True; end;
    end;
    if not Collected then Collected := CollectTransferPathsFast(AList, Paths, Rows);
    if not Collected then
    begin
      // Rueckfall bei aelteren LMD-Caches: Auswahl nur kurz ohne Zeichnen
      // zum Lesen der echten Shell-Pfade setzen und komplett zuruecksetzen.
      SavedCursor := ListView_GetNextItem(AList.Handle, -1, LVNI_FOCUSED);
      SetLength(SavedSelection, AList.SelCount);
      SelectedIndex := ListView_GetNextItem(AList.Handle, -1, LVNI_SELECTED);
      I := 0;
      while (SelectedIndex >= 0) and (I < Length(SavedSelection)) do
      begin
        SavedSelection[I] := SelectedIndex;
        Inc(I);
        SelectedIndex := ListView_GetNextItem(AList.Handle, SelectedIndex, LVNI_SELECTED);
      end;
      SetLength(SavedSelection, I);
      WasVisible := IsWindowVisible(AList.Handle);
      if WasVisible then SendMessage(AList.Handle, WM_SETREDRAW, 0, 0);
      Inc(FRefreshDepth);
      try
        State := Default(TLVItem);
        State.stateMask := LVIS_SELECTED;
        SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(-1), LPARAM(@State));
        State.state := LVIS_SELECTED;
        for I in Rows do SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(I), LPARAM(@State));
        if AList.SelCount = Count then
          for I := 0 to Count - 1 do
          begin
            ShellItem := AList.SelectedItems[I];
            if not Assigned(ShellItem) then Break;
            // Auch im Rueckfall nur eindeutig zugeordnete Objekte verwenden.
            if (ShellItem.DisplayName <> AList.Items[Rows[I]].Caption) and
               (ShellItem.ExtDisplayName <> AList.Items[Rows[I]].Caption) then Break;
            Paths.Add(ShellItem.PathName);
          end;
        Collected := Paths.Count = Count;
      finally
        State := Default(TLVItem);
        State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
        SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(-1), LPARAM(@State));
        State.stateMask := LVIS_SELECTED;
        State.state := LVIS_SELECTED;
        for I in SavedSelection do
          SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(I), LPARAM(@State));
        if SavedCursor >= 0 then
        begin
          State.stateMask := LVIS_FOCUSED;
          State.state := LVIS_FOCUSED;
          SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(SavedCursor), LPARAM(@State));
        end;
        Dec(FRefreshDepth);
        if WasVisible then SendMessage(AList.Handle, WM_SETREDRAW, 1, 0);
        AList.Invalidate;
      end;
    end;

    if not Collected then
    begin
      Paths.Clear;
      MessageDlg('Die ausgewählten Einträge konnten nicht eindeutig ermittelt werden.',
        mtWarning, [mbOK], 0);
      Exit;
    end;
  Result := True;
end;

// Ein unveraenderlicher Snapshot fuer Dialog, Worker und spaetere Demarkierung.
function TFreePDF64_Form.CollectPaneTransfer(AList: TLMDShellList;
  Folder: TLMDShellFolder; Side: Integer; Paths: TStrings; out Rows: TArray<Integer>;
  out Captions, MarkKeys: TArray<string>): Boolean;
var I: Integer; P, Name, FolderPath: string; FileSystemFolder: Boolean;
begin
  Result := False;
  if AList.IsEditing or not Assigned(Folder.ActiveFolder) then Exit;
  FolderPath := ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName);
  FileSystemFolder := (FolderPath <> '') and
    DirectoryExists(IncludeTrailingPathDelimiter(FolderPath));
  Rows := FileOperationRows(AList, Folder, Side);
  if Length(Rows) = 0 then Exit;
  SetLength(Captions, Length(Rows));
  SetLength(MarkKeys, Length(Rows));
  for I := 0 to High(Rows) do
  begin
    Captions[I] := AList.Items[Rows[I]].Caption;
    MarkKeys[I] := MarkedItemKey(Folder, AList, Rows[I]);
  end;
  if not CollectOperationPaths(AList, Rows, Paths) then Exit;
  for P in Paths do
  begin
    Name := ExtractFileName(ExcludeTrailingPathDelimiter(P));
    if (P = '') or (Name = '') or (Name = '.') or (Name = '..') or
       (Pos('*', P) > 0) or
       (FileSystemFolder and not SameText(ExcludeTrailingPathDelimiter(
         ExtractFileDir(ExcludeTrailingPathDelimiter(P))), FolderPath)) then
    begin
      Paths.Clear;
      MessageDlg('Die ausgewählten Einträge konnten nicht eindeutig ermittelt werden.',
        mtWarning, [mbOK], 0);
      Exit;
    end;
  end;
  Result := Paths.Count = Length(Rows);
end;

procedure TFreePDF64_Form.FinishTransferCursor(AList: TLMDShellList;
  const Rows: TArray<Integer>; const Captions: TArray<string>;
  const Completed: TArray<Boolean>; AMove, RefreshSource: Boolean);
var I, Removed: Integer;
begin
  Removed := 0;
  if AMove then
    for I := 0 to High(Rows) do
      if (I < Length(Completed)) and Completed[I] then Inc(Removed)
      else if I < Length(Captions) then
      begin
        // Uebersprungene/fehlgeschlagene Dateien sind weiterhin gueltige
        // Nachbarn fuer den Fall, dass der urspruengliche Cursor verschwand.
        if (Rows[I] > FSelectAfterDeleteIndex) and
           ((FDeleteNextIndex < 0) or (Rows[I] < FDeleteNextIndex)) then
        begin FDeleteNextIndex := Rows[I]; FDeleteNextName := Captions[I]; end;
        if (Rows[I] < FSelectAfterDeleteIndex) and
           ((FDeletePreviousIndex < 0) or (Rows[I] > FDeletePreviousIndex)) then
        begin FDeletePreviousIndex := Rows[I]; FDeletePreviousName := Captions[I]; end;
      end;
  FDeleteExpectedCount := Max(0, FDeleteSelectionOldCount - Removed);
  FinishDeleteSelection(AList);
  if not RefreshSource then
  begin
    FDeleteSelectionTimer.Enabled := False;
    FDeleteRestorePending := False;
  end;
end;

procedure TFreePDF64_Form.DeleteFileSelection(AList: TLMDShellList; Permanent: Boolean);
const WarnPermanent = $4000; // FOF_WANTNUKEWARNING
var
  Folder: TLMDShellFolder;
  Side, Count, CursorIndex, ErrorCode: Integer;
  Paths: TStringList;
  Rows: TArray<Integer>;
  P, Multi, FolderPath: string;
  Op: TSHFileOpStruct;
  NeedRefresh, FileSystemFolder: Boolean;
begin
  if (AList = nil) or AList.IsEditing or ZipFolder(AList) then Exit;
  if AList = LMDShellList1 then begin Side := 1; Folder := LMDShellFolder1; end
  else if AList = LMDShellList2 then begin Side := 2; Folder := LMDShellFolder2; end
  else Exit;
  if not Assigned(Folder.ActiveFolder) then Exit;
  FolderPath := ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName);
  FileSystemFolder := (FolderPath <> '') and (ExtractFileDrive(FolderPath) <> '');
  if FileSystemFolder and not DirectoryExists(FolderPath + '\') then Exit;
  if not FileSystemFolder and Permanent then Exit;
  if Assigned(FDeleteSelectionTimer) then FDeleteSelectionTimer.Enabled := False;
  CursorIndex := ListView_GetNextItem(AList.Handle, -1, LVNI_FOCUSED);
  if (CursorIndex < 0) and Assigned(AList.Selected) then CursorIndex := AList.Selected.Index;

  Rows := FileOperationRows(AList, Folder, Side);
  Count := Length(Rows);
  if Count = 0 then Exit;
  if not FileSystemFolder then
  begin
    // Virtuelle Shell-Objekte besitzen keinen vollstaendigen Dateipfad.
    // Dafuer weiterhin die urspruengliche LMD-Shelloperation verwenden.
    BeginDeleteSelection(AList, Rows, CursorIndex);
    try
      ApplyMarkedSelection(AList, Folder, Side);
      if AList.SelCount > 0 then AList.DeleteItems;
    finally
      FinishDeleteSelection(AList);
    end;
    Exit;
  end;

  Paths := TStringList.Create;
  try
    if not CollectOperationPaths(AList, Rows, Paths) then Exit;
    // Nur absolute, direkt im aktiven Ordner liegende Dateisystemobjekte
    // an die Shell uebergeben; niemals den Elternordner oder Wildcards.
    Multi := '';
    for P in Paths do
    begin
      if (P = '') or (ExtractFileName(ExcludeTrailingPathDelimiter(P)) = '') or
         (ExtractFileName(ExcludeTrailingPathDelimiter(P)) = '..') or
         (ExtractFileName(ExcludeTrailingPathDelimiter(P)) = '.') or
         (Pos('*', P) > 0) or (Pos('?', P) > 0) or
         not SameText(ExcludeTrailingPathDelimiter(ExtractFileDir(
           ExcludeTrailingPathDelimiter(P))), FolderPath) or
         (GetFileAttributes(PChar(P)) = INVALID_FILE_ATTRIBUTES) then
      begin
        MessageDlg('Die ausgewählten Einträge konnten nicht eindeutig ermittelt werden.',
          mtWarning, [mbOK], 0);
        Exit;
      end;
      Multi := Multi + P + #0;
    end;
    if Multi = '' then Exit;
    BeginDeleteSelection(AList, Rows, CursorIndex);
    if Permanent and
       (MessageDlg('Die ausgewählten Dateien und Verzeichnisse endgültig löschen?' +
         sLineBreak + 'Sie werden nicht in den Papierkorb verschoben.',
         mtWarning, [mbYes, mbNo], 0, mbYes) <> mrYes) then
    begin
      FinishDeleteSelection(AList);
      FDeleteSelectionTimer.Enabled := False;
      FDeleteRestorePending := False;
      Exit;
    end;

    // Die vorhandene verzoegerte Tree-Zeichnungsfreigabe beibehalten.
    if not Assigned(FDeleteTreeRedrawTimer) then
    begin
      FDeleteTreeRedrawTimer := TTimer.Create(Self);
      FDeleteTreeRedrawTimer.Enabled := False;
      FDeleteTreeRedrawTimer.Interval := 200;
      FDeleteTreeRedrawTimer.OnTimer := DeleteTreeRedrawTimerTick;
    end;
    if FDeleteTreeRedrawTimer.Enabled then DeleteTreeRedrawTimerTick(FDeleteTreeRedrawTimer);
    FDeleteTreeRedrawSide := Side;
    if Side = 1 then LMDShellTree1.Perform(WM_SETREDRAW, 0, 0)
    else LMDShellTree2.Perform(WM_SETREDRAW, 0, 0);

    Multi := Multi + #0;
    ZeroMemory(@Op, SizeOf(Op));
    Op.Wnd := Handle;
    Op.wFunc := FO_DELETE;
    Op.pFrom := PChar(Multi);
    if Permanent then Op.fFlags := FOF_NOCONFIRMATION
    else Op.fFlags := FOF_ALLOWUNDO or WarnPermanent;
    try
      ErrorCode := SHFileOperation(Op);
      if (ErrorCode <> 0) and not Op.fAnyOperationsAborted then
        MessageDlg('Nicht alle Einträge konnten gelöscht werden.', mtWarning, [mbOK], 0);
    finally
      FDeleteTreeRedrawTimer.Enabled := True;
      FinishDeleteSelection(AList);
    end;
    NeedRefresh := not Op.fAnyOperationsAborted;
    if not NeedRefresh then
      for P in Paths do
        if GetFileAttributes(PChar(P)) = INVALID_FILE_ATTRIBUTES then
        begin NeedRefresh := True; Break; end;
    if NeedRefresh then RefreshTransferList(AList)
    else
    begin
      // Nein/Abbruch ohne geloeschte Objekte: keine spaete Neuauswahl.
      FDeleteSelectionTimer.Enabled := False;
      FDeleteRestorePending := False;
    end;
  finally
    Paths.Free;
  end;
end;

procedure TFreePDF64_Form.DeleteSelectionPermanent;
begin
  if LMDShellList1.Focused then DeleteFileSelection(LMDShellList1, True)
  else if LMDShellList2.Focused then DeleteFileSelection(LMDShellList2, True);
end;

// ZIP-Ziel: erst in einem Arbeitsverzeichnis kopieren, dann Archiv ersetzen.
// Nur erfolgreich verarbeitete Quellen abwaehlen, Fokus unveraendert lassen.
procedure ClearTransferredSelection(AList: TLMDShellList; Paths: TStrings;
  const Completed: TArray<Boolean>; const MarkKeys: TArray<string>);
var I, Side: Integer; Changed: Boolean;
begin
  Side := 0;
  if AList = FreePDF64_Form.LMDShellList1 then Side := 1
  else if AList = FreePDF64_Form.LMDShellList2 then Side := 2;
  if Side = 0 then Exit;
  Changed := False;
  if Assigned(FreePDF64_Form.FMarkedPaths[Side]) then
    for I := 0 to High(Completed) do
      if Completed[I] and (I < Paths.Count) then
      begin
        if (I < Length(MarkKeys)) and
           FreePDF64_Form.FMarkedPaths[Side].ContainsKey(MarkKeys[I]) then
        begin
          FreePDF64_Form.FMarkedPaths[Side].Remove(MarkKeys[I]);
          Changed := True;
        end;
        // Echte Pfade und ggf. abweichende Anzeigenamen beruecksichtigen.
        if FreePDF64_Form.FMarkedPaths[Side].ContainsKey(
          LowerCase(ExcludeTrailingPathDelimiter(Paths[I]))) then
        begin
          FreePDF64_Form.FMarkedPaths[Side].Remove(LowerCase(ExcludeTrailingPathDelimiter(Paths[I])));
          Changed := True;
        end;
      end;
  if Changed then
  begin
    AList.Invalidate;
    if Side = 1 then
      FreePDF64_Form.PDF_Erstellung.Caption := 'Markiert: ' +
        IntToStr(PDFCreationSelectionCount(AList)) + ' => Erstellung starten!';
  end;
  // LVIS_SELECTED und LVIS_FOCUSED bleiben unangetastet.
end;

function CopySelectionIntoZip(AOwner: TForm; AList, ATargetList: TLMDShellList;
  const Dest: string; Paths: TStrings; SourceIsZip, AMove: Boolean;
  Totals: TTransferTotals; const MarkKeys: TArray<string>; out ArchiveWritten: Boolean;
  out CompletedItems: TArray<Boolean>): Boolean;
var
  Archive, Entry, Root, Work, Target, TempZip, N, RawName, OutName, P: string;
  Z: TZipFile;
  Names: TStringList;
  I, DoneCount, ConflictCount, FailedCount: Integer;
  Cancelled, IsDir: Boolean;
  MovedItems: TArray<Boolean>;
  G: TGUID;
  Empty: TMemoryStream;
  OriginalAge: TDateTime;
  OriginalSize: Int64;
  Reader: TZipSelectionReader;
  Prepare: TTransferPrepare;
  SourceIndex: Integer;
  SourceArchive, SourceEntry, SourceDigest, Multi: string;
  CanRemove, ArchiveChanged: Boolean;
  Op: TSHFileOpStruct;
  ArchiveLock: THandle;
  function SameTree(const A, B: string): Boolean;
  var F: string; Attr: DWORD;
  begin
    Result := False;
    Attr := GetFileAttributes(PChar(A));
    if not TransferPathSupported(A, Attr) then Exit;
    if DirectoryExists(A) then
    begin
      if not DirectoryExists(B) then Exit;
      for F in TDirectory.GetFileSystemEntries(A) do
        if not SameTree(F, TPath.Combine(B, ExtractFileName(F))) then Exit;
      Result := True;
    end
    else if FileExists(B) then Result := SameText(ZipFileDigest(A), ZipFileDigest(B));
  end;
  function ArchiveSize: Int64;
  var F: TFileStream;
  begin
    F := TFileStream.Create(Archive, fmOpenRead or fmShareDenyNone);
    try Result := F.Size; finally F.Free; end;
  end;
  procedure PackFolder(const Folder, Prefix: string);
  var F, D, Name: string; Attr: DWORD;
  begin
    for D in TDirectory.GetDirectories(Folder) do
    begin
      Attr := GetFileAttributes(PChar(D));
      if (Attr = INVALID_FILE_ATTRIBUTES) or ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then
        raise Exception.Create('Verknuepfung im ZIP-Ziel nicht unterstuetzt: ' + D);
      Name := Prefix + ExtractFileName(D) + '/';
      Empty.Clear;
      Z.Add(Empty, Name, zcStored);
      PackFolder(D, Name);
    end;
    for F in TDirectory.GetFiles(Folder) do
    begin
      Attr := GetFileAttributes(PChar(F));
      if (Attr = INVALID_FILE_ATTRIBUTES) or ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then
        raise Exception.Create('Verknuepfung im ZIP-Ziel nicht unterstuetzt: ' + F);
      Z.Add(F, Prefix + ExtractFileName(F));
    end;
  end;
begin
  Result := False;
  ArchiveWritten := False;
  SetLength(CompletedItems, Paths.Count);
  if Paths.Count = 0 then Exit;
  Archive := ExcludeTrailingPathDelimiter(Dest);
  Entry := '';
  if not (SameText(ExtractFileExt(Archive), '.zip') and FileExists(Archive)) then
    if not SplitZipPath(ExcludeTrailingPathDelimiter(Dest), Archive, Entry) then
      raise Exception.Create('ZIP-Ziel nicht aufloesbar.');
  if (Entry <> '') and not SafeZipName(Entry) then
    raise Exception.Create('Unsicherer ZIP-Zielpfad.');
  Root := ''; TempZip := ''; Z := nil; Names := nil;
  Empty := nil; Reader := nil; Prepare := nil; SourceIndex := 0;
  ArchiveLock := LockArchiveMutation;
  BeginSearchShellGuard;
  try
    try
      Names := TStringList.Create;
      Names.Sorted := True;
      Names.CaseSensitive := False;
      Names.Duplicates := dupError;
      Empty := TMemoryStream.Create;
      for P in Paths do
        if SameText(P, Archive) or (DirectoryExists(P) and
          SameText(Copy(Archive, 1, Length(IncludeTrailingPathDelimiter(P))), IncludeTrailingPathDelimiter(P))) then
          raise Exception.Create('Das Zielarchiv liegt in der Auswahl.');
      SourceDigest := '';
      if AMove and SourceIsZip then
      begin
        if not SplitZipPath(Paths[0], SourceArchive, SourceEntry) then
          raise Exception.Create('ZIP-Quelle ungueltig.');
        SourceDigest := ZipFileDigest(SourceArchive);
      end;
      OriginalAge := TFile.GetLastWriteTimeUtc(Archive);
      OriginalSize := ArchiveSize;
      Root := ZipTempRoot;
      Work := TPath.Combine(Root, 'archive');
      ForceDirectories(Work);
      Z := TZipFile.Create;
      Z.Open(Archive, zmRead);
      for I := 0 to Z.FileCount - 1 do
      begin
        RawName := StringReplace(Z.FileNames[I], '/', '\', [rfReplaceAll]);
        IsDir := (RawName <> '') and (RawName[Length(RawName)] = '\');
        N := ExcludeTrailingPathDelimiter(RawName);
        if not SafeZipName(N) then raise Exception.Create('Unsicherer ZIP-Eintrag: ' + N);
        Names.Add(N);
        OutName := TPath.Combine(Work, N);
        if IsDir then ForceDirectories(OutName)
        else
        begin
          ForceDirectories(ExtractFileDir(OutName));
          if FileExists(OutName) or DirectoryExists(OutName) then
            raise Exception.Create('Mehrdeutiger ZIP-Eintrag: ' + N);
          Z.Extract(I, ExtractFileDir(OutName), False);
          if not FileExists(OutName) then raise Exception.Create('ZIP-Entpacken fehlgeschlagen: ' + N);
        end;
      end;
      Z.Close;
      Target := Work;
      if Entry <> '' then Target := TPath.Combine(Work, Entry);
      if not DirectoryExists(Target) then raise Exception.Create('ZIP-Zielverzeichnis nicht gefunden.');
      if SourceIsZip then
      begin
        Reader := TZipSelectionReader.Create;
        Prepare := function(const Source: string): string
          begin
            Result := Reader.Extract(Source, TPath.Combine(Root, 'source-' + IntToStr(SourceIndex)));
            Inc(SourceIndex);
          end;
      end;
      if AMove then P := 'Bewegen' else P := 'Kopieren';
      TransferBatch(AOwner, Paths, IncludeTrailingPathDelimiter(Target), P, False, False,
        MovedItems, DoneCount, ConflictCount, FailedCount, Cancelled, Prepare,
        nil, nil, @ArchiveChanged, Totals);
      FreeAndNil(Reader);
      // Auch bei uebersprungenen Untereintraegen koennen andere Dateien
      // erfolgreich kopiert worden sein. Das Archiv nur bei Aenderung schreiben.
      if Cancelled or (FailedCount > 0) or ((DoneCount = 0) and not ArchiveChanged) then Exit;
      if ArchiveChanged then
      begin
        CreateGUID(G);
        TempZip := Archive + '.' + GUIDToString(G) + '.tmp';
        Z.Open(TempZip, zmWrite);
        PackFolder(Work, '');
        Z.Close;
      end;
      if (TFile.GetLastWriteTimeUtc(Archive) <> OriginalAge) or (ArchiveSize <> OriginalSize) then
        raise Exception.Create('Das ZIP-Archiv wurde zwischenzeitlich geaendert.');
      if ArchiveChanged then
      begin
        if not Winapi.Windows.MoveFileEx(PChar(TempZip), PChar(Archive),
          MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
        TempZip := '';
        ArchiveWritten := True;
      end;
      CanRemove := False;
      if AMove then
      begin
        CanRemove := not Cancelled and (ConflictCount = 0) and (FailedCount = 0) and
          (DoneCount = Paths.Count);
        if CanRemove then
        begin
          if SourceIsZip then
          begin
            CanRemove := SameText(SourceDigest, ZipFileDigest(SourceArchive));
            if CanRemove then RewriteZipEntries(Paths, '', '');
          end
          else
          begin
            Multi := '';
            for P in Paths do
            begin
              N := ExtractFileName(ExcludeTrailingPathDelimiter(P));
              if (N = '') or (N = '.') or (N = '..') or
                 not SameTree(P, TPath.Combine(Target, N)) then
              begin CanRemove := False; Break; end;
              Multi := Multi + P + #0;
            end;
            if CanRemove and (Multi <> '') then
            begin
              Multi := Multi + #0;
              ZeroMemory(@Op, SizeOf(Op)); Op.Wnd := AOwner.Handle;
              Op.wFunc := FO_DELETE; Op.pFrom := PChar(Multi);
              Op.fFlags := FOF_ALLOWUNDO or FOF_NOCONFIRMATION;
              CanRemove := (SHFileOperation(Op) = 0) and not Op.fAnyOperationsAborted;
            end;
          end;
        end;
        if not CanRemove then MessageDlg('Zielarchiv gespeichert. Quelldateien wurden nicht oder nicht vollstaendig entfernt.', mtWarning, [mbOK], 0);
      end;
      if not AMove or CanRemove then CompletedItems := MovedItems
      else if not SourceIsZip then
      begin
        // Bei einer teilweise erfolgreichen Shell-Loeschung nur die
        // nachweislich entfernten Quellen aus der Markierung nehmen.
        for I := 0 to Paths.Count - 1 do
          if (I < Length(MovedItems)) and MovedItems[I] and
             (GetFileAttributes(PChar(Paths[I])) = INVALID_FILE_ATTRIBUTES) and
             (GetLastError in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND]) then
            CompletedItems[I] := True;
      end;
      if SourceIsZip then
      begin
        if Assigned(FreePDF64_Form.FZipViews[FreePDF64_Form.FActiveListSide]) then
          FreePDF64_Form.FZipViews[FreePDF64_Form.FActiveListSide].ClearTransferredSelection(Paths, CompletedItems)
        else ClearTransferredSelection(AList, Paths, CompletedItems, MarkKeys);
      end
      else ClearTransferredSelection(AList, Paths, CompletedItems, MarkKeys);
      Result := not AMove or CanRemove;
      FreePDF64_Form.FZipMetaPath[1] := '';
      FreePDF64_Form.FZipMetaPath[2] := '';
      if not Assigned(FreePDF64_Form.FZipViews[3-FreePDF64_Form.FActiveListSide]) then
        FreePDF64_Form.RefreshTransferList(ATargetList);
    except
      on E: Exception do MessageDlg('ZIP-Kopieren: ' + E.Message, mtError, [mbOK], 0);
    end;
  finally
    Reader.Free;
    Z.Free;
    Empty.Free;
    Names.Free;
    if TempZip <> '' then System.SysUtils.DeleteFile(TempZip);
    try DeleteZipRoot(Root); finally UnlockArchiveMutation(ArchiveLock); end;
    EndSearchShellGuard;
  end;
end;

procedure TFreePDF64_Form.TransferMainSelection(AList, ATargetList: TLMDShellList;
  ASource, ADest: TLMDShellFolder; AMove: Boolean; const ATargetPath: string);
var
  Paths: TStringList;
  Totals: TTransferTotals;
  Side, CursorIndex, DoneCount, ConflictCount, FailedCount: Integer;
  Dest, ActionName, ZipRoot, P: string;
  ZipSource, Cancelled, Changed, NeedRefresh, RefreshSource, ArchiveWritten: Boolean;
  ZipReader: TZipSelectionReader;
  Prepare: TTransferPrepare;
  Finish: TProc;
  ZipIndex: Integer;
  MovedItems: TArray<Boolean>;
  Rows: TArray<Integer>;
  Captions, MarkKeys: TArray<string>;
begin
  if TransferUIActive or not Assigned(ASource.ActiveFolder) or
     not Assigned(ADest.ActiveFolder) then Exit;
  if AList = LMDShellList1 then Side := 1 else Side := 2;
  if ATargetPath <> '' then Dest := IncludeTrailingPathDelimiter(ExpandFileName(ATargetPath))
  else Dest := IncludeTrailingPathDelimiter(ADest.ActiveFolder.PathName);
  ZipSource := ZipFolder(AList);
  if ZipSource and AMove then
  begin MessageDlg('ZIP-Archive werden nur gelesen.', mtInformation, [mbOK], 0); Exit; end;
  if ZipFolder(ATargetList) then
  begin
    if AMove then
    begin MessageDlg('Bewegen in ZIP-Archive wird nicht unterstuetzt.', mtInformation, [mbOK], 0); Exit; end;
  end
  else if not DirectoryExists(Dest) then
  begin MessageDlg('Bitte ein normales Zielverzeichnis auswählen.', mtWarning, [mbOK], 0); Exit; end;
  if AMove then ActionName := 'Bewegen' else ActionName := 'Kopieren';

  Paths := TStringList.Create;
  Totals := nil;
  ZipRoot := ''; ZipReader := nil; ZipIndex := 0;
  Prepare := nil; Finish := nil;
  NeedRefresh := False; RefreshSource := False;
  try
    Totals := TTransferTotals.Create;
    CursorIndex := ListView_GetNextItem(AList.Handle, -1, LVNI_FOCUSED);
    if not CollectPaneTransfer(AList, ASource, Side, Paths, Rows, Captions, MarkKeys) then Exit;
    if ATargetPath <> '' then
    begin
      // Drag-and-Drop nicht in den ausgewaehlten Ordner selbst umleiten.
      if SameText(Dest, IncludeTrailingPathDelimiter(ExpandFileName(ASource.ActiveFolder.PathName))) then Exit;
      for P in Paths do
        if SameText(Copy(Dest, 1, Length(IncludeTrailingPathDelimiter(ExpandFileName(P)))),
          IncludeTrailingPathDelimiter(ExpandFileName(P))) then Exit;
    end;
    BeginDeleteSelection(AList, Rows, CursorIndex);
    try
      if not ConfirmFileTransfer(Paths, ASource, ADest, ActionName, Totals, ATargetPath) then Exit;
      if ZipFolder(ATargetList) then
      begin
        CopySelectionIntoZip(Self, AList, ATargetList, Dest, Paths, ZipSource,
          False, Totals, MarkKeys, ArchiveWritten, MovedItems);
        Exit;
      end;
      BeginSearchShellGuard;
      try
        if ZipSource then
        begin
          Prepare := function(const Source: string): string
            begin
              if ZipRoot = '' then ZipRoot := ZipTempRoot;
              if ZipReader = nil then ZipReader := TZipSelectionReader.Create;
              Result := PrepareNextZipTransfer(ZipReader, Source, ZipRoot, ZipIndex);
            end;
          Finish := procedure
            begin
              try
                FreeAndNil(ZipReader);
              finally
                DeleteZipRoot(ZipRoot);
                ZipRoot := '';
              end;
            end;
        end;
        Changed := False;
        TransferBatch(Self, Paths, Dest, ActionName, AMove, False,
          MovedItems, DoneCount, ConflictCount, FailedCount, Cancelled, Prepare, Finish, nil, @Changed, Totals);
        ClearTransferredSelection(AList, Paths, MovedItems, MarkKeys);
        // Reine Konflikt-Ueberspringungen ohne Dateiaenderung benoetigen
        // keine Shell-Aktualisierung; Teilergebnisse bei Fehler/Abbruch schon.
        NeedRefresh := Changed or (DoneCount > 0) or (FailedCount > 0) or Cancelled;
        RefreshSource := NeedRefresh and (AMove or
          SameText(ExcludeTrailingPathDelimiter(Dest),
            ExcludeTrailingPathDelimiter(ASource.ActiveFolder.PathName)));
      finally
        EndSearchShellGuard;
      end;
    finally
      // Fokus vor der nachgelagerten Shell-Aktualisierung zurueckgeben.
      FinishTransferCursor(AList, Rows, Captions, MovedItems, AMove, RefreshSource);
      if NeedRefresh then RefreshSearchTransfer(Dest, Paths, AMove);
    end;
  finally
    Totals.Free;
    ZipReader.Free;
    if ZipRoot <> '' then DeleteZipRoot(ZipRoot);
    Paths.Free;
  end;
end;

procedure TFreePDF64_Form.ExecutePaneTransfer(AMove: Boolean);
begin
  if TransferUIActive then Exit;
  if (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) then
  begin ZipCopyOut(AMove); Exit; end;
  if Assigned(FZipViews[1]) or Assigned(FZipViews[2]) then
  begin ZipCopyIn(AMove); Exit; end;
  if LMDShellList1.Focused then
    TransferMainSelection(LMDShellList1, LMDShellList2, LMDShellFolder1, LMDShellFolder2, AMove)
  else if LMDShellList2.Focused then
    TransferMainSelection(LMDShellList2, LMDShellList1, LMDShellFolder2, LMDShellFolder1, AMove);
end;

procedure TFreePDF64_Form.Bewegen1Click(Sender: TObject);
begin
  ExecutePaneTransfer(True);
end;

// Anzeige der Datei(en) im Editor
procedure TFreePDF64_Form.BtnEditorClick(Sender: TObject);
var
  I: Integer;
begin
  if (FActiveListSide in [1, 2]) and Assigned(FZipViews[FActiveListSide]) then
  begin ZipPreviewCommand(True); Exit; end;
  if (Assigned(FZipViews[1]) or Assigned(FZipViews[2])) and
     not ((LMDShellList1.Focused and not Assigned(FZipViews[1])) or
          (LMDShellList2.Focused and not Assigned(FZipViews[2]))) then Exit;
  try
    // Wenn eine Datei ausgewählt ist, dann...
    if (LMDShellList1.Focused and Assigned(LMDShellList1.Selected)) = True then
    begin
      // Ist mindestens ein Eintrag selektiert, dann...
      for I := 0 to LMDShellList1.SelCount - 1 do
      begin
        // Der interne Editor (Notepad) oder der in die FreePDF64.ini eingetragene wird aufgerufen...
        if Einstellungen_Form.Edit2.Text = '' then
          Einstellungen_Form.Edit2.Text := 'notepad.exe';
        OpenSearchEditor(LMDShellList1.SelectedItems[I].PathName)
      end;
    end
    else if (LMDShellList2.Focused and Assigned(LMDShellList2.Selected)) = True
    then
    begin
      for I := 0 to LMDShellList2.SelCount - 1 do
      begin
        // Der interne Editor (Notepad) oder der in die FreePDF64.ini eingetragene wird aufgerufen...
        if Einstellungen_Form.Edit2.Text = '' then
          Einstellungen_Form.Edit2.Text := 'notepad.exe';
        OpenSearchEditor(LMDShellList2.SelectedItems[I].PathName)
      end;
    end;
  except
    MessageBox(0, 'Anzeigefehler', 'Problem', 16);
    Exit;
  end;
end;

procedure TFreePDF64_Form.BtnEditorMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  BtnEditor.Flat := True;
end;

procedure TFreePDF64_Form.BtnEditorMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  BtnEditor.Flat := False;
end;

procedure TFreePDF64_Form.Editor1Click(Sender: TObject);
begin
  BtnEditor.Click;
end;

procedure TFreePDF64_Form.Editoraufrufen1Click(Sender: TObject);
begin
  if Einstellungen_Form.Edit2.Text = '' then
    Einstellungen_Form.Edit2.Text := 'notepad.exe';
  // Editor aufrufen...
  ShellExecute(Application.Handle, 'open', PChar(Einstellungen_Form.Edit2.Text),
    NIL, NIL, SW_SHOWNORMAL)
end;

procedure TFreePDF64_Form.Einstellungen1Click(Sender: TObject);
begin
  // Aufruf der Einstellungen-Form
  Einstellungen_Form.ShowModal;
end;

procedure TFreePDF64_Form.Einstellungenndern2Click(Sender: TObject);
begin
  // Aufruf der Einstellungen-Form
  Einstellungen_Form.Position := poScreenCenter;
  Einstellungen_Form.ShowModal;
end;

procedure TFreePDF64_Form.Exit1Click(Sender: TObject);
begin
  // Datei > Beenden und Tray > Beenden muessen auch bei
  // aktivierter X-in-Tray-Option wirklich beenden.
  FExplicitExit := True;
  try
    Close; // FormCloseQuery uebergibt zuerst alle geoeffneten PDFs.
  finally
    FExplicitExit := False;
  end;
end;

// Strg+Linksklick: das Favoritenverzeichnis in einem neuen Tab öffnen.
procedure TFreePDF64_Form.OpenFavoriteInNewTab(Side, Index: Integer);
var
  Box, Paths: TListBox;
  T: TTabControl;
  I, Sep, N: Integer;
  Entry, Path, Name: string;
begin
  if not (Side in [1, 2]) then Exit;
  if FFolderTabBusy or TransferUIActive or
     not Assigned(FFolderTabs[Side]) then Exit;
  if Side = 1 then
  begin
    Box := FavLbL;
    Paths := ListBoxL;
  end
  else
  begin
    Box := FavLbR;
    Paths := ListBoxR;
  end;
  if (Index < 0) or (Index >= Box.Items.Count) then Exit;

  // Namen statt Listenindex abgleichen: die beiden Listen sind sortiert.
  Name := Box.Items[Index];
  Path := '';
  for I := 0 to Paths.Items.Count - 1 do
  begin
    Entry := Paths.Items[I];
    Sep := Pos('*|*', Entry);
    if (Sep > 0) and (Copy(Entry, 1, Sep - 1) = Name) then
    begin
      Path := Copy(Entry, Sep + 3, MaxInt);
      Break;
    end;
  end;
  if Path = '' then Exit;
  HideFavoritePopup(Side);
  if not System.SysUtils.DirectoryExists(Path) then
  begin
    ShowMessage('"' + Path + '" ist nicht mehr vorhanden!');
    Exit;
  end;

  // Dieselbe Registerkartenlogik wie beim Strg-Klick auf ein Laufwerk.
  // SwitchFolderTab sichert auch den Zustand einer geöffneten ZIP-Ansicht.
  SyncFolderTab(Side);
  T := FFolderTabs[Side];
  N := T.Tabs.Count;
  FFolderTabBusy := True;
  try
    FFolderTabPaths[Side].Add(Path);
    FFolderTabNames[Side].Add('');
    T.Tabs.Add(FitFolderTabCaption(Side, FolderTabDefaultCaption(Path)));
    T.TabIndex := FFolderTabIndex[Side];
  finally
    FFolderTabBusy := False;
  end;
  if not SwitchFolderTab(Side, N) then
  begin
    FFolderTabBusy := True;
    try
      FFolderTabPaths[Side].Delete(N);
      FFolderTabNames[Side].Delete(N);
      T.Tabs.Delete(N);
      T.TabIndex := FFolderTabIndex[Side];
    finally
      FFolderTabBusy := False;
    end;
  end;
  NormalizeDriveSelection;
end;

procedure TFreePDF64_Form.FavLbLClick(Sender: TObject);
var
  I, j, L: Integer;
  k, s: String;
begin
  if FavLbL.ItemIndex < 0 then
  begin
    HideFavoritePopup(1);
    Exit;
  end;
  for I := 0 to FavLbL.Items.Count - 1 do
    if FavLbL.Selected[I] then
      for L := 1 to Length(ListBoxL.Items[I]) do
      begin
        j := Pos('*|*', ListBoxL.Items[I]);
        if j > 0 then
        begin
          HideFavoritePopup(1);
          k := Copy(ListBoxL.Items[I], 0, j - 1);
          s := ListBoxL.Items[I];
          Delete(s, 1, Length(k) + 3);
          if not System.SysUtils.DirectoryExists(s) then
          begin
            ShowMessage('"' + s + '" ist nicht mehr vorhanden!');
            s := ExtractFilePath(Quelllabel.Caption);
            Exit;
          end
          else
          begin
            ZipClosePane(1, False);
            LMDShellList1.Perform(WM_SETREDRAW, 0, 0);
            try
              LMDShellFolder1.ChDir(s);
            finally
              LMDShellList1.Perform(WM_SETREDRAW, 1, 0);
              LMDShellList1.Invalidate;
              LMDShellList1.Update;
             end;
            LMDShellList1.SetFocus;
            if LMDShellList1.Selected = NIL then
              LMDShellList1.ItemIndex := 0;
            Break;
          end;
        end;
      end;
  HideFavoritePopup(1);
end;

// Beim Ueberfahren eines Eintrags darf die native Auswahl nicht scrollen.
procedure SelectFavoriteAtPos(Box: TListBox; X, Y: Integer; ClearOnEmpty: Boolean);
var
  I, OldTop: Integer;
begin
  I := Box.ItemAtPos(Point(X, Y), True);
  if (I < 0) or (I >= Box.Items.Count) then
  begin
    if ClearOnEmpty then Box.ItemIndex := -1;
    Exit;
  end;
  if Box.Selected[I] then Exit;
  OldTop := Box.TopIndex;
  Box.Selected[I] := True;
  if Box.TopIndex <> OldTop then Box.TopIndex := OldTop;
end;

procedure TFreePDF64_Form.FavLbLMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  SelectFavoriteAtPos(FavLbL, X, Y, True);
end;

procedure TFreePDF64_Form.FavLbLMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  SelectFavoriteAtPos(FavLbL, X, Y, False);
end;

procedure TFreePDF64_Form.FavLbRClick(Sender: TObject);
var
  I, j, L: Integer;
  k, s: String;
begin
  if FavLbR.ItemIndex < 0 then
  begin
    HideFavoritePopup(2);
    Exit;
  end;
  for I := 0 to FavLbR.Items.Count - 1 do
    if FavLbR.Selected[I] then
      for L := 1 to Length(ListBoxR.Items[I]) do
      begin
        j := Pos('*|*', ListBoxR.Items[I]);
        if j > 0 then
        begin
          HideFavoritePopup(2);
          k := Copy(ListBoxR.Items[I], 0, j - 1);
          s := ListBoxR.Items[I];
          Delete(s, 1, Length(k) + 3);
          if not System.SysUtils.DirectoryExists(s) then
          begin
            ShowMessage('"' + s + '" ist nicht mehr vorhanden!');
            s := Ziel;
            Exit;
          end
          else
          begin
            ZipClosePane(2, False);
            LMDShellList2.Perform(WM_SETREDRAW, 0, 0);
            try
              LMDShellFolder2.ChDir(s);
            finally
              LMDShellList2.Perform(WM_SETREDRAW, 1, 0);
              LMDShellList2.Invalidate;
              LMDShellList2.Update;
            end;
            LMDShellList2.SetFocus;
            if LMDShellList2.Selected = NIL then
              LMDShellList2.ItemIndex := 0;
            Break;
          end;
        end;
      end;
  HideFavoritePopup(2);
  Ziel := IncludeTrailingBackslash(s);
  Ziellabel.Caption := 'Ziel - ' + MinimizeName(IncludeTrailingBackslash(Ziel) +
    '*.*', FreePDF64_Form.Canvas,
    Ziellabel.Width - (FavRechts.Width + ZielBtn.Width +
    ComboBoxR.Width))
end;

procedure TFreePDF64_Form.FavLbRMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  SelectFavoriteAtPos(FavLbR, X, Y, True);
end;

procedure TFreePDF64_Form.FavLbRMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
begin
  SelectFavoriteAtPos(FavLbR, X, Y, False);
end;

// Die sortierte native Listbox enthaelt weiterhin nur echte Favoriten.
procedure TFreePDF64_Form.InitFavoritePopups;
var
  Side: Integer;
  Box: TListBox;
  Popup, Footer, Line: TPanel;
  AddButton: TSpeedButton;
begin
  for Side := 1 to 2 do
  begin
    if Assigned(FFavoritePopup[Side]) then Continue;
    if Side = 1 then Box := FavLbL else Box := FavLbR;

    Popup := TPanel.Create(Self);
    FFavoritePopup[Side] := Popup;
    Popup.Visible := False;
    // Das Popup darf bis zum unteren Fensterrand reichen, auch wenn
    // der Ausgabebereich (Memo) den Dateibereich verkleinert.
    Popup.Parent := Self;
    Popup.Align := alNone;
    Popup.Anchors := [akLeft, akTop];
    Popup.Caption := '';
    Popup.BevelOuter := bvNone;
    Popup.BorderStyle := bsSingle;
    Popup.ParentBackground := False;
    Popup.ParentColor := False;
    Popup.Color := clBtnFace;

    Footer := TPanel.Create(Popup);
    FFavoriteFooter[Side] := Footer;
    Footer.Parent := Popup;
    Footer.Caption := '';
    Footer.BevelOuter := bvNone;
    Footer.ParentBackground := False;
    Footer.ParentColor := False;
    Footer.Color := clBtnFace;
    Footer.Align := alBottom;

    Line := TPanel.Create(Footer);
    FFavoriteSeparator[Side] := Line;
    Line.Parent := Footer;
    Line.Caption := '';
    Line.BevelOuter := bvNone;
    Line.ParentBackground := False;
    Line.ParentColor := False;
    Line.StyleElements := [];
    Line.Color := clBtnShadow;
    Line.Height := Max(1, MulDiv(1, CurrentPPI, 96));
    Line.Align := alTop;

    Line := TPanel.Create(Footer);
    FFavoriteBottomLine[Side] := Line;
    Line.Parent := Footer;
    Line.Caption := '';
    Line.BevelOuter := bvNone;
    Line.ParentBackground := False;
    Line.ParentColor := False;
    Line.StyleElements := [];
    Line.Color := clBtnShadow;
    Line.Height := Max(1, MulDiv(1, CurrentPPI, 96));
    Line.Align := alBottom;

    AddButton := TSpeedButton.Create(Footer);
    FFavoriteAdd[Side] := AddButton;
    AddButton.Parent := Footer;
    AddButton.Align := alClient;
    AddButton.Caption := 'Hinzufügen zu Favoriten';
    AddButton.Flat := True;
    AddButton.Layout := blGlyphLeft;
    AddButton.ParentFont := False;
    AddButton.Font.Assign(Box.Font);
    AddButton.Font.Color := clBtnText;
    AddButton.Margin := MulDiv(8, CurrentPPI, 96);
    if Side = 1 then AddButton.OnClick := AddFavoriteLClick
    else AddButton.OnClick := AddFavoriteRClick;

    // Die vorhandenen Favoritenlisten und deren Kontextmenues bleiben erhalten.
    Box.Parent := Popup;
    Box.BorderStyle := bsNone;
    Box.Align := alClient;
  end;
end;

function TFreePDF64_Form.FavoritePopupVisible(Side: Integer): Boolean;
begin
  Result := Assigned(FFavoritePopup[Side]) and FFavoritePopup[Side].Visible;
end;

procedure TFreePDF64_Form.HideFavoritePopup(Side: Integer);
begin
  if FavoritePopupVisible(Side) then
    FFavoritePopup[Side].Visible := False;
end;

// Die Abschlusszeile bleibt auch beim Scrollen und bei leerer Liste erreichbar.
procedure TFreePDF64_Form.LayoutFavorites(Side: Integer);
var
  Box: TListBox;
  FileList: TWinControl;
  Star, AddButton: TSpeedButton;
  Popup, Footer, Line, BottomLine: TPanel;
  PPI, I, W, H, TextWidth, ListWidth, RowHeight, FooterHeight,
    Border, VScroll, HScroll, MaxWidth, MaxHeight, RightX, DropTop,
    ScrollHeight, VisibleRows, ExtraHeight, MissingHeight, MaxTop: Integer;
  Pt, DropPoint: TPoint;
  HasItems, NeedVScroll, NeedHScroll: Boolean;
begin
  if not Assigned(FFavoritePopup[Side]) then Exit;
  if Side = 1 then
  begin
    Box := FavLbL;
    FileList := LMDShellList1;
    Star := FavLinks;
  end
  else
  begin
    Box := FavLbR;
    FileList := LMDShellList2;
    Star := FavRechts;
  end;
  if FileList.Width <= 0 then Exit;

  Popup := FFavoritePopup[Side];
  Footer := FFavoriteFooter[Side];
  Line := FFavoriteSeparator[Side];
  BottomLine := FFavoriteBottomLine[Side];
  AddButton := FFavoriteAdd[Side];
  PPI := CurrentPPI;
  if PPI <= 0 then PPI := 96;

  // Direkt unter dem Stern oeffnen. Die Fensterhoehe steht auch bei
  // geoeffnetem Memo zur Verfuegung; das Popup verandert kein Panel-Layout.
  Pt := ScreenToClient(FileList.Parent.ClientToScreen(
    Point(FileList.Left, FileList.Top)));
  DropPoint := ScreenToClient(Star.Parent.ClientToScreen(
    Point(Star.Left, Star.Top + Star.Height)));
  DropTop := Max(0, DropPoint.Y);
  RightX := Min(ClientWidth, Pt.X + FileList.Width);
  MaxWidth := RightX - Max(0, Pt.X);
  MaxHeight := ClientHeight - DropTop;
  if (MaxWidth <= 0) or (MaxHeight <= 0) then Exit;

  HasItems := Box.Items.Count > 0;
  Box.Canvas.Font.Assign(Box.Font);
  AddButton.Font.Assign(Box.Font);
  AddButton.Margin := MulDiv(8, PPI, 96);
  ListWidth := MulDiv(60, PPI, 96);
  for I := 0 to Box.Items.Count - 1 do
    ListWidth := Max(ListWidth, Box.Canvas.TextWidth(Box.Items[I]) +
      MulDiv(24, PPI, 96));
  TextWidth := Max(MulDiv(230, PPI, 96), Max(ListWidth,
    Box.Canvas.TextWidth(AddButton.Caption) + MulDiv(24, PPI, 96)));

  // Die tatsaechliche Zeilenhoehe des nativen Listbox-Handles verwenden.
  RowHeight := Integer(SendMessage(Box.Handle, LB_GETITEMHEIGHT, 0, 0));
  if RowHeight <= 0 then
    RowHeight := Max(1, Box.Canvas.TextHeight('Ag') + MulDiv(2, PPI, 96));
  FooterHeight := Max(RowHeight, Box.Canvas.TextHeight('Ag')) +
    MulDiv(6, PPI, 96);
  Line.Height := Max(1, MulDiv(1, PPI, 96));
  if HasItems then Inc(FooterHeight, Line.Height);
  BottomLine.Height := Max(1, MulDiv(1, PPI, 96));
  Inc(FooterHeight, BottomLine.Height);

  Border := Max(2, 2 * GetSystemMetricsForDpi(SM_CXBORDER, PPI));
  ExtraHeight := 0;
  if HasItems then ExtraHeight := Max(2, MulDiv(2, PPI, 96));
  VScroll := GetSystemMetricsForDpi(SM_CXVSCROLL, PPI);
  HScroll := GetSystemMetricsForDpi(SM_CYHSCROLL, PPI);

  // Erst beide Scrollbalken beruecksichtigen, dann auf volle Zeilen begrenzen.
  H := Box.Items.Count * RowHeight + FooterHeight + Border + ExtraHeight;
  NeedVScroll := HasItems and (H > MaxHeight);
  NeedHScroll := HasItems and ((ListWidth + Border > MaxWidth) or
    (NeedVScroll and (ListWidth + Border + VScroll > MaxWidth)));
  ScrollHeight := 0;
  if NeedHScroll then ScrollHeight := HScroll;
  if HasItems and (H + ScrollHeight > MaxHeight) then NeedVScroll := True;
  if NeedVScroll and (ListWidth + Border + VScroll > MaxWidth) then
  begin
    NeedHScroll := True;
    ScrollHeight := HScroll;
  end;

  W := TextWidth + Border;
  if NeedVScroll then W := Max(TextWidth, ListWidth + VScroll) + Border;
  W := Min(W, MaxWidth);

  VisibleRows := Min(Box.Items.Count,
    Max(0, (MaxHeight - FooterHeight - Border - ScrollHeight - ExtraHeight) div RowHeight));
  H := FooterHeight + Border + VisibleRows * RowHeight + ScrollHeight + ExtraHeight;
  if HasItems and (VisibleRows = 0) then H := MaxHeight;
  H := Min(H, MaxHeight);

  Popup.DisableAlign;
  try
    if NeedHScroll then Box.ScrollWidth := ListWidth
    else Box.ScrollWidth := 0;
    Popup.SetBounds(RightX - W, DropTop, W, H);
    Footer.Height := FooterHeight;
    Line.Visible := HasItems;
    Box.Visible := HasItems;
  finally
    Popup.EnableAlign;
  end;

  if HasItems then
  begin
    // Nach dem Ausrichten die wirkliche Clienthoehe kontrollieren. Auch bei
    // anderer DPI, Rahmenbreite oder Scrollleiste muss jede Zielzeile passen.
    MissingHeight := VisibleRows * RowHeight - Box.ClientHeight;
    if (MissingHeight > 0) and (Popup.Height < MaxHeight) then
      Popup.Height := Min(MaxHeight, Popup.Height + MissingHeight + 1);

    // Wenn alle Eintraege hineinpassen, muss der erste oben sichtbar sein.
    // Bei langen Listen nur einen zu weit verschobenen Listenanfang korrigieren.
    MaxTop := Max(0, Box.Items.Count - Max(1, Box.ClientHeight div RowHeight));
    if Box.TopIndex > MaxTop then Box.TopIndex := MaxTop;
  end;
end;

procedure TFreePDF64_Form.ToggleFavoritePopup(Side: Integer);
var
  Box: TListBox;
begin
  if FavoritePopupVisible(Side) then
  begin
    HideFavoritePopup(Side);
    Exit;
  end;
  HideFavoritePopup(3 - Side);
  LayoutFavorites(Side);
  FFavoritePopup[Side].BringToFront;
  FFavoritePopup[Side].Visible := True;
  if Side = 1 then Box := FavLbL else Box := FavLbR;
  if (Box.Items.Count > 0) and (Box.ItemIndex < 0) then
    Box.Perform(LB_SETCURSEL, WPARAM(Box.TopIndex), 0);
end;

// Nur die Auswahl der nativen Listbox bewegen, ohne OnClick auszulösen.
function TFreePDF64_Form.FavoriteNavigateKey(Key: Word): Boolean;
var
  Side, Index, Last: Integer;
  Box: TListBox;
begin
  Result := True;
  if FavoritePopupVisible(1) then Side := 1
  else if FavoritePopupVisible(2) then Side := 2
  else Exit(False);

  if Side = 1 then Box := FavLbL else Box := FavLbR;
  Last := Box.Items.Count - 1;
  if Last < 0 then Exit;
  Index := Box.ItemIndex;
  case Key of
    VK_UP:
      if Index < 0 then Index := Box.TopIndex
      else Index := Max(0, Index - 1);
    VK_DOWN:
      if Index < 0 then Index := Box.TopIndex
      else Index := Min(Last, Index + 1);
    VK_HOME: Index := 0;
    VK_END: Index := Last;
    VK_RETURN:
      begin
        if Index >= 0 then
        begin
          FFavoriteAcceptedEnter := True;
          if Side = 1 then FavLbLClick(Box)
          else FavLbRClick(Box);
        end;
        Exit;
      end;
  else
    Exit(False);
  end;
  // LB_SETCURSEL scrollt den Eintrag bei Bedarf ins sichtbare Fenster,
  // sendet aber keine LBN_SELCHANGE-Nachricht.
  Box.Perform(LB_SETCURSEL, WPARAM(Index), 0);
end;

procedure TFreePDF64_Form.FavLinksClick(Sender: TObject);
begin
  ToggleFavoritePopup(1);
end;

procedure TFreePDF64_Form.FavRechtsClick(Sender: TObject);
begin
  ToggleFavoritePopup(2);
end;

// Dialog direkt am Sternsymbol des jeweiligen Dateifensters öffnen.
procedure PositionFavoriteDialog(ADialog: TForm; AButton: TSpeedButton);
var
  P, Above: TPoint;
  Work: TRect;
  X, Y, Gap, PPI: Integer;
begin
  ADialog.Caption := 'Verzeichnis hinzufügen';
  ADialog.Position := poDesigned;
  PPI := AButton.Parent.CurrentPPI;
  if PPI <= 0 then PPI := 96;
  if ADialog.CurrentPPI <> PPI then
    ADialog.ScaleForPPI(PPI);

  Gap := Max(1, MulDiv(4, PPI, 96));
  P := AButton.Parent.ClientToScreen(Point(AButton.Left + AButton.Width,
    AButton.Top + AButton.Height));
  Above := AButton.Parent.ClientToScreen(Point(AButton.Left, AButton.Top));
  Work := Screen.MonitorFromPoint(P).WorkareaRect;

  // Rechte Dialogkante am Sternsymbol; bei Platzmangel nach oben ausweichen.
  X := Max(Work.Left, Min(P.X - ADialog.Width, Work.Right - ADialog.Width));
  Y := P.Y + Gap;
  if (Y + ADialog.Height > Work.Bottom) and
     (Above.Y - Gap - ADialog.Height >= Work.Top) then
    Y := Above.Y - Gap - ADialog.Height;
  Y := Max(Work.Top, Min(Y, Work.Bottom - ADialog.Height));
  ADialog.SetBounds(X, Y, ADialog.Width, ADialog.Height);
end;

// Favoriten hinzufügen links
procedure TFreePDF64_Form.AddFavoriteLClick(Sender: TObject);
begin
  FavClose;
  if Assigned(FZipViews[1]) then
  begin
    MessageDlgCenter('Bitte zuerst ein normales Verzeichnis öffnen.', mtInformation, [mbOK]);
    Exit;
  end;
  if not Assigned(Favoriten_Form) then
    Application.CreateForm(TFavoriten_Form, Favoriten_Form);
  PositionFavoriteDialog(Favoriten_Form, FavLinks);
  Favoriten_Form.ShowModal;
  Favoritenspeichern1Click(Self);
end;

// Favoriten hinzufügen rechts
procedure TFreePDF64_Form.AddFavoriteRClick(Sender: TObject);
begin
  FavClose;
  if Assigned(FZipViews[2]) then
  begin
    MessageDlgCenter('Bitte zuerst ein normales Verzeichnis öffnen.', mtInformation, [mbOK]);
    Exit;
  end;
  if not Assigned(Favoriten2_Form) then
    Application.CreateForm(TFavoriten2_Form, Favoriten2_Form);
  PositionFavoriteDialog(Favoriten2_Form, FavRechts);
  Favoriten2_Form.ShowModal;
  Favoritenspeichern1Click(Self);
end;

procedure TFreePDF64_Form.FeedbackClick(Sender: TObject);
begin
  FavClose;
  ShellExecute(FreePDF64_Form.Handle, 'open', 'mailto:FreePDF64@outlook.com' +
    '?subject=Feedback zu FreePDF64', NIL, NIL, SW_SHOWNORMAL);
end;

procedure TFreePDF64_Form.FormatBtnClick(Sender: TObject);
begin
  FavClose;

  // Was war die letzte aktive Komponente?
  if wcActive.Name = 'LMDShellList1' then
    LMDShellList1.SetFocus
  else if wcActive.Name = 'LMDShellList2' then
    LMDShellList2.SetFocus;

  Einstellungen1.Click;
end;

procedure TFreePDF64_Form.FormatBtnMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FormatBtn.Flat := True;
end;

procedure TFreePDF64_Form.FormatBtnMouseUp(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FormatBtn.Flat := False;
end;

procedure TFreePDF64_Form.PlaySoundFile(FileName: string);
begin
  if FileExists(FileName) then
    PlaySound(PChar(FileName), 0, SND_ASYNC or SND_FILENAME);

  { Flags are:
    SND_SYNC  =0 = Start playing, and wait for the sound to finish
    SND_ASYNC =1 = Start playing, and don't wait to return
    SND_LOOP  =8 = Keep looping the sound until another sound is played }
end;

// Word: 0 - 65535, wobei 65535 die lauteste Stärke ist
procedure SetVolume(const volL, volR: Word);
var
  hWO: HWAVEOUT;
  waveF: TWAVEFORMATEX;
  vol: DWORD;
begin
  // init TWAVEFORMATEX
  FillChar(waveF, SizeOf(waveF), 0);
  // open WaveMapper = std output of playsound
  waveOutOpen(@hWO, WAVE_MAPPER, @waveF, 0, 0, 0);
  vol := volL + volR shl 16;
  // set volume
  waveOutSetVolume(hWO, vol);
  waveOutClose(hWO);
end;

function MenuItemRightJustify(MenuItem: TMenuItem): Boolean;
var
  Info: TMenuItemInfo;
  MenuHandle: HMENU;
  MenuIndex: Integer;
begin
  Result := False;
  if not Assigned(MenuItem) or not Assigned(MenuItem.Parent) then Exit;
  MenuHandle := GetMenu(FreePDF64_Form.Handle);
  if MenuHandle = 0 then Exit;
  for MenuIndex := 0 to GetMenuItemCount(MenuHandle) - 1 do
    if GetSubMenu(MenuHandle, MenuIndex) = MenuItem.Handle then
    begin
      Info := Default(TMenuItemInfo);
      Info.cbSize := SizeOf(Info);
      Info.fMask := MIIM_FTYPE;
      if not GetMenuItemInfo(MenuHandle, MenuIndex, True, Info) then Exit;
      if (Info.fType and MFT_RIGHTJUSTIFY) <> 0 then Exit(True);
      Info.fType := Info.fType or MFT_RIGHTJUSTIFY;
      Result := SetMenuItemInfo(MenuHandle, MenuIndex, True, Info);
      if Result then DrawMenuBar(FreePDF64_Form.Handle);
      Exit;
    end;
end;

procedure TFreePDF64_Form.FormClick(Sender: TObject);
begin
  FavClose;
end;

procedure TFreePDF64_Form.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  Application.Terminate;
end;

procedure TFreePDF64_Form.WMQueryEndSession(var Msg: TWMQueryEndSession);
begin
  try
    Application.ProcessMessages;
    // Code, um Ressourcen freizugeben
    Msg.Result := 1; // Erlaubt das Herunterfahren
  except
    on E: Exception do
    begin
      ShowMessage('Fehler beim Beenden von FreePDF64!' + E.Message);
      Msg.Result := 0; // Shutdown verhindern
    end;
  end;
end;

procedure TFreePDF64_Form.FormCloseQuery(Sender: TObject;
  var CanClose: Boolean);
begin
  HideStartBox;
  // Nur das Hauptprogramm darf den Dateizaehler beim Beenden sichern.
  // AllesSpeichern wird dabei absichtlich NICHT aufgerufen.
  if FExplicitExit or not KlickaufX.Checked then
    SaveCounter;

  if KlickaufX.Checked and not FExplicitExit then
  begin
    CanClose := False;

    if Systray_Taskleiste.Checked then
    begin
      FreePDF64_Form.Visible := False;
      TrayIcon1.Visible := True;
    end
    else
      FreePDF64_Form.WindowState := wsMinimized;
  end;
end;

procedure TFreePDF64_Form.WMActivateFreePDFMain(var Msg: TMessage);
begin
  if FormLoaded and (TrayIcon1.Visible or FInitialTrayRestore or not Visible or
     (WindowState = wsMinimized) or IsIconic(Handle)) then
  begin
    RestoreMainWindow(False);
    Msg.Result := 1;
    Exit;
  end;
  if WindowState = wsMinimized then
    WindowState := wsNormal;
  Show;
  BringToFront;
  SetForegroundWindow(Handle);
  Msg.Result := 1;
end;

procedure TFreePDF64_Form.CreateWnd;
begin
  inherited;
  SetProp(Handle, PChar(SearchMainMarker), THandle(1));
end;

function TFreePDF64_Form.SearchPreviewWindowValid: Boolean;
var PID: DWORD;
begin
  PID := 0;
  Result := IsSearchWindow(FSearchPreviewWindow);
  if Result then
  begin
    GetWindowThreadProcessId(FSearchPreviewWindow, @PID);
    Result := (PID <> 0) and (PID = FSearchPreviewPID);
  end;
end;

procedure TFreePDF64_Form.RestoreSearchPreviewWindow;
var Wnd: HWND;
begin
  if SearchPreviewWindowValid then
  begin
    Wnd := FSearchPreviewWindow;
    AllowSetForegroundWindow(FSearchPreviewPID);
    PostMessage(Wnd, WM_RESTORE_SEARCH_WINDOW, 0, 0);
  end;
  FSearchPreviewWindow := 0;
  FSearchPreviewPID := 0;
end;

function TFreePDF64_Form.GoToSearchZipResult(const APath: string; Side: Integer;
  IsDir: Boolean): Boolean;
var Archive, Entry: string; Folder: TLMDShellFolder; M: TMessage;
begin
  Result := False;
  if not (Side in [1,2]) or not SplitZipPath(APath, Archive, Entry) then Exit;
  if Side = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;
  FavClose;
  QuickClose(False);
  if not Assigned(FZipViews[Side]) or not SameText(FZipViews[Side].ArchivePath, Archive) then
  begin
    ZipClosePane(Side, False);
    Folder.ChDir(Archive);
    M := Default(TMessage);
    M.WParam := Side;
    WMZipPilot(M);
  end;
  if not Assigned(FZipViews[Side]) or not SameText(FZipViews[Side].ArchivePath, Archive) then Exit;
  FActiveListSide := Side;
  Result := FZipViews[Side].GoToSearchEntry(Entry, IsDir);
  if FZipViews[Side].ListView.CanFocus then FZipViews[Side].ListView.SetFocus;
end;

// Daten aus dem Suchprozess kopieren; niemals fremde Zeiger weiterverwenden.
// Der Rückgabewert bestätigt nur, dass die gewünschte Aktion angenommen wurde.
procedure TFreePDF64_Form.WMSearchCopyData(var Msg: TMessage);
var Command: NativeUInt; Payload, P, Path: string; SenderWnd: HWND;
  N, Side, J: Integer; Lines: TStringList; A: TMessage;
begin
  Msg.Result := 0;
  if not FormLoaded or FSearchRequestBusy or TransferUIActive or
     (FRefreshDepth <> 0) or not Enabled or (csDestroying in ComponentState) then Exit;
  if not ReadSearchRequest(Msg, Command, Payload) then Exit;
  SenderWnd := HWND(Msg.WParam);
  FSearchRequestBusy := True;
  try
    try
      case Command of
        SearchRequestNavigate:
          begin
            if (Length(Payload) < 4) or not CharInSet(Payload[1], ['1','2']) or
               not CharInSet(Payload[2], ['0','1']) or
               not CharInSet(Payload[3], ['0','1']) then Exit;
            Side := Ord(Payload[1]) - Ord('0');
            Path := Copy(Payload, 4, MaxInt);
            if Pos(#0, Path) > 0 then Exit;
            if Payload[2] = '0' then
              if not FileExists(Path) and not DirectoryExists(Path) then Exit;
            // Die bereits bestehende Vorschau darf keinen alten Suchprozess
            // in den Vordergrund holen, während ein anderer Treffer geöffnet wird.
            FSearchPreviewWindow := 0; FSearchPreviewPID := 0;
            if FBottomPreviewActive then MemoBtnClick(Self);
            A := Default(TMessage); WMActivateFreePDFMain(A);
            if Payload[2] = '1' then
            begin
              if GoToSearchZipResult(Path, Side, Payload[3] = '1') then Msg.Result := 1;
            end
            else if GoToSearchResult(Path, Side) then Msg.Result := 1;
          end;
        SearchRequestPreview:
          begin
            if Pos(#0, Payload) > 0 then Exit;
            if PreviewSearchText(Payload) then
            begin
              SetForegroundWindow(Handle);
              FSearchPreviewWindow := SenderWnd;
              GetWindowThreadProcessId(SenderWnd, @FSearchPreviewPID);
              Msg.Result := 1;
            end;
          end;
        SearchRequestInfo:
          begin
            N := Pos(#10, Payload);
            if N <= 1 then Exit;
            Path := Copy(Payload, 1, N-1);
            if Pos(#0, Path) > 0 then Exit;
            A := Default(TMessage); WMActivateFreePDFMain(A);
            FavClose;
            MemoPreviewClear;
            MemoSearchClear(False);
            FTextPreviewSource := nil;
            FZipTextPreviewSide := 0;
            FInfoPreviewSource := nil; FInfoPreviewName := '';
            PDFReportActive := False;
            Memo1.Text := Copy(Payload, N+1, MaxInt);
            PaneloverPrgB.Caption := Path;
            PaneloverPrgB.Visible := True;
            ShowBottomPreview;
            PDF_Erstellung.Visible := False; FormatBtn.Visible := False;
            PanelBottom.Visible := False;
            SetMemoButtonVisible(True);
            MemoSelectAndScroll(0, 0);
            MemoSearchOpen;
            FSearchPreviewWindow := SenderWnd;
            GetWindowThreadProcessId(SenderWnd, @FSearchPreviewPID);
            Msg.Result := 1;
          end;
        SearchRequestRefresh:
          begin
            Lines := TStringList.Create;
            try
              Lines.Text := Payload;
              for P in Lines do
              begin
                if Length(P) < 2 then Continue;
                Path := Copy(P, 2, MaxInt);
                if (P[1] = 'A') and FileExists(Path) then
                begin
                  for J := 1 to 2 do
                  begin
                    FZipMetaPath[J] := '';
                    if Assigned(FZipViews[J]) and SameText(FZipViews[J].ArchivePath, Path) then
                      FZipViews[J].ReloadAfterTransfer;
                  end;
                  Path := ExtractFileDir(Path);
                end
                else if P[1] <> 'D' then Continue;
                if Assigned(LMDShellFolder1.ActiveFolder) and
                  SameText(ExcludeTrailingPathDelimiter(LMDShellFolder1.ActiveFolder.PathName),
                    ExcludeTrailingPathDelimiter(Path)) then RefreshTransferList(LMDShellList1);
                if Assigned(LMDShellFolder2.ActiveFolder) and
                  SameText(ExcludeTrailingPathDelimiter(LMDShellFolder2.ActiveFolder.PathName),
                    ExcludeTrailingPathDelimiter(Path)) then RefreshTransferList(LMDShellList2);
              end;
            finally Lines.Free; end;
            Msg.Result := 1;
          end;
      end;
    except
      on E: Exception do OutputDebugString(PChar('Suchprozess: ' + E.Message));
    end;
  finally FSearchRequestBusy := False; end;
end;

function DirectorySizeText(Bytes: Int64): string;
begin
  if Bytes < 1024 then
    Result := Format('%d Byte', [Bytes])
  else if Bytes < 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / 1024.0) + ' KB'
  else if Bytes < Int64(1024) * 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0)) + ' MB'
  else if Bytes < Int64(1024) * 1024 * 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0 * 1024.0)) + ' GB'
  else
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0 * 1024.0 * 1024.0)) + ' TB';
end;

function TFreePDF64_Form.FormattedFileSize(Bytes: Int64): string;
begin
  if not Assigned(FFormattedSizes) then
    FFormattedSizes := TDictionary<Int64, string>.Create;
  if FFormattedSizes.TryGetValue(Bytes, Result) then Exit;
  Result := DirectorySizeText(Bytes);
  // Begrenzter Cache: Schluessel ist der aktuelle Bytewert, nicht der Pfad.
  if FFormattedSizes.Count >= 8192 then FFormattedSizes.Clear;
  FFormattedSizes.AddOrSetValue(Bytes, Result);
end;

procedure TFreePDF64_Form.ResetDirectorySizes(AList: TLMDShellList;
  AFolder: TLMDShellFolder; var APath: string; var AGeneration: UInt64; Force: Boolean);
var

  NewPath, Prefix, CacheKey: string;
  Keys: TArray<string>;
begin

  NewPath := '';
  if Assigned(AFolder.ActiveFolder) then
    NewPath := AFolder.ActiveFolder.PathName;
  if not Force and SameText(APath, NewPath) then Exit;
  APath := NewPath;
  Inc(AGeneration);
  if AList = LMDShellList1 then
  begin
    CancelDirectorySizes(1);
    FStatusBaseValid[1] := False;
    FStatusBaseDirectoryNames[1] := nil;
    if Assigned(FDirectorySizeValues[1]) then FDirectorySizeValues[1].Clear;
    FSizeColumnDirty[1] := True;
  end
  else
  begin
    CancelDirectorySizes(2);
    FStatusBaseValid[2] := False;
    FStatusBaseDirectoryNames[2] := nil;
    if Assigned(FDirectorySizeValues[2]) then FDirectorySizeValues[2].Clear;
    FSizeColumnDirty[2] := True;
  end;
  if not Assigned(FDirectorySizes) then Exit;
  Prefix := AList.Name + '|';
  Keys := FDirectorySizes.Keys.ToArray;
  for CacheKey in Keys do
    if Copy(CacheKey, 1, Length(Prefix)) = Prefix then
      FDirectorySizes.Remove(CacheKey);
end;

function TFreePDF64_Form.DirectorySizeKey(AList: TLMDShellList;
  const Caption: string): string;
var
  Folder: TLMDShellFolder;
  Generation: UInt64;
begin
  Result := '';
  if AList = LMDShellList1 then
  begin
    Folder := LMDShellFolder1;
    Generation := FDirectorySizeGeneration1;
  end
  else
  begin
    Folder := LMDShellFolder2;
    Generation := FDirectorySizeGeneration2;
  end;
  if Assigned(Folder.ActiveFolder) then
    Result := AList.Name + '|' + UIntToStr(Generation) + '|' +
      IncludeTrailingPathDelimiter(Folder.ActiveFolder.PathName) + Caption;
end;

// Nur einen Worker je Dateifenster starten. Weitere Einzelanfragen werden
// in den laufenden Auftrag eingereiht. Kein Worker benutzt VCL/Shell-Objekte.
procedure TFreePDF64_Form.StartDirectorySizeJob(Side: Integer;
  const Tasks: TArray<TDirectorySizeTask>);
begin
  if Length(Tasks) = 0 then Exit;
  if not Assigned(FDirectorySizes) then
    FDirectorySizes := TDictionary<string, string>.Create;
  if not Assigned(FDirectorySizeValues[Side]) then
    FDirectorySizeValues[Side] := TDictionary<string, TDirectorySizeUpdate>.Create;
  if not Assigned(FDirectorySizeTimer) then
  begin
    FDirectorySizeTimer := TTimer.Create(Self);
    FDirectorySizeTimer.Enabled := False;
    FDirectorySizeTimer.Interval := 100;
    FDirectorySizeTimer.OnTimer := DirectorySizeTick;
  end;
  FDirectorySizeWidthMayShrink[Side] := False;
  try
    FDirectorySizeJobs[Side] := NewDirectorySizeJob(Tasks);
    FDirectorySizeTimer.Enabled := True;
  except
    on E: Exception do
      MessageDlg('Die Verzeichnisgrößen konnten nicht ermittelt werden: ' + E.Message,
        mtWarning, [mbOK], 0);
  end;
end;

procedure TFreePDF64_Form.CancelDirectorySizes(Side: Integer);
var L: TLMDShellList; K, Prefix, Display: string; Keys: TArray<string>;
    U: TDirectorySizeUpdate;
begin
  if not Assigned(FDirectorySizeJobs[Side]) then Exit;
  FDirectorySizeJobs[Side].Cancel;
  FDirectorySizeJobs[Side] := nil;
  FDirectorySizeWidthMayShrink[Side] := False;
  if Assigned(FDirectorySizeTimer) then
    FDirectorySizeTimer.Enabled := Assigned(FDirectorySizeJobs[1]) or
      Assigned(FDirectorySizeJobs[2]);
  if Assigned(FDirectorySizeValues[Side]) then
  begin
    Keys := FDirectorySizeValues[Side].Keys.ToArray;
    for K in Keys do
      if FDirectorySizeValues[Side].TryGetValue(K, U) and (U.Display = '…') then
        FDirectorySizeValues[Side].Remove(K);
  end;
  if not Assigned(FDirectorySizes) then Exit;
  if Side = 1 then L := LMDShellList1 else L := LMDShellList2;
  Prefix := L.Name + '|';
  Keys := FDirectorySizes.Keys.ToArray;
  // Fertige Ergebnisse bleiben beim manuellen Abbruch sichtbar.
  for K in Keys do
    if StartsText(Prefix, K) and FDirectorySizes.TryGetValue(K, Display) and
       (Display = '…') then FDirectorySizes.Remove(K);
end;

// Die bereits vorhandenen sichtbaren LMD-Eintraege liefern auch bei deutschen
// Shell-Anzeigenamen den realen Pfad. Keine Markierung umstellen und keine
// Dateiinhalte/rekursiven Metadaten im UI-Thread lesen.
function CollectDirectorySizeTasks(AList: TLMDShellList;
  const ParentPath: string; out Tasks: TArray<TDirectorySizeTask>): Boolean;
var
  Ctx: TRttiContext; Field: TRttiField; Cache, Obj: TObject; Raw: TList;
  TaskList: TList<TDirectorySizeTask>; Item: TLMDCustomShellItem;
  I, N, Row: Integer; Direct, Reverse: Boolean;
  Task: TDirectorySizeTask; Caption: string;
  function Matches(ViewIndex, CacheIndex: Integer): Boolean;
  var SI: TLMDCustomShellItem; C: string;
  begin
    Result := False;
    if not (TObject(Raw[CacheIndex]) is TLMDCustomShellItem) then Exit;
    SI := TLMDCustomShellItem(Raw[CacheIndex]);
    C := AList.Items[ViewIndex].Caption;
    Result := (C = SI.DisplayName) or (C = SI.ExtDisplayName);
  end;
begin
  Result := False;
  Tasks := nil;
  Ctx := TRttiContext.Create;
  TaskList := TList<TDirectorySizeTask>.Create;
  try
    try
      Field := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
      if Field = nil then Exit;
      Cache := Field.GetValue(AList).AsObject;
      if Cache = nil then Exit;
      Field := Ctx.GetType(Cache.ClassType).GetField('FList');
      if Field = nil then Exit;
      Obj := Field.GetValue(Cache).AsObject;
      if not (Obj is TList) then Exit;
      Raw := TList(Obj);
      N := Raw.Count;
      if N <> AList.Items.Count then Exit;
      if N = 0 then Exit(True);
      Direct := Matches(0, 0) and Matches(N - 1, N - 1);
      Reverse := Matches(0, N - 1) and Matches(N - 1, 0);
      if Direct and Reverse and (N > 1) then
        for I := 0 to N - 1 do
        begin
          if Direct then Direct := Matches(I, I);
          if Reverse then Reverse := Matches(I, N - 1 - I);
          if Direct <> Reverse then Break;
        end;
      if (not Direct and not Reverse) or (Direct and Reverse and (N > 1)) then Exit;
      for I := 0 to N - 1 do
      begin
        if not (TObject(Raw[I]) is TLMDCustomShellItem) then Exit;
        Item := TLMDCustomShellItem(Raw[I]);
        if not Item.IsFolder or (Item.DisplayName = '..') then Continue;
        if Reverse and not Direct then Row := N - 1 - I else Row := I;
        Caption := AList.Items[Row].Caption;
        if (Caption = '') or (Caption = '..') or
           ((Caption <> Item.DisplayName) and (Caption <> Item.ExtDisplayName)) then Continue;
        Task.Path := ExcludeTrailingPathDelimiter(Item.PathName);
        if not SameText(IncludeTrailingPathDelimiter(ExtractFileDir(Task.Path)),
          IncludeTrailingPathDelimiter(ParentPath)) then Continue;
        Task.Caption := Caption;
        TaskList.Add(Task);
      end;
      Tasks := TaskList.ToArray;
      Result := True;
    except
      Tasks := nil;
    end;
  finally
    TaskList.Free;
    Ctx.Free;
  end;
end;

procedure TFreePDF64_Form.RequestAllDirectorySizes(AList: TLMDShellList);
var Side: Integer; F: TLMDShellFolder; Path: string;
    Tasks: TArray<TDirectorySizeTask>;
begin
  if AList.IsEditing or TransferUIActive then Exit;
  if AList = LMDShellList1 then
  begin Side := 1; F := LMDShellFolder1; end
  else
  begin Side := 2; F := LMDShellFolder2; end;
  if Assigned(FZipViews[Side]) or not Assigned(F.ActiveFolder) then Exit;
  Path := F.ActiveFolder.PathName;
  if (Path = '') or StartsWithColons(Path) then Exit;
  if Side = 1 then ResetDirectorySizes(AList, F, FDirectorySizePath1, FDirectorySizeGeneration1)
  else ResetDirectorySizes(AList, F, FDirectorySizePath2, FDirectorySizeGeneration2);
  if Assigned(FDirectorySizeJobs[Side]) then
  begin
    CancelDirectorySizes(Side);
    UpdateDirectorySizeStatus(Side);
    FSizeColumnDirty[Side] := True;
    PostMessage(Handle, WM_APP + 173, Side, 0);
    AList.Invalidate;
    Exit;
  end;
  if not CollectDirectorySizeTasks(AList, Path, Tasks) then
  begin
    MessageDlg('Die Verzeichnisse konnten nicht eindeutig ermittelt werden.',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  StartDirectorySizeJob(Side, Tasks);
end;

procedure TFreePDF64_Form.DirectorySizesMenuClick(Sender: TObject);
var Side: Integer;
begin
  if TransferUIActive or FFolderTabBusy then Exit;
  if FActiveListSide = 2 then Side := 2 else Side := 1;
  if Assigned(FZipViews[Side]) then FZipViews[Side].CalculateDirectorySizes(True)
  else if Side = 2 then RequestAllDirectorySizes(LMDShellList2)
  else RequestAllDirectorySizes(LMDShellList1);
end;

procedure TFreePDF64_Form.RequestDirectorySize(AList: TLMDShellList;
  var Key: Word);
var
  Side: Integer; F: TLMDShellFolder;
  Task: TDirectorySizeTask; Attr: DWORD;
  Tasks: TArray<TDirectorySizeTask>;
begin
  if AList.IsEditing or not Assigned(AList.Selected) or
     not Assigned(AList.SelectedItem) then Exit;
  if AList.Selected.Caption = '..' then Exit;
  if AList = LMDShellList1 then
  begin Side := 1; F := LMDShellFolder1; end
  else
  begin Side := 2; F := LMDShellFolder2; end;
  if Assigned(FZipViews[Side]) or not Assigned(F.ActiveFolder) then Exit;
  Task.Path := AList.SelectedItem.PathName;
  Task.Caption := AList.Selected.Caption;
  Attr := GetFileAttributes(PChar(DirectorySizeLongPath(Task.Path)));
  if ((Attr <> INVALID_FILE_ATTRIBUTES) and ((Attr and FILE_ATTRIBUTE_DIRECTORY) = 0)) or
     ((Attr = INVALID_FILE_ATTRIBUTES) and not AList.SelectedItem.IsFolder) then
  begin
    PropertiesBtn.Click;
    Exit;
  end;
  Key := 0;
  if (F.ActiveFolder.PathName = '') or StartsWithColons(F.ActiveFolder.PathName) then Exit;
  if Side = 1 then ResetDirectorySizes(AList, F, FDirectorySizePath1, FDirectorySizeGeneration1)
  else ResetDirectorySizes(AList, F, FDirectorySizePath2, FDirectorySizeGeneration2);
  if Assigned(FDirectorySizeJobs[Side]) then
  begin
    if FDirectorySizeJobs[Side].TryAppend(Task) then Exit;
    // Der Worker ist fertig, der letzte Timerlauf steht noch aus.
    DirectorySizeTick(nil);
    if Assigned(FDirectorySizeJobs[Side]) then Exit;
  end;
  SetLength(Tasks, 1);
  Tasks[0] := Task;
  StartDirectorySizeJob(Side, Tasks);
end;

// ZIP-Metadaten einmal pro angezeigtem Archiv einlesen, nicht pro Zelle.
procedure TFreePDF64_Form.LoadZipMeta(AList: TLMDShellList);
var
  Side, I: Integer;
  Folder: TLMDShellFolder;
  P, A, E, N, D: string;
  Z: TZipFile;
  H: TZipHeader;
  Names: TArray<string>;
  IsDir: Boolean;
begin
  if AList = LMDShellList1 then
  begin Side := 1; Folder := LMDShellFolder1; end
  else begin Side := 2; Folder := LMDShellFolder2; end;
  if not Assigned(Folder.ActiveFolder) then Exit;
  P := ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName);
  if not SplitZipPath(P, A, E) then
    if SameText(ExtractFileExt(P), '.zip') and FileExists(P) then A := P
    else A := '';
  FZipMetaFolder[Side] := P;
  FZipMetaEntry[Side] := E;
  if SameText(FZipMetaPath[Side], A) then Exit;
  FZipMetaPath[Side] := A;
  FreeAndNil(FZipMeta[Side]);
  if (A = '') or IsReadOnlyArchive(A) then Exit;
  FZipMeta[Side] := TDictionary<string, string>.Create;
  Z := TZipFile.Create;
  try
    try
      Z.Open(A, zmRead);
      Names := Z.FileNames;
      for I := 0 to High(Names) do
      begin
        N := StringReplace(Names[I], '/', '\', [rfReplaceAll]);
        IsDir := (N <> '') and (N[Length(N)] = '\');
        N := ExcludeTrailingPathDelimiter(N);
        H := Z.FileInfo[I];
        if not IsDir then
          FZipMeta[Side].AddOrSetValue('S|' + N, DirectorySizeText(Int64(H.UncompressedSize64)));
        if H.ModifiedDateTime <> 0 then
        begin
          try
            D := DateTimeToStr(FileDateToDateTime(Integer(H.ModifiedDateTime)));
            FZipMeta[Side].AddOrSetValue('D|' + N, D);
          except
            // Ungueltige oder fehlende Zeitstempel bleiben leer.
          end;
        end;
      end;
    except
      FZipMeta[Side].Clear;
    end;
  finally
    Z.Free;
  end;
end;

procedure TFreePDF64_Form.DrawSizeCell(AList: TLMDShellList; var Msg: TMessage);
var
  CD: PNMLVCustomDraw;
  ItemIndex, Side, Sub: Integer;
  Bytes: Int64;
  SizeText, ArchivePath, P, A, E, Prefix: string;
  Folder: TLMDShellFolder;
  Item: TListItem;
  FileData: WIN32_FILE_ATTRIBUTE_DATA;
  R: TRect;
  Selected: Boolean;
  OldBkMode: Integer;
  OldColor: COLORREF;
  Brush: HBRUSH;
  State: LRESULT;
  SampleColor, ListColor, PreviousBrushColor: COLORREF;
  SampleX, SampleY: Integer;
  EdgeY: Integer;
  EdgeColor: COLORREF;
  EdgeRect: TRect;
begin
  // Nur die Groessenspalte (erste Unterspalte) zeichnen.
  if (Msg.Msg <> CN_NOTIFY) and (Msg.Msg <> WM_NOTIFY) then Exit;
  if Msg.LParam = 0 then Exit;
  if (PNMHDR(Msg.LParam)^.code <> NM_CUSTOMDRAW) or
     (PNMHDR(Msg.LParam)^.hwndFrom <> AList.Handle) then Exit;
  CD := PNMLVCustomDraw(Msg.LParam);
  if CD^.nmcd.dwDrawStage <> (CDDS_ITEMPREPAINT or CDDS_SUBITEM) then Exit;
  Sub := CD^.iSubItem;
  if (Sub <> 1) and (Sub <> 3) then Exit;

  ItemIndex := Integer(CD^.nmcd.dwItemSpec);
  if (ItemIndex < 0) or (ItemIndex >= AList.Items.Count) then Exit;
  if AList = LMDShellList1 then
  begin Side := 1; Folder := LMDShellFolder1; end
  else begin Side := 2; Folder := LMDShellFolder2; end;
  if (Sub = 3) and (not Assigned(FZipMeta[Side]) or (FZipMetaPath[Side] = '')) then Exit;
  P := '';
  if Assigned(FZipMeta[Side]) and (FZipMetaPath[Side] <> '') then
    if Assigned(Folder.ActiveFolder) then
      P := ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName);
  if Assigned(FZipMeta[Side]) and (FZipMetaPath[Side] <> '') and
     (SameText(P, FZipMetaPath[Side]) or
      SameText(P, FZipMetaFolder[Side]) or
      (SplitZipPath(P, A, E) and SameText(A, FZipMetaPath[Side]))) then
  begin
    if SameText(P, FZipMetaPath[Side]) then E := ''
    else if SameText(P, FZipMetaFolder[Side]) then E := FZipMetaEntry[Side];
    if E <> '' then E := IncludeTrailingPathDelimiter(E);
    if Sub = 1 then Prefix := 'S|' else Prefix := 'D|';
    Item := AList.Items[ItemIndex];
    if not FZipMeta[Side].TryGetValue(Prefix + E + Item.Caption, SizeText) then Exit;
  end
  else
  begin
  if Sub <> 1 then Exit;
  // Virtuellen ListItem nur einmal pro tatsaechlich gezeichneter Zelle holen.
  Item := AList.Items[ItemIndex];
  if not Assigned(FDirectorySizes) or (FDirectorySizes.Count = 0) or
     not FDirectorySizes.TryGetValue(DirectorySizeKey(AList,
       Item.Caption), SizeText) then
  begin
    if Item.SubItems.Count = 0 then Exit;
    if not TryStrToInt64(Trim(Item.SubItems[0]), Bytes) then
    begin
      // ZIP-Archive sind Shell-Ordner, auf dem Datentraeger aber Dateien.
      if not IsSupportedArchive(Item.Caption) then Exit;
      if AList = LMDShellList1 then Folder := LMDShellFolder1
      else Folder := LMDShellFolder2;
      if not Assigned(Folder.ActiveFolder) then Exit;
      ArchivePath := IncludeTrailingPathDelimiter(Folder.ActiveFolder.PathName) +
        Item.Caption;
      if not GetFileAttributesEx(PChar(ArchivePath), GetFileExInfoStandard, @FileData) then Exit;
      if (FileData.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then Exit;
      Bytes := (Int64(FileData.nFileSizeHigh) shl 32) or FileData.nFileSizeLow;
    end;
    if Bytes < 0 then Exit;
    SizeText := FormattedFileSize(Bytes);
  end;

  end;

  // Rechteck des Subitems vom nativen ListView abfragen.
  R.Left := LVIR_BOUNDS;
  R.Top := Sub;
  if SendMessage(AList.Handle, LVM_GETSUBITEMRECT, WPARAM(ItemIndex),
    LPARAM(@R)) = 0 then Exit;

  // Die LMDShellList zeichnet Auswahl- und HotTrack-Hintergruende selbst.
  // Bei Sonderfarben die bereits gezeichnete Nachbarzelle abtasten.
  // Dadurch wird kein eigener weisser Streifen erzeugt.
  // Keine erneuten Shell-Abfragen und keine Veraenderung der Listeneintraege.
  State := SendMessage(AList.Handle, LVM_GETITEMSTATE,
    WPARAM(ItemIndex), LPARAM(LVIS_SELECTED or LVIS_FOCUSED or LVIS_DROPHILITED));
  Selected := (State and LVIS_SELECTED) <> 0;
  SampleX := R.Left - 3;
  SampleY := R.Top + (R.Bottom - R.Top) div 2;
  SampleColor := CLR_INVALID;
  ListColor := ColorToRGB(AList.Color);
  // Bei einer normalen Zeile mit bestaetigter Listen-Hintergrundfarbe
  // braucht GetPixel die GDI-Zeichenschlange nicht zu synchronisieren.
  // Auswahl, Fokus, Drag-Ziel und abweichende Farben exakt wie bisher.
  if (SampleX >= 0) and
     ((State and (LVIS_SELECTED or LVIS_FOCUSED or LVIS_DROPHILITED)) = 0) and
     (CD^.clrTextBk = ListColor) and ((CD^.nmcd.uItemState and $0040) = 0) then
    SampleColor := ListColor
  else if SampleX >= 0 then
    SampleColor := GetPixel(CD^.nmcd.hdc, SampleX, SampleY);

  if SampleColor <> CLR_INVALID then
  begin
    // Gleiche Farbe ohne einen neuen GDI-Pinsel pro Groessenzelle.
    Brush := GetStockObject(DC_BRUSH);
    PreviousBrushColor := SetDCBrushColor(CD^.nmcd.hdc, SampleColor);
    if (Brush <> 0) and (PreviousBrushColor <> CLR_INVALID) then
    begin
      FillRect(CD^.nmcd.hdc, R, Brush);
      SetDCBrushColor(CD^.nmcd.hdc, PreviousBrushColor);
    end
    else
    begin
      if PreviousBrushColor <> CLR_INVALID then
        SetDCBrushColor(CD^.nmcd.hdc, PreviousBrushColor);
      Brush := CreateSolidBrush(SampleColor);
      if Brush <> 0 then
      begin
        FillRect(CD^.nmcd.hdc, R, Brush);
        DeleteObject(Brush);
      end;
    end;
    if (GetRValue(SampleColor) * 299 + GetGValue(SampleColor) * 587 +
        GetBValue(SampleColor) * 114) < 128000 then
      OldColor := SetTextColor(CD^.nmcd.hdc, RGB(255, 255, 255))
    else
      OldColor := SetTextColor(CD^.nmcd.hdc, GetSysColor(COLOR_WINDOWTEXT));
  end
  else
  begin
    // Nur bei fehlgeschlagenem Sampling auf Systemfarben zurueckfallen.
    if Selected then
    begin
      Brush := GetSysColorBrush(COLOR_HIGHLIGHT);
      OldColor := SetTextColor(CD^.nmcd.hdc, GetSysColor(COLOR_HIGHLIGHTTEXT));
    end
    else
    begin
      Brush := GetSysColorBrush(COLOR_WINDOW);
      OldColor := SetTextColor(CD^.nmcd.hdc, GetSysColor(COLOR_WINDOWTEXT));
    end;
    FillRect(CD^.nmcd.hdc, R, Brush);
  end;
  if Msg.Msg <> CN_NOTIFY then FMarkedDrawKnown[Side] := False;
  if MarkedForDrawing(AList, Folder, Side, ItemIndex) then
    SetTextColor(CD^.nmcd.hdc, RGB(255, 0, 0));
  // Die vom nativen ListView gezeichneten oberen/unteren Linien
  // in der Groessenspalte fortsetzen, statt eigene Rahmen zu erfinden.
  // Die Farbe wird je Randpixel aus der direkt linken Spalte uebernommen.
  if Selected and (SampleX >= 0) then
  begin
    EdgeRect := R;
    for EdgeY := 0 to 1 do
    begin
      if EdgeY = 0 then
        SampleY := R.Top
      else
        SampleY := R.Bottom - 1;
      EdgeColor := GetPixel(CD^.nmcd.hdc, SampleX, SampleY);
      if EdgeColor <> CLR_INVALID then
      begin
        Brush := CreateSolidBrush(EdgeColor);
        EdgeRect.Top := SampleY;
        EdgeRect.Bottom := SampleY + 1;
        FillRect(CD^.nmcd.hdc, EdgeRect, Brush);
        DeleteObject(Brush);
      end;
    end;
  end;
  OldBkMode := SetBkMode(CD^.nmcd.hdc, TRANSPARENT);
  InflateRect(R, -5, 0);
  if Sub = 1 then State := DT_RIGHT else State := DT_LEFT;
  DrawText(CD^.nmcd.hdc, PChar(SizeText), Length(SizeText), R,
    Cardinal(State) or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  SetBkMode(CD^.nmcd.hdc, OldBkMode);
  SetTextColor(CD^.nmcd.hdc, OldColor);
  // Nur diese Zelle ueberspringt das Standardzeichnen; andere bleiben LMD.
  Msg.Result := CDRF_SKIPDEFAULT;
end;

procedure TFreePDF64_Form.ZipApplicationMessage(var Msg: TMsg; var Handled: Boolean);
var Side, PartialIndex: Integer; V: TFreePDFZipList; T: TTabControl; P: TPoint;
    LeftList, RightList, TargetList: TWinControl;
    FavBox: TListBox;
    FavIndex: Integer;
begin
  if HandleStartBoxMessage(Msg, Handled) then Exit;
  // Jede neue Pfeiltastenbetätigung toggelt den aktuellen Eintrag,
  // auch wenn Umschalt zwischen zwei Tastendrücken gehalten wird.
  // Nur die automatische Tastenwiederholung behält den bisherigen Modus.
  if ((Msg.wParam = VK_SHIFT) or (Msg.wParam = VK_LSHIFT) or
      (Msg.wParam = VK_RSHIFT) or (Msg.wParam = VK_UP) or
      (Msg.wParam = VK_DOWN)) and
     (((Msg.message = WM_KEYUP) or (Msg.message = WM_SYSKEYUP)) or
      (((Msg.message = WM_KEYDOWN) or (Msg.message = WM_SYSKEYDOWN)) and
       ((NativeUInt(Msg.lParam) and $40000000) = 0))) then
    for Side := 1 to 2 do
    begin
      FShiftArrowMode[Side] := samIdle;
      if Assigned(FZipViews[Side]) then FZipViews[Side].ResetShiftArrowMode;
    end;
  if Handled or TransferUIActive then Exit;
  // Den Strg-Linksklick vor der nativen Listbox abfangen, damit OnClick
  // nicht zusätzlich das Verzeichnis der bisherigen Registerkarte ändert.
  if (Msg.message = WM_LBUTTONDOWN) or (Msg.message = WM_LBUTTONDBLCLK) then
  begin
    FFavoriteCtrlClickSide := 0;
    if ((Msg.wParam and MK_CONTROL) <> 0) and FormLoaded and
       (Screen.ActiveForm = Self) and (Application.ModalLevel = 0) and
       not FFolderTabBusy then
      for Side := 1 to 2 do
      begin
        if not FavoritePopupVisible(Side) then Continue;
        if Side = 1 then FavBox := FavLbL else FavBox := FavLbR;
        if not FavBox.HandleAllocated or (Msg.hwnd <> FavBox.Handle) then
          Continue;
        P := FavBox.ScreenToClient(Msg.pt);
        FavIndex := FavBox.ItemAtPos(P, True);
        if FavIndex < 0 then Continue;
        FFavoriteCtrlClickSide := Side;
        FFavoriteCtrlClickIndex := FavIndex;
        Handled := True;
        Exit;
      end;
  end
  else if (Msg.message = WM_LBUTTONUP) and
          (FFavoriteCtrlClickSide in [1, 2]) then
  begin
    Side := FFavoriteCtrlClickSide;
    FFavoriteCtrlClickSide := 0;
    Handled := True;
    // Nur bestätigen, wenn die Maustaste über demselben Eintrag losgelassen
    // wird. Ein zwischenzeitlich geschlossenes Popup bleibt geschlossen.
    if FormLoaded and (Screen.ActiveForm = Self) and
       (Application.ModalLevel = 0) and FavoritePopupVisible(Side) then
    begin
      if Side = 1 then FavBox := FavLbL else FavBox := FavLbR;
      if FavBox.HandleAllocated and (Msg.hwnd = FavBox.Handle) then
      begin
        P := FavBox.ScreenToClient(Msg.pt);
        if FavBox.ItemAtPos(P, True) = FFavoriteCtrlClickIndex then
          OpenFavoriteInNewTab(Side, FFavoriteCtrlClickIndex);
      end;
    end;
    Exit;
  end;
  // Nach der Bestätigung darf gehaltenes Enter nicht die Dateiliste öffnen.
  if Msg.wParam = VK_RETURN then
  begin
    if Msg.message = WM_KEYUP then FFavoriteAcceptedEnter := False
    else if Msg.message = WM_KEYDOWN then
    begin
      if (NativeUInt(Msg.lParam) and $40000000) = 0 then
        FFavoriteAcceptedEnter := False
      else if FFavoriteAcceptedEnter and (Screen.ActiveForm = Self) then
      begin
        Handled := True;
        Exit;
      end;
    end;
  end;
  // Favoriten vor der Dateilisten- und Dialogtastenverarbeitung behandeln.
  if (Msg.message = WM_KEYDOWN) and
     ((Msg.wParam = VK_ESCAPE) or (Msg.wParam = Ord('D')) or
      (Msg.wParam = VK_UP) or (Msg.wParam = VK_DOWN) or
      (Msg.wParam = VK_HOME) or (Msg.wParam = VK_END) or
      (Msg.wParam = VK_RETURN)) and FormLoaded and
     ((Msg.wParam = Ord('D')) or FavoritePopupVisible(1) or
      FavoritePopupVisible(2)) and
     (Screen.ActiveForm = Self) and (Application.ModalLevel = 0) and
     not LMDShellList1.IsEditing and not LMDShellList2.IsEditing then
  begin
    if (Msg.wParam = VK_ESCAPE) and
       (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
       (GetKeyState(VK_SHIFT) >= 0) then
    begin
      Side := 0;
      if FavoritePopupVisible(1) then Side := 1
      else if FavoritePopupVisible(2) then Side := 2;
      if Side <> 0 then
      begin
        Handled := True;
        FavClose;
        if Assigned(FZipViews[Side]) then TargetList := FZipViews[Side].ListView
        else if Side = 1 then TargetList := LMDShellList1
        else TargetList := LMDShellList2;
        if TargetList.CanFocus and not TargetList.Focused then
          TargetList.SetFocus;
        Exit;
      end;
    end;
    if (Msg.wParam in [VK_UP, VK_DOWN, VK_HOME, VK_END, VK_RETURN]) and
       (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
       (GetKeyState(VK_SHIFT) >= 0) and
       FavoriteNavigateKey(Word(Msg.wParam)) then
    begin
      Handled := True;
      Exit;
    end;
    if (Msg.wParam = Ord('D')) and
       (GetKeyState(VK_CONTROL) < 0) and (GetKeyState(VK_MENU) >= 0) and
       (GetKeyState(VK_SHIFT) >= 0) and not StartBoxHasFocus and
       not Memo1.Focused and not MemoSearchOwnsFocus and
       (not Assigned(FQuickList) or (ActiveControl <> FQuickEdit)) then
    begin
      Side := FActiveListSide;
      if LMDShellList1.Focused then Side := 1
      else if LMDShellList2.Focused then Side := 2;
      // Dieselbe Freigabe wie beim Favoriten-Button (auch im ZIP-Modus).
      if ((Side = 1) and FavLinks.Enabled and FavLinks.Visible) or
         ((Side = 2) and FavRechts.Enabled and FavRechts.Visible) then
      begin
        Handled := True;
        if not FavoritePopupVisible(Side) then
          ToggleFavoritePopup(Side);
        Exit;
      end;
    end;
  end;
  // Alt+Enter vor LMD und der VCL-Menüverarbeitung abfangen.
  if (Msg.message = WM_SYSKEYDOWN) and (Msg.wParam = VK_RETURN) and
     FormLoaded and (Screen.ActiveForm = Self) and
     (KeyDataToShiftState(LongInt(Msg.lParam)) * [ssShift, ssCtrl, ssAlt] = [ssAlt]) then
  begin
    Side := 0;
    if LMDShellList1.Focused and not LMDShellList1.IsEditing then Side := 1
    else if LMDShellList2.Focused and not LMDShellList2.IsEditing then Side := 2;
    if Side <> 0 then
    begin
      Handled := True;
      FActiveListSide := Side;
      if (NativeUInt(Msg.lParam) and $40000000) = 0 then PropertiesBtnClick(Self);
      Exit;
    end;
    if (FActiveListSide in [1,2]) and Assigned(FZipViews[FActiveListSide]) and
       FZipViews[FActiveListSide].ListView.Focused then
    begin
      Handled := True;
      if (NativeUInt(Msg.lParam) and $40000000) = 0 then PropertiesBtnClick(Self);
      Exit;
    end;
  end;
  // Strg+Mausrad nur über dem sichtbaren Memo abfangen, unabhängig vom
  // Tastaturfokus. Keine normale Scroll- oder Nachladeaktion weiterleiten.
  if Msg.message = WM_MOUSEWHEEL then
  begin
    if FormLoaded and (Screen.ActiveForm = Self) and
       (Application.ModalLevel = 0) and
       PDFPanel.Visible and Memo1.Visible and Memo1.HandleAllocated and
       ((LoWord(Msg.wParam) and MK_CONTROL) <> 0) and
       (WindowFromPoint(Msg.pt) = Memo1.Handle) then
    begin
      Handled := True;
      MemoZoomWheel(SmallInt(HiWord(Msg.wParam)));
      Exit;
    end;
    FMemoZoomWheelRemainder := 0;
  end;

  // Beim Öffnen hat das Suchfeld den Fokus. Das Mausrad über der großen
  // Memo-Vorschau soll trotzdem direkt das Memo scrollen.
  if (Msg.message = WM_MOUSEWHEEL) and FormLoaded and
     (Screen.ActiveForm = Self) and FBottomPreviewActive and
     Assigned(FMemoPreviewStream) and Memo1.HandleAllocated and
     Memo1.Visible and (Msg.hwnd <> Memo1.Handle) and
     (WindowFromPoint(Msg.pt) = Memo1.Handle) then
  begin
    SendMessage(Memo1.Handle, WM_MOUSEWHEEL, Msg.wParam, Msg.lParam);
    Handled := True;
    Exit;
  end;
  // Die lokale Memo-Suche hat Vorrang vor den globalen Tastenkürzeln.
  if (Msg.message = WM_KEYDOWN) and FormLoaded and
     (Screen.ActiveForm = Self) and (Memo1.Focused or MemoSearchOwnsFocus) then
  begin
    if MemoSearchKey(Word(Msg.wParam), KeyDataToShiftState(LongInt(Msg.lParam))) then
    begin
      Handled := True;
      Exit;
    end;
    // Texteingabe und Dialognavigation nicht an ZIP-/Tab-Aktionen weiterleiten.
    if MemoSearchOwnsFocus and (Msg.wParam <> VK_F1) then Exit;
  end;
  // Umschalt+Leertaste berechnet alle sichtbaren Verzeichnisse im
  // aktiven Dateifenster. Tastenwiederholungen duerfen nicht abbrechen.
  if (Msg.message = WM_KEYDOWN) and (Msg.wParam = VK_SPACE) and FormLoaded and
     (Screen.ActiveForm = Self) and (GetKeyState(VK_SHIFT) < 0) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    if LMDShellList1.Focused and not LMDShellList1.IsEditing and not Assigned(FZipViews[1]) then
      Side := 1
    else if LMDShellList2.Focused and not LMDShellList2.IsEditing and not Assigned(FZipViews[2]) then
      Side := 2
    else if Assigned(FZipViews[1]) and FZipViews[1].ListView.Focused then Side := 1
    else if Assigned(FZipViews[2]) and FZipViews[2].ListView.Focused then Side := 2
    else Side := 0;
    if Side <> 0 then
    begin
      Handled := True;
      if (NativeUInt(Msg.lParam) and $40000000) = 0 then
      begin
        FActiveListSide := Side;
        DirectorySizesMenuClick(Self);
      end;
      Exit;
    end;
  end;
  // F1: Funktionsuebersicht auch bei aktiver ZIP-Liste.
  if (Msg.message = WM_KEYDOWN) and (Msg.wParam = VK_F1) and
     FormLoaded and ((Screen.ActiveForm = Self) or (GetActiveWindow = Handle)) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
     (GetKeyState(VK_SHIFT) >= 0) then
  begin
    Handled := True;
    if (NativeUInt(Msg.lParam) and $40000000) = 0 then
      Anleitung1Click(Self);
    Exit;
  end;
  // Tab wechselt direkt zwischen den sichtbaren Dateilisten, bevor VCL
  // oder LMDShell die Nachricht als normale Dialognavigation verarbeiten.
  // Nur der tatsächliche Tastaturfokus entscheidet über die Wechselfolge.
  if (Msg.message = WM_KEYDOWN) and (Msg.wParam = VK_TAB) and
     FormLoaded and (Screen.ActiveForm = Self) and not FFolderTabBusy and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
     not LMDShellList1.IsEditing and not LMDShellList2.IsEditing then
  begin
    if Assigned(FZipViews[1]) then LeftList := FZipViews[1].ListView
    else LeftList := LMDShellList1;
    if Assigned(FZipViews[2]) then RightList := FZipViews[2].ListView
    else RightList := LMDShellList2;
    TargetList := nil;
    if LeftList.Focused then TargetList := RightList
    else if RightList.Focused then TargetList := LeftList;
    if Assigned(TargetList) and TargetList.CanFocus then
    begin
      Handled := True;
      if not Assigned(FZipViews[1]) and not Assigned(FZipViews[2]) then
      begin
        // OnEnter läuft während des Fokuswechsels. Die native Auswahl
        // einmal danach abgleichen, wenn das Zielfenster wirklich aktiv ist.
        FPaneTabFocusSwitch := True;
        try
          TargetList.SetFocus;
          if TargetList.Focused then
          begin
            if TargetList = LMDShellList1 then FActiveListSide := 1
            else FActiveListSide := 2;
            NormalizeDriveSelection;
          end;
        finally
          FPaneTabFocusSwitch := False;
        end;
      end
      else
        TargetList.SetFocus;
      Exit;
    end;
  end;
  // Tab-Shortcuts vor Dialognavigation und Menüverarbeitung abfangen.
  if (Msg.message = WM_KEYDOWN) and FormLoaded and
     (Screen.ActiveForm = Self) and not FFolderTabBusy and
     (FActiveListSide in [1, 2]) and (ActiveControl <> FQuickEdit) and
     (GetKeyState(VK_CONTROL) < 0) and (GetKeyState(VK_MENU) >= 0) then
  begin
    if Msg.wParam = VK_TAB then
    begin
      Handled := True;
      if GetKeyState(VK_SHIFT) < 0 then FolderTabCommand(FActiveListSide, 4)
      else FolderTabCommand(FActiveListSide, 3);
      Exit;
    end;
    if (Msg.wParam = Ord('T')) and (GetKeyState(VK_SHIFT) >= 0) then
    begin
      Handled := True;
      FolderTabCommand(FActiveListSide, 1);
      Exit;
    end;
  end;
  // Den gekuerzt dargestellten naechsten Tab sicher aktivieren. Wenn
  // Windows beim Auswaehlen weiterscrollt, darf das folgende MouseUp nicht
  // versehentlich als Verschieben auf eine andere Registerkarte gelten.
  if (Msg.message = WM_LBUTTONDOWN) and FormLoaded and
     (Screen.ActiveForm = Self) and not FFolderTabBusy then
  begin
    for Side := 1 to 2 do
    begin
      T := FFolderTabs[Side];
      if not (T is TFolderStripTabControl) or not T.HandleAllocated or
         not T.Showing or (Msg.hwnd <> T.Handle) then Continue;
      P := T.ScreenToClient(Msg.pt);
      if T.MultiLine then
      begin
        FFolderTabDragIndex[Side] := FolderTabAt(T, P.X, P.Y);
        FFolderTabClickIndex[Side] := FFolderTabDragIndex[Side];
        FFolderTabDragStart[Side] := P;
        Continue;
      end;
      PartialIndex := TFolderStripTabControl(T).PartialTabAt(P.X, P.Y);
      if (PartialIndex < 0) or (PartialIndex = FFolderTabIndex[Side]) then Continue;
      FFolderTabDragIndex[Side] := -1;
      Handled := True;
      SwitchFolderTab(Side, PartialIndex);
      Exit;
    end;
  end;
  // Freie Registerkartenfläche vor der nativen Tab-Nachrichtenverarbeitung erkennen.
  if ((Msg.message = WM_LBUTTONDBLCLK) or (Msg.message = WM_RBUTTONUP)) and FormLoaded and
     (Screen.ActiveForm = Self) and not FFolderTabBusy then
  begin
    for Side := 1 to 2 do
    begin
      T := FFolderTabs[Side];
      if not Assigned(T) then Continue;
      if not T.HandleAllocated or not T.Showing then Continue;
      if (Msg.hwnd <> T.Handle) and
         (Msg.hwnd <> FFolderTabPanel[Side].Handle) then Continue;
      P := T.ScreenToClient(Msg.pt);
      if (Msg.message = WM_LBUTTONDBLCLK) and T.MultiLine and
         (FFolderTabClickIndex[Side] >= 0) and
         (FFolderTabClickIndex[Side] < T.Tabs.Count) and
         (FFolderTabClickIndex[Side] = FFolderTabIndex[Side]) and
         (Abs(P.X - FFolderTabDragStart[Side].X) <= MulDiv(4, T.CurrentPPI, 96)) and
         (Abs(P.Y - FFolderTabDragStart[Side].Y) <= MulDiv(4, T.CurrentPPI, 96)) then
      begin
        // Windows darf die aktive Tab-Zeile nach unten setzen. Bei einem
        // Doppelklick trotzdem den zuerst angeklickten Tab schliessen,
        // nicht eine andere Registerkarte an der neuen Bildschirmposition.
        PartialIndex := FFolderTabClickIndex[Side];
        FFolderTabClickIndex[Side] := -1;
        FFolderTabDragIndex[Side] := -1;
        Handled := True;
        if (T.Tabs.Count > 1) and not FolderTabLocked(Side, PartialIndex) then
        begin
          FFolderTabMenuIndex[Side] := PartialIndex;
          FolderTabMenuClick(FFolderTabMenu[Side].Items[7]);
        end;
        Exit;
      end;
      if not FolderTabEmptyAt(T, P.X, P.Y) then Continue;
      FFolderTabDragIndex[Side] := -1;
      Handled := True;
      if Msg.message = WM_RBUTTONUP then
        FolderTabMouseUp(T, mbRight, [], P.X, P.Y)
      else
        FolderTabCommand(Side, 1);
      Exit;
    end;
  end;
  // Zeichen direkt aus der ZIP-Liste an die vorhandene Schnellsuche leiten.
  if (Msg.message = WM_CHAR) and FormLoaded and (Screen.ActiveForm = Self) then
  begin
    if (Msg.wParam <= 32) or (Msg.wParam = 127) or
       (GetKeyState(VK_CONTROL) < 0) or (GetKeyState(VK_MENU) < 0) then Exit;
    for Side := 1 to 2 do
    begin
      V := FZipViews[Side];
      if not Assigned(V) then Continue;
      if not V.ListView.HandleAllocated or not V.Showing then Continue;
      if (Msg.hwnd <> V.ListView.Handle) or not V.ListView.Focused then Continue;
      Handled := True;
      if Side = 1 then QuickOpen(LMDShellList1, Char(Msg.wParam and $FFFF))
      else QuickOpen(LMDShellList2, Char(Msg.wParam and $FFFF));
      Exit;
    end;
    Exit;
  end;
  if (Msg.message <> WM_KEYDOWN) or (Msg.wParam <> Ord('A')) then Exit;
  if (GetKeyState(VK_CONTROL) and $8000) = 0 then Exit;
  if ((GetKeyState(VK_MENU) and $8000) <> 0) or
     ((GetKeyState(VK_SHIFT) and $8000) <> 0) then Exit;
  for Side := 1 to 2 do
  begin
    V := FZipViews[Side];
    if not Assigned(V) then Continue;
    if not V.ListView.HandleAllocated or not V.Showing then Continue;
    if (Msg.hwnd <> V.ListView.Handle) and
       not IsChild(V.ListView.Handle, Msg.hwnd) and
       (GetFocus <> V.ListView.Handle) then Continue;
    Handled := True;
    if (NativeUInt(Msg.lParam) and $40000000) = 0 then
      V.SelectArchiveItems;
    Exit;
  end;
end;

procedure TFreePDF64_Form.UpdateZipNormalCommands;
begin
  if csDestroying in ComponentState then Exit;
  if Assigned(FZipViews[1]) and (ActiveControl = FZipViews[1].ListView) then
    FActiveListSide := 1
  else if Assigned(FZipViews[2]) and (ActiveControl = FZipViews[2].ListView) then
    FActiveListSide := 2
  else if ActiveControl = LMDShellList1 then FActiveListSide := 1
  else if ActiveControl = LMDShellList2 then FActiveListSide := 2;
  ZipTestGuard;
end;

procedure TFreePDF64_Form.WMNormalParentSelection(var Msg: TMessage);
var L: TLMDShellList; Side: Integer;
begin
  Side := Integer(Msg.WParam);
  if not (Side in [1, 2]) then Exit;
  FNormalParentPending[Side] := False;
  if not FormLoaded or TransferUIActive or Assigned(FZipViews[Side]) then Exit;
  if Side = 1 then L := LMDShellList1 else L := LMDShellList2;
  if not L.HandleAllocated then Exit;
  // Erst den nativen Zustand pruefen; Shell-Objekte nur bei Bedarf lesen.
  if (ListView_GetItemState(L.Handle, 0, LVIS_SELECTED) and LVIS_SELECTED) = 0 then Exit;
  if (SendMessage(L.Handle, LVM_GETSELECTEDCOUNT, 0, 0) > 1) and
     (L.Items.Count > 0) and (L.Items[0].Caption = '..') then
    ListView_SetItemState(L.Handle, 0, 0, LVIS_SELECTED);
end;

procedure TFreePDF64_Form.ZipTestGuard;
  procedure Walk(P: TWinControl);
  var I: Integer; C: TControl;
  begin
    for I := 0 to P.ControlCount - 1 do
    begin
      C := P.Controls[I];
      if (C = LMDShellList1) or (C = LMDShellList2) or
         (C = FZipViews[1]) or (C = FZipViews[2]) or
         (C = FQuickPanel) or (C = FMemoSearchPanel) then Continue;
      // Laufwerksleisten bleiben auch bei geoeffnetem ZIP bedienbar.
      if (C = FDriveBars[1]) or (C = FDriveBars[2]) then Continue;
      // Registerkarten auch bei aktiver ZIP-Ansicht bedienbar lassen.
      if (C = FFolderTabPanel[1]) or (C = FFolderTabPanel[2]) then Continue;
      if (C = StartBoxBtn) or IsStartBoxControl(C) then Continue;
      // Dateimanager- und programmweite Funktionen arbeiten auch mit Archiven.
      if (C = AngleichenTB) or (C = TauschenTB) or (C = RefreshBt) or
         (C = FolderBtn) or (C = PropertiesBtn) or (C = SearchBtn) or
         (C = ToolButtonPDFViewer) or (C = LogBt) or (C = ConfigBtn) or
         (C = MonitorBtn) or (C = StatusBitBtn) then Continue;
      // Back/Fwd haben nur eine LMD-Historie, keine Archiv-Unterordnerhistorie.
      // Favoriten, Verzeichnis-History und direkte Spruenge sind Navigation.
      if (C = ComboBoxL) or (C = ComboBoxR) then Continue;
      if (C = FavLinks) or (C = FavRechts) or (C = QuellBtn) or
         (C = ZielBtn) or (C = FFavoritePopup[1]) or
         (C = FFavoritePopup[2]) then Continue;
      if (C = Btn_Copy) or (C = Btn_Move) or (C = Btn_View) or (C = BtnEditor) or (C = MemoBtnSlot) or (C = MemoBtnHost) or (C = MemoBtn) or
         (C = Memo1) or (C = Btn_NewFolder) or (C = Btn_Delete) then Continue;
      if (C is TWinControl) and (TWinControl(C).ControlCount > 0) then
        Walk(TWinControl(C))
      else if C.Enabled then
      begin FZipDisabledControls.Add(C); C.Enabled := False; end;
    end;
  end;
  procedure GuardMenu(M: TMenuItem);
  var J: Integer;
    function IsAncestorOf(Allowed: TMenuItem): Boolean;
    var P: TMenuItem;
    begin
      P := Allowed.Parent;
      while Assigned(P) and (P <> M) do P := P.Parent;
      Result := P = M;
    end;
  begin
    // Schnellsuche und Dateien > Beenden bleiben immer erreichbar.
    if (M = Schnellsuche1) or (M = Exit1) or (M = StartBoxMenu) or
       (M = Eigenschaften1) or (M = FDirectorySizesMenu) or
       (M = Suche2) or (M = ShowFolders1) or
       (M = Einstellungen1) or (M = Aktualisieren1) then Exit;
    // Hilfe einschliesslich aller Untermenues auch im ZIP-Fenster freigeben.
    if M = Hilfe1 then Exit;
    if IsAncestorOf(Schnellsuche1) or IsAncestorOf(Exit1) or
       IsAncestorOf(StartBoxMenu) or IsAncestorOf(Eigenschaften1) or
       IsAncestorOf(Suche2) or IsAncestorOf(ShowFolders1) or
       IsAncestorOf(Einstellungen1) or IsAncestorOf(Aktualisieren1) then
    begin
      for J := 0 to M.Count - 1 do GuardMenu(M.Items[J]);
    end
    else if M.Enabled then
    begin FZipDisabledMenus.Add(M); M.Enabled := False; end;
  end;
var I: Integer; C: TControl; M: TMenuItem; ZipActive, MenuLocked: Boolean;
begin
  if (csDestroying in ComponentState) or FFolderTabBusy then Exit;
  ZipActive := (FActiveListSide in [1, 2]) and Assigned(FZipViews[FActiveListSide]);
  if ZipActive = Assigned(FZipDisabledControls) then Exit;
  MenuLocked := not FZipPilotActive and not FZipExitPaintLocked and HandleAllocated and LockWindowUpdate(Handle);
  try
    if ZipActive then
    begin
      FZipDisabledControls := TList<TControl>.Create;
      FZipDisabledMenus := TList<TMenuItem>.Create;
      Walk(Self);
      PropertiesBtn.Hint := 'Eigenschaften des Archivs anzeigen [Alt+Eingabetaste]';
      if Assigned(Menu) then
        for I := 0 to Menu.Items.Count - 1 do
          GuardMenu(Menu.Items[I]);
      // Nur bei aktivem ZIP-Fenster sperren.
    end
    else
    begin
      if Assigned(FZipDisabledControls) then
        for C in FZipDisabledControls do C.Enabled := True;
      if Assigned(FZipDisabledMenus) then
        for M in FZipDisabledMenus do M.Enabled := True;
      FreeAndNil(FZipDisabledControls);
      FreeAndNil(FZipDisabledMenus);
      PropertiesBtn.Hint := 'Eigenschaften anzeigen [Alt+Eingabetaste]';
    end;
    MenuItemRightJustify(Hilfe1);
  finally
    if MenuLocked then
    begin
      LockWindowUpdate(0);
      RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_FRAME or RDW_NOCHILDREN);
    end;
  end;
end;

procedure TFreePDF64_Form.ZipPathChanged(Sender: TObject);
var V: TFreePDFZipList; P: string;
begin
  if not (Sender is TFreePDFZipList) then Exit;
  V := TFreePDFZipList(Sender);
  V.UpdateSizeColumn;
  P := IncludeTrailingBackslash(V.ArchivePath) +
    StringReplace(V.InnerPath, '/', '\', [rfReplaceAll]);
  if V = FZipViews[1] then
  begin
    SB_Left;
    Quelllabel.Hint := P;
    Quelllabel.Caption := 'Quelle - ' + MinimizeName(P + '*.*', Canvas,
      Max(1, Quelllabel.Width - (FavLinks.Width +
      QuellBtn.Width + ComboBoxL.Width)));
  end
  else if V = FZipViews[2] then
  begin
    SB_Right;
    Ziellabel.Hint := P;
    Ziellabel.Caption := 'Ziel - ' + MinimizeName(P + '*.*', Canvas,
      Max(1, Ziellabel.Width - (FavRechts.Width +
      ZielBtn.Width + ComboBoxR.Width)));
  end;
end;

procedure TFreePDF64_Form.ZipExitRequest(Sender: TObject);
begin
  if Sender = FZipViews[1] then PostMessage(Handle, WM_APP + 198, 1, 0)
  else if Sender = FZipViews[2] then PostMessage(Handle, WM_APP + 198, 2, 0);
end;

procedure TFreePDF64_Form.WMApplyMenuRightJustify(var Msg: TMessage);
begin
  if Assigned(Hilfe1) and Assigned(Hilfe1.Parent) then
    MenuItemRightJustify(Hilfe1);
end;

procedure TFreePDF64_Form.WMZipExit(var Msg: TMessage);
var PaintLocked: Boolean; L: TLMDShellList;
begin
  if not (Msg.WParam in [1, 2]) then Exit;
  if Msg.WParam = 1 then L := LMDShellList1 else L := LMDShellList2;
  PaintLocked := HandleAllocated and LockWindowUpdate(Handle);
  FZipExitPaintLocked := PaintLocked;
  try
    ZipClosePane(Integer(Msg.WParam), True);
  finally
    FZipExitPaintLocked := False;
    if PaintLocked then
    begin
      LockWindowUpdate(0);
      RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_FRAME or RDW_NOCHILDREN);
      if L.HandleAllocated and not FFolderRedrawLocked[Integer(Msg.WParam)] then
        RedrawWindow(L.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN);
    end;
  end;
end;

procedure TFreePDF64_Form.SaveZipColumnWidths(ASide: Integer);
var Ini: TIniFile; V: TListView; I, PPI: Integer; Section: string;
begin
  if not (ASide in [1, 2]) then Exit;
  if not Assigned(FZipViews[ASide]) then Exit;
  if FZipViews[ASide].ArchivePath = '' then Exit;
  if FindCmdLineSwitch('viewer-independent', ['-'], True) or
     FindCmdLineSwitch('viewer-empty', ['-'], True) then Exit;
  V := FZipViews[ASide].ListView;
  PPI := V.CurrentPPI;
  if (PPI <= 0) or (V.Columns.Count < 4) then Exit;
  Section := 'ZIP Columns ' + IntToStr(ASide);
  try
    Ini := TIniFile.Create(ExtractFilePath(Application.ExeName) + 'FreePDF64.ini');
    try
      for I := 0 to 3 do
        Ini.WriteInteger(Section, 'Width' + IntToStr(I),
          MulDiv(V.Columns[I].Width, 96, PPI));
    finally Ini.Free; end;
  except
    // Ein Schreibfehler darf das Schliessen des ZIP-Fensters nicht verhindern.
  end;
end;

procedure TFreePDF64_Form.LoadZipColumnWidths(ASide: Integer);
var Ini: TIniFile; V: TListView; I, W, PPI: Integer; Section: string;
begin
  if not (ASide in [1, 2]) then Exit;
  if not Assigned(FZipViews[ASide]) then Exit;
  V := FZipViews[ASide].ListView;
  PPI := V.CurrentPPI;
  if (PPI <= 0) or (V.Columns.Count < 4) then Exit;
  Section := 'ZIP Columns ' + IntToStr(ASide);
  try
    Ini := TIniFile.Create(ExtractFilePath(Application.ExeName) + 'FreePDF64.ini');
    try
      for I := 0 to 3 do
      begin
        if I = 1 then Continue; // Groesse wird automatisch bestimmt.
        W := Ini.ReadInteger(Section, 'Width' + IntToStr(I), -1);
        if (W >= 0) and (W <= 32767) then
          V.Columns[I].Width := MulDiv(W, PPI, 96);
      end;
    finally Ini.Free; end;
  except
    // Bei nicht lesbarer INI bleiben die bisherigen Standardbreiten erhalten.
  end;
end;

procedure TFreePDF64_Form.ZipClosePane(ASide: Integer; Navigate: Boolean);
var L: TLMDShellList;
begin
  if not Assigned(FZipViews[ASide]) then Exit;
  if ASide = 1 then L := LMDShellList1 else L := LMDShellList2;
  if FQuickZip = FZipViews[ASide] then QuickClose(False);
  SaveZipColumnWidths(ASide);
  L.Parent.DisableAlign;
  try
    L.Visible := True;
    FreeAndNil(FZipViews[ASide]);
  finally
    L.Parent.EnableAlign;
  end;
  ZipTestGuard;
  SyncFolderTab(ASide);
  if Navigate then
  begin
    ParentNavigate(L);
    if L.CanFocus then L.SetFocus;
  end;
end;

procedure TFreePDF64_Form.WMZipPilot(var Msg: TMessage);
var Folder: TLMDShellFolder; L: TLMDShellList; Archive: string; Side, I: Integer;
  PaintLocked: Boolean;
begin
  if not FormLoaded or FZipPilotActive or TransferUIActive or
     (csDestroying in ComponentState) then Exit;
  Side := Integer(Msg.WParam);
  case Side of
    1: begin Folder := LMDShellFolder1; L := LMDShellList1; end;
    2: begin Folder := LMDShellFolder2; L := LMDShellList2; end;
  else Exit; end;
  if not Assigned(Folder.ActiveFolder) then Exit;
  Archive := ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName);
  if not IsSupportedArchive(Archive) or not FileExists(Archive) then
  begin ZipClosePane(Side, False); Exit; end;
  if Assigned(FZipViews[Side]) then Exit;
  CancelDirectorySizes(Side);
  if FQuickList = L then QuickClose(False);
  FZipPilotActive := True;
  PaintLocked := not FFolderTabBusy and HandleAllocated and LockWindowUpdate(Handle);
  L.Parent.DisableAlign;
  try
    try
      FZipViews[Side] := TFreePDFZipList.Create(L.Parent);
      with FZipViews[Side] do
      begin
        Align := alNone;
        SetBounds(L.Left, L.Top, L.Width, L.Height);
        Anchors := L.Anchors;
        Font.Assign(L.Font);
        ListView.Font.Assign(L.Font);
        OnMouseDown := TransferDragMouseDown;
        ListView.OnDragOver := TransferDragOver;
        ListView.OnDragDrop := TransferDragDrop;
        for I := 0 to 3 do ListView.Columns[I].Width := L.Column[I].Width;
        OnExitArchive := ZipExitRequest;
        OnPathChanged := ZipPathChanged;
        OnOpenFile := ZipOpenFile;
        LoadZipColumnWidths(Side);
        OpenArchive(Archive);
        FPSetWindowSubclass(ListView.Handle, FreePDF64ZipGutterSubclass, $F64003, 0);
        ListView.Invalidate;
        Align := L.Align;
        BringToFront;
        L.Visible := False;
        Visible := True;
      end;
      SyncFolderTab(Side);
      FActiveListSide := Side;
      if FZipViews[Side].ListView.CanFocus then FZipViews[Side].ListView.SetFocus;
      ZipTestGuard;
    except
      on E: Exception do
      begin
        ZipClosePane(Side, False);
        MessageDlg('Archiv-Anzeige: ' + E.Message, mtError, [mbOK], 0);
      end;
    end;
  finally
    try
      L.Parent.EnableAlign;
    finally
      FZipPilotActive := False;
      if PaintLocked then
      begin
        LockWindowUpdate(0);
        RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_FRAME or RDW_NOCHILDREN);
        if Assigned(FZipViews[Side]) then
          RedrawWindow(FZipViews[Side].Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN)
        else
          RedrawWindow(L.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN);
      end;
    end;
  end;
end;

// Aus dem bereits vorhandenen LMD-Cache nur die Namen lesen. Ein
// virtuelles ListItem wird erst fuer einen passenden Treffer angefordert.
// Die Zuordnung wird an den Raendern und am Treffer ueberprueft.
function FindNavigationRow(AList: TLMDShellList;
  const Name, AltName: string; UseCache: Boolean; ExactCase: Boolean = False;
  LastMatch: Boolean = False): Integer;
var
  Ctx: TRttiContext;
  Field: TRttiField;
  Cache, Obj: TObject;
  Raw: TList;
  Count, I: Integer;
  FirstCaption, LastCaption: string;
  ForwardView, ReverseView, Candidate: Boolean;
  function Wanted(const Caption: string): Boolean;
  begin
    if ExactCase then
      Result := ((Name <> '') and (Caption = Name)) or
        ((AltName <> '') and (Caption = AltName))
    else
      Result := ((Name <> '') and SameText(Caption, Name)) or
        ((AltName <> '') and SameText(Caption, AltName));
  end;
  function ShellMatches(Index: Integer; const Caption: string): Boolean;
  var Item: TLMDCustomShellItem;
  begin
    Result := False;
    if not (TObject(Raw[Index]) is TLMDCustomShellItem) then Exit;
    Item := TLMDCustomShellItem(Raw[Index]);
    Result := SameText(Caption, Item.DisplayName) or
      SameText(Caption, Item.ExtDisplayName);
  end;
  function TryFind(out Row: Integer): Boolean;
  var Item: TLMDCustomShellItem; I, J: Integer;
  begin
    Result := False;
    Row := -1;
    Field := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
    if Field = nil then Exit;
    Cache := Field.GetValue(AList).AsObject;
    if Cache = nil then Exit;
    Field := Ctx.GetType(Cache.ClassType).GetField('FList');
    if Field = nil then Exit;
    Obj := Field.GetValue(Cache).AsObject;
    if not (Obj is TList) then Exit;
    Raw := TList(Obj);
    if Raw.Count <> Count then Exit;
    FirstCaption := AList.Items[0].Caption;
    LastCaption := AList.Items[Count - 1].Caption;
    ForwardView := ShellMatches(0, FirstCaption) and
      ShellMatches(Count - 1, LastCaption);
    ReverseView := ShellMatches(Count - 1, FirstCaption) and
      ShellMatches(0, LastCaption);
    if not ForwardView and not ReverseView then Exit;
    Candidate := False;
    for I := 0 to Count - 1 do
    begin
      if not (TObject(Raw[I]) is TLMDCustomShellItem) then Exit;
      Item := TLMDCustomShellItem(Raw[I]);
      if not (Wanted(Item.DisplayName) or Wanted(Item.ExtDisplayName)) then Continue;
      Candidate := True;
      if ForwardView and Wanted(AList.Items[I].Caption) then
      begin
        Row := Max(Row, I);
        if not LastMatch then Exit(True);
      end;
      J := Count - 1 - I;
      if ReverseView and Wanted(AList.Items[J].Caption) then
      begin
        Row := Max(Row, J);
        if not LastMatch then Exit(True);
      end;
    end;
    if Row >= 0 then Exit(True);
    // Ein nicht vorhandener kuenstlicher Eltern-Eintrag braucht keine
    // Shell-Abfrage aller Dateieintraege. Sonst den alten Suchweg nutzen.
    Result := not Candidate and (Name = '..') and (AltName = '');
  end;
begin
  Result := -1;
  Count := AList.Items.Count;
  if (Count = 0) or ((Name = '') and (AltName = '')) then Exit;
  if not LastMatch and Wanted(AList.Items[0].Caption) then Exit(0);
  if LastMatch and Wanted(AList.Items[Count - 1].Caption) then Exit(Count - 1);
  if UseCache then
  begin
    Ctx := TRttiContext.Create;
    try
      try
        if TryFind(Result) then Exit;
      except
        // Unbekannte LMD-Version: auf die bisherige Suche zurueckfallen.
      end;
    finally
      Ctx.Free;
    end;
  end;
  Result := -1;
  if LastMatch then
  begin
    for I := Count - 1 downto 0 do
      if Wanted(AList.Items[I].Caption) then Exit(I);
  end
  else
    for I := 1 to Count - 1 do
      if Wanted(AList.Items[I].Caption) then Exit(I);
end;

function LocalNavigationPath(const Path: string): Boolean;
begin
  Result := (Length(Path) >= 3) and (Path[2] = ':') and (Path[3] = '\');
end;

// Nur die Anzahl pruefen. Kein Cache-Objekt und kein Shell-Item
// wird aus seiner LMD-Besitzverwaltung geloest.
function MatchingNavigationCacheCount(AList: TLMDShellList): Boolean;
var
  Ctx: TRttiContext;
  Field: TRttiField;
  Cache, Obj: TObject;
begin
  Result := False;
  Ctx := TRttiContext.Create;
  try
    try
      Field := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
      if Field = nil then Exit;
      Cache := Field.GetValue(AList).AsObject;
      if Cache = nil then Exit;
      Field := Ctx.GetType(Cache.ClassType).GetField('FList');
      if Field = nil then Exit;
      Obj := Field.GetValue(Cache).AsObject;
      if not (Obj is TList) then Exit;
      Result := TList(Obj).Count = AList.Items.Count;
    except
      Result := False;
    end;
  finally Ctx.Free; end;
end;

procedure TFreePDF64_Form.ParentNavigate(AList: TLMDShellList);
var

  Folder: TLMDShellFolder;
  CurrentPath, ParentPath, Child, DisplayChild, Drive: string;
  I, Side: Integer;
  Item: TListItem;
  ListHandle, HeaderHandle: HWND;
  DesktopPath: array[0..MAX_PATH] of Char;

  WasZip, Detached, LocalFixed: Boolean;
  OldCount, SavedIndex: Integer;
  SavedSelection, SavedFocus: string;
  State: TLVItem;
  function AtOriginalFolder: Boolean;
  begin
    Result := Assigned(Folder.ActiveFolder) and
      SameText(ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName), CurrentPath);
  end;
  procedure RestoreOriginalView;
  var
    J: Integer;
  begin
    Inc(FRefreshDepth);
    try
      AList.RefreshData;
      State := Default(TLVItem);
      State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
      SendMessage(ListHandle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
      if SavedSelection <> '' then
      begin
        J := FindNavigationRow(AList, SavedSelection, '', True, True);
        if J >= 0 then
        begin
          State.stateMask := LVIS_SELECTED;
          State.state := LVIS_SELECTED;
          SendMessage(ListHandle, LVM_SETITEMSTATE, WPARAM(J), LPARAM(@State));
        end;
      end;
      if SavedFocus <> '' then
      begin
        J := FindNavigationRow(AList, SavedFocus, '', True, True);
        if J >= 0 then
        begin
          State.stateMask := LVIS_FOCUSED;
          State.state := LVIS_FOCUSED;
          SendMessage(ListHandle, LVM_SETITEMSTATE, WPARAM(J), LPARAM(@State));
          SendMessage(ListHandle, LVM_ENSUREVISIBLE, WPARAM(J), 0);
        end;
      end;
    finally Dec(FRefreshDepth); end;
  end;
begin

  if Assigned(FParentNavigationList) then Exit;
  FavClose;
  if AList = LMDShellList1 then
  begin
    Folder := LMDShellFolder1;
    Side := 1;
  end
  else
  begin
    Folder := LMDShellFolder2;
    Side := 2;
  end;
  if not Assigned(Folder.ActiveFolder) then Exit;

  CurrentPath := ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName);
  DisplayChild := Folder.ActiveFolder.DisplayName;
  // Der Shell-Desktop kann als virtueller Alias geliefert werden.
  if (CurrentPath = '') or StartsWithColons(CurrentPath) then
    if SameText(DisplayChild, 'Desktop') or
       SameText(CurrentPath, '::{00021400-0000-0000-C000-000000000046}') or
       SameText(CurrentPath, '::{B4BFCC3A-DB2C-424C-B029-7FE99A87C641}') then
      if SHGetFolderPath(0, CSIDL_DESKTOPDIRECTORY, 0, 0,
        PChar(@DesktopPath[0])) = S_OK then
        CurrentPath := ExcludeTrailingPathDelimiter(string(PChar(@DesktopPath[0])));
  Drive := ExtractFileDrive(CurrentPath);
  Child := ExtractFileName(CurrentPath);
  WasZip := ZipFolder(AList);
  Detached := False;
  SavedSelection := '';
  SavedFocus := '';
  LocalFixed := LocalNavigationPath(Folder.ActiveFolder.PathName) and
    (Length(Drive) = 2) and (Drive[2] = ':') and
    not SameText(CurrentPath, Drive) and not WasZip;
  if LocalFixed then
    LocalFixed := GetDriveType(PChar(IncludeTrailingPathDelimiter(Drive))) = DRIVE_FIXED;

  ListHandle := AList.Handle;
  OldCount := AList.Items.Count;
  HeaderHandle := SendMessage(ListHandle, LVM_GETHEADER, 0, 0);
  for I := 1 to 4 do
    FParentColumnWidths[I] := SendMessage(ListHandle, LVM_GETCOLUMNWIDTH, I, 0);
  FParentNavigationList := AList;
  SendMessage(ListHandle, WM_SETREDRAW, 0, 0);
  if HeaderHandle <> 0 then
    SendMessage(HeaderHandle, WM_SETREDRAW, 0, 0);
  try
    UpdateTreeFolderLinks;
    // Dateisystempfade direkt auflösen, unabhängig von Shell-Aliasnamen.
    if Drive <> '' then
    begin
      if SameText(CurrentPath, Drive) then
      begin
        if Copy(Drive, 1, 2) = '\\' then
          ParentPath := ExtractFileDir(Drive)
        else
          ParentPath := '::{20D04FE0-3AEA-1069-A2D8-08002B30309D}';
        Child := Drive;
      end
      else
        ParentPath := ExtractFileDir(CurrentPath);
      if (ParentPath = '') or SameText(ParentPath, CurrentPath) then Exit;
      if (Length(ParentPath) = 2) and (ParentPath[2] = ':') then
        ParentPath := IncludeTrailingPathDelimiter(ParentPath);
      // Bei grossen lokalen Listen den nativen virtuellen Zeilenbestand
      // vor LevelUp leeren. LMD bleibt alleiniger Besitzer des Shell-Caches.
      // Bei einer wirklichen Mehrfachmarkierung den bewaehrten Weg benutzen.
      if LocalFixed and (OldCount >= 128) and DirectoryExists(ParentPath) and
         not AList.IsEditing and (AList.SelCount <= 1) and not FParentBusy and
         (not Assigned(FMarkedPaths[Side]) or (FMarkedPaths[Side].Count = 0)) and
         ((GetWindowLong(ListHandle, GWL_STYLE) and LVS_OWNERDATA) <> 0) and
         MatchingNavigationCacheCount(AList) then
      begin
        SavedIndex := Integer(SendMessage(ListHandle, LVM_GETNEXTITEM, High(WPARAM), LVNI_SELECTED));
        if (SavedIndex >= 0) and (SavedIndex < OldCount) then
          SavedSelection := AList.Items[SavedIndex].Caption;
        SavedIndex := Integer(SendMessage(ListHandle, LVM_GETNEXTITEM, High(WPARAM), LVNI_FOCUSED));
        if (SavedIndex >= 0) and (SavedIndex < OldCount) then
          SavedFocus := AList.Items[SavedIndex].Caption;
        Detached := True;
        Inc(FRefreshDepth);
        FParentBusy := True;
        try
          AList.Items.Count := 0;
        finally
          FParentBusy := False;
          Dec(FRefreshDepth);
        end;
      end;
      if SameText(CurrentPath, Drive) or (WasZip and DirectoryExists(ParentPath)) then
        Folder.ChDir(ParentPath)
      else
        Folder.LevelUp;
    end
    else
    begin
      // Virtuelle Shell-Ordner besitzen keinen physischen Elternpfad.
      Folder.LevelUp;
    end;

    if Detached and Assigned(Folder.ActiveFolder) and not AtOriginalFolder then
    begin
      if (AList.Items.Count = 0) or not MatchingNavigationCacheCount(AList) then
      begin
        AList.RefreshData;

      end;
      Detached := False;
    end;
    if not Assigned(Folder.ActiveFolder) then Exit;
    if SameText(ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName),
      CurrentPath) then Exit;
    // Auswahl auch nach einer weiteren Shell-Aktualisierung wiederherstellen.
    FReturnChild[Side] := Child;
    FReturnDisplay[Side] := DisplayChild;
    FCenterSearchResult[Side] := False;
    AList.SetFocus;
    // Lokale Unterordner erst nach der abschliessenden Gruppierung markieren.
    // Laufwerkswurzeln und virtuelle Ordner behalten den bisherigen Sonderpfad.
    if (Length(Drive) = 2) and (Drive[2] = ':') and
       not SameText(CurrentPath, Drive) and (Child <> '') and
       not WasZip and not ZipFolder(AList) then Exit;
    for I := 0 to AList.Items.Count - 1 do
    begin
      Item := AList.Items[I];
      if (Item.Caption <> '..') and
        (SameText(Item.Caption, Child) or SameText(Item.Caption, DisplayChild) or
         ((Length(Drive) = 2) and SameText(CurrentPath, Drive) and
          SameText(Copy(Item.Caption, Length(Item.Caption) - 3, 4),
            '(' + Drive + ')'))) then
      begin
        AList.ClearSelection;
        AList.Selected := Item;
        Item.Selected := True;
        Item.Focused := True;
        Item.MakeVisible(False);
        Exit;
      end;
    end;
    if (AList.Selected = nil) and (AList.Items.Count > 0) then
      AList.Items[0].Focused := True;
  finally
    try
      // Wird der Wechsel verweigert, die Ursprungsliste samt Cursor
      // aus dem tatsaechlich aktiven Ordner neu herstellen.
      if Detached and AtOriginalFolder then
      begin
        RestoreOriginalView;

      end
      else if Detached and Assigned(Folder.ActiveFolder) and
              ((AList.Items.Count = 0) or not MatchingNavigationCacheCount(AList)) then
        AList.RefreshData;
      for I := 1 to 4 do
      begin
        if AList.Column[I].Width <> FParentColumnWidths[I] then
          AList.Column[I].Width := FParentColumnWidths[I];
        if SendMessage(ListHandle, LVM_GETCOLUMNWIDTH, I, 0) <> FParentColumnWidths[I] then
          SendMessage(ListHandle, LVM_SETCOLUMNWIDTH, I, FParentColumnWidths[I]);
      end;
    finally
      // Lokale Elternnavigation ist synchron beendet. Die Auswahl nach
      // der Gruppierung im naechsten Layoutlauf setzen, ohne pauschale
      // 75-ms-Wartezeit. Spaete LMD-Spaltenmeldungen behalten ihren Schutz.
      FParentNavigationList := nil;
      FFolderRedrawLocked[Side] := True;
      if FormLoaded and (FolderColumnQuietDelay(Side) = 30) and
         not OneDriveColumnTransition(Side) then
      begin
        FFastNavigationPaint[Side] := not AtOriginalFolder;
        FColumnQuietUntil[Side] := 0;
        if not PostMessage(Handle, WM_APP + 173, Side, 0) then
          Perform(WM_APP + 173, Side, 0);
      end
      else
      begin
        if not Assigned(FColumnQuietTimer) then
        begin
          FColumnQuietTimer := TTimer.Create(Self);
          FColumnQuietTimer.Enabled := False;
          FColumnQuietTimer.Interval := 15;
          FColumnQuietTimer.OnTimer := ColumnQuietTimerTick;
        end;
        FFastNavigationPaint[Side] := False;
        FColumnQuietUntil[Side] := GetTickCount64 + 75;
        FColumnQuietTimer.Enabled := True;
      end;

    end;
  end;
end;

// Neustartzustand wird nur als Kommandozeilenargument übergeben.
function ProcessElevated: Boolean;
var T: THandle; E, N: DWORD;
begin
  Result := False;
  if OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, T) then
  try
    E := 0;
    if GetTokenInformation(T, TTokenInformationClass(20), @E, SizeOf(E), N) then
      Result := E <> 0;
  finally CloseHandle(T); end;
end;

// Längenpräfixe erhalten auch leere Felder, Unicode und mehrzeilige ZIP-Namen.
// Base64 vermeidet Anführungszeichen in der Kommandozeile und ist kompakter
// als die bisherige doppelte Hex-Kodierung der Dateiauswahl.
function RestartEncode(Fields: TStrings): string;
var B: TStringBuilder; I: Integer;
begin
  B := TStringBuilder.Create;
  try
    for I := 0 to Fields.Count - 1 do
      B.Append(Length(Fields[I])).Append(':').Append(Fields[I]);
    Result := TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes(B.ToString));
    Result := StringReplace(Result, #13, '', [rfReplaceAll]);
    Result := StringReplace(Result, #10, '', [rfReplaceAll]);
  finally B.Free; end;
end;

procedure RestartDecode(const Encoded: string; Fields: TStrings);
var Raw: string; P, Q, N: Integer;
begin
  Raw := TEncoding.UTF8.GetString(TNetEncoding.Base64.DecodeStringToBytes(Encoded));
  P := 1;
  while P <= Length(Raw) do
  begin
    Q := PosEx(':', Raw, P);
    if (Q <= P) or not TryStrToInt(Copy(Raw, P, Q - P), N) or
       (N < 0) or (N > Length(Raw) - Q) then
      raise Exception.Create('Ungültiger Neustartzustand');
    Fields.Add(Copy(Raw, Q + 1, N));
    P := Q + 1 + N;
  end;
end;

function RestartArguments(Side: Integer; const Target: string): string;
var S, State: TStringList; W: TWindowPlacement; F: TFreePDF64_Form;
    Pane, I, J: Integer;
begin
  F := FreePDF64_Form;
  if F.FFolderTabBusy then
    raise Exception.Create('Die Registerkarten werden gerade gewechselt.');
  S := TStringList.Create;
  try
    S.Add('2'); // Formatversion der Sitzungsdaten
    S.Add(IntToStr(F.FActiveListSide));
    ZeroMemory(@W, SizeOf(W)); W.length := SizeOf(W);
    if not GetWindowPlacement(F.Handle, @W) then RaiseLastOSError;
    S.Add(IntToStr(W.rcNormalPosition.Left)); S.Add(IntToStr(W.rcNormalPosition.Top));
    S.Add(IntToStr(W.rcNormalPosition.Right)); S.Add(IntToStr(W.rcNormalPosition.Bottom));
    S.Add(IntToStr(W.showCmd));
    S.Add(IntToStr(Side)); S.Add(Target);
    for Pane := 1 to 2 do
    begin
      F.SyncFolderTab(Pane);
      F.CaptureFolderTabState(Pane, F.FFolderTabIndex[Pane]);
      S.Add(IntToStr(F.FFolderTabPaths[Pane].Count));
      S.Add(IntToStr(F.FFolderTabIndex[Pane]));
      for I := 0 to F.FFolderTabPaths[Pane].Count - 1 do
      begin
        S.Add(F.FFolderTabPaths[Pane][I]);
        S.Add(F.FFolderTabNames[Pane][I]);
        S.Add(IntToStr(Ord(F.FolderTabLocked(Pane, I))));
        State := TStringList(F.FFolderTabPaths[Pane].Objects[I]);
        if Assigned(State) then
        begin
          S.Add(IntToStr(State.Count));
          for J := 0 to State.Count - 1 do S.Add(State[J]);
        end
        else
          S.Add('0');
      end;
    end;
    Result := '--main --restart-state ' + IntToStr(GetCurrentProcessId) + ' ' + RestartEncode(S);
    // Windows begrenzt die Länge einer Prozesskommandozeile. Niemals einen
    // unvollständigen Zustand übergeben oder die bisherige Instanz beenden.
    if Length(Result) > 28000 then
      raise Exception.Create('Zu viele Registerkarten oder Markierungen für den Neustart.');
  finally S.Free; end;
end;

procedure RestoreRestartState(F: TFreePDF64_Form);
type
  TRestartTab = record
    Path, Name: string;
    Locked: Boolean;
    State: TArray<string>;
  end;
  TRestartPane = record
    Active: Integer;
    Tabs: TArray<TRestartTab>;
  end;
var S, Warnings: TStringList; W: TWindowPlacement;
    Panes: array[1..2] of TRestartPane;
    P, Side, ActiveSide, ShowCmd: Integer;
    Target: string; Bounds: TRect;

  function ReadField: string;
  begin
    if P >= S.Count then
      raise Exception.Create('Unvollständiger Neustartzustand');
    Result := S[P];
    Inc(P);
  end;

  function ReadInt: Integer;
  begin
    if not TryStrToInt(ReadField, Result) then
      raise Exception.Create('Ungültiger Neustartzustand');
  end;

  procedure ReadPanes;
  var A, B, C, TabCount, StateCount, LockFlag: Integer;
  begin
    for A := 1 to 2 do
    begin
      TabCount := ReadInt;
      Panes[A].Active := ReadInt;
      if (TabCount < 1) or (TabCount > (S.Count - P) div 4) or
         (Panes[A].Active < 0) or (Panes[A].Active >= TabCount) then
        raise Exception.Create('Ungültiger Registerkartenzustand');
      SetLength(Panes[A].Tabs, TabCount);
      for B := 0 to TabCount - 1 do
      begin
        Panes[A].Tabs[B].Path := ReadField;
        Panes[A].Tabs[B].Name := ReadField;
        LockFlag := ReadInt;
        StateCount := ReadInt;
        if not (LockFlag in [0, 1]) or (StateCount < 0) or
           (StateCount > S.Count - P) then
          raise Exception.Create('Ungültiger Registerkartenzustand');
        Panes[A].Tabs[B].Locked := LockFlag = 1;
        SetLength(Panes[A].Tabs[B].State, StateCount);
        for C := 0 to StateCount - 1 do
          Panes[A].Tabs[B].State[C] := ReadField;
      end;
    end;
    if P <> S.Count then
      raise Exception.Create('Ungültiger Neustartzustand');
  end;

  procedure RestorePane(A: Integer);
  var Folder: TLMDShellFolder; Tabs: TTabControl;
      Paths, Names, State: TStringList;
      B, Active, Index, OriginalActive, RestoredActive: Integer;
      SavedPath, StartPath, CurrentPath, Candidate, ParentPath: string;
      TargetOpened, SavedOpened: Boolean;
      M: TMessage;

    function OpenPath(const Value: string): Boolean;
    var Path: string; H: THandle; IsZip: Boolean;
    begin
      Result := False;
      if (Value = '') or IsZipTempPath(Value) then Exit;
      Path := Value;
      IsZip := IsSupportedArchive(ExcludeTrailingPathDelimiter(Path)) and
        FileExists(ExcludeTrailingPathDelimiter(Path));
      if IsZip then
        Path := ExcludeTrailingPathDelimiter(Path)
      else if not StartsWithColons(Path) then
      begin
        if not SameText(ExcludeTrailingPathDelimiter(Path), ExtractFileDrive(Path)) then
          Path := ExcludeTrailingPathDelimiter(Path);
        H := CreateFile(PChar(Path), FILE_LIST_DIRECTORY, FILE_SHARE_READ or
          FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
          FILE_FLAG_BACKUP_SEMANTICS, 0);
        if H = INVALID_HANDLE_VALUE then Exit;
        CloseHandle(H);
      end;
      try
        F.ZipClosePane(A, False);
        if not Assigned(Folder.ActiveFolder) or not SameText(
          ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName),
          ExcludeTrailingPathDelimiter(Path)) then
          Folder.ChDir(Path);
        if not Assigned(Folder.ActiveFolder) or not SameText(
          ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName),
          ExcludeTrailingPathDelimiter(Path)) then Exit;
        if IsZip then
        begin
          M := Default(TMessage);
          M.WParam := A;
          F.WMZipPilot(M);
          if not Assigned(F.FZipViews[A]) then Exit;
        end;
        Result := True;
      except
        // Bei nicht erreichbaren Verzeichnissen bleibt der gespeicherte Tab
        // erhalten. Die andere Seite wird trotzdem wiederhergestellt.
      end;
    end;

    procedure AddTab(const TabPath, TabName: string; Locked: Boolean;
      const TabState: TArray<string>);
    var Title, Value: string; SavedState: TStringList;
    begin
      Index := Paths.Add(TabPath);
      Names.Add(TabName);
      if Locked then Names.Objects[Index] := TObject(NativeInt(1));
      if Length(TabState) > 0 then
      begin
        SavedState := TStringList.Create;
        Paths.Objects[Index] := SavedState;
        for Value in TabState do SavedState.Add(Value);
      end;
      Title := TabName;
      if Title = '' then Title := F.FolderTabDefaultCaption(TabPath);
      if Title = '' then Title := 'Verzeichnis';
      if Locked then Title := '* ' + Title;
      Tabs.Tabs.Add(F.FitFolderTabCaption(A, Title));
    end;

  begin
    if A = 1 then Folder := F.LMDShellFolder1 else Folder := F.LMDShellFolder2;
    Paths := F.FFolderTabPaths[A];
    Names := F.FFolderTabNames[A];
    Tabs := F.FFolderTabs[A];
    StartPath := Paths[0];
    OriginalActive := Panes[A].Active;
    Active := OriginalActive;
    SavedPath := Panes[A].Tabs[Active].Path;
    if IsZipTempPath(SavedPath) then
    begin
      SavedPath := StartPath;
      for B := 0 to High(Panes[A].Tabs) do
        if not IsZipTempPath(Panes[A].Tabs[B].Path) and
           DirectoryExists(Panes[A].Tabs[B].Path) then
        begin
          SavedPath := Panes[A].Tabs[B].Path;
          Active := B;
          Break;
        end;
    end;

    TargetOpened := False;
    SavedOpened := False;
    if Side = A then
    begin
      TargetOpened := OpenPath(Target);
      if not TargetOpened then Warnings.Add('Ordner konnte nicht geöffnet werden: ' + Target);
    end;
    if not TargetOpened then SavedOpened := OpenPath(SavedPath);
    if not TargetOpened and not SavedOpened then
    begin
      Warnings.Add('Registerkarte derzeit nicht erreichbar: ' + SavedPath);
      // Z.B. beim Wechsel zurueck in den normalen Modus: den gesperrten
      // Ordner als inaktiven Tab behalten und ein erreichbares Ziel anzeigen.
      if not OpenPath(StartPath) then
      begin
        Candidate := SavedPath;
        repeat
          ParentPath := ExtractFileDir(ExcludeTrailingPathDelimiter(Candidate));
          if (ParentPath = '') or SameText(ParentPath, Candidate) then Break;
          Candidate := ParentPath;
          if SameText(Candidate, ExtractFileDrive(Candidate)) then
          begin
            OpenPath(IncludeTrailingPathDelimiter(Candidate));
            Break;
          end;
        until OpenPath(Candidate);
      end;
    end;

    if TargetOpened then Active := OriginalActive;
    Paths.Clear;
    Names.Clear;
    Tabs.Tabs.Clear;
    RestoredActive := -1;
    for B := 0 to High(Panes[A].Tabs) do
    begin
      if IsZipTempPath(Panes[A].Tabs[B].Path) then Continue;
      if TargetOpened and (B = Active) and not Panes[A].Tabs[B].Locked then
        AddTab(Target, Panes[A].Tabs[B].Name, False, nil)
      else
        AddTab(Panes[A].Tabs[B].Path, Panes[A].Tabs[B].Name,
          Panes[A].Tabs[B].Locked, Panes[A].Tabs[B].State);
      if B = Active then RestoredActive := Index;
    end;

    if TargetOpened then
    begin
      // Eine gesperrte Registerkarte darf ihr Verzeichnis nicht verlieren.
      if (RestoredActive < 0) or Panes[A].Tabs[Active].Locked then
      begin
        AddTab(Target, '', False, nil);
        RestoredActive := Index;
      end;
    end;
    Active := RestoredActive;
    if not TargetOpened and ((not SavedOpened) or (Active < 0)) then
    begin
      CurrentPath := StartPath;
      if Assigned(Folder.ActiveFolder) then CurrentPath := Folder.ActiveFolder.PathName;
      Active := -1;
      for B := 0 to Paths.Count - 1 do
        if SameText(ExcludeTrailingPathDelimiter(Paths[B]),
          ExcludeTrailingPathDelimiter(CurrentPath)) then
        begin
          Active := B;
          Break;
        end;
      if Active < 0 then
      begin
        AddTab(CurrentPath, '', False, nil);
        Active := Index;
      end;
    end;
    F.FFolderTabIndex[A] := Active;
    Tabs.TabIndex := Active;
    F.UpdateFolderTabImages(A);
    State := TStringList(Paths.Objects[Active]);
    if (State <> nil) and (State.Count > 0) then
      F.RestoreFolderTabState(A, Active);
  end;

begin
  S := TStringList.Create;
  try
    Warnings := TStringList.Create;
    try
      try
        RestartDecode(ParamStr(4), S);
        P := 0;
        if ReadField <> '2' then raise Exception.Create('Unbekannter Neustartzustand');
        ActiveSide := ReadInt;
        Bounds.Left := ReadInt; Bounds.Top := ReadInt;
        Bounds.Right := ReadInt; Bounds.Bottom := ReadInt;
        ShowCmd := ReadInt;
        Side := ReadInt;
        Target := ReadField;
        if not (ActiveSide in [1, 2]) or not (Side in [0, 1, 2]) then
          raise Exception.Create('Ungültiger Neustartzustand');
        ReadPanes; // Vollständig prüfen, bevor die vorhandenen Tabs geändert werden.
      except
        // Bei ungültigen Sitzungsdaten wenigstens die gespeicherten Tabs laden.
        F.LoadFolderTabs;
        raise;
      end;

      F.FFolderTabBusy := True;
      try
        RestorePane(1);
        RestorePane(2);
      finally
        F.FFolderTabBusy := False;
      end;
      F.FStartupActiveListSide := ActiveSide;
      if Side in [1, 2] then F.FStartupActiveListSide := Side;
      ZeroMemory(@W, SizeOf(W)); W.length := SizeOf(W);
      if GetWindowPlacement(F.Handle, @W) then
      begin
        W.rcNormalPosition := Bounds;
        W.showCmd := SW_SHOWNORMAL;
        if ShowCmd = SW_SHOWMAXIMIZED then W.showCmd := SW_SHOWMAXIMIZED;
        SetWindowPlacement(F.Handle, @W);
      end;
      if Warnings.Count > 0 then
        MessageDlgCenter(Trim(Warnings.Text), mtWarning, [mbOK]);
    finally Warnings.Free; end;
  finally S.Free; end;
end;

procedure TFreePDF64_Form.RestartNormalClick(Sender: TObject);
var Shell, Windows, Loc, Root, DesktopHandle: OleVariant; Args: string;
begin
  if not ProcessElevated or TransferUIActive then Exit;
  if MessageDlgCenter('FreePDF64 ohne Administratorrechte neu starten?', mtConfirmation,
    [mbYes, mbNo]) <> mrYes then Exit;
  try
    Args := RestartArguments(0, '');
    // ShellExecute über das Desktop-Shellfenster des Explorers ausführen.
    Shell := CreateOleObject('Shell.Application');
    Windows := Shell.Windows;
    Loc := 0; Root := 0; DesktopHandle := 0;
    Shell := Windows.FindWindowSW(Loc, Root, 8, DesktopHandle, 1);
    Shell.Document.Application.ShellExecute(Application.ExeName, Args,
      ExtractFilePath(Application.ExeName), 'open', SW_SHOWNORMAL);
  except
    on E: Exception do begin MessageDlgCenter('Neustart fehlgeschlagen: ' + E.Message, mtError, [mbOK]); Exit; end;
  end;
  FExplicitExit := True;
  PostMessage(Handle, WM_CLOSE, 0, 0);
end;

// Vor der LMD-Navigation das Recht zum Auflisten des Ordners prüfen.
function BlockDeniedFolderOpen(AList: TLMDShellList; var Msg: TMessage): Boolean;
var
  Item: TListItem;
  P: TPoint;
  Path: string;
  Attr, ErrorCode: DWORD;
  H: THandle;
  Args, Side: string;
  Info: TShellExecuteInfo;
begin
  Result := False;
  if not ((Msg.Msg = WM_LBUTTONDBLCLK) or
    ((Msg.Msg = WM_KEYDOWN) and (Msg.WParam = VK_RETURN))) then Exit;
  if AList.IsEditing or ZipFolder(AList) then Exit;
  case Msg.Msg of
    WM_LBUTTONDBLCLK:
      begin
        P.X := SmallInt(LoWord(Msg.LParam));
        P.Y := SmallInt(HiWord(Msg.LParam));
        Item := AList.GetItemAt(P.X, P.Y);
      end;
    WM_KEYDOWN:
      begin
        if Msg.WParam <> VK_RETURN then Exit;
        Item := AList.ItemFocused;
      end;
  else
    Exit;
  end;
  if not Assigned(Item) or not Assigned(AList.Selected) or
     not Assigned(AList.SelectedItem) then Exit;
  if (Item.Index <> AList.Selected.Index) or (Item.Caption = '..') then Exit;
  Path := AList.SelectedItem.PathName;
  if ExtractFileDrive(Path) = '' then Exit;
  Attr := GetFileAttributes(PChar(Path));
  if (Attr = INVALID_FILE_ATTRIBUTES) or
     ((Attr and FILE_ATTRIBUTE_DIRECTORY) = 0) then Exit;
  H := CreateFile(PChar(Path), FILE_LIST_DIRECTORY,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  if H <> INVALID_HANDLE_VALUE then
  begin
    CloseHandle(H);
    Exit;
  end;
  ErrorCode := GetLastError;
  if (ErrorCode <> ERROR_ACCESS_DENIED) and
     (ErrorCode <> ERROR_PRIVILEGE_NOT_HELD) then Exit;
  Result := True;
  Msg.Result := 0;
  if ProcessElevated then
  begin
    MessageDlgCenter('Zugriff verweigert: ' + Path, mtWarning, [mbOK]);
    Exit;
  end;
  if TransferUIActive then Exit;
  if not ConfirmAdminFolderAccess(Path, FreePDF64_Form.Handle) then Exit;
  if AList = FreePDF64_Form.LMDShellList2 then Side := '2' else Side := '1';
  try
    Args := RestartArguments(StrToInt(Side), Path);
  except
    on E: Exception do begin MessageDlgCenter(E.Message, mtError, [mbOK]); Exit; end;
  end;
  ZeroMemory(@Info, SizeOf(Info));
  Info.cbSize := SizeOf(Info);
  Info.Wnd := FreePDF64_Form.Handle;
  Info.fMask := SEE_MASK_FLAG_NO_UI;
  Info.lpVerb := 'runas';
  Info.lpFile := PChar(Application.ExeName);
  Info.lpParameters := PChar(Args);
  Info.nShow := SW_SHOWNORMAL;
  if not ShellExecuteEx(@Info) then
  begin
    ErrorCode := GetLastError;
    if ErrorCode <> ERROR_CANCELLED then
      MessageDlgCenter('Administrativer Neustart fehlgeschlagen: ' + SysErrorMessage(ErrorCode),
        mtError, [mbOK]);
    Exit;
  end;
  FreePDF64_Form.FExplicitExit := True;
  PostMessage(FreePDF64_Form.Handle, WM_CLOSE, 0, 0);
end;

function TFreePDF64_Form.ParentInput(AList: TLMDShellList; var Msg: TMessage): Boolean;
var
  P: TPoint;
  Item: TListItem;
begin
  Result := False;
  case Msg.Msg of
    WM_LBUTTONDOWN, WM_LBUTTONDBLCLK, WM_RBUTTONDOWN, WM_RBUTTONDBLCLK, WM_KEYDOWN: ;
  else
    Exit;
  end;
  if not FormLoaded or not Visible or FParentInputBusy or FParentBusy or FParentFailed or (FParentDummy = '') then Exit;
  FParentInputBusy := True;
  try
  if (AList.Items.Count = 0) or (AList.Items[0].Caption <> '..') then Exit;
  case Msg.Msg of
    WM_LBUTTONDOWN, WM_LBUTTONDBLCLK, WM_RBUTTONDOWN, WM_RBUTTONDBLCLK:
      begin
        P.X := SmallInt(LoWord(Msg.LParam));
        P.Y := SmallInt(HiWord(Msg.LParam));
        Item := AList.GetItemAt(P.X, P.Y);
        if (Item = nil) or (Item.Index <> 0) then Exit;
        Result := True;
        if Msg.Msg = WM_LBUTTONDBLCLK then ParentNavigate(AList)
        else if Msg.Msg = WM_LBUTTONDOWN then
        begin
          AList.SetFocus;
          Item.Focused := True;
        end;
      end;
    WM_KEYDOWN:
      if Assigned(AList.ItemFocused) and (AList.ItemFocused.Index = 0) then
      begin
        if Msg.WParam = VK_RETURN then
        begin
          Result := True;
          ParentNavigate(AList);
        end
        else if not (Word(Msg.WParam) in [VK_UP, VK_DOWN, VK_HOME, VK_END, VK_PRIOR, VK_NEXT, VK_TAB, VK_ESCAPE, VK_BACK]) then
          Result := True;
      end;
  end;
  if Result then Msg.Result := 0;
  finally
    FParentInputBusy := False;
  end;
end;

procedure TFreePDF64_Form.CaptureFolderOrder(AList: TLMDShellList;
  AFolder: TLMDShellFolder; var Msg: TMessage;
  var AOrder: TArray<string>; var APath: string);
var
  I, Col: Integer;
begin
  if FParentBusy or not FormLoaded or (Msg.LParam = 0) then Exit;
  // Nur beim Spaltenklick den Shell-Pfad abfragen, nicht bei Auswahl oder Paint.
  if not ((Msg.Msg = WM_NOTIFY) or (Msg.Msg = CN_NOTIFY)) then Exit;
  if PNMHdr(Msg.LParam)^.code <> LVN_COLUMNCLICK then Exit;
  if ZipFolder(AList) then Exit;
  Col := PNMListView(Msg.LParam)^.iSubItem;
  AOrder := nil;
  APath := '';
  // Size and type must not change the currently visible folder order.
  if not (Col in [1, 2]) or not Assigned(AFolder.ActiveFolder) then Exit;
  FParentBusy := True;
  try
    APath := ExcludeTrailingPathDelimiter(AFolder.ActiveFolder.PathName);
    SetLength(AOrder, AList.Items.Count);
    for I := 0 to High(AOrder) do
      AOrder[I] := AList.Items[I].Caption;
  finally
    FParentBusy := False;
  end;
end;

function FreePDFLogicalCompare(S1, S2: PWideChar): Integer; stdcall; external 'shlwapi.dll' name 'StrCmpLogicalW';

procedure TFreePDF64_Form.ClearVerifiedNavOrder(Side: Integer);
begin
  FVerifiedNavOrder[Side] := nil;
  FVerifiedNavNames[Side] := nil;
  FVerifiedNavCache[Side] := nil;
  FVerifiedNavPath[Side] := '';
end;

procedure TFreePDF64_Form.ParentBeforeCount(AList: TLMDShellList;
  AFolder: TLMDShellFolder; var Msg: TMessage; ARegroupOnly: Boolean;
  AOrderChanged: PBoolean; AAllowVerifiedSkip: Boolean);
var
  Ctx: TRttiContext;
  F, NameField, ExtField, ListField: TRttiField;
  M, InsertMethod, GetMethod: TRttiMethod;
  Cache, ListObject: TObject;
  RawList: TList;
  Ordered: array of Pointer;
  Groups: array of Byte;
  Item, ParentItem: TLMDCustomShellItem;
  PhysicalFolder: TLMDShellFolder;
  Count, I, J, Group, Side: Integer;
  CachedAttr: DWORD;
  HasParent, CanAddParent: Boolean;
  Path, ParentPath, ItemPath, AlternatePath: string;
  Inserted, ReverseView, OrderChanged: Boolean;
  FirstItem, LastItem: TLMDCustomShellItem;
  FirstCaption, LastCaption, CurrentCaption: string;
  ForwardMatch, ReverseMatch: Boolean;
  SavedOrder: TArray<string>;
  SavedPath: string;
  Ranks: TDictionary<string, Integer>;
  FolderSlots: array of Pointer;
  Used: array of Boolean;
  K, Rank, Step, StartIndex, EndIndex: Integer;
  FileFirst, FileLast, ActiveSortColumn: Integer;
  NameDescending, HasShellFile, KeysReady: Boolean;
  NumericKeys: TDictionary<Pointer, Int64>;
  TypeKeys: TDictionary<Pointer, string>;
  TypeCache: TDictionary<string, string>;
  Data: WIN32_FILE_ATTRIBUTE_DATA;
  Info: TSHFileInfo;
  KeyPath, Ext, TypeText: string;
  KeyValue, VA, VB: Int64;
  function Matches(const Caption: string; ShellItem: TLMDCustomShellItem): Boolean;
  begin
    Result := Assigned(ShellItem) and
      (SameText(Caption, ShellItem.DisplayName) or SameText(Caption, ShellItem.ExtDisplayName));
  end;
  procedure RememberGroupedOrder;
  var N, Idx: Integer;
  begin
    // Nur für die unmittelbar folgende lokale Navigationsfreigabe.
    // Andere Sortierungen, ZIP, OneDrive und Shell-Sonderordner nutzen
    // weiterhin die vollständige Abschlussprüfung.
    if ARegroupOnly or not FormLoaded or (ActiveSortColumn <> 0) or
       (FolderColumnQuietDelay(Side) <> 30) or OneDriveColumnTransition(Side) or
       (SameText(Path, FSelectionFolder[Side]) and
        not FFolderRedrawLocked[Side] and (FParentNavigationList <> AList)) then Exit;
    N := RawList.Count;
    if (N = 0) or (N > 50000) then Exit;
    SetLength(FVerifiedNavOrder[Side], N);
    SetLength(FVerifiedNavNames[Side], N);
    for Idx := 0 to N - 1 do
    begin
      if not (TObject(RawList[Idx]) is TLMDCustomShellItem) then
      begin
        ClearVerifiedNavOrder(Side);
        Exit;
      end;
      FVerifiedNavOrder[Side][Idx] := RawList[Idx];
      FVerifiedNavNames[Side][Idx] :=
        TLMDCustomShellItem(RawList[Idx]).DisplayName;
    end;
    FVerifiedNavPath[Side] := Path;
    FVerifiedNavCache[Side] := Pointer(Cache);
    FVerifiedNavDescending[Side] := AList.SortDirection = sdDescending;
  end;

  function VerifiedOrderUnchanged: Boolean;
  var Idx: Integer;
  begin
    Result := False;
    if not ARegroupOnly or not AAllowVerifiedSkip or ReverseView or
       (ActiveSortColumn <> 0) or (Count = 0) or
       (FVerifiedNavCache[Side] <> Pointer(Cache)) or
       not SameText(FVerifiedNavPath[Side], Path) or
       (FVerifiedNavDescending[Side] <> (AList.SortDirection = sdDescending)) or
       (Length(FVerifiedNavOrder[Side]) <> Count) or
       (Length(FVerifiedNavNames[Side]) <> Count) or
       ((Length(SavedOrder) > 0) and SameText(Path, SavedPath)) then Exit;
    if AList.Items.Count <> Count then Exit;
    // Erst die Identität prüfen, danach die aktuellen Namen und die
    // sichtbare Indexrichtung. Keine alten Shell-Objekte dereferenzieren.
    for Idx := 0 to Count - 1 do
    begin
      if RawList[Idx] <> FVerifiedNavOrder[Side][Idx] then Exit;
      if not (TObject(RawList[Idx]) is TLMDCustomShellItem) then Exit;
      if TLMDCustomShellItem(RawList[Idx]).DisplayName <>
         FVerifiedNavNames[Side][Idx] then Exit;
    end;
    Result := Matches(AList.Items[0].Caption, TLMDCustomShellItem(RawList[0])) and
      Matches(AList.Items[Count - 1].Caption,
        TLMDCustomShellItem(RawList[Count - 1]));
  end;

  function CompareItems(A, B: Pointer): Integer;
  begin
    Result := 0;
    if ActiveSortColumn in [1, 3] then
    begin
      VA := NumericKeys[A]; VB := NumericKeys[B];
      if VA < VB then Result := -1
      else if VA > VB then Result := 1;
    end
    else if ActiveSortColumn = 2 then
      Result := FreePDFLogicalCompare(PWideChar(TypeKeys[A]), PWideChar(TypeKeys[B]));
    if Result = 0 then
      Result := FreePDFLogicalCompare(PWideChar(TLMDCustomShellItem(A).DisplayName),
        PWideChar(TLMDCustomShellItem(B).DisplayName));
    if NameDescending xor ReverseView then Result := -Result;
  end;
  procedure SortFileBlock(L, R: Integer);
  var X, Y: Integer; Pivot, Temp: Pointer;
  begin
    X := L; Y := R; Pivot := Ordered[L + (R - L) div 2];
    repeat
      while CompareItems(Ordered[X], Pivot) < 0 do Inc(X);
      while CompareItems(Ordered[Y], Pivot) > 0 do Dec(Y);
      if X <= Y then
      begin
        Temp := Ordered[X]; Ordered[X] := Ordered[Y]; Ordered[Y] := Temp;
        Inc(X); Dec(Y);
      end;
    until X > Y;
    if L < Y then SortFileBlock(L, Y);
    if X < R then SortFileBlock(X, R);
  end;
begin
  if AOrderChanged <> nil then AOrderChanged^ := False;
  if AList = LMDShellList1 then Side := 1 else Side := 2;
  if not ARegroupOnly then ClearVerifiedNavOrder(Side);
  // The count notification also occurs during parent navigation and startup.
  // No delayed insertion after the native list has already been painted.
  if FParentBusy or FParentFailed or (FParentDummy = '') or
     (csDestroying in ComponentState) then Exit;
  if not Assigned(AFolder.ActiveFolder) then Exit;
  Path := ExcludeTrailingPathDelimiter(AFolder.ActiveFolder.PathName);
  ParentPath := ExtractFileDir(Path);
  CanAddParent := not ARegroupOnly and (Length(Path) > 3) and DirectoryExists(Path) and
    (ParentPath <> '') and not SameText(Path, ParentPath) and DirectoryExists(ParentPath);
  // ZIP-Listen: keine eigene Cache-Sortierung oder Gruppierung.
  // Die native Sortierung der TLMDShellList bleibt vollständig zuständig.
  // Ein künstlicher '..'-Eintrag wird weiterhin nicht eingefügt.
  if ZipFolder(AList) then Exit;
  Count := Integer(Msg.WParam);
  if Count < 0 then Exit;
  FParentBusy := True;
  Ctx := TRttiContext.Create;
  try
    try
      F := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
      if F = nil then Exit;
      Cache := F.GetValue(AList).AsObject;
      if Cache = nil then Exit;
      if ARegroupOnly then
        Count := Ctx.GetType(Cache.ClassType).GetProperty('Count').GetValue(Cache).AsInteger
      else if Ctx.GetType(Cache.ClassType).GetProperty('Count').GetValue(Cache).AsInteger <> Count then Exit;
      InsertMethod := nil;
      GetMethod := nil;
      for M in Ctx.GetType(Cache.ClassType).GetMethods do
      begin
        if (M.Name = 'Insert') and (Length(M.GetParameters) = 2) then InsertMethod := M;
        if (M.Name = 'GetItem') and (Length(M.GetParameters) = 1) then GetMethod := M;
      end;
      if (InsertMethod = nil) or (GetMethod = nil) then Exit;
      // Preserve LMD's column order within each group. Reorder pointers only;
      // no shell item is deleted, recreated or transferred to another owner.
      HasParent := False;
      HasShellFile := False;
      ListField := Ctx.GetType(Cache.ClassType).GetField('FList');
      if ListField = nil then Exit;
      ListObject := ListField.GetValue(Cache).AsObject;
      if not (ListObject is TList) then Exit;
      RawList := TList(ListObject);
      if RawList.Count <> Count then Exit;
      ReverseView := False;
      if ARegroupOnly and (Count > 1) then
      begin
        if AList.Items.Count <> Count then Exit;
        FirstItem := TLMDCustomShellItem(RawList[0]);
        LastItem := TLMDCustomShellItem(RawList[Count - 1]);
        FirstCaption := AList.Items[0].Caption;
        LastCaption := AList.Items[Count - 1].Caption;
        // LMD may reverse the virtual index mapping instead of the cache.
        ReverseView := Matches(FirstCaption, LastItem) and
          Matches(LastCaption, FirstItem) and
          not (Matches(FirstCaption, FirstItem) and Matches(LastCaption, LastItem));

      end;
      // Cache-Zuordnung an den Grenzen pruefen, dann die bereits
      // ermittelte interne Liste ohne RTTI-Aufruf pro Eintrag lesen.
      if Count > 0 then
      begin
        if RawList[0] <> Pointer(GetMethod.Invoke(Cache, [TValue.From<Integer>(0)]).AsObject) then Exit;
        if RawList[Count - 1] <> Pointer(GetMethod.Invoke(Cache, [TValue.From<Integer>(Count - 1)]).AsObject) then Exit;
      end;
      if Side = 1 then
      begin
        ActiveSortColumn := FSortColumn;
        SavedOrder := FFolderOrder1;
        SavedPath := FFolderOrderPath1;
      end
      else
      begin
        ActiveSortColumn := FSortColumn2;
        SavedOrder := FFolderOrder2;
        SavedPath := FFolderOrderPath2;
      end;
      // Exakt unveränderter Cache: die teuren Pfad-/Attributabfragen
      // sowie die zweite Sortierung sind nicht erforderlich.
      if VerifiedOrderUnchanged then Exit;
      SetLength(Ordered, Count);
      SetLength(Groups, Count);
      for I := 0 to Count - 1 do
      begin
        if RawList[I] = nil then Exit;
        if not (TObject(RawList[I]) is TLMDCustomShellItem) then Exit;
        Item := TLMDCustomShellItem(RawList[I]);
        if Item.DisplayName = '..' then
        begin
          Groups[I] := 0;
          HasParent := True;
        end
        else if Item.IsFolder then
        begin
          ItemPath := Item.PathName;
          AlternatePath := IncludeTrailingPathDelimiter(Path) + Item.ExtDisplayName;
          if (ItemPath = AlternatePath) and
             TryNavigationAttributes(Side, ItemPath, False, CachedAttr) then
          begin
            if (CachedAttr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then Groups[I] := 1
            else Groups[I] := 2;
          end
          else if not FileExists(ItemPath) and
             ((ItemPath = AlternatePath) or not FileExists(AlternatePath)) then
            Groups[I] := 1
          else Groups[I] := 2;
        end
        else Groups[I] := 2;
        if (Groups[I] = 2) and Item.IsFolder then HasShellFile := True;
      end;
      J := 0;
      for Group := 0 to 2 do
        for I := 0 to Count - 1 do
          if ((not ReverseView) and (Groups[I] = Group)) or
             (ReverseView and (Groups[I] = 2 - Group)) then
          begin
            Ordered[J] := RawList[I];
            Inc(J);
          end;
      // Preserve the folder sequence captured before the column click.
      // Work in visible order, then translate back to LMD's cache order.
      if ARegroupOnly and (Length(SavedOrder) > 0) and SameText(Path, SavedPath) then
      begin
        Ranks := TDictionary<string, Integer>.Create;
        try
          SetLength(FolderSlots, Length(SavedOrder));
          SetLength(Used, Count);
          for I := 0 to High(SavedOrder) do
            Ranks.AddOrSetValue(LowerCase(SavedOrder[I]), I);
          for I := 0 to Count - 1 do
            if Groups[I] = 1 then
            begin
              Item := TLMDCustomShellItem(RawList[I]);
              if Ranks.TryGetValue(LowerCase(Item.DisplayName), Rank) or
                 Ranks.TryGetValue(LowerCase(Item.ExtDisplayName), Rank) then
                if FolderSlots[Rank] = nil then
                begin
                  FolderSlots[Rank] := RawList[I];
                  Used[I] := True;
                end;
            end;
          // Locate the folder block in the already grouped cache.
          J := 0;
          if ReverseView then
          begin
            J := Count - 1;
            if HasParent then Dec(J);
            Step := -1;
          end
          else
          begin
            if HasParent then Inc(J);
            Step := 1;
          end;
          for K := 0 to High(FolderSlots) do
            if FolderSlots[K] <> nil then
            begin
              Ordered[J] := FolderSlots[K];
              Inc(J, Step);
            end;
          if ReverseView then
          begin
            StartIndex := Count - 1;
            EndIndex := -1;
          end
          else
          begin
            StartIndex := 0;
            EndIndex := Count;
          end;
          I := StartIndex;
          while I <> EndIndex do
          begin
            if (Groups[I] = 1) and not Used[I] then
            begin
              Ordered[J] := RawList[I];
              Inc(J, Step);
            end;
            Inc(I, Step);
          end;
        finally
          Ranks.Free;
        end;
      end;
      // ZIP-Dateien werden von der Shell als Ordner einsortiert. Nach
      // der Gruppierung den Dateiblock bei aktiver Namenssortierung ordnen.
      if ((ActiveSortColumn = 0) or (HasShellFile and (ActiveSortColumn in [1..3]))) and (Count > 1) then
      begin
          NameDescending := AList.SortDirection = sdDescending;
          FileFirst := 0;
          FileLast := Count - 1;
          if ReverseView then
          begin
            FileLast := -1;
            for I := 0 to Count - 1 do
              if Groups[I] = 2 then Inc(FileLast);
          end
          else
            for I := 0 to Count - 1 do
              if Groups[I] <> 2 then Inc(FileFirst);
          NumericKeys := nil;
          TypeKeys := nil;
          TypeCache := nil;
          try
            KeysReady := True;
            if (ActiveSortColumn <> 0) and (FileFirst < FileLast) then
            begin
              NumericKeys := TDictionary<Pointer, Int64>.Create;
              TypeKeys := TDictionary<Pointer, string>.Create;
              TypeCache := TDictionary<string, string>.Create;
              for I := FileFirst to FileLast do
              begin
                Item := TLMDCustomShellItem(Ordered[I]);
                KeyPath := IncludeTrailingPathDelimiter(Path) + Item.ExtDisplayName;
                if ActiveSortColumn = 2 then
                begin
                  Ext := LowerCase(ExtractFileExt(KeyPath));
                  if not TypeCache.TryGetValue(Ext, TypeText) then
                  begin
                    FillChar(Info, SizeOf(Info), 0);
                    if SHGetFileInfo(PChar(KeyPath), FILE_ATTRIBUTE_NORMAL, Info,
                      SizeOf(Info), SHGFI_TYPENAME or SHGFI_USEFILEATTRIBUTES) = 0 then
                    begin
                      KeysReady := False;
                      Break;
                    end;
                    TypeText := Info.szTypeName;
                    TypeCache.Add(Ext, TypeText);
                  end;
                  TypeKeys.Add(Ordered[I], TypeText);
                end
                else
                begin
                  if not GetFileAttributesEx(PChar(KeyPath), GetFileExInfoStandard, @Data) then
                  begin
                    KeysReady := False;
                    Break;
                  end;
                  if ActiveSortColumn = 1 then
                    KeyValue := (Int64(Data.nFileSizeHigh) shl 32) or Data.nFileSizeLow
                  else
                    KeyValue := (Int64(Data.ftLastWriteTime.dwHighDateTime) shl 32) or
                      Data.ftLastWriteTime.dwLowDateTime;
                  NumericKeys.Add(Ordered[I], KeyValue);
                end;
              end;
            end;
          if KeysReady and (FileFirst < FileLast) then
            for I := FileFirst + 1 to FileLast do
              if CompareItems(Ordered[I - 1], Ordered[I]) >= 0 then
              begin
                // Bei Gleichstand den bisherigen Sortierweg beibehalten.
                SortFileBlock(FileFirst, FileLast);
                Break;
              end;
          finally
            TypeCache.Free;
            TypeKeys.Free;
            NumericKeys.Free;
          end;
      end;
      OrderChanged := False;
      for I := 0 to Count - 1 do
        if RawList[I] <> Ordered[I] then
        begin
          OrderChanged := True;
          Break;
        end;
      // Bereits korrekt gruppierte Listen nicht erneut materialisieren.
      if OrderChanged then
      begin
        if ARegroupOnly and (Count > 1) then
        begin
          ForwardMatch := True;
          ReverseMatch := True;
          for I := 0 to Count - 1 do
          begin
            CurrentCaption := AList.Items[I].Caption;
            if ForwardMatch then
              ForwardMatch := Matches(CurrentCaption,
                TLMDCustomShellItem(RawList[I]));
            if ReverseMatch then
              ReverseMatch := Matches(CurrentCaption,
                TLMDCustomShellItem(RawList[Count - 1 - I]));
            if not ForwardMatch and not ReverseMatch then Exit;
          end;
          if ReverseView <> (ReverseMatch and not ForwardMatch) then Exit;
        end;
        for I := 0 to Count - 1 do
          if RawList[I] <> Ordered[I] then RawList[I] := Ordered[I];
        if AOrderChanged <> nil then AOrderChanged^ := True;
      end;
      if ARegroupOnly or HasParent or not CanAddParent then
      begin
        RememberGroupedOrder;
        Exit;
      end;
      ParentItem := nil;
      if ZipFolder(AList) then
      begin
        // ZIP-Shell-Namespace kann einen physischen Dummy nicht auflösen.
        PhysicalFolder := TLMDShellFolder.Create(nil);
        try
          PhysicalFolder.ChDir(ExtractFileDir(FParentDummy));
          ParentItem := PhysicalFolder.CreateShellItem(FParentDummy);
        finally
          PhysicalFolder.Free;
        end;
      end
      else
        ParentItem := AFolder.CreateShellItem(FParentDummy);
      if ParentItem = nil then Exit;
      Inserted := False;
      try
        NameField := Ctx.GetType(ParentItem.ClassType).GetField('FDisplayName');
        ExtField := Ctx.GetType(ParentItem.ClassType).GetField('FExtDisplayName');
        if (NameField = nil) or (ExtField = nil) then Exit;
        NameField.SetValue(ParentItem, TValue.From<string>('..'));
        ExtField.SetValue(ParentItem, TValue.From<string>('..'));
        InsertMethod.Invoke(Cache, [TValue.From<Integer>(0), TValue.From<TLMDCustomShellItem>(ParentItem)]);
        Inserted := True;
        Msg.WParam := Count + 1;
      finally
        if not Inserted then ParentItem.Free;
      end;
      if Inserted then RememberGroupedOrder;
    except
      on E: Exception do OutputDebugString(PChar('FreePDF64 parent count: ' + E.Message));
    end;
  finally
    Ctx.Free;
    FParentBusy := False;
  end;
end;

// Nach dem nativen Verzeichnisaufbau die sichtbare Gruppierung korrigieren.
procedure TFreePDF64_Form.RegroupNormalAfterNavigation(AList: TLMDShellList;
  AFolder: TLMDShellFolder; AAllowVerifiedSkip: Boolean);
var

  Names: TDictionary<string, Byte>;
  FocusName: string;
  HadFocus, FocusRestored, OrderChanged: Boolean;
  I: Integer;
  Caption, Key: string;
  State: TLVItem;
  CountMsg: TMessage;
begin

  if FParentBusy or not Assigned(AFolder.ActiveFolder) or
     ZipFolder(AList) or not DirectoryExists(AFolder.ActiveFolder.PathName) then Exit;

  Names := TDictionary<string, Byte>.Create;
  try
    HadFocus := False;
    FocusName := '';
    // Nur markierte virtuelle Eintraege materialisieren.
    I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_SELECTED));
    while (I >= 0) and (I < AList.Items.Count) do
    begin
      Names.AddOrSetValue(AList.Items[I].Caption, 0);
      I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, WPARAM(I), LVNI_SELECTED));
    end;
    I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_FOCUSED));
    if (I >= 0) and (I < AList.Items.Count) then
    begin
      FocusName := AList.Items[I].Caption;
      HadFocus := True;
    end;
    CountMsg := Default(TMessage);
    ParentBeforeCount(AList, AFolder, CountMsg, True, @OrderChanged, AAllowVerifiedSkip);
    if not OrderChanged then Exit;
    if AList = LMDShellList1 then ClearOneDriveRows(1) else ClearOneDriveRows(2);
    // Zustandsbits ohne Abruf aller virtuellen ListItems entfernen.
    State := Default(TLVItem);
    State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
    SendMessage(AList.Handle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
    if Names.Count <= 8 then
    begin
      for Key in Names.Keys do
      begin
        I := FindNavigationRow(AList, Key, '', True, True);
        if I >= 0 then
        begin
          State.stateMask := LVIS_SELECTED;
          State.state := LVIS_SELECTED;
          SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(I), LPARAM(@State));
        end;
      end;
      if HadFocus then
      begin
        I := FindNavigationRow(AList, FocusName, '', True, True);
        if I >= 0 then
        begin
          State.stateMask := LVIS_FOCUSED;
          State.state := LVIS_FOCUSED;
          SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(I), LPARAM(@State));
        end;
      end;
    end
    else
    begin
      FocusRestored := False;
      I := 0;
      State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
      while (I < AList.Items.Count) and
        ((Names.Count > 0) or (HadFocus and not FocusRestored)) do
      begin
        Caption := AList.Items[I].Caption;
        State.state := 0;
        if Names.ContainsKey(Caption) then
        begin
          State.state := LVIS_SELECTED;
          Names.Remove(Caption);
        end;
        if HadFocus and (Caption = FocusName) then
        begin
          State.state := State.state or LVIS_FOCUSED;
          FocusRestored := True;
        end;
        if State.state <> 0 then
          SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(I), LPARAM(@State));
        Inc(I);
      end;
    end;
    AList.Invalidate;
  finally
    Names.Free;

  end;
end;

procedure TFreePDF64_Form.QueueNormalParentOrder(ASide: Integer);
begin
  if not FormLoaded or (csDestroying in ComponentState) then Exit;
  if not (ASide in [1, 2]) then Exit;
  if not FParentOrderPending[ASide] then
    FParentOrderPending[ASide] := PostMessage(Handle, WM_APP + 203, ASide, 0);
end;

// Spaete LMD-Sortierung absichern, z.B. nach Packen, Kopieren und Backspace.
// Im Normalfall nur die erste Zeile pruefen; weder RefreshData noch eine
// zusaetzliche Sortierung/Dateisystemabfrage fuer bereits korrekte Listen.
procedure TFreePDF64_Form.CheckNormalParentOrder(ASide: Integer);
var
  L: TLMDShellList;
  F: TLMDShellFolder;
  Path: string;
begin
  if not (ASide in [1, 2]) or (csDestroying in ComponentState) then Exit;
  if FParentBusy or FNormalSortBusy[ASide] or
     ((ASide = 1) and FFolderChangeActive1) or
     ((ASide = 2) and FFolderChangeActive2) then Exit;
  if ASide = 1 then begin L := LMDShellList1; F := LMDShellFolder1; end
  else begin L := LMDShellList2; F := LMDShellFolder2; end;
  if L.IsEditing then Exit;
  FParentOrderPending[ASide] := False;
  if FParentFailed or (FParentDummy = '') or not L.HandleAllocated or
     not Assigned(F.ActiveFolder) then Exit;
  if (L.Items.Count < 2) or (L.Items[0].Caption = '..') then Exit;
  // Laufwerkswurzeln, virtuelle Ordner und ZIP-Ansichten ohne kuenstlichen
  // Eltern-Eintrag unveraendert lassen.
  Path := ExcludeTrailingPathDelimiter(F.ActiveFolder.PathName);
  if (Length(Path) <= 3) or ZipFolder(L) or not DirectoryExists(Path) then Exit;
  if FindNavigationRow(L, '..', '', True, True) <= 0 then Exit;
  // Stabile Gruppierung in sichtbarer Reihenfolge (auch bei umgekehrter
  // LMD-Indexabbildung). Die Datumsreihenfolge innerhalb der Gruppen und
  // die vorhandene Auswahl bleiben erhalten.
  RegroupNormalAfterNavigation(L, F);
end;

// Den leeren Shell-Platzhalter vor dem Listenaufbau anlegen. Ein beim
// Windows-Start noch nicht verfuegbares TEMP darf den Programmstart nicht
// abbrechen; die gezielte Startpruefung kann die Anlage erneut versuchen.
procedure TFreePDF64_Form.InitParentDummy;
var
  G: TGUID;
  P: string;
begin
  if (FParentDummy <> '') and DirectoryExists(FParentDummy) then Exit;
  FParentDummy := '';
  try
    if CreateGUID(G) <> 0 then Exit;
    P := TPath.Combine(TPath.GetTempPath, 'FreePDF64_Navigation_' + GUIDToString(G));
    if ForceDirectories(P) then FParentDummy := P;
  except
    on E: Exception do OutputDebugString(PChar('FreePDF64 navigation temp: ' + E.Message));
  end;
end;

// Ausschliesslich beim Start: die bisherige Abschlusspruefung kann einen
// vorhandenen '..'-Eintrag umsortieren, aber keinen fehlenden ergaenzen.
// Bei korrekten Listen werden weder Cache noch Dateisystem erneut gelesen.
procedure TFreePDF64_Form.EnsureStartupParentEntry(ASide: Integer);
var
  L: TLMDShellList;
  F: TLMDShellFolder;
  Path, ParentPath, FocusName, TopName, Caption: string;
  Names: TDictionary<string, Byte>;
  I, TopIndex, CurrentTop: Integer;
  State: TLVItem;
  R: TRect;
  RedrawHere: Boolean;

  function SameStartupFolder: Boolean;
  begin
    Result := Assigned(F.ActiveFolder) and
      SameText(ExcludeTrailingPathDelimiter(F.ActiveFolder.PathName), Path);
  end;

  function ParentRow: Integer;
  begin
    Result := FindNavigationRow(L, '..', '', True, True);
  end;

  procedure ReissueListCount;
  begin
    // Nur einen nachweislich passenden OwnerData-Cache erneut melden.
    // Perform geht durch List1/2WindowProc und ParentBeforeCount.
    if L.HandleAllocated and
       ((GetWindowLong(L.Handle, GWL_STYLE) and LVS_OWNERDATA) <> 0) and
       MatchingNavigationCacheCount(L) then
      L.Perform(LVM_SETITEMCOUNT, WPARAM(L.Items.Count), 0);
  end;

begin
  if not (ASide in [1, 2]) or not FormLoaded or
     (csDestroying in ComponentState) or FParentBusy or FParentFailed or
     (FRefreshDepth <> 0) or FFolderChangeActive1 or FFolderChangeActive2 or
     FNormalSortBusy[ASide] or FFolderTabBusy or TransferUIActive or
     SearchShellGuardActive or Assigned(FParentNavigationList) or
     Assigned(FZipViews[ASide]) then Exit;
  if ASide = 1 then begin L := LMDShellList1; F := LMDShellFolder1; end
  else begin L := LMDShellList2; F := LMDShellFolder2; end;
  if not L.HandleAllocated or L.IsEditing or not Assigned(F.ActiveFolder) then Exit;
  Path := FStartupParentPath[ASide];
  if (Path = '') or not SameStartupFolder then Exit;
  if (L.Items.Count > 0) and (L.Items[0].Caption = '..') then Exit;
  // Dieselben Voraussetzungen wie ParentBeforeCount. Keine Laufwerkswurzel,
  // kein ZIP und kein Shell-Sonderordner.
  if (Length(Path) <= 3) or ZipFolder(L) or not DirectoryExists(Path) then Exit;
  ParentPath := ExtractFileDir(Path);
  if (ParentPath = '') or SameText(Path, ParentPath) or
     not DirectoryExists(ParentPath) then Exit;
  InitParentDummy;
  if FParentDummy = '' then Exit;
  if ParentRow >= 0 then
  begin
    CheckNormalParentOrder(ASide);
    Exit;
  end;

  // Nur im Fehlerfall den vorhandenen Einfuegeweg nochmals ausloesen.
  // Der LMD-Cache bleibt in seiner eigenen Besitzverwaltung. Vor dem
  // Mengenwechsel Auswahl, Cursor und ggf. Scrollposition per Namen sichern.
  Names := TDictionary<string, Byte>.Create;
  Inc(FRefreshDepth);
  RedrawHere := not FFolderRedrawLocked[ASide];
  try
    FocusName := '';
    TopName := '';
    I := Integer(SendMessage(L.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_SELECTED));
    while (I >= 0) and (I < L.Items.Count) do
    begin
      Names.AddOrSetValue(L.Items[I].Caption, 0);
      I := Integer(SendMessage(L.Handle, LVM_GETNEXTITEM, WPARAM(I), LVNI_SELECTED));
    end;
    I := Integer(SendMessage(L.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_FOCUSED));
    if (I >= 0) and (I < L.Items.Count) then FocusName := L.Items[I].Caption;
    I := Integer(SendMessage(L.Handle, LVM_GETTOPINDEX, 0, 0));
    if (I > 0) and (I < L.Items.Count) then TopName := L.Items[I].Caption;
    if RedrawHere then L.Perform(WM_SETREDRAW, 0, 0);
    try
      try
        EnsureListSubclass(L);
        ReissueListCount;
        // Nur wenn die Cache-Reparatur nicht moeglich war: einmaliger
        // nativer Refresh. Keine pauschale Aktualisierung nach jedem Start.
        if SameStartupFolder and (ParentRow < 0) then
        begin
          L.RefreshData;
          // Falls LMD die unveraenderte Anzahl nicht erneut gemeldet hat,
          // nach dem Refresh den jetzt fertigen Cache nochmals pruefen.
          if SameStartupFolder and (ParentRow < 0) then ReissueListCount;
        end;
        if SameStartupFolder then CheckNormalParentOrder(ASide);
      except
        on E: Exception do OutputDebugString(PChar('FreePDF64 startup parent: ' + E.Message));
      end;
      if SameStartupFolder and L.HandleAllocated then
      begin
        State := Default(TLVItem);
        State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
        SendMessage(L.Handle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
        I := 0;
        while (I < L.Items.Count) and ((Names.Count > 0) or (FocusName <> '')) do
        begin
          Caption := L.Items[I].Caption;
          State.state := 0;
          if Names.ContainsKey(Caption) then
          begin
            State.state := LVIS_SELECTED;
            Names.Remove(Caption);
          end;
          if (FocusName <> '') and (Caption = FocusName) then
          begin
            State.state := State.state or LVIS_FOCUSED;
            FocusName := '';
          end;
          if State.state <> 0 then
            SendMessage(L.Handle, LVM_SETITEMSTATE, WPARAM(I), LPARAM(@State));
          Inc(I);
        end;
        // Ein leeres Startverzeichnis besitzt jetzt nur den Elterneintrag.
        if (L.Items.Count = 1) and (L.Items[0].Caption = '..') then
          ListView_SetItemState(L.Handle, 0, LVIS_SELECTED or LVIS_FOCUSED,
            LVIS_SELECTED or LVIS_FOCUSED);
        if TopName <> '' then
        begin
          TopIndex := FindNavigationRow(L, TopName, '', True, True);
          if TopIndex >= 0 then
          begin
            CurrentTop := Integer(SendMessage(L.Handle, LVM_GETTOPINDEX, 0, 0));
            R := Default(TRect);
            R.Left := LVIR_BOUNDS;
            if SendMessage(L.Handle, LVM_GETITEMRECT, WPARAM(TopIndex), LPARAM(@R)) <> 0 then
              SendMessage(L.Handle, LVM_SCROLL, 0, (TopIndex - CurrentTop) * (R.Bottom - R.Top));
          end;
        end;
      end;
    finally
      // Nur eine hier selbst gesetzte Zeichensperre aufheben. Eine
      // laufende LMD-Navigation wird wie bisher durch WMFit freigegeben.
      if RedrawHere and not FFolderRedrawLocked[ASide] and L.HandleAllocated then
        L.Perform(WM_SETREDRAW, 1, 0);
      L.Invalidate;
    end;
  finally
    Dec(FRefreshDepth);
    Names.Free;
  end;
end;

procedure TFreePDF64_Form.StartupParentTimerTick(Sender: TObject);
begin
  // Ein einziger Nachlauf fuer spaete Shell-Nachrichten nach Kaltstart.
  // Nicht in neue Ordner eingreifen und nicht dauerhaft pollen.
  FStartupParentTimer.Enabled := False;
  try
    if GetTickCount64 >= FListInputUntil[1] then EnsureStartupParentEntry(1);
    if GetTickCount64 >= FListInputUntil[2] then EnsureStartupParentEntry(2);
  finally
    FStartupParentPath[1] := '';
    FStartupParentPath[2] := '';
  end;
end;

procedure TFreePDF64_Form.WMNormalParentOrder(var Msg: TMessage);
var Side: Integer;
begin
  Side := Integer(Msg.WParam);
  if not FormLoaded or not (Side in [1, 2]) then Exit;
  // Bei gesperrtem Listenaufbau prueft WMFitShellListColumns vor der
  // Freigabe ohnehin. Damit gibt es keinen doppelten Gruppierungslauf.
  if FFolderRedrawLocked[Side] or (FColumnQuietUntil[Side] <> 0) then Exit;
  if FParentOrderPending[Side] then CheckNormalParentOrder(Side);
end;

// Normale Verzeichnisse: Auswahl vor LMD sichern, Gruppierung und
// Auswahl unmittelbar nach dem nativen Spaltenereignis wiederherstellen.
function TFreePDF64_Form.NormalColumnSort(AList: TLMDShellList;
  AFolder: TLMDShellFolder; ASide: Integer; AOldProc: TWndMethod;
  var Msg: TMessage): Boolean;
var
  Names: TDictionary<string, Byte>;
  FocusName, FolderPath, Caption: string;
  I: Integer;
  Item: TListItem;
  CountMsg: TMessage;
  HadFocusItem, WantSelected, IsZip, FocusRestored: Boolean;
  State: TLVItem;
  function SelectionKey(AItem: TListItem): string;
  begin
    // Keine wechselnden Bild- oder Statusindizes als Identitaet verwenden.
    Result := IncludeTrailingPathDelimiter(FolderPath) + AItem.Caption;
  end;
begin
  Result := False;
  if not FormLoaded or FNormalSortBusy[ASide] or FParentBusy or
     not Assigned(AOldProc) or (Msg.Msg <> CN_NOTIFY) or
     (Msg.LParam = 0) then Exit;
  if (PNMHdr(Msg.LParam)^.code <> LVN_COLUMNCLICK) or
     (PNMHdr(Msg.LParam)^.hwndFrom <> AList.Handle) then Exit;
  ClearOneDriveRows(ASide);
  if not Assigned(AFolder.ActiveFolder) then Exit;
  IsZip := ZipFolder(AList);
  FolderPath := AFolder.ActiveFolder.PathName;
  if not IsZip and not DirectoryExists(FolderPath) then Exit;
  FShiftArrowMode[ASide] := samIdle;
  Names := TDictionary<string, Byte>.Create;
  FNormalSortBusy[ASide] := True;
  try
    HadFocusItem := False;
    FocusName := '';
    if IsZip then
    begin
      for I := 0 to AList.Items.Count - 1 do
      begin
        Item := AList.Items[I];
        if Item.Selected then Names.AddOrSetValue(SelectionKey(Item), 0);
        if Item.Focused then
        begin
          FocusName := SelectionKey(Item);
          HadFocusItem := True;
        end;
      end;
    end
    else
    begin
      I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_SELECTED));
      while (I >= 0) and (I < AList.Items.Count) do
      begin
        Names.AddOrSetValue(SelectionKey(AList.Items[I]), 0);
        I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, WPARAM(I), LVNI_SELECTED));
      end;
      I := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_FOCUSED));
      HadFocusItem := (I >= 0) and (I < AList.Items.Count);
      if HadFocusItem then FocusName := SelectionKey(AList.Items[I]);
    end;
    Result := True;
    if not IsZip then
      if ASide = 1 then FSortColumn := PNMListView(Msg.LParam)^.iSubItem
      else FSortColumn2 := PNMListView(Msg.LParam)^.iSubItem;
    AOldProc(Msg);
    if not IsZip then
      if ASide = 1 then FSortAscending := AList.SortDirection = sdAscending
      else FSortAscending2 := AList.SortDirection = sdAscending;
    if ASide = 1 then FFolderSortPending1 := False
    else FFolderSortPending2 := False;
    if not Assigned(AFolder.ActiveFolder) or
       not SameText(FolderPath, AFolder.ActiveFolder.PathName) then Exit;
    CountMsg := Default(TMessage);
    if not IsZip then ParentBeforeCount(AList, AFolder, CountMsg, True);
    // Keine Aktivierung des Fensters und kein erzwungener Fokuswechsel.
    if IsZip then
    begin
      for I := 0 to AList.Items.Count - 1 do
      begin
        Item := AList.Items[I];
        Caption := SelectionKey(Item);
        WantSelected := Names.ContainsKey(Caption);
        if Item.Selected <> WantSelected then Item.Selected := WantSelected;
        if Item.Focused <> (HadFocusItem and (Caption = FocusName)) then
          Item.Focused := HadFocusItem and (Caption = FocusName);
      end;
    end
    else
    begin
      // Native Zustandsbits ohne Materialisierung aller virtuellen Eintraege loeschen.
      State := Default(TLVItem);
      State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
      SendMessage(AList.Handle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
      FocusRestored := False;
      I := 0;
      while (I < AList.Items.Count) and
        ((Names.Count > 0) or (HadFocusItem and not FocusRestored)) do
      begin
        Caption := SelectionKey(AList.Items[I]);
        State.state := 0;
        if Names.ContainsKey(Caption) then
        begin
          State.state := LVIS_SELECTED;
          Names.Remove(Caption);
        end;
        if HadFocusItem and (Caption = FocusName) then
        begin
          State.state := State.state or LVIS_FOCUSED;
          FocusRestored := True;
        end;
        if State.state <> 0 then
          SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(I), LPARAM(@State));
        Inc(I);
      end;
    end;
    AList.Invalidate;
    InvalidateSortHeader(AList);
  finally
    if ASide = 1 then
    begin
      FFolderOrder1 := nil;
      FFolderOrderPath1 := '';
    end
    else
    begin
      FFolderOrder2 := nil;
      FFolderOrderPath2 := '';
    end;
    FNormalSortBusy[ASide] := False;
    Names.Free;
  end;
end;

procedure TFreePDF64_Form.List1WindowProc(var Msg: TMessage);
var
  I: Integer;
  HeaderCode: Integer;
  ColumnMask: PCardinal;
  ColumnWidthPtr: PInteger;
  OriginalColumnWidth: Integer;
begin
  // Auch nach dem Fortschrittsdialog eintreffende LMD-Nachrichten abfangen.
  if DeferSearchShellMessage(Msg.Msg) or IgnoreZipSyncNotification(1, Msg.Msg) then
  begin
    Msg.Result := 0;
    Exit;
  end;
  // Perform umgeht das native Subclassing. Auch hier darf LMD die
  // Zeichensperre nicht vor dem gemeinsamen Spaltenlayout aufheben.
  if ((Msg.Msg = WM_SETREDRAW) or (Msg.Msg = WM_PAINT) or
      (Msg.Msg = WM_ERASEBKGND)) and FolderPaintLocked(1) then
    case Msg.Msg of
      WM_SETREDRAW:
        if Msg.WParam <> 0 then
        begin
          Msg.Result := 0;
          Exit;
        end;
      WM_PAINT:
        begin
          if LMDShellList1.HandleAllocated then ValidateRect(LMDShellList1.Handle, nil);
          Msg.Result := 0;
          Exit;
        end;
      WM_ERASEBKGND:
        begin
          Msg.Result := 1;
          Exit;
        end;
    end;
  if BlockRootBackspace(LMDShellList1, LMDShellFolder1, Msg.Msg, Msg.WParam) then
  begin
    Msg.Result := 0;
    Exit;
  end;
  if FormLoaded and not FNormalParentPending[1] and
     (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) then
    if (PNMHdr(Msg.LParam)^.hwndFrom = LMDShellList1.Handle) and
       ((PNMHdr(Msg.LParam)^.code = LVN_ODSTATECHANGED) or
        ((PNMHdr(Msg.LParam)^.code = LVN_ITEMCHANGED) and
         (((PNMListView(Msg.LParam)^.uOldState xor
            PNMListView(Msg.LParam)^.uNewState) and LVIS_SELECTED) <> 0))) then
      FNormalParentPending[1] := PostMessage(Handle, WM_APP + 199, 1, 0);
  EnsureListSubclass(LMDShellList1);
  // Die Statusspalte dient nur der Anzeige.
  if (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) and
     (PNMHdr(Msg.LParam)^.code = LVN_COLUMNCLICK) and
     (PNMHdr(Msg.LParam)^.hwndFrom = LMDShellList1.Handle) and
     (PNMListView(Msg.LParam)^.iSubItem = 5) then
  begin
    Msg.Result := 0;
    Exit;
  end;
  // Den Cache vor dem Zeichnen gruppieren, nicht im Spaltenereignis.
  if (Msg.Msg = WM_PAINT) and FFolderSortPending1 and not FParentBusy and
     not FNormalSortBusy[1] then
  begin
    FFolderSortPending1 := False;
    RegroupNormalAfterNavigation(LMDShellList1, LMDShellFolder1);
    FFolderOrder1 := nil;
    FFolderOrderPath1 := '';
  end;
  if (Msg.Msg = WM_PAINT) and FParentOrderPending[1] and
     not FFolderRedrawLocked[1] then CheckNormalParentOrder(1);
  // Nur explizite Layoutberechnungen und Header-Dragging dürfen
  // die einmal festgelegten nativen Spaltenbreiten ändern.
  HeaderCode := 0;
  if ((Msg.Msg = WM_NOTIFY) or (Msg.Msg = CN_NOTIFY)) and
    (Msg.LParam <> 0) then
    if ((PNMHdr(Msg.LParam)^.code = HDN_BEGINTRACKA) or
        (PNMHdr(Msg.LParam)^.code = HDN_BEGINTRACKW) or
        (PNMHdr(Msg.LParam)^.code = HDN_ENDTRACKA) or
        (PNMHdr(Msg.LParam)^.code = HDN_ENDTRACKW)) and
       (PNMHdr(Msg.LParam)^.hwndFrom = HWND(SendMessage(
      LMDShellList1.Handle, LVM_GETHEADER, 0, 0))) then
    begin
      HeaderCode := PNMHdr(Msg.LParam)^.code;
      if (HeaderCode = HDN_BEGINTRACKA) or (HeaderCode = HDN_BEGINTRACKW) then
        FHeaderTracking[1] := True;
    end;
  if (FormLoaded or FColumnGuardActive) and not FFitColumns and not FHeaderTracking[1] and
    (Msg.Msg = LVM_SETCOLUMNWIDTH) and (Msg.WParam <= 4) and
    (FStableWidths[1, Integer(Msg.WParam)] > 0) then
  begin
    Msg.Result := 1;
    Exit;
  end;
  if (Msg.Msg = CM_DIALOGKEY) and (Msg.WParam = VK_TAB) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
     not LMDShellList1.IsEditing and LMDShellList2.CanFocus then
  begin
    LMDShellList2.SetFocus;
    NormalizeDriveSelection;
    Msg.Result := 1;
    Exit;
  end;
  if QuickInput(LMDShellList1, Msg) then Exit;
  if ParentInput(LMDShellList1, Msg) then Exit;
  if FormLoaded and BlockDeniedFolderOpen(LMDShellList1, Msg) then Exit;
  if Msg.Msg = LVM_SETITEMCOUNT then
  begin
    // Rote Mehrfachmarkierungen gehoeren zum aktuellen Verzeichnis.
    // Beim echten Pfadwechsel loeschen, nicht bei Sortierung/Refresh.
    if Assigned(LMDShellFolder1.ActiveFolder) then
    begin
      if (FMarkedFolderPath[1] <> '') and
         not SameText(FMarkedFolderPath[1],
           ExcludeTrailingPathDelimiter(LMDShellFolder1.ActiveFolder.PathName)) then
        ClearMarkedItems(LMDShellList1, 1);
      FMarkedFolderPath[1] := ExcludeTrailingPathDelimiter(LMDShellFolder1.ActiveFolder.PathName);
    end;
    // Native ListView-Pufferung auch für OwnerData-Informationsspalten.
    SendMessage(LMDShellList1.Handle, LVM_SETEXTENDEDLISTVIEWSTYLE,
      $000100C8, $00010000); // DOUBLEBUFFER, ohne HotTracking
    try
      ParentBeforeCount(LMDShellList1, LMDShellFolder1, Msg);
    finally
      // Nur den Cache der laufenden Navigation bis zur Abschlussgruppierung
      // behalten; bei normalen Refreshs die Attribute weiterhin verwerfen.
      if not FormLoaded or not Assigned(LMDShellFolder1.ActiveFolder) or
         (FolderColumnQuietDelay(1) <> 30) or OneDriveColumnTransition(1) or
         (SameText(FSelectionFolder[1], ExcludeTrailingPathDelimiter(
           LMDShellFolder1.ActiveFolder.PathName)) and
          not FFolderRedrawLocked[1] and
          (FParentNavigationList <> LMDShellList1)) then
        ClearNavigationAttributes(1);
    end;
  end;
  if (Msg.Msg = WM_PAINT) and (not Assigned(FZipViews[1]) or LMDShellList1.Visible) then
    LoadZipMeta(LMDShellList1);
  CaptureFolderOrder(LMDShellList1, LMDShellFolder1, Msg, FFolderOrder1, FFolderOrderPath1);
  if NormalColumnSort(LMDShellList1, LMDShellFolder1, 1, FList1OldWndProc, Msg) then Exit;
  if (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) then
    if (PNMHdr(Msg.LParam)^.code = NM_CUSTOMDRAW) and
       (PNMHdr(Msg.LParam)^.hwndFrom = LMDShellList1.Handle) then
      PNMLVCustomDraw(Msg.LParam)^.nmcd.uItemState :=
        PNMLVCustomDraw(Msg.LParam)^.nmcd.uItemState and not Cardinal($0040);
  // Ausgangsfokus vor der nativen Verarbeitung des Mausklicks sichern.
  if Msg.Msg = WM_LBUTTONDOWN then
  begin
    FMouseDownFocusIndex[1] := Integer(SendMessage(LMDShellList1.Handle,
      LVM_GETNEXTITEM, WPARAM(-1), LVNI_FOCUSED));
    if FMouseDownFocusIndex[1] < 0 then
      FMouseDownFocusIndex[1] := LMDShellList1.ItemIndex;
  end;
  if Assigned(FList1OldWndProc) then
  begin
    if ((Msg.Msg = LVM_FIRST + 26) or (Msg.Msg = LVM_FIRST + 96)) and
       not FFitColumns and not FHeaderTracking[1] and
       (Msg.WParam >= 1) and (Msg.WParam <= 4) and (Msg.LParam <> 0) then
    begin
      ColumnMask := PCardinal(Msg.LParam);
      if ((ColumnMask^ and $0002) <> 0) and
         (FStableWidths[1, Integer(Msg.WParam)] > 0) then
      begin
        ColumnWidthPtr := PInteger(NativeUInt(Msg.LParam) + 8);
        OriginalColumnWidth := ColumnWidthPtr^;
        ColumnWidthPtr^ := FStableWidths[1, Integer(Msg.WParam)];
        try
          FList1OldWndProc(Msg);
        finally
          ColumnWidthPtr^ := OriginalColumnWidth;
        end;
      end
      else
        FList1OldWndProc(Msg);
    end
    else
      FList1OldWndProc(Msg);
  end;
  if (HeaderCode = HDN_ENDTRACKA) or (HeaderCode = HDN_ENDTRACKW) then
  begin
    for I := 0 to 4 do
      FStableWidths[1, I] := SendMessage(LMDShellList1.Handle,
        LVM_GETCOLUMNWIDTH, I, 0);
    FHeaderTracking[1] := False;
    PostMessage(Handle, WM_APP + 173, 1, 0);
  end;
  if (Msg.Msg = LVM_SETITEMCOUNT) and FormLoaded then
    PostMessage(Handle, WM_APP + 173, 1, 0);
  if (Msg.Msg = LVM_SETITEMCOUNT) or (Msg.Msg = $289E) then
    QueueNormalParentOrder(1);
  if ((Msg.Msg = WM_NOTIFY) or (Msg.Msg = CN_NOTIFY)) and (Msg.LParam <> 0) then
    if PNMHdr(Msg.LParam)^.code = LVN_COLUMNCLICK then
      FFolderSortPending1 := True;
  DrawSortHeader(LMDShellList1, FSortColumn, FSortAscending, Msg);
  ApplyMarkedItemDraw(LMDShellList1, LMDShellFolder1, 1, Msg);
  DrawSizeCell(LMDShellList1, Msg);
  DrawOneDriveCell(LMDShellList1, 1, Msg);
  if (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) then
    if (PNMHdr(Msg.LParam)^.code = NM_CUSTOMDRAW) and
       (PNMHdr(Msg.LParam)^.hwndFrom = LMDShellList1.Handle) then
      PNMLVCustomDraw(Msg.LParam)^.nmcd.uItemState :=
        PNMLVCustomDraw(Msg.LParam)^.nmcd.uItemState and not Cardinal($0040);
end;

procedure TFreePDF64_Form.List2WindowProc(var Msg: TMessage);
var
  I: Integer;
  HeaderCode: Integer;
  ColumnMask: PCardinal;
  ColumnWidthPtr: PInteger;
  OriginalColumnWidth: Integer;
begin
  // Auch nach dem Fortschrittsdialog eintreffende LMD-Nachrichten abfangen.
  if DeferSearchShellMessage(Msg.Msg) or IgnoreZipSyncNotification(2, Msg.Msg) then
  begin
    Msg.Result := 0;
    Exit;
  end;
  // Perform umgeht das native Subclassing. Auch hier darf LMD die
  // Zeichensperre nicht vor dem gemeinsamen Spaltenlayout aufheben.
  if ((Msg.Msg = WM_SETREDRAW) or (Msg.Msg = WM_PAINT) or
      (Msg.Msg = WM_ERASEBKGND)) and FolderPaintLocked(2) then
    case Msg.Msg of
      WM_SETREDRAW:
        if Msg.WParam <> 0 then
        begin
          Msg.Result := 0;
          Exit;
        end;
      WM_PAINT:
        begin
          if LMDShellList2.HandleAllocated then ValidateRect(LMDShellList2.Handle, nil);
          Msg.Result := 0;
          Exit;
        end;
      WM_ERASEBKGND:
        begin
          Msg.Result := 1;
          Exit;
        end;
    end;
  if BlockRootBackspace(LMDShellList2, LMDShellFolder2, Msg.Msg, Msg.WParam) then
  begin
    Msg.Result := 0;
    Exit;
  end;
  if FormLoaded and not FNormalParentPending[2] and
     (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) then
    if (PNMHdr(Msg.LParam)^.hwndFrom = LMDShellList2.Handle) and
       ((PNMHdr(Msg.LParam)^.code = LVN_ODSTATECHANGED) or
        ((PNMHdr(Msg.LParam)^.code = LVN_ITEMCHANGED) and
         (((PNMListView(Msg.LParam)^.uOldState xor
            PNMListView(Msg.LParam)^.uNewState) and LVIS_SELECTED) <> 0))) then
      FNormalParentPending[2] := PostMessage(Handle, WM_APP + 199, 2, 0);
  EnsureListSubclass(LMDShellList2);
  // Die Statusspalte dient nur der Anzeige.
  if (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) and
     (PNMHdr(Msg.LParam)^.code = LVN_COLUMNCLICK) and
     (PNMHdr(Msg.LParam)^.hwndFrom = LMDShellList2.Handle) and
     (PNMListView(Msg.LParam)^.iSubItem = 5) then
  begin
    Msg.Result := 0;
    Exit;
  end;
  // Den Cache vor dem Zeichnen gruppieren, nicht im Spaltenereignis.
  if (Msg.Msg = WM_PAINT) and FFolderSortPending2 and not FParentBusy and
     not FNormalSortBusy[2] then
  begin
    FFolderSortPending2 := False;
    RegroupNormalAfterNavigation(LMDShellList2, LMDShellFolder2);
    FFolderOrder2 := nil;
    FFolderOrderPath2 := '';
  end;
  if (Msg.Msg = WM_PAINT) and FParentOrderPending[2] and
     not FFolderRedrawLocked[2] then CheckNormalParentOrder(2);
  // Nur explizite Layoutberechnungen und Header-Dragging dürfen
  // die einmal festgelegten nativen Spaltenbreiten ändern.
  HeaderCode := 0;
  if ((Msg.Msg = WM_NOTIFY) or (Msg.Msg = CN_NOTIFY)) and
    (Msg.LParam <> 0) then
    if ((PNMHdr(Msg.LParam)^.code = HDN_BEGINTRACKA) or
        (PNMHdr(Msg.LParam)^.code = HDN_BEGINTRACKW) or
        (PNMHdr(Msg.LParam)^.code = HDN_ENDTRACKA) or
        (PNMHdr(Msg.LParam)^.code = HDN_ENDTRACKW)) and
       (PNMHdr(Msg.LParam)^.hwndFrom = HWND(SendMessage(
      LMDShellList2.Handle, LVM_GETHEADER, 0, 0))) then
    begin
      HeaderCode := PNMHdr(Msg.LParam)^.code;
      if (HeaderCode = HDN_BEGINTRACKA) or (HeaderCode = HDN_BEGINTRACKW) then
        FHeaderTracking[2] := True;
    end;
  if (FormLoaded or FColumnGuardActive) and not FFitColumns and not FHeaderTracking[2] and
    (Msg.Msg = LVM_SETCOLUMNWIDTH) and (Msg.WParam <= 4) and
    (FStableWidths[2, Integer(Msg.WParam)] > 0) then
  begin
    Msg.Result := 1;
    Exit;
  end;
  if (Msg.Msg = CM_DIALOGKEY) and (Msg.WParam = VK_TAB) and
     (GetKeyState(VK_CONTROL) >= 0) and (GetKeyState(VK_MENU) >= 0) and
     not LMDShellList2.IsEditing and LMDShellList1.CanFocus then
  begin
    LMDShellList1.SetFocus;
    NormalizeDriveSelection;
    Msg.Result := 1;
    Exit;
  end;
  if QuickInput(LMDShellList2, Msg) then Exit;
  if ParentInput(LMDShellList2, Msg) then Exit;
  if FormLoaded and BlockDeniedFolderOpen(LMDShellList2, Msg) then Exit;
  if Msg.Msg = LVM_SETITEMCOUNT then
  begin
    // Rote Mehrfachmarkierungen gehoeren zum aktuellen Verzeichnis.
    // Beim echten Pfadwechsel loeschen, nicht bei Sortierung/Refresh.
    if Assigned(LMDShellFolder2.ActiveFolder) then
    begin
      if (FMarkedFolderPath[2] <> '') and
         not SameText(FMarkedFolderPath[2],
           ExcludeTrailingPathDelimiter(LMDShellFolder2.ActiveFolder.PathName)) then
        ClearMarkedItems(LMDShellList2, 2);
      FMarkedFolderPath[2] := ExcludeTrailingPathDelimiter(LMDShellFolder2.ActiveFolder.PathName);
    end;
    // Native ListView-Pufferung auch für OwnerData-Informationsspalten.
    SendMessage(LMDShellList2.Handle, LVM_SETEXTENDEDLISTVIEWSTYLE,
      $000100C8, $00010000); // DOUBLEBUFFER, ohne HotTracking
    try
      ParentBeforeCount(LMDShellList2, LMDShellFolder2, Msg);
    finally
      // Nur den Cache der laufenden Navigation bis zur Abschlussgruppierung
      // behalten; bei normalen Refreshs die Attribute weiterhin verwerfen.
      if not FormLoaded or not Assigned(LMDShellFolder2.ActiveFolder) or
         (FolderColumnQuietDelay(2) <> 30) or OneDriveColumnTransition(2) or
         (SameText(FSelectionFolder[2], ExcludeTrailingPathDelimiter(
           LMDShellFolder2.ActiveFolder.PathName)) and
          not FFolderRedrawLocked[2] and
          (FParentNavigationList <> LMDShellList2)) then
        ClearNavigationAttributes(2);
    end;
  end;
  if (Msg.Msg = WM_PAINT) and (not Assigned(FZipViews[2]) or LMDShellList2.Visible) then
    LoadZipMeta(LMDShellList2);
  CaptureFolderOrder(LMDShellList2, LMDShellFolder2, Msg, FFolderOrder2, FFolderOrderPath2);
  if NormalColumnSort(LMDShellList2, LMDShellFolder2, 2, FList2OldWndProc, Msg) then Exit;
  if (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) then
    if (PNMHdr(Msg.LParam)^.code = NM_CUSTOMDRAW) and
       (PNMHdr(Msg.LParam)^.hwndFrom = LMDShellList2.Handle) then
      PNMLVCustomDraw(Msg.LParam)^.nmcd.uItemState :=
        PNMLVCustomDraw(Msg.LParam)^.nmcd.uItemState and not Cardinal($0040);
  // Ausgangsfokus vor der nativen Verarbeitung des Mausklicks sichern.
  if Msg.Msg = WM_LBUTTONDOWN then
  begin
    FMouseDownFocusIndex[2] := Integer(SendMessage(LMDShellList2.Handle,
      LVM_GETNEXTITEM, WPARAM(-1), LVNI_FOCUSED));
    if FMouseDownFocusIndex[2] < 0 then
      FMouseDownFocusIndex[2] := LMDShellList2.ItemIndex;
  end;
  if Assigned(FList2OldWndProc) then
  begin
    if ((Msg.Msg = LVM_FIRST + 26) or (Msg.Msg = LVM_FIRST + 96)) and
       not FFitColumns and not FHeaderTracking[2] and
       (Msg.WParam >= 1) and (Msg.WParam <= 4) and (Msg.LParam <> 0) then
    begin
      ColumnMask := PCardinal(Msg.LParam);
      if ((ColumnMask^ and $0002) <> 0) and
         (FStableWidths[2, Integer(Msg.WParam)] > 0) then
      begin
        ColumnWidthPtr := PInteger(NativeUInt(Msg.LParam) + 8);
        OriginalColumnWidth := ColumnWidthPtr^;
        ColumnWidthPtr^ := FStableWidths[2, Integer(Msg.WParam)];
        try
          FList2OldWndProc(Msg);
        finally
          ColumnWidthPtr^ := OriginalColumnWidth;
        end;
      end
      else
        FList2OldWndProc(Msg);
    end
    else
      FList2OldWndProc(Msg);
  end;
  if (HeaderCode = HDN_ENDTRACKA) or (HeaderCode = HDN_ENDTRACKW) then
  begin
    for I := 0 to 4 do
      FStableWidths[2, I] := SendMessage(LMDShellList2.Handle,
        LVM_GETCOLUMNWIDTH, I, 0);
    FHeaderTracking[2] := False;
    PostMessage(Handle, WM_APP + 173, 2, 0);
  end;
  if (Msg.Msg = LVM_SETITEMCOUNT) and FormLoaded then
    PostMessage(Handle, WM_APP + 173, 2, 0);
  if (Msg.Msg = LVM_SETITEMCOUNT) or (Msg.Msg = $289E) then
    QueueNormalParentOrder(2);
  if ((Msg.Msg = WM_NOTIFY) or (Msg.Msg = CN_NOTIFY)) and (Msg.LParam <> 0) then
    if PNMHdr(Msg.LParam)^.code = LVN_COLUMNCLICK then
      FFolderSortPending2 := True;
  DrawSortHeader(LMDShellList2, FSortColumn2, FSortAscending2, Msg);
  ApplyMarkedItemDraw(LMDShellList2, LMDShellFolder2, 2, Msg);
  DrawSizeCell(LMDShellList2, Msg);
  DrawOneDriveCell(LMDShellList2, 2, Msg);
  if (Msg.Msg = CN_NOTIFY) and (Msg.LParam <> 0) then
    if (PNMHdr(Msg.LParam)^.code = NM_CUSTOMDRAW) and
       (PNMHdr(Msg.LParam)^.hwndFrom = LMDShellList2.Handle) then
      PNMLVCustomDraw(Msg.LParam)^.nmcd.uItemState :=
        PNMLVCustomDraw(Msg.LParam)^.nmcd.uItemState and not Cardinal($0040);
end;

procedure TFreePDF64_Form.FormCreate(Sender: TObject);
var
  I: Integer;
  Ini: TIniFile;
  IniPath, S: string;
  Entry: string;
  PDFMenuItem, PDFCheckMenuItem, PDFLastReportMenuItem, ZipMenu: TMenuItem;
  WantMainHotkey: Boolean;
begin
  WantMainHotkey := True;
  FOneDriveRoots := TStringList.Create;
  FOneDriveRoots.CaseSensitive := False;
  ReadOneDriveRoots(FOneDriveRoots);
  InitFavoritePopups;
  FHistoryOldWndProc[1] := ComboBoxL.WindowProc;
  FHistoryOldWndProc[2] := ComboBoxR.WindowProc;
  ComboBoxL.WindowProc := HistoryLeftWindowProc;
  ComboBoxR.WindowProc := HistoryRightWindowProc;
  Anleitung1.Caption := 'Funktionsübersicht';
  FreePDFHowTo1.ShortCut := 0;
  Anleitung1.ShortCut := Vcl.Menus.ShortCut(VK_F1, []);
  // Task-Manager ohne Tastenkombination anbieten.
  TaskManager1.ShortCut := 0;
  TaskManager1.Visible := True;
  TaskManager1.Enabled := True;
  // Doppelte Menue-Shortcuts entfernen; sichtbare Hauptbefehle behalten.
  Systemsteuerungaufrufen1.ShortCut := 0;
  PDFInfoanzeigen1.ShortCut := 0;
  Sendenan1.ShortCut := 0;
  FZipKeyEvents := TApplicationEvents.Create(Self);
  FZipKeyEvents.OnMessage := ZipApplicationMessage;
  FDirectorySizesMenu := TMenuItem.Create(MainMenu1);
  // Die Tastenkombination wird nur in der Dateiliste verarbeitet.
  // Deshalb reine Menueanzeige, kein globaler VCL-Shortcut in Eingabefeldern.
  FDirectorySizesMenu.Caption := 'Verzeichnisgrößen ermitteln' + #9 + 'Umsch+Leertaste';
  FDirectorySizesMenu.OnClick := DirectorySizesMenuClick;
  Eigenschaften1.Parent.Insert(Eigenschaften1.MenuIndex, FDirectorySizesMenu);
  // Suchtreffer auch bei Tastaturfokus im Suchfeld sichtbar lassen.
  Memo1.HideSelection := False;
  FMarkedPaths[1] := TDictionary<string, Byte>.Create;
  FMarkedPaths[2] := TDictionary<string, Byte>.Create;
  FMouseDownFocusIndex[1] := -1;
  FMouseDownFocusIndex[2] := -1;
  RetryPendingZipCleanup;
  // Native ListView-Pufferung bleibt aktiv; keine zweite VCL-Pufferung.
  LMDShellList1.DoubleBuffered := True;
  LMDShellList2.DoubleBuffered := True;
  TShellListDragAccess(LMDShellList1).OnDragOver := TransferDragOver;
  TShellListDragAccess(LMDShellList2).OnDragOver := TransferDragOver;
  TShellListDragAccess(LMDShellList1).OnDragDrop := TransferDragDrop;
  TShellListDragAccess(LMDShellList2).OnDragDrop := TransferDragDrop;
  LMDShellTree1.OnExpanded := LMDShellTreeExpanded;
  LMDShellTree2.OnExpanded := LMDShellTreeExpanded;
  // Menüeintrag zur Windows-PDF-Verknüpfung dynamisch ergänzen.
  PDFMenuItem := TMenuItem.Create(MainMenu1);
  PDFMenuItem.Caption := 'PDF-Dateien mit dem FreePDF64-Viewer verknüpfen...';
  PDFMenuItem.OnClick := PDFVerknuepfungClick;
  WindowsIntegration1.Add(PDFMenuItem);
  if ProcessElevated then
  begin
    PDFMenuItem := TMenuItem.Create(MainMenu1);
    PDFMenuItem.Caption := 'Ohne Administratorrechte neu starten';
    PDFMenuItem.OnClick := RestartNormalClick;
    Beenden2.Parent.Insert(Beenden2.MenuIndex, PDFMenuItem);
  end;
  ZipMenu := TMenuItem.Create(MainMenu1);
  ZipMenu.Caption := '-';
  Sendenan1.Parent.Insert(Sendenan1.MenuIndex + 1, ZipMenu);
  ZipMenu := TMenuItem.Create(MainMenu1);
  ZipMenu.Caption := 'Dateien packen...';
  ZipMenu.ShortCut := Vcl.Menus.ShortCut(VK_F5, [ssAlt]);
  ZipMenu.OnClick := ZipPackClick;
  Sendenan1.Parent.Insert(Sendenan1.MenuIndex + 2, ZipMenu);
  ZipMenu := TMenuItem.Create(MainMenu1);
  ZipMenu.Caption := 'Dateien entpacken...';
  ZipMenu.ShortCut := Vcl.Menus.ShortCut(VK_F9, [ssAlt]);
  ZipMenu.OnClick := ZipUnpackClick;
  Sendenan1.Parent.Insert(Sendenan1.MenuIndex + 3, ZipMenu);
  Application.HintHidePause := 5000;
  UseLatestCommonDialogs := False;
  MsgDlgIcons[mtInformation] := TMsgDlgIcon.mdiInformation;
  Screen.OnActiveControlChange := ActiveControlChanged;

  // Eigener Menüpunkt fuer Systemdateien; der Status spiegelt
  // die Windows-Explorer-Einstellung ShowSuperHidden wider.
  Systemdateienanzeigen1 := TMenuItem.Create(MainMenu1);
  Systemdateienanzeigen1.Caption := 'Systemdateien anzeigen';
  Systemdateienanzeigen1.AutoCheck := False;
  Systemdateienanzeigen1.OnClick := Systemdateienanzeigen1Click;
  FreePDF64_Form.Systemdateienanzeigen1.Checked := ExplorerShowsSystemFiles;
  Ansicht1.Insert(VersteckteDateienanzeigen1.MenuIndex + 1,
    Systemdateienanzeigen1);

  FFolderTabsMultiLineMenu := TMenuItem.Create(MainMenu1);
  FFolderTabsMultiLineMenu.Caption := 'Mehrzeilige Registerkarten';
  FFolderTabsMultiLineMenu.AutoCheck := False;
  FFolderTabsMultiLineMenu.OnClick := FolderTabsMultiLineClick;
  Ansicht1.Insert(TatsaechlicheNamen1.MenuIndex + 1,
    FFolderTabsMultiLineMenu);

  // Grundzustände
  PDFPanelH := PDFPanel.Height;
  ShowVomTray := False;
  Suche_ItemAnzeigen := False;
  Baum := 0;
  FormLoaded := False;
  FActiveListSide := 1;
  FStartupActiveListSide := 1;
  ToolBar1.Flat := True;
  FColumnGuardActive := False;
  Versch1 := 2;

  IniPath := IncludeTrailingBackslash(ExtractFilePath(Application.ExeName)) + 'FreePDF64.ini';

  if FileExists(IniPath) then
  begin
    try
      Ini := TIniFile.Create(IniPath);

      FActualNames := Ini.ReadBool('Folder', 'ActualNames', False);
      FStartupActiveListSide := Ini.ReadInteger('Start', 'ActiveList', 1);
      if not (FStartupActiveListSide in [1, 2]) then
        FStartupActiveListSide := 1;
      TatsaechlicheNamen1.Checked := FActualNames;

      // Netzwerkfilter
      ShowNetworkShares.Checked := Ini.ReadBool('Start', 'ShowNetworkShares Button', ShowNetworkShares.Checked);
      LMDShellTree1.Filtered := FActualNames or not ShowNetworkShares.Checked or not SystemFilesEnabled;
      LMDShellList1.Filtered := FActualNames or not ShowNetworkShares.Checked or not SystemFilesEnabled;
      LMDShellTree2.Filtered := FActualNames or not ShowNetworkShares.Checked or not SystemFilesEnabled;
      LMDShellList2.Filtered := FActualNames or not ShowNetworkShares.Checked or not SystemFilesEnabled;
      LMDShellFolder1.Filtered := not ShowNetworkShares.Checked;
      LMDShellFolder2.Filtered := not ShowNetworkShares.Checked;

      if Assigned(LMDShellTree1.Selected) then

        LMDShellTree1.RefreshBranches(LMDShellTree1.Selected.Parent);
      if Assigned(LMDShellTree2.Selected) then
        LMDShellTree2.RefreshBranches(LMDShellTree2.Selected.Parent);

      // Fensterpositionen
      Left   := Ini.ReadInteger('Position', 'Left', Left);
      Top    := Ini.ReadInteger('Position', 'Top', Top);
      Width  := Ini.ReadInteger('Position', 'Width', Width);
      Height := Ini.ReadInteger('Position', 'Height', Height);

      Panel_Left.Width  := Ini.ReadInteger('Position', 'Left Tree Width', Panel_Left.Width);
      PDFPanel.Height   := Ini.ReadInteger('Position', 'Memo Panel Height', PDFPanel.Height);
      FStartupBottomCollapsed := Ini.ReadBool('Position', 'Bottom Collapsed', False);
      PanelR.Width      := Ini.ReadInteger('Position', 'Right Panel Width', PanelR.Width);
      PDFPanelH         := PDFPanel.Height;

      // Folder-Einstellungen
      LMDShellList1.GridLines := Ini.ReadBool('Folder', 'Gridlines', LMDShellList1.GridLines);
      LMDShellList2.GridLines := LMDShellList1.GridLines;

      ResizeEqual.Checked := Ini.ReadBool('Folder', 'ResizeEqual', ResizeEqual.Checked);
      VersteckteDateienanzeigen1.Checked := Ini.ReadBool('Folder', 'ShowHidden', VersteckteDateienanzeigen1.Checked);

      // Zustand der Systemdatei-Anzeige zusammen mit den uebrigen
      // Einstellungen speichern/wiederherstellen. Die tatsaechliche
      // Anzeige bleibt zusaetzlich an die Windows-Ordneroption gebunden.
      Systemdateienanzeigen1.Checked := Ini.ReadBool(
        'Folder', 'ShowSystemFiles', Systemdateienanzeigen1.Checked);

      // Startoptionen
      WantMainHotkey := Ini.ReadBool('Start', FP_MAIN_HOTKEY_INI, True);
      InDenTray.Checked := Ini.ReadBool('Start', 'System Tray', InDenTray.Checked);
      Systray_Taskleiste.Checked := Ini.ReadBool('Start', 'System Tray/Taskbar', Systray_Taskleiste.Checked);
      KlickaufX.Checked := Ini.ReadBool('Start', 'Minimize', KlickaufX.Checked);
      DoppelK.Checked := Ini.ReadBool('Start', 'Create with DoubleClick', DoppelK.Checked);
      AutoFormat.Checked := Ini.ReadBool('Start', 'Format selection based on ext.', AutoFormat.Checked);

      Formatverz.Checked := Ini.ReadBool('Start', 'Create Formatfolder', Formatverz.Checked);
      Formatverz_Date.Checked := Ini.ReadBool('Start', 'Create Formatfolder with Date', Formatverz_Date.Checked);
      Formatverz_OnlyDate.Checked := Ini.ReadBool('Start', 'Create Formatfolder only Date', Formatverz_OnlyDate.Checked);

      Logdatei.Checked := Ini.ReadBool('Start', 'Logdatei', Logdatei.Checked);



      if not Ini.ValueExists('Start', 'Splashscreen') then
        Ini.WriteBool('Start', 'Splashscreen', True);
      Splash1.Checked := Ini.ReadBool('Start', 'Splashscreen', Splash1.Checked);

      // History Links
      for I := 0 to 253 do
      begin
        Entry := Ini.ReadString('History', 'History Left' + IntToStr(I), '');
        if Entry = '' then Break;
        if not IsZipTempPath(Entry) then ComboBoxL.Items.Add(Entry);
      end;

      // History Rechts
      for I := 0 to 253 do
      begin
        Entry := Ini.ReadString('History', 'History Right' + IntToStr(I), '');
        if Entry = '' then Break;
        if not IsZipTempPath(Entry) then ComboBoxR.Items.Add(Entry);
      end;

      // Favoriten Links
      for I := 0 to 253 do
      begin
        Entry := Ini.ReadString('Favorites Left', IntToStr(I), '');
        if Entry = '' then Break;

        S := Copy(Entry, 1, Pos('*|*', Entry) - 1);
        if S <> '' then FavLbL.Items.Add(S);

        ListBoxL.Items.Add(Entry);
      end;

      // Favoriten Rechts
      for I := 0 to 253 do
      begin
        Entry := Ini.ReadString('Favorites Right', IntToStr(I), '');
        if Entry = '' then Break;

        S := Copy(Entry, 1, Pos('*|*', Entry) - 1);
        if S <> '' then FavLbR.Items.Add(S);

        ListBoxR.Items.Add(Entry);
      end;

      Ini.Free;
    except
      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\alert.wav');
      ShowMessage('Error');
    end;
  end
  else
    Splash1.Checked := True;

  FMainHotkeyMenu := TMenuItem.Create(MainMenu1);
  FMainHotkeyMenu.Caption := FP_MAIN_HOTKEY_CAPTION;
  FMainHotkeyMenu.AutoCheck := False;
  FMainHotkeyMenu.OnClick := MainHotkeyClick;
  WindowsIntegration1.Insert(Autostart.MenuIndex + 1, FMainHotkeyMenu);
  // Bei belegter Kombination keinen Startdialog erzwingen. Ein Klick
  // auf den ungecheckten Eintrag erlaubt einen erneuten Versuch.
  if WantMainHotkey then
  begin
    FMainHotkeyMenu.Checked := RegisterMainHotkey;
    if not FMainHotkeyMenu.Checked then
      FMainHotkeyMenu.Caption := FP_MAIN_HOTKEY_CAPTION + ' (nicht verfügbar)';
  end;

  MenuItemRightJustify(Hilfe1);

  // Buttons ausrichten
  I := Width div 7;

  Btn_Rename.Align := alLeft;
  Btn_Rename.Width := I;

  BtnEditor.Align := alLeft;
  BtnEditor.Width := I;

  Btn_View.Align := alLeft;
  Btn_View.Width := I;

  Btn_Copy.Align := alLeft;
  Btn_Copy.Width := I;

  Btn_Move.Align := alLeft;
  Btn_Move.Width := I;

  Btn_NewFolder.Align := alLeft;
  Btn_NewFolder.Width := I;

  Btn_Delete.Align := alClient;
  Btn_Delete.Width := I;
  // Der Navigations-Platzhalter muss vor dem ersten abgefangenen
  // LVM_SETITEMCOUNT bereitstehen (auch bei kaltem Windows-Start).
  InitParentDummy;
  FList1OldWndProc := LMDShellList1.WindowProc;
  FList2OldWndProc := LMDShellList2.WindowProc;
  LMDShellList1.WindowProc := List1WindowProc;
  LMDShellList2.WindowProc := List2WindowProc;

  // Native Subclassing: fängt auch direkte SendMessage-Aufrufe der
  // LMD-Komponenten ab, die den VCL-WindowProc-Hook umgehen.
  if LMDShellList1.HandleAllocated then
  begin
    FListSubclassHandle1 := LMDShellList1.Handle;
    FPSetWindowSubclass(LMDShellList1.Handle, FreePDF64ListSubclass,
      $F64001, NativeUInt(Self));
    FPSetListWindowTheme(LMDShellList1.Handle, PWideChar(#0), PWideChar(#0));
  end;
  if LMDShellList2.HandleAllocated then
  begin
    FListSubclassHandle2 := LMDShellList2.Handle;
    FPSetWindowSubclass(LMDShellList2.Handle, FreePDF64ListSubclass,
      $F64002, NativeUInt(Self));
    FPSetListWindowTheme(LMDShellList2.Handle, PWideChar(#0), PWideChar(#0));
  end;
  if LMDShellList1.HandleAllocated then
    SendMessage(LMDShellList1.Handle, LVM_SETCOLUMNWIDTH, 5, 0);
  if LMDShellList2.HandleAllocated then
    SendMessage(LMDShellList2.Handle, LVM_SETCOLUMNWIDTH, 5, 0);

end;

procedure TFreePDF64_Form.QuellBtnClick(Sender: TObject);
var
  IniDat: TIniFile;
  IniFile, s: string;
begin
  FavClose;
  try
    // Aufruf der Initialisierungsdatei 'FreePDF64.ini'
    IniFile := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
    IniDat := TIniFile.Create(IniFile);
    try
      s := SafeSavedFolder(IniDat, 1, IniDat.ReadString('Folder', 'Left', A_S),
        StableStartupFolder);
    finally IniDat.Free; end;
  except
    begin
      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) +
          'sounds\alert.wav');
      ShowMessage('Error');
      Exit;
    end;
  end;

  if FreePDF64_Form.Visible then
  begin
    // Erst bei gueltigem Ziel die Archivansicht dieser Seite verlassen.
    if Assigned(FZipViews[1]) then
    begin
      if SameText(ExcludeTrailingPathDelimiter(s), FZipViews[1].ArchivePath) then
      begin
        FZipViews[1].NavigateRoot;
        if FZipViews[1].ListView.CanFocus then FZipViews[1].ListView.SetFocus;
        Exit;
      end;
      if not (DirectoryExists(s) or
        (IsSupportedArchive(ExcludeTrailingPathDelimiter(s)) and
         FileExists(ExcludeTrailingPathDelimiter(s)))) then Exit;
      ZipClosePane(1, False);
    end;
    LMDShellList1.Perform(WM_SETREDRAW, 0, 0);
    try
      LMDShellFolder1.ChDir(s);
    finally
      LMDShellList1.Perform(WM_SETREDRAW, 1, 0);
      LMDShellList1.Invalidate;
      LMDShellList1.Update;
    end;

    if LMDShellList1.Selected = NIL then
      LMDShellList1.ItemIndex := 0;
    if LMDShellList1.CanFocus then LMDShellList1.SetFocus;
  end;
end;

procedure TFreePDF64_Form.ZielBtnClick(Sender: TObject);
var
  IniDat: TIniFile;
  IniFile, s: string;
begin
  FavClose;
  try
    // Aufruf der Initialisierungsdatei 'FreePDF64.ini'
    IniFile := ExtractFilePath(Application.ExeName) + 'FreePDF64.ini';
    IniDat := TIniFile.Create(IniFile);
    try
      s := SafeSavedFolder(IniDat, 2, IniDat.ReadString('Folder', 'Target', B_Z),
        StableStartupFolder);
    finally IniDat.Free; end;
  except
    begin
      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) +
          'sounds\alert.wav');
      ShowMessage('Error');
      Exit;
    end;
  end;

  if FreePDF64_Form.Visible then
  begin
    // Erst bei gueltigem Ziel die Archivansicht dieser Seite verlassen.
    if Assigned(FZipViews[2]) then
    begin
      if SameText(ExcludeTrailingPathDelimiter(s), FZipViews[2].ArchivePath) then
      begin
        FZipViews[2].NavigateRoot;
        if FZipViews[2].ListView.CanFocus then FZipViews[2].ListView.SetFocus;
        Exit;
      end;
      if not (DirectoryExists(s) or
        (IsSupportedArchive(ExcludeTrailingPathDelimiter(s)) and
         FileExists(ExcludeTrailingPathDelimiter(s)))) then Exit;
      ZipClosePane(2, False);
    end;
    LMDShellList2.Perform(WM_SETREDRAW, 0, 0);
    try
      LMDShellFolder2.ChDir(s);
    finally
      LMDShellList2.Perform(WM_SETREDRAW, 1, 0);
      LMDShellList2.Invalidate;
      LMDShellList2.Update;
    end;
    if LMDShellList2.Selected = NIL then
      LMDShellList2.ItemIndex := 0;
      if LMDShellList2.CanFocus then LMDShellList2.SetFocus;
    end;
end;

procedure TFreePDF64_Form.QuellBtnMouseEnter(Sender: TObject);
begin
  QuellBtn.Hint := 'Schneller Sprung ins gespeicherte Quellverzeichnis:' +
    #10#13 +
    MinimizeName(IncludeTrailingBackslash(A_S), FreePDF64_Form.Canvas,
    Quelllabel.Width - 250);
end;

procedure TFreePDF64_Form.ZielBtnMouseEnter(Sender: TObject);
begin
  ZielBtn.Hint := 'Schneller Sprung ins gespeicherte Zielverzeichnis:' + #10#13 +
    MinimizeName(IncludeTrailingBackslash(B_Z), FreePDF64_Form.Canvas,
    Ziellabel.Width - 250);
end;

procedure TFreePDF64_Form.FormResize(Sender: TObject);
var
  Laenge: Integer;
begin
  // Die minimierte Fenstergröße nicht für Spalten, Panels und Buttons verwenden.
  if (WindowState = wsMinimized) or
     (HandleAllocated and IsIconic(Handle)) then
  begin
    HideStartBox;
    Exit;
  end;
  // Auch bei wsMaximized ausgleichen; nicht nur bei wsNormal.
  if FormLoaded and ResizeEqual.Checked then
  begin
    if Panel_Right.Visible then
      PanelR.Width := (PanelL.Width + Panel_Right.Width + PanelR.Width) div 2
    else
      PanelR.Width := (PanelL.Width + PanelR.Width) div 2;
  end;

  // Die Buttons werden dargestellt und ausgerichtet!
  Laenge := FreePDF64_Form.Width div 7;
  Btn_Rename.Left := 1;
  Btn_Rename.Width := Laenge;
  Btn_Delete.Left := 2;
  Btn_Delete.Width := Laenge;
  Btn_NewFolder.Left := 3;
  Btn_NewFolder.Width := Laenge;
  Btn_Move.Left := 4;
  Btn_Move.Width := Laenge;
  Btn_Copy.Left := 5;
  Btn_Copy.Width := Laenge;
  BtnEditor.Left := 6;
  BtnEditor.Width := Laenge;
  Btn_View.Left := 7;
  Btn_View.Width := Laenge;

  // Anzeige der Arbeitsspeicherbelegung anpassen
  StatusBarAnpassen;
  if FormLoaded then
  begin
    QueueFolderTabLayout(nil);
    if FavoritePopupVisible(1) then LayoutFavorites(1);
    if FavoritePopupVisible(2) then LayoutFavorites(2);
    LayoutStartBox;
    if MemoBtnHost.Visible then LayoutMemoButton;
    PostMessage(Handle, WM_APP + 173, 0, 0);
  end;
end;

procedure TFreePDF64_Form.HilfezudenEinstellungen1Click(Sender: TObject);
begin
  // Form soll mittig angezeigt werden.
  if not Assigned(Einstellungen_Hilfe_Form) then
    Application.CreateForm(TEinstellungen_Hilfe_Form, Einstellungen_Hilfe_Form);
  Einstellungen_Hilfe_Form.Position := poScreenCenter;
  Einstellungen_Hilfe_Form.ShowModal;
end;

procedure TFreePDF64_Form.SuchenHistorylschen1Click(Sender: TObject);
begin
  if MessageDlgCenter('Soll die Suchen nach-/Suchen in-/Textsuche-History im Suche-Fenster wirklich gelöscht werden?',
    mtInformation, [mbYes, mbNo]) = mrYes then
  try ClearSearchHistory;
  except on E: Exception do MessageDlgCenter(E.Message, mtError, [mbOK]); end;
end;

// Linke/Rechte History löschen
procedure TFreePDF64_Form.History1Click(Sender: TObject);
var
  Msg: String;
begin
  Msg := 'Soll die linke und rechte Verzeichnis-History wirklich gelöscht werden?';
  if MessageDlgCenter(Msg, mtInformation, [mbYes, mbNo]) = mrYes then
  begin
    ComboBoxL.Items.Clear;
    ComboBoxR.Items.Clear
  end;
end;

procedure TFreePDF64_Form.KlickaufXClick(Sender: TObject);
begin
  if KlickaufX.Checked then
    KlickaufX.Checked := False
  else
    KlickaufX.Checked := True;
end;

function CountZipEntries(const APath: string): Integer;
var Child: string; Attr: DWORD;
begin
  if TransferPreparationCancelled then Abort;
  Attr := GetFileAttributes(PChar(APath));
  if (Attr = INVALID_FILE_ATTRIBUTES) or ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then
    raise Exception.Create('Nicht unterstützter Eintrag: ' + APath);
  Result := 1;
  if (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
    for Child in TDirectory.GetFileSystemEntries(APath) do
      Inc(Result, CountZipEntries(Child));
end;

type
  TZipProgressHandler = class
  public
    CurrentName: string;
    procedure Progress(Sender: TObject; FileName: string; Header: TZipHeader; Position: Int64);
  end;

procedure TZipProgressHandler.Progress(Sender: TObject; FileName: string;
  Header: TZipHeader; Position: Int64);
begin
  ReportArchiveFileProgress(CurrentName, Position, Header.UncompressedSize);
end;

function IsAlreadyCompressedFile(const APath: string): Boolean;
var E: string;
begin
  E := ExtractFileExt(APath);
  Result := SameText(E, '.zip') or SameText(E, '.7z') or SameText(E, '.rar') or
    SameText(E, '.gz') or SameText(E, '.bz2') or SameText(E, '.xz') or
    SameText(E, '.jpg') or SameText(E, '.jpeg') or SameText(E, '.png') or
    SameText(E, '.gif') or SameText(E, '.webp') or SameText(E, '.mp3') or
    SameText(E, '.mp4') or SameText(E, '.m4v') or SameText(E, '.mkv') or
    SameText(E, '.avi') or SameText(E, '.pdf') or SameText(E, '.docx') or
    SameText(E, '.xlsx') or SameText(E, '.pptx') or SameText(E, '.odt') or
    SameText(E, '.ods') or SameText(E, '.odp');
end;

procedure AddZipPath(Z: TZipFile; Empty: TMemoryStream; ProgressHandler: TZipProgressHandler;
  const APath, AName: string; var DoneEntries: Integer; TotalEntries: Integer);
var Child: string; Attr: DWORD;
begin
  if TransferPreparationCancelled then Abort;
  ReportArchiveProgress(AName, DoneEntries, TotalEntries);
  Attr := GetFileAttributes(PChar(APath));
  if (Attr = INVALID_FILE_ATTRIBUTES) or ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then
    raise Exception.Create('Nicht unterstützter Eintrag: ' + APath);
  if (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
  begin
    Empty.Clear;
    Z.Add(Empty, AName + '/', zcStored);
    Inc(DoneEntries);
    ReportArchiveProgress(AName, DoneEntries, TotalEntries);
    for Child in TDirectory.GetFileSystemEntries(APath) do
      AddZipPath(Z, Empty, ProgressHandler, Child, AName + '/' + ExtractFileName(Child),
        DoneEntries, TotalEntries);
  end
  else
  begin
    ProgressHandler.CurrentName := AName;
    if IsAlreadyCompressedFile(APath) then
      Z.Add(APath, AName, zcStored)
    else
      Z.Add(APath, AName, zcDeflate);
    Inc(DoneEntries);
    ReportArchiveProgress(AName, DoneEntries, TotalEntries);
  end;
end;

// ZIP-Erstellung: erst ein neues Archiv schreiben, dann ohne Überschreiben veröffentlichen.
procedure TFreePDF64_Form.ZipPackClick(Sender: TObject);
var L, R: TLMDShellList; F, D: TLMDShellFolder;
  Paths: TStringList; Z: TZipFile; Empty: TMemoryStream; ProgressHandler: TZipProgressHandler;
  Dest, SourceDir, P, Temp, N: string; I, TotalEntries, DoneEntries, Side: Integer;
  G: TGUID; PackedSuccessfully: Boolean;

begin
  if Assigned(FZipViews[1]) or Assigned(FZipViews[2]) then Exit;
  if TransferUIActive then Exit;
  if FActiveListSide = 2 then begin L := LMDShellList2; R := LMDShellList1; F := LMDShellFolder2; D := LMDShellFolder1; Side := 2; end
  else begin L := LMDShellList1; R := LMDShellList2; F := LMDShellFolder1; D := LMDShellFolder2; Side := 1; end;
  ApplyMarkedSelection(L, F, Side);
  if L.IsEditing or (L.SelCount = 0) or not Assigned(F.ActiveFolder) or not Assigned(D.ActiveFolder) then Exit;
  if ZipFolder(L) or ZipFolder(R) then begin MessageDlg('Bitte normale Quell- und Zielverzeichnisse wählen.', mtWarning, [mbOK], 0); Exit; end;
  SourceDir := IncludeTrailingPathDelimiter(F.ActiveFolder.PathName);
  PackedSuccessfully := False;
  Paths := TStringList.Create; Z := nil; Empty := nil; ProgressHandler := TZipProgressHandler.Create; Temp := '';
  try
    try
      if not CollectTransferPathsFast(L, Paths) then
        for I := 0 to L.SelCount - 1 do Paths.Add(L.SelectedItems[I].PathName);
      for I := Paths.Count - 1 downto 0 do
      begin
        P := ExcludeTrailingPathDelimiter(Paths[I]);
        if not SameText(IncludeTrailingPathDelimiter(ExtractFileDir(P)), SourceDir) then Paths.Delete(I)
        else Paths[I] := P;
      end;
      if Paths.Count = 0 then Exit;
      if Paths.Count > 1 then
        N := ExtractFileName(ExcludeTrailingPathDelimiter(SourceDir))
      else
      begin
        N := ExtractFileName(Paths[0]);
        if FileExists(Paths[0]) then N := ChangeFileExt(N, '');
      end;
      if N = '' then N := 'Archiv';
      Dest := IncludeTrailingPathDelimiter(D.ActiveFolder.PathName) + N + '.zip';
      if not InputQuery('Dateien packen', 'ZIP-Archiv (vollständiger Pfad):', Dest) then Exit;
      Dest := ExpandFileName(Dest);
      if not SameText(ExtractFileExt(Dest), '.zip') then Dest := Dest + '.zip';
      if not DirectoryExists(ExtractFileDir(Dest)) then raise Exception.Create('Zielverzeichnis nicht gefunden.');
      if FileExists(Dest) or DirectoryExists(Dest) then raise Exception.Create('Archiv existiert bereits. Bitte einen anderen Namen wählen.');
      for P in Paths do
        if DirectoryExists(P) and SameText(Copy(Dest, 1, Length(IncludeTrailingPathDelimiter(P))), IncludeTrailingPathDelimiter(P)) then
          raise Exception.Create('Das Archiv darf nicht im zu packenden Verzeichnis liegen.');
      CreateGUID(G); Temp := Dest + '.' + GUIDToString(G) + '.tmp';
      Z := TZipFile.Create; Empty := TMemoryStream.Create;
      RunArchiveProgress(Self, 'Dateien packen', procedure
      var PackPath: string;
      begin
        TotalEntries := 0;
        DoneEntries := 0;
        ReportArchiveProgress('Dateien werden vorbereitet ...', 0, 0);
        for PackPath in Paths do Inc(TotalEntries, CountZipEntries(PackPath));
        ReportArchiveProgress('Komprimierung wird vorbereitet ...', 0, TotalEntries);
        Z.OnProgress := ProgressHandler.Progress;
        Z.Open(Temp, zmWrite);
        for PackPath in Paths do
          AddZipPath(Z, Empty, ProgressHandler, PackPath, ExtractFileName(PackPath),
            DoneEntries, TotalEntries);
        Z.Close;
        ReportArchiveProgress('', TotalEntries, TotalEntries);
        if not Winapi.Windows.MoveFileEx(PChar(Temp), PChar(Dest), MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
        Temp := '';
        PackedSuccessfully := True;
      end);
      if PackedSuccessfully then ClearMarkedItems(L, Side);
      RefreshTransferList(R);
      if SameText(IncludeTrailingPathDelimiter(ExtractFileDir(Dest)), SourceDir) then RefreshTransferList(L);
    except on E: EAbort do ;
      on E: Exception do MessageDlg('ZIP-Packfehler: ' + E.Message, mtError, [mbOK], 0); end;
  finally
    Z.Free; Empty.Free; ProgressHandler.Free; Paths.Free;
    if Temp <> '' then System.SysUtils.DeleteFile(Temp);
  end;
end;

// Entpacken in einen privaten Arbeitsordner, danach normaler Kopierdialog.
procedure TFreePDF64_Form.ZipUnpackClick(Sender: TObject);
var L, R: TLMDShellList; D: TLMDShellFolder;
  Paths, Entries, Names: TStringList; Z: TZipFile; ProgressHandler: TZipProgressHandler;
  Root, Work, Dest, P, Raw, N, OutName: string;
  I, J, DoneCount, ConflictCount, FailedCount, Side: Integer;
  IsDir, Cancelled: Boolean; MovedItems: TArray<Boolean>;
  SourceFolder: TLMDShellFolder;
begin
  if Assigned(FZipViews[1]) or Assigned(FZipViews[2]) then Exit;
  if TransferUIActive then Exit;
  if FActiveListSide = 2 then begin L := LMDShellList2; R := LMDShellList1; D := LMDShellFolder1; SourceFolder := LMDShellFolder2; Side := 2; end
  else begin L := LMDShellList1; R := LMDShellList2; D := LMDShellFolder2; SourceFolder := LMDShellFolder1; Side := 1; end;
  ApplyMarkedSelection(L, SourceFolder, Side);
  if L.IsEditing or (L.SelCount = 0) or not Assigned(D.ActiveFolder) then Exit;
  if ZipFolder(L) or ZipFolder(R) then begin MessageDlg('Bitte Archive und ein normales Zielverzeichnis wählen.', mtWarning, [mbOK], 0); Exit; end;
  Paths := nil; Entries := nil; Names := nil;
  Z := nil; ProgressHandler := TZipProgressHandler.Create; Root := '';
  try
    Paths := TStringList.Create; Entries := TStringList.Create; Names := TStringList.Create;
    try
      if not CollectTransferPathsFast(L, Paths) then
        for I := 0 to L.SelCount - 1 do Paths.Add(L.SelectedItems[I].PathName);
      for P in Paths do
        if not FileExists(P) or not IsSupportedArchive(P) then
          raise Exception.Create('Bitte ausschließlich unterstützte Archive markieren.');
      if Paths.Count = 0 then Exit;
      Dest := D.ActiveFolder.PathName;
      if not InputQuery('Dateien entpacken', 'Zielverzeichnis:', Dest) then Exit;
      Dest := ExpandFileName(Dest);
      if not DirectoryExists(Dest) then raise Exception.Create('Zielverzeichnis nicht gefunden.');
      Root := ZipTempRoot; Z := TZipFile.Create;
      Names.CaseSensitive := False; Names.Sorted := True; Names.Duplicates := dupError;
      for J := 0 to Paths.Count - 1 do
      begin
        Work := TPath.Combine(Root, IntToStr(J)); ForceDirectories(Work);
        Names.Clear; Entries.Clear;
        RunArchiveProgress(Self, 'Entpacken', procedure
        var I: Integer; EntryPath: string; RArchive: TFreePDFReadArchive; AEntry: TReadArchiveEntry;
        begin
          if IsReadOnlyArchive(Paths[J]) then
          begin
            RArchive := TFreePDFReadArchive.Create(Paths[J]);
            try
              for I := 0 to RArchive.Count-1 do
              begin
                AEntry := RArchive[I];
                ReportArchiveProgress(AEntry.Name, I, RArchive.Count);
                N := ExcludeTrailingPathDelimiter(StringReplace(AEntry.Name, '/', '\', [rfReplaceAll]));
                if not SafeZipName(N) then raise Exception.Create('Unsicherer Archivpfad: ' + N);
                Names.Add(N);
                OutName := TPath.Combine(Work, N);
                if AEntry.Folder then ForceDirectories(OutName)
                else
                begin
                  ForceDirectories(ExtractFileDir(OutName));
                  RArchive.Extract(I, OutName,
                    procedure(Position, Total: Int64)
                    begin
                      ReportArchiveFileProgress(AEntry.Name, Position, Total);
                    end);
                end;
                ReportArchiveProgress(AEntry.Name, I+1, RArchive.Count);
              end;
            finally RArchive.Free; end;
            for EntryPath in TDirectory.GetFileSystemEntries(Work) do Entries.Add(EntryPath);
            Exit;
          end;
          Z.OnProgress := ProgressHandler.Progress;
          Z.Open(Paths[J], zmRead);
          for I := 0 to Z.FileCount - 1 do
          begin
            ReportArchiveProgress(Z.FileNames[I], I, Z.FileCount);
            Raw := StringReplace(Z.FileNames[I], '/', '\', [rfReplaceAll]);
            IsDir := (Raw <> '') and (Raw[Length(Raw)] = '\');
            N := ExcludeTrailingPathDelimiter(Raw);
            if not SafeZipName(N) then raise Exception.Create('Unsicherer ZIP-Pfad: ' + N);
            Names.Add(N);
            OutName := TPath.Combine(Work, N);
            if IsDir then ForceDirectories(OutName)
            else begin
              ForceDirectories(ExtractFileDir(OutName));
              if FileExists(OutName) or DirectoryExists(OutName) then raise Exception.Create('Mehrdeutiger ZIP-Eintrag: ' + N);
              ProgressHandler.CurrentName := Z.FileNames[I];
              Z.Extract(I, ExtractFileDir(OutName), False);
              if not FileExists(OutName) then raise Exception.Create('ZIP-Entpacken fehlgeschlagen: ' + N);
            end;
            ReportArchiveProgress(Z.FileNames[I], I + 1, Z.FileCount);
          end;
          Z.Close;
          for EntryPath in TDirectory.GetFileSystemEntries(Work) do Entries.Add(EntryPath);
        end);
        if Entries.Count > 0 then
        begin
          TransferBatch(Self, Entries, IncludeTrailingPathDelimiter(Dest), 'Kopieren', False, False,
            MovedItems, DoneCount, ConflictCount, FailedCount, Cancelled);
          if Cancelled or (FailedCount > 0) then Break;
        end;
      end;
    except on E: EAbort do ;
      on E: Exception do MessageDlg('Archiv-Entpackfehler: ' + E.Message, mtError, [mbOK], 0); end;
  finally
    Z.Free; ProgressHandler.Free; Names.Free; Entries.Free; Paths.Free; DeleteZipRoot(Root);
    RefreshTransferList(R); RefreshTransferList(L);
  end;
end;

procedure TFreePDF64_Form.ZipModify(CreateFolder: Boolean);
var V, Other: TFreePDFZipList; Paths: TStringList;
  Side, I: Integer; Archive, Entry, Name, Action, Prefix: string;
  Z: TZipFile; Raw, N: string; Exists: Boolean;
begin
  if TransferUIActive or not (FActiveListSide in [1,2]) then Exit;
  Side := FActiveListSide;
  V := FZipViews[Side];
  if not Assigned(V) then Exit;
  Archive := V.ArchivePath;
  if IsReadOnlyArchive(Archive) then begin ShowMessage('Dieses Archiv ist schreibgeschützt.'); Exit; end;
  Paths := TStringList.Create;
  try
    try
      Entry := '';
      if CreateFolder then
      begin
        Prefix := StringReplace(V.InnerPath, '/', '\', [rfReplaceAll]);
        Name := 'Neuer Ordner'; I := 2;
        Z := TZipFile.Create;
        try
          Z.Open(Archive, zmRead);
          repeat
            Exists := False;
            Entry := Prefix + Name;
            for Raw in Z.FileNames do
            begin
              N := ExcludeTrailingPathDelimiter(StringReplace(Raw, '/', '\', [rfReplaceAll]));
              if SameText(N, Entry) or SameText(Copy(N, 1, Length(Entry)+1), Entry+'\') then
              begin Exists := True; Break; end;
            end;
            if Exists then begin Name := 'Neuer Ordner (' + IntToStr(I) + ')'; Inc(I); end;
          until not Exists;
        finally Z.Free; end;
        if not UniInputQuery('Neuer Ordner', 'Ordnername:', Name, '', False, False, V.ListView) then Exit;
        if (Name <> Trim(Name)) or (Pos('/', Name) > 0) or (Pos('\', Name) > 0) or
           not SafeZipName(Name) then
          raise Exception.Create('Ungültiger Verzeichnisname.');
        Entry := Prefix + Name;
        Action := 'ZIP-Ordner erstellen';
      end
      else
      begin
        V.SelectedTransferPaths(Paths);
        if Paths.Count = 0 then Exit;
        if MessageDlg(Format('%d ausgewählte Einträge einschließlich Unterordner endgültig aus dem ZIP-Archiv löschen?', [Paths.Count]),
          mtWarning, [mbYes, mbNo], 0, mbYes) <> mrYes then Exit;
        Action := 'ZIP-Einträge löschen';
      end;
      RunArchiveProgress(Self, Action, procedure
      begin
        RewriteZipEntries(Paths, Archive, Entry);
      end);
      Other := FZipViews[3-Side];
      if Assigned(Other) and SameText(Other.ArchivePath, Archive) then
        Other.ReloadArchive;
      if CreateFolder then V.ReloadArchive(Name) else V.ReloadArchive;
    except
      on E: EAbort do ;
      on E: Exception do MessageDlg(E.Message, mtError, [mbOK], 0);
    end;
  finally
    Paths.Free;
    if FZipViews[Side] = V then
    begin
      FActiveListSide := Side;
      if V.ListView.CanFocus then V.ListView.SetFocus;
      ZipPathChanged(V);
    end;
  end;
end;

procedure TFreePDF64_Form.ZipCopyOut(AMove: Boolean);
var V: TFreePDFZipList; L: TLMDShellList; D: TLMDShellFolder;
  Totals: TTransferTotals;
  Paths: TStringList; Reader: TZipSelectionReader; Prepare: TTransferPrepare;
  Finish: TProc; FinishUI: TTransferFinishUI;
  PrepareEntry: TTransferPrepareEntry; ListChildren: TTransferListChildren;
  Root, Dest, Digest, ActionName, SourceSyncStamp: string;
  SourceSide, Index, DoneCount, ConflictCount, FailedCount: Integer;
  Cancelled, Changed: Boolean; MovedItems: TArray<Boolean>;
  ArchiveLock: THandle;
begin
  if TransferUIActive or not (FActiveListSide in [1,2]) then Exit;
  SourceSide := FActiveListSide;
  V := FZipViews[FActiveListSide];
  if not Assigned(V) then Exit;
  if AMove and IsReadOnlyArchive(V.ArchivePath) then
  begin ShowMessage('Dieses Archiv ist schreibgeschützt. Bitte F5 zum Kopieren verwenden.'); Exit; end;
  if Assigned(FZipViews[3-FActiveListSide]) then
  begin ZipCopyIn(AMove); Exit; end;
  if FActiveListSide = 1 then begin L := LMDShellList2; D := LMDShellFolder2; end
  else begin L := LMDShellList1; D := LMDShellFolder1; end;
  if not Assigned(D.ActiveFolder) then Exit;
  Dest := IncludeTrailingPathDelimiter(D.ActiveFolder.PathName);
  if not DirectoryExists(Dest) then Exit;
  Paths := TStringList.Create; Reader := nil; Root := ''; Index := 0; Totals := nil;
  DoneCount := 0; FailedCount := 0; Cancelled := False;
  try
  try
    Totals := TTransferTotals.Create;
    V.SelectedTransferPaths(Paths);
    if Paths.Count = 0 then Exit;
    if AMove then ActionName := 'Bewegen' else ActionName := 'Kopieren';
    if not ConfirmZipTransfer(ActionName + ' aus ' + UpperCase(Copy(ExtractFileExt(V.ArchivePath), 2, MaxInt)), TransferCountSummary(Paths, Totals),
      IncludeTrailingPathDelimiter(V.ArchivePath) + StringReplace(V.InnerPath, '/', '\', [rfReplaceAll]),
      Dest, False) then Exit;
    if AMove then Digest := ZipFileDigest(V.ArchivePath);
    Dest := IncludeTrailingPathDelimiter(ExpandFileName(Dest));
    if not DirectoryExists(Dest) then raise Exception.Create('Zielverzeichnis nicht gefunden.');
    // Alte Markierungsschluessel entfernen, bevor namensgleiche Dateien
    // im Ziel neu angelegt werden. Gueltige Zielmarkierungen bleiben erhalten.
    PruneMissingMarkedItems(L);
    Prepare := function(const Source: string): string
      begin
        if Root = '' then Root := ZipTempRoot;
        if Reader = nil then Reader := TZipSelectionReader.Create;
        Result := PrepareNextZipTransfer(Reader, Source, Root, Index, True);
      end;
    PrepareEntry := procedure(const Source: string)
      begin
        Reader.MaterializeEntry(Source);
      end;
    ListChildren := procedure(const Source: string; Names: TStrings)
      begin
        Reader.ListDeferredChildren(Source, Names);
      end;
    Finish := procedure
      begin
        try
          FreeAndNil(Reader);
        finally
          DeleteZipRoot(Root);
          Root := '';
        end;
      end;
    FinishUI := nil;
    if not AMove then
      FinishUI := procedure(Targets: TStrings)
        begin
          if Assigned(Targets) and (Targets.Count > 0) then
            RefreshZipCopyTarget(L, D, Dest, Targets);
        end;
    SourceSide := FActiveListSide;
    SourceSyncStamp := '';
    if not AMove then ReadZipSyncStamp(V.ArchivePath, SourceSyncStamp);
    BeginSearchShellGuard;
    try
      Changed := False;
      TransferBatch(Self, Paths, Dest, ActionName, False, False,
        MovedItems, DoneCount, ConflictCount, FailedCount, Cancelled, Prepare, Finish, FinishUI, @Changed, Totals,
        PrepareEntry, ListChildren);
      if not AMove then
        RememberZipSync(SourceSide, V.ArchivePath, SourceSyncStamp);
      if AMove then
      begin
        ArchiveLock := LockArchiveMutation;
        try
          if not Cancelled and (ConflictCount = 0) and (FailedCount = 0) and
             (DoneCount = Paths.Count) and (ZipFileDigest(V.ArchivePath) = Digest) then
          begin
            RewriteZipEntries(Paths, '', '');
            V.ReloadAfterTransfer;
          end
          else MessageDlg('Quelldateien bleiben im ZIP erhalten.', mtInformation, [mbOK], 0);
        finally UnlockArchiveMutation(ArchiveLock); end;
      end
      else if DoneCount > 0 then
        V.ClearTransferredSelection(Paths, MovedItems);
    finally
      EndSearchShellGuard;
      // F5 hat das Ziel bereits im Dialog aktualisiert. Nur F6 benoetigt
      // seinen bisherigen Abschluss nach der Aenderung des ZIP-Archivs.
      if AMove and (Changed or (DoneCount > 0) or (FailedCount > 0) or Cancelled) then
        RefreshTransferList(L);
    end;
  except
    on E: EAbort do ;
    on E: Exception do MessageDlg('ZIP-Kopieren: ' + E.Message, mtError, [mbOK], 0);
  end;
  finally
    if (FZipViews[SourceSide] = V) and (Screen.ActiveForm = Self) and
      V.ListView.CanFocus and not V.ListView.Focused then V.ListView.SetFocus;
    Totals.Free; Reader.Free; Paths.Free;
    if Root <> '' then DeleteZipRoot(Root);
  end;
end;

procedure TFreePDF64_Form.ZipCopyIn(AMove: Boolean);
var
  V, SourceView: TFreePDFZipList; L, R: TLMDShellList; Folder: TLMDShellFolder;
  Totals: TTransferTotals;
  Paths: TStringList; Dest, Summary, ActionName, SourcePath: string;
  Side, CursorIndex: Integer;
  Completed, ArchiveWritten, HasRemoved: Boolean;
  Rows: TArray<Integer>; Captions, MarkKeys: TArray<string>;
  CompletedItems: TArray<Boolean>;
  B: Boolean;
begin
  if TransferUIActive or not (FActiveListSide in [1,2]) then Exit;
  Side := FActiveListSide;
  V := FZipViews[3-Side];
  if not Assigned(V) then Exit;
  if IsReadOnlyArchive(V.ArchivePath) then begin ShowMessage('Dieses Archiv ist schreibgeschützt.'); Exit; end;
  if Side = 1 then begin L := LMDShellList1; R := LMDShellList2; Folder := LMDShellFolder1; end
  else begin L := LMDShellList2; R := LMDShellList1; Folder := LMDShellFolder2; end;
  SourceView := FZipViews[Side];
  if Assigned(SourceView) and IsReadOnlyArchive(SourceView.ArchivePath) then
  begin ShowMessage('Bitte zuerst in ein normales Verzeichnis kopieren.'); Exit; end;
  Dest := IncludeTrailingPathDelimiter(V.ArchivePath) + StringReplace(V.InnerPath, '/', '\', [rfReplaceAll]);
  Paths := TStringList.Create;
  Totals := nil;
  try
    Totals := TTransferTotals.Create;
    if Assigned(SourceView) then
    begin
      if SameText(SourceView.ArchivePath, V.ArchivePath) then
      begin MessageDlg('Kopieren innerhalb desselben Archivs ist noch nicht freigegeben.', mtInformation, [mbOK], 0); Exit; end;
      SourceView.SelectedTransferPaths(Paths);
      if Paths.Count = 0 then Exit;
      SourcePath := IncludeTrailingPathDelimiter(SourceView.ArchivePath) +
        StringReplace(SourceView.InnerPath, '/', '\', [rfReplaceAll]);
    end
    else
    begin
      CursorIndex := ListView_GetNextItem(L.Handle, -1, LVNI_FOCUSED);
      if not CollectPaneTransfer(L, Folder, Side, Paths, Rows, Captions, MarkKeys) then Exit;
      SourcePath := Folder.ActiveFolder.PathName;
      BeginDeleteSelection(L, Rows, CursorIndex);
    end;
    HasRemoved := False;
    try
      Summary := TransferCountSummary(Paths, Totals);
      if AMove then ActionName := 'Bewegen' else ActionName := 'Kopieren';
      if not ConfirmZipTransfer(ActionName + ' in ZIP', Summary, SourcePath, Dest, True) then Exit;
      Completed := CopySelectionIntoZip(Self, L, R, Dest, Paths,
        Assigned(SourceView), AMove, Totals, MarkKeys, ArchiveWritten, CompletedItems);
      if AMove then
        for B in CompletedItems do if B then begin HasRemoved := True; Break; end;
      if Assigned(SourceView) and AMove and Completed then SourceView.ReloadAfterTransfer;
    finally
      if not Assigned(SourceView) then
      begin
        FinishTransferCursor(L, Rows, Captions, CompletedItems, AMove, HasRemoved);
        if HasRemoved then RefreshTransferList(L);
      end
      else if (FZipViews[Side] = SourceView) and (Screen.ActiveForm = Self) and
        SourceView.ListView.CanFocus and not SourceView.ListView.Focused then
        SourceView.ListView.SetFocus;
    end;
    // Erst Fokus zurueckgeben, dann das inaktive Zielarchiv aktualisieren.
    // Bei Abbruch oder reinen Ueberspringungen kein Archiv-Reload.
    if ArchiveWritten then V.ReloadAfterTransfer;
  finally Totals.Free; Paths.Free; end;
end;

// Externe Dateipfade werden per OLE übernommen; die Dateioperation erfolgt
// erst nach Ende des OLE-Drops und nach Bestätigung durch den Anwender.
constructor TExplorerDropTarget.Create(AOwner: TFreePDF64_Form; ASide: Integer);
begin
  inherited Create;
  FOwner := AOwner;
  FSide := ASide;
end;

function TExplorerDropTarget.TargetPath(const Pt: TPoint): string;
var L: TLMDShellList; D: TLMDShellFolder; P: TPoint; Item: TListItem;
  Candidate: string;
begin
  Result := '';
  if not FOwner.FormLoaded or TransferUIActive or Assigned(FOwner.FExplorerDropPaths)
    or Assigned(FOwner.FZipViews[FSide]) then Exit;
  if FSide = 1 then begin L := FOwner.LMDShellList1; D := FOwner.LMDShellFolder1; end
  else begin L := FOwner.LMDShellList2; D := FOwner.LMDShellFolder2; end;
  if not L.Visible or not Assigned(D.ActiveFolder) then Exit;
  Result := D.ActiveFolder.PathName;
  if not DirectoryExists(Result) then begin Result := ''; Exit; end;
  P := L.ScreenToClient(Pt);
  Item := L.GetItemAt(P.X, P.Y);
  if Assigned(Item) then
  begin
    if Item.Caption = '..' then
      Candidate := ExtractFileDir(ExcludeTrailingPathDelimiter(Result))
    else Candidate := IncludeTrailingPathDelimiter(Result) + Item.Caption;
    if DirectoryExists(Candidate) then Result := Candidate;
  end;
end;

function TExplorerDropTarget.AllowedEffect(Keys, Effects: Longint;
  const Pt: TPoint): Longint;
begin
  Result := DROPEFFECT_NONE;
  if not FHasFiles or (TargetPath(Pt) = '') then Exit;
  if ((Keys and MK_SHIFT) <> 0) and ((Keys and MK_CONTROL) = 0) then
  begin
    if (Effects and DROPEFFECT_MOVE) <> 0 then Result := DROPEFFECT_MOVE;
  end
  else if (Effects and DROPEFFECT_COPY) <> 0 then Result := DROPEFFECT_COPY;
end;

function TExplorerDropTarget.DragEnter(const dataObj: IDataObject;
  grfKeyState: Longint; pt: TPoint; var dwEffect: Longint): HResult;
var Fmt: TFormatEtc;
begin
  FillChar(Fmt, SizeOf(Fmt), 0);
  Fmt.cfFormat := CF_HDROP; Fmt.dwAspect := DVASPECT_CONTENT;
  Fmt.lindex := -1; Fmt.tymed := TYMED_HGLOBAL;
  FHasFiles := Assigned(dataObj) and (dataObj.QueryGetData(Fmt) = S_OK);
  dwEffect := AllowedEffect(grfKeyState, dwEffect, pt);
  Result := S_OK;
end;

function TExplorerDropTarget.DragOver(grfKeyState: Longint; pt: TPoint;
  var dwEffect: Longint): HResult;
begin
  dwEffect := AllowedEffect(grfKeyState, dwEffect, pt);
  Result := S_OK;
end;

function TExplorerDropTarget.DragLeave: HResult;
begin
  FHasFiles := False;
  Result := S_OK;
end;

function TExplorerDropTarget.Drop(const dataObj: IDataObject;
  grfKeyState: Longint; pt: TPoint; var dwEffect: Longint): HResult;
var Fmt: TFormatEtc; Medium: TStgMedium; Paths: TStringList;
  I, Count, N: UINT; P, Dest: string; Effect: Longint;
begin
  Effect := AllowedEffect(grfKeyState, dwEffect, pt);
  // Die Quelle darf keine eigene Löschoperation auslösen: wir bewegen selbst.
  dwEffect := DROPEFFECT_NONE;
  Result := S_OK;
  if Effect = DROPEFFECT_NONE then Exit;
  Dest := TargetPath(pt);
  FHasFiles := False;
  if Dest = '' then Exit;
  FillChar(Fmt, SizeOf(Fmt), 0);
  Fmt.cfFormat := CF_HDROP; Fmt.dwAspect := DVASPECT_CONTENT;
  Fmt.lindex := -1; Fmt.tymed := TYMED_HGLOBAL;
  if dataObj.GetData(Fmt, Medium) <> S_OK then Exit;
  Paths := nil;
  try
    Paths := TStringList.Create;
    Count := DragQueryFile(HDROP(Medium.hGlobal), $FFFFFFFF, nil, 0);
    if Count = 0 then Exit;
    for I := 0 to Count - 1 do
    begin
      N := DragQueryFile(HDROP(Medium.hGlobal), I, nil, 0);
      if N = 0 then Exit;
      SetLength(P, N + 1);
      if DragQueryFile(HDROP(Medium.hGlobal), I, PChar(P), N + 1) <> N then Exit;
      SetLength(P, N);
      Paths.Add(P);
    end;
    FOwner.FExplorerDropDest := Dest;
    FOwner.FExplorerDropMove := Effect = DROPEFFECT_MOVE;
    FOwner.FExplorerDropPaths := Paths;
    Paths := nil;
    if not PostMessage(FOwner.Handle, WM_APP + 177, 0, 0) then
      FreeAndNil(FOwner.FExplorerDropPaths);
  finally
    Paths.Free;
    ReleaseStgMedium(Medium);
  end;
end;

procedure TFreePDF64_Form.InitExplorerDrop;
var I: Integer; H: HWND; Target: IDropTarget;
begin
  FExplorerOle := Succeeded(OleInitialize(nil));
  if not FExplorerOle then Exit;
  for I := 1 to 2 do
  begin
    if I = 1 then H := LMDShellList1.Handle else H := LMDShellList2.Handle;
    Target := TExplorerDropTarget.Create(Self, I);
    if Succeeded(RegisterDragDrop(H, Target)) then FExplorerDropHandles[I] := H;
  end;
end;

procedure TFreePDF64_Form.DoneExplorerDrop;
var I: Integer;
begin
  for I := 1 to 2 do
    if FExplorerDropHandles[I] <> 0 then
    begin
      RevokeDragDrop(FExplorerDropHandles[I]);
      FExplorerDropHandles[I] := 0;
    end;
  FreeAndNil(FExplorerDropPaths);
  if FExplorerOle then begin OleUninitialize; FExplorerOle := False; end;
end;

procedure TFreePDF64_Form.WMExplorerDrop(var Msg: TMessage);
var Totals: TTransferTotals; Paths: TStringList; Dest, P, ActionName, SourcePath: string; MoveFiles, Cancelled: Boolean;
  I, DoneCount, ConflictCount, FailedCount: Integer; MovedItems: TArray<Boolean>;
begin
  Paths := FExplorerDropPaths;
  if not Assigned(Paths) then Exit;
  Totals := nil;
  try
    if TransferUIActive or (Paths.Count = 0) then Exit;
    Dest := IncludeTrailingPathDelimiter(ExpandFileName(FExplorerDropDest));
    MoveFiles := FExplorerDropMove;
    if not DirectoryExists(Dest) then Exit;
    for I := 0 to Paths.Count - 1 do
    begin
      P := ExpandFileName(Paths[I]);
      if not FileExists(P) and not DirectoryExists(P) then Exit;
      if SameText(IncludeTrailingPathDelimiter(ExtractFileDir(P)), Dest) or
         SameText(Copy(Dest, 1, Length(IncludeTrailingPathDelimiter(P))),
           IncludeTrailingPathDelimiter(P)) then Exit;
    end;
    if MoveFiles then ActionName := 'Bewegen' else ActionName := 'Kopieren';
    SourcePath := ExtractFileDir(Paths[0]);
    for I := 1 to Paths.Count - 1 do
      if not SameText(SourcePath, ExtractFileDir(Paths[I])) then
      begin SourcePath := 'Mehrere Quellverzeichnisse'; Break; end;
    Totals := TTransferTotals.Create;
    if not ConfirmZipTransfer(ActionName, TransferCountSummary(Paths, Totals), SourcePath, Dest, True) then Exit;
    BeginSearchShellGuard;
    try
      TransferBatch(Self, Paths, Dest, ActionName, MoveFiles, False,
        MovedItems, DoneCount, ConflictCount, FailedCount, Cancelled, nil, nil, nil, nil, Totals);
    finally
      EndSearchShellGuard;
      RefreshSearchTransfer(Dest, Paths, MoveFiles);
    end;
  finally
    Totals.Free;
    FreeAndNil(FExplorerDropPaths);
  end;
end;

// Interne Drag-and-Drop-Transfers benutzen ausschließlich die F5/F6-Dialoge.
function TFreePDF64_Form.TransferDragSide(AControl: TObject): Integer;
var I: Integer;
begin
  Result := 0;
  for I := 1 to 2 do
    if Assigned(FZipViews[I]) then
    begin
      if AControl = FZipViews[I].ListView then Exit(I);
    end
    else if ((I = 1) and (AControl = LMDShellList1)) or
            ((I = 2) and (AControl = LMDShellList2)) then Exit(I);
end;

function TFileDragSource.QueryContinueDrag(fEscapePressed: BOOL;
  grfKeyState: Longint): HResult;
begin
  if fEscapePressed then Exit(DRAGDROP_S_CANCEL);
  if (grfKeyState and MK_LBUTTON) = 0 then Exit(DRAGDROP_S_DROP);
  Result := S_OK;
end;

function TFileDragSource.GiveFeedback(dwEffect: Longint): HResult;
begin
  Result := DRAGDROP_S_USEDEFAULTCURSORS;
end;

function TFreePDF64_Form.TryShellDrag(AList: TLMDShellList; ASide: Integer;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer): Boolean;
var Folder: TLMDShellFolder; Item: TListItem; P: TPoint;
  Base, Key, Name: string; Files: TStringList; I: Integer;
  Data: IDataObject; Source: IDropSource; Effect: Longint;
begin
  Result := False;
  if not FExplorerOle or TransferUIActive or (Button <> mbLeft) or
     (ssCtrl in Shift) or (ssShift in Shift) or (ssDouble in Shift) or
     AList.IsEditing or Assigned(FZipViews[1]) or Assigned(FZipViews[2]) then Exit;
  if ASide = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;
  if not Assigned(Folder.ActiveFolder) then Exit;
  Base := Folder.ActiveFolder.PathName;
  if not DirectoryExists(Base) then Exit;
  Item := AList.GetItemAt(X, Y);
  if not Assigned(Item) or (Item.Caption = '..') then Exit;
  Name := Item.Caption;
  Key := MarkedItemKey(Folder, AList, Item.Index);
  Files := TStringList.Create;
  try
    if Assigned(FMarkedPaths[ASide]) and FMarkedPaths[ASide].ContainsKey(Key) then
      for I := 0 to AList.Items.Count - 1 do
      begin
        Key := MarkedItemKey(Folder, AList, I);
        if (Key <> '') and FMarkedPaths[ASide].ContainsKey(Key) then
          Files.Add(AList.Items[I].Caption);
      end;
    if Files.Count = 0 then Files.Add(Name);
    P := AList.ClientToScreen(Point(X, Y));
    if not Winapi.Windows.DragDetect(AList.Handle, P) then Exit;
    Result := True;
    FActiveListSide := ASide;
    try
      Data := GetFileListDataObject(Base, Files);
      if not Assigned(Data) then Exit;
      Source := TFileDragSource.Create;
      Effect := DROPEFFECT_NONE;
      // Nur Kopieren anbieten: externe Ziele dürfen keine Originale entfernen.
      DoDragDrop(Data, Source, DROPEFFECT_COPY, Effect);
    except
      on E: Exception do MessageDlg('Drag & Drop: ' + E.Message, mtError, [mbOK], 0);
    end;
  finally
    Files.Free;
  end;
end;

procedure TFreePDF64_Form.TransferDragMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var Item: TListItem; Side: Integer;
begin
  if (Button <> mbLeft) or TransferUIActive or
     (ssCtrl in Shift) or (ssShift in Shift) or (ssDouble in Shift) then Exit;
  Side := TransferDragSide(Sender);
  if Side = 0 then Exit;
  if Assigned(FZipViews[Side]) then
    Item := FZipViews[Side].ListView.GetItemAt(X, Y)
  else if Side = 1 then
  begin
    if LMDShellList1.IsEditing then Exit;
    Item := LMDShellList1.GetItemAt(X, Y);
  end
  else
  begin
    if LMDShellList2.IsEditing then Exit;
    Item := LMDShellList2.GetItemAt(X, Y);
  end;
  if not Assigned(Item) or (Item.Caption = '..') then Exit;
  if FExplorerOle and not Assigned(FZipViews[1]) and not Assigned(FZipViews[2]) then Exit;
  // VCL wartet auf die normale Ziehschwelle; ein einfacher Klick bleibt ein Klick.
  TControl(Sender).BeginDrag(False);
end;

// Zielordner anhand der sichtbaren Zeile ermitteln; ZIP-Transfers bleiben separat.
function TFreePDF64_Form.TransferDragTarget(Sender, Source: TObject;
  X, Y: Integer): string;
var Src, Dst: Integer; L: TLMDShellList; D: TLMDShellFolder;
  Item: TListItem; Base, P: string;
begin
  Result := '';
  Src := TransferDragSide(Source);
  Dst := TransferDragSide(Sender);
  if TransferUIActive or (Src = 0) or (Dst = 0) then Exit;
  if Assigned(FZipViews[Src]) or Assigned(FZipViews[Dst]) then Exit;
  if Dst = 1 then begin L := LMDShellList1; D := LMDShellFolder1; end
  else begin L := LMDShellList2; D := LMDShellFolder2; end;
  if not Assigned(D.ActiveFolder) then Exit;
  Base := D.ActiveFolder.PathName;
  if not DirectoryExists(Base) then Exit;
  Item := L.GetItemAt(X, Y);
  if Assigned(Item) then
  begin
    if Item.Caption = '..' then
      P := ExtractFileDir(ExcludeTrailingPathDelimiter(Base))
    else P := IncludeTrailingPathDelimiter(Base) + Item.Caption;
    if DirectoryExists(P) then
    begin
      if (Src = Dst) and Item.Selected then Exit;
      Exit(P);
    end;
  end;
  if Src <> Dst then Result := Base;
end;

procedure TFreePDF64_Form.TransferDragOver(Sender, Source: TObject;
  X, Y: Integer; State: TDragState; var Accept: Boolean);
var Src, Dst: Integer;
begin
  Src := TransferDragSide(Source);
  Dst := TransferDragSide(Sender);
  Accept := False;
  if TransferUIActive or (Src = 0) or (Dst = 0) then Exit;
  if Assigned(FZipViews[Dst]) and IsReadOnlyArchive(FZipViews[Dst].ArchivePath) then Exit;
  if Assigned(FZipViews[Src]) and IsReadOnlyArchive(FZipViews[Src].ArchivePath) and
     (Assigned(FZipViews[Dst]) or ((GetKeyState(VK_SHIFT) < 0) and (GetKeyState(VK_CONTROL) >= 0))) then Exit;
  if Assigned(FZipViews[Src]) or Assigned(FZipViews[Dst]) then
    Accept := Dst = 3 - Src
  else Accept := TransferDragTarget(Sender, Source, X, Y) <> '';
end;

procedure TFreePDF64_Form.TransferDragDrop(Sender, Source: TObject;
  X, Y: Integer);
var Src, Dst: Integer; MoveFiles: Boolean; C: TWinControl;
  L, R: TLMDShellList; SD, DD: TLMDShellFolder;
  Dest: string;
begin
  Src := TransferDragSide(Source);
  Dst := TransferDragSide(Sender);
  if TransferUIActive or (Src = 0) or (Dst = 0) then Exit;
  if not (Source is TWinControl) then Exit;
  C := TWinControl(Source);
  if not C.CanFocus then Exit;
  MoveFiles := (GetKeyState(VK_SHIFT) < 0) and (GetKeyState(VK_CONTROL) >= 0);
  if Assigned(FZipViews[Src]) or Assigned(FZipViews[Dst]) then
  begin
    if Dst <> 3 - Src then Exit;
    C.SetFocus;
    FActiveListSide := Src;
    if MoveFiles then Bewegen1Click(Self) else Kopieren1Click(Self);
    Exit;
  end;
  Dest := TransferDragTarget(Sender, Source, X, Y);
  if Dest = '' then Exit;
  if Src = 1 then begin L := LMDShellList1; SD := LMDShellFolder1; end
  else begin L := LMDShellList2; SD := LMDShellFolder2; end;
  if Dst = 1 then begin R := LMDShellList1; DD := LMDShellFolder1; end
  else begin R := LMDShellList2; DD := LMDShellFolder2; end;
  C.SetFocus;
  FActiveListSide := Src;
  TransferMainSelection(L, R, SD, DD, MoveFiles, Dest);
end;

procedure TFreePDF64_Form.Kopieren1Click(Sender: TObject);
begin
  ExecutePaneTransfer(False);
end;

function ComputerName: String;
var
  Size: DWORD;
begin
  Size := MAX_COMPUTERNAME_LENGTH + 1;
  SetLength(Result, Size);
  if GetComputerName(PChar(Result), Size) then
    SetLength(Result, Size)
  else
    Result := '';
end;

function GetCurrentUserName: string;
var
  Buffer: array[0..255] of Char;
  Size: DWORD;
begin
  Size := Length(Buffer);
  if GetUserName(Buffer, Size) then
    Result := Buffer
  else
    Result := '';
end;

function FPGetDefaultPrinter(Name: PWideChar; var CharCount: DWORD): BOOL; stdcall;
  external 'winspool.drv' name 'GetDefaultPrinterW';

procedure TFreePDF64_Form.UpdatePrinterStatus(RefreshPrinter: Boolean);
var CharCount: DWORD; S, Name: string; Buffer: array[0..1023] of WideChar;
begin
  if (csDestroying in ComponentState) or not Assigned(StatusBar1) or
     (StatusBar1.Panels.Count = 0) then Exit;
  if RefreshPrinter or not FPrinterStatusKnown then
  begin
    Name := 'kein Standarddrucker';
    CharCount := Length(Buffer);
    if FPGetDefaultPrinter(PWideChar(@Buffer[0]), CharCount) then
      Name := string(PWideChar(@Buffer[0]));
    if FPrinterStatusKnown and (Name <> FPrinterStatusName) then
      try
        Printer.PrinterIndex := -1;
      except
        // Kein Druckerdienst: Status bleibt trotzdem aktuell.
      end;
    FPrinterStatusName := Name;
    FPrinterStatusKnown := True;
  end;
  S := 'Standarddrucker: ' + FPrinterStatusName +
    ' | Erstellte Dateien (seit Nullstellung): ' + IntToStr(Counter);
  if StatusBar1.Panels[0].Text <> S then StatusBar1.Panels[0].Text := S;
end;

// Druckerwechsel werden ereignisgesteuert verarbeitet, nicht beim Fokuswechsel.
procedure TFreePDF64_Form.WMSettingChange(var Message: TMessage);
begin
  GExplorerSystemFilesKnown := False;
  UpdatePrinterStatus(True);
end;

// Nicht jeder Windows-Aufruf zum Wiederherstellen sendet SC_RESTORE.
// WM_SIZE erfasst zusätzlich direkte Wiederherstellungen (z. B. Win+D).
procedure TFreePDF64_Form.WMSize(var Message: TWMSize);
var
  WasMinimized, Cloaked: Boolean;
  Wnd: HWND;
begin
  if Message.SizeType = SIZE_MINIMIZED then
  begin
    FMainWasMinimized := True;
    inherited;
    Exit;
  end;
  if (Message.SizeType <> SIZE_RESTORED) and
     (Message.SizeType <> SIZE_MAXIMIZED) then
  begin
    inherited;
    Exit;
  end;
  WasMinimized := FMainWasMinimized;
  FMainWasMinimized := False;
  if FormLoaded and WasMinimized and not FRestoringMainWindow and
     Visible and not TrayIcon1.Visible then
  begin
    BeginMainRestore(True, Wnd, Cloaked);
    try
      inherited;
      PaintRestoredMainWindow(Cloaked);
    finally
      EndMainRestore(Wnd, Cloaked);
    end;
  end
  else
    inherited;
end;

// Minimieren in Tray oder Taskleiste; die native Taskleisten-Wiederherstellung
// bereits vor dem ersten Zeichnen puffern.
procedure TFreePDF64_Form.WMSysCommand(var Message: TWMSysCommand);
var
  Wnd: HWND;
  Cloaked: Boolean;
begin
  if ((Message.CmdType and $FFF0) = SC_RESTORE) and FormLoaded and
     IsIconic(Handle) and not FRestoringMainWindow then
  begin
    BeginMainRestore(True, Wnd, Cloaked);
    try
      inherited;
      PaintRestoredMainWindow(Cloaked);
    finally
      EndMainRestore(Wnd, Cloaked);
    end;
    if Visible and not IsIconic(Handle) then
    begin
      BringToFront;
      SetForegroundWindow(Handle);
    end;
    Exit;
  end;

  // Fenster wurde minimiert
  if Message.CmdType and $FFF0 = SC_MINIMIZE then
  begin
    HideStartBox;
    if FreePDF64_Form.Visible then
    begin
      if Systray_Taskleiste.Checked then
      begin
        FreePDF64_Form.Visible := False;
        TrayIcon1.Visible := True;
      end
      else
        FreePDF64_Form.WindowState := wsMinimized;
    end;
  end
  else
    inherited;
end;

// Verhindert Medien-Fehlerdialoge ausschliesslich im Hintergrundthread.
function FPSetThreadErrorMode(NewMode: DWORD; OldMode: PDWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'SetThreadErrorMode';

constructor TDriveSpaceJob.Create(const Root: string);
begin
  inherited Create;
  FRoot := Root;
end;

procedure TDriveSpaceJob.Execute;
var Volume: array[0..MAX_PATH] of Char;
    Serial, MaxLen, Flags, OldMode: DWORD;
    TotalFree: Int64;
    ModeChanged: Boolean;
begin
  OldMode := 0;
  ModeChanged := FPSetThreadErrorMode(SEM_FAILCRITICALERRORS, @OldMode);
  try
    try
      if GetDriveType(PChar(FRoot + '\')) = DRIVE_FIXED then
      begin
        FillChar(Volume, SizeOf(Volume), 0);
        if GetVolumeInformation(PChar(FRoot + '\'), Volume, Length(Volume),
          @Serial, MaxLen, Flags, nil, 0) then
          FVolumeName := string(PChar(@Volume[0]));
        FHaveSpace := GetDiskFreeSpaceEx(PChar(FRoot + '\'), FFreeBytes, FTotalBytes, @TotalFree);
      end;
    except
      FHaveSpace := False;
    end;
  finally
    if ModeChanged then FPSetThreadErrorMode(OldMode, nil);
    InterlockedExchange(FDone, 1);
  end;
end;

function TDriveSpaceJob.TryRead(out VolumeName: string; out FreeBytes, TotalBytes: Int64;
  out HaveSpace: Boolean): Boolean;
begin
  Result := InterlockedCompareExchange(FDone, 0, 0) <> 0;
  if not Result then Exit;
  VolumeName := FVolumeName;
  FreeBytes := FFreeBytes;
  TotalBytes := FTotalBytes;
  HaveSpace := FHaveSpace;
end;

function NewDriveSpaceJob(const Root: string): IDriveSpaceJob;
var Job: IDriveSpaceJob; Worker: TThread;
begin
  Job := TDriveSpaceJob.Create(Root);
  Worker := TThread.CreateAnonymousThread(
    procedure
    begin
      Job.Execute;
    end);
  Worker.Start;
  Result := Job;
end;

constructor TDriveLabelJob.Create(Index: Integer);
begin
  inherited Create;
  FIndex := Index;
end;

procedure TDriveLabelJob.Execute;
var Root: string; DriveKind, OldMode, Serial, MaxLen, Flags: DWORD;
    Volume: array[0..MAX_PATH] of Char;
    R: TRegistry; ModeChanged: Boolean;
begin
  OldMode := 0;
  ModeChanged := FPSetThreadErrorMode(SEM_FAILCRITICALERRORS, @OldMode);
  try
    try
      Root := Char(Ord('A') + FIndex) + ':\';
      DriveKind := GetDriveType(PChar(Root));
      case DriveKind of
        DRIVE_FIXED: FName := 'Lokaler Datenträger';
        DRIVE_REMOVABLE: FName := 'Wechseldatenträger';
        DRIVE_CDROM: FName := 'CD/DVD-Laufwerk';
        DRIVE_REMOTE: FName := 'Netzlaufwerk';
        DRIVE_RAMDISK: FName := 'RAM-Laufwerk';
      end;
      // Gespeicherte Netzwerkfreigabe auch ohne erreichbaren Server lesen.
      R := TRegistry.Create(KEY_READ);
      try
        R.RootKey := HKEY_CURRENT_USER;
        if R.OpenKeyReadOnly('Network\' + Char(Ord('A') + FIndex)) and
           R.ValueExists('RemotePath') then
          FName := R.ReadString('RemotePath');
      finally
        R.Free;
      end;
      // Nur tatsaechlich verbundene Datentraeger abfragen.
      if ((GetLogicalDrives and (DWORD(1) shl FIndex)) <> 0) and
         not ((DriveKind = DRIVE_REMOTE) and (Copy(FName, 1, 2) = '\\')) then
      begin
        FillChar(Volume, SizeOf(Volume), 0);
        if GetVolumeInformation(PChar(Root), Volume, Length(Volume),
          @Serial, MaxLen, Flags, nil, 0) and (Volume[0] <> #0) then
          FName := string(PChar(@Volume[0]));
      end;
    except
      // Bereits ermittelter Typ/Name bleibt als Rueckfall erhalten.
    end;
  finally
    if ModeChanged then FPSetThreadErrorMode(OldMode, nil);
    InterlockedExchange(FDone, 1);
  end;
end;

function TDriveLabelJob.TryRead(out Name: string): Boolean;
begin
  Result := InterlockedCompareExchange(FDone, 0, 0) <> 0;
  if Result then Name := FName;
end;

function NewDriveLabelJob(Index: Integer): IDriveLabelJob;
var Job: IDriveLabelJob; Worker: TThread;
begin
  Job := TDriveLabelJob.Create(Index);
  Worker := TThread.CreateAnonymousThread(
    procedure
    begin
      Job.Execute;
    end);
  Worker.Start;
  Result := Job;
end;

procedure TFreePDF64_Form.RefreshDriveLabels(Mask: DWORD; Refresh: Boolean);
var I: Integer; NowTick: UInt64; Name: string;
begin
  NowTick := GetTickCount64;
  for I := 0 to 25 do
  begin
    if (Mask and (DWORD(1) shl I)) = 0 then
    begin
      FDriveLabelJobs[I] := nil;
      FDriveLabels[I] := '';
      FDriveLabelTicks[I] := 0;
      FDriveSpaceJobs[I] := nil;
      FDriveSpaceText[I] := '';
      FDriveSpaceTicks[I] := 0;
      Continue;
    end;
    if Assigned(FDriveLabelJobs[I]) and FDriveLabelJobs[I].TryRead(Name) then
    begin
      FDriveLabels[I] := Name;
      FDriveLabelJobs[I] := nil;
    end;
    if not Assigned(FDriveLabelJobs[I]) and
       (((FDriveLabelTicks[I] = 0) and
         (Refresh or (GetDriveType(PChar(Char(Ord('A') + I) + ':\')) = DRIVE_FIXED))) or
        (Refresh and (NowTick - FDriveLabelTicks[I] >= 30000))) then
    begin
      FDriveLabelTicks[I] := NowTick;
      try
        FDriveLabelJobs[I] := NewDriveLabelJob(I);
      except
        // Kein synchroner Zugriff als Ersatz.
      end;
    end;
  end;
end;

function TFreePDF64_Form.DriveChoiceCaption(Index: Integer): string;
begin
  if Index = 26 then Exit('Netzwerk');
  Result := Char(Ord('A') + Index) + ':';
  if FDriveLabels[Index] <> '' then Result := Result + '  ' + FDriveLabels[Index];
  if (FDriveOfflineMask and (DWORD(1) shl Index)) <> 0 then
    Result := Result + '  (nicht erreichbar)';
end;

// Keine Formularreferenz im Worker: auch beim Beenden darf eine SMB-Abfrage laufen.
procedure StartDriveProbe(Index: Integer);
var
  Worker: TThread;
begin
  if InterlockedCompareExchange(GDriveProbeBusy[Index], 1, 0) <> 0 then Exit;
  try
    Worker := TThread.CreateAnonymousThread(
      procedure
      var
        Root: string;
        Attr: DWORD;
      begin
        try
          Root := Char(Ord('A') + Index) + ':\';
          Attr := GetFileAttributes(PChar(Root));
          if Attr = INVALID_FILE_ATTRIBUTES then
            InterlockedExchange(GDriveProbeState[Index], 2)
          else
            InterlockedExchange(GDriveProbeState[Index], 1);
        finally
          InterlockedExchange(GDriveProbeBusy[Index], 0);
        end;
      end);
    Worker.Start;
  except
    InterlockedExchange(GDriveProbeBusy[Index], 0);
  end;
end;

// Gespeicherte Netzlaufwerke auch ohne aktuelle Laufwerkszuordnung anzeigen.
function TFreePDF64_Form.DriveBarMask: DWORD;
var
  R: TRegistry;
  I: Integer;
  Logical: DWORD;
begin
  Logical := GetLogicalDrives;
  Result := Logical;
  R := TRegistry.Create(KEY_READ);
  try
    R.RootKey := HKEY_CURRENT_USER;
    for I := 0 to 25 do
      if R.KeyExists('Network\' + Char(Ord('A') + I)) then
        Result := Result or (DWORD(1) shl I);
  finally
    R.Free;
  end;
  FDriveOfflineMask := Result and not Logical;
end;

// Nur die aktive Liste soll eine Auswahl besitzen. Mehrfachauswahl bleibt erlaubt.
procedure TFreePDF64_Form.NormalizeDriveSelection;
var
  A, B: TLMDShellList;
  I, Side, SelectedCount, SelectedIndex, CursorIndex: Integer;
  State: TLVItem;
begin
  if FDriveSelectionBusy or not FormLoaded or (Screen.ActiveForm <> Self) or TransferUIActive or
     SearchShellGuardActive or (FRefreshDepth <> 0) or
     FFolderChangeActive1 or FFolderChangeActive2 then Exit;
  if FActiveListSide = 2 then begin A := LMDShellList2; B := LMDShellList1; end
  else begin A := LMDShellList1; B := LMDShellList2; end;
  if A.IsEditing or B.IsEditing then Exit;
  Side := 1;
  if A = LMDShellList2 then Side := 2;
  if (GetAsyncKeyState(VK_LBUTTON) < 0) or (GetAsyncKeyState(VK_RBUTTON) < 0) then Exit;
  FDriveSelectionBusy := True;
  try
    // Nur native ListView-Indizes lesen, keine virtuellen ListItems
    // oder Shell-Objekte für jede einzelne Datei materialisieren.
    SelectedCount := Integer(SendMessage(B.Handle, LVM_GETSELECTEDCOUNT, 0, 0));
    if SelectedCount > 0 then
    begin
      CursorIndex := ListView_GetNextItem(B.Handle, -1, LVNI_FOCUSED);
      SelectedIndex := ListView_GetNextItem(B.Handle, -1, LVNI_SELECTED);
      State := Default(TLVItem);
      State.stateMask := LVIS_SELECTED;
      if (SelectedCount = 1) and (SelectedIndex >= 0) then
        SendMessage(B.Handle, LVM_SETITEMSTATE, WPARAM(SelectedIndex), LPARAM(@State))
      else
        SendMessage(B.Handle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
      if CursorIndex < 0 then
      begin
        CursorIndex := SelectedIndex;
        if CursorIndex >= 0 then
        begin
          State.stateMask := LVIS_FOCUSED;
          State.state := LVIS_FOCUSED;
          SendMessage(B.Handle, LVM_SETITEMSTATE, WPARAM(CursorIndex), LPARAM(@State));
        end;
      end;
      if FPaneTabFocusSwitch then
      begin
        if CursorIndex >= 0 then
          SendMessage(B.Handle, LVM_REDRAWITEMS, WPARAM(CursorIndex), CursorIndex);
      end
      else
        InvalidateRect(B.Handle, nil, False);
    end;
    FDriveMulti[3-Side] := False;
    SelectedCount := Integer(SendMessage(A.Handle, LVM_GETSELECTEDCOUNT, 0, 0));
    if SelectedCount <= 1 then FDriveMulti[Side] := False;
    if (SelectedCount > 1) and not FDriveMulti[Side] then
    begin
      CursorIndex := ListView_GetNextItem(A.Handle, -1, LVNI_FOCUSED);
      if (CursorIndex < 0) or
         ((ListView_GetItemState(A.Handle, CursorIndex, LVIS_SELECTED) and LVIS_SELECTED) = 0) then
        CursorIndex := ListView_GetNextItem(A.Handle, -1, LVNI_SELECTED);
      State := Default(TLVItem);
      State.stateMask := LVIS_SELECTED;
      SendMessage(A.Handle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
      if CursorIndex >= 0 then
      begin
        State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
        State.state := State.stateMask;
        SendMessage(A.Handle, LVM_SETITEMSTATE, WPARAM(CursorIndex), LPARAM(@State));
        SelectedCount := 1;
      end
      else
        SelectedCount := 0;
    end;
    if (SelectedCount = 0) and (A.Items.Count > 0) then
    begin
      // Beim Fensterwechsel die bisherige Cursorposition wieder auswählen.
      CursorIndex := ListView_GetNextItem(A.Handle, -1, LVNI_FOCUSED);
      if CursorIndex < 0 then
      begin
        CursorIndex := 0;
        // Nur wenn noch gar kein Cursor existiert, den Elternordner suchen.
        for I := 0 to A.Items.Count - 1 do
          if A.Items[I].Caption = '..' then
          begin
            CursorIndex := I;
            Break;
          end;
      end;
      State := Default(TLVItem);
      State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
      State.state := State.stateMask;
      SendMessage(A.Handle, LVM_SETITEMSTATE, WPARAM(CursorIndex), LPARAM(@State));
    end;
  finally
    FDriveSelectionBusy := False;
  end;
end;

// Shell-Kontextmenü des Laufwerks, nicht das Menü der aktuellen Dateiliste.
procedure TFreePDF64_Form.DriveBarMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
  Root: string;
  Desktop, ParentFolder: IShellFolder;
  Pidl, Child: PItemIDList;
  Eaten, Attr: ULONG;
  Menu: IContextMenu;
  Popup: HMENU;
  Cmd: UINT;
  Info: TCMInvokeCommandInfo;
  Pt: TPoint;
begin
  if Button <> mbRight then Exit;
  Index := TSpeedButton(Sender).Tag mod 100;
  if not (Index in [0..25]) then Exit;
  Root := Char(Ord('A') + Index) + ':\';
  Pt := TSpeedButton(Sender).ClientToScreen(Point(X, Y));
  Pidl := nil;
  FDriveMenuActive := True;
  try
    if Failed(SHGetDesktopFolder(Desktop)) then Exit;
    Eaten := 0;
    Attr := 0;
    if Failed(Desktop.ParseDisplayName(Handle, nil, PChar(Root), Eaten, Pidl, Attr)) then Exit;
    if Failed(SHBindToParent(Pidl, IID_IShellFolder, Pointer(ParentFolder), Child)) then Exit;
    if Failed(ParentFolder.GetUIObjectOf(Handle, 1, Child, IID_IContextMenu, nil, Pointer(Menu))) then Exit;
    Popup := CreatePopupMenu;
    if Popup = 0 then Exit;
    try
      if Failed(Menu.QueryContextMenu(Popup, 0, 1, $7FFF, CMF_NORMAL)) then Exit;
      Cmd := UINT(TrackPopupMenu(Popup, TPM_RETURNCMD or TPM_RIGHTBUTTON,
        Pt.X, Pt.Y, 0, Handle, nil));
      if Cmd <> 0 then
      begin
        FillChar(Info, SizeOf(Info), 0);
        Info.cbSize := SizeOf(Info);
        Info.hwnd := Handle;
        Info.lpVerb := PAnsiChar(NativeUInt(Cmd - 1));
        Info.nShow := SW_SHOWNORMAL;
        Menu.InvokeCommand(Info);
      end;
    finally
      DestroyMenu(Popup);
    end;
  finally
    if Assigned(Pidl) then CoTaskMemFree(Pidl);
    FDriveMenuActive := False;
  end;
end;

// Laufwerksleisten: vorhandene LMD-Ordnernavigation verwenden.
// Verzeichnisregisterkarten: eine Shell-Liste je Seite bleibt erhalten.
procedure TFreePDF64_Form.SaveFolderTabs(Ini: TIniFile);
var Side, I, N, Active, Fallback: Integer; Section, Path, StartPath: string;
begin
  for Side := 1 to 2 do
  begin
    if not Assigned(FFolderTabPaths[Side]) then Continue;
    SyncFolderTab(Side);
    Section := 'FolderTabs' + IntToStr(Side);
    if Side = 1 then StartPath := A_S else StartPath := B_Z;
    Ini.EraseSection(Section);
    N := 0; Active := -1; Fallback := -1;
    for I := 0 to FFolderTabPaths[Side].Count - 1 do
    begin
      Path := FFolderTabPaths[Side][I];
      if (Path = '') or IsZipTempPath(Path) then Continue;
      if I = FFolderTabIndex[Side] then Active := N;
      if (Fallback < 0) and SameText(ExcludeTrailingPathDelimiter(Path),
        ExcludeTrailingPathDelimiter(StartPath)) then Fallback := N;
      Ini.WriteString(Section, 'Path' + IntToStr(N), Path);
      Ini.WriteString(Section, 'Name' + IntToStr(N), FFolderTabNames[Side][I]);
      Ini.WriteBool(Section, 'Locked' + IntToStr(N), FolderTabLocked(Side, I));
      Inc(N);
    end;
    if Active < 0 then
    begin
      if Fallback < 0 then
      begin
        Fallback := N;
        Ini.WriteString(Section, 'Path' + IntToStr(N), StartPath);
        Ini.WriteString(Section, 'Name' + IntToStr(N), '');
        Ini.WriteBool(Section, 'Locked' + IntToStr(N), False);
        Inc(N);
      end;
      Active := Fallback;
    end;
    Ini.WriteInteger(Section, 'Count', N);
    Ini.WriteInteger(Section, 'Active', Active);
  end;
end;

procedure TFreePDF64_Form.LoadFolderTabs;
var Ini: TIniFile; Side, I, N, Active, Target: Integer;
    Section, Path, Name, CurrentPath: string;
begin
  Ini := TIniFile.Create(ExtractFilePath(Application.ExeName) + 'FreePDF64.ini');
  try
    for Side := 1 to 2 do
    begin
      Section := 'FolderTabs' + IntToStr(Side);
      N := EnsureRange(Ini.ReadInteger(Section, 'Count', 0), 0, 1000);
      if N = 0 then Continue;
      Active := Ini.ReadInteger(Section, 'Active', 0);
      CurrentPath := FFolderTabPaths[Side][0];
      Target := -1;
      FFolderTabBusy := True;
      try
        FFolderTabPaths[Side].Clear;
        FFolderTabNames[Side].Clear;
        FFolderTabs[Side].Tabs.Clear;
        for I := 0 to N - 1 do
        begin
          Path := Ini.ReadString(Section, 'Path' + IntToStr(I), '');
          if (Path = '') or IsZipTempPath(Path) then Continue;
          if I = Active then Target := FFolderTabPaths[Side].Count;
          FFolderTabPaths[Side].Add(Path);
          Name := Ini.ReadString(Section, 'Name' + IntToStr(I), '');
          FFolderTabNames[Side].Add(Name);
          if Ini.ReadBool(Section, 'Locked' + IntToStr(I), False) then
            FFolderTabNames[Side].Objects[FFolderTabNames[Side].Count - 1] := TObject(NativeInt(1));
          if Name = '' then Name := FolderTabDefaultCaption(Path);
          if Name = '' then Name := Path;
          if FolderTabLocked(Side, FFolderTabNames[Side].Count - 1) then Name := '* ' + Name;
          FFolderTabs[Side].Tabs.Add(FitFolderTabCaption(Side, Name));
        end;
        if (Target < 0) or (Target >= FFolderTabPaths[Side].Count) then
        begin
          Target := 0;
          for I := 0 to FFolderTabPaths[Side].Count-1 do
            if SameText(ExcludeTrailingPathDelimiter(FFolderTabPaths[Side][I]),
              ExcludeTrailingPathDelimiter(CurrentPath)) then
            begin Target := I; Break; end;
        end;
        if FFolderTabPaths[Side].Count = 0 then
        begin
          FFolderTabPaths[Side].Add(CurrentPath);
          FFolderTabNames[Side].Add('');
          FFolderTabs[Side].Tabs.Add(FitFolderTabCaption(Side, FolderTabDefaultCaption(CurrentPath)));
        end;
        // Das bereits geladene Startverzeichnis muss zum aktiven Tab passen.
        if not SameText(ExcludeTrailingPathDelimiter(FFolderTabPaths[Side][Target]),
          ExcludeTrailingPathDelimiter(CurrentPath)) then
        begin
          Target := FFolderTabPaths[Side].Count;
          FFolderTabPaths[Side].Add(CurrentPath);
          FFolderTabNames[Side].Add('');
          FFolderTabs[Side].Tabs.Add(FitFolderTabCaption(Side, FolderTabDefaultCaption(CurrentPath)));
        end;
        FFolderTabIndex[Side] := Target;
        FFolderTabs[Side].TabIndex := Target;
        UpdateFolderTabImages(Side);
      finally
        FFolderTabBusy := False;
      end;
    end;
  finally
    Ini.Free;
  end;
end;

// Vorschau nutzt das Ausgabepanel nur vorübergehend. Der normale
// Ein-/Ausklappzustand bleibt unverändert.
procedure TFreePDF64_Form.ShowBottomPreview;
begin
  FSearchPreviewWindow := 0;
  FSearchPreviewPID := 0;
  if not FBottomPreviewActive then
  begin
    FBottomPreviewHeight := PDFPanel.Height;
    FBottomPreviewActive := True;
  end;
  DisableAlign;
  try
    // Untere Bedienleiste und Splitter vor der Hoehenaenderung ausblenden.
    // Sonst richtet VCL die bildschirmhohe Vorschau kurz oberhalb dieser
    // Elemente aus und ueberdeckt dabei die Toolbar.
    PanelBottom.Visible := False;
    Splitter3.Visible := False;
    // Vorschau direkt unter der Toolbar platzieren; kein Zwischenzustand
    // mit Top = 0, der die Toolbar kurzfristig ueberdeckt.
    if PDFPanel.Parent <> Self then PDFPanel.Parent := Self;
    PDFPanel.SetBounds(0, TopPanel.Top + TopPanel.Height, ClientWidth,
      Max(0, ClientHeight - TopPanel.Top - TopPanel.Height));
    PDFPanel.Visible := True;
    PDFPanel.BringToFront;
  finally
    EnableAlign;
  end;
  MemoSearchOpen;
  MemoPreviewUpdateControls;
end;

procedure TFreePDF64_Form.ExpandBottomDetails;
begin
  if not FBottomCollapsed then Exit;
  FBottomCollapsed := False;
  PDFPanel.Height := FBottomSavedHeight;
  PDFPanel.Visible := True;
  Splitter3.Visible := True;
  if Assigned(FBottomToggle) then FBottomToggle.Caption := '▼';
end;

procedure TFreePDF64_Form.ToggleBottomDetails(Sender: TObject);
begin
  if FBottomPreviewActive then Exit;
  if FBottomCollapsed then
  begin
    ExpandBottomDetails;
    MemoSearchOpen;
  end
  else
  begin
    MemoSearchClear(False);
    FBottomSavedHeight := PDFPanel.Height;
    FBottomCollapsed := True;
    Splitter3.Visible := False;
    PDFPanel.Visible := False;
    FBottomToggle.Caption := '▲';
  end;
end;

// Keep the native up-down scrolling behaviour, but draw a flat navigation strip.
function FolderScrollSubclass(hWnd: HWND; uMsg: UINT; wParam: WPARAM;
  lParam: LPARAM; uIdSubclass, dwRefData: NativeUInt): LRESULT; stdcall;
var
  DC: HDC;
  PS: TPaintStruct;
  R, Cell: TRect;
  P: TPoint;
  I, X, Y, D: Integer;
  Brush, OldBrush: HGDIOBJ;
  OldPen: HGDIOBJ;
  Points: array[0..2] of TPoint;
  Track: TTrackMouseEvent;
  LowPos, HighPos, ScrollPos: Integer;
  CanScroll: Boolean;
  ArrowBrush: HBRUSH;
begin
  if uMsg = WM_NCDESTROY then
    FPRemoveWindowSubclass(hWnd, FolderScrollSubclass, uIdSubclass);
  if uMsg = WM_PAINT then
  begin
    DC := BeginPaint(hWnd, PS);
    try
      GetClientRect(hWnd, R);
      Winapi.Windows.FillRect(DC, R, GetSysColorBrush(COLOR_BTNFACE));
      GetCursorPos(P);
      Winapi.Windows.ScreenToClient(hWnd, P);
      D := Max(2, MulDiv(3, GetDpiForWindow(hWnd), 96));
      // Native up-down range and position (32-bit messages).
      LowPos := 0;
      HighPos := 0;
      Winapi.Windows.SendMessage(hWnd, WM_USER + 112, NativeUInt(@LowPos), NativeInt(@HighPos));
      ScrollPos := Integer(Winapi.Windows.SendMessage(hWnd, WM_USER + 114, 0, 0));
      for I := 0 to 1 do
      begin
        Cell := R;
        Cell.Left := R.Right * I div 2;
        Cell.Right := R.Right * (I + 1) div 2;
        if I = 0 then CanScroll := ScrollPos > LowPos
        else CanScroll := ScrollPos < HighPos;
        if CanScroll and PtInRect(Cell, P) then
        begin
          Brush := CreateSolidBrush(RGB(220, 236, 255));
          Winapi.Windows.FillRect(DC, Cell, HBRUSH(Brush));
          DeleteObject(Brush);
        end;
        X := (Cell.Left + Cell.Right) div 2;
        Y := (Cell.Top + Cell.Bottom) div 2;
        if I = 0 then D := -Abs(D) else D := Abs(D);
        Points[0] := Point(X + D div 2, Y);
        Points[1] := Point(X - D div 2, Y - Abs(D));
        Points[2] := Point(X - D div 2, Y + Abs(D));
        if CanScroll then ArrowBrush := CreateSolidBrush(RGB(0, 120, 212))
        else ArrowBrush := CreateSolidBrush(RGB(184, 184, 184));
        OldBrush := SelectObject(DC, ArrowBrush);
        OldPen := SelectObject(DC, GetStockObject(NULL_PEN));
        Winapi.Windows.Polygon(DC, Points, 3);
        SelectObject(DC, OldPen);
        SelectObject(DC, OldBrush);
        DeleteObject(ArrowBrush);
      end;
    finally
      EndPaint(hWnd, PS);
    end;
    Result := 0;
    Exit;
  end;
  Result := FPDefSubclassProc(hWnd, uMsg, wParam, lParam);
  if uMsg = WM_MOUSEMOVE then
  begin
    FillChar(Track, SizeOf(Track), 0);
    Track.cbSize := SizeOf(Track);
    Track.dwFlags := TME_LEAVE;
    Track.hwndTrack := hWnd;
    TrackMouseEvent(Track);
  end;
  if (uMsg = WM_MOUSEMOVE) or (uMsg = WM_MOUSELEAVE) or
     (uMsg = WM_LBUTTONDOWN) or (uMsg = WM_LBUTTONUP) or
     (uMsg = WM_TIMER) or (uMsg = WM_SIZE) or
     (uMsg = WM_USER + 101) or (uMsg = WM_USER + 103) or
     (uMsg = WM_USER + 111) or (uMsg = WM_USER + 113) then
    InvalidateRect(hWnd, nil, False);
end;

// Rechts endet die nutzbare Registerkartenflaeche vor den nativen Pfeilen.
function TFolderStripTabControl.TabDisplayRight: Integer;
var
  ScrollWnd: HWND;
  R: TRect;
begin
  Result := ClientWidth;
  if MultiLine or not HandleAllocated then Exit;
  ScrollWnd := FindWindowEx(Handle, 0, 'msctls_updown32', nil);
  if (ScrollWnd <> 0) and IsWindowVisible(ScrollWnd) and
     GetWindowRect(ScrollWnd, R) then
  begin
    Winapi.Windows.ScreenToClient(Handle, R.TopLeft);
    Result := EnsureRange(R.Left, 0, ClientWidth);
  end;
end;

// Die sichtbare Restflaeche eines rechts angeschnittenen Tabs ist ebenfalls
// anklickbar, auch wenn Windows dort keinen nativen Treffer meldet.
function TFolderStripTabControl.PartialTabAt(X, Y: Integer): Integer;
var
  I, RightEdge: Integer;
  R: TRect;
begin
  Result := -1;
  if not HandleAllocated or not PtInRect(ClientRect, Point(X, Y)) then Exit;
  RightEdge := TabDisplayRight;
  if (RightEdge >= ClientWidth) or (X >= RightEdge) then Exit;
  for I := 0 to Tabs.Count - 1 do
    if (SendMessage(Handle, TCM_GETITEMRECT, I, LPARAM(@R)) <> 0) and
       (R.Left < RightEdge) and (R.Right > RightEdge) then
    begin
      R.Left := Max(0, R.Left);
      R.Right := RightEdge;
      if PtInRect(R, Point(X, Y)) then Result := I;
      Break;
    end;
end;

// Dezente Trennlinien nur an benachbarten Tabs bzw. zwischen Tabzeilen.
// Die nativen Rechtecke, Textbreiten und Trefferbereiche bleiben unveraendert.
procedure TFolderStripTabControl.DrawTabSeparators(DC: HDC;
  RightEdge, BottomEdge: Integer);
var
  I, Thickness, Inset, MaxGap, Boundary, Y1, Y2: Integer;
  TabR, PrevR, LineR: TRect;
  HavePrevious: Boolean;
  Face, Shadow: COLORREF;
  Brush: HBRUSH;
begin
  if (Tabs.Count < 2) or (RightEdge <= 0) or (BottomEdge <= 0) then Exit;

  Thickness := Max(1, MulDiv(1, CurrentPPI, 96));
  Inset := Max(1, MulDiv(3, CurrentPPI, 96));
  MaxGap := Max(2, MulDiv(4, CurrentPPI, 96));
  Face := GetSysColor(COLOR_BTNFACE);
  Shadow := GetSysColor(COLOR_3DSHADOW);
  // 45 Prozent Schattenfarbe: auch auf dem blaeulichen aktiven Tab dezent.
  Brush := CreateSolidBrush(RGB(
    (55 * Integer(GetRValue(Face)) + 45 * Integer(GetRValue(Shadow))) div 100,
    (55 * Integer(GetGValue(Face)) + 45 * Integer(GetGValue(Shadow))) div 100,
    (55 * Integer(GetBValue(Face)) + 45 * Integer(GetBValue(Shadow))) div 100));
  if Brush = 0 then Exit;
  try
    HavePrevious := False;
    for I := 0 to Tabs.Count - 1 do
    begin
      if SendMessage(Handle, TCM_GETITEMRECT, I, LPARAM(@TabR)) = 0 then
      begin
        HavePrevious := False;
        Continue;
      end;
      if HavePrevious then
      begin
        Y1 := Max(PrevR.Top, TabR.Top);
        Y2 := Min(PrevR.Bottom, TabR.Bottom);
        // Nur direkte Nachbarn derselben Zeile; keine Linie am Zeilenende
        // oder in der freien Flaeche vor den Navigationspfeilen.
        if (PrevR.Left < TabR.Left) and (PrevR.Right > 0) and
           (TabR.Left < RightEdge) and (TabR.Right > 0) and
           (Abs(TabR.Left - PrevR.Right) <= MaxGap) and
           (Y2 - Y1 > Min(PrevR.Height, TabR.Height) div 2) then
        begin
          Boundary := (PrevR.Right + TabR.Left) div 2;
          LineR.Left := Max(0, Boundary - Thickness div 2);
          LineR.Right := Min(RightEdge, Boundary - Thickness div 2 + Thickness);
          LineR.Top := Max(0, Y1 + Inset);
          LineR.Bottom := Min(ClientHeight, Y2 - Inset);
          if (Boundary > 0) and (LineR.Right > LineR.Left) and
             (LineR.Bottom > LineR.Top) then
            Winapi.Windows.FillRect(DC, LineR, Brush);
        end;
      end;
      // Horizontale Trennung nur zwischen Zeilen und auf belegter Flaeche.
      if MultiLine and (BottomEdge - TabR.Bottom >= Max(1, TabR.Height div 2)) then
      begin
        LineR.Left := Max(0, TabR.Left);
        LineR.Right := Min(RightEdge, TabR.Right);
        LineR.Top := Max(0, TabR.Bottom - Thickness);
        LineR.Bottom := Min(ClientHeight, TabR.Bottom);
        if (LineR.Right > LineR.Left) and (LineR.Bottom > LineR.Top) then
          Winapi.Windows.FillRect(DC, LineR, Brush);
      end;
      PrevR := TabR;
      HavePrevious := True;
    end;
  finally
    DeleteObject(Brush);
  end;
end;

procedure TFolderStripTabControl.WMPaint(var Message: TWMPaint);
var
  DC: HDC;
  R, TabR: TRect;
  I, TabBottom, TabRight, ScrollLeft: Integer;
  ScrollWnd: HWND;
  SavedDC: Integer;
begin
  inherited;
  if not HandleAllocated or (ClientHeight <= 0) then Exit;
  ScrollLeft := TabDisplayRight;
  ScrollWnd := FindWindowEx(Handle, 0, 'msctls_updown32', nil);
  if (ScrollWnd <> 0) and IsWindowVisible(ScrollWnd) then
  begin
    FPSetWindowSubclass(ScrollWnd, FolderScrollSubclass, $F64004, 0);
    InvalidateRect(ScrollWnd, nil, False);
  end;
  TabBottom := 0;
  TabRight := 0;
  for I := 0 to Tabs.Count - 1 do
    if SendMessage(Handle, TCM_GETITEMRECT, I, LPARAM(@TabR)) <> 0 then
    begin
      TabBottom := Max(TabBottom, TabR.Bottom);
      TabRight := Max(TabRight, TabR.Right);
    end;
  DC := Message.DC;
  if DC = 0 then DC := GetDC(Handle);
  if DC = 0 then Exit;
  try
    // Nur den aktiven Tab ueberzeichnen; native Breiten und inaktive Tabs bleiben erhalten.
    if Assigned(OnDrawTab) and (TabIndex >= 0) and
       (SendMessage(Handle, TCM_GETITEMRECT, TabIndex, LPARAM(@TabR)) <> 0) and
       (TabR.Right > 0) and
       ((ScrollLeft = ClientWidth) or (TabR.Right <= ScrollLeft)) then
    begin
      SavedDC := SaveDC(DC);
      if SavedDC <> 0 then
      try
        IntersectClipRect(DC, 0, 0, ClientWidth, ClientHeight);
        ScrollWnd := FindWindowEx(Handle, 0, 'msctls_updown32', nil);
        if (ScrollWnd <> 0) and IsWindowVisible(ScrollWnd) then
        begin
          GetWindowRect(ScrollWnd, R);
          Winapi.Windows.ScreenToClient(Handle, R.TopLeft);
          Winapi.Windows.ScreenToClient(Handle, R.BottomRight);
          ExcludeClipRect(DC, R.Left, R.Top, R.Right, R.Bottom);
        end;
        Canvas.Handle := DC;
        try
          OnDrawTab(Self, TabIndex, TabR, True);
        finally
          Canvas.Handle := 0;
        end;
      finally
        RestoreDC(DC, SavedDC);
      end;
    end;
    // Inhaltsrahmen unterhalb der tatsaechlichen Registerkarten entfernen.
    R := ClientRect;
    R.Top := Min(R.Bottom, Max(R.Top, TabBottom));
    Winapi.Windows.FillRect(DC, R, GetSysColorBrush(COLOR_BTNFACE));
    // Restbreite vor der Navigation fuer den naechsten Tab nutzen.
    // Nur dessen sichtbares Rechteck zeichnen; der Titel wird bei Bedarf
    // mit Auslassungspunkten gekuerzt. Native Tab-Breiten bleiben erhalten.
    if (ScrollLeft < ClientWidth) and Assigned(OnDrawTab) then
    begin
      for I := 0 to Tabs.Count - 1 do
        if (SendMessage(Handle, TCM_GETITEMRECT, I, LPARAM(@TabR)) <> 0) and
           (TabR.Left < ScrollLeft) and (TabR.Right > ScrollLeft) then
        begin
          TabR.Left := Max(0, TabR.Left);
          TabR.Right := ScrollLeft;
          SavedDC := SaveDC(DC);
          if SavedDC <> 0 then
          try
            IntersectClipRect(DC, TabR.Left, TabR.Top, TabR.Right,
              Min(TabR.Bottom, ClientHeight));
            Canvas.Handle := DC;
            try
              OnDrawTab(Self, I, TabR, I = TabIndex);
              if I <> TabIndex then
                Winapi.Windows.FrameRect(DC, TabR, GetSysColorBrush(COLOR_3DLIGHT));
            finally
              Canvas.Handle := 0;
            end;
          finally
            RestoreDC(DC, SavedDC);
          end;
          Break;
        end;
    end;
    // Freie Flaeche rechts bereinigen, native Scrollpfeile jedoch erhalten.
    ScrollWnd := FindWindowEx(Handle, 0, 'msctls_updown32', nil);
    if (ScrollWnd = 0) or not IsWindowVisible(ScrollWnd) then
    begin
      R := ClientRect;
      R.Left := Min(R.Right, Max(R.Left, TabRight));
      Winapi.Windows.FillRect(DC, R, GetSysColorBrush(COLOR_BTNFACE));
    end;
    DrawTabSeparators(DC, ScrollLeft, TabBottom);
  finally
    if Message.DC = 0 then ReleaseDC(Handle, DC);
  end;
end;

// TCM-Nachrichten erst nach Abschluss der nativen Layoutberechnung
// auswerten. Kein Layout in WM_PAINT und kein Polling im Normalbetrieb.
procedure TFolderStripTabControl.WndProc(var Message: TMessage);
var
  Changed: Boolean;
  MsgID: Cardinal;
begin
  MsgID := Message.Msg;
  inherited WndProc(Message);
  if not Assigned(FOnLayoutChanged) or (csDestroying in ComponentState) or
     not HandleAllocated then Exit;
  Changed := False;
  case MsgID of
    WM_SIZE:
      if FLastLayoutWidth <> ClientWidth then
      begin
        FLastLayoutWidth := ClientWidth;
        Changed := True;
      end;
    WM_SETFONT, CM_FONTCHANGED,
    $1300 + 3,  // TCM_SETIMAGELIST
    $1300 + 6,  // TCM_SETITEMA
    $1300 + 7,  // TCM_INSERTITEMA
    $1300 + 8,  // TCM_DELETEITEM
    $1300 + 9,  // TCM_DELETEALLITEMS
    $1300 + 41, // TCM_SETITEMSIZE
    $1300 + 43, // TCM_SETPADDING
    $1300 + 61, // TCM_SETITEMW
    $1300 + 62: // TCM_INSERTITEMW
      Changed := True;
  end;
  if Changed then FOnLayoutChanged(Self);
end;

procedure TFreePDF64_Form.QueueFolderTabLayout(Sender: TObject);
var Side: Integer;
begin
  if not FFolderTabsMultiLine or FFolderTabLayoutUpdating or
     not FormLoaded or not Assigned(FFolderTabLayoutTimer) or
     (csDestroying in ComponentState) then Exit;
  if Sender is TFolderStripTabControl then
    Side := TFolderStripTabControl(Sender).Tag
  else
    Side := 3;
  if not (Side in [1, 2, 3]) then Exit;
  FFolderTabLayoutSides := FFolderTabLayoutSides or Side;
  // Ein einmaliger, zusammengefasster Layout-Aufruf fuer viele Tab-Aenderungen.
  FFolderTabLayoutTimer.Enabled := True;
end;

procedure TFreePDF64_Form.FolderTabLayoutTick(Sender: TObject);
var Sides: Integer;
begin
  if not FFolderTabsMultiLine or not FormLoaded or
     (csDestroying in ComponentState) or (WindowState = wsMinimized) then
  begin
    FFolderTabLayoutTimer.Enabled := False;
    FFolderTabLayoutSides := 0;
    Exit;
  end;
  if FFolderTabBusy or TransferUIActive or (FNavigationVisualHold <> 0) or
     FFolderTabLayoutUpdating or FDriveMenuActive or FZipPilotActive or
     FPaneTabFocusSwitch or FFolderChangeActive1 or FFolderChangeActive2 or
     (FRefreshDepth <> 0) or (GetKeyState(VK_LBUTTON) < 0) then Exit;
  Sides := FFolderTabLayoutSides;
  FFolderTabLayoutSides := 0;
  FFolderTabLayoutTimer.Enabled := False;
  if Sides <> 0 then UpdateFolderTabLayout(Sides);
end;

procedure TFreePDF64_Form.UpdateFolderTabLayout(Sides: Integer);
var
  Side, I, BaseHeight, LineHeight, DesiredHeight, LimitHeight: Integer;
  T: TTabControl;
  P: TPanel;
  R: TRect;
  WasBusy: Boolean;

  procedure ApplyMode(AMultiLine: Boolean);
  begin
    if T.MultiLine = AMultiLine then Exit;
    FFolderTabDragIndex[Side] := -1;
    FFolderTabClickIndex[Side] := -1;
    T.MultiLine := AMultiLine; // VCL erzeugt bei Bedarf das native HWND neu.
    // Native Shell-Bildliste und Auswahl nach einem HWND-Wechsel
    // wiederherstellen, ohne das Dateifenster erneut zu navigieren.
    if T.Handle <> 0 then
    begin
      UpdateFolderTabImages(Side);
      T.TabIndex := FFolderTabIndex[Side];
    end;
  end;

begin
  if FFolderTabLayoutUpdating or (csDestroying in ComponentState) then Exit;
  FFolderTabLayoutUpdating := True;
  WasBusy := FFolderTabBusy;
  FFolderTabBusy := True;
  try
    for Side := 1 to 2 do
    begin
      if (Sides and Side) = 0 then Continue;
      T := FFolderTabs[Side];
      P := FFolderTabPanel[Side];
      if not Assigned(T) or not Assigned(P) or not Assigned(P.Parent) or
         not T.HandleAllocated or
         (FFolderTabsMultiLine and (T.ClientWidth <= 0)) then Continue;
      LineHeight := Max(1, MulDiv(1, T.CurrentPPI, 96));
      BaseHeight := MulDiv(27, T.CurrentPPI, 96) + LineHeight;
      DesiredHeight := BaseHeight;
      ApplyMode(FFolderTabsMultiLine);
      if FFolderTabsMultiLine then
      begin
        // Native Zeilenrechtecke enthalten bereits die physische DPI-Groesse.
        // Der Dateiliste immer mindestens 120 logische Pixel Platz lassen.
        LimitHeight := Max(BaseHeight, P.Parent.ClientHeight - P.Top -
          MulDiv(120, T.CurrentPPI, 96));
        for I := 0 to T.Tabs.Count - 1 do
          if SendMessage(T.Handle, TCM_GETITEMRECT, I, LPARAM(@R)) <> 0 then
          begin
            DesiredHeight := Max(DesiredHeight, R.Bottom + LineHeight);
            if DesiredHeight > LimitHeight then Break;
          end;
        if DesiredHeight > LimitHeight then
        begin
          // Zu viele Tabs fuer die aktuelle Fensterhoehe: voruebergehend
          // mit Navigationpfeilen anzeigen. Die Benutzereinstellung bleibt
          // erhalten; bei Platzgewinn wird Mehrzeilenmodus erneut versucht.
          ApplyMode(False);
          DesiredHeight := BaseHeight;
        end;
      end;
      if P.Height <> DesiredHeight then P.Height := DesiredHeight;
      T.Invalidate;
    end;
  finally
    FFolderTabBusy := WasBusy;
    FFolderTabLayoutUpdating := False;
  end;
end;

procedure TFreePDF64_Form.FolderTabsMultiLineClick(Sender: TObject);
begin
  // Nur die aktuelle Ansicht aendern. Dauerhaft erst in AllesSpeichern.
  FFolderTabsMultiLine := not FFolderTabsMultiLine;
  FFolderTabsMultiLineMenu.Checked := FFolderTabsMultiLine;
  if Assigned(FFolderTabLayoutTimer) then
    FFolderTabLayoutTimer.Enabled := False;
  FFolderTabLayoutSides := 0;
  UpdateFolderTabLayout(3);
end;

procedure TFreePDF64_Form.InitFolderTabs;
var Side, Cmd: Integer; P: TPanel; M: TMenuItem;
    Line: TPanel;
begin
  if not Assigned(FFolderTabIconCache) then
    FFolderTabIconCache := TDictionary<string, Integer>.Create;
  FSystemSmallImageList := 0;
  FFolderTabLayoutTimer := TTimer.Create(Self);
  FFolderTabLayoutTimer.Enabled := False;
  FFolderTabLayoutTimer.Interval := 35;
  FFolderTabLayoutTimer.OnTimer := FolderTabLayoutTick;
  for Side := 1 to 2 do
  begin
    FFolderTabPaths[Side] := TStringList.Create(True);
    FFolderTabNames[Side] := TStringList.Create;
    P := TPanel.Create(Self);
    FFolderTabPanel[Side] := P;
    if Side = 1 then P.Parent := PanelL else P.Parent := PanelLMDShellList2;
    P.BevelOuter := bvNone;
    P.Height := MulDiv(27, CurrentPPI, 96) + Max(1, MulDiv(1, CurrentPPI, 96));
    P.Top := FDriveBars[Side].Top + FDriveBars[Side].Height;
    P.Align := alTop;
    P.ParentFont := False;
    P.Font.Name := LMDShellList1.Font.Name;
    P.Font.Size := 10;
    // Eigene deckende Trennleiste statt TShape: auch bei nur einem
    // logischen Pixel Höhe zuverlässig sichtbar, unabhängig vom Theme.
    Line := TPanel.Create(P);
    Line.Parent := P;
    Line.Caption := '';
    Line.BevelOuter := bvNone;
    Line.BevelInner := bvNone;
    Line.ParentBackground := False;
    Line.ParentColor := False;
    Line.StyleElements := [];
    Line.Color := RGB(190, 190, 190);
    Line.TabStop := False;
    Line.Height := Max(1, MulDiv(1, CurrentPPI, 96));
    Line.Top := 0;
    Line.Align := alTop;
    FFolderTabs[Side] := TFolderStripTabControl.Create(P);
    with FFolderTabs[Side] do
    begin
      Parent := P;
      Align := alClient;
      Tag := Side;
      TabStop := False;
      Tabs.Add('Verzeichnis');
      TabIndex := 0;
      OnChange := FolderTabChange;
      // Native Zeichnung: Windows berechnet bei TabWidth=0 jede
      // Registerkarte einzeln anhand von Text und Shell-Symbol.
      OwnerDraw := False;
      TabWidth := 0;
      OnDrawTab := FolderTabDraw;
      ShowHint := True;
      OnMouseDown := FolderTabMouseDown;
      OnMouseMove := FolderTabMouseMove;
      OnMouseUp := FolderTabMouseUp;
    end;
    TFolderStripTabControl(FFolderTabs[Side]).OnLayoutChanged := QueueFolderTabLayout;
    FFolderTabMenu[Side] := TPopupMenu.Create(P);
    for Cmd := 1 to 9 do
    begin
      M := TMenuItem.Create(FFolderTabMenu[Side]);
      M.Tag := Side * 10 + Cmd;
      case Cmd of
        1: M.Caption := 'Neue Registerkarte';
        2: M.Caption := 'Registerkarte duplizieren';
        3: begin M.Caption := 'Registerkarte umbenennen …'; M.Tag := Side * 10 + 4; end;
        4: begin M.Caption := 'Registerkarte sperren'; M.Tag := Side * 10 + 8; end;
        5: M.Caption := '-';
        6: begin M.Caption := 'Ins andere Dateifenster verschieben'; M.Tag := Side * 10 + 7; end;
        7: M.Caption := '-';
        8: begin M.Caption := 'Tab schließen'; M.Tag := Side * 10 + 3; end;
        9: begin M.Caption := 'Alle Tabs schließen'; M.Tag := Side * 10 + 6; end;
      end;
      if not (Cmd in [5, 7]) then M.OnClick := FolderTabMenuClick;
      FFolderTabMenu[Side].Items.Add(M);
    end;
    M := TMenuItem.Create(FFolderTabMenu[Side]);
    M.Caption := '-';
    FFolderTabMenu[Side].Items.Add(M);
    // Die Liste folgt direkt unter den festen Kontextbefehlen.
    FFolderTabMenuFixedCount[Side] := FFolderTabMenu[Side].Items.Count;
    FFolderTabListPopup[Side] := TPopupMenu.Create(P);
    FFolderTabPaths[Side].Add('');
    FFolderTabNames[Side].Add('');
    FFolderTabIndex[Side] := 0;
    FFolderTabDragIndex[Side] := -1;
    FFolderTabClickIndex[Side] := -1;
    SyncFolderTab(Side);
  end;
end;

function TFreePDF64_Form.FolderTabLocked(Side, Index: Integer): Boolean;
begin
  Result := Assigned(FFolderTabNames[Side]) and (Index >= 0) and
    (Index < FFolderTabNames[Side].Count) and
    Assigned(FFolderTabNames[Side].Objects[Index]);
end;

function TFreePDF64_Form.FitFolderTabCaption(Side: Integer; const Caption: string): string;
const
  // Total Commander: DirTabLimit=32 (Zeichen), sofern die Begrenzung
  // aktiviert ist. Gleich breite Tabs sind dabei NICHT aktiviert.
  MAX_TAB_TITLE_CHARS = 32;
var
  Title, Prefix: string;
  PrefixLength: Integer;
begin
  Title := Caption;
  if Length(Title) > MAX_TAB_TITLE_CHARS then
  begin
    // Laufwerksbuchstabe (und ggf. Sperrkennzeichen) immer erhalten.
    PrefixLength := 0;
    if Copy(Title, 1, 2) = '* ' then
      PrefixLength := 2;
    if (Length(Title) >= PrefixLength + 2) and
       (Title[PrefixLength + 2] = ':') then
      Inc(PrefixLength, 2);

    if PrefixLength > MAX_TAB_TITLE_CHARS - 3 then
      PrefixLength := 0;
    Prefix := Copy(Title, 1, PrefixLength);
    Title := Prefix +
      Copy(Title, PrefixLength + 1,
        MAX_TAB_TITLE_CHARS - PrefixLength - 3) + '...';
  end;

  // Das native Tab-Control reserviert den Platz fuer das Shell-Symbol
  // selbst. Keine kuenstlichen Leerzeichen an den Titel anhaengen.
  Result := Title;
end;

function TFreePDF64_Form.FolderTabDefaultCaption(const Path: string): string;
var
  Drive, FolderName, NormalizedPath: string;
begin
  Drive := ExtractFileDrive(Path);
  NormalizedPath := ExcludeTrailingPathDelimiter(Path);
  FolderName := ExtractFileName(NormalizedPath);

  // Total-Commander-Stil:
  // Laufwerkswurzel: C:
  // C:\Dokumente:   C:Dokumente
  // C:\Tools\PDF:  C:PDF
  if (Length(Drive) = 2) and (Drive[2] = ':') then
  begin
    if SameText(NormalizedPath, Drive) or (FolderName = '') then
      Result := Drive
    else
      Result := Drive + FolderName;
  end
  else if FolderName <> '' then
    Result := FolderName
  else
    Result := Path;
end;

function TFreePDF64_Form.FolderTabVisualCaption(Side, Index: Integer): string;
begin
  Result := FFolderTabNames[Side][Index];
  if Result = '' then Result := FolderTabDefaultCaption(FFolderTabPaths[Side][Index]);
  if Result = '' then Result := FFolderTabPaths[Side][Index];
  if Result = '' then Result := 'Verzeichnis';
  if FolderTabLocked(Side, Index) then Result := '* ' + Result;
  Result := FitFolderTabCaption(Side, Result);
end;

procedure TFreePDF64_Form.ApplyFolderTabVisual(Side, Index: Integer);
var Name: string;
begin
  if not Assigned(FFolderTabs[Side]) or not Assigned(FFolderTabPaths[Side]) or
     not Assigned(FFolderTabNames[Side]) or (Index < 0) or
     (Index >= FFolderTabPaths[Side].Count) or
     (Index >= FFolderTabs[Side].Tabs.Count) then Exit;
  Name := FolderTabVisualCaption(Side, Index);
  if FFolderTabs[Side].Tabs[Index] <> Name then
    FFolderTabs[Side].Tabs[Index] := Name;
  UpdateFolderTabImages(Side, Index);
end;

procedure TFreePDF64_Form.PostNavigationVisuals;
begin
  if (FNavigationVisualSides <> 0) and not FNavigationVisualPending and
     FormLoaded and HandleAllocated and not (csDestroying in ComponentState) then
    FNavigationVisualPending := PostMessage(Handle, WM_APP + 202, 0, 0);
end;

procedure TFreePDF64_Form.QueueNavigationVisuals(Side: Integer);
begin
  if not FormLoaded or (csDestroying in ComponentState) then Exit;
  FNavigationVisualSides := FNavigationVisualSides or Side;
  PostNavigationVisuals;
end;

procedure TFreePDF64_Form.QueueFolderTabVisual(Side, Index: Integer);
var Path: string;
begin
  if (Index < 0) or (Index >= FFolderTabPaths[Side].Count) then Exit;
  if not FormLoaded then
  begin
    ApplyFolderTabVisual(Side, Index);
    Exit;
  end;
  // Pfad statt Index merken: Verschieben oder Schliessen eines Tabs
  // darf keine spaeteren Updates auf eine falsche Registerkarte umleiten.
  if not Assigned(FFolderTabDirtyPaths[Side]) then
    FFolderTabDirtyPaths[Side] := TStringList.Create;
  Path := FFolderTabPaths[Side][Index];
  if FFolderTabDirtyPaths[Side].IndexOf(Path) < 0 then
    FFolderTabDirtyPaths[Side].Add(Path);
  QueueNavigationVisuals(Side);
end;

procedure TFreePDF64_Form.WMNavigationVisuals(var Msg: TMessage);
var Side, I, Sides: Integer; Dirty: TStringList; List: TWinControl;
begin
  FNavigationVisualPending := False;
  if not FormLoaded or (csDestroying in ComponentState) then Exit;
  // Kein Zeichnen mitten im LMD-Aufbau, in einer ZIP-Umschaltung oder
  // waehrend eines noch nicht abgeschlossenen Fokuswechsels.
  if (FNavigationVisualHold <> 0) or FFolderTabBusy or FPaneTabFocusSwitch or
     FFolderChangeActive1 or FFolderChangeActive2 or FFolderRedrawLocked[1] or
     FFolderRedrawLocked[2] or Assigned(FParentNavigationList) or FZipPilotActive or
     FDriveMenuActive or TransferUIActive or SearchShellGuardActive or
     (FRefreshDepth <> 0) then Exit;
  Sides := FNavigationVisualSides;
  FNavigationVisualSides := 0;
  Inc(FNavigationVisualHold);
  try
    for Side := 1 to 2 do
      if (Sides and Side) <> 0 then
      begin
        // Posted Messages haben Vorrang vor WM_PAINT. Eine bereits
        // invalidierte Dateiliste deshalb vor den Nebenanzeigen zeichnen.
        if Assigned(FZipViews[Side]) then List := FZipViews[Side].ListView
        else if Side = 1 then List := LMDShellList1 else List := LMDShellList2;
        if List.HandleAllocated and List.Visible then
          UpdateWindow(List.Handle);

        // Neue Anforderungen koennen auch waehrend eines Shell-Aufrufs
        // eintreffen. Sie behalten ihre eigene Liste fuer die Folgenachricht.
        Dirty := FFolderTabDirtyPaths[Side];
        FFolderTabDirtyPaths[Side] := nil;
        try
          if Assigned(Dirty) and Assigned(FFolderTabPaths[Side]) then
            for I := 0 to FFolderTabPaths[Side].Count - 1 do
              if Dirty.IndexOf(FFolderTabPaths[Side][I]) >= 0 then
                ApplyFolderTabVisual(Side, I);
        finally
          Dirty.Free;
        end;
        UpdateDriveBarView(Side, True);
      end;
  finally
    Dec(FNavigationVisualHold);
    PostNavigationVisuals;
  end;
end;

procedure TFreePDF64_Form.SyncFolderTab(Side: Integer);
var F: TLMDShellFolder; Path: string; I: Integer;
begin
  if FFolderTabBusy or not Assigned(FFolderTabs[Side]) or
     not Assigned(FFolderTabPaths[Side]) then Exit;
  if Assigned(FZipViews[Side]) then
    Path := FZipViews[Side].ArchivePath
  else
  begin
    if Side = 1 then F := LMDShellFolder1 else F := LMDShellFolder2;
    if not Assigned(F.ActiveFolder) then Exit;
    Path := F.ActiveFolder.PathName;
  end;
  if IsSupportedArchive(ExcludeTrailingPathDelimiter(Path)) then
    Path := ExcludeTrailingPathDelimiter(Path);
  I := FFolderTabIndex[Side];
  if (I < 0) or (I >= FFolderTabPaths[Side].Count) then Exit;
  if SameText(ExcludeTrailingPathDelimiter(FFolderTabPaths[Side][I]),
    ExcludeTrailingPathDelimiter(Path)) then Exit;
  if FolderTabLocked(Side, I) then
  begin
    FFolderTabBusy := True;
    try
      I := FFolderTabPaths[Side].Add(Path);
      FFolderTabNames[Side].Add('');
      FFolderTabs[Side].Tabs.Add(FitFolderTabCaption(Side, 'Verzeichnis'));
      FFolderTabIndex[Side] := I;
      FFolderTabs[Side].TabIndex := I;
    finally FFolderTabBusy := False; end;
  end;
  if Assigned(FFolderTabPaths[Side].Objects[I]) then
    TStringList(FFolderTabPaths[Side].Objects[I]).Clear;
  FFolderTabPaths[Side][I] := Path;
  QueueFolderTabVisual(Side, I);
end;

procedure TFreePDF64_Form.CaptureFolderTabState(Side, Index: Integer);
var L: TLMDShellList; S: TStringList; I: Integer; K: string;
begin
  if (Index < 0) or (Index >= FFolderTabPaths[Side].Count) then Exit;
  if Side = 1 then L := LMDShellList1 else L := LMDShellList2;
  S := TStringList(FFolderTabPaths[Side].Objects[Index]);
  if not Assigned(S) then
  begin
    S := TStringList.Create;
    FFolderTabPaths[Side].Objects[Index] := S;
  end;
  if Assigned(FZipViews[Side]) then
  begin
    FZipViews[Side].SaveTabState(S);
    Exit;
  end;
  S.Clear;
  I := Integer(SendMessage(L.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_FOCUSED));
  if I < 0 then I := Integer(SendMessage(L.Handle, LVM_GETNEXTITEM, WPARAM(-1), LVNI_SELECTED));
  if (I >= 0) and (I < L.Items.Count) then S.Add(L.Items[I].Caption) else S.Add('');
  I := Integer(SendMessage(L.Handle, LVM_GETTOPINDEX, 0, 0));
  if (I >= 0) and (I < L.Items.Count) then S.Add(L.Items[I].Caption) else S.Add('');
  if Side = 1 then I := FSortColumn else I := FSortColumn2;
  S.Add(IntToStr(I));
  S.Add(IntToStr(Ord(L.SortDirection = sdAscending)));
  for K in FMarkedPaths[Side].Keys do S.Add(K);
end;

procedure TFreePDF64_Form.RestoreFolderTabState(Side, Index: Integer);
var L: TLMDShellList; S: TStringList;
    I, FocusIndex, TopIndex, CurrentTop, SortCol: Integer; State: TLVItem; R: TRect;
    SavedFocus, SavedTop: string;
    Ascending, UseCache: Boolean; F: TLMDShellFolder; CountMsg: TMessage;
begin
  if Side = 1 then begin L := LMDShellList1; F := LMDShellFolder1; end
  else begin L := LMDShellList2; F := LMDShellFolder2; end;
  S := TStringList(FFolderTabPaths[Side].Objects[Index]);
  if Assigned(FZipViews[Side]) then
  begin
    FZipViews[Side].LoadTabState(S);
    Exit;
  end;
  ClearMarkedItems(L, Side);
  if not Assigned(S) or (S.Count < 4) then Exit;
  FocusIndex := -1; TopIndex := -1;
  Inc(FRefreshDepth);
  try
    SortCol := StrToIntDef(S[2], 0);
    Ascending := S[3] = '1';
    if (SortCol >= 0) and (SortCol <= 4) and (SortCol < TShellListDragAccess(L).Columns.Count) then
    begin
      if Side = 1 then
      begin
        FSortColumn := SortCol; FSortAscending := Ascending;
        F := LMDShellFolder1;
      end
      else
      begin
        FSortColumn2 := SortCol; FSortAscending2 := Ascending;
        F := LMDShellFolder2;
      end;
      L.SortColumn(SortCol);
      if Ascending then L.SortDirection := sdAscending
      else L.SortDirection := sdDescending;
      CountMsg := Default(TMessage);
      ParentBeforeCount(L, F, CountMsg, True);
    end;
    SavedFocus := S[0];
    SavedTop := S[1];
    UseCache := Assigned(F.ActiveFolder) and
      LocalNavigationPath(F.ActiveFolder.PathName) and not ZipFolder(L);
    FocusIndex := FindNavigationRow(L, SavedFocus, '', UseCache, False, True);
    if SameText(SavedFocus, SavedTop) then TopIndex := FocusIndex
    else TopIndex := FindNavigationRow(L, SavedTop, '', UseCache, False, True);
    for I := 4 to S.Count - 1 do FMarkedPaths[Side].AddOrSetValue(S[I], 0);
    State := Default(TLVItem);
    State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
    SendMessage(L.Handle, LVM_SETITEMSTATE, WPARAM(-1), LPARAM(@State));
    if FocusIndex >= 0 then
    begin
      State.state := LVIS_SELECTED or LVIS_FOCUSED;
      SendMessage(L.Handle, LVM_SETITEMSTATE, FocusIndex, LPARAM(@State));
      SendMessage(L.Handle, LVM_ENSUREVISIBLE, FocusIndex, 0);
    end;
    if TopIndex >= 0 then
    begin
      CurrentTop := Integer(SendMessage(L.Handle, LVM_GETTOPINDEX, 0, 0));
      R := Default(TRect); R.Left := LVIR_BOUNDS;
      if SendMessage(L.Handle, LVM_GETITEMRECT, TopIndex, LPARAM(@R)) <> 0 then
        SendMessage(L.Handle, LVM_SCROLL, 0, (TopIndex - CurrentTop) * (R.Bottom - R.Top));
    end;
  finally Dec(FRefreshDepth); end;
  L.Invalidate;
end;

function TFreePDF64_Form.SwitchFolderTab(Side, Index: Integer): Boolean;
var F: TLMDShellFolder; L: TLMDShellList; Old: Integer; Path, OldPath, Candidate, ParentPath: string; Fallback: Boolean; ZipTarget, PaintLocked: Boolean; M: TMessage;
begin
  Result := False;
  if FFolderTabBusy or TransferUIActive then Exit;
  if not Assigned(FFolderTabs[Side]) then Exit;
  Old := FFolderTabIndex[Side];
  if (Index < 0) or (Index >= FFolderTabPaths[Side].Count) then Exit;
  if Side = 1 then begin F := LMDShellFolder1; L := LMDShellList1; end
  else begin F := LMDShellFolder2; L := LMDShellList2; end;
  Path := FFolderTabPaths[Side][Index];
  OldPath := FFolderTabPaths[Side][Old];
  if IsSupportedArchive(ExcludeTrailingPathDelimiter(Path)) then
    Path := ExcludeTrailingPathDelimiter(Path);
  if IsSupportedArchive(ExcludeTrailingPathDelimiter(OldPath)) then
    OldPath := ExcludeTrailingPathDelimiter(OldPath);
  Fallback := False;
  // Nicht erreichbare Ziele nur beim Wechsel pruefen.
  if (Index <> Old) and not DirectoryExists(Path) and
     not (IsSupportedArchive(Path) and FileExists(Path)) then
  begin
    // Gesperrte Ziele nicht umschreiben; der bisherige Tab bleibt aktiv.
    if FolderTabLocked(Side, Index) then Exit;
    Candidate := ExcludeTrailingPathDelimiter(Path);
    while Candidate <> '' do
    begin
      if SameText(Candidate, ExtractFileDrive(Candidate)) then
      begin
        Candidate := IncludeTrailingPathDelimiter(Candidate);
        Break;
      end;
      ParentPath := ExtractFileDir(Candidate);
      if (ParentPath = '') or SameText(ParentPath, Candidate) then Break;
      Candidate := ParentPath;
      if DirectoryExists(Candidate) then Break;
    end;
    if not DirectoryExists(Candidate) then
    begin
      Candidate := OldPath;
      if not DirectoryExists(Candidate) then
        Candidate := ExtractFileDir(Candidate);
      if not DirectoryExists(Candidate) then Candidate := 'C:\';
    end;
    if not DirectoryExists(Candidate) then Exit;
    Path := Candidate;
    Fallback := True;
  end;
  ZipTarget := IsSupportedArchive(Path) and FileExists(Path);
  Inc(FNavigationVisualHold);
  try
  // Zwischenzustände beim Wechsel der Shell- und ZIP-Ansicht nicht zeichnen.
  PaintLocked := (Index <> Old) and (ZipTarget or Assigned(FZipViews[Side]))
    and HandleAllocated and LockWindowUpdate(Handle);
  try
  FFolderTabBusy := True;
  try
    try
      if Index <> Old then
      begin
        if not DirectoryExists(Path) and not ZipTarget then
          raise Exception.Create('Das Verzeichnis ist nicht erreichbar: ' + Path);
        CaptureFolderTabState(Side, Old);
        FavClose;
        QuickClose(False);
        ZipClosePane(Side, False);
        F.ChDir(Path);
        if not Assigned(F.ActiveFolder) or not SameText(
          ExcludeTrailingPathDelimiter(F.ActiveFolder.PathName),
          ExcludeTrailingPathDelimiter(Path)) then
          raise Exception.Create('Das Verzeichnis konnte nicht geöffnet werden: ' + Path);
        if ZipTarget then
        begin
          M := Default(TMessage);
          M.WParam := Side;
          WMZipPilot(M);
          if not Assigned(FZipViews[Side]) then
            raise Exception.Create('Das ZIP-Archiv konnte nicht geöffnet werden: ' + Path);
        end;
        FFolderTabIndex[Side] := Index;
        if Fallback then
        begin
          FFolderTabPaths[Side][Index] := Path;
          if Assigned(FFolderTabPaths[Side].Objects[Index]) then
            TStringList(FFolderTabPaths[Side].Objects[Index]).Clear;
          QueueFolderTabVisual(Side, Index);
        end;
        RestoreFolderTabState(Side, Index);
      end;
      Result := True;
    except
      on E: Exception do
      begin
        if Index <> Old then
        begin
          ZipClosePane(Side, False);
          try
            F.ChDir(OldPath);
            if IsSupportedArchive(OldPath) and FileExists(OldPath) then
            begin
              M := Default(TMessage); M.WParam := Side; WMZipPilot(M);
            end;
            RestoreFolderTabState(Side, Old);
          except
            // Der bisherige Tab bleibt ausgewählt; Sync gleicht den Pfad ab.
          end;
        end;
        FFolderTabIndex[Side] := Old;
        // Bei verschwundenen Zielen keine modale Meldung anzeigen.
        if not Fallback and (DirectoryExists(Path) or
           (ZipTarget and FileExists(Path))) then
          MessageDlgCenter(E.Message, mtWarning, [mbOK]);
      end;
    end;
  finally
    FFolderTabBusy := False;
  end;
  SyncFolderTab(Side);
  if Assigned(FZipViews[Side]) then
  begin
    if FZipViews[Side].ListView.CanFocus then FZipViews[Side].ListView.SetFocus;
  end
  else if L.CanFocus then L.SetFocus;
  // Die native Tab-Auswahl erst nach dem Fokusabgleich setzen.
  FFolderTabBusy := True;
  try
    if FFolderTabs[Side].TabIndex <> FFolderTabIndex[Side] then
      FFolderTabs[Side].TabIndex := FFolderTabIndex[Side];
  finally
    FFolderTabBusy := False;
  end;
  QueueFolderTabVisual(Side, FFolderTabIndex[Side]);
  UpdateZipNormalCommands;
  finally
    if PaintLocked then
    begin
      LockWindowUpdate(0);
      if Assigned(FZipViews[Side]) then
        RedrawWindow(FZipViews[Side].Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN)
      else
        RedrawWindow(L.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN);
      FFolderTabs[Side].Invalidate;
    end;
  end;
  finally
    Dec(FNavigationVisualHold);
    PostNavigationVisuals;
  end;
end;

function TFreePDF64_Form.FolderTabImageIndex(const Path: string): Integer;
var
  LookupPath, CacheKey: string;
  Info: TSHFileInfo;
  ImageListHandle: DWORD_PTR;
begin
  Result := -1;
  if Path = '' then Exit;

  // ZIP-Registerkarten zeigen das dem Archiv zugeordnete Shell-Symbol.
  // Normale Registerkarten erhalten das Symbol des Laufwerksstamms.
  if IsSupportedArchive(ExcludeTrailingPathDelimiter(Path)) and
     FileExists(Path) then
  begin
    LookupPath := Path;
    CacheKey := 'ZIP|' + AnsiLowerCase(Path);
  end
  else
  begin
    LookupPath := ExtractFileDrive(Path);
    if LookupPath = '' then LookupPath := Path;
    if (Length(LookupPath) = 2) and (LookupPath[2] = ':') then
      LookupPath := IncludeTrailingPathDelimiter(LookupPath);
    if (Length(LookupPath) > 2) and (LookupPath[1] = '\\') then
      LookupPath := IncludeTrailingPathDelimiter(LookupPath);
    CacheKey := 'DRIVE|' + AnsiLowerCase(LookupPath);
  end;

  if Assigned(FFolderTabIconCache) and
     FFolderTabIconCache.TryGetValue(CacheKey, Result) then Exit;
  Result := -1;

  FillChar(Info, SizeOf(Info), 0);
  ImageListHandle := SHGetFileInfo(PChar(LookupPath), 0, Info, SizeOf(Info),
    SHGFI_SYSICONINDEX or SHGFI_SMALLICON);
  if ImageListHandle <> 0 then
  begin
    if FSystemSmallImageList = 0 then
      FSystemSmallImageList := HIMAGELIST(ImageListHandle);
    Result := Info.iIcon;
  end;
  // Fehlende/offline Symbole nicht dauerhaft cachen: nach erneutem
  // Verbinden des Laufwerks kann das Symbol beim nächsten Zeichnen erscheinen.
  if (Result >= 0) and Assigned(FFolderTabIconCache) then
    FFolderTabIconCache.AddOrSetValue(CacheKey, Result);
end;

procedure TFreePDF64_Form.UpdateFolderTabImages(Side: Integer; Index: Integer);
const
  // TCM-Nachrichten beginnen bei TCM_FIRST ($1300), nicht bei WM_USER.
  TCM_FIRST_LOCAL = $1300;
  TCM_GETIMAGELIST_LOCAL = TCM_FIRST_LOCAL + 2;
  TCM_SETIMAGELIST_LOCAL = TCM_FIRST_LOCAL + 3;
  TCM_GETITEMW_LOCAL = TCM_FIRST_LOCAL + 60;
  TCM_SETITEMW_LOCAL = TCM_FIRST_LOCAL + 61;
  TCIF_IMAGE_LOCAL = $0002;
var
  T: TTabControl;
  I, First, Last, ImageIndex: Integer;
  Item: TFolderTabItem;
  Changed: Boolean;
begin
  if (Side < 1) or (Side > 2) or not Assigned(FFolderTabs[Side]) or
     not Assigned(FFolderTabPaths[Side]) then Exit;
  T := FFolderTabs[Side];
  if not T.HandleAllocated then Exit;

  Last := Min(FFolderTabPaths[Side].Count, T.Tabs.Count) - 1;
  if Last < 0 then Exit;
  First := 0;
  Changed := False;
  if FSystemSmallImageList = 0 then
  begin
    if (Index >= 0) and (Index <= Last) then
      FolderTabImageIndex(FFolderTabPaths[Side][Index])
    else FolderTabImageIndex(FFolderTabPaths[Side][0]);
  end;
  if (FSystemSmallImageList <> 0) and
     (HIMAGELIST(SendMessage(T.Handle, TCM_GETIMAGELIST_LOCAL, 0, 0)) <>
      FSystemSmallImageList) then
  begin
    SendMessage(T.Handle, TCM_SETIMAGELIST_LOCAL, 0, LPARAM(FSystemSmallImageList));
    // Neues natives Fenster: alle Symbole einmal wiederherstellen.
    Index := -1;
    Changed := True;
  end;
  if (Index >= 0) and (Index <= Last) then
  begin
    First := Index;
    Last := Index;
  end;
  for I := First to Last do
  begin
    ImageIndex := FolderTabImageIndex(FFolderTabPaths[Side][I]);
    FillChar(Item, SizeOf(Item), 0);
    Item.mask := TCIF_IMAGE_LOCAL;
    if (SendMessage(T.Handle, TCM_GETITEMW_LOCAL, I, LPARAM(@Item)) = 0) or
       (Item.iImage <> ImageIndex) then
    begin
      Item.iImage := ImageIndex;
      SendMessage(T.Handle, TCM_SETITEMW_LOCAL, I, LPARAM(@Item));
      Changed := True;
    end;
  end;
  if Changed then T.Invalidate;
end;

procedure TFreePDF64_Form.FolderTabDraw(Control: TCustomTabControl;
  TabIndex: Integer; const Rect: TRect; Active: Boolean);
var
  T: TTabControl;
  R, TextR, PrefixR: TRect;
  S, Prefix, Remainder: string;
  Inset, IconW, IconH, IconX, IconY, Gap, ImageIndex: Integer;
  NativeItem: TFolderTabItem;
  PrefixSize: TSize;
  Theme: HTHEME;
begin
  T := TTabControl(Control);
  if (TabIndex < 0) or (TabIndex >= T.Tabs.Count) then Exit;
  R := Rect;
  Inset := MulDiv(5, CurrentPPI, 96);
  T.Canvas.Font.Assign(T.Font);
  T.Canvas.Brush.Style := bsSolid;
  if Active then
  begin
    T.Canvas.Brush.Color := RGB(220, 236, 255);
    T.Canvas.Font.Color := RGB(23, 75, 131);
  end
  else
  begin
    T.Canvas.Brush.Color := clBtnFace;
    T.Canvas.Font.Color := clBtnText;
  end;
  T.Canvas.FillRect(R);
  if Active then
  begin
    // Flat-SpeedButton im gedrueckten Zustand: Toolbar / Button / Checked.
    Theme := OpenThemeData(T.Handle, 'TOOLBAR');
    if Theme <> 0 then
    try
      DrawThemeBackground(Theme, T.Canvas.Handle, 1, 5, R, nil);
      T.Canvas.Font.Color := clBtnText;
    finally
      CloseThemeData(Theme);
    end;
  end;
  S := TrimRight(T.Tabs[TabIndex]);
  ImageIndex := -1;
  NativeItem := Default(TFolderTabItem);
  NativeItem.mask := $0002; // TCIF_IMAGE
  if SendMessage(T.Handle, $1300 + 60, TabIndex, LPARAM(@NativeItem)) <> 0 then
    ImageIndex := NativeItem.iImage;
  IconW := 0;
  IconH := 0;
  if (ImageIndex >= 0) and (FSystemSmallImageList <> 0) and
     ImageList_GetIconSize(FSystemSmallImageList, IconW, IconH) and
     (R.Width >= IconW + 2 * Inset) then
  begin
    IconX := R.Left + Inset;
    IconY := R.Top + (R.Height - IconH) div 2;
    ImageList_Draw(FSystemSmallImageList, ImageIndex, T.Canvas.Handle,
      IconX, IconY, ILD_TRANSPARENT);
  end
  else
    IconW := 0;

  Gap := MulDiv(5, CurrentPPI, 96);
  TextR := R;
  TextR.Left := Min(TextR.Right, TextR.Left + Inset + IconW);
  if IconW > 0 then Inc(TextR.Left, Gap);
  TextR.Right := Max(TextR.Left, TextR.Right - Inset);
  SetBkMode(T.Canvas.Handle, TRANSPARENT);

  // Keep the drive prefix including its backslash visible.
  // Only the directory name may be shortened with an ellipsis.
  if (Length(S) >= 3) and (S[2] = ':') and (S[3] = '\') then
  begin
    Prefix := Copy(S, 1, 3);
    Remainder := Copy(S, 4, MaxInt);
    GetTextExtentPoint32(T.Canvas.Handle, PChar(Prefix), Length(Prefix), PrefixSize);
    PrefixR := TextR;
    PrefixR.Right := Min(TextR.Right, PrefixR.Left + PrefixSize.cx);
    DrawText(T.Canvas.Handle, PChar(Prefix), Length(Prefix), PrefixR,
      DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
    TextR.Left := Min(TextR.Right, TextR.Left + PrefixSize.cx);
    if Remainder <> '' then
      DrawText(T.Canvas.Handle, PChar(Remainder), Length(Remainder), TextR,
        DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
  end
  else
    DrawText(T.Canvas.Handle, PChar(S), Length(S), TextR,
      DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TFreePDF64_Form.FolderTabChange(Sender: TObject);
var T: TTabControl;
begin
  if FFolderTabBusy then Exit;
  T := TTabControl(Sender);
  if not SwitchFolderTab(T.Tag, T.TabIndex) then
  begin
    FFolderTabBusy := True;
    try T.TabIndex := FFolderTabIndex[T.Tag];
    finally FFolderTabBusy := False; end;
  end;
end;

function TFreePDF64_Form.FolderTabAt(T: TTabControl; X, Y: Integer): Integer;
var Hit: record Pt: TPoint; Flags: UINT; end;
begin
  Result := -1;
  if not PtInRect(T.ClientRect, Point(X, Y)) then Exit;
  if (T is TFolderStripTabControl) and
     (X >= TFolderStripTabControl(T).TabDisplayRight) then Exit;
  Hit.Pt := Point(X, Y);
  Hit.Flags := 0;
  Result := Integer(SendMessage(T.Handle, TCM_HITTEST, 0, LPARAM(@Hit)));
  if (Result < 0) and (T is TFolderStripTabControl) then
    Result := TFolderStripTabControl(T).PartialTabAt(X, Y);
end;

function TFreePDF64_Form.FolderTabEmptyAt(T: TTabControl; X, Y: Integer): Boolean;
var R: TRect; I: Integer;
begin
  Result := False;
  if (T.Tabs.Count = 0) or not PtInRect(T.ClientRect, Point(X, Y)) then Exit;
  if (T is TFolderStripTabControl) and
     (X >= TFolderStripTabControl(T).TabDisplayRight) then Exit;
  // Die gesamte freie Fläche der schmalen Registerkartenleiste nutzen.
  for I := 0 to T.Tabs.Count - 1 do
    if (SendMessage(T.Handle, TCM_GETITEMRECT, I, LPARAM(@R)) <> 0) and
       PtInRect(R, Point(X, Y)) then Exit;
  Result := True;
end;

procedure TFreePDF64_Form.FolderTabMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var T: TTabControl; I: Integer; H: string;
begin
  T := TTabControl(Sender);
  I := FolderTabAt(T, X, Y);
  H := '';
  if (I >= 0) and (I < FFolderTabPaths[T.Tag].Count) then
    H := FFolderTabPaths[T.Tag][I];
  if T.Hint <> H then
  begin
    Application.CancelHint;
    T.Hint := H;
  end;
end;

procedure TFreePDF64_Form.FolderTabMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var T: TTabControl;
begin
  T := TTabControl(Sender);
  if T.MultiLine and (Button = mbLeft) and not (ssDouble in Shift) and
     (FFolderTabDragIndex[T.Tag] >= 0) then Exit;
  FFolderTabDragIndex[T.Tag] := -1;
  if (Button = mbLeft) and not FFolderTabBusy and not TransferUIActive then
  begin
    if ssDouble in Shift then
    begin
      if FolderTabEmptyAt(T, X, Y) then
      begin
        FolderTabCommand(T.Tag, 1);
        Exit;
      end;
      FFolderTabMenuIndex[T.Tag] := FolderTabAt(T, X, Y);
      if (FFolderTabMenuIndex[T.Tag] >= 0) and
         (FFolderTabMenuIndex[T.Tag] < T.Tabs.Count) and
         (T.Tabs.Count > 1) and
         not FolderTabLocked(T.Tag, FFolderTabMenuIndex[T.Tag]) then
        FolderTabMenuClick(FFolderTabMenu[T.Tag].Items[7]);
      Exit;
    end;
    FFolderTabDragIndex[T.Tag] := FolderTabAt(T, X, Y);
    FFolderTabDragStart[T.Tag] := Point(X, Y);
  end;
end;

procedure TFreePDF64_Form.FolderTabMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var T: TTabControl; I, Side, FromIndex, Active: Integer; P: TPoint;
    Menu: TPopupMenu;
begin
  if Button = mbLeft then
  begin
    T := TTabControl(Sender);
    Side := T.Tag;
    FromIndex := FFolderTabDragIndex[Side];
    FFolderTabDragIndex[Side] := -1;
    if T.MultiLine then
    begin
      if (Abs(X - FFolderTabDragStart[Side].X) < Max(2, MulDiv(4, T.CurrentPPI, 96))) and
         (Abs(Y - FFolderTabDragStart[Side].Y) < Max(2, MulDiv(4, T.CurrentPPI, 96))) then Exit;
      FFolderTabClickIndex[Side] := -1;
    end;
    I := FolderTabAt(T, X, Y);
    if FFolderTabBusy or TransferUIActive or
       (FromIndex < 0) or (FromIndex >= T.Tabs.Count) or
       (I < 0) or (I >= T.Tabs.Count) or (I = FromIndex) then Exit;
    SyncFolderTab(Side);
    Active := FFolderTabIndex[Side];
    if Active = FromIndex then Active := I
    else if (FromIndex < Active) and (I >= Active) then Dec(Active)
    else if (FromIndex > Active) and (I <= Active) then Inc(Active);
    FFolderTabBusy := True;
    try
      FFolderTabPaths[Side].Move(FromIndex, I);
      FFolderTabNames[Side].Move(FromIndex, I);
      T.Tabs.Move(FromIndex, I);
      FFolderTabIndex[Side] := Active;
      T.TabIndex := Active;
    finally FFolderTabBusy := False; end;
    UpdateFolderTabImages(Side);
    Exit;
  end;
  if Button <> mbRight then Exit;
  T := TTabControl(Sender);
  Side := T.Tag;
  if FFolderTabBusy or TransferUIActive then Exit;
  I := FolderTabAt(T, X, Y);
  if (I < 0) or (I >= T.Tabs.Count) then
  begin
    if not FolderTabEmptyAt(T, X, Y) then Exit;
    I := -1;
  end;
  FFolderTabMenuIndex[Side] := I;
  if I < 0 then
  begin
    // Auf der freien Fläche die Registerkarten ohne Untermenü anzeigen.
    Menu := FFolderTabListPopup[Side];
    FillFolderTabList(Side, Menu.Items);
  end
  else
  begin
    Menu := FFolderTabMenu[Side];
    Menu.Items[5].Enabled := (T.Tabs.Count > 1);
    if FolderTabLocked(Side, I) then
      Menu.Items[3].Caption := 'Registerkarte entsperren'
    else Menu.Items[3].Caption := 'Registerkarte sperren';
    Menu.Items[7].Enabled := (T.Tabs.Count > 1) and not FolderTabLocked(Side, I);
    Menu.Items[8].Enabled := T.Tabs.Count > 1;
    FillFolderTabList(Side, Menu.Items, FFolderTabMenuFixedCount[Side]);
  end;
  Application.CancelHint;
  P := T.ClientToScreen(Point(X, Y));
  Menu.Popup(P.X, P.Y);
end;

procedure TFreePDF64_Form.FillFolderTabList(Side: Integer; Menu: TMenuItem;
  KeepCount: Integer);
var I: Integer; M: TMenuItem; Name, Path, InnerPath: string; S: TStringList;
begin
  // Nur die dynamischen Eintraege erneuern. Im Tab-Kontextmenue
  // bleiben alle festen Befehle und die Trennlinie erhalten.
  while Menu.Count > KeepCount do
    Menu.Items[Menu.Count - 1].Free;
  Menu.Tag := Side;
  for I := 0 to FFolderTabs[Side].Tabs.Count - 1 do
  begin
    Path := FFolderTabPaths[Side][I];
    if IsSupportedArchive(ExcludeTrailingPathDelimiter(Path)) then
    begin
      InnerPath := '';
      if (I = FFolderTabIndex[Side]) and Assigned(FZipViews[Side]) then
        InnerPath := FZipViews[Side].InnerPath
      else
      begin
        S := TStringList(FFolderTabPaths[Side].Objects[I]);
        if Assigned(S) and (S.Count >= 5) then InnerPath := S[0];
      end;
      if InnerPath <> '' then
        Path := IncludeTrailingPathDelimiter(Path) +
          StringReplace(InnerPath, '/', '\', [rfReplaceAll]);
    end;
    Name := FFolderTabNames[Side][I];
    if Name = '' then Name := Path
    else if Path <> '' then Name := Name + ' – ' + Path;
    if Name = '' then Name := TrimRight(FFolderTabs[Side].Tabs[I]);
    if FolderTabLocked(Side, I) then Name := '* ' + Name;
    M := TMenuItem.Create(Menu);
    M.Caption := StringReplace(Name, '&', '&&', [rfReplaceAll]);
    M.Tag := I;
    M.RadioItem := True;
    M.Checked := I = FFolderTabIndex[Side];
    M.OnClick := FolderTabListClick;
    Menu.Add(M);
  end;
end;

procedure TFreePDF64_Form.FolderTabListClick(Sender: TObject);
var M: TMenuItem; Side: Integer;
begin
  if FFolderTabBusy or TransferUIActive then Exit;
  M := TMenuItem(Sender);
  if not Assigned(M.Parent) then Exit;
  Side := M.Parent.Tag;
  if Side in [1, 2] then
    SwitchFolderTab(Side, M.Tag);
end;

procedure TFreePDF64_Form.FolderTabMenuClick(Sender: TObject);
var Side, Cmd, I, Active: Integer; T: TTabControl; Path, Name: string;
begin
  Side := TMenuItem(Sender).Tag div 10;
  Cmd := TMenuItem(Sender).Tag mod 10;
  if FFolderTabBusy or TransferUIActive then Exit;
  T := FFolderTabs[Side];
  I := FFolderTabMenuIndex[Side];
  if (I < 0) or (I >= T.Tabs.Count) then Exit;
  Active := FFolderTabIndex[Side];
  if Cmd = 8 then
  begin
    if FolderTabLocked(Side, I) then
    begin
      FFolderTabNames[Side].Objects[I] := nil;
      T.Tabs[I] := FolderTabVisualCaption(Side, I);
    end
    else
    begin
      FFolderTabNames[Side].Objects[I] := TObject(NativeInt(1));
      T.Tabs[I] := FolderTabVisualCaption(Side, I);
    end;
    UpdateFolderTabImages(Side, I);
    Exit;
  end;
  if Cmd = 7 then
  begin
    MoveFolderTabToOtherSide(Side, I);
    Exit;
  end;
  if Cmd = 6 then
  begin
    SyncFolderTab(Side);
    Active := FFolderTabIndex[Side];
    FFolderTabBusy := True;
    try
      for I := T.Tabs.Count - 1 downto 0 do
        if (I <> Active) and not FolderTabLocked(Side, I) then
        begin
          FFolderTabPaths[Side].Delete(I);
          FFolderTabNames[Side].Delete(I);
          T.Tabs.Delete(I);
          if I < Active then Dec(Active);
        end;
      FFolderTabIndex[Side] := Active;
      T.TabIndex := Active;
    finally FFolderTabBusy := False; end;
    Exit;
  end;
  if Cmd = 4 then
  begin
    Name := FFolderTabNames[Side][I];
    if Name = '' then
    begin
      Name := FolderTabVisualCaption(Side, I);
      if FolderTabLocked(Side, I) then Name := Copy(Name, 3, MaxInt);
    end;
    if not UniInputQuery('Registerkarte umbenennen', 'Name (leer = Verzeichnisname):', Name, '', False, False, T, -1, 150, True) then Exit;
    Name := Trim(Name);
    FFolderTabNames[Side][I] := Name;
    if Name = '' then
    begin
      Path := FFolderTabPaths[Side][I];
      Name := FolderTabDefaultCaption(Path);
      if Name = '' then Name := Path;
      if Name = '' then Name := 'Verzeichnis';
    end;
    if FolderTabLocked(Side, I) then Name := '* ' + Name;
    T.Tabs[I] := FitFolderTabCaption(Side, Name);
    UpdateFolderTabImages(Side, I);
    Exit;
  end;
  if (Cmd = 1) or (Cmd = 2) then
  begin
    if Cmd = 1 then I := Active;
    Path := FFolderTabPaths[Side][I];
    Name := FolderTabVisualCaption(Side, I);
    if FolderTabLocked(Side, I) then Name := Copy(Name, 3, MaxInt);
    if Cmd = 1 then
    begin
      Name := FolderTabDefaultCaption(Path);
      if Name = '' then Name := Path;
    end;
    if I = Active then CaptureFolderTabState(Side, I);
    FFolderTabBusy := True;
    try
      FFolderTabPaths[Side].Add(Path);
      if Assigned(FFolderTabPaths[Side].Objects[I]) then
      begin
        FFolderTabPaths[Side].Objects[FFolderTabPaths[Side].Count - 1] := TStringList.Create;
        TStringList(FFolderTabPaths[Side].Objects[FFolderTabPaths[Side].Count - 1]).Assign(
          TStringList(FFolderTabPaths[Side].Objects[I]));
      end;
      if Cmd = 2 then FFolderTabNames[Side].Add(FFolderTabNames[Side][I])
      else FFolderTabNames[Side].Add('');
      T.Tabs.Add(FitFolderTabCaption(Side, Name));
      T.TabIndex := Active;
    finally FFolderTabBusy := False; end;
    QueueFolderTabVisual(Side, T.Tabs.Count - 1);
    SwitchFolderTab(Side, T.Tabs.Count - 1);
  end
  else if (Cmd = 3) and (T.Tabs.Count > 1) and not FolderTabLocked(Side, I) then
  begin
    if I = Active then FolderTabCommand(Side, 2)
    else
    begin
      FFolderTabBusy := True;
      try
        FFolderTabPaths[Side].Delete(I);
        FFolderTabNames[Side].Delete(I);
        T.Tabs.Delete(I);
        if I < Active then Dec(Active);
        FFolderTabIndex[Side] := Active;
        T.TabIndex := Active;
      finally FFolderTabBusy := False; end;
    end;
  end;
end;

procedure TFreePDF64_Form.MoveFolderTabToOtherSide(Side, Index: Integer);
var Other, N, Active, Target: Integer; Path, Name, Caption: string;
    SourceTabs, DestTabs: TTabControl; SavedState: TStringList;
begin
  Other := 3 - Side;
  if FFolderTabBusy or TransferUIActive then Exit;
  SourceTabs := FFolderTabs[Side];
  DestTabs := FFolderTabs[Other];
  if (SourceTabs.Tabs.Count <= 1) or (Index < 0) or
     (Index >= SourceTabs.Tabs.Count) then Exit;
  SyncFolderTab(Side);
  SyncFolderTab(Other);
  Path := FFolderTabPaths[Side][Index];
  Name := FFolderTabNames[Side][Index];
  Caption := FolderTabVisualCaption(Side, Index);
  Active := FFolderTabIndex[Side];
  // Vor dem Entfernen eines aktiven Tabs muss ein Nachbartab erreichbar sein.
  if Index = Active then
  begin
    if Index > 0 then Target := Index - 1 else Target := 1;
    if not SwitchFolderTab(Side, Target) then Exit;
  end;
  N := DestTabs.Tabs.Count;
  FFolderTabBusy := True;
  try
    SavedState := nil;
    if Assigned(FFolderTabPaths[Side].Objects[Index]) then
    begin
      SavedState := TStringList.Create;
      SavedState.Assign(TStringList(FFolderTabPaths[Side].Objects[Index]));
    end;
    FFolderTabPaths[Other].AddObject(Path, SavedState);
    FFolderTabNames[Other].AddObject(Name, FFolderTabNames[Side].Objects[Index]);
    DestTabs.Tabs.Add(FitFolderTabCaption(Other, Caption));
    DestTabs.TabIndex := FFolderTabIndex[Other];
  finally FFolderTabBusy := False; end;
  // Erst nach erfolgreicher Navigation den Quelltab entfernen.
  if not SwitchFolderTab(Other, N) then
  begin
    FFolderTabBusy := True;
    try
      FFolderTabPaths[Other].Delete(N);
      FFolderTabNames[Other].Delete(N);
      DestTabs.Tabs.Delete(N);
      DestTabs.TabIndex := FFolderTabIndex[Other];
    finally FFolderTabBusy := False; end;
    SwitchFolderTab(Side, Active);
    Exit;
  end;
  Active := FFolderTabIndex[Side];
  FFolderTabBusy := True;
  try
    FFolderTabPaths[Side].Delete(Index);
    FFolderTabNames[Side].Delete(Index);
    SourceTabs.Tabs.Delete(Index);
    if Index < Active then Dec(Active);
    FFolderTabIndex[Side] := Active;
    SourceTabs.TabIndex := Active;
  finally FFolderTabBusy := False; end;
end;

procedure TFreePDF64_Form.FolderTabCommand(Side, Command: Integer);
var T: TTabControl; I, N, Target: Integer; Path, Name: string;
begin
  if FFolderTabBusy or TransferUIActive or
     not Assigned(FFolderTabs[Side]) then Exit;
  T := FFolderTabs[Side];
  SyncFolderTab(Side);
  I := FFolderTabIndex[Side];
  N := T.Tabs.Count;
  case Command of
    1: begin
      Path := FFolderTabPaths[Side][I];
      if IsSupportedArchive(ExcludeTrailingPathDelimiter(Path)) then
        Path := ExcludeTrailingPathDelimiter(Path);
      if not DirectoryExists(Path) and not (IsSupportedArchive(Path) and FileExists(Path)) then Exit;
      Name := FolderTabDefaultCaption(Path);
      if Name = '' then Name := Path;
      CaptureFolderTabState(Side, I);
      FFolderTabBusy := True;
      try
        FFolderTabPaths[Side].Add(Path);
        if Assigned(FZipViews[Side]) then
        begin
          FFolderTabPaths[Side].Objects[N] := TStringList.Create;
          TStringList(FFolderTabPaths[Side].Objects[N]).Assign(TStringList(FFolderTabPaths[Side].Objects[I]));
        end;
        FFolderTabNames[Side].Add('');
        T.Tabs.Add(FitFolderTabCaption(Side, Name));
        T.TabIndex := I;
      finally FFolderTabBusy := False; end;
      QueueFolderTabVisual(Side, N);
      SwitchFolderTab(Side, N);
    end;
    2: begin
      if (N <= 1) or FolderTabLocked(Side, I) then Exit;
      if I > 0 then Target := I - 1 else Target := 1;
      if not SwitchFolderTab(Side, Target) then Exit;
      FFolderTabBusy := True;
      try
        FFolderTabPaths[Side].Delete(I);
        FFolderTabNames[Side].Delete(I);
        T.Tabs.Delete(I);
        if Target > I then Dec(Target);
        FFolderTabIndex[Side] := Target;
        T.TabIndex := Target;
      finally FFolderTabBusy := False; end;
    end;
    3: SwitchFolderTab(Side, (I + 1) mod N);
    4: SwitchFolderTab(Side, (I + N - 1) mod N);
  end;
end;

procedure TFreePDF64_Form.InitDriveBars;
var
  Side: Integer;
begin
  if Assigned(FDriveTimer) then Exit;
  for Side := 1 to 2 do
  begin
    FDriveBars[Side] := TScrollBox.Create(Self);
    with FDriveBars[Side] do
    begin
      if Side = 1 then Parent := PanelL else Parent := PanelLMDShellList2;
      ParentColor := False;
      Color := clBtnFace;
      BorderStyle := bsNone;
      VertScrollBar.Visible := False;
      HorzScrollBar.Visible := False;
      AutoScroll := False;
      Height := MulDiv(22, Self.CurrentPPI, 96);
      Top := 0;
      Align := alTop;
      ParentFont := False;
      Font.Name := LMDShellList1.Font.Name;
      Font.Size := 10;
      Font.Style := [];
      DoubleBuffered := True;
      TabStop := False;
      Tag := Side;
      OnResize := DriveBarResize;
    end;
  end;
  RebuildDriveBars(DriveBarMask);
  FDriveTimer := TTimer.Create(Self);
  FDriveTimer.Interval := 1000;
  FDriveTimer.OnTimer := DriveBarTick;
  DriveBarTick(nil);
end;

procedure TFreePDF64_Form.RebuildDriveBars(AMask: DWORD);
var
  Side, I, X, H, W: Integer;
  B: TSpeedButton;
  Root: string;
  Info: TSHFileInfo;
  procedure AddButton(AIndex: Integer; const ACaption, AHint: string; AWidth: Integer);
  begin
    B := TSpeedButton.Create(FDriveBars[Side]);
    B.Parent := FDriveBars[Side];
    B.SetBounds(X, 0, AWidth, H);
    B.Caption := ACaption;
    B.Hint := AHint;
    B.ShowHint := True;
    B.Flat := True;
    B.Tag := Side * 100 + AIndex;
    B.OnClick := DriveBarClick;
    B.OnMouseUp := DriveBarMouseUp;
    Inc(X, AWidth);
  end;
begin
  FDriveMask := AMask;
  FDrivePaintMask := FDriveOfflineMask;
  for Side := 1 to 2 do
  begin
    FDriveBars[Side].DisableAlign;
    try
      FDriveInfo[Side] := nil;
      while FDriveBars[Side].ControlCount > 0 do
        FDriveBars[Side].Controls[0].Free;
      FillChar(FDriveButtons[Side], SizeOf(FDriveButtons[Side]), 0);
      FDriveRoots[Side] := '';
      X := 0;
      H := MulDiv(22, CurrentPPI, 96);
      W := MulDiv(34, CurrentPPI, 96);
      for I := 0 to 25 do
        if (AMask and (DWORD(1) shl I)) <> 0 then
        begin
          Root := Char(Ord('A') + I) + ':\';
          AddButton(I, Copy(Root, 1, 1), Root, W);
          B.GroupIndex := Side;
          B.AllowAllUp := True;
          FDriveButtons[Side,I] := B;
          // Shell-Symbol ohne Zugriff auf den Datenträger abfragen.
          FillChar(Info, SizeOf(Info), 0);
          if SHGetFileInfo(PChar(Root), FILE_ATTRIBUTE_DIRECTORY, Info,
            SizeOf(Info), SHGFI_ICON or SHGFI_SMALLICON or SHGFI_USEFILEATTRIBUTES) <> 0 then
          begin
            if Info.hIcon <> 0 then
            try
              B.Glyph.Width := MulDiv(16, CurrentPPI, 96);
              B.Glyph.Height := B.Glyph.Width;
              B.Glyph.Canvas.Brush.Color := clBtnFace;
              B.Glyph.Canvas.FillRect(Rect(0, 0, B.Glyph.Width, B.Glyph.Height));
              DrawIconEx(B.Glyph.Canvas.Handle, 0, 0, Info.hIcon,
                B.Glyph.Width, B.Glyph.Height, 0, 0, DI_NORMAL);
            finally
              DestroyIcon(Info.hIcon);
            end;
          end;
          if (FDriveOfflineMask and (DWORD(1) shl I)) <> 0 then
          begin
            if B.Glyph.Empty then
            begin
              B.Glyph.Width := MulDiv(16, CurrentPPI, 96);
              B.Glyph.Height := B.Glyph.Width;
              B.Glyph.Canvas.Brush.Color := clBtnFace;
              B.Glyph.Canvas.FillRect(Rect(0, 0, B.Glyph.Width, B.Glyph.Height));
            end;
            B.Glyph.Canvas.Pen.Color := clRed;
            B.Glyph.Canvas.Pen.Width := Max(2, MulDiv(2, CurrentPPI, 96));
            B.Glyph.Canvas.MoveTo(B.Glyph.Width div 2, B.Glyph.Height div 2);
            B.Glyph.Canvas.LineTo(B.Glyph.Width-1, B.Glyph.Height-1);
            B.Glyph.Canvas.MoveTo(B.Glyph.Width-1, B.Glyph.Height div 2);
            B.Glyph.Canvas.LineTo(B.Glyph.Width div 2, B.Glyph.Height-1);
          end;
        end;
      AddButton(26, 'Netz', 'Netzwerkumgebung', MulDiv(36, CurrentPPI, 96));
      B.GroupIndex := Side;
      B.AllowAllUp := True;
      FDriveButtons[Side,26] := B;
      AddButton(27, '\', 'Stammverzeichnis', MulDiv(16, CurrentPPI, 96));
      AddButton(28, '..', 'Eine Ebene nach oben', MulDiv(18, CurrentPPI, 96));
      FDriveInfo[Side] := TLabel.Create(FDriveBars[Side]);
      FDriveInfo[Side].Parent := FDriveBars[Side];
      FDriveInfo[Side].Left := X + MulDiv(6, CurrentPPI, 96);
      FDriveInfo[Side].AutoSize := False;
      FDriveInfo[Side].Layout := tlCenter;
      FDriveInfo[Side].EllipsisPosition := epEndEllipsis;
      FDriveInfo[Side].Caption := '';
      FDriveInfo[Side].SetBounds(FDriveInfo[Side].Left, 0,
        Max(0, FDriveBars[Side].ClientWidth - FDriveInfo[Side].Left), H);
      FDriveInfo[Side].Anchors := [akLeft, akTop];
    finally
      FDriveBars[Side].EnableAlign;
    end;
    LayoutDriveBar(Side);
  end;
end;

procedure TFreePDF64_Form.DriveBarResize(Sender: TObject);
begin
  if Sender is TScrollBox then
    LayoutDriveBar(TScrollBox(Sender).Tag);
end;

procedure TFreePDF64_Form.LayoutDriveBar(Side: Integer);
var
  Bar: TScrollBox;
  L: TLabel;
  I, X, Y, H, Gap, W, TextW, NewH: Integer;
  C: TControl;
  Measure: TBitmap;
begin
  if (Side < 1) or (Side > 2) then Exit;
  if csDestroying in ComponentState then Exit;
  Bar := FDriveBars[Side];
  L := FDriveInfo[Side];
  if not Assigned(Bar) or not Assigned(L) then Exit;
  if Bar.ClientWidth <= 0 then Exit;
  // Die Breite mit der tatsächlich verwendeten Schrift ermitteln.
  Measure := TBitmap.Create;
  try
    Measure.Canvas.Font.Assign(L.Font);
    TextW := Measure.Canvas.TextWidth(L.Caption);
  finally
    Measure.Free;
  end;
  H := MulDiv(22, CurrentPPI, 96);
  Gap := MulDiv(6, CurrentPPI, 96);
  W := Bar.ClientWidth;
  X := 0;
  Y := 0;
  Bar.OnResize := nil;
  Bar.DisableAlign;
  try
    for I := 0 to Bar.ControlCount - 1 do
    begin
      C := Bar.Controls[I];
      if not (C is TSpeedButton) then Continue;
      if (X > 0) and (X + C.Width > W) then
      begin
        X := 0;
        Inc(Y, H);
      end;
      if (C.Left <> X) or (C.Top <> Y) then
        C.SetBounds(X, Y, C.Width, H);
      Inc(X, C.Width);
    end;
    if (L.Caption <> '') and (X + Gap + TextW + Gap > W) then
    begin
      X := 0;
      Inc(Y, H);
    end;
    Inc(X, Gap);
    if (L.Left <> X) or (L.Top <> Y) or
       (L.Width <> Max(0, W - X)) or (L.Height <> H) then
      L.SetBounds(X, Y, Max(0, W - X), H);
    NewH := Y + H;
    if Bar.Height <> NewH then Bar.Height := NewH;
  finally
    Bar.EnableAlign;
    Bar.OnResize := DriveBarResize;
  end;
end;

// Tastaturauswahl verwendet dieselbe Navigation wie die Laufwerksleiste.
procedure TDriveChoiceForm.CMDialogKey(var Msg: TCMDialogKey);
begin
  if Msg.CharCode = VK_RETURN then
  begin
    ConfirmChoice;
    Msg.Result := 1;
  end
  else if Msg.CharCode = VK_ESCAPE then
  begin
    SelectedCommand := 0;
    ModalResult := mrCancel;
    Msg.Result := 1;
  end
  else inherited;
end;

procedure TDriveChoiceForm.ChoiceDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  C: TCanvas;
  Cmd, ImageIndex: Integer;
  TextRect: TRect;
  S: string;
begin
  if (Index < 0) or (Index >= Choices.Items.Count) then Exit;
  C := Choices.Canvas;
  C.FillRect(Rect);

  Cmd := NativeInt(Choices.Items.Objects[Index]);
  if (Cmd >= Low(DriveIconIndices)) and (Cmd <= High(DriveIconIndices)) then
  begin
    ImageIndex := DriveIconIndices[Cmd];
    if ImageIndex >= 0 then
      DriveIcons.Draw(C, Rect.Left + IconInset,
        Rect.Top + (Rect.Height - DriveIcons.Height) div 2, ImageIndex);
  end;

  TextRect := Rect;
  Inc(TextRect.Left, IconInset + DriveIcons.Width + IconGap);
  TextRect.Right := Max(TextRect.Left, TextRect.Right - IconInset);
  S := Choices.Items[Index];
  SetBkMode(C.Handle, TRANSPARENT);
  DrawText(C.Handle, PChar(S), Length(S), TextRect,
    DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

procedure TDriveChoiceForm.ChoiceLabelsTick(Sender: TObject);
var Main: TFreePDF64_Form; I, Cmd, Selected, Top: Integer; S: string;
    Pending: Boolean;
begin
  if not (Owner is TFreePDF64_Form) then Exit;
  Main := TFreePDF64_Form(Owner);
  Main.RefreshDriveLabels(Main.FDriveMask, False);
  Selected := Choices.ItemIndex;
  Top := Choices.TopIndex;
  Pending := False;
  for I := 0 to Choices.Items.Count - 1 do
  begin
    Cmd := NativeInt(Choices.Items.Objects[I]);
    if (Cmd < 1) or (Cmd > 27) then Continue;
    if (Cmd <= 26) and Assigned(Main.FDriveLabelJobs[Cmd - 1]) then Pending := True;
    S := Main.DriveChoiceCaption(Cmd - 1);
    if Choices.Items[I] <> S then
    begin
      Choices.Items[I] := S;
      Choices.Items.Objects[I] := TObject(NativeInt(Cmd));
    end;
  end;
  if Choices.ItemIndex <> Selected then Choices.ItemIndex := Selected;
  if (Top >= 0) and (Choices.TopIndex <> Top) then Choices.TopIndex := Top;
  if not Pending and (Sender is TTimer) then TTimer(Sender).Enabled := False;
end;

procedure TDriveChoiceForm.ConfirmChoice;
begin
  if Choices.ItemIndex < 0 then Exit;
  SelectedCommand := NativeInt(Choices.Items.Objects[Choices.ItemIndex]);
  ModalResult := mrOk;
end;

procedure TDriveChoiceForm.ChoiceKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  I: Integer;
begin
  case Key of
    VK_ESCAPE: begin Key := 0; ModalResult := mrCancel; end;
    VK_RETURN: begin Key := 0; ConfirmChoice; end;
    Ord('A')..Ord('Z'):
      if Shift = [] then
      begin
        for I := 0 to Choices.Items.Count - 1 do
          if NativeInt(Choices.Items.Objects[I]) = Key - Ord('A') + 1 then
          begin
            Choices.ItemIndex := I;
            ConfirmChoice;
            Break;
          end;
        Key := 0;
      end;
  end;
end;

procedure TDriveChoiceForm.ChoiceMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  if Button <> mbLeft then Exit;
  I := Choices.ItemAtPos(Point(X, Y), True);
  if I < 0 then Exit;
  Choices.ItemIndex := I;
  ConfirmChoice;
end;

procedure TDriveChoiceForm.ChoiceDeactivate(Sender: TObject);
begin
  if ModalResult = mrNone then ModalResult := mrCancel;
end;

procedure TFreePDF64_Form.WMDriveChoice(var Msg: TMessage);
begin
  if FormLoaded and not TransferUIActive then ShowDriveChoice(Integer(Msg.WParam));
end;

procedure TFreePDF64_Form.ShowDriveChoice(Side: Integer);
var
  Popup: TDriveChoiceForm;
  I, Cmd, Current, Row: Integer;
  CaptionText: string;
  Pt: TPoint;
  Work: TRect;
  B: TSpeedButton;
  GlyphCopy: TBitmap;
  LabelTimer: TTimer;
begin
  if not FormLoaded or (Side < 1) or (Side > 2) or FDriveMenuActive then Exit;
  if not Assigned(FDriveBars[Side]) then Exit;
  FDriveMenuActive := True;
  Cmd := 0;
  try
    RefreshDriveLabels(FDriveMask, True);
    Popup := TDriveChoiceForm.CreateNew(Self);
    try
      Popup.BorderStyle := bsNone;
      Popup.Position := poDesigned;
      Popup.PopupMode := pmExplicit;
      Popup.PopupParent := Self;
      Popup.Color := clBtnFace;
      Popup.Font.Assign(FDriveBars[Side].Font);
      // Bereits vorhandene Laufwerkssymbole nutzen, ohne Shell-Abfragen.
      Popup.DriveIcons := TImageList.Create(Popup);
      Popup.DriveIcons.Width := MulDiv(16, Self.CurrentPPI, 96);
      Popup.DriveIcons.Height := Popup.DriveIcons.Width;
      Popup.DriveIcons.DrawingStyle := dsTransparent;
      Popup.DriveIcons.BkColor := clNone;
      Popup.IconInset := MulDiv(5, Self.CurrentPPI, 96);
      Popup.IconGap := MulDiv(6, Self.CurrentPPI, 96);
      for I := Low(Popup.DriveIconIndices) to High(Popup.DriveIconIndices) do
        Popup.DriveIconIndices[I] := -1;

      Popup.Choices := TListBox.Create(Popup);
      Popup.Choices.Parent := Popup;
      Popup.Choices.Color := clBtnFace;
      Popup.Choices.Font.Color := clBtnText;
      Popup.Choices.Align := alClient;
      Popup.Choices.OnKeyDown := Popup.ChoiceKeyDown;
      Popup.Choices.OnMouseUp := Popup.ChoiceMouseUp;

      Popup.Choices.Style := lbOwnerDrawFixed;
      Popup.Choices.OnDrawItem := Popup.ChoiceDrawItem;
      Popup.Choices.Canvas.Font.Assign(Popup.Choices.Font);
      Popup.Choices.ItemHeight := Max(Popup.DriveIcons.Height,
        Popup.Choices.Canvas.TextHeight('Ag')) + MulDiv(4, Self.CurrentPPI, 96);

      Current := -1;
      for I := 0 to 26 do
      begin
        B := FDriveButtons[Side,I];
        if not Assigned(B) then Continue;
        CaptionText := DriveChoiceCaption(I);
        // AddMasked darf nur die Kopie, nicht das Originalsymbol verändern.
        if not B.Glyph.Empty then
        begin
          GlyphCopy := TBitmap.Create;
          try
            if (B.Glyph.Width = Popup.DriveIcons.Width) and
               (B.Glyph.Height = Popup.DriveIcons.Height) then
              GlyphCopy.Assign(B.Glyph)
            else
            begin
              GlyphCopy.SetSize(Popup.DriveIcons.Width, Popup.DriveIcons.Height);
              GlyphCopy.Canvas.Brush.Color := clBtnFace;
              GlyphCopy.Canvas.FillRect(Rect(0, 0, GlyphCopy.Width, GlyphCopy.Height));
              GlyphCopy.Canvas.StretchDraw(Rect(0, 0, GlyphCopy.Width, GlyphCopy.Height),
                B.Glyph);
            end;
            Popup.DriveIconIndices[I + 1] :=
              Popup.DriveIcons.AddMasked(GlyphCopy, clBtnFace);
          finally
            GlyphCopy.Free;
          end;
        end;
        Row := Popup.Choices.Items.AddObject(CaptionText, TObject(NativeInt(I + 1)));
        if B.Down then Current := Row;
      end;
      if Popup.Choices.Items.Count = 0 then Exit;
      if Current < 0 then Current := 0;
      Popup.Choices.ItemIndex := Current;
      Popup.ActiveControl := Popup.Choices;
      Pt := FDriveBars[Side].ClientToScreen(Point(0, FDriveBars[Side].ClientHeight));
      Work := Screen.MonitorFromPoint(Pt).WorkareaRect;
      Popup.ClientWidth := Min(Work.Right - Work.Left, MulDiv(250, Self.CurrentPPI, 96));
      Popup.ClientHeight := Min(Work.Bottom - Work.Top,
        Popup.Choices.Items.Count * Popup.Choices.ItemHeight + MulDiv(4, Self.CurrentPPI, 96));
      Popup.Left := Max(Work.Left, Min(Pt.X, Work.Right - Popup.Width));
      Popup.Top := Max(Work.Top, Min(Pt.Y, Work.Bottom - Popup.Height));
      Popup.SelectedCommand := 0;
      LabelTimer := TTimer.Create(Popup);
      LabelTimer.Enabled := False;
      LabelTimer.Interval := 100;
      LabelTimer.OnTimer := Popup.ChoiceLabelsTick;
      LabelTimer.Enabled := True;
      try
        Popup.ShowModal;
        Cmd := Popup.SelectedCommand;
      finally
        LabelTimer.Enabled := False;
      end;
    finally
      Popup.Free;
    end;
  finally
    FDriveMenuActive := False;
  end;
  if (Cmd >= 1) and (Cmd <= 27) then
    PostMessage(Handle, WM_APP + 196, Side, Cmd - 1);
end;

procedure TFreePDF64_Form.WMDriveNavigate(var Msg: TMessage);
begin
  if FormLoaded and not TransferUIActive then
    SelectDrive(Integer(Msg.WParam), Integer(Msg.LParam));
end;

procedure TFreePDF64_Form.DriveBarClick(Sender: TObject);
var
  Side, Index, N: Integer;
  Root: string;
  T: TTabControl;
begin
  Side := TSpeedButton(Sender).Tag div 100;
  Index := TSpeedButton(Sender).Tag mod 100;
  if (Index in [0..25]) and (GetKeyState(VK_CONTROL) < 0) then
  begin
    if not (Side in [1, 2]) then Exit;
    try
      if FFolderTabBusy or TransferUIActive or
         not Assigned(FFolderTabs[Side]) then Exit;
      Root := Char(Ord('A') + Index) + ':\';
      SyncFolderTab(Side);
      T := FFolderTabs[Side];
      N := T.Tabs.Count;
      FFolderTabBusy := True;
      try
        FFolderTabPaths[Side].Add(Root);
        FFolderTabNames[Side].Add('');
        T.Tabs.Add(FitFolderTabCaption(Side, FolderTabDefaultCaption(Root)));
      finally
        FFolderTabBusy := False;
      end;
      if not SwitchFolderTab(Side, N) then
      begin
        FFolderTabBusy := True;
        try
          FFolderTabPaths[Side].Delete(N);
          FFolderTabNames[Side].Delete(N);
          T.Tabs.Delete(N);
          T.TabIndex := FFolderTabIndex[Side];
        finally
          FFolderTabBusy := False;
        end;
      end;
    finally
      NormalizeDriveSelection;
    end;
    Exit;
  end;
  SelectDrive(Side, Index);
end;

procedure TFreePDF64_Form.SelectDrive(Side, Index: Integer);
var
  Folder: TLMDShellFolder;
  List: TLMDShellList;
  Root, OtherPath, TargetPath: string;
  OtherFolder: TLMDShellFolder;
  Tree: TLMDShellTree;
  Node: TTreeNode;
begin
  if not (Side in [1, 2]) then Exit;
  Inc(FNavigationVisualHold);
  try
  if Assigned(FZipViews[Side]) then
  begin
    if Index in [27, 28] then
    begin
      if Index = 27 then FZipViews[Side].NavigateRoot
      else FZipViews[Side].NavigateUp;
      if FZipViews[Side].ListView.CanFocus then
        FZipViews[Side].ListView.SetFocus;
      Exit;
    end;
    if not (Index in [0..26]) then Exit;
    ZipClosePane(Side, True);
  end;
  if Side = 1 then begin Folder := LMDShellFolder1; List := LMDShellList1; end
  else begin Folder := LMDShellFolder2; List := LMDShellList2; end;
    case Index of
      0..25:
        begin
          Root := Char(Ord('A') + Index) + ':\';
          TargetPath := Root;
          if Side = 1 then OtherFolder := LMDShellFolder2
          else OtherFolder := LMDShellFolder1;
          OtherPath := '';
          if Assigned(OtherFolder.ActiveFolder) then
            OtherPath := OtherFolder.ActiveFolder.PathName;
          if not Assigned(FZipViews[3 - Side]) and
             SameText(ExtractFileDrive(OtherPath), Copy(Root, 1, 2)) then
            TargetPath := OtherPath;
          FavClose;
          // Erst Fokus setzen, dann den vollständigen Zielpfad öffnen.
          if List.CanFocus then List.SetFocus;
          Folder.ChDir(TargetPath);
          FStatusUpdateSides := FStatusUpdateSides or Side;
          if not FStatusUpdatePending then
            FStatusUpdatePending := PostMessage(Handle, WM_APP + 175, 0, 0);
          if List.CanFocus then List.SetFocus;
        end;
      26:
        begin
          FavClose;
          // Den vorhandenen Shell-Baum verwenden, auch wenn er ausgeblendet ist.
          if Side = 1 then Tree := LMDShellTree1 else Tree := LMDShellTree2;
          // Für NETZ den Baum vorübergehend mit dem Dateifenster verbinden.
          if Tree.Folder <> Folder then Tree.Folder := Folder;
          try
          // Handle auch bei ausgeblendetem Baum anlegen.
          if Tree.Handle = 0 then Exit;
          Node := TDriveTreeAccess(Tree).Items.GetFirstNode;
          while Assigned(Node) do
          begin
            if ((Node.Level = 0) or ((Node.Level = 1) and
                Assigned(Node.Parent) and SameText(Node.Parent.Text, 'Desktop'))) and
               (SameText(Node.Text, 'Netzwerk') or
                SameText(Node.Text, 'Netzwerkumgebung') or
                SameText(Node.Text, 'Network')) then Break;
            Node := Node.GetNext;
          end;
          if Assigned(Node) then
            Tree.Selected := Node
          else
            MessageDlg('Die Netzwerkumgebung wurde im Verzeichnisbaum nicht gefunden.',
              mtInformation, [mbOK], 0);
          finally
            UpdateTreeFolderLinks;
          end;
          if List.CanFocus then List.SetFocus;
        end;
      27: if Assigned(Folder.ActiveFolder) then
          begin
            Root := ExtractFileDrive(Folder.ActiveFolder.PathName);
            if Root <> '' then
              if Side = 1 then NavigateRootL else NavigateRootR;
          end;
      28: ParentNavigate(List);
    end;
    if List.CanFocus then List.SetFocus;
    NormalizeDriveSelection;
  finally
    Dec(FNavigationVisualHold);
    QueueNavigationVisuals(Side);
  end;
end;

function TFreePDF64_Form.DriveSpaceCaption(const Root: string): string;
var I: Integer; NowTick: UInt64; FreeBytes, TotalBytes: Int64;
    Name, Text: string; HaveSpace: Boolean;
begin
  Result := Root;
  if Length(Root) <> 2 then Exit;
  I := Ord(Root[1]) - Ord('A');
  if (I < 0) or (I > 25) then Exit;
  if GetDriveType(PChar(Root + '\')) <> DRIVE_FIXED then Exit;
  NowTick := GetTickCount64;
  // Beide Dateifenster teilen die Abfrage desselben Laufwerks.
  if Assigned(FDriveSpaceJobs[I]) and
     FDriveSpaceJobs[I].TryRead(Name, FreeBytes, TotalBytes, HaveSpace) then
  begin
    FDriveSpaceJobs[I] := nil;
    Text := Root;
    if Name <> '' then Text := '[' + Name + ']';
    if HaveSpace then
      Text := Text + Format(' %.2f G frei von %.2f G',
        [FreeBytes / OneGB, TotalBytes / OneGB]);
    FDriveSpaceText[I] := Text;
  end;
  if not Assigned(FDriveSpaceJobs[I]) and
     ((FDriveSpaceTicks[I] = 0) or (NowTick - FDriveSpaceTicks[I] >= 10000)) then
  begin
    FDriveSpaceTicks[I] := NowTick;
    try
      FDriveSpaceJobs[I] := NewDriveSpaceJob(Root);
    except
      // Keinen synchronen Datentraegerzugriff als Rueckfall ausloesen.
    end;
  end;
  if FDriveSpaceText[I] <> '' then Result := FDriveSpaceText[I];
end;

procedure TFreePDF64_Form.UpdateDriveBarView(Side: Integer; NavigationOnly: Boolean);
var I: Integer;
  Root, CaptionText: string;
  Folder: TLMDShellFolder;
begin
  if not Assigned(FDriveInfo[Side]) then Exit;
  if Side = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;
  Root := '';
  if Assigned(FZipViews[Side]) then
    Root := UpperCase(ExtractFileDrive(FZipViews[Side].ArchivePath))
  else if Assigned(Folder.ActiveFolder) then
    Root := UpperCase(ExtractFileDrive(Folder.ActiveFolder.PathName));
  // Unterverzeichnisse desselben Laufwerks aendern die Leiste nicht.
  if NavigationOnly and (Length(Root) = 2) and (Root = FDriveRoots[Side]) then
  begin
    I := Ord(Root[1]) - Ord('A');
    if (I >= 0) and (I <= 25) and Assigned(FDriveButtons[Side,I]) and
       FDriveButtons[Side,I].Down then Exit;
  end;
  for I := 0 to 25 do
    if Assigned(FDriveButtons[Side,I]) then
    begin
      if FDriveButtons[Side,I].Down <> (Root = Char(Ord('A') + I) + ':') then
        FDriveButtons[Side,I].Down := Root = Char(Ord('A') + I) + ':';
      if FDriveButtons[Side,I].Caption <> Char(Ord('A') + I) then
        FDriveButtons[Side,I].Caption := Char(Ord('A') + I);
      if (FDriveOfflineMask and (DWORD(1) shl I)) <> 0 then
        CaptionText := Char(Ord('A') + I) + ': – Netzlaufwerk nicht erreichbar oder nicht verbunden'
      else
        CaptionText := Char(Ord('A') + I) + ':\';
      if FDriveButtons[Side,I].Hint <> CaptionText then
        FDriveButtons[Side,I].Hint := CaptionText;
    end;
  if Assigned(FDriveButtons[Side,26]) then
  begin
    if Assigned(Folder.ActiveFolder) then
      FDriveButtons[Side,26].Down :=
        SameText(Folder.ActiveFolder.PathName, '::{F02C1A0D-BE21-4350-88B0-7367FC96EF3C}') or
        SameText(Folder.ActiveFolder.DisplayName, 'Netzwerk') or
        SameText(Folder.ActiveFolder.DisplayName, 'Netzwerkumgebung') or
        SameText(Folder.ActiveFolder.DisplayName, 'Network')
    else FDriveButtons[Side,26].Down := False;
  end;
  // Ergebnisse im regulaeren Timer abholen; hier nie auf Datentraeger warten.
  FDriveRoots[Side] := Root;
  CaptionText := DriveSpaceCaption(Root);
  if FDriveInfo[Side].Caption <> CaptionText then
  begin
    FDriveInfo[Side].Caption := CaptionText;
    FDriveInfo[Side].Hint := CaptionText;
    FDriveInfo[Side].ShowHint := True;
    LayoutDriveBar(Side);
  end;
end;

procedure TFreePDF64_Form.DriveBarTick(Sender: TObject);
var
  Side, I: Integer;
  Mask: DWORD;
  Root: string;
begin
  if csDestroying in ComponentState then Exit;
  if (GetTickCount64 < FListInputUntil[1]) or (GetTickCount64 < FListInputUntil[2]) then Exit;
  if FDriveMenuActive or FZipPilotActive or FFolderTabBusy or FPaneTabFocusSwitch or
     (FNavigationVisualHold <> 0) or FFolderChangeActive1 or FFolderChangeActive2 or
     FFolderRedrawLocked[1] or FFolderRedrawLocked[2] or Assigned(FParentNavigationList) or
     TransferUIActive or SearchShellGuardActive or (FRefreshDepth <> 0) then Exit;
  if FNavigationVisualSides <> 0 then
  begin
    PostNavigationVisuals;
    Exit;
  end;
  Mask := DriveBarMask;
  RefreshDriveLabels(Mask, False);
  for I := 0 to 25 do
    if (Mask and (DWORD(1) shl I)) <> 0 then
    begin
      Root := Char(Ord('A') + I) + ':\';
      if GetDriveType(PChar(Root)) = DRIVE_REMOTE then
      begin
        if InterlockedCompareExchange(GDriveProbeState[I], 0, 0) = 2 then
          FDriveOfflineMask := FDriveOfflineMask or (DWORD(1) shl I);
        if (FDriveProbeTick = 0) or (GetTickCount64 - FDriveProbeTick >= 10000) then
          StartDriveProbe(I);
      end
      else if (FDriveOfflineMask and (DWORD(1) shl I)) = 0 then
        InterlockedExchange(GDriveProbeState[I], 0);
    end;
  if (FDriveProbeTick = 0) or (GetTickCount64 - FDriveProbeTick >= 10000) then
    FDriveProbeTick := GetTickCount64;
  if not Assigned(FZipViews[1]) and not Assigned(FZipViews[2]) and
     ((Mask <> FDriveMask) or (FDrivePaintMask <> FDriveOfflineMask)) then
    if (GetAsyncKeyState(VK_LBUTTON) >= 0) and (GetAsyncKeyState(VK_RBUTTON) >= 0) then
      RebuildDriveBars(Mask);
  for Side := 1 to 2 do
    UpdateDriveBarView(Side, False);
  if (GetAsyncKeyState(VK_LBUTTON) >= 0) and (GetAsyncKeyState(VK_RBUTTON) >= 0) and
     (GetAsyncKeyState(VK_CONTROL) >= 0) and (GetAsyncKeyState(VK_SHIFT) >= 0) then
    NormalizeDriveSelection;
end;

procedure TFreePDF64_Form.FormShow(Sender: TObject);
var
  I, ie1: Integer;
  IniDat: TIniFile;
  IniFile, ies, s, s1, s2, z1, BasePath, ListFontName, DefaultSource, DefaultTarget, DefaultStartDir: string;
  tmpt: TLMDShellListOptions;
  tmpt2: TLMDShellTreeOptions;
  iec: Array [0 .. 255] of String;
  regKey: TRegistry;
  Notify_Active, FirstStart, RepairInitialLayout: Boolean;

  procedure LoadStartColumns(AList: TLMDShellList; const Prefix: string);
  const
    // Logische Breiten bei 96 DPI, nur als Vorgabe bei fehlenden Werten.
    DefaultWidths: array[1..4] of Integer = (82, 96, 120, 40);
  var
    Col, W, DefaultW: Integer;
  begin
    AList.Column[0].AutoSize := False;
    for Col := 1 to 4 do
    begin
      AList.Column[Col].AutoSize := False;
      DefaultW := MulDiv(DefaultWidths[Col], AList.CurrentPPI, 96);
      if Col = 1 then
        W := DefaultW // automatische Groesse, INI nur fuer Altversionen
      else if Col = 4 then
      begin
        // Attributspalte ist bereits in 96-DPI-Einheiten gespeichert.
        W := IniDat.ReadInteger('Start', Prefix + IntToStr(Col), DefaultWidths[Col]);
        if (W <= 0) or (RepairInitialLayout and (W < DefaultWidths[Col])) then
          W := DefaultWidths[Col];
        W := MulDiv(Max(24, W), AList.CurrentPPI, 96);
      end
      else
      begin
        // Vorhandene Breiten werden wie bisher in Pixeln gespeichert.
        W := IniDat.ReadInteger('Start', Prefix + IntToStr(Col), DefaultW);
        if (W <= 0) or (RepairInitialLayout and (W < DefaultW)) then
          W := DefaultW;
      end;
      AList.Column[Col].Width := W;
    end;
  end;

  function EnsureDefaultFolder(const APath: string): string;
  begin
    Result := IncludeTrailingBackslash(APath);
    try
      if not DirectoryExists(Result) then ForceDirectories(Result);
    except
      // Bei einem nicht beschreibbaren Installationsort kann immer noch
      // das Programmverzeichnis angezeigt werden.
    end;
    if not DirectoryExists(Result) then Result := IncludeTrailingBackslash(BasePath);
  end;

begin
  if ShowVomTray then
  begin
    ShowVomTray := False;
    Exit;
  end;


  // Aptos Display ist nicht auf jedem Windows-System installiert.
  ListFontName := 'Aptos Display';
  if Screen.Fonts.IndexOf(ListFontName) < 0 then
    ListFontName := 'Segoe UI';
  LMDShellList1.ParentFont := False;
  LMDShellList2.ParentFont := False;
  LMDShellList1.Font.Name := ListFontName;
  LMDShellList2.Font.Name := ListFontName;
  LMDShellList1.Font.Style := [];
  LMDShellList2.Font.Style := [];
  LMDShellList1.Font.Size := 10;
  LMDShellList2.Font.Size := 10;

  // Die Verzeichnis-History verwendet dieselbe Schrift wie die Dateilisten.
  ComboBoxL.ParentFont := False;
  ComboBoxR.ParentFont := False;
  ComboBoxL.Font.Name := ListFontName;
  ComboBoxR.Font.Name := ListFontName;
  ComboBoxL.Font.Style := [];
  ComboBoxR.Font.Style := [];
  ComboBoxL.Font.Size := 10;
  ComboBoxR.Font.Size := 10;

  // Favoriten: native Textzeichnung mit Systemkontrast und passender Schrift.
  FavLbL.Style := lbStandard;
  FavLbR.Style := lbStandard;
  FavLbL.IntegralHeight := False;
  FavLbR.IntegralHeight := False;
  FavLbL.ParentFont := False;
  FavLbR.ParentFont := False;
  FavLbL.Font.Assign(LMDShellList1.Font);
  FavLbR.Font.Assign(LMDShellList2.Font);
  FavLbL.Color := clBtnFace;
  FavLbR.Color := clBtnFace;
  FavLbL.Font.Color := clBtnText;
  FavLbR.Font.Color := clBtnText;

  // Einheitliche Schrift fuer die Statuszeilen (auch im ZIP-Modus).
  StatusBar_Left.UseSystemFont := False;
  StatusBar_Left.ParentFont := False;
  StatusBar_Left.Font.Name := ListFontName;
  StatusBar_Left.Font.Style := [];
  StatusBar_Left.Font.Size := 10;
  StatusBar_Right.UseSystemFont := False;
  StatusBar_Right.ParentFont := False;
  StatusBar_Right.Font.Name := ListFontName;
  StatusBar_Right.Font.Style := [];
  StatusBar_Right.Font.Size := 10;

  // Die Suche gehört dauerhaft zum unteren Ausgabebereich.
  InitMemoSearch;

  BasePath := ExtractFilePath(Application.ExeName);
  IniFile  := IncludeTrailingBackslash(BasePath) + 'FreePDF64.ini';

  // Die vom Benutzer gewaehlte Programmoption nicht bei jedem FormShow
  // erneut mit der Windows-Explorer-Einstellung ueberschreiben.

  FreePDF64_Form.Caption := 'FreePDF64 - die PDF-Toolsammlung | ' + GetCurrentUserName +
                            ' | ' + ComputerName + ' | ' + OperatingSystemDisplayName;
  if ProcessElevated then Caption := Caption + ' | Administrator';

  FAbbrechen := False;
  Info_Anzeigen := False;

  // Pfade zu Definition_files
  ViewJPEG := BasePath + 'gs\lib\viewjpeg.ps';
  PDFA_1   := BasePath + 'Definition_files\PDFA.ps';
  PDFX_1   := BasePath + 'Definition_files\PDFX.ps';

  Autostart.Checked := False;

  // Erststart und Folgestart nutzen denselben vollständigen Aufbau.
  // Eine INI kann bereits einzelne Einstellungen von anderen Formularen enthalten.
  FirstStart := False;
  RepairInitialLayout := False;
  Notify_Active := False;
  DefaultSource := IncludeTrailingBackslash(BasePath + 'Quellverzeichnis');
  DefaultTarget := IncludeTrailingBackslash(BasePath + 'Zielverzeichnis');
  // Beide Dateifenster starten auf dem lokalen Windows-Systemlaufwerk.
  // Das Überwachungsverzeichnis bleibt der separate Quellordner.
  DefaultStartDir := IncludeTrailingBackslash(GetEnvironmentVariable('SystemDrive'));
  if (Length(DefaultStartDir) <> 3) or
     (GetDriveType(PChar(DefaultStartDir)) <> DRIVE_FIXED) then
    DefaultStartDir := IncludeTrailingBackslash(ExtractFileDrive(BasePath));
  if (Length(DefaultStartDir) <> 3) or
     (GetDriveType(PChar(DefaultStartDir)) <> DRIVE_FIXED) then
    DefaultStartDir := IncludeTrailingBackslash(BasePath);

  // Standardpfade sicherstellen
  if Einstellungen_Form.Edit1.Text = '' then
    Einstellungen_Form.Edit1.Text := BasePath + 'gs\bin\gswin64c.exe';
  if Einstellungen_Form.Edit4.Text = '' then
    Einstellungen_Form.Edit4.Text := BasePath + 'qpdf\bin\qpdf.exe';
  if Einstellungen_Form.Edit8.Text = '' then
    Einstellungen_Form.Edit8.Text := BasePath + 'ExifTool\';
  ExifTool := IncludeTrailingBackslash(Einstellungen_Form.Edit8.Text) + 'exiftool.exe';

  Memo1.Height := 64;

  // ============================================================================
  // Gespeicherte Werte oder DPI-gerechte Vorgaben laden.
  // ============================================================================
  try
    IniDat := TIniFile.Create(IniFile);
    with IniDat do
    begin
      FirstStart := not FormLoaded and
        not ValueExists('Position', 'Width') and
        not ValueExists('Folder', 'Left') and
        not ValueExists('Folder', 'Target');
      // Der alte vorzeitige Erststart speicherte Baum=0, kleine Breiten
      // und keine Tabs. Nur diesen unvollständigen Zustand reparieren.
      // Regulär gespeicherte Layouts (Baum=1..3) bleiben unberührt.
      RepairInitialLayout := not FormLoaded and
        (ReadInteger('Start', 'ShowFolders', 3) = 0) and
        (ReadInteger('FolderTabs1', 'Count', 0) = 0) and
        (ReadInteger('FolderTabs2', 'Count', 0) = 0);
      if FirstStart then
      begin
        LMDShellList1.GridLines := True;
        LMDShellList2.GridLines := True;
        ResizeEqual.Checked := True;
      end;

      // DPI-gerechte Vorgaben auch bei einer unvollständigen INI.
      LoadStartColumns(LMDShellList1, 'ColumnsL Width');
      LoadStartColumns(LMDShellList2, 'ColumnsR Width');

      FSortAscending  := True;
      FSortAscending2 := True;
      FSortColumn     := ReadInteger('Start', 'Sort ColumnL', FSortColumn);
      FSortColumn2    := ReadInteger('Start', 'Sort ColumnR', FSortColumn2);
      if not (FSortColumn in [0..4]) then FSortColumn := 0;
      if not (FSortColumn2 in [0..4]) then FSortColumn2 := 0;
      FSortAscending  := ReadBool('Start', 'SortDir ColumnL', FSortAscending);
      FSortAscending2 := ReadBool('Start', 'SortDir ColumnR', FSortAscending2);

      if FreePDF64_Notify.MonitoringFolder.Text = '' then
        FreePDF64_Notify.MonitoringFolder.Text := DefaultSource;

      A_S := ReadString('Folder', 'Left', DefaultStartDir);
      B_Z := ReadString('Folder', 'Target', DefaultStartDir);
      if A_S = '' then A_S := DefaultStartDir;
      if B_Z = '' then B_Z := DefaultStartDir;
      if IsZipTempPath(A_S) then
        A_S := SafeSavedFolder(IniDat, 1, A_S, DefaultStartDir);
      if IsZipTempPath(B_Z) then
        B_Z := SafeSavedFolder(IniDat, 2, B_Z, DefaultStartDir);
      // Reparatur des unvollständigen alten Erststarts. Nur die alten
      // Standardordner ersetzen, persönliche Startpfade beibehalten.
      if SameText(ExcludeTrailingBackslash(A_S),
        ExcludeTrailingBackslash(DefaultSource)) then
      begin
        if RepairInitialLayout then A_S := DefaultStartDir
        else A_S := EnsureDefaultFolder(DefaultSource);
      end;
      if SameText(ExcludeTrailingBackslash(B_Z),
        ExcludeTrailingBackslash(DefaultTarget)) then
      begin
        if RepairInitialLayout then B_Z := DefaultStartDir
        else B_Z := EnsureDefaultFolder(DefaultTarget);
      end;
      Ziel := B_Z;

      FreePDF64_Notify.MonitoringFolder.Text := ReadString('Monitoring', 'Folder', FreePDF64_Notify.MonitoringFolder.Text);
      try
        UpdateFreePDF64PrinterSourceDirectory(FreePDF64_Notify.MonitoringFolder.Text);
      except
        // Fehler ignorieren
      end;

      // Bei einem neuen Profil keine automatische PDF-Erstellung direkt
      // in der Laufwerkswurzel starten. Eine gespeicherte Freigabe bleibt
      // unverändert; der Benutzer kann die Überwachung bewusst aktivieren.
      Notify_Active := ReadBool('Monitoring', 'Start',
        FreePDF64_Notify.LMDShellNotify.Active);
      if FirstStart and
         not DirectoryExists(FreePDF64_Notify.MonitoringFolder.Text) then
        Notify_Active := False;
      FreePDF64_Notify.SpinEditSec.Value :=
        ReadInteger('Monitoring', 'Time', FreePDF64_Notify.SpinEditSec.Value);
      FreePDF64_Notify.Ziel_FestCB.Checked :=
        ReadBool('Monitoring', 'Fixed', FreePDF64_Notify.Ziel_FestCB.Checked);
      FreePDF64_Notify.BenachrichtigungCB.Checked :=
        ReadBool('Monitoring', 'Note', FreePDF64_Notify.BenachrichtigungCB.Checked);
      z1 := ReadString('Monitoring', 'Fixed Folder', FreePDF64_Notify.ZielEdit.Text);

      Einstellungen_Form.AnzeigenCB.Checked :=
        ReadBool('Format', 'View File', Einstellungen_Form.AnzeigenCB.Checked);
      Einstellungen_Form.SystemklangCB.Checked :=
        ReadBool('Format', 'System Sound', Einstellungen_Form.SystemklangCB.Checked);
      Einstellungen_Form.PDF_Shrink.Checked :=
        ReadBool('Format', 'Shrink PDF', Einstellungen_Form.PDF_Shrink.Checked);
      Einstellungen_Form.PDF_Shrink2.Checked :=
        ReadBool('Format', 'Shrink PDF2', Einstellungen_Form.PDF_Shrink2.Checked);
      Einstellungen_Form.Shrink2CB.Checked :=
        ReadBool('Format', 'Shrink PDF2 Overwrite', Einstellungen_Form.Shrink2CB.Checked);

      FFolderTabsMultiLine := ReadBool('Folder', 'MultiLineTabs', False);
      FFolderTabsMultiLineMenu.Checked := FFolderTabsMultiLine;
      // 3 = beide Baumansichten ausgeblendet: die Dateifenster
      // erhalten beim ersten Start ihre gesamte Breite.
      Baum := ReadInteger('Start', 'ShowFolders', 3);
      if not (Baum in [1..3]) then Baum := 3;
      Wasserzeichen_Form.Edit1.Text :=
        ReadString('Start', 'Watermark/Stamp', Wasserzeichen_Form.Edit1.Text);
      Wasserzeichen_Form.bgWatermark.Checked :=
        ReadBool('Start', 'Watermark bg', Wasserzeichen_Form.bgWatermark.Checked);
      Wasserzeichen_Form.vgStamp.Checked :=
        ReadBool('Start', 'Stamp fg', Wasserzeichen_Form.vgStamp.Checked);

      Autostart.Checked := ReadBool('Start', 'Autostart', Autostart.Checked);

      Dateianlage_Form.Datei1.Text :=
        ReadString('Files', 'Datei Vorne', Dateianlage_Form.Datei1.Text);
      Dateianlage_Form.Datei2.Text :=
        ReadString('Files', 'Datei Hinten', Dateianlage_Form.Datei2.Text);

      Einstellungen_Form.SoundSpin.Value :=
        ReadInteger('Format', 'System Sound Volume 0-65535', Einstellungen_Form.SoundSpin.Value);

      FreePDF64_Notify.ZielEdit.Text := IncludeTrailingBackslash(z1);

      if not ValueExists('Start', 'Counter') then
        Counter := 0
      else
        Counter := ReadInteger('Start', 'Counter', Counter);

      Vol1 := Einstellungen_Form.SoundSpin.Value;
      if (Vol1 < 0) or (Vol1 > 65535) then
        Vol1 := 65535;
      Vol2 := Vol1;
      SetVolume(Vol1, Vol2);

      if (Dateianlage_Form.Datei1.Text <> '') or (Dateianlage_Form.Datei2.Text <> '') then
        Dateianlage_Form.DateianlageCB.Checked := True
      else
      begin
        Dateianlage_Form.DateianlageCB.Checked := False;
        Dateianlage_Form.Clear.Click;
      end;

      if not FileExists(Dateianlage_Form.Datei1.Text) or not FileExists(Dateianlage_Form.Datei2.Text) then
        Dateianlage_Form.Clear.Click;

      Einstellungen_Form.ZusatzAnAus.Checked := ReadBool('Zusatz', 'On/Off', Einstellungen_Form.ZusatzAnAus.Checked);
      Einstellungen_Form.Zusatz.Enabled := Einstellungen_Form.ZusatzAnAus.Checked;

      Einstellungen_Form.FontCB.Checked := ReadBool('Zusatz', 'Memo Font', Einstellungen_Form.FontCB.Checked);
      if Einstellungen_Form.FontCB.Checked then
        Memo1.Font.Name := 'Consolas'
      else
        Memo1.Font.Name := 'Courier New';
      Memo1.Font.Size := EnsureRange(ReadInteger('Position', 'Memo Font Size', 10), 8, 32);

      if not FreePDF64_Notify.Ziel_FestCB.Checked then
        FreePDF64_Notify.ZielEdit.Text := IncludeTrailingBackslash(B_Z);

      // Zusatz lesen
      Zusatz_Form.ZusatzCB.Items.Clear;
      for ie1 := 0 to 19 do
      begin
        Zusatz_Form.ZusatzCB.Items.BeginUpdate;
        try
          iec[ie1] := ReadString('Other', 'Zeichenketten' + IntToStr(ie1), ies);
          if iec[ie1] = '' then
            Break;
          Zusatz_Form.ZusatzCB.Items.Add(iec[ie1]);
        finally
          Zusatz_Form.ZusatzCB.Items.EndUpdate;
        end;
      end;
    end;
    IniDat.Free;
  except
    begin
      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(BasePath + 'sounds\alert.wav');
      ShowMessage('Error');
    end;
  end;
  // Einstellungen geladen.
  // ============================================================================

  // Vorgabewert beim Start des Programms
  if Einstellungen_Form.AuswahlRG.ItemIndex = 0 then
    Text_FormatBtn := ' PS/PDF zu PDF '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 1 then
    Text_FormatBtn := ' PDF zu PS '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 2 then
    Text_FormatBtn := ' PDF zu DOCX '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 3 then
    Text_FormatBtn := ' PS/PDF zu TXT '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 4 then
    Text_FormatBtn := ' PS/PDF zu BMP '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 5 then
    Text_FormatBtn := ' PS/PDF zu JPEG '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 6 then
    Text_FormatBtn := ' PS/PDF zu PNG '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 7 then
    Text_FormatBtn := ' PS/PDF zu TIFF G4 - BW '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 8 then
    Text_FormatBtn := ' PS/PDF zu TIFF LZW - BW '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 9 then
    Text_FormatBtn := ' PS/PDF zu TIFF (uncompressed) '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 10 then
    Text_FormatBtn := ' BMP zu PDF '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 11 then
    Text_FormatBtn := ' JPEG zu PDF '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 12 then
    Text_FormatBtn := ' PNG zu PDF '
  else if Einstellungen_Form.AuswahlRG.ItemIndex = 13 then
    Text_FormatBtn := ' TIFF zu PDF ';
  FormatBtn.Caption := 'Formatauswahl:' + Text_FormatBtn;

  if not FormLoaded then
  begin
    // Quell-Label
    if StartsWithColons(LMDShellFolder1.ActiveFolder.PathName) then
      s2 := LMDShellFolder1.ActiveFolder.DisplayName
    else
      s2 := LMDShellFolder1.ActiveFolder.PathName;
    Quelllabel.Caption := 'Quelle - ' +
      MinimizeName(IncludeTrailingBackslash(s2) + '*.*', Canvas,
        Quelllabel.Width - (FavLinks.Width +
        QuellBtn.Width + ComboBoxL.Width));

    // Ziel-Label
    if StartsWithColons(LMDShellFolder2.ActiveFolder.PathName) then
      s2 := LMDShellFolder2.ActiveFolder.DisplayName
    else
      s2 := LMDShellFolder2.ActiveFolder.PathName;
    Ziellabel.Caption := 'Ziel - ' +
      MinimizeName(IncludeTrailingBackslash(s2) + '*.*', Canvas,
        Ziellabel.Width - (FavRechts.Width +
        ZielBtn.Width + ComboBoxR.Width));

    Gitternetzlinien1.Checked := LMDShellList1.GridLines;

    tmpt  := LMDShellList1.Options;
    tmpt2 := LMDShellTree1.Options;
    if VersteckteDateienanzeigen1.Checked then
    begin
      Include(tmpt, loShowHidden);
      Include(tmpt2, toShowHidden);
    end
    else
    begin
      Exclude(tmpt, loShowHidden);
      Exclude(tmpt2, toShowHidden);
    end;
    LMDShellList1.Options := tmpt;
    LMDShellList2.Options := tmpt;
    LMDShellTree1.Options := tmpt2;
    LMDShellTree2.Options := tmpt2;

    if Ziel = '' then
    begin
      Ziel := IncludeTrailingBackslash(BasePath);
      LMDShellFolder2.RootFolder := Ziel;
    end;

    DokuInfo_Form.Clear.Click;
    DokuInfo_Form.MetadatenCB.Checked := False;

    // RootFolder-Einträge aus Comboboxen entfernen
    for I := ComboBoxL.Items.Count - 1 downto 0 do
      if ComboBoxL.Items[I] = LMDShellFolder1.RootFolder then
        ComboBoxL.Items.Delete(I);
    for I := ComboBoxR.Items.Count - 1 downto 0 do
      if ComboBoxR.Items[I] = LMDShellFolder2.RootFolder then
        ComboBoxR.Items.Delete(I);

    SB_Left;
    SB_Right;

    UpdatePrinterStatus(True);

    // Registry-Autostart
    regKey := TRegistry.Create;
    try
      regKey.RootKey := HKEY_CURRENT_USER;
      if regKey.OpenKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Run', False) then
      begin
        Autostart.Checked := regKey.ValueExists('FreePDF64');
        regKey.CloseKey;
      end;
    finally
      regKey.Free;
    end;

    // PDFA.ps anpassen
    s1 := IncludeTrailingBackslash(BasePath);
    s := s1;
    for I := 1 to Length(s) do
      if s[I] = '\' then
        s[I] := '/';
    s1 := s;
    if FileExists(BasePath + 'Definition_files\PDFA.ps') then
      with TStringList.Create do
        try
          LoadFromFile(BasePath + 'Definition_files\PDFA.ps');
          if Count > 6 then
          begin
            Delete(6);
            Insert(6, '/ICCProfile (' + s1 + 'Definition_files/default_rgb.icc)');
            SaveToFile(BasePath + 'Definition_files\PDFA.ps');
          end;
        finally
          Free;
        end;

    LogBt.Hint :=
      'LMB: Ansehen im unteren Anzeigefenster' + #13 +
      'RMB: Ansehen im externen Editor';
    ToolButtonPDFViewer.Hint :=
      'LMB: FreePDF64-Viewer aufrufen...' + #13 +
      'RMB: PDF-Dateien mit dem FreePDF64-Viewer verknüpfen...';

    FreePDF64_Notify.LMDShellNotify.WatchFolder := Trim(IncludeTrailingBackslash(FreePDF64_Notify.MonitoringFolder.Text));
    if FirstStart then
    begin
      if Notify_Active then FreePDF64_Notify.btnStart.Click
      else FreePDF64_Notify.btnStop.Click;
    end
    else
      FreePDF64_Notify.LMDShellNotify.Active := Notify_Active;
    if FreePDF64_Notify.LMDShellNotify.Active then
    begin
      MonitorBtn.ImageIndex := 54;
      MonitorBtn.Caption := '  AN';
    end
    else
    begin
      MonitorBtn.ImageIndex := 55;
      MonitorBtn.Caption := '  AUS';
    end;

    if FSortColumn >= 0 then
      LMDShellList1.SortColumn(FSortColumn);
    if FSortColumn2 >= 0 then
      LMDShellList2.SortColumn(FSortColumn2);

    if FSortAscending then
      LMDShellList1.SortDirection := sdAscending
    else
      LMDShellList1.SortDirection := sdDescending;
    if FSortAscending2 then
      LMDShellList2.SortDirection := sdAscending
    else
      LMDShellList2.SortDirection := sdDescending;

    // Baum-Startabfrage
    LMDShellTree1.Visible := (Baum = 2) or (Baum = 3);
    LMDShellTree2.Visible := (Baum = 3);

    FolderBtn.Click;
    UpdateTreeFolderLinks;

    TClickSplitter(Splitter2).OnDblClick := SplDblClick;
    TClickSplitter(Splitter3).OnDblClick := SplDblClick3;

    // Die geladenen Informationsspaltenbreiten vor der ersten Navigation
    // als feste Sollbreiten sichern und die native Kontrolle vor dem
    // LMD-Verzeichniswechsel installieren.
    FStableWidths[1, 1] := LMDShellList1.Column[1].Width;
    FStableWidths[1, 2] := LMDShellList1.Column[2].Width;
    FStableWidths[1, 3] := LMDShellList1.Column[3].Width;
    FStableWidths[1, 4] := LMDShellList1.Column[4].Width;
    FStableWidths[2, 1] := LMDShellList2.Column[1].Width;
    FStableWidths[2, 2] := LMDShellList2.Column[2].Width;
    FStableWidths[2, 3] := LMDShellList2.Column[3].Width;
    FStableWidths[2, 4] := LMDShellList2.Column[4].Width;
    FColumnGuardActive := True;
    EnsureListSubclass(LMDShellList1);
    EnsureListSubclass(LMDShellList2);

    LMDShellList1.ClearSelection;
    LMDShellList2.ClearSelection;
    if LMDShellList1.Items.Count > 0 then
      LMDShellList1.ItemIndex := 0;
    LMDShellList1.SetFocus;

    LMDShellList1.Perform(WM_SETREDRAW, 0, 0);
    try
      LMDShellFolder1.ChDir(A_S);
      LMDShellFolder1.RootFolder := A_S;
    finally
      LMDShellList1.Perform(WM_SETREDRAW, 1, 0);
      LMDShellList1.Invalidate;
      LMDShellList1.Update;
    end;
    LMDShellList2.Perform(WM_SETREDRAW, 0, 0);
    try
      LMDShellFolder2.ChDir(B_Z);
      LMDShellFolder2.RootFolder := B_Z;
    finally
      LMDShellList2.Perform(WM_SETREDRAW, 1, 0);
      LMDShellList2.Invalidate;
      LMDShellList2.Update;
    end;

    // Startverzeichnisse wurden bereits geladen; kein erneutes ChDir.
    if LMDShellList1.Selected = nil then
      LMDShellList1.ItemIndex := 0;
    if LMDShellList2.Selected = nil then
      LMDShellList2.ItemIndex := 0;

    FormLoaded := True;
    CheckNormalParentOrder(1);
    CheckNormalParentOrder(2);
    InitDriveBars;
    InitFolderTabs;
    if (ParamCount = 4) and SameText(ParamStr(2), '--restart-state') then
      try
        RestoreRestartState(Self);
      except
        on E: Exception do MessageDlgCenter('Neustartzustand konnte nicht vollständig wiederhergestellt werden: ' + E.Message, mtWarning, [mbOK]);
      end
    else
      LoadFolderTabs;
    if FirstStart or RepairInitialLayout then
    begin
      ApplyFolderTabVisual(1, FFolderTabIndex[1]);
      ApplyFolderTabVisual(2, FFolderTabIndex[2]);
    end;
    if FFolderTabsMultiLine then
    begin
      FFolderTabLayoutTimer.Enabled := False;
      FFolderTabLayoutSides := 0;
      UpdateFolderTabLayout(3);
    end;
    FBottomToggle := TSpeedButton.Create(Self);
    FBottomToggle.Parent := PanelBottom;
    FBottomToggle.Align := alRight;
    FBottomToggle.Width := MulDiv(26, CurrentPPI, 96);
    FBottomToggle.Caption := '▼';
    FBottomToggle.Hint := 'Ausgabebereich ein-/ausklappen';
    FBottomToggle.ShowHint := True;
    FBottomToggle.OnClick := ToggleBottomDetails;
    if FStartupBottomCollapsed then ToggleBottomDetails(FBottomToggle);
    if FFolderTabsMultiLine then QueueFolderTabLayout(nil);
    InitExplorerDrop;
    // Das Startlayout vor dem ersten regulaeren Zeichnen abschliessen.
    // Spaetere Resize-Nachrichten bleiben unveraendert.
    Perform(WM_APP + 173, 0, 0);

    // Erst jetzt stehen die tatsaechlichen Startpfade nach Tab- bzw.
    // Neustartwiederherstellung fest. Fehlende Elterneintraege in beiden
    // Dateifenstern gezielt ergaenzen; korrekte Listen bleiben unberuehrt.
    if Assigned(LMDShellFolder1.ActiveFolder) then
      FStartupParentPath[1] := ExcludeTrailingPathDelimiter(LMDShellFolder1.ActiveFolder.PathName);
    if Assigned(LMDShellFolder2.ActiveFolder) then
      FStartupParentPath[2] := ExcludeTrailingPathDelimiter(LMDShellFolder2.ActiveFolder.PathName);
    EnsureStartupParentEntry(1);
    EnsureStartupParentEntry(2);
    // Einmalige Abschlusspruefung auch nach spaet eintreffenden
    // Shell-Meldungen. Kein Warten und keine laufenden Timerpruefungen.
    FStartupParentTimer := TTimer.Create(Self);
    FStartupParentTimer.Enabled := False;
    FStartupParentTimer.Interval := 1000;
    FStartupParentTimer.OnTimer := StartupParentTimerTick;
    FStartupParentTimer.Enabled := True;

    // Zuletzt aktive Dateiliste bzw. ZIP-Ansicht wieder aktivieren.
    FActiveListSide := FStartupActiveListSide;
    if Assigned(FZipViews[FActiveListSide]) then
      FZipViews[FActiveListSide].ListView.SetFocus
    else if FActiveListSide = 2 then
      LMDShellList2.SetFocus
    else
      LMDShellList1.SetFocus;
    UpdateZipNormalCommands;
    if (ParamCount = 4) and SameText(ParamStr(2), '--restart-state') then
      DriveBarTick(nil);

    // Nur einen echten Erststart als Ausgangszustand speichern, nachdem
    // die Laufwerksleisten, Tabs und Spalten tatsächlich aufgebaut sind.
    if FirstStart then
    begin
      AllesSpeichern;
      IniDat := TIniFile.Create(IniFile);
      try
        IniDat.WriteString('Monitoring', 'Folder',
          FreePDF64_Notify.MonitoringFolder.Text);
        IniDat.WriteBool('Monitoring', 'Start',
          FreePDF64_Notify.LMDShellNotify.Active);
      finally
        IniDat.Free;
      end;
    end;

    // Beim Start in den SysTray verschwinden?
    if InDenTray.Checked and not ((ParamCount = 4) and
      SameText(ParamStr(2), '--restart-state')) then
    begin
      if Systray_Taskleiste.Checked then
      begin
        FInitialTrayRestore := True;
        TrayIcon1.Visible := True;
        PostMessage(Handle, WM_START_IN_TRAY, 0, 0);
      end;
      FreePDF64_Form.WindowState := wsMinimized;
    end;
  end;
end;

procedure TFreePDF64_Form.Gitternetzlinien1Click(Sender: TObject);
begin
  Gitternetzlinien1.Checked := Not Gitternetzlinien1.Checked;
  LMDShellList1.GridLines := Gitternetzlinien1.Checked;
  LMDShellList2.GridLines := Gitternetzlinien1.Checked;
end;

procedure TFreePDF64_Form.LMDShellFolder1Change(Sender: TObject);
var

  I, j: Integer;
  s: String;
  PreviousPath, CurrentPath: string;
  HeaderHandle: HWND;
  RedrawLocked, UseCache, OneDriveRepaint, PathChanged: Boolean;
begin

  OneDriveRepaint := FOneDriveWidth[1] > 0;
  FFolderChangeActive1 := True;
  PathChanged := False;
  ClearOneDriveRows(1);
  EnsureListSubclass(LMDShellList1);
  HeaderHandle := SendMessage(LMDShellList1.Handle, LVM_GETHEADER, 0, 0);
  RedrawLocked := FParentNavigationList <> LMDShellList1;
  if RedrawLocked then
  begin
    FFolderRedrawLocked[1] := True;
    SendMessage(LMDShellList1.Handle, WM_SETREDRAW, 0, 0);
    if HeaderHandle <> 0 then
      SendMessage(HeaderHandle, WM_SETREDRAW, 0, 0);
  end;

  try
    PathChanged := Assigned(LMDShellFolder1.ActiveFolder) and
      not SameText(FSelectionFolder[1], ExcludeTrailingPathDelimiter(
        LMDShellFolder1.ActiveFolder.PathName));
    TrackReturnFolder(1, LMDShellFolder1);

    ResetDirectorySizes(LMDShellList1, LMDShellFolder1,
      FDirectorySizePath1, FDirectorySizeGeneration1);

    CurrentPath := LMDShellFolder1.ActiveFolder.PathName;
    UseCache := LocalNavigationPath(CurrentPath) and not ZipFolder(LMDShellList1);

    // ------------------------------------------------------------
    // Index des vorherigen Verzeichnisses bestimmen
    // ------------------------------------------------------------
    if LMDShellFolder1.BackwardPathList.Count >= 2 then
      I := LMDShellFolder1.BackwardPathList.Count - 2
    else
      I := -1;

    // ------------------------------------------------------------
    // Normale Navigation
    //
    // Bei einem Sprung aus dem Suchefenster wird dieser komplette
    // Block übersprungen.
    // ------------------------------------------------------------
    if not Suche_ItemAnzeigen then
    begin
      // Nur beim Wechsel in das direkte Elternverzeichnis kann der
      // vorherige Ordner in der neuen Liste enthalten sein. Bei normalen
      // Dateisystempfaden keine virtuellen ListItems unnoetig abrufen.
      if (I >= 0) and not (FormLoaded and UseCache and
        (FReturnChild[1] <> '')) then
      begin
        PreviousPath := ExcludeTrailingPathDelimiter(
          LMDShellFolder1.BackwardPathList.Strings[I]);
        CurrentPath := ExcludeTrailingPathDelimiter(
          LMDShellFolder1.ActiveFolder.PathName);
        if (PreviousPath <> '') and (CurrentPath <> '') and
           (StartsWithColons(PreviousPath) or StartsWithColons(CurrentPath) or
            SameText(ExcludeTrailingPathDelimiter(ExtractFileDir(PreviousPath)),
              CurrentPath)) then
        begin
          s := ExtractFileName(PreviousPath);
          j := FindNavigationRow(LMDShellList1, s, '', UseCache);
          if j >= 0 then
          begin
            LMDShellList1.ItemIndex := j;
            LMDShellList1.Selected := LMDShellList1.Items[j];
            LMDShellList1.Items[j].Focused := True;
            LMDShellList1.Items[j].MakeVisible(False);
          end;
        end;
      end;


      // Falls nichts markiert wurde, ersten Eintrag auswählen
      if (LMDShellList1.Items.Count > 0) and
         (LMDShellList1.SelCount = 0) then
      begin
        j := 0;
        CurrentPath := LMDShellFolder1.ActiveFolder.PathName;
        // Auf einer physischen Laufwerkswurzel gibt es keinen Eltern-Eintrag.
        if not ((Length(CurrentPath) = 3) and (CurrentPath[2] = ':') and
          (CurrentPath[3] = '\')) then
          begin
            // In der bereits gruppierten Liste steht '..' normalerweise oben.
            if LMDShellList1.Items[0].Caption <> '..' then
            begin
              I := FindNavigationRow(LMDShellList1, '..', '', UseCache);
              if I >= 0 then j := I;
            end;
          end;
        // Für normale lokale Verzeichnisse Auswahl und Cursor in einer
        // nativen Zustandsänderung setzen, statt LMD-ListItems mehrfach zu laden.
        if FormLoaded and PathChanged and UseCache and
           (FolderColumnQuietDelay(1) = 30) and not OneDriveColumnTransition(1) then
        begin
          ListView_SetItemState(LMDShellList1.Handle, j,
            LVIS_SELECTED or LVIS_FOCUSED, LVIS_SELECTED or LVIS_FOCUSED);
          SendMessage(LMDShellList1.Handle, LVM_ENSUREVISIBLE, WPARAM(j), 0);
        end
        else
        begin
          LMDShellList1.ItemIndex := j;
          LMDShellList1.Items[j].Selected := True;
          LMDShellList1.Items[j].Focused := True;
          LMDShellList1.Items[j].MakeVisible(False);
        end;
      end;
    end;


    // ------------------------------------------------------------
    // Aktuellen Pfad ermitteln
    // ------------------------------------------------------------

    if StartsWithColons(LMDShellFolder1.ActiveFolder.PathName) then
      s := LMDShellFolder1.ActiveFolder.DisplayName
    else
      s := LMDShellFolder1.ActiveFolder.PathName;

    // ------------------------------------------------------------
    // Quellenanzeige aktualisieren
    // ------------------------------------------------------------
    Quelllabel.Caption :=
      'Quelle - ' +
      MinimizeName(
        IncludeTrailingBackslash(s) + '*.*',
        Canvas,
        Quelllabel.Width -
          (FavLinks.Width +
           QuellBtn.Width +
           ComboBoxL.Width)
      );

    // ------------------------------------------------------------
    // Pfad nur hinzufügen, wenn noch nicht vorhanden
    // ------------------------------------------------------------
    if Assigned(FZipViews[1]) then ZipPathChanged(FZipViews[1]);

    if (ComboBoxL.Items.IndexOf(s) = -1) and
       not (IsSupportedArchive(ExcludeTrailingPathDelimiter(s)) and
         FileExists(ExcludeTrailingPathDelimiter(s))) then
      ComboBoxL.Items.Insert(0, s);

    // ------------------------------------------------------------
    // Normale Navigation:
    // SB_Left nur dann ausführen.
    //
    // Beim Sprung aus der Suche ist der zusätzliche Aufruf
    // nicht erforderlich.
    // ------------------------------------------------------------

    if (FRefreshDepth = 0) and not Suche_ItemAnzeigen then
    begin
      if FormLoaded then
        FStatusUpdateSides := FStatusUpdateSides or 1
      else
        SB_Left;
    end;


    // ------------------------------------------------------------
    // Reset für Suche
    // ------------------------------------------------------------
    // Keine Nachrichtenverarbeitung mitten im Listenaufbau.

    Suche_ItemAnzeigen := False;

    // ------------------------------------------------------------
    // QL bleibt erhalten
    // ------------------------------------------------------------
    QL;


  finally
    FFolderChangeActive1 := False;
    // Die Freigabe erst nach Rueckkehr aus LMD. Spaete Spaltenmeldungen
    // sollen einen fertigen lokalen Ordner nicht erneut kuenstlich verzoegern.
    if PathChanged then
      FFastNavigationPaint[1] := FormLoaded and (FParentNavigationList = nil) and
        (FolderColumnQuietDelay(1) = 30) and not OneDriveColumnTransition(1);
    if FFastNavigationPaint[1] then FColumnQuietUntil[1] := 0;
    if not PathChanged and not FFolderRedrawLocked[1] and
       (FParentNavigationList <> LMDShellList1) then ClearNavigationAttributes(1);
    SyncFolderTab(1);
    if FormLoaded and not FZipPilotActive then
      PostMessage(Handle, WM_APP + 197, 1, 0);
    FDirectoryNavigation1 := False;
    // Freigabe erst nach Rueckkehr aus der LMD-Navigation.
    if FFolderRedrawLocked[1] and FormLoaded and
      PostMessage(Handle, WM_APP + 173, 1, 0) then
    begin
      // Die Layout-Nachricht uebernimmt die abschliessende Neuzeichnung.
    end
    else
    begin
      try
        // Fallback ohne Layout-Nachricht: die Sperre synchron abschliessen.
        if FFolderRedrawLocked[1] then FColumnQuietUntil[1] := 0;
        RestoreStableInfoColumns(LMDShellList1);
        FitShellListColumns(LMDShellList1);
      finally
        if FParentNavigationList <> LMDShellList1 then
          ClearNavigationAttributes(1);
        if FFolderRedrawLocked[1] then
        begin
          FFastNavigationPaint[1] := False;
          ClearVerifiedNavOrder(1);
          FFolderRedrawLocked[1] := False;
          HeaderHandle := SendMessage(LMDShellList1.Handle, LVM_GETHEADER, 0, 0);
          if HeaderHandle <> 0 then
            SendMessage(HeaderHandle, WM_SETREDRAW, 1, 0);
          SendMessage(LMDShellList1.Handle, WM_SETREDRAW, 1, 0);
          if OneDriveRepaint or (FOneDriveWidth[1] > 0) then
            RedrawWindow(LMDShellList1.Handle, nil, 0,
              RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or RDW_ALLCHILDREN)
          else
            RedrawWindow(LMDShellList1.Handle, nil, 0,
              RDW_INVALIDATE or RDW_ALLCHILDREN);
        end;
        if ((FStatusUpdateSides and 1) <> 0) and not FStatusUpdatePending then
          FStatusUpdatePending := PostMessage(Handle, WM_APP + 175, 0, 0);
      end;
    end;

  end;
end;

procedure TFreePDF64_Form.LMDShellFolder2Change(Sender: TObject);
var

  I, j: Integer;
  s, fileName: String;
  PreviousPath, CurrentPath: string;
  HeaderHandle: HWND;
  RedrawLocked, UseCache, OneDriveRepaint, PathChanged: Boolean;
begin

  OneDriveRepaint := FOneDriveWidth[2] > 0;
  FFolderChangeActive2 := True;
  PathChanged := False;
  ClearOneDriveRows(2);
  EnsureListSubclass(LMDShellList2);
  HeaderHandle := SendMessage(LMDShellList2.Handle, LVM_GETHEADER, 0, 0);
  RedrawLocked := FParentNavigationList <> LMDShellList2;
  if RedrawLocked then
  begin
    FFolderRedrawLocked[2] := True;
    SendMessage(LMDShellList2.Handle, WM_SETREDRAW, 0, 0);
    if HeaderHandle <> 0 then
      SendMessage(HeaderHandle, WM_SETREDRAW, 0, 0);
  end;

  try
    PathChanged := Assigned(LMDShellFolder2.ActiveFolder) and
      not SameText(FSelectionFolder[2], ExcludeTrailingPathDelimiter(
        LMDShellFolder2.ActiveFolder.PathName));
    TrackReturnFolder(2, LMDShellFolder2);

    ResetDirectorySizes(LMDShellList2, LMDShellFolder2,
      FDirectorySizePath2, FDirectorySizeGeneration2);


    CurrentPath := LMDShellFolder2.ActiveFolder.PathName;
    UseCache := LocalNavigationPath(CurrentPath) and not ZipFolder(LMDShellList2);

    // ------------------------------------------------------------
    // Index des vorherigen Verzeichnisses bestimmen
    // ------------------------------------------------------------
    if LMDShellFolder2.BackwardPathList.Count >= 2 then
      I := LMDShellFolder2.BackwardPathList.Count - 2
    else
      I := -1;

    // ------------------------------------------------------------
    // Wenn aus dem Suchefenster heraus das markierte Item
    // angezeigt werden soll, diesen Block überspringen.
    // ------------------------------------------------------------
    if not Suche_ItemAnzeigen then
    begin
      // Nur beim Wechsel in das direkte Elternverzeichnis kann der
      // vorherige Ordner in der neuen Liste enthalten sein. Bei normalen
      // Dateisystempfaden keine virtuellen ListItems unnoetig abrufen.
      if (I >= 0) and not (FormLoaded and UseCache and
        (FReturnChild[2] <> '')) then
      begin
        PreviousPath := ExcludeTrailingPathDelimiter(
          LMDShellFolder2.BackwardPathList.Strings[I]);
        CurrentPath := ExcludeTrailingPathDelimiter(
          LMDShellFolder2.ActiveFolder.PathName);
        if (PreviousPath <> '') and (CurrentPath <> '') and
           (StartsWithColons(PreviousPath) or StartsWithColons(CurrentPath) or
            SameText(ExcludeTrailingPathDelimiter(ExtractFileDir(PreviousPath)),
              CurrentPath)) then
        begin
          fileName := ExtractFileName(PreviousPath);
          j := FindNavigationRow(LMDShellList2, fileName, '', UseCache);
          if j >= 0 then
          begin
            LMDShellList2.ItemIndex := j;
            LMDShellList2.Selected := LMDShellList2.Items[j];
            LMDShellList2.Items[j].Focused := True;
            LMDShellList2.Items[j].MakeVisible(False);
          end;
        end;
      end;


      // Falls nichts markiert wurde, ersten Eintrag auswählen
      if (LMDShellList2.Items.Count > 0) and
         (LMDShellList2.SelCount = 0) then
      begin
        j := 0;
        CurrentPath := LMDShellFolder2.ActiveFolder.PathName;
        // Auf einer physischen Laufwerkswurzel gibt es keinen Eltern-Eintrag.
        if not ((Length(CurrentPath) = 3) and (CurrentPath[2] = ':') and
          (CurrentPath[3] = '\')) then
          begin
            // In der bereits gruppierten Liste steht '..' normalerweise oben.
            if LMDShellList2.Items[0].Caption <> '..' then
            begin
              I := FindNavigationRow(LMDShellList2, '..', '', UseCache);
              if I >= 0 then j := I;
            end;
          end;
        // Für normale lokale Verzeichnisse Auswahl und Cursor in einer
        // nativen Zustandsänderung setzen, statt LMD-ListItems mehrfach zu laden.
        if FormLoaded and PathChanged and UseCache and
           (FolderColumnQuietDelay(2) = 30) and not OneDriveColumnTransition(2) then
        begin
          ListView_SetItemState(LMDShellList2.Handle, j,
            LVIS_SELECTED or LVIS_FOCUSED, LVIS_SELECTED or LVIS_FOCUSED);
          SendMessage(LMDShellList2.Handle, LVM_ENSUREVISIBLE, WPARAM(j), 0);
        end
        else
        begin
          LMDShellList2.ItemIndex := j;
          LMDShellList2.Items[j].Selected := True;
          LMDShellList2.Items[j].Focused := True;
          LMDShellList2.Items[j].MakeVisible(False);
        end;
      end;
    end;


    // ------------------------------------------------------------
    // Anzeige des aktuellen Pfads
    // ------------------------------------------------------------

    if StartsWithColons(LMDShellFolder2.ActiveFolder.PathName) then
      s := LMDShellFolder2.ActiveFolder.DisplayName
    else
      s := LMDShellFolder2.ActiveFolder.PathName;

    // ------------------------------------------------------------
    // Zielpfad aktualisieren
    // ------------------------------------------------------------
    Ziel := IncludeTrailingBackslash(
      LMDShellFolder2.ActiveFolder.PathName
    );

    // ------------------------------------------------------------
    // Zielanzeige aktualisieren
    // ------------------------------------------------------------
    Ziellabel.Caption :=
      'Ziel - ' +
      MinimizeName(
        IncludeTrailingBackslash(s) + '*.*',
        Canvas,
        Ziellabel.Width -
          (FavRechts.Width +
           ZielBtn.Width +
           ComboBoxR.Width)
      );

    // ------------------------------------------------------------
    // Pfad nur hinzufügen, wenn noch nicht vorhanden
    // ------------------------------------------------------------
    if Assigned(FZipViews[2]) then ZipPathChanged(FZipViews[2]);

    if (ComboBoxR.Items.IndexOf(s) = -1) and
       not (IsSupportedArchive(ExcludeTrailingPathDelimiter(s)) and
         FileExists(ExcludeTrailingPathDelimiter(s))) then
      ComboBoxR.Items.Insert(0, s);

    // ------------------------------------------------------------
    // Nur bei normaler Navigation ausführen
    // ------------------------------------------------------------

    if (FRefreshDepth = 0) and not Suche_ItemAnzeigen then
    begin
      if FormLoaded then
        FStatusUpdateSides := FStatusUpdateSides or 2
      else
        SB_Right;
    end;


    // ------------------------------------------------------------
    // Reset für Suche
    // ------------------------------------------------------------
    // Keine Nachrichtenverarbeitung mitten im Listenaufbau.

    Suche_ItemAnzeigen := False;

    // ------------------------------------------------------------
    // ZL bleibt erhalten
    // ------------------------------------------------------------
    ZL;


  finally
    FFolderChangeActive2 := False;
    // Die Freigabe erst nach Rueckkehr aus LMD. Spaete Spaltenmeldungen
    // sollen einen fertigen lokalen Ordner nicht erneut kuenstlich verzoegern.
    if PathChanged then
      FFastNavigationPaint[2] := FormLoaded and (FParentNavigationList = nil) and
        (FolderColumnQuietDelay(2) = 30) and not OneDriveColumnTransition(2);
    if FFastNavigationPaint[2] then FColumnQuietUntil[2] := 0;
    if not PathChanged and not FFolderRedrawLocked[2] and
       (FParentNavigationList <> LMDShellList2) then ClearNavigationAttributes(2);
    SyncFolderTab(2);
    if FormLoaded and not FZipPilotActive then
      PostMessage(Handle, WM_APP + 197, 2, 0);
    // Freigabe erst nach Rueckkehr aus der LMD-Navigation.
    if FFolderRedrawLocked[2] and FormLoaded and
      PostMessage(Handle, WM_APP + 173, 2, 0) then
    begin
      // Die Layout-Nachricht uebernimmt die abschliessende Neuzeichnung.
    end
    else
    begin
      try
        // Fallback ohne Layout-Nachricht: die Sperre synchron abschliessen.
        if FFolderRedrawLocked[2] then FColumnQuietUntil[2] := 0;
        RestoreStableInfoColumns(LMDShellList2);
        FitShellListColumns(LMDShellList2);
      finally
        if FParentNavigationList <> LMDShellList2 then
          ClearNavigationAttributes(2);
        if FFolderRedrawLocked[2] then
        begin
          FFastNavigationPaint[2] := False;
          ClearVerifiedNavOrder(2);
          FFolderRedrawLocked[2] := False;
          HeaderHandle := SendMessage(LMDShellList2.Handle, LVM_GETHEADER, 0, 0);
          if HeaderHandle <> 0 then
            SendMessage(HeaderHandle, WM_SETREDRAW, 1, 0);
          SendMessage(LMDShellList2.Handle, WM_SETREDRAW, 1, 0);
          if OneDriveRepaint or (FOneDriveWidth[2] > 0) then
            RedrawWindow(LMDShellList2.Handle, nil, 0,
              RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or RDW_ALLCHILDREN)
          else
            RedrawWindow(LMDShellList2.Handle, nil, 0,
              RDW_INVALIDATE or RDW_ALLCHILDREN);
        end;
        if ((FStatusUpdateSides and 2) <> 0) and not FStatusUpdatePending then
          FStatusUpdatePending := PostMessage(Handle, WM_APP + 175, 0, 0);
      end;
    end;

  end;
end;

// PDF zu Bilder
procedure TFreePDF64_Form.ExtractBtnClick(Sender: TObject);
var
  PDFDatei, Bildziel, Basis: string;
  ShellList: TLMDShellList;
  Lines: TStringList;
  Stats: TPDFExtractResult;
  OldCursor: TCursor;
  F: TextFile;
  I, J: Integer;
begin
  if PDFImageConversionActive or TransferUIActive then Exit;
  FavClose;
  if Assigned(wcActive) then
  begin
    if wcActive.Name = 'LMDShellList1' then LMDShellList1.SetFocus
    else if wcActive.Name = 'LMDShellList2' then LMDShellList2.SetFocus;
  end;
  if LMDShellList1.Focused then ShellList := LMDShellList1
  else ShellList := LMDShellList2;
  PDFDatei := '';
  if (ShellList.SelCount = 1) and Assigned(ShellList.SelectedItem) then
    PDFDatei := ShellList.SelectedItem.PathName;
  if not SameText(ExtractFileExt(PDFDatei), '.pdf') or not FileExists(PDFDatei) then
  begin
    MessageDlgCenter('PDF-Bilder: Bitte EINE PDF-Datei auswählen!', mtInformation, [mbOk]);
    Exit;
  end;
  // Wie bisher separate Ausgabeordner, keine vorhandenen Bilder überschreiben.
  Basis := IncludeTrailingPathDelimiter(Ziel) + 'Extrahierte Bilder';
  Bildziel := Basis;
  J := 0;
  while DirectoryExists(Bildziel) or FileExists(Bildziel) do
  begin
    Inc(J);
    Bildziel := Basis + '_' + IntToStr(J);
  end;

  Lines := TStringList.Create;
  Stats := Default(TPDFExtractResult);
  OldCursor := Screen.Cursor;
  try
    Screen.Cursor := crHourGlass;
    try
      Stats := PDFiumExtractImages(PDFDatei, Bildziel, Lines);
    except
      on E: Exception do
      begin
        Inc(Stats.Failed);
        Lines.Add('Fehler bei der Bildextraktion: ' + E.Message);
      end;
    end;
    Lines.Insert(0, 'Zielverzeichnis: ' + Bildziel);
    Memo1.Lines.Assign(Lines);
    if Logdatei.Checked then
    begin
      AssignFile(F, PChar(ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt'));
      try Append(F) except Rewrite(F) end;
      try
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' =======> EXTRAHIERTE BILDER'));
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' -              Befehle: PDFium: "' + PDFDatei + '" -> "' + Bildziel + '"'));
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' -           Quelldatei: ' + PDFDatei));
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' -           Dateigröße: ' + FormatByteString(MyFileSize(PDFDatei))));
        for I := 0 to Lines.Count - 1 do
          Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' - ' + Lines[I]));
      finally
        CloseFile(F);
      end;
    end;
  finally
    Screen.Cursor := OldCursor;
    Lines.Free;
  end;
  ExpandBottomDetails;
  Memo1.Perform(EM_LineScroll, 0, -Memo1.Lines.Count - 1);
  MemoSearchOpen;
  if Stats.Failed > 0 then
    MessageDlgCenter('Bildextraktion nicht vollständig. Bitte die Ausgabe prüfen.',
      mtWarning, [mbOk])
  else if Stats.Saved = 0 then
    MessageDlgCenter('Die PDF enthält keine extrahierbaren Bildobjekte.', mtInformation, [mbOk])
  else if Einstellungen_Form.SystemklangCB.Checked then
    PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\confirmation.wav');
end;

// Erstelle PDF zu HTML
procedure TFreePDF64_Form.HTMLBtnClick(Sender: TObject);
var
  PDFDatei, HTMLZiel, Basis, IndexFile: string;
  ShellList: TLMDShellList;
  PageCount, Warnings, J: Integer;
  F: TextFile;
begin
  if PDFImageConversionActive or TransferUIActive or Überwachung_Erstellung then Exit;
  FavClose;
  if Assigned(wcActive) then
  begin
    if wcActive.Name = 'LMDShellList1' then LMDShellList1.SetFocus
    else if wcActive.Name = 'LMDShellList2' then LMDShellList2.SetFocus;
  end;
  if LMDShellList1.Focused then ShellList := LMDShellList1
  else ShellList := LMDShellList2;
  PDFDatei := '';
  if (ShellList.SelCount = 1) and Assigned(ShellList.SelectedItem) then
    PDFDatei := ShellList.SelectedItem.PathName;
  if not SameText(ExtractFileExt(PDFDatei), '.pdf') or not FileExists(PDFDatei) then
  begin
    MessageDlgCenter('PDF zu HTML: Bitte EINE PDF-Datei auswählen!', mtInformation, [mbOk]);
    Exit;
  end;

  Basis := IncludeTrailingPathDelimiter(Ziel) + 'HTML';
  HTMLZiel := Basis;
  J := 0;
  while DirectoryExists(HTMLZiel) or FileExists(HTMLZiel) do
  begin
    Inc(J);
    HTMLZiel := Basis + '_' + IntToStr(J);
  end;
  IndexFile := IncludeTrailingPathDelimiter(HTMLZiel) + 'index.html';
  PageCount := 0;
  Warnings := 0;
  // Keine parallele PDFium-Verarbeitung über die automatische Überwachung.
  PDFImageConversionActive := True;
  try
    try
      RunArchiveProgress(Self, 'PDF zu HTML', procedure
      begin
        PageCount := PDFiumExportHTML(PDFDatei, HTMLZiel,
          procedure(const Info: string; Completed, Total: Integer)
          begin
            ReportArchiveProgress(Info, Completed, Total);
          end, Warnings);
      end);
    except
      on E: EAbort do Exit;
      on E: Exception do
      begin
        MessageDlgCenter('PDF zu HTML: ' + E.Message, mtError, [mbOk]);
        Exit;
      end;
    end;
  finally
    PDFImageConversionActive := False;
    // Eine während eines längeren Exports eingetroffene Druckdatei darf
    // nicht wegen der Wartezeit des Exportdialogs als veraltet gelten.
    if PDF_UeberwachungAktiv then PDF_Ueberwachung_StartTick := GetTickCount;
  end;
  if PageCount <= 0 then Exit;

  Memo1.Clear;
  Memo1.Lines.Add('PDFium – PDF zu HTML');
  Memo1.Lines.Add('Quelldatei: ' + PDFDatei);
  Memo1.Lines.Add('Seiten: ' + IntToStr(PageCount));
  Memo1.Lines.Add('Zieldatei: ' + IndexFile);
  if Warnings > 0 then
    Memo1.Lines.Add('Hinweis: Textebene auf ' + IntToStr(Warnings) + ' Seite(n) nicht lesbar.');
  if Logdatei.Checked then
  begin
    AssignFile(F, PChar(ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt'));
    try Append(F) except Rewrite(F) end;
    try
      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' =======> FORMATAUSWAHL: PDF zu HTML'));
      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' -              Befehle: PDFium: "' + PDFDatei + '" -> "' + IndexFile + '"'));
      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' -           Quelldatei: ' + PDFDatei));
      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' -               Seiten: ' + IntToStr(PageCount)));
      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' -            Zieldatei: ' + IndexFile));
      if Warnings > 0 then
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' - Hinweis: Textebene auf ' + IntToStr(Warnings) + ' Seite(n) nicht lesbar.'));
    finally
      CloseFile(F);
    end;
  end;
  ExpandBottomDetails;
  Memo1.Perform(EM_LineScroll, 0, -Memo1.Lines.Count - 1);
  MemoSearchOpen;
  if Einstellungen_Form.SystemklangCB.Checked then
    PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\confirmation.wav');
  if Einstellungen_Form.AnzeigenCB.Checked then
    if ShellExecute(Handle, 'open', PChar(IndexFile), nil, nil, SW_SHOWNORMAL) <= 32 then
      MessageDlgCenter('HTML wurde erstellt. Der Browser konnte nicht geöffnet werden.',
        mtInformation, [mbOk]);
end;

procedure TFreePDF64_Form.LMDShellList1Click(Sender: TObject);
var
  FocusedItem: TListItem;
begin
  FavClose;

  if LMDShellList1.Items.Count = 0 then
    Exit;

  Memo1.Clear;

  if LMDShellList1.SelCount = 0 then
  begin
    FocusedItem := LMDShellList1.ItemFocused;
    if Assigned(FocusedItem) then
      FocusedItem.Selected := True;
    Exit;
  end
  else
    if Image1.Visible then
    Image1.Picture.LoadFromFile(LMDShellList1.SelectedItem.PathName);
end;

// Starte die Erstellung mit Doppelklick auf ein Listenelement, außer es ist ein Verzeichnis...
procedure TFreePDF64_Form.LMDShellList1DblClick(Sender: TObject);
begin
  if LMDShellList1.SelCount = 0 then
    Exit;

  if ZipFolder(LMDShellList1) or
     (Assigned(LMDShellList1.SelectedItem) and IsSupportedArchive(LMDShellList1.SelectedItem.PathName)) then
  begin
    LMDShellList1.SuppressDefaultAction := False;
    Exit;
  end;

  // ------------------------------------------------------------
  // Doppelklick auf ein Verzeichnis
  // ------------------------------------------------------------
  if System.SysUtils.DirectoryExists(
       LMDShellList1.SelectedItem.PathName) then
  begin
    // Die normale LMD-Ordnernavigation bleibt aktiv.
    // Das angeklickte Verzeichnis wird weiterhin automatisch
    // an LMDShellFolder1 übergeben.
    LMDShellList1.SuppressDefaultAction := False;

    // Zeichnen während des internen Verzeichniswechsels
    // unterdrücken.
    FDirectoryNavigation1 := True;
    LMDShellList1.Perform(WM_SETREDRAW, 0, 0);

    Exit;
  end;

  // ------------------------------------------------------------
  // Doppelklick auf eine Datei
  // ------------------------------------------------------------
  if DoppelK.Checked then
  begin
    // Die normale LMD-Aktion für die Datei unterdrücken.
    LMDShellList1.SuppressDefaultAction := True;

    PDF_Erstellung.Click;
  end
  else
    LMDShellList1.SuppressDefaultAction := False;
end;

procedure TFreePDF64_Form.LMDShellList1Enter(Sender: TObject);
begin
  FActiveListSide := 1;
  PostNavigationVisuals;
  UpdateZipNormalCommands;
  PDF_Erstellung.Enabled := True;

  if not FPaneTabFocusSwitch then NormalizeDriveSelection;

  Quelllabel.Color := clGradientActiveCaption;
  Ziellabel.Color := clBtnFace;
end;

procedure TFreePDF64_Form.ClearNavigationAttributes(Side: Integer);
begin
  FreeAndNil(FNavigationAttrs[Side]);
  FNavigationAttrPath[Side] := '';
  FNavigationAttrCount[Side] := 0;
  FNavigationAttrTick[Side] := 0;
end;

function TFreePDF64_Form.TryNavigationAttributes(Side: Integer; const ItemPath: string;
  Build: Boolean; out Attr: DWORD): Boolean;
const ProbeLimit = 12; MaxEntries = 50000; MaxAge = 500;
var ParentPath, Name: string; Data: TWin32FindData; H: THandle;
    Complete: Boolean;
    SizeValues: TSizeColumnValues;
    ShowHidden, ShowSystem: Boolean;
begin
  Result := False;
  if not LocalNavigationPath(ItemPath) or (Length(ItemPath) <= 3) then Exit;
  ParentPath := ExtractFileDir(ItemPath);
  Name := ExtractFileName(ItemPath);
  if (ParentPath = '') or (Name = '') then Exit;
  if FNavigationAttrPath[Side] <> ParentPath then
  begin
    if not Build then Exit;
    ClearNavigationAttributes(Side);
    FNavigationAttrPath[Side] := ParentPath;
  end;
  if Build and not Assigned(FNavigationAttrs[Side]) then
  begin
    if FNavigationAttrCount[Side] >= ProbeLimit then Exit;
    Inc(FNavigationAttrCount[Side]);
    if (FNavigationAttrCount[Side] < ProbeLimit) or
       (GetDriveType(PChar(ExtractFileDrive(ParentPath) + '\')) <> DRIVE_FIXED) then Exit;
    H := Winapi.Windows.FindFirstFile(PChar(IncludeTrailingPathDelimiter(ParentPath) + '*'), Data);
    if H = INVALID_HANDLE_VALUE then Exit;
    Complete := False;
    SizeValues := Default(TSizeColumnValues);
    ShowHidden := VersteckteDateienanzeigen1.Checked;
    ShowSystem := SystemFilesEnabled;
    try
      try
        FNavigationAttrs[Side] := TDictionary<string, DWORD>.Create;
        repeat
          Name := string(PChar(@Data.cFileName[0]));
          if (Name <> '.') and (Name <> '..') then
          begin
            FNavigationAttrs[Side].AddOrSetValue(Name, Data.dwFileAttributes);
            if ((Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) = 0) and
               (ShowHidden or ((Data.dwFileAttributes and FILE_ATTRIBUTE_HIDDEN) = 0)) and
               (ShowSystem or ((Data.dwFileAttributes and FILE_ATTRIBUTE_SYSTEM) = 0)) then
              IncludeSizeColumnValue(SizeValues,
                (UInt64(Data.nFileSizeHigh) shl 32) or Data.nFileSizeLow);
          end;
          if FNavigationAttrs[Side].Count >= MaxEntries then Break;
          if not Winapi.Windows.FindNextFile(H, Data) then
          begin
            Complete := GetLastError = ERROR_NO_MORE_FILES;
            Break;
          end;
        until False;
      except
        // Cache ist optional; die bisherige Einzelabfrage bleibt der Rueckfall.
        Complete := False;
      end;
    finally
      Winapi.Windows.FindClose(H);
      if not Complete then FreeAndNil(FNavigationAttrs[Side]);
    end;
    FNavigationAttrTick[Side] := GetTickCount64;
    if Complete then SetSizeColumnValues(Side, ParentPath, SizeValues);
    Name := ExtractFileName(ItemPath);
  end;
  if Assigned(FNavigationAttrs[Side]) and
     (GetTickCount64 - FNavigationAttrTick[Side] <= MaxAge) and
     FNavigationAttrs[Side].TryGetValue(Name, Attr) and
     ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) = 0) then
    Result := True;
end;

function ShellItemHasSystemAttribute(Sender: TObject;
  ShellItem: TLMDCustomShellItem): Boolean;
var
  ItemPath, BasePath, ItemName: string;
  Attr: DWORD;
  FindData: TWin32FindData;
  FindHandle: THandle;
begin
  Result := False;
  if not Assigned(ShellItem) then
    Exit;

  // PathName ist der vollstaendige Dateisystempfad des Shell-Eintrags.
  // DisplayName ist dafuer ungeeignet, da es z.B. die Erweiterung ausblenden
  // oder einen lokalisierten Anzeigenamen enthalten kann.
  ItemPath := Trim(ShellItem.PathName);

  // Nur wenn die Shell keinen Pfad liefert, auf den Namen im aktiven
  // Verzeichnis zurueckfallen.
  if (ItemPath = '') or (ExtractFilePath(ItemPath) = '') then
  begin
    BasePath := '';
    if Sender = FreePDF64_Form.LMDShellList1 then
      BasePath := FreePDF64_Form.LMDShellFolder1.ActiveFolder.PathName
    else if Sender = FreePDF64_Form.LMDShellList2 then
      BasePath := FreePDF64_Form.LMDShellFolder2.ActiveFolder.PathName;

    ItemName := ExtractFileName(Trim(ShellItem.DisplayName));
    if (BasePath = '') or (ItemName = '') then
      Exit;
    ItemPath := IncludeTrailingPathDelimiter(BasePath) + ItemName;
  end;

  // Laufwerkswurzeln sind keine auszublendenden Systemverzeichnisse.
  if (Length(ItemPath) = 3) and (ItemPath[2] = ':') and
     (ItemPath[3] = '\') then
    Exit;

  if (Sender = FreePDF64_Form.LMDShellList1) and
     FreePDF64_Form.TryNavigationAttributes(1, ItemPath, True, Attr) then
    Exit((Attr and FILE_ATTRIBUTE_SYSTEM) <> 0);
  if (Sender = FreePDF64_Form.LMDShellList2) and
     FreePDF64_Form.TryNavigationAttributes(2, ItemPath, True, Attr) then
    Exit((Attr and FILE_ATTRIBUTE_SYSTEM) <> 0);
  Attr := GetFileAttributes(PChar(ItemPath));
  if Attr = INVALID_FILE_ATTRIBUTES then
  begin
    // Gesperrte Systemdateien: Attribute aus dem Verzeichniseintrag lesen.
    FindHandle := Winapi.Windows.FindFirstFile(PChar(ItemPath), FindData);
    if FindHandle <> INVALID_HANDLE_VALUE then
    try
      Attr := FindData.dwFileAttributes;
    finally
      Winapi.Windows.FindClose(FindHandle);
    end;
  end;
  Result := (Attr <> INVALID_FILE_ATTRIBUTES) and
    ((Attr and FILE_ATTRIBUTE_SYSTEM) <> 0);
end;

// Gemeinsamer Filter für beide Dateilisten.
procedure TFreePDF64_Form.ApplyShellListFilter(Sender: TObject;
  ShellItem: TLMDCustomShellItem; var Accept: Boolean);
begin
  Accept := ShowNetworkShares.Checked or not ShellItem.DisplayName.Contains('\\');
  if Accept and not SystemFilesEnabled then
    if ShellItemHasSystemAttribute(Sender, ShellItem) then Accept := False;
  if Accept then ApplyActualName(ShellItem);
end;

procedure TFreePDF64_Form.LMDShellList1FilterItem(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
begin
  ApplyShellListFilter(Sender, ShellItem, Accept);
end;

procedure TFreePDF64_Form.LMDShellList1InfoTip(Sender: TObject; Item: TListItem;
  var InfoTip: string);
begin
  InfoTip := '';
end;

procedure TFreePDF64_Form.LMDShellList2InfoTip(Sender: TObject; Item: TListItem;
  var InfoTip: string);
begin
  InfoTip := '';
end;

procedure TFreePDF64_Form.WMSelectionCaption(var Msg: TMessage);
var S: string;
begin
  FSelectionCaptionPending := False;
  if TransferUIActive or (FRefreshDepth <> 0) then Exit;
  S := 'Markiert: ' + IntToStr(PDFCreationSelectionCount(LMDShellList1)) + ' => Erstellung starten!';
  if PDF_Erstellung.Caption <> S then PDF_Erstellung.Caption := S;
end;

procedure TFreePDF64_Form.LMDShellList1Change(Sender: TObject; Item: TListItem;
  Change: TItemChange);
begin
  if FRefreshDepth <> 0 then Exit;
  if TransferUIActive then
  begin
    FStatusUpdateSides := FStatusUpdateSides or 1;
    Exit;
  end;
  if Change = ctState then
  begin
    if not FSelectionCaptionPending then
      FSelectionCaptionPending := PostMessage(Handle, WM_APP + 200, 0, 0);
    Exit; // Auswahl aendert weder Dateianzahl noch Verzeichnisgroesse.
  end;

  FStatusUpdateSides := FStatusUpdateSides or 1;
  if not TransferUIActive and not FStatusUpdatePending then
  begin
    FStatusUpdatePending := PostMessage(Handle, WM_APP + 175, 0, 0);
  end;
end;

procedure TFreePDF64_Form.LMDShellList2Change(Sender: TObject; Item: TListItem;
  Change: TItemChange);
begin
  if FRefreshDepth <> 0 then Exit;
  if Change = ctState then Exit; // Keine Verzeichniszaehlung bei Auswahlwechsel.
  FStatusUpdateSides := FStatusUpdateSides or 2;
  if not TransferUIActive and not FStatusUpdatePending then
  begin
    FStatusUpdatePending := PostMessage(Handle, WM_APP + 175, 0, 0);
  end;
end;

procedure TFreePDF64_Form.LMDShellList2Click(Sender: TObject);
var
  FocusedItem: TListItem;
begin
  FavClose;

  if LMDShellList2.Items.Count = 0 then
    Exit;

  Memo1.Clear;

  if LMDShellList2.SelCount = 0 then
  begin
    FocusedItem := LMDShellList2.ItemFocused;
    if Assigned(FocusedItem) then
      FocusedItem.Selected := True;
    Exit;
  end
  else
    if Image2.Visible then
    Image2.Picture.LoadFromFile(LMDShellList2.SelectedItem.PathName)
end;

procedure TFreePDF64_Form.LMDShellList2Enter(Sender: TObject);
begin
  FActiveListSide := 2;
  PostNavigationVisuals;
  UpdateZipNormalCommands;
  PDF_Erstellung.Enabled := False;

  if not FPaneTabFocusSwitch then NormalizeDriveSelection;

  Ziellabel.Color := clGradientActiveCaption;
  Quelllabel.Color := clBtnFace;
end;

procedure TFreePDF64_Form.LMDShellList2FilterItem(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
begin
  ApplyShellListFilter(Sender, ShellItem, Accept);
end;

function TFreePDF64_Form.MarkedItemKey(AFolder: TLMDShellFolder;
  AList: TLMDShellList; AIndex: Integer): string;
var
  FolderPath, Caption: string;
begin
  Result := '';
  if not Assigned(AFolder) or not Assigned(AFolder.ActiveFolder) or
     (AIndex < 0) or (AIndex >= AList.Items.Count) then Exit;
  Caption := AList.Items[AIndex].Caption;
  if (Caption = '') or (Caption = '..') then Exit;
  FolderPath := ExcludeTrailingPathDelimiter(AFolder.ActiveFolder.PathName);
  Result := LowerCase(IncludeTrailingPathDelimiter(FolderPath) + Caption);
end;

// Rote Markierungen gehoeren zu vorhandenen Eintraegen, nicht fuer immer
// zu einem einmal verwendeten Dateinamen. Nur nachgewiesen fehlende Dateien
// entfernen; bei Zugriffsfehlern oder unklarem Shell-Cache nichts verwerfen.
procedure TFreePDF64_Form.PruneMissingMarkedItems(AList: TLMDShellList);
var
  Side: Integer;
  AFolder: TLMDShellFolder;
  Marks, Present: TDictionary<string, Byte>;
  Keys: TArray<string>;
  Prefix, Path, K, N1, N2: string;
  Ctx: TRttiContext;
  Field: TRttiField;
  Cache, Obj: TObject;
  Raw: TList;
  Item: TLMDCustomShellItem;
  Changed: Boolean;
  function DefinitelyMissing(const APath: string): Boolean;
  var Attr, ErrorCode: DWORD;
  begin
    Result := False;
    if APath = '' then Exit;
    Attr := Winapi.Windows.GetFileAttributes(PChar(APath));
    if Attr <> INVALID_FILE_ATTRIBUTES then Exit;
    ErrorCode := GetLastError;
    Result := ErrorCode in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND];
  end;
  function ReadExistingAliases: Boolean;
  var J: Integer;
  begin
    Result := False;
    Field := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
    if Field = nil then Exit;
    Cache := Field.GetValue(AList).AsObject;
    if Cache = nil then Exit;
    Field := Ctx.GetType(Cache.ClassType).GetField('FList');
    if Field = nil then Exit;
    Obj := Field.GetValue(Cache).AsObject;
    if not (Obj is TList) then Exit;
    Raw := TList(Obj);
    if Raw.Count <> AList.Items.Count then Exit;
    // Nur Namensdaten aus dem vorhandenen LMD-Cache lesen; keine
    // virtuellen ListItems fuer die komplette Liste materialisieren.
    for J := 0 to Raw.Count - 1 do
    begin
      if not (TObject(Raw[J]) is TLMDCustomShellItem) then Exit;
      Item := TLMDCustomShellItem(Raw[J]);
      if Item.DisplayName = '..' then Continue;
      N1 := Prefix + LowerCase(Item.DisplayName);
      N2 := Prefix + LowerCase(Item.ExtDisplayName);
      if not (Marks.ContainsKey(N1) or Marks.ContainsKey(N2)) then Continue;
      // Eine Markierung kann den lokalisierten Anzeigenamen bzw. einen
      // Namen ohne Dateiendung enthalten. Deshalb den echten Pfad pruefen.
      Path := Item.PathName;
      if DefinitelyMissing(Path) then Continue;
      if Marks.ContainsKey(N1) then Present.AddOrSetValue(N1, 0);
      if Marks.ContainsKey(N2) then Present.AddOrSetValue(N2, 0);
    end;
    Result := True;
  end;
begin
  if AList = LMDShellList1 then begin Side := 1; AFolder := LMDShellFolder1; end
  else if AList = LMDShellList2 then begin Side := 2; AFolder := LMDShellFolder2; end
  else Exit;
  Marks := FMarkedPaths[Side];
  if not Assigned(Marks) or (Marks.Count = 0) then Exit;
  if not Assigned(AFolder.ActiveFolder) or ZipFolder(AList) then Exit;
  Path := AFolder.ActiveFolder.PathName;
  // Bei virtuellen Shell-Ordnern keine Dateisystem-Identitaeten raten.
  if (ExtractFileDrive(Path) = '') or not DirectoryExists(Path) then Exit;
  Prefix := LowerCase(IncludeTrailingPathDelimiter(Path));
  Present := TDictionary<string, Byte>.Create;
  Ctx := TRttiContext.Create;
  try
    try
      // Bei einem leeren Dateifenster existieren keine sichtbaren Aliase.
      // Auch ohne initialisierten LMD-Cache koennen fehlende alte Pfade
      // deshalb sicher bereinigt werden.
      if AList.Items.Count > 0 then
        if not ((AList.Items.Count = 1) and (AList.Items[0].Caption = '..')) then
          if not ReadExistingAliases then Exit;
    except
      // Unbekannter LMD-Cache: keine bestehenden Markierungen verlieren.
      Exit;
    end;
    Keys := Marks.Keys.ToArray;
    Changed := False;
    for K in Keys do
      if (Copy(K, 1, Length(Prefix)) = Prefix) and
         not Present.ContainsKey(K) and DefinitelyMissing(K) then
      begin
        Marks.Remove(K);
        Changed := True;
      end;
    if Changed then
    begin
      AList.Invalidate;
    end;
  finally
    Ctx.Free;
    Present.Free;
  end;
end;

procedure TFreePDF64_Form.ToggleMarkedItem(AList: TLMDShellList;
  AFolder: TLMDShellFolder; ASide, AIndex: Integer);
var
  Key: string;
begin
  if (ASide < 1) or (ASide > 2) or not Assigned(FMarkedPaths[ASide]) then Exit;
  Key := MarkedItemKey(AFolder, AList, AIndex);
  if Key = '' then Exit;
  if not FMarkedPaths[ASide].ContainsKey(Key) then
    FMarkedPaths[ASide].Add(Key, 0)
  else
    FMarkedPaths[ASide].Remove(Key);
  FMarkedDrawKnown[ASide] := False;
  SendMessage(AList.Handle, LVM_REDRAWITEMS, AIndex, AIndex);
end;

procedure TFreePDF64_Form.MarkAllItems(AList: TLMDShellList;
  AFolder: TLMDShellFolder; ASide: Integer);
var
  I: Integer;
  Prefix, Caption: string;
begin
  if (ASide < 1) or (ASide > 2) or not Assigned(FMarkedPaths[ASide]) or
     not Assigned(AFolder) or not Assigned(AFolder.ActiveFolder) then Exit;
  Prefix := IncludeTrailingPathDelimiter(ExcludeTrailingPathDelimiter(AFolder.ActiveFolder.PathName));
  for I := 0 to AList.Items.Count - 1 do
  begin
    Caption := AList.Items[I].Caption;
    if (Caption <> '') and (Caption <> '..') then
      FMarkedPaths[ASide].AddOrSetValue(LowerCase(Prefix + Caption), 0);
  end;
  FMarkedDrawKnown[ASide] := False;
  AList.Invalidate;
end;

procedure TFreePDF64_Form.ClearMarkedItems(AList: TLMDShellList; ASide: Integer);
var
  State: TLVItem;
  HadMarks: Boolean;
begin
  if (ASide < 1) or (ASide > 2) or not Assigned(AList) then Exit;

  FShiftArrowMode[ASide] := samIdle;
  HadMarks := Assigned(FMarkedPaths[ASide]) and (FMarkedPaths[ASide].Count > 0);
  FMarkedDrawKnown[ASide] := False;
  // Interne rote Markierungen und den nativen ListView-Auswahlzustand
  // gemeinsam entfernen. LVIS_FOCUSED bleibt bewusst unangetastet,
  // damit Cursorposition und Tastaturfokus erhalten bleiben.
  Inc(FRefreshDepth);
  try
    if HadMarks then FMarkedPaths[ASide].Clear;

    if AList.HandleAllocated and (SendMessage(AList.Handle, LVM_GETSELECTEDCOUNT, 0, 0) > 0) then
    begin
      State := Default(TLVItem);
      State.stateMask := LVIS_SELECTED;
      State.state := 0;
      SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(-1), LPARAM(@State));
    end;
  finally
    Dec(FRefreshDepth);
  end;

  // Der native Auswahlwechsel invalidiert seine Zeilen selbst. Nur das
  // Entfernen roter, eigener Markierungen benoetigt alle sichtbaren Zeilen.
  if HadMarks then AList.Invalidate;
end;

procedure TFreePDF64_Form.ApplyMarkedSelection(AList: TLMDShellList;
  AFolder: TLMDShellFolder; ASide: Integer);
var
  I: Integer;
  Key: string;
  State: TLVItem;
begin
  if (ASide < 1) or (ASide > 2) or not Assigned(FMarkedPaths[ASide]) or
     (FMarkedPaths[ASide].Count = 0) then Exit;
  Inc(FRefreshDepth);
  try
    State := Default(TLVItem);
    State.stateMask := LVIS_SELECTED;
    State.state := 0;
    SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(-1), LPARAM(@State));
    for I := 0 to AList.Items.Count - 1 do
    begin
      Key := MarkedItemKey(AFolder, AList, I);
      if (Key <> '') and FMarkedPaths[ASide].ContainsKey(Key) then
      begin
        State.state := LVIS_SELECTED;
        SendMessage(AList.Handle, LVM_SETITEMSTATE, I, LPARAM(@State));
      end;
    end;
  finally
    Dec(FRefreshDepth);
  end;
  AList.Invalidate;
end;

procedure TFreePDF64_Form.MarkRange(AList: TLMDShellList;
  AFolder: TLMDShellFolder; ASide, ACurrentIndex, ATargetIndex: Integer;
  AArrowStep: Boolean);
var
  I, FirstIndex, LastIndex, FirstChanged, LastChanged, SelectedIndex: Integer;
  Key: string;
  State: TLVItem;
begin
  if (ASide < 1) or (ASide > 2) or not Assigned(FMarkedPaths[ASide]) then Exit;
  if (ACurrentIndex < 0) or (ACurrentIndex >= AList.Items.Count) then Exit;
  ATargetIndex := EnsureRange(ATargetIndex, 0, AList.Items.Count - 1);
  FirstIndex := Min(ACurrentIndex, ATargetIndex);
  LastIndex := Max(ACurrentIndex, ATargetIndex);
  FirstChanged := -1;
  LastChanged := -1;
  if AArrowStep then
  begin
    // Nur den Ausgangseintrag bearbeiten, nie das Pfeiltastenziel.
    // Am Listenrand bei jeder Tastenwiederholung den Eintrag toggeln.
    Key := MarkedItemKey(AFolder, AList, ACurrentIndex);
    if ACurrentIndex = ATargetIndex then
    begin
      if Key = '' then Exit;
      FShiftArrowMode[ASide] := samIdle;
    end;
    if ApplyShiftArrowMark(FMarkedPaths[ASide], Key, FShiftArrowMode[ASide]) then
    begin
      FirstChanged := ACurrentIndex;
      LastChanged := ACurrentIndex;
    end;
  end
  else
  begin
    // Umschalt+Klick und die übrigen Bereichstasten bleiben inklusiv.
    for I := FirstIndex to LastIndex do
    begin
      Key := MarkedItemKey(AFolder, AList, I);
      if (Key = '') or FMarkedPaths[ASide].ContainsKey(Key) then Continue;
      FMarkedPaths[ASide].Add(Key, 0);
      if FirstChanged < 0 then FirstChanged := I;
      LastChanged := I;
    end;
  end;
  if AArrowStep then
  begin
    // Wie in der ZIP-Liste folgt die hellblaue native Einzelauswahl dem
    // Cursor. Rote Markierungen bleiben unabhängig davon im Dictionary.
    Inc(FRefreshDepth);
    try
      State := Default(TLVItem);
      State.stateMask := LVIS_SELECTED;
      if SendMessage(AList.Handle, LVM_GETSELECTEDCOUNT, 0, 0) > 1 then
        SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(-1), LPARAM(@State))
      else
      begin
        SelectedIndex := ListView_GetNextItem(AList.Handle, -1, LVNI_SELECTED);
        if (SelectedIndex >= 0) and (SelectedIndex <> ATargetIndex) then
          SendMessage(AList.Handle, LVM_SETITEMSTATE, SelectedIndex, LPARAM(@State));
      end;
      State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
      State.state := State.stateMask;
      SendMessage(AList.Handle, LVM_SETITEMSTATE, ATargetIndex, LPARAM(@State));
    finally
      Dec(FRefreshDepth);
    end;
  end
  else if ListView_GetNextItem(AList.Handle, -1, LVNI_FOCUSED) <> ATargetIndex then
  begin
    State := Default(TLVItem);
    State.stateMask := LVIS_FOCUSED;
    State.state := LVIS_FOCUSED;
    SendMessage(AList.Handle, LVM_SETITEMSTATE, ATargetIndex, LPARAM(@State));
  end;
  SendMessage(AList.Handle, LVM_ENSUREVISIBLE, ATargetIndex, 0);
  // Alten und neuen Fokusrahmen ausdrücklich neu zeichnen,
  // auch wenn diese Zeilen bereits rot markiert sind.
  if Abs(ACurrentIndex - ATargetIndex) <= 1 then
  begin
    // Ein normaler Pfeiltastenschritt benötigt nur eine Invalidation.
    if (FirstChanged >= 0) or (ACurrentIndex <> ATargetIndex) then
      SendMessage(AList.Handle, LVM_REDRAWITEMS, FirstIndex, LastIndex);
  end
  else
  begin
    if FirstChanged >= 0 then
      SendMessage(AList.Handle, LVM_REDRAWITEMS, FirstChanged, LastChanged);
    if (FirstChanged < 0) or (ACurrentIndex < FirstChanged) or
       (ACurrentIndex > LastChanged) then
      SendMessage(AList.Handle, LVM_REDRAWITEMS, ACurrentIndex, ACurrentIndex);
    if (FirstChanged < 0) or (ATargetIndex < FirstChanged) or
       (ATargetIndex > LastChanged) then
      SendMessage(AList.Handle, LVM_REDRAWITEMS, ATargetIndex, ATargetIndex);
  end;
end;

function TFreePDF64_Form.MarkedForDrawing(AList: TLMDShellList;
  AFolder: TLMDShellFolder; ASide, AIndex: Integer): Boolean;
var Key: string;
begin
  Result := False;
  if not Assigned(FMarkedPaths[ASide]) or (FMarkedPaths[ASide].Count = 0) then Exit;
  if FMarkedDrawKnown[ASide] and (FMarkedDrawIndex[ASide] = AIndex) then
    Exit(FMarkedDrawValue[ASide]);
  Key := MarkedItemKey(AFolder, AList, AIndex);
  Result := (Key <> '') and FMarkedPaths[ASide].ContainsKey(Key);
  FMarkedDrawKnown[ASide] := True;
  FMarkedDrawIndex[ASide] := AIndex;
  FMarkedDrawValue[ASide] := Result;
end;

procedure TFreePDF64_Form.ApplyMarkedItemDraw(AList: TLMDShellList;
  AFolder: TLMDShellFolder; ASide: Integer; var Msg: TMessage);
var
  DrawInfo: PNMLVCustomDraw;
  ItemIndex: Integer;
begin
  if (Msg.Msg <> CN_NOTIFY) or (Msg.LParam = 0) or
     (ASide < 1) or (ASide > 2) or not Assigned(FMarkedPaths[ASide]) then Exit;
  if (PNMHdr(Msg.LParam)^.code <> NM_CUSTOMDRAW) or
     (PNMHdr(Msg.LParam)^.hwndFrom <> AList.Handle) then Exit;
  DrawInfo := PNMLVCustomDraw(Msg.LParam);
  if DrawInfo^.nmcd.dwDrawStage = CDDS_PREPAINT then
  begin
    FMarkedDrawKnown[ASide] := False;
    Msg.Result := CDRF_NOTIFYITEMDRAW;
    Exit;
  end;
  if DrawInfo^.nmcd.dwDrawStage = CDDS_ITEMPREPAINT then
  begin
    FMarkedDrawKnown[ASide] := False;
    ItemIndex := Integer(DrawInfo^.nmcd.dwItemSpec);
    if MarkedForDrawing(AList, AFolder, ASide, ItemIndex) then
    begin
      DrawInfo^.clrText := RGB(255, 0, 0);
      Msg.Result := CDRF_NEWFONT or CDRF_NOTIFYSUBITEMDRAW;
    end;
    Exit;
  end;
  if DrawInfo^.nmcd.dwDrawStage = (CDDS_ITEMPREPAINT or CDDS_SUBITEM) then
  begin
    ItemIndex := Integer(DrawInfo^.nmcd.dwItemSpec);
    if MarkedForDrawing(AList, AFolder, ASide, ItemIndex) then
    begin
      DrawInfo^.clrText := RGB(255, 0, 0);
      Msg.Result := CDRF_NEWFONT;
    end;
  end;
end;

procedure TFreePDF64_Form.HandleListKeyDown(AList: TLMDShellList; AFolder: TLMDShellFolder; ASide: Integer; var Key: Word; Shift: TShiftState);
var
  CurrentPath, Drive: string;
  FocusIndex, TargetIndex, PageCount: Integer;
  ArrowStep: Boolean;
begin
  FActiveListSide := ASide;
  if (Key = VK_RETURN) and (Shift = [ssAlt]) and not AList.IsEditing then
  begin
    Key := 0;
    PropertiesBtnClick(Self);
    Exit;
  end;
  ArrowStep := (Shift * [ssShift, ssCtrl, ssAlt] = [ssShift]) and
    (Key in [VK_UP, VK_DOWN]);
  if not ArrowStep and not (Key in [VK_SHIFT, VK_LSHIFT, VK_RSHIFT]) then
    FShiftArrowMode[ASide] := samIdle;

  if not AList.IsEditing and (Shift = [ssCtrl]) and (Key = Ord('A')) then
  begin
    MarkAllItems(AList, AFolder, ASide);
    Key := 0;
    Exit;
  end;

  if not AList.IsEditing and (Shift = []) and (Key = VK_INSERT) then
  begin
    FocusIndex := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM,
      WPARAM(-1), LVNI_FOCUSED));
    if FocusIndex < 0 then FocusIndex := AList.ItemIndex;
    ToggleMarkedItem(AList, AFolder, ASide, FocusIndex);
    Key := 0;
    Exit;
  end;

  if not AList.IsEditing and (Key = VK_ESCAPE) and
     Assigned(FMarkedPaths[ASide]) and (FMarkedPaths[ASide].Count > 0) then
  begin
    ClearMarkedItems(AList, ASide);
    Key := 0;
    Exit;
  end;

  if not AList.IsEditing and (ssShift in Shift) and
     (Key in [VK_UP, VK_DOWN, VK_HOME, VK_END, VK_PRIOR, VK_NEXT]) then
  begin
    FocusIndex := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM,
      WPARAM(-1), LVNI_FOCUSED));
    if FocusIndex < 0 then FocusIndex := AList.ItemIndex;
    TargetIndex := FocusIndex;
    case Key of
      VK_UP: Dec(TargetIndex);
      VK_DOWN: Inc(TargetIndex);
      VK_HOME: TargetIndex := 0;
      VK_END: TargetIndex := AList.Items.Count - 1;
      VK_PRIOR:
        begin
          PageCount := Integer(SendMessage(AList.Handle, LVM_GETCOUNTPERPAGE, 0, 0));
          Dec(TargetIndex, Max(1, PageCount));
        end;
      VK_NEXT:
        begin
          PageCount := Integer(SendMessage(AList.Handle, LVM_GETCOUNTPERPAGE, 0, 0));
          Inc(TargetIndex, Max(1, PageCount));
        end;
    end;
    MarkRange(AList, AFolder, ASide, FocusIndex, TargetIndex, ArrowStep);
    Key := 0;
    Exit;
  end;

  if (ssCtrl in Shift) or (ssShift in Shift) then FDriveMulti[ASide] := True
  else if Key in [VK_UP, VK_DOWN, VK_HOME, VK_END, VK_PRIOR, VK_NEXT] then FDriveMulti[ASide] := False;
  if (Key = VK_BACK) and not AList.IsEditing then
  begin
    Key := 0;
    if not Assigned(AFolder.ActiveFolder) then Exit;
    CurrentPath := ExcludeTrailingPathDelimiter(AFolder.ActiveFolder.PathName);
    Drive := ExtractFileDrive(CurrentPath);
    if (Drive <> '') and SameText(CurrentPath, Drive) then Exit;
    ParentNavigate(AList);
    Exit;
  end;

  // Den PDF-Prüfbericht nicht durch automatische Auswahlereignisse schließen.
  if not PDFReportActive and
     (not (Key in [VK_UP, VK_DOWN, VK_HOME, VK_END, VK_PRIOR, VK_NEXT]) or
      FBottomPreviewActive or (not FBottomCollapsed and (PDFPanel.Height > PDFPanelH)) or Assigned(FTextPreviewSource) or
      Assigned(FInfoPreviewSource) or (FInfoPreviewName <> '') or
      SearchPreviewWindowValid) then
  begin
    MemoBtn.Click;
  end;

  if (Key = VK_ESCAPE) then
  begin
    if SearchPreviewWindowValid then RestoreSearchPreviewWindow;
    Exit;
  end;

  if (Key = VK_DELETE) and (Shift = [ssShift]) and not AList.IsEditing then
  begin
    Key := 0;
    DeleteSelectionPermanent;
    Exit;
  end;

  if (Shift = []) and not AList.IsEditing then
    case Key of
      VK_F5, VK_F6, VK_F8, VK_DELETE:
        begin
          case Key of
            VK_F5: begin Key := 0; Kopieren1Click(Self); end;
            VK_F6: begin Key := 0; Bewegen1Click(Self); end;
          else
            Key := 0; Btn_DeleteClick(Self);
          end;
          Exit;
        end;
    end;

  if (Key = VK_SPACE) and (Shift = []) then
    RequestDirectorySize(AList, Key);

  if Key = VK_RETURN then
  begin
    AList.Open;
    if AList.SelCount = 0 then
      AList.Selected := AList.ItemFocused;
  end;
end;

procedure TFreePDF64_Form.LMDShellList1KeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  HandleListKeyDown(LMDShellList1, LMDShellFolder1, 1, Key, Shift);
end;

procedure TFreePDF64_Form.HandleListMouseDown(AList: TLMDShellList; ASide: Integer;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  HitItem: TListItem;
  HitIndex, FocusIndex: Integer;
  Folder: TLMDShellFolder;
  ItemState: TLVItem;
  Key: string;
begin
  // Das angeklickte Dateifenster sofort als aktiv setzen. OnEnter allein
  // reicht nicht in allen LMD-Fokus-/Mausabläufen zuverlässig aus.
  FActiveListSide := ASide;
  if ASide = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;

  if (ssCtrl in Shift) or (ssShift in Shift) then FDriveMulti[ASide] := True
  else if Button = mbLeft then FDriveMulti[ASide] := False;

  if (Button = mbLeft) and not AList.IsEditing then
  begin
    HitItem := AList.GetItemAt(X, Y);
    if Assigned(HitItem) then HitIndex := HitItem.Index else HitIndex := -1;
    // Den vor WM_LBUTTONDOWN gesicherten Fokus verwenden. OnMouseDown kann
    // bereits nach der nativen Fokusverschiebung aufgerufen worden sein.
    FocusIndex := FMouseDownFocusIndex[ASide];
    FMouseDownFocusIndex[ASide] := -1;
    if FocusIndex < 0 then
    begin
      FocusIndex := Integer(SendMessage(AList.Handle, LVM_GETNEXTITEM,
        WPARAM(-1), LVNI_FOCUSED));
      if FocusIndex < 0 then FocusIndex := AList.ItemIndex;
    end;

    if HitIndex >= 0 then
    begin
      if ssShift in Shift then
      begin
        // Zuerst den Eintrag unter dem Mauszeiger als aktiven Eintrag setzen.
        // Danach wird der Bereich einschließlich dieses Zieleintrags markiert.
        if FocusIndex < 0 then FocusIndex := HitIndex;
        FillChar(ItemState, SizeOf(ItemState), 0);
        ItemState.stateMask := LVIS_FOCUSED;
        ItemState.state := LVIS_FOCUSED;
        SendMessage(AList.Handle, LVM_SETITEMSTATE, HitIndex, LPARAM(@ItemState));
        MarkRange(AList, Folder, ASide, FocusIndex, HitIndex);
        SendMessage(AList.Handle, LVM_REDRAWITEMS, HitIndex, HitIndex);
      end
      else if ssCtrl in Shift then
      begin
        // Beim ersten Strg+Klick den bisherigen Cursor als Ausgangspunkt
        // übernehmen. Danach ausschließlich das Klickziel umschalten.
        if Assigned(FMarkedPaths[ASide]) then
        begin
          Key := MarkedItemKey(Folder, AList, HitIndex);
          if Key <> '' then
          begin
            if (FMarkedPaths[ASide].Count = 0) and (FocusIndex <> HitIndex) then
            begin
              Key := MarkedItemKey(Folder, AList, FocusIndex);
              if Key <> '' then
              begin
                FMarkedPaths[ASide].AddOrSetValue(Key, 0);
                FMarkedDrawKnown[ASide] := False;
                SendMessage(AList.Handle, LVM_REDRAWITEMS, FocusIndex, FocusIndex);
              end;
            end;
            ToggleMarkedItem(AList, Folder, ASide, HitIndex);
            AList.Update;
          end;
        end;
      end
      else
        ClearMarkedItems(AList, ASide);
    end
    else if not (ssCtrl in Shift) and not (ssShift in Shift) then
      ClearMarkedItems(AList, ASide);
  end;

  if Button = mbMiddle then
    ParentNavigate(AList);
end;

procedure TFreePDF64_Form.LMDShellList1MouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
begin
  if TryShellDrag(LMDShellList1, 1, Button, Shift, X, Y) then Exit;
  HandleListMouseDown(LMDShellList1, 1, Button, Shift, X, Y);
  TransferDragMouseDown(Sender, Button, Shift, X, Y);
end;

procedure TFreePDF64_Form.LMDShellList2KeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  HandleListKeyDown(LMDShellList2, LMDShellFolder2, 2, Key, Shift);
end;

procedure TFreePDF64_Form.LMDShellList2MouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X,
  Y: Integer);
begin
  if TryShellDrag(LMDShellList2, 2, Button, Shift, X, Y) then Exit;
  HandleListMouseDown(LMDShellList2, 2, Button, Shift, X, Y);
  TransferDragMouseDown(Sender, Button, Shift, X, Y);
end;

procedure TFreePDF64_Form.LMDShellList1SelectItem(Sender: TObject;
  Item: TListItem; Selected: Boolean);
begin
  if FRefreshDepth <> 0 then Exit;
  if TransferUIActive then Exit;
  // Ohne aktive Vorschau ist keine Shell-Objektabfrage erforderlich.
  if not Image1.Visible and (PDFReportActive or not FBottomPreviewActive) then Exit;
  // Der Elternordner darf als einzelner Navigationseintrag markiert sein.
  if Selected and Assigned(Item) and (Item.Caption = '..') then Exit;
  // Den PDF-Prüfbericht nicht durch automatische Auswahlereignisse schließen.
  if not PDFReportActive and FBottomPreviewActive then
  begin
    MemoBtn.Click;
  end;

  // Linkes Bild anzeigen durch KeyUp/Down - linke Maustaste wurde nicht gedrückt...
  if Image1.Visible and (GetKeyState(VK_LBUTTON) and $8000 = 0) then
  begin
    if (LMDShellList1.Focused and Assigned(LMDShellList1.Selected)) = True then
      if (Uppercase(ExtractFileExt(Auswahl)) = ('.JPG')) or
        (Uppercase(ExtractFileExt(Auswahl)) = ('.JPEG')) or
        (Uppercase(ExtractFileExt(Auswahl)) = ('.BMP')) or
        (Uppercase(ExtractFileExt(Auswahl)) = ('.PNG')) or
        (Uppercase(ExtractFileExt(Auswahl)) = ('.TIF')) then
      begin
        Auswahl := LMDShellList1.SelectedItem.PathName;
        LMDShellList2.Visible := False;
        Image1.Picture.LoadFromFile(Auswahl);
      end;
  end;
end;

procedure TFreePDF64_Form.LMDShellList2SelectItem(Sender: TObject;
  Item: TListItem; Selected: Boolean);
begin
  if FRefreshDepth <> 0 then Exit;
  if TransferUIActive then Exit;
  // Ohne aktive Vorschau ist keine Shell-Objektabfrage erforderlich.
  if not Image2.Visible and (PDFReportActive or not FBottomPreviewActive) then Exit;
  // Der Elternordner darf als einzelner Navigationseintrag markiert sein.
  if Selected and Assigned(Item) and (Item.Caption = '..') then Exit;
  // Den PDF-Prüfbericht nicht durch automatische Auswahlereignisse schließen.
  if not PDFReportActive and FBottomPreviewActive then
  begin
    MemoBtn.Click;
  end;

  // Rechtes Bild anzeigen durch KeyUp/Down - linke Maustaste wurde nicht gedrückt...
  if Image2.Visible and (GetKeyState(VK_LBUTTON) and $8000 = 0) then
  begin
    if (LMDShellList2.Focused and Assigned(LMDShellList2.Selected)) = True then
      if (Uppercase(ExtractFileExt(Auswahl)) = ('.JPG')) or
        (Uppercase(ExtractFileExt(Auswahl)) = ('.JPEG')) or
        (Uppercase(ExtractFileExt(Auswahl)) = ('.BMP')) or
        (Uppercase(ExtractFileExt(Auswahl)) = ('.PNG')) or
        (Uppercase(ExtractFileExt(Auswahl)) = ('.TIF')) then
      begin
        Auswahl := LMDShellList2.SelectedItem.PathName;
        LMDShellList1.Visible := False;
        Image2.Picture.LoadFromFile(Auswahl);
      end;
  end;
end;

function TreeDriveLetter(const S: string): Char;
var
  L: Integer;
begin
  Result := #0;
  L := Length(S);
  if (L = 2) and (S[2] = ':') then
    Result := UpCase(S[1])
  else if (L >= 4) and (S[L] = ')') and
    (S[L - 1] = ':') and (S[L - 3] = '(') then
    Result := UpCase(S[L - 2]);
  if not (Result in ['A'..'Z']) then
    Result := #0;
end;

function CompareActualTreeNodes(Node1, Node2: TTreeNode;
  Data: NativeInt): Integer; stdcall;
var
  D1, D2: Char;
begin
  D1 := TreeDriveLetter(Node1.Text);
  D2 := TreeDriveLetter(Node2.Text);
  if (D1 <> #0) and (D2 <> #0) then
    Result := Ord(D1) - Ord(D2)
  else if D1 <> #0 then
    Result := -1
  else if D2 <> #0 then
    Result := 1
  else
    Result := CompareText(Node1.Text, Node2.Text);
end;

procedure TFreePDF64_Form.LMDShellTreeExpanded(Sender: TObject; Node: TTreeNode);
begin
  if FActualNames and Assigned(Node) then
    Node.CustomSort(@CompareActualTreeNodes, 0);
end;

procedure TFreePDF64_Form.LMDShellTree1Change(Sender: TObject; Node: TTreeNode);
begin
  // JPEG-Fenster schließen
  if Image1.Visible then
  begin
    Image1.Visible := False;
    Image1.Picture := NIL;
    LMDShellList2.Visible := True;
  end;
end;

procedure TFreePDF64_Form.LMDShellTree1Click(Sender: TObject);
begin
  FavClose;
  LMDShellList1.SetFocus;
end;

procedure TFreePDF64_Form.LMDShellTree1FilterItem(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
begin
  Accept := ShowNetworkShares.Checked or not ShellItem.DisplayName.Contains('\\');
  if Accept and not SystemFilesEnabled and
     ShellItemHasSystemAttribute(Sender, ShellItem) then
    Accept := False;
  if Accept then ApplyActualName(ShellItem);
end;

procedure TFreePDF64_Form.LMDShellTree2FilterItem(Sender: TObject; ShellItem: TLMDCustomShellItem; var Accept: Boolean);
begin
  Accept := ShowNetworkShares.Checked or not ShellItem.DisplayName.Contains('\\');
  if Accept and not SystemFilesEnabled and
     ShellItemHasSystemAttribute(Sender, ShellItem) then
    Accept := False;
  if Accept then ApplyActualName(ShellItem);
end;

procedure TFreePDF64_Form.Loeschen1Click(Sender: TObject);
begin
  Btn_Delete.Click;
end;

procedure TFreePDF64_Form.LogBtMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  LogFile: String;
begin
  FavClose;

  LogFile := ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt';
  if not FileExists(LogFile) then
  begin
    MessageDlgCenter('Es ist noch keine Logdatei vorhanden.', mtInformation, [mbOK]);
    Exit;
  end;
  Memo1.Clear;

  // Linke Maustaste ? Log anzeigen
  if Button = mbLeft then
  begin
    Memo1.Lines.LoadFromFile(LogFile);

    PaneloverPrgB.Visible := True;
    PaneloverPrgB.Caption := LogFile;

    if Memo1.Lines.Count > 0 then
    begin
      ShowBottomPreview;

      // Buttons unsichtbar machen...
      PDF_Erstellung.Visible := False;
      FormatBtn.Visible      := False;
      PanelBottom.Visible    := False;
    end;

    // Abbruch-Button für Memofenster
    SetMemoButtonVisible(True);
  end

  // Rechte Maustaste ? Panel schließen oder Log extern öffnen
  else if Button = mbRight then
  begin
    // Panel offen? ? schließen
    if FBottomPreviewActive or
       (not FBottomCollapsed and (PDFPanel.Height > PDFPanelH)) then
      MemoBtnClick(Sender);

    // Externes Log-Programm
    if Einstellungen_Form.Edit2.Text = '' then
      Einstellungen_Form.Edit2.Text := 'notepad.exe';

    ShellExecute(
      Application.Handle,
      'open',
      PChar(Einstellungen_Form.Edit2.Text),
      PChar(' "' + LogFile + '"'),
      nil,
      SW_SHOWNORMAL
    );
  end;

  if (Button = mbLeft) and FBottomPreviewActive and
     (Memo1.Lines.Count > 0) then
    MemoSearchOpen;

  // Memo zur letzten Zeile scrollen
  Memo1.Perform(EM_LineScroll, 0, Memo1.Lines.Count - 1);
end;

procedure TFreePDF64_Form.Logdateiansehen1Click(Sender: TObject);
var
  LogFile: String;
begin
  FavClose;
  Memo1.Clear;

  LogFile := ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt';

  begin
    Memo1.Lines.LoadFromFile(LogFile);

    PaneloverPrgB.Visible := True;
    PaneloverPrgB.Caption := LogFile;

    if Memo1.Lines.Count > 0 then
    begin
      ShowBottomPreview;

      // Buttons unsichtbar machen...
      PDF_Erstellung.Visible := False;
      FormatBtn.Visible      := False;
      PanelBottom.Visible    := False;
    end;

    SetMemoButtonVisible(True);
  end;

  if FBottomPreviewActive and (Memo1.Lines.Count > 0) then
    MemoSearchOpen;

  // Memo zur letzten Zeile scrollen
  Memo1.Perform(EM_LineScroll, 0, Memo1.Lines.Count - 1);
end;

// FreePDF64 Postscript-Drucker: PortMonitor.log ansehen
procedure TFreePDF64_Form.PortMonitorlogansehen1Click(Sender: TObject);
begin
  FavClose;

  Memo1.Lines.LoadFromFile(IncludeTrailingPathDelimiter(GetEnvironmentVariable('ProgramData')) +
                           'FreePDF64\PortMonitor.log');
  PaneloverPrgB.Visible := True;
  PaneloverPrgB.Caption := IncludeTrailingPathDelimiter(GetEnvironmentVariable('ProgramData')) +
                           'FreePDF64\PortMonitor.log';

  if Memo1.Lines.Count > 0 then
  begin
    ShowBottomPreview;

    // Buttons unsichtbar machen...
    PDF_Erstellung.Visible := False;
    FormatBtn.Visible      := False;
    PanelBottom.Visible    := False;
  end;
  SetMemoButtonVisible(True);

  if FBottomPreviewActive and (Memo1.Lines.Count > 0) then
    MemoSearchOpen;

  // zur letzen Zeile:
  Memo1.Perform(EM_LineScroll, 0, Memo1.Lines.Count - 1);
end;


// Aufuf vom PopUp-Menü
procedure TFreePDF64_Form.Logdateiansehen2Click(Sender: TObject);
begin
  if Einstellungen_Form.Edit2.Text = '' then
    Einstellungen_Form.Edit2.Text := 'notepad.exe';

  ShellExecute(Application.Handle, 'open', PChar(Einstellungen_Form.Edit2.Text),
    PChar(' "' + ExtractFilePath(Application.ExeName) +
    'FreePDF64Log.txt' + '"'), NIL, SW_SHOWNORMAL)
end;

procedure TFreePDF64_Form.LogdateiClick(Sender: TObject);
begin
  Logdatei.Checked := Not Logdatei.Checked;
end;

// Logdatei (FreePDF64Log.txt) löschen
procedure TFreePDF64_Form.Logdateilschen1Click(Sender: TObject);
var
  Msg: String;
begin
  Msg := 'Soll die Logdatei wirklich gelöscht werden?';
  if MessageDlgCenter(Msg, mtInformation, [mbYes, mbNo]) = mrYes then
    if not DeleteFile(ExtractFilePath(Application.ExeName) + 'FreePDF64Log.txt') then
    begin
      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\alert.wav');
      // ShowMessage(SysErrorMessage(GetLastError));
    end;
end;

// PortMonitor.log löschen
procedure TFreePDF64_Form.PortMonitorLoglschen1Click(Sender: TObject);
var
  Msg: String;
begin
  Msg := 'Soll die PortMonitor.log wirklich gelöscht werden?';
  if MessageDlgCenter(Msg, mtInformation, [mbYes, mbNo]) = mrYes then
    if not DeleteFile(IncludeTrailingPathDelimiter(GetEnvironmentVariable('ProgramData')) + 'FreePDF64\PortMonitor.log') then
    begin
      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) + 'sounds\alert.wav');
      // ShowMessage(SysErrorMessage(GetLastError));
    end;
end;

procedure TFreePDF64_Form.MainMenu1Change(Sender: TObject; Source: TMenuItem;
  Rebuild: Boolean);
begin
  FavClose;
  if HandleAllocated and not (csDestroying in ComponentState) then
    PostMessage(Handle, WM_APP + 201, 0, 0);
end;

procedure TFreePDF64_Form.MarkEntfClick(Sender: TObject);
var
  I: Integer;
begin
  if FavoritePopupVisible(1) then
  begin
    for I := FavLbL.Items.Count - 1 downto 0 do
      if FavLbL.Selected[I] then
      begin
        FavLbL.Items.Delete(I);
        ListBoxL.Items.Delete(I);
        HideFavoritePopup(1);
      end
  end
  else if FavoritePopupVisible(2) then
  begin
    for I := FavLbR.Items.Count - 1 downto 0 do
      if FavLbR.Selected[I] then
      begin
        FavLbR.Items.Delete(I);
        ListBoxR.Items.Delete(I);
        HideFavoritePopup(2);
      end;
  end;
  Favoritenspeichern1.Click;
end;

procedure TFreePDF64_Form.Allelschen1Click(Sender: TObject);
var
  I: Integer;
  Msg: String;
begin
  Msg := 'Soll die komplette Favoritenliste wirklich gelöscht werden?';
  if MessageDlgCenter(Msg, mtInformation, [mbYes, mbNo]) = mrYes then
  begin
    if FavoritePopupVisible(1) then
    begin
      for I := ListBoxL.Items.Count - 1 downto 0 do
      begin
        FavLbL.Items.Delete(I);
        ListBoxL.Items.Delete(I);
        HideFavoritePopup(1);
      end;
    end
    else if FavoritePopupVisible(2) then
    begin
      for I := ListBoxR.Items.Count - 1 downto 0 do
      begin
        FavLbR.Items.Delete(I);
        ListBoxR.Items.Delete(I);
        HideFavoritePopup(2);
      end;
    end;
  end;
  Favoritenspeichern1.Click;
end;

procedure TFreePDF64_Form.Allemarkieren1Click(Sender: TObject);
var
  I: Integer;
begin
  if Assigned(FZipViews[1]) and FZipViews[1].ListView.Focused then
  begin FZipViews[1].SelectArchiveItems; Exit; end;
  if Assigned(FZipViews[2]) and FZipViews[2].ListView.Focused then
  begin FZipViews[2].SelectArchiveItems; Exit; end;
  if LMDShellList1.Focused then
  begin
    if LMDShellList1.SelCount > 1 then
    begin
      LMDShellList1.ClearSelection;
      LMDShellList1.ItemIndex := 0;
    end
    else
    begin
      LMDShellList1.Cursor := crHourGlass;
      FDriveMulti[1] := True;
      LMDShellList1.SelectAll;
      // Der Navigationseintrag '..' gehoert niemals zur Dateiauswahl.
      for I := 0 to LMDShellList1.Items.Count - 1 do
        if LMDShellList1.Items[I].Caption = '..' then
          LMDShellList1.Items[I].Selected := False;
      LMDShellList1.Cursor := crDefault;
    end;
  end
  else if LMDShellList2.Focused then
    if LMDShellList2.SelCount > 1 then
    begin
      LMDShellList2.ClearSelection;
      LMDShellList2.ItemIndex := 0;
    end
    else
    begin
      LMDShellList2.Cursor := crHourGlass;
      FDriveMulti[2] := True;
      LMDShellList2.SelectAll;
      // Der Navigationseintrag '..' gehoert niemals zur Dateiauswahl.
      for I := 0 to LMDShellList2.Items.Count - 1 do
        if LMDShellList2.Items[I].Caption = '..' then
          LMDShellList2.Items[I].Selected := False;
      LMDShellList2.Cursor := crDefault;
    end;
end;

// Extract Extension OHNE Punkt!
function ExtractFileExtensionWithoutDot(const FileName: string): string;
begin
  Result := Copy(ExtractFileExt(FileName), 2);
end;

// Lokale Volltextsuche im vorhandenen, schreibgeschützten Memo.
function TFreePDF64_Form.MemoSearchOwnsFocus: Boolean;
begin
  Result := Assigned(FMemoSearchPanel) and FMemoSearchPanel.Visible and
    (FMemoSearchEdit.Focused or (Memo1.Focused and
    (FMemoSearchEdit.GetTextLen > 0)));
end;

function TFreePDF64_Form.MemoSearchKey(Key: Word; Shift: TShiftState): Boolean;
var TextPos: Integer;
begin
  Result := True;
  Shift := Shift * [ssCtrl, ssShift, ssAlt];
  if MemoPreviewKey(Key, Shift) then Exit(True);
  if (Key = Ord('F')) and (Shift = [ssCtrl]) then
  begin
    MemoSearchOpen;
    Exit;
  end;
  Result := MemoSearchOwnsFocus;
  if not Result then Exit;
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    if FBottomPreviewActive and (FMemoSearchEdit.GetTextLen = 0) then
      MemoBtnClick(Self)
    else
      MemoSearchClear(True);
  end
  else if (Key in [VK_PRIOR, VK_NEXT]) and (Shift = []) and
    FMemoSearchEdit.Focused then
    MemoScrollPage(Key)
  else if (Key in [VK_HOME, VK_END]) and (Shift = []) and
    FMemoSearchEdit.Focused and (FMemoSearchEdit.GetTextLen = 0) then
  begin
    // Pos1/Ende bleiben beim Öffnen einer Vorschau sofort nutzbar.
    if Key = VK_HOME then TextPos := 0 else TextPos := Memo1.GetTextLen;
    MemoSelectAndScroll(TextPos, TextPos);
  end
  else if (Key in [VK_F3, VK_RETURN]) and (Shift = []) then
    MemoSearchFind(1)
  else if (Key = VK_F3) and (Shift = [ssShift]) then
    MemoSearchFind(-1)
  else
    Result := False;
end;

// Das native Windows-Edit zeichnet beim Scrollen teilweise direkt in sein
// Fenster. Nur das Ausgabepanel bekommt einen kompositierten Zeichenpuffer;
// Dateilisten, Registerkarten und das Hauptfenster bleiben unverändert.
procedure TFreePDF64_Form.EnableMemoBufferedPainting;
var
  Wnd: HWND;
  ExStyle: Longint;
begin
  Wnd := PDFPanel.Handle;
  ExStyle := GetWindowLong(Wnd, GWL_EXSTYLE);
  if (ExStyle and WS_EX_COMPOSITED) <> 0 then Exit;
  // WS_EX_COMPOSITED ist mit diesen Fensterklassenstilen nicht kompatibel.
  if (GetClassLong(Wnd, GCL_STYLE) and
     (CS_OWNDC or CS_CLASSDC or CS_PARENTDC)) <> 0 then Exit;
  SetWindowLong(Wnd, GWL_EXSTYLE, ExStyle or WS_EX_COMPOSITED);
  SetWindowPos(Wnd, 0, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or
    SWP_NOZORDER or SWP_NOACTIVATE or SWP_FRAMECHANGED);
end;

procedure TFreePDF64_Form.InitMemoSearch;
var
  B: TSpeedButton;
  M, BW: Integer;
begin
  if not Assigned(FMemoSearchPanel) then
  begin
    PDFPanel.DisableAlign;
    try
      FMemoSearchPanel := TPanel.Create(Self);
      FMemoSearchPanel.Visible := False;
      FMemoSearchPanel.Parent := PDFPanel;
      FMemoSearchPanel.BevelOuter := bvNone;
      FMemoSearchPanel.Caption := '';
      FMemoSearchPanel.Font.Assign(LMDShellList1.Font);
      FMemoSearchPanel.SetBounds(0, BottomPanel.Top + BottomPanel.Height,
        PDFPanel.ClientWidth, ScaleValue(24));
      FMemoSearchPanel.Align := alTop;
      M := Max(1, ScaleValue(1));
      BW := ScaleValue(24);

      // Rechts nach links anordnen; das Suchfeld nutzt den verbleibenden Platz.
      B := TSpeedButton.Create(FMemoSearchPanel);
      B.Parent := FMemoSearchPanel;
      B.Width := BW;
      B.Left := FMemoSearchPanel.ClientWidth - BW;
      B.Align := alRight;
      B.Caption := #$00D7;
      B.Hint := 'Suchbegriff löschen (Esc)';
      B.ShowHint := True;
      B.OnClick := MemoSearchClearClick;

      FMemoSearchNext := TSpeedButton.Create(FMemoSearchPanel);
      FMemoSearchNext.Parent := FMemoSearchPanel;
      FMemoSearchNext.Width := BW;
      FMemoSearchNext.Left := B.Left - BW;
      FMemoSearchNext.Align := alRight;
      FMemoSearchNext.Caption := #$2193;
      FMemoSearchNext.Hint := 'Nächster Treffer (Enter / F3)';
      FMemoSearchNext.ShowHint := True;
      FMemoSearchNext.Tag := 1;
      FMemoSearchNext.Enabled := False;
      FMemoSearchNext.OnClick := MemoSearchArrowClick;

      FMemoSearchPrev := TSpeedButton.Create(FMemoSearchPanel);
      FMemoSearchPrev.Parent := FMemoSearchPanel;
      FMemoSearchPrev.Width := BW;
      FMemoSearchPrev.Left := FMemoSearchNext.Left - BW;
      FMemoSearchPrev.Align := alRight;
      FMemoSearchPrev.Caption := #$2191;
      FMemoSearchPrev.Hint := 'Vorheriger Treffer (Umschalt+F3)';
      FMemoSearchPrev.ShowHint := True;
      FMemoSearchPrev.Tag := -1;
      FMemoSearchPrev.Enabled := False;
      FMemoSearchPrev.OnClick := MemoSearchArrowClick;

      FMemoSearchCount := TLabel.Create(FMemoSearchPanel);
      FMemoSearchCount.Parent := FMemoSearchPanel;
      FMemoSearchCount.AutoSize := False;
      FMemoSearchCount.Alignment := taCenter;
      FMemoSearchCount.Layout := tlCenter;
      FMemoSearchCount.Caption := '';
      FMemoSearchCount.Width := ScaleValue(104);
      FMemoSearchCount.Left := FMemoSearchPrev.Left - FMemoSearchCount.Width;
      FMemoSearchCount.Align := alRight;

      FMemoPageJump := TSpeedButton.Create(FMemoSearchPanel);
      FMemoPageJump.Visible := False;
      FMemoPageJump.Parent := FMemoSearchPanel;
      FMemoPageJump.Width := ScaleValue(64);
      FMemoPageJump.Left := FMemoSearchCount.Left - FMemoPageJump.Width;
      FMemoPageJump.Align := alRight;
      FMemoPageJump.Caption := '0 %';
      FMemoPageJump.Hint := 'Ungefähre Dateiposition – klicken für Gehe zu...' +
        #13#10 + 'Suche nur im angezeigten Text';
      FMemoPageJump.ShowHint := True;
      FMemoPageJump.OnClick := MemoPreviewPageClick;

      FMemoSearchEdit := TEdit.Create(FMemoSearchPanel);
      FMemoSearchEdit.Parent := FMemoSearchPanel;
      FMemoSearchEdit.TextHint := 'Im Ausgabebereich suchen';
      FMemoSearchEdit.AlignWithMargins := True;
      FMemoSearchEdit.Margins.SetBounds(M, M, M, M);
      FMemoSearchPanel.Height := Max(ScaleValue(24), FMemoSearchEdit.Height + 2*M);
      FMemoSearchEdit.Align := alClient;
      FMemoSearchEdit.OnChange := MemoSearchChanged;

      FMemoSearchHits := TList<Integer>.Create;
      FMemoSearchIndex := -1;
      FMemoSearchTimer := TTimer.Create(Self);
      FMemoSearchTimer.Enabled := False;
      FMemoSearchTimer.Interval := 150;
      FMemoSearchTimer.OnTimer := MemoSearchTimerTick;

      // WM_SETTEXT erreicht das native Mehrzeilen-Edit auch bei einem
      // programmatischen Austausch des Textes (nicht immer mit EN_CHANGE).
      FMemoOldWndProc := Memo1.WindowProc;
      Memo1.WindowProc := MemoSearchMemoWndProc;
      Memo1.OnChange := MemoSearchChanged;
    finally
      PDFPanel.EnableAlign;
    end;
  end;
  EnableMemoBufferedPainting;
  if not FMemoSearchPanel.Visible then
  begin
    FMemoSearchPanel.Top := BottomPanel.Top + BottomPanel.Height;
    FMemoSearchPanel.Visible := True;
  end;
end;

procedure TFreePDF64_Form.MemoSearchOpen;
begin
  if not Memo1.CanFocus or TransferUIActive then Exit;
  InitMemoSearch;
  if FMemoSearchEdit.CanFocus then
  begin
    if not FMemoSearchEdit.Focused then FMemoSearchEdit.SetFocus;
    FMemoSearchEdit.SelectAll;
  end;
end;

procedure TFreePDF64_Form.MemoSearchClear(ReturnFocus: Boolean);
begin
  FMemoPreviewKeepSearchView := False;
  if not Assigned(FMemoSearchPanel) then Exit;
  FMemoSearchTimer.Enabled := False;
  FMemoSearchDirty := False;
  FMemoSearchEdit.Clear;
  if ReturnFocus and Memo1.CanFocus then Memo1.SetFocus;
  FMemoSearchHits.Clear;
  FMemoSearchHits.Capacity := 0;
  FMemoSearchIndex := -1;
  FMemoSearchCount.Caption := '';
  FMemoSearchPrev.Enabled := False;
  FMemoSearchNext.Enabled := False;
end;

procedure TFreePDF64_Form.MemoSearchChanged(Sender: TObject);
begin
  if (csDestroying in ComponentState) or not Assigned(FMemoSearchPanel) or
     not FMemoSearchPanel.Visible then Exit;
  if Sender = FMemoSearchEdit then FMemoPreviewKeepSearchView := False;
  // Normaler Protokollbetrieb ohne Suchbegriff: keine Trefferliste anfassen.
  if (Sender = Memo1) and (FMemoSearchEdit.GetTextLen = 0) then Exit;
  FMemoSearchTimer.Enabled := False;
  FMemoSearchDirty := True;
  FMemoSearchIndex := -1;
  FMemoSearchHits.Clear;
  if FMemoSearchEdit.Text = '' then
  begin
    FMemoSearchPrev.Enabled := False;
    FMemoSearchNext.Enabled := False;
    FMemoSearchCount.Caption := '';
    FMemoSearchDirty := False;
    if (Sender = FMemoSearchEdit) and (Memo1.SelLength > 0) then
      Memo1.Perform(EM_SETSEL, Memo1.SelStart, Memo1.SelStart);
    Exit;
  end;
  FMemoSearchCount.Caption := #$2026;
  // Kurze Entprellung: auch bei laufender Protokollausgabe nicht pro Zeile suchen.
  FMemoSearchTimer.Enabled := True;
end;

// Auswahl und Scrollposition sind voneinander unabhängig: EM_SCROLLCARET
// ist bei einem nicht fokussierten Edit nicht zuverlässig. Die sichtbaren
// Zeilen direkt über die nativen Edit-Nachrichten bestimmen und verschieben.
procedure TFreePDF64_Form.MemoSelectAndScroll(AStart, AEnd: Integer);
var
  Wnd: HWND;
  DC: HDC;
  OldFont, EditFont: HGDIOBJ;
  Metrics: TTextMetric;
  R: TRect;
  TextLen, LineHeight, Rows, StartLine, EndLine, LastChar: Integer;
  OldStart, OldEnd: DWORD;

  procedure EnsureVisible;
  var
    FirstLine, TargetTop, Span: Integer;
  begin
    FirstLine := Integer(SendMessage(Wnd, EM_GETFIRSTVISIBLELINE, 0, 0));
    Span := EndLine - StartLine + 1;
    if Span <= Rows then
    begin
      // Vollständig sichtbare Treffer nicht nochmals scrollen.
      if (StartLine >= FirstLine) and (EndLine - FirstLine < Rows) then Exit;
      // Bei einem neuen, entfernten Treffer ungefähr die Mitte ansteuern.
      TargetTop := Max(0, StartLine - (Rows - Span) div 2);
    end
    else
    begin
      // Bei einem überlangen, umgebrochenen Treffer dessen Anfang zeigen.
      TargetTop := StartLine;
    end;
    if TargetTop <> FirstLine then
      SendMessage(Wnd, EM_LINESCROLL, 0, LPARAM(TargetTop - FirstLine));
  end;

begin
  // Auch nach einer DPI-bedingten Neuerzeugung des Panel-Handles aktivieren.
  EnableMemoBufferedPainting;
  Wnd := Memo1.Handle;
  TextLen := Memo1.GetTextLen;
  AStart := EnsureRange(AStart, 0, TextLen);
  AEnd := EnsureRange(AEnd, AStart, TextLen);
  LastChar := AStart;
  if AEnd > AStart then LastChar := AEnd - 1;

  StartLine := Integer(SendMessage(Wnd, EM_LINEFROMCHAR, WPARAM(AStart), 0));
  EndLine := Integer(SendMessage(Wnd, EM_LINEFROMCHAR, WPARAM(LastChar), 0));
  if StartLine < 0 then
    StartLine := Max(0, Integer(SendMessage(Wnd, EM_GETLINECOUNT, 0, 0)) - 1);
  EndLine := Max(StartLine, EndLine);

  // Formatbereich und tatsächliche Schriftmetriken berücksichtigen (auch DPI).
  R := Rect(0, 0, Memo1.ClientWidth, Memo1.ClientHeight);
  SendMessage(Wnd, EM_GETRECT, 0, LPARAM(@R));
  LineHeight := Max(1, Abs(Memo1.Font.Height) + ScaleValue(2));
  DC := GetDC(Wnd);
  if DC <> 0 then
  begin
    EditFont := HGDIOBJ(SendMessage(Wnd, WM_GETFONT, 0, 0));
    if EditFont = 0 then EditFont := Memo1.Font.Handle;
    OldFont := SelectObject(DC, EditFont);
    try
      if GetTextMetrics(DC, Metrics) then
        LineHeight := Max(1, Metrics.tmHeight + Metrics.tmExternalLeading);
    finally
      if OldFont <> 0 then SelectObject(DC, OldFont);
      ReleaseDC(Wnd, DC);
    end;
  end;
  Rows := Max(1, (R.Bottom - R.Top) div LineHeight);

  // Erst auswählen, danach höchstens einmal gezielt scrollen. So wird
  // nicht zunächst der alte Treffer am neuen Ort gezeichnet.
  OldStart := 0;
  OldEnd := 0;
  SendMessage(Wnd, EM_GETSEL, WPARAM(@OldStart), LPARAM(@OldEnd));
  if (OldStart <> DWORD(AStart)) or (OldEnd <> DWORD(AEnd)) then
    SendMessage(Wnd, EM_SETSEL, WPARAM(AStart), LPARAM(AEnd));
  // Falls das native Edit die Auswahl bereits sichtbar gemacht hat,
  // entfällt auch dieser Scrollvorgang.
  EnsureVisible;
  MemoPreviewUpdatePosition;
end;

procedure TFreePDF64_Form.MemoScrollPage(AKey: Word);
begin
  // Native vertikale Seitennavigation im gepufferten Ausgabebereich.
  EnableMemoBufferedPainting;
  if AKey = VK_PRIOR then Memo1.Perform(EM_SCROLL, SB_PAGEUP, 0)
  else if AKey = VK_NEXT then Memo1.Perform(EM_SCROLL, SB_PAGEDOWN, 0);
end;

procedure TFreePDF64_Form.MemoZoomWheel(Delta: Integer);
var
  Steps, NewSize, FirstLine, TopChar, TargetLine: Integer;
begin
  // Auch Mausräder mit kleineren Delta-Werten korrekt unterstützen.
  Inc(FMemoZoomWheelRemainder, Delta);
  Steps := FMemoZoomWheelRemainder div WHEEL_DELTA;
  FMemoZoomWheelRemainder := FMemoZoomWheelRemainder mod WHEEL_DELTA;
  if Steps = 0 then Exit;
  NewSize := EnsureRange(Memo1.Font.Size + Steps, 8, 32);
  if NewSize = Memo1.Font.Size then Exit;

  // Den Textanfang der obersten sichtbaren Zeile merken, nicht ihre
  // Zeilennummer: Durch den neuen Schriftgrad kann sich der Umbruch ändern.
  FirstLine := Integer(Memo1.Perform(EM_GETFIRSTVISIBLELINE, 0, 0));
  TopChar := Max(0, Integer(Memo1.Perform(EM_LINEINDEX, WPARAM(FirstLine), 0)));

  // Schriftgröße in Punkten; VCL berücksichtigt die aktuelle DPI.
  // Nur die Schrift ändern, ohne Text oder Suchtreffer neu aufzubauen.
  Memo1.Font.Size := NewSize;

  FirstLine := Integer(Memo1.Perform(EM_GETFIRSTVISIBLELINE, 0, 0));
  TargetLine := Integer(Memo1.Perform(EM_LINEFROMCHAR, WPARAM(TopChar), 0));
  if (TargetLine >= 0) and (TargetLine <> FirstLine) then
    Memo1.Perform(EM_LINESCROLL, 0, LPARAM(TargetLine - FirstLine))
  else
    MemoPreviewUpdatePosition;
end;

function TFreePDF64_Form.MemoPreviewScrollDirection(const Msg: TMessage): Integer;
var
  Delta, CaretLine, LineCount: Integer;
begin
  Result := 0;
  if not Assigned(FMemoPreviewStream) or not FBottomPreviewActive or
     FMemoPreviewLoading or FMemoPreviewScrollBusy or FMemoPreviewScrollFailed or
     TransferUIActive or (csDestroying in ComponentState) then Exit;
  case Msg.Msg of
    WM_MOUSEWHEEL:
      begin
        if (LoWord(Msg.WParam) and (MK_SHIFT or MK_CONTROL)) <> 0 then Exit;
        Delta := SmallInt(HiWord(Msg.WParam));
        if Delta < 0 then Result := 1 else if Delta > 0 then Result := -1;
      end;
    WM_VSCROLL, EM_SCROLL:
      case LoWord(Msg.WParam) of
        SB_LINEDOWN, SB_PAGEDOWN: Result := 1;
        SB_LINEUP, SB_PAGEUP: Result := -1;
      end;
    WM_KEYDOWN:
      begin
        if ((Msg.WParam <> VK_UP) and (Msg.WParam <> VK_DOWN)) or
           (GetKeyState(VK_CONTROL) < 0) or (GetKeyState(VK_SHIFT) < 0) or
           (GetKeyState(VK_MENU) < 0) or (Memo1.SelLength <> 0) then Exit;
        CaretLine := Integer(Memo1.Perform(EM_LINEFROMCHAR, WPARAM(Memo1.SelStart), 0));
        LineCount := Integer(Memo1.Perform(EM_GETLINECOUNT, 0, 0));
        if (Msg.WParam = VK_UP) and (CaretLine = 0) then Result := -1
        else if (Msg.WParam = VK_DOWN) and (CaretLine >= LineCount - 1) then Result := 1;
      end;
  end;
end;

function TFreePDF64_Form.MemoPreviewAtScrollEdge(Direction: Integer;
  CheckFileEnd: Boolean): Boolean;
var
  Wnd: HWND;
  DC: HDC;
  OldFont, EditFont: HGDIOBJ;
  Metrics: TTextMetric;
  R: TRect;
  FirstLine, LineCount, LineHeight, Rows: Integer;
  SI: TScrollInfo;
begin
  Result := False;
  Wnd := Memo1.Handle;
  FirstLine := Integer(SendMessage(Wnd, EM_GETFIRSTVISIBLELINE, 0, 0));
  if Direction < 0 then
  begin
    if FMemoPreviewPage = 0 then Exit;
    Result := FirstLine = 0;
  end
  else if Direction > 0 then
  begin
    // Der zweite Abschnitt ist nur Überlappung. Wenn er der letzte ist,
    // am Dateiende stehen bleiben statt noch einmal denselben Text zu laden.
    if not CheckFileEnd and (FMemoPreviewPage >= FMemoPreviewPages - 2) then Exit;
    // Bei einer nativen Scrollleiste mit brauchbarer Seitengröße
    // deren Endposition verwenden, ansonsten die sichtbaren Zeilen.
    ZeroMemory(@SI, SizeOf(SI));
    SI.cbSize := SizeOf(SI);
    SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
    if GetScrollInfo(Wnd, SB_VERT, SI) and (SI.nPage > 0) and
       (SI.nMax > SI.nMin) then
    begin
      Result := Int64(SI.nPos) >= Int64(SI.nMax) - Int64(SI.nPage) + 1;
      Exit;
    end;
    LineCount := Integer(SendMessage(Wnd, EM_GETLINECOUNT, 0, 0));
    // Scrollleiste und tatsächliche Schrift-/Zeilenhöhe berücksichtigen,
    // damit auch bei DPI-Wechsel und Zeilenumbruch kein Text übersprungen wird.
    R := Rect(0, 0, Memo1.ClientWidth, Memo1.ClientHeight);
    SendMessage(Wnd, EM_GETRECT, 0, LPARAM(@R));
    LineHeight := Max(1, Abs(Memo1.Font.Height) + ScaleValue(2));
    DC := GetDC(Wnd);
    if DC <> 0 then
    begin
      EditFont := HGDIOBJ(SendMessage(Wnd, WM_GETFONT, 0, 0));
      if EditFont = 0 then EditFont := Memo1.Font.Handle;
      OldFont := SelectObject(DC, EditFont);
      try
        if GetTextMetrics(DC, Metrics) then
          LineHeight := Max(1, Metrics.tmHeight + Metrics.tmExternalLeading);
      finally
        if OldFont <> 0 then SelectObject(DC, OldFont);
        ReleaseDC(Wnd, DC);
      end;
    end;
    Rows := Max(1, (R.Bottom - R.Top) div LineHeight);
    Result := FirstLine + Rows >= LineCount;
  end;
end;

procedure TFreePDF64_Form.MemoSearchMemoWndProc(var Msg: TMessage);
var
  Direction: Integer;
begin
  if not (csDestroying in ComponentState) and Assigned(FMemoPreviewStream) and
     not FMemoPreviewLoading and ((Msg.Msg = WM_SETTEXT) or (Msg.Msg = EM_REPLACESEL)) then MemoPreviewClear;

  Direction := MemoPreviewScrollDirection(Msg);
  if Direction <> 0 then
  begin
    FMemoPreviewScrollBusy := True;
    try
      if MemoPreviewAtScrollEdge(Direction) then
        try
          MemoPreviewShowPage(FMemoPreviewPage + Direction, Direction);
        except
          on E: Exception do
          begin
            FMemoPreviewScrollFailed := True;
            MessageDlg(E.Message, mtError, [mbOK], 0);
          end;
        end;
      // Dieselbe Maus-/Tastaturaktion noch normal im neuen Text ausführen.
      // Der Guard verhindert rekursive Wechsel durch native Scrollnachrichten.
      FMemoOldWndProc(Msg);
    finally
      FMemoPreviewScrollBusy := False;
    end;
  end
  else
    FMemoOldWndProc(Msg);

  if not FMemoPreviewScrollBusy then
    case Msg.Msg of
      WM_MOUSEWHEEL, WM_VSCROLL, EM_SCROLL, EM_LINESCROLL, EM_SCROLLCARET,
      WM_KEYDOWN, WM_LBUTTONUP, WM_SIZE:
        MemoPreviewUpdatePosition;
    end;
  if (Msg.Msg = WM_SETTEXT) or (Msg.Msg = EM_REPLACESEL) then
    MemoSearchChanged(Memo1);
end;

procedure TFreePDF64_Form.MemoSearchTimerTick(Sender: TObject);
begin
  if TransferUIActive then Exit;
  FMemoSearchTimer.Enabled := False;
  if FMemoSearchDirty then MemoSearchFind(0);
end;

procedure TFreePDF64_Form.MemoSearchFind(Direction: Integer);
var
  S, Q: string;
  P, L: Integer;
  KeepView: Boolean;
begin
  if not Assigned(FMemoSearchPanel) or not FMemoSearchPanel.Visible or
     TransferUIActive then Exit;
  FMemoSearchTimer.Enabled := False;
  KeepView := FMemoPreviewKeepSearchView and (Direction = 0);
  FMemoPreviewKeepSearchView := False;
  Q := FMemoSearchEdit.Text;
  if Q = '' then Exit;
  L := Length(Q);
  if FMemoSearchDirty then
  begin
    FMemoSearchHits.Clear;
    FMemoSearchIndex := -1;
    S := Memo1.Text;
    // Zeichenweise Großschreibung im UTF-16-Puffer: Die Offsets bleiben
    // identisch zu den nativen Edit-Positionen (auch bei Umlauten/CRLF).
    UniqueString(Q);
    CharUpperBuffW(PWideChar(Q), Length(Q));
    if S <> '' then
    begin
      UniqueString(S);
      CharUpperBuffW(PWideChar(S), Length(S));
      P := PosEx(Q, S, 1);
      while P > 0 do
      begin
        FMemoSearchHits.Add(P - 1);
        if P > Length(S) - L then Break;
        P := PosEx(Q, S, P + L);
      end;
    end;
    FMemoSearchDirty := False;
  end;

  FMemoSearchPrev.Enabled := FMemoSearchHits.Count > 1;
  FMemoSearchNext.Enabled := FMemoSearchHits.Count > 1;
  if FMemoSearchHits.Count = 0 then
  begin
    FMemoSearchCount.Caption := '0 / 0';
    if not KeepView and (Memo1.SelLength > 0) then
      Memo1.Perform(EM_SETSEL, Memo1.SelStart, Memo1.SelStart);
    Exit;
  end;

  // Nach automatischem Nachladen nur Trefferzahl aktualisieren.
  // Ein neuer Treffer wird erst beim expliziten Suchbefehl angesteuert.
  if KeepView then
  begin
    FMemoSearchPrev.Enabled := True;
    FMemoSearchNext.Enabled := True;
    FMemoSearchCount.Caption := Format('– / %d', [FMemoSearchHits.Count]);
    Exit;
  end;

  // Bei einer neuen Suche mit dem ersten (rückwärts: letzten) Treffer beginnen.
  if (FMemoSearchIndex < 0) or (Direction = 0) then
  begin
    if Direction < 0 then FMemoSearchIndex := FMemoSearchHits.Count - 1
    else FMemoSearchIndex := 0;
  end
  else
    FMemoSearchIndex := (FMemoSearchIndex + Direction + FMemoSearchHits.Count)
      mod FMemoSearchHits.Count;

  P := FMemoSearchHits[FMemoSearchIndex];
  MemoSelectAndScroll(P, P + L);
  FMemoSearchCount.Caption := Format('%d / %d',
    [FMemoSearchIndex + 1, FMemoSearchHits.Count]);
end;

procedure TFreePDF64_Form.MemoSearchArrowClick(Sender: TObject);
begin
  if not MemoSearchOwnsFocus and FMemoSearchEdit.CanFocus then
    FMemoSearchEdit.SetFocus;
  MemoSearchFind(TSpeedButton(Sender).Tag);
end;

procedure TFreePDF64_Form.MemoSearchClearClick(Sender: TObject);
begin
  MemoSearchClear(True);
end;

procedure TFreePDF64_Form.Memo1Click(Sender: TObject);
begin
  FavClose;
end;

procedure TFreePDF64_Form.Memo1ContextPopup(Sender: TObject; MousePos: TPoint;
  var Handled: Boolean);
begin
  Handled := True;
end;

procedure TFreePDF64_Form.Memo1MouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  // mbRight: Rechte Maustaste
  if Button = mbRight then
    if Assigned(FMemoPreviewStream) then
    begin
      MessageDlgCenter('Bei großen Dateien wird nur der aktuelle Abschnitt angezeigt. ' +
        'Die vollständige Datei bitte im Dateifenster über F4 öffnen.', mtInformation, [mbOK]);
      Exit;
    end
    else if Trim(Memo1.Text) <> '' then
    begin
      Memo1.Lines.SaveToFile(ExtractFilePath(Application.ExeName) +
        'Metadata.txt');

      if Einstellungen_Form.Edit2.Text = '' then
        Einstellungen_Form.Edit2.Text := 'notepad.exe';

      ShellExecute(Application.Handle, 'open',
        PChar(Einstellungen_Form.Edit2.Text),
        PChar(' "' + ExtractFilePath(Application.ExeName) + 'Metadata.txt' +
        '"'), NIL, SW_SHOWNORMAL);
      StatusBar1.Panels[0].Text := 'Datei "Metadata.txt" liegt nun unter: ' +
        ExtractFilePath(Application.ExeName);
    end;
end;

// Der native Separator bleibt immer an seinem Platz. Der Memo-Button
// ist ein Geschwisterfenster der Toolbar, kein eingebettetes Toolbar-Control.
procedure TFreePDF64_Form.LayoutMemoButton;
var
  X, Y, W, H: Integer;
begin
  if not Assigned(MemoBtnHost) or not Assigned(MemoBtnSlot) then Exit;
  X := ToolBar1.Left + MemoBtnSlot.Left;
  Y := ToolBar1.Top + MemoBtnSlot.Top;
  W := MemoBtnSlot.Width;
  H := MemoBtnSlot.Height;
  if (W <= 0) or (H <= 0) then Exit;
  if (MemoBtnHost.Left <> X) or (MemoBtnHost.Top <> Y) or
     (MemoBtnHost.Width <> W) or (MemoBtnHost.Height <> H) then
    MemoBtnHost.SetBounds(X, Y, W, H);
end;

procedure TFreePDF64_Form.SetMemoButtonVisible(AVisible: Boolean);
begin
  if AVisible then
  begin
    LayoutMemoButton;
    if not MemoBtnHost.Visible then
    begin
      MemoBtnHost.BringToFront;
      MemoBtnHost.Visible := True;
    end;
  end
  else if MemoBtnHost.Visible then
    MemoBtnHost.Visible := False;
end;

procedure TFreePDF64_Form.MemoBtnClick(Sender: TObject);
var
  PreviewSource, InfoSource: TLMDShellList;
  InfoName: string;
  I, ZipSide: Integer;
  Item: TListItem;
  MemoHadFocus, RestoreSearch: Boolean;
begin
  RestoreSearch := SearchPreviewWindowValid;
  MemoHadFocus := Memo1.Focused or MemoSearchOwnsFocus;
  MemoPreviewClear;
  MemoSearchClear(False);
  ZipSide := FZipTextPreviewSide;
  FZipTextPreviewSide := 0;
  PreviewSource := FTextPreviewSource;
  FTextPreviewSource := nil;
  InfoSource := FInfoPreviewSource;
  InfoName := FInfoPreviewName;
  FInfoPreviewSource := nil;
  FInfoPreviewName := '';
  // Dieser Handler wird durch die Bericht-Schaltfläche manuell ausgelöst.
  PDFReportActive := False;

  // Vorschau schließen und den ursprünglichen Ausgabebereich wiederherstellen.
  if FBottomPreviewActive or
     (not FBottomCollapsed and (PDFPanel.Height > PDFPanelH)) then
  begin
    DisableAlign;
    try
      PaneloverPrgB.Visible := False;
      Memo1.Clear;
      if FBottomPreviewActive then
      begin
        FBottomPreviewActive := False;
        if FBottomCollapsed then
        begin
          Splitter3.Visible := False;
          PDFPanel.Visible := False;
        end;
        PDFPanel.Height := FBottomPreviewHeight;
        Splitter3.Visible := not FBottomCollapsed;
      end
      else
        PDFPanel.Height := PDFPanelH;
      SetMemoButtonVisible(False);
      PDF_Erstellung.Visible := True;
      FormatBtn.Visible := True;
      PanelBottom.Visible := True;
    finally
      EnableAlign;
    end;

    // Tastaturfokus nach der Textvorschau an die ursprüngliche Liste zurückgeben.
    if Assigned(PreviewSource) and PreviewSource.CanFocus then
      PreviewSource.SetFocus;

    // ZIP-Ansicht wiederherstellen, ohne das Archiv neu zu laden.
    if (ZipSide in [1, 2]) and Assigned(FZipViews[ZipSide]) then
    begin
      if ZipSide = 1 then LMDShellList1.Visible := False
      else LMDShellList2.Visible := False;
      FZipViews[ZipSide].Visible := True;
      FZipViews[ZipSide].BringToFront;
      FActiveListSide := ZipSide;
      ZipPathChanged(FZipViews[ZipSide]);
      if FZipViews[ZipSide].ListView.CanFocus then
        FZipViews[ZipSide].ListView.SetFocus;
    end;

    // F9 und PDF-Schriftarten: Auswahl und Fokus nach dem Schließen wiederherstellen.
    if Assigned(InfoSource) and InfoSource.CanFocus then
    begin
      InfoSource.SetFocus;
      for I := 0 to InfoSource.Items.Count - 1 do
      begin
        Item := InfoSource.Items[I];
        if SameText(Item.Caption, InfoName) then
        begin
          if InfoSource.Selected <> Item then
          begin
            InfoSource.Selected := nil;
            InfoSource.Selected := Item;
          end;
          Item.Selected := True;
          Item.Focused := True;
          Item.MakeVisible(False);
          Break;
        end;
      end;
    end;

    // Protokolle und Prüfberichte haben keine eigene gespeicherte Quellliste.
    if not RestoreSearch and MemoHadFocus and not Assigned(PreviewSource) and
       not Assigned(InfoSource) and (ZipSide = 0) and (FActiveListSide in [1, 2]) then
    begin
      if Assigned(FZipViews[FActiveListSide]) then
      begin
        if FZipViews[FActiveListSide].ListView.CanFocus then
          FZipViews[FActiveListSide].ListView.SetFocus;
      end
      else if FActiveListSide = 1 then
      begin
        if LMDShellList1.CanFocus then LMDShellList1.SetFocus;
      end
      else if LMDShellList2.CanFocus then
        LMDShellList2.SetFocus;
    end;
  end;

  UpdatePrinterStatus;

  // Erst wenn die Vorschau vollständig geschlossen und das Hauptfenster
  // wieder eingerichtet ist, das fertige Suchfenster in den Vordergrund holen.
  if RestoreSearch then RestoreSearchPreviewWindow;
end;

procedure TFreePDF64_Form.Memo1KeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  TextPos: Integer;
begin
  if MemoPreviewKey(Key, Shift * [ssCtrl, ssShift, ssAlt]) then
  begin
    Key := 0;
    Exit;
  end;
  // Seitenweise blättern, ohne die Textauswahl unnötig zu verschieben.
  if (Shift = []) and (Key in [VK_PRIOR, VK_NEXT]) then
  begin
    MemoScrollPage(Key);
    Key := 0;
    Exit;
  end;

  // Pos1 und Ende ohne Zusatztaste springen im gesamten Text.
  if (Shift = []) and (Key in [VK_HOME, VK_END]) then
  begin
    if Key = VK_HOME then
      TextPos := 0
    else
      TextPos := Memo1.GetTextLen;
    MemoSelectAndScroll(TextPos, TextPos);
    Key := 0;
    Exit;
  end;

  if Key = VK_ESCAPE then
  begin
    Key := 0;
    MemoBtn.Click;
  end;
end;

procedure TFreePDF64_Form.MergeClick(Sender: TObject);
var
  A1, p, s, AP1, AP1_1, AP1_2, AP1_3, AP1_4, AP1_5, VonSpin, BisSpin, Files,
    files2, NZiel, PZiel, QPDFZiel, QPDF_Zeile, DokuSicherheit, DS1, DS2, DS3,
    DS4, DS5, AX: String;
  I, j, R, dpi, DP, DP1, Level, PDFALevel, BaseOffset: Integer;
  Res: Boolean;
  StartUp: TStartupInfo;
  Process: TProcessInformation;
  InpHandle, OutpHandle: THandle;
  fExitCode: Cardinal;
  F: TextFile;
  NewItem: TListItem;
begin
  Memo1.Clear;
  s := '.pdf';
  j := 0;

  keybd_event(VK_HOME, 0, 0, 0);

  if FreePDF64_Notify.Ziel_FestCB.Checked then
    Ziel := FreePDF64_Notify.ZielEdit.Text;
  p := IncludeTrailingBackslash(Ziel);

  if UniInputQuery(
     'PS/PDF zusammenfügen',
     'Zielverzeichnis ? siehe Hinweis beim Mauszeiger!' + #13#13 + 'Dateiname:',
     s,
     'Zielverzeichnis: ' + p + #13 +
     'Es ist gleich dem aktuellen Zielverzeichnis der Überwachung (siehe dort)',
     False,   // MultiLine
     False    // Password
   ) then
  begin
    if FileExists(IncludeTrailingBackslash(Ziel) + s) then
    begin
      ShowMessage('Achtung: "' + s + '" ist in "' + Ziel +
        '" schon vorhanden! Bitte anderen Dateinamen nehmen!');
      Merge.Click;
      Exit
    end
    else
      MERGEDATEI := s;
  end
  else
    Exit;

  if not Assigned(Auswahl_Form) then
    Application.CreateForm(TAuswahl_Form, Auswahl_Form);
  if Popup_Aufruf then
    Auswahl_Form.Position := poScreenCenter
  else
    Auswahl_Form.Position := poMainFormCenter;
  Popup_Aufruf := False;

  // Form soll mittig angezeigt werden.
  Auswahl_Form.ShowModal;
  // Wenn Abbrechen geklickt wurde...
  if ABBRUCH = True then
    Exit;

  QPDF := Einstellungen_Form.Edit4.Text;

  if Auswahl_Form.FileList.Items.Count > 0 then
  begin
    // Wo liegt das Ghostscript-Programm?
    Ghostscript := Einstellungen_Form.Edit1.Text;
    // Wechsel das Verzeichnis.
    ChDir(Ziel);
    // PDF-Level
    Level := Einstellungen_Form.PDFLevel.ItemIndex;
    case Level of
      0:
        AP1_1 := ' -dCompatibilityLevel=1.4'; // Acrobat 5
      1:
        AP1_1 := ' -dCompatibilityLevel=1.5'; // Acrobat 6
      2:
        AP1_1 := ' -dCompatibilityLevel=1.6'; // Acrobat 7
      3:
        AP1_1 := ' -dCompatibilityLevel=1.7'; // Acrobat 8
    end;
    // Schriftarten/Füllmuster-dpi?
    dpi := Einstellungen_Form.SchriftParams.ItemIndex;
    case dpi of
      0:
        AP1_2 := ' -r72';
      1:
        AP1_2 := ' -r96';
      2:
        AP1_2 := ' -r150';
      3:
        AP1_2 := ' -r300';
      4:
        AP1_2 := ' -r600';
      5:
        AP1_2 := ' -r720';
    end;
    // Welcher Distiller-Parameter?
    DP := Einstellungen_Form.DistParam.ItemIndex;
    case DP of
      0:
        AP1_3 := ' -DPDFSETTINGS=/default';
      1:
        AP1_3 := ' -DPDFSETTINGS=/screen';
      2:
        AP1_3 := ' -DPDFSETTINGS=/ebook';
      3:
        AP1_3 := ' -DPDFSETTINGS=/printer';
      4:
        AP1_3 := ' -DPDFSETTINGS=/prepress';
    end;

    // PDF/A-Level
    if Einstellungen_Form.PDFA_CB.Checked = True then
    begin
      PDFALevel := Einstellungen_Form.PDFA.ItemIndex;
      case PDFALevel of
        0:
          AP1_4 := '-dNOSAFER -dPDFA -sColorConversionStrategy=RGB ';
        1:
          AP1_4 := '-dNOSAFER -dPDFA=2 -sColorConversionStrategy=RGB ';
        2:
          AP1_4 := '-dNOSAFER -dPDFA=3 -sColorConversionStrategy=RGB ';
      end;
    end
    else
      Einstellungen_Form.PDFA_CB.Checked := False;

    // PDF/X-3-Level
    if Einstellungen_Form.PDFX.Checked = True then
      AP1_4 := '-dPDFX=3 -sColorConversionStrategy=CMYK '
    else
      Einstellungen_Form.PDFX.Checked := False;

    // PDF/X-4a-Level
    if Einstellungen_Form.PDFX4.Checked = True then
      AP1_4 := '-dPDFX=4 -sColorConversionStrategy=CMYK '
    else
      Einstellungen_Form.PDFX4.Checked := False;

    // Schnelle Webanzeige
    if Einstellungen_Form.FastCB.Checked then
      AP1_5 := ' -dFastWebView'
    else
      AP1_5 := '';
    DP1 := Einstellungen_Form.AutoRP.ItemIndex;
    case DP1 of
      0:
        AP4 := '-dAutoRotatePages=/None ';
      1:
        AP4 := '-dAutoRotatePages=/All ';
      2:
        AP4 := '-dAutoRotatePages=/PageByPage ';
    end; // of case

    // Seitenentnahme von- bis
    VonSpin := IntToStr(Seiten_Form.VonSE.Value);
    BisSpin := IntToStr(Seiten_Form.BisSE.Value);
    if (Seiten_Form.VonSE.Value > 0) or (Seiten_Form.BisSE.Value > 0) then
      AP6 := '-dFirstPage=' + VonSpin + ' -dLastPage=' + BisSpin + ' '
    else
      AP6 := '';
    AP1 := '-dNOPAUSE -dDOPDFMARKS -dPreserveMarkedContent=true ' + AP6 + AP4 +
      '-sDEVICE=pdfwrite' + AP1_5;

    // Die erzeugte PDF-Datei in 128 RC4/AES oder 265 AES umwandeln...
    // qpdf --encrypt --user-password=<password> --owner-password=<password> --bits=128 oder --bits=256 -- somefile.pdf somefile_encrypted.pdf
    if (Encrypt_Form.EncryptCombo.ItemIndex = 0) or
      (Encrypt_Form.EncryptCombo.ItemIndex = 1) or
      (Encrypt_Form.EncryptCombo.ItemIndex = 2) then
    begin
      if Encrypt_Form.DruckenCB.Checked then
        DS1 := ' --print=none';
      if Encrypt_Form.HQCB.Checked then
        DS2 := ' --print=low';
      if Encrypt_Form.FormularCB.Checked then
        DS3 := ' --annotate=n --form=n';
      if Encrypt_Form.KopEntCB.Checked then
        DS4 := ' --extract=n';
      if Encrypt_Form.DokuAenderCB.Checked then
        DS5 := ' --modify-other=n';
      DokuSicherheit := DS1 + DS2 + DS3 + DS4 + DS5;
      if Encrypt_Form.DruckenCB.Checked and Encrypt_Form.FormularCB.Checked and
        Encrypt_Form.KopEntCB.Checked and Encrypt_Form.DokuAenderCB.Checked then
        // Alles verboten
        DokuSicherheit := DokuSicherheit + ' --assemble=n';
    end;
    // -------------------------------------------------------------------------
    // Hinweise
    // ========
    // AP1_1: ist der PDF-Level
    // AP1_2: sind die dpi
    // AP1_3: sind die 'distiller parameters'
    // AP1_4: Specify the -dPDFA option: PDF/A-1, -dPDFA=2 for PDF/A-2 or -dPDFA=3 for PDF/A-3
    // or -dPDFX=3 for PDF/X-3 or -dPDFX=4 for PDF/X-4a
    // -------------------------------------------------------------------------
    // Ghostscript-Parameter zum Zusammenfügen der Dateien.

    // In 'files' sind die ausgewählten Dateien aus dem Zusammenfügen-Fenster
    Files := '';
    if Auswahl_Form.FileList.Items.Count > 0 then
    begin
      for I := 0 to Auswahl_Form.FileList.Items.Count - 1 do
      begin
        files2 := Auswahl_Form.FileList.Items[I].Caption;
        Files := Files + ' "' + files2 + '"';
      end;
    end;

    if Einstellungen_Form.PDFA_CB.Checked then
      AX := ' "' + PDFA_1 + '" ';
    if Einstellungen_Form.PDFX.Checked or Einstellungen_Form.PDFX4.Checked then
      AX := ' "' + PDFX_1 + '" ';
    if (Einstellungen_Form.PDFA_CB.Checked = False) and
      (Einstellungen_Form.PDFX.Checked = False) and
      (Einstellungen_Form.PDFX4.Checked = False) then
      AX := ' ';

    // Wenn Erstellung Formatfolder angehakt...
    if Formatverz.Checked then
      // Verzeichnis erstellen der gewünschten Endung (hier PDF)
      if System.SysUtils.ForceDirectories(IncludeTrailingBackslash(Ziel) + 'PDF')
      then
        Ziel := IncludeTrailingBackslash(Ziel) + 'PDF';
    if Formatverz_Date.Checked then
      // Verzeichnis erstellen der gewünschten Endung (hier PDF + Datum)
      if System.SysUtils.ForceDirectories(IncludeTrailingBackslash(Ziel) + 'PDF'
        + ' ' + DateToStr(Now)) then
        Ziel := IncludeTrailingBackslash(Ziel) + 'PDF' + ' ' + DateToStr(Now);
    if Formatverz_OnlyDate.Checked then
      // Verzeichnis erstellen der gewünschten Endung (Datum)
      if System.SysUtils.ForceDirectories(IncludeTrailingBackslash(Ziel) +
        DateToStr(Now)) then
        Ziel := IncludeTrailingBackslash(Ziel) + DateToStr(Now);

    A1 := AP1_4 + AP1 + A1 + AP1_3 + AP1_2 + AP1_1 +
      (' -sOutputFile="' + IncludeTrailingBackslash(Ziel) + MERGEDATEI + '"' +
      AX + '-dBATCH' + Files) + ' "' + (ExtractFilePath(Application.ExeName) +
      'pdfmarks"');

    AppendMemoText((Ghostscript + ' ' + A1));
    if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
      ((Encrypt_Form.BerechtigungCB.Checked = True) or
      (Encrypt_Form.KennwortCB.Checked = True)) then // 128 RC4
      AppendMemoText(#13 +
        (QPDF + ' --allow-weak-crypto --encrypt --user-password="' + Versch5 +
        '" --owner-password="' + Versch3 + '" --bits=128' + DokuSicherheit +
        ' -- "' + IncludeTrailingBackslash(Ziel) + MERGEDATEI +
        '" --replace-input="' + IncludeTrailingBackslash(Ziel) +
        MERGEDATEI + '"'));
    if (Encrypt_Form.EncryptCombo.ItemIndex = 1) and
      ((Encrypt_Form.BerechtigungCB.Checked = True) or
      (Encrypt_Form.KennwortCB.Checked = True)) then // 128 AES
      AppendMemoText(#13 +
        (QPDF + ' --encrypt --user-password="' + Versch5 +
        '" --owner-password="' + Versch3 + '" --bits=128 --use-aes=y' +
        DokuSicherheit + ' -- "' + IncludeTrailingBackslash(Ziel) + MERGEDATEI +
        '" --replace-input="' + IncludeTrailingBackslash(Ziel) +
        MERGEDATEI + '"'));
    if (Encrypt_Form.EncryptCombo.ItemIndex = 2) and
      ((Encrypt_Form.BerechtigungCB.Checked = True) or
      (Encrypt_Form.KennwortCB.Checked = True)) then // 256 AES
      AppendMemoText(#13 +
        (QPDF + ' --encrypt --user-password="' + Versch5 +
        '" --owner-password="' + Versch3 + '" --bits=256' + DokuSicherheit +
        ' --allow-insecure -- "' + IncludeTrailingBackslash(Ziel) + MERGEDATEI +
        '" --replace-input="' + IncludeTrailingBackslash(Ziel) +
        MERGEDATEI + '"'));

    // Records initalisieren
    FillChar(StartUp, SizeOf(StartUp), #0);
    FillChar(Process, SizeOf(Process), #0);

    StartUp.cb := SizeOf(StartUp);
    StartUp.dwFlags := STARTF_USESHOWWINDOW or STARTF_USESTDHANDLES;
    // Konsolenfenster verbergen
    StartUp.wShowWindow := SW_HIDE;

    // Anonymous Pipe erzeugen
    if CreatePipe(InpHandle, OutpHandle, NIL, 0) then
    begin
      // I/O-Handles setzen
      StartUp.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
      StartUp.hStdOutput := OutpHandle;
      StartUp.hStdError := GetStdHandle(STD_ERROR_HANDLE);;
      Application.ProcessMessages;

      // Aufruf von Ghostscript und Mergen der PDF-Dateien.
      if (Einstellungen_Form.AuswahlRG.ItemIndex <> 0) then
        (Einstellungen_Form.AuswahlRG.ItemIndex := 0);
      // Umstellung auf (128-Bit) PS/PDF
      begin
        Res := CreateProcess(NIL, PChar(Ghostscript + ' ' + A1), NIL, NIL, True,
          CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
          NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
        if Res then
        // Warte auf Beendigung der PDF-Erstellung!
        begin
          repeat
            R := WaitForSingleObject(Process.hProcess, 200); // INFINITE);
            ProgressBar1.Position := ProgressBar1.Position + 5;
            GetExitCodeProcess(Process.hProcess, fExitCode);
          until R <> WAIT_TIMEOUT;
        end;
        // The CloseHandle function closes an open object handle.
        CloseHandle(Process.hProcess);
        CloseHandle(Process.hThread);
      end;

      if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
        ((Encrypt_Form.BerechtigungCB.Checked = True) or
        (Encrypt_Form.KennwortCB.Checked = True)) then
      begin // falls gewünscht, nun die 128-RC4 Verschlüsselung
        PZiel := ExtractFilePath(IncludeTrailingBackslash(Ziel) + MERGEDATEI);
        NZiel := ExtractFileName(IncludeTrailingBackslash(Ziel) + MERGEDATEI);
        QPDFZiel := (PZiel + 'QPDF_' + NZiel);
        QPDF_Zeile := (QPDF + ' --allow-weak-crypto --encrypt --user-password="'
          + Encrypt_Form.KennwortE.Text + '" --owner-password="' +
          Encrypt_Form.BerechtigungE.Text + '" --bits=128' + DokuSicherheit +
          ' -- "' + IncludeTrailingBackslash(Ziel) + MERGEDATEI +
          '" --replace-input="' + QPDFZiel + '"');
        Res := CreateProcess(NIL, PChar(QPDF_Zeile), NIL, NIL, True,
          CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
          NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
        if Res then
        // Warte auf Beendigung der PDF-Erstellung!
        begin
          repeat
            R := WaitForSingleObject(Process.hProcess, 200); // INFINITE);
            ProgressBar1.Position := ProgressBar1.Position + 5;
            GetExitCodeProcess(Process.hProcess, fExitCode);
          until R <> WAIT_TIMEOUT;
        end;
        // The CloseHandle function closes an open object handle.
        CloseHandle(Process.hProcess);
        CloseHandle(Process.hThread);
      end
      else if (Encrypt_Form.EncryptCombo.ItemIndex = 1) and
        ((Encrypt_Form.BerechtigungCB.Checked = True) or
        (Encrypt_Form.KennwortCB.Checked = True)) then
      begin // falls gewünscht, nun die 128-AES Verschlüsselung
        PZiel := ExtractFilePath(IncludeTrailingBackslash(Ziel) + MERGEDATEI);
        NZiel := ExtractFileName(IncludeTrailingBackslash(Ziel) + MERGEDATEI);
        QPDFZiel := (PZiel + 'QPDF_' + NZiel);
        QPDF_Zeile := (QPDF + ' --encrypt --user-password="' +
          Encrypt_Form.KennwortE.Text + '" --owner-password="' +
          Encrypt_Form.BerechtigungE.Text + '" --bits=128 --use-aes=y' +
          DokuSicherheit + ' -- "' + IncludeTrailingBackslash(Ziel) + MERGEDATEI
          + '" --replace-input="' + QPDFZiel + '"');
        Res := CreateProcess(NIL, PChar(QPDF_Zeile), NIL, NIL, True,
          CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
          NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
        if Res then
        // Warte auf Beendigung der PDF-Erstellung!
        begin
          repeat
            R := WaitForSingleObject(Process.hProcess, 200); // INFINITE);
            ProgressBar1.Position := ProgressBar1.Position + 5;
            GetExitCodeProcess(Process.hProcess, fExitCode);
          until R <> WAIT_TIMEOUT;
        end;
        // The CloseHandle function closes an open object handle.
        CloseHandle(Process.hProcess);
        CloseHandle(Process.hThread);
      end
      else if (Encrypt_Form.EncryptCombo.ItemIndex = 2) and
        ((Encrypt_Form.BerechtigungCB.Checked = True) or
        (Encrypt_Form.KennwortCB.Checked = True)) then
      begin // falls gewünscht, nun die 256-AES Verschlüsselung
        PZiel := ExtractFilePath(IncludeTrailingBackslash(Ziel) + MERGEDATEI);
        NZiel := ExtractFileName(IncludeTrailingBackslash(Ziel) + MERGEDATEI);
        QPDFZiel := (PZiel + 'QPDF_' + NZiel);
        QPDF_Zeile := (QPDF + ' --encrypt --user-password="' +
          Encrypt_Form.KennwortE.Text + '" --owner-password="' +
          Encrypt_Form.BerechtigungE.Text + '" --bits=256' + DokuSicherheit +
          ' --allow-insecure -- "' + IncludeTrailingBackslash(Ziel) + MERGEDATEI
          + '" --replace-input="' + QPDFZiel + '"');

        Res := CreateProcess(NIL, PChar(QPDF_Zeile), NIL, NIL, True,
          CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
          NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
        if Res then
        begin
          repeat
            R := WaitForSingleObject(Process.hProcess, 200); // INFINITE);
            ProgressBar1.Position := ProgressBar1.Position + 5;
            GetExitCodeProcess(Process.hProcess, fExitCode);
          until R <> WAIT_TIMEOUT;
        end;
        // The CloseHandle function closes an open object handle.
        CloseHandle(Process.hProcess);
        CloseHandle(Process.hThread);
      end;
    end;

    // PDFmarks wieder löschen auf Standardeinträge
    if DokuInfo_Form.MetadatenCB.Checked = False then
      DokuInfo_Form.Clear.Click;

    if Logdatei.Checked then
    begin
      // Logdatei (FreePDF64Log.txt) öffnen/beschreiben etc.
      AssignFile(F, PChar(ExtractFilePath(Application.ExeName) +
        'FreePDF64Log.txt'));
      try
        Append(F);
      except
        Rewrite(F)
      end;

      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' =======> ZUSAMMENFÜGEN'));
      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' -              Befehle: ' + Ghostscript + ' ' + A1));
      if QPDF_Zeile <> '' then
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' -              Befehle: ' + QPDF_Zeile));
      for I := 0 to Auswahl_Form.FileList.Items.Count - 1 do
        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
          ' -            Dateiname: ' + PChar(Auswahl_Form.FileList.Items[I]
          .Caption)));
      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' -            Zieldatei: ' + IncludeTrailingBackslash(Ziel) +
        MERGEDATEI));
      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
        ' -           Dateigröße: ' + FormatByteString
        (MyFileSize(IncludeTrailingBackslash(Ziel) + MERGEDATEI))));

      Closefile(F);
    end;
    // Ende von FreePDF64Log.txt
  end;

  if Formatverz.Checked or Formatverz_Date.Checked then
    s := IncludeTrailingBackslash(Ziel) + s;

  // Grundversatz bei 100 % DPI
  BaseOffset := 20;

  // Zusammenfügen-PDF-Datei mit dem PDF-Viewer anzeigen
  // Wenn Aufruf von FreePDF64-Zusammenfügen via Kontextmenü dann...
  if ((Einstellungen_Form.AuswahlRG.ItemIndex = 0) and // PDF
    (Einstellungen_Form.AnzeigenCB.Checked)) then
  begin
    OpenCreatedPDFInViewer(IncludeTrailingBackslash(Ziel) + ExtractFileName(s));

    Application.ProcessMessages;
  end;

  ProgressBar1.Position := 100;

  if Einstellungen_Form.SystemklangCB.Checked then
    PlaySoundFile(ExtractFilePath(Application.ExeName) +
      'sounds\confirmation.wav');

  ProgressBar1.Position := 0;
  Einstellungen_Form.Close;
end;

procedure TFreePDF64_Form.ShowNetworkSharesClick(Sender: TObject);
begin
  ShowNetworkShares.Checked := Not ShowNetworkShares.Checked;
  if ShowNetworkShares.Checked then
  begin
    LMDShellTree1.Filtered := FActualNames or not SystemFilesEnabled;
    LMDShellTree2.Filtered := FActualNames or not SystemFilesEnabled;
    LMDShellList1.Filtered := FActualNames or not SystemFilesEnabled;
    LMDShellList2.Filtered := FActualNames or not SystemFilesEnabled;
    LMDShellFolder1.Filtered := False;
    LMDShellFolder2.Filtered := False;
  end else
  begin
    LMDShellTree1.Filtered := True;
    LMDShellTree2.Filtered := True;
    LMDShellList1.Filtered := True;
    LMDShellList2.Filtered := True;
    LMDShellFolder1.Filtered := True;
    LMDShellFolder2.Filtered := True;
  end;
  if Assigned(LMDShellTree1.Selected) then
    LMDShellTree1.RefreshBranches(LMDShellTree1.Selected.Parent);
  if Assigned(LMDShellTree2.Selected) then
    LMDShellTree2.RefreshBranches(LMDShellTree2.Selected.Parent);
end;

procedure TFreePDF64_Form.Netzwerk1Click(Sender: TObject);
begin
  LMDShellAppletLoader1.Applet := cplNetwork;
  LMDShellAppletLoader1.Execute;
end;

procedure TFreePDF64_Form.NeuerOrdner1Click(Sender: TObject);
begin
  Btn_NewFolder.Click;
end;

procedure TFreePDF64_Form.NullstellungClick(Sender: TObject);
var
  Msg: String;
begin
  Msg := 'Soll der Erstellzähler wirklich auf Null gesetzt werden?';
  if MessageDlgCenter(Msg, mtInformation, [mbYes, mbNo]) = mrYes then
  begin
    Counter := 0;
    SaveCounter;
  end;

  UpdatePrinterStatus;
end;



procedure TFreePDF64_Form.MonitorBtnClick(Sender: TObject);
begin
  FavClose;

  if Assigned(wcPrevious) then
  begin
    if (wcPrevious = LMDShellList1) and LMDShellList1.CanFocus then
      LMDShellList1.SetFocus
    else if (wcPrevious = LMDShellList2) and LMDShellList2.CanFocus then
      LMDShellList2.SetFocus;
  end;

  // Form soll mittig angezeigt werden.
  FreePDF64_Notify.Position := poMainFormCenter;
  FreePDF64_Notify.ShowModal;

  UpdatePrinterStatus;
end;

procedure TFreePDF64_Form.MonitorBtnMouseDown(Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FavClose;
  if Button = mbRight then
  begin
    if FreePDF64_Notify.LMDShellNotify.Active then
      FreePDF64_Notify.btnStop.Click
    else
      FreePDF64_Notify.btnStart.Click
  end;
  FreePDF64_Notify.OkBitBtn.Click;

  if FreePDF64_Notify.LMDShellNotify.Active = True then
  begin
    MonitorBtn.Caption := '  AN';
    MonitorBtn.ImageIndex := 54;
  end
  else
  begin
    MonitorBtn.Caption := '  AUS';
    MonitorBtn.ImageIndex := 55;
  end;
end;

procedure TFreePDF64_Form.MonitorBtnMouseEnter(Sender: TObject);
begin
  FreePDF64_Form.MonitorBtn.Hint :=
    'Schnelles Überwachung-AN/-AUS durch rechte Maustaste';

  if FreePDF64_Notify.LMDShellNotify.Active then
  begin
    MonitorBtn.ImageIndex := 54;
    MonitorBtn.Caption := '  AN';
  end
  else
  begin
    MonitorBtn.ImageIndex := 55;
    MonitorBtn.Caption := '  AUS';
  end;
end;

procedure TFreePDF64_Form.MonitoringBtnClick(Sender: TObject);
begin
  // Form soll mittig angezeigt werden.
  FreePDF64_Notify.Position := poMainFormCenter;
  FreePDF64_Notify.ShowModal;

  UpdatePrinterStatus;
end;

// Drücken der rechten Maustaste auf das Überwachungssymbol schaltet diese AN/AUS...
procedure TFreePDF64_Form.EnsureListSubclass(AList: TLMDShellList);
var
  Side: Integer;
  OldHandle: HWND;
begin
  if (AList = nil) or not AList.HandleAllocated then
    Exit;

  if AList = LMDShellList1 then
  begin
    Side := 1;
    OldHandle := FListSubclassHandle1;
  end
  else if AList = LMDShellList2 then
  begin
    Side := 2;
    OldHandle := FListSubclassHandle2;
  end
  else
    Exit;

  // LMD kann das native ListView-Fenster bei internen Aktualisierungen
  // neu erzeugen. In diesem Fall muss die native Nachrichtenkontrolle
  // am neuen HWND erneut installiert werden.
  if OldHandle = AList.Handle then
    Exit;

  if (OldHandle <> 0) and IsWindow(OldHandle) then
    if Side = 1 then
      FPRemoveWindowSubclass(OldHandle, FreePDF64ListSubclass, $F64001)
    else
      FPRemoveWindowSubclass(OldHandle, FreePDF64ListSubclass, $F64002);

  if Side = 1 then
    FListSubclassHandle1 := AList.Handle
  else
    FListSubclassHandle2 := AList.Handle;

  if Side = 1 then
    FPSetWindowSubclass(AList.Handle, FreePDF64ListSubclass,
      $F64001, NativeUInt(Self))
  else
    FPSetWindowSubclass(AList.Handle, FreePDF64ListSubclass,
      $F64002, NativeUInt(Self));

  // Explorer-Hover auch nach Neuerstellung des Listenfensters deaktivieren.
  FPSetListWindowTheme(AList.Handle, PWideChar(#0), PWideChar(#0));
  SetWindowLong(AList.Handle, GWL_STYLE,
    GetWindowLong(AList.Handle, GWL_STYLE) and not LVS_SHOWSELALWAYS);

  // Sollbreiten beim ersten Kontakt mit dem aktuellen nativen Fenster
  // erfassen. Die Anpassung erfolgt erst nach Abschluss eines
  // laufenden Verzeichniswechsels.
  if FormLoaded and not (FFolderChangeActive1 or FFolderChangeActive2) then
    FitShellListColumns(AList);
end;

// Nur der Hauptthread aendert den Cache. Ergebnisse werden gebuendelt
// uebernommen; keine geposteten Objektzeiger und kein WaitFor beim Beenden.
procedure TFreePDF64_Form.DirectorySizeTick(Sender: TObject);
var Side: Integer; L: TLMDShellList; F: TLMDShellFolder;
    ExpectedPath, K, OldText: string; Updates: TArray<TDirectorySizeUpdate>;
    U: TDirectorySizeUpdate; Done, Changed, WidthChanged: Boolean;
    DC: HDC; OldFont: HGDIOBJ; Extent: TSize;
begin
  if not Assigned(FDirectorySizeTimer) or (csDestroying in ComponentState) then Exit;
  if TransferUIActive or SearchShellGuardActive or FFolderTabBusy or FFolderChangeActive1 or
     FFolderChangeActive2 or (FRefreshDepth <> 0) then Exit;
  for Side := 1 to 2 do
  begin
    if not Assigned(FDirectorySizeJobs[Side]) then Continue;
    if FolderPaintLocked(Side) then Continue;
    if Side = 1 then
    begin L := LMDShellList1; F := LMDShellFolder1; ExpectedPath := FDirectorySizePath1; end
    else
    begin L := LMDShellList2; F := LMDShellFolder2; ExpectedPath := FDirectorySizePath2; end;
    if Assigned(FZipViews[Side]) or not Assigned(F.ActiveFolder) or
       not SameText(F.ActiveFolder.PathName, ExpectedPath) then
    begin
      CancelDirectorySizes(Side);
      Continue;
    end;
    Updates := FDirectorySizeJobs[Side].ReadUpdates(Done);
    Changed := False;
    WidthChanged := False;
    DC := 0;
    OldFont := 0;
    try
      for U in Updates do
      begin
        K := DirectorySizeKey(L, U.Caption);
        if K = '' then Continue;
        if U.Display = '' then
          FDirectorySizeValues[Side].Remove(ExtractFileName(ExcludeTrailingPathDelimiter(U.Path)))
        else
          FDirectorySizeValues[Side].AddOrSetValue(
            ExtractFileName(ExcludeTrailingPathDelimiter(U.Path)), U);
        OldText := '';
        FDirectorySizes.TryGetValue(K, OldText);
        if OldText = U.Display then Continue;
        if (OldText <> '') and (OldText <> '…') then
          FDirectorySizeWidthMayShrink[Side] := True;
        if U.Display = '' then FDirectorySizes.Remove(K)
        else FDirectorySizes.AddOrSetValue(K, U.Display);
        Changed := True;
        // Nur eine neue, breitere Zahl loest eine Spaltenberechnung aus.
        if (U.Display = '') or (U.Display = '…') or WidthChanged then Continue;
        if DC = 0 then
        begin
          DC := GetDC(L.Handle);
          if DC <> 0 then OldFont := SelectObject(DC, L.Font.Handle);
        end;
        if (DC = 0) or (OldFont = 0) then WidthChanged := True
        else if GetTextExtentPoint32(DC, PChar(U.Display), Length(U.Display), Extent) then
          WidthChanged := Extent.cx + MulDiv(14, L.CurrentPPI, 96) > FSizeColumnWidth[Side]
        else WidthChanged := True;
      end;
    finally
      if DC <> 0 then
      begin
        if OldFont <> 0 then SelectObject(DC, OldFont);
        ReleaseDC(L.Handle, DC);
      end;
    end;
    if Done then
    begin
      FDirectorySizeJobs[Side] := nil;
      WidthChanged := WidthChanged or FDirectorySizeWidthMayShrink[Side];
      FDirectorySizeWidthMayShrink[Side] := False;
    end;
    if WidthChanged then
    begin
      FSizeColumnDirty[Side] := True;
      PostMessage(Handle, WM_APP + 173, Side, 0);
    end;
    if Changed then L.Invalidate;
    if (Length(Updates) > 0) or Done then UpdateDirectorySizeStatus(Side);
  end;
  FDirectorySizeTimer.Enabled := Assigned(FDirectorySizeJobs[1]) or
    Assigned(FDirectorySizeJobs[2]);
end;

procedure TFreePDF64_Form.SetFolderStatusBase(Side: Integer;
  const Path: string; FileCount, DirCount: Integer; TotalSize: Int64;
  const DirectoryNames: TArray<string>);
begin
  FStatusBasePath[Side] := Path;
  FStatusBaseFileCount[Side] := FileCount;
  FStatusBaseDirCount[Side] := DirCount;
  if TotalSize >= 0 then FStatusBaseBytes[Side] := UInt64(TotalSize)
  else FStatusBaseBytes[Side] := 0;
  FStatusBaseDirectoryNames[Side] := DirectoryNames;
  FStatusBaseHidden[Side] := VersteckteDateienanzeigen1.Checked;
  FStatusBaseSystem[Side] := SystemFilesEnabled;
  FStatusBaseValid[Side] := True;
  UpdateDirectorySizeStatus(Side);
end;

procedure TFreePDF64_Form.UpdateDirectorySizeStatus(Side: Integer);
var F: TLMDShellFolder; Status: TStatusBar; Name, NewText, Prefix: string;
    U: TDirectorySizeUpdate; Bytes: UInt64; CompleteCount: Integer;
    Attempted, Partial: Boolean;
begin
  if not FStatusBaseValid[Side] or Assigned(FZipViews[Side]) then Exit;
  if Side = 1 then
  begin F := LMDShellFolder1; Status := StatusBar_Left; end
  else
  begin F := LMDShellFolder2; Status := StatusBar_Right; end;
  if not Assigned(F.ActiveFolder) or
     not SameText(F.ActiveFolder.PathName, FStatusBasePath[Side]) or
     (FStatusBaseHidden[Side] <> VersteckteDateienanzeigen1.Checked) or
     (FStatusBaseSystem[Side] <> SystemFilesEnabled) then Exit;
  Bytes := FStatusBaseBytes[Side];
  CompleteCount := 0;
  Attempted := False;
  Partial := False;
  // Nur aktuelle sichtbare Verzeichnisse, keinerlei zusaetzliche Dateisystemabfrage.
  if Assigned(FDirectorySizeValues[Side]) and (FDirectorySizeValues[Side].Count > 0) then
    for Name in FStatusBaseDirectoryNames[Side] do
      if FDirectorySizeValues[Side].TryGetValue(Name, U) then
      begin
        Attempted := True;
        if not U.HasSize then Continue;
        if not U.Partial then Inc(CompleteCount);
        if U.Bytes > High(UInt64) - Bytes then
        begin Bytes := High(UInt64); Partial := True; end
        else Bytes := Bytes + U.Bytes;
      end;
  NewText := 'Datei(en)/Verzeichnis(se): ' + IntToStr(FStatusBaseFileCount[Side]) + '/' +
    IntToStr(FStatusBaseDirCount[Side]) + ' - ';
  if Attempted then
  begin
    Prefix := '';
    if Partial or (CompleteCount < FStatusBaseDirCount[Side]) then Prefix := '≥ ';
    NewText := NewText + 'Gesamt: ' + Prefix + FormatByteString(Bytes);
  end
  else
    NewText := NewText + IntToStr(FStatusBaseFileCount[Side]) + ' Datei(en) in ' +
      FormatByteString(Bytes);
  if Status.SimpleText <> NewText then Status.SimpleText := NewText;
end;

procedure TFreePDF64_Form.RequestFolderStatus(Side: Integer);
begin
  if csDestroying in ComponentState then Exit;
  Inc(FStatusRevision[Side]);
  FStatusJobPending[Side] := True;
  if not Assigned(FStatusJobTimer) then
  begin
    FStatusJobTimer := TTimer.Create(Self);
    FStatusJobTimer.Enabled := False;
    FStatusJobTimer.Interval := 50;
    FStatusJobTimer.OnTimer := FolderStatusTick;
  end;
  FStatusJobTimer.Enabled := True;
  StartFolderStatus(Side);
end;

procedure TFreePDF64_Form.StartFolderStatus(Side: Integer);
var F: TLMDShellFolder; L: TLMDShellList; Path: string;
begin
  if Assigned(FStatusJobs[Side]) or not FStatusJobPending[Side] or
     TransferUIActive or SearchShellGuardActive or (FRefreshDepth <> 0) or
     FFolderTabBusy or FFolderChangeActive1 or FFolderChangeActive2 or
     FFolderRedrawLocked[Side] or Assigned(FParentNavigationList) then Exit;
  FStatusJobPending[Side] := False;
  if Side = 1 then
  begin F := LMDShellFolder1; L := LMDShellList1; end
  else
  begin F := LMDShellFolder2; L := LMDShellList2; end;
  if not Assigned(F.ActiveFolder) then Exit;
  Path := F.ActiveFolder.PathName;
  // ZIP und virtuelle Shell-Ordner behalten ihren bisherigen Statuspfad.
  if Assigned(FZipViews[Side]) or ZipFolder(L) or
     (Path = '') or StartsWithColons(Path) then
  begin
    if Side = 1 then SB_Left else SB_Right;
    Exit;
  end;
  if not SameText(FStatusJobPath[Side], Path) then
  begin
    if Side = 1 then StatusBar_Left.SimpleText := 'Verzeichnisstatus wird ermittelt ...'
    else StatusBar_Right.SimpleText := 'Verzeichnisstatus wird ermittelt ...';
  end;
  FStatusJobPath[Side] := Path;
  FStatusJobHidden[Side] := VersteckteDateienanzeigen1.Checked;
  FStatusJobSystem[Side] := SystemFilesEnabled;
  FStatusJobRevision[Side] := FStatusRevision[Side];
  try
    FStatusJobs[Side] := NewFolderStatusJob(Path, FStatusJobHidden[Side], FStatusJobSystem[Side]);
  except
    if Side = 1 then SB_Left else SB_Right;
  end;
end;

procedure TFreePDF64_Form.FolderStatusTick(Sender: TObject);
var Side, FileCount, DirCount: Integer; TotalSize: Int64;
    Success: Boolean; F: TLMDShellFolder; Status: TStatusBar; NewText: string;
    SizeValues: TSizeColumnValues; DirectoryNames: TArray<string>;
begin
  if csDestroying in ComponentState then Exit;
  if TransferUIActive or SearchShellGuardActive or (FRefreshDepth <> 0) or
     FFolderTabBusy or FFolderChangeActive1 or FFolderChangeActive2 or
     Assigned(FParentNavigationList) then Exit;
  for Side := 1 to 2 do
  begin
    if FFolderRedrawLocked[Side] then Continue;
    if Assigned(FStatusJobs[Side]) and
       FStatusJobs[Side].TryRead(FileCount, DirCount, TotalSize, Success, SizeValues, DirectoryNames) then
    begin
      FStatusJobs[Side] := nil;
      if Side = 1 then
      begin F := LMDShellFolder1; Status := StatusBar_Left; end
      else
      begin F := LMDShellFolder2; Status := StatusBar_Right; end;
      // Nie das Ergebnis eines bereits verlassenen Verzeichnisses anzeigen.
      if (FStatusJobRevision[Side] = FStatusRevision[Side]) and
         ((FStatusUpdateSides and Side) = 0) and not Assigned(FZipViews[Side]) and
         Assigned(F.ActiveFolder) and SameText(F.ActiveFolder.PathName, FStatusJobPath[Side]) and
         (FStatusJobHidden[Side] = VersteckteDateienanzeigen1.Checked) and
         (FStatusJobSystem[Side] = SystemFilesEnabled) then
      begin
        if Success then
        begin
          SetFolderStatusBase(Side, FStatusJobPath[Side], FileCount, DirCount, TotalSize, DirectoryNames);
          SetSizeColumnValues(Side, FStatusJobPath[Side], SizeValues);
        end
        else
        begin
          FStatusBaseValid[Side] := False;
          NewText := 'Verzeichnisstatus nicht verfügbar';
          if Status.SimpleText <> NewText then Status.SimpleText := NewText;
        end;
      end;
    end;
    StartFolderStatus(Side);
  end;
  FStatusJobTimer.Enabled := Assigned(FStatusJobs[1]) or Assigned(FStatusJobs[2]) or
    FStatusJobPending[1] or FStatusJobPending[2];
end;

procedure TFreePDF64_Form.WMUpdateFolderStatus(var Msg: TMessage);
var
  Sides: Integer;
  Pending: TMsg;
begin
  while PeekMessage(Pending, Handle, WM_APP + 175, WM_APP + 175, PM_REMOVE) do ;
  FStatusUpdateSides := FStatusUpdateSides or Integer(Msg.WParam and 3);
  FStatusUpdatePending := False;
  if TransferUIActive or SearchShellGuardActive or (FRefreshDepth <> 0) then Exit;
  Sides := FStatusUpdateSides;
  // Erst nach Freigabe der jeweiligen Liste den Verzeichnisstatus lesen.
  if FFolderChangeActive1 or FFolderRedrawLocked[1] or
     (FParentNavigationList = LMDShellList1) then Sides := Sides and not 1;
  if FFolderChangeActive2 or FFolderRedrawLocked[2] or
     (FParentNavigationList = LMDShellList2) then Sides := Sides and not 2;
  FStatusUpdateSides := FStatusUpdateSides and not Sides;
  if (Sides and 1) <> 0 then
  begin
    RequestFolderStatus(1);
  end;
  if (Sides and 2) <> 0 then
  begin
    RequestFolderStatus(2);
  end;
end;

procedure TFreePDF64_Form.TrackReturnFolder(Side: Integer;
  AFolder: TLMDShellFolder);
var
  NewPath, OldPath: string;
begin
  if not Assigned(AFolder.ActiveFolder) then Exit;
  NewPath := ExcludeTrailingPathDelimiter(AFolder.ActiveFolder.PathName);
  OldPath := FSelectionFolder[Side];
  if Suche_ItemAnzeigen then
  begin
    FCenterSearchResult[Side] := False;
    FReturnChild[Side] := '';
    FReturnDisplay[Side] := '';
  end
  else if not SameText(NewPath, OldPath) then
  begin
    FDriveMulti[Side] := False;
    FCenterSearchResult[Side] := False;
    FReturnChild[Side] := '';
    FReturnDisplay[Side] := '';
    if (OldPath <> '') and (NewPath <> '') and
       SameText(ExcludeTrailingPathDelimiter(ExtractFileDir(OldPath)), NewPath) then
    begin
      FReturnChild[Side] := ExtractFileName(OldPath);
      FReturnDisplay[Side] := FSelectionDisplay[Side];
    end;
  end;
  FSelectionFolder[Side] := NewPath;
  FSelectionDisplay[Side] := AFolder.ActiveFolder.DisplayName;
end;

procedure TFreePDF64_Form.RestoreReturnFolder(Side: Integer);
var

  AList: TLMDShellList;
  AFolder: TLMDShellFolder;
  I: Integer;
  Item: TListItem;
  State: TLVItem;
begin

  if FReturnChild[Side] = '' then
  begin
    FCenterSearchResult[Side] := False;
    Exit;
  end;

  if Side = 1 then
  begin AList := LMDShellList1; AFolder := LMDShellFolder1; end
  else
  begin AList := LMDShellList2; AFolder := LMDShellFolder2; end;
  // Bereits korrekt wiederhergestellte Auswahl nicht erneut suchen oder setzen.
  Item := AList.ItemFocused;
  if Assigned(Item) and (AList.SelCount = 1) then
    if Item.Selected and (Item.Caption <> '..') and
       (SameText(Item.Caption, FReturnChild[Side]) or
        SameText(Item.Caption, FReturnDisplay[Side])) then
    begin
      FReturnChild[Side] := '';
      FReturnDisplay[Side] := '';
      if FCenterSearchResult[Side] then
        CenterSearchListItem(AList, Item.Index)
      else
        Item.MakeVisible(False);
      FCenterSearchResult[Side] := False;

      Exit;
    end;
  I := FindNavigationRow(AList, FReturnChild[Side], FReturnDisplay[Side],
    Assigned(AFolder.ActiveFolder) and
    LocalNavigationPath(AFolder.ActiveFolder.PathName) and not ZipFolder(AList));
  if I >= 0 then
  begin
    Item := AList.Items[I];
    if Item.Caption <> '..' then
    begin
      FReturnChild[Side] := '';
      FReturnDisplay[Side] := '';
      if not FCenterSearchResult[Side] and (FolderColumnQuietDelay(Side) = 30) and
         AList.HandleAllocated then
      begin
        // Dieselbe native Zustandssetzung wie beim Registerkartenwechsel.
        // Keine mehrfachen LMD-Auswahlzuweisungen im virtuellen Dateifenster.
        State := Default(TLVItem);
        State.stateMask := LVIS_SELECTED or LVIS_FOCUSED;
        SendMessage(AList.Handle, LVM_SETITEMSTATE, High(WPARAM), LPARAM(@State));
        State.state := LVIS_SELECTED or LVIS_FOCUSED;
        SendMessage(AList.Handle, LVM_SETITEMSTATE, WPARAM(I), LPARAM(@State));
      end
      else
      begin
        AList.ClearSelection;
        AList.ItemIndex := I;
        AList.Selected := Item;
        Item.Selected := True;
        Item.Focused := True;
      end;
      if FCenterSearchResult[Side] then
        CenterSearchListItem(AList, Item.Index)
      else
        Item.MakeVisible(False);
    end;
  end;
  FReturnChild[Side] := '';
  FReturnDisplay[Side] := '';
  FCenterSearchResult[Side] := False;

end;

procedure TFreePDF64_Form.ColumnQuietTimerTick(Sender: TObject);
var
  I, ReadySides: Integer;
  NowTick: UInt64;
begin
  ReadySides := 0;
  if FFolderChangeActive1 or FFolderChangeActive2 then Exit;
  NowTick := GetTickCount64;
  for I := 1 to 2 do
    if (FColumnQuietUntil[I] <> 0) and (NowTick >= FColumnQuietUntil[I]) then
    begin
      FColumnQuietUntil[I] := 0;
      ReadySides := ReadySides or I;
    end;
  if ReadySides <> 0 then
    Perform(WM_APP + 173, ReadySides, 0);
  FColumnQuietTimer.Enabled := (FColumnQuietUntil[1] <> 0) or
    (FColumnQuietUntil[2] <> 0);
end;

procedure TFreePDF64_Form.WMFitShellListColumns(var Msg: TMessage);
var

  Pending: TMsg;
  I, TargetWidth, Sides, FastPaintSides: Integer;
  AList: TLMDShellList;
  HeaderHandle: HWND;
  OneDriveRepaint: array[1..2] of Boolean;
  function LayoutSides(AValue: WPARAM): Integer;
  begin
    Result := Integer(AValue and 3);
    if Result = 0 then Result := 3;
  end;
begin
  // 0 = globales Layout, 1/2 = nur die betroffene Seite. Anforderungen
  // auch dann merken, wenn eine Navigation die Verarbeitung unterbricht.
  FColumnLayoutPendingSides := FColumnLayoutPendingSides or LayoutSides(Msg.WParam);
  if FFolderChangeActive1 or FFolderChangeActive2 then Exit;
  while PeekMessage(Pending, Handle, WM_APP + 173, WM_APP + 173, PM_REMOVE) do
    FColumnLayoutPendingSides := FColumnLayoutPendingSides or LayoutSides(Pending.wParam);
  // Im minimierten Fenster keine normalen Layoutläufe. Bereits gesperrte
  // Dateilisten müssen ihren Abschluss-/Freigabepfad weiterhin durchlaufen.
  if IsIconic(Handle) and not FFolderRedrawLocked[1] and
     not FFolderRedrawLocked[2] and not Assigned(FParentNavigationList) then Exit;
  Sides := FColumnLayoutPendingSides;
  FColumnLayoutPendingSides := 0;
  FastPaintSides := 0;
  for I := 1 to 2 do
  begin
    OneDriveRepaint[I] := FOneDriveWidth[I] > 0;
    if FFolderRedrawLocked[I] or FParentOrderPending[I] or (FReturnChild[I] <> '') then
      Sides := Sides or I;
  end;
  AList := FParentNavigationList;
  if Assigned(AList) then
    if AList = LMDShellList1 then Sides := Sides or 1 else Sides := Sides or 2;
  try
  if not FormLoaded then
    Exit;
  // Die gepostete Nachricht laeuft nach dem synchronen LMD-Aufbau.
  // Lokale Navigation nicht auf eine nochmals gestartete 30-ms-Ruhezeit
  // warten lassen. Die finale Sortierung bleibt vor der Freigabe erhalten.
  if FParentNavigationList = nil then
    for I := 1 to 2 do
      if ((Sides and I) <> 0) and FFastNavigationPaint[I] then
      begin
        FFastNavigationPaint[I] := False;
        if (FolderColumnQuietDelay(I) = 30) and not OneDriveColumnTransition(I) then
        begin
          FColumnQuietUntil[I] := 0;
          FastPaintSides := FastPaintSides or I;
        end;
      end;
  // Nach Abschluss des VCL-Alignments (auch Maximieren) zentrieren.
  if ResizeEqual.Checked then
  begin
    if Panel_Right.Visible then
      TargetWidth := (PanelL.Width + Panel_Right.Width + PanelR.Width) div 2
    else
      TargetWidth := (PanelL.Width + PanelR.Width) div 2;
    if PanelR.Width <> TargetWidth then
    begin
      PanelR.Width := TargetWidth;
      Sides := 3; // Ausrichtung veraendert beide Fenster.
    end;
  end;
  if Assigned(AList) and AList.HandleAllocated then
    for I := 1 to 4 do
    begin
      if AList.Column[I].Width <> FParentColumnWidths[I] then
        AList.Column[I].Width := FParentColumnWidths[I];
      if SendMessage(AList.Handle, LVM_GETCOLUMNWIDTH, I, 0) <> FParentColumnWidths[I] then
        SendMessage(AList.Handle, LVM_SETCOLUMNWIDTH, I, FParentColumnWidths[I]);
    end;
  if ((Sides and 1) <> 0) and (FColumnQuietUntil[1] <> 0) then
    FColumnLayoutPendingSides := FColumnLayoutPendingSides or 1;
  if ((Sides and 1) <> 0) and (FColumnQuietUntil[1] = 0) then
  begin
    if FFolderRedrawLocked[1] then RestoreStableInfoColumns(LMDShellList1);
    FitShellListColumns(LMDShellList1);
    if FFolderRedrawLocked[1] or (FParentNavigationList = LMDShellList1) then
    begin
      FParentOrderPending[1] := False;
      RegroupNormalAfterNavigation(LMDShellList1, LMDShellFolder1,
        (FastPaintSides and 1) <> 0);
    end
    else if FParentOrderPending[1] then
      CheckNormalParentOrder(1);
    if FParentNavigationList = nil then RestoreReturnFolder(1);
  end;
  if ((Sides and 2) <> 0) and (FColumnQuietUntil[2] <> 0) then
    FColumnLayoutPendingSides := FColumnLayoutPendingSides or 2;
  if ((Sides and 2) <> 0) and (FColumnQuietUntil[2] = 0) then
  begin
    if FFolderRedrawLocked[2] then RestoreStableInfoColumns(LMDShellList2);
    FitShellListColumns(LMDShellList2);
    if FFolderRedrawLocked[2] or (FParentNavigationList = LMDShellList2) then
    begin
      FParentOrderPending[2] := False;
      RegroupNormalAfterNavigation(LMDShellList2, LMDShellFolder2,
        (FastPaintSides and 2) <> 0);
    end
    else if FParentOrderPending[2] then
      CheckNormalParentOrder(2);
    if FParentNavigationList = nil then RestoreReturnFolder(2);
  end;
  finally
    for I := 1 to 2 do
      if ((Sides and I) <> 0) and FFolderRedrawLocked[I] and (FColumnQuietUntil[I] = 0) then
      begin
        FFolderRedrawLocked[I] := False;
        // Auch wenn LMD den letzten Aufbau ohne schnellen Pfadwechsel
        // abgeschlossen hat, die lokale fertige Liste nicht auf WM_PAINT
        // hinter weiteren geposteten Nachrichten warten lassen.
        if (FolderColumnQuietDelay(I) = 30) and not OneDriveColumnTransition(I) then
          FastPaintSides := FastPaintSides or I;
        ClearVerifiedNavOrder(I);
        ClearNavigationAttributes(I);
        if I = 1 then AList := LMDShellList1 else AList := LMDShellList2;
        if AList.HandleAllocated then
        begin
          HeaderHandle := SendMessage(AList.Handle, LVM_GETHEADER, 0, 0);
          if HeaderHandle <> 0 then
            SendMessage(HeaderHandle, WM_SETREDRAW, 1, 0);
          SendMessage(AList.Handle, WM_SETREDRAW, 1, 0);
          if OneDriveRepaint[I] or (FOneDriveWidth[I] > 0) then
            RedrawWindow(AList.Handle, nil, 0,
              RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or RDW_ALLCHILDREN)
          else
            RedrawWindow(AList.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN);
        end;
      end;
    AList := FParentNavigationList;
    if Assigned(AList) then
    begin
      FParentNavigationList := nil;
      if AList.HandleAllocated then
      begin
        HeaderHandle := SendMessage(AList.Handle, LVM_GETHEADER, 0, 0);
        if HeaderHandle <> 0 then
          SendMessage(HeaderHandle, WM_SETREDRAW, 1, 0);
        SendMessage(AList.Handle, WM_SETREDRAW, 1, 0);
        if AList = LMDShellList1 then I := 1 else I := 2;
        if OneDriveRepaint[I] or (FOneDriveWidth[I] > 0) then
          RedrawWindow(AList.Handle, nil, 0,
            RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or RDW_ALLCHILDREN)
        else
          RedrawWindow(AList.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN);
      end;
    end;
    // Die fertige Auswahl vor Registerkarten, Laufwerken und Statusanzeige
    // sichtbar machen. Kein ProcessMessages und kein globales Repaint.
    for I := 1 to 2 do
      if ((FastPaintSides and I) <> 0) and not FFolderRedrawLocked[I] and
         (FParentNavigationList = nil) and not FFolderTabBusy and
         not FPaneTabFocusSwitch and not Assigned(FZipViews[I]) then
      begin
        if I = 1 then AList := LMDShellList1 else AList := LMDShellList2;
        if AList.HandleAllocated and AList.Visible and AList.Focused then
          UpdateWindow(AList.Handle);
      end;
    // Ein Cache-Schnappschuss ist ausschließlich für diesen Abschluss
    // bestimmt, nicht für spätere Aktualisierungen desselben Ordners.
    for I := 1 to 2 do
      if ((Sides and I) <> 0) and not FFolderRedrawLocked[I] and
         (FColumnQuietUntil[I] = 0) then ClearVerifiedNavOrder(I);
    if not FStatusUpdatePending and
       ((((FStatusUpdateSides and 1) <> 0) and not FFolderRedrawLocked[1]) or
        (((FStatusUpdateSides and 2) <> 0) and not FFolderRedrawLocked[2])) then
      FStatusUpdatePending := PostMessage(Handle, WM_APP + 175, 0, 0);
    PostNavigationVisuals;
  end;
end;

procedure TFreePDF64_Form.RestoreStableInfoColumns(AList: TLMDShellList);
var

  Side, I: Integer;
begin

  if (AList = nil) or not AList.HandleAllocated then
    Exit;

  if AList = LMDShellList1 then
    Side := 1
  else if AList = LMDShellList2 then
    Side := 2
  else
    Exit;

  EnsureListSubclass(AList);
  FFitColumns := True;
  try
    for I := 1 to 4 do
      if FStableWidths[Side, I] > 0 then
      begin
        if AList.Column[I].Width <> FStableWidths[Side, I] then
          AList.Column[I].Width := FStableWidths[Side, I];
        if SendMessage(AList.Handle, LVM_GETCOLUMNWIDTH, I, 0) <>
          FStableWidths[Side, I] then
          SendMessage(AList.Handle, LVM_SETCOLUMNWIDTH, I,
            FStableWidths[Side, I]);
      end;
  finally
    FFitColumns := False;
  end;
end;

procedure TFreePDF64_Form.ClearOneDriveRows(ASide: Integer);
begin
  FOneDrivePaintValid[ASide] := False;
  if FOneDrivePath[ASide] = '' then Exit;
  Inc(FOneDriveRevision[ASide]);
  FOneDriveRows[ASide] := nil;
  FOneDriveLastProbe[ASide] := 0;
end;

function TFreePDF64_Form.FolderPaintLocked(ASide: Integer): Boolean;
begin
  Result := FFolderRedrawLocked[ASide] or (FColumnQuietUntil[ASide] <> 0) or
    (Assigned(FParentNavigationList) and
     (((ASide = 1) and (FParentNavigationList = LMDShellList1)) or
      ((ASide = 2) and (FParentNavigationList = LMDShellList2))));
end;

function TFreePDF64_Form.OneDriveColumnTransition(ASide: Integer): Boolean;
var
  Folder: TLMDShellFolder;
begin
  Result := False;
  if not Assigned(FOneDriveRoots) or (FOneDriveRoots.Count = 0) or
     Assigned(FZipViews[ASide]) then Exit;
  if ASide = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;
  if not Assigned(Folder.ActiveFolder) then Exit;
  // Nur den bekannten Verzeichnispfad vergleichen, keine Datei- oder
  // Cloud-Attribute ermitteln. Die endgueltige Breite bestimmt weiterhin Fit.
  Result := (FOneDriveWidth[ASide] > 0) <>
    InOneDriveRoot(Folder.ActiveFolder.PathName, FOneDriveRoots);
end;

function TFreePDF64_Form.FolderColumnQuietDelay(ASide: Integer): Cardinal;
var
  Folder: TLMDShellFolder;
  Path: string;
begin
  Result := 50;
  if Assigned(FZipViews[ASide]) or (FOneDriveWidth[ASide] > 0) then Exit;
  if ASide = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;
  if not Assigned(Folder.ActiveFolder) then Exit;
  Path := Folder.ActiveFolder.PathName;
  // Nur normale Pfade auf lokalen, festen Laufwerken beschleunigen.
  // Keine Verzeichnis- oder Datei-Abfrage; nur den Laufwerkstyp pruefen.
  if LocalNavigationPath(Path) and (Pos('.zip', LowerCase(Path)) = 0) and
     (Pos('.tgz', LowerCase(Path)) = 0) and (Pos('.tar', LowerCase(Path)) = 0) and
     (Pos('.gz', LowerCase(Path)) = 0) and
     not InOneDriveRoot(Path, FOneDriveRoots) and
     (GetDriveType(PChar(Copy(Path, 1, 3))) = DRIVE_FIXED) then Result := 30;
end;

procedure TFreePDF64_Form.UpdateOneDrivePane(AList: TLMDShellList; ASide: Integer;
  Header: HWND);
var
  Folder: TLMDShellFolder;
  Path: string;
  Col: TLVColumn;
  Buf: array[0..31] of Char;
begin
  Path := '';
  FOneDriveWidth[ASide] := 0;
  // Die sechste LMD-CustomColumn muss wirklich vorhanden sein; nie eine
  // fremde oder von LMD nicht unterstuetzte Spalte als Status umdeuten.
  if (SendMessage(Header, HDM_GETITEMCOUNT, 0, 0) = 6) and
     Assigned(FOneDriveRoots) and (FOneDriveRoots.Count > 0) and
     not Assigned(FZipViews[ASide]) then
  begin
    Col := Default(TLVColumn);
    Col.mask := LVCF_TEXT;
    Col.pszText := @Buf[0];
    Col.cchTextMax := Length(Buf);
    Buf[0] := #0;
    if (SendMessage(AList.Handle, LVM_GETCOLUMNW, 5, LPARAM(@Col)) <> 0) and
       SameText(string(PChar(@Buf[0])), 'Status') then
    begin
      if ASide = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;
      if Assigned(Folder.ActiveFolder) then
      begin
        Path := ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName);
        if not InOneDriveRoot(Path, FOneDriveRoots) or ZipFolder(AList) then Path := '';
      end;
    end;
  end;
  if not SameText(Path, FOneDrivePath[ASide]) then
  begin
    Inc(FOneDriveRevision[ASide]);
    FOneDriveRows[ASide] := nil;
    FOneDrivePaintValid[ASide] := False;
    FOneDriveLastProbe[ASide] := 0;
    FOneDrivePath[ASide] := Path;
  end;
  if Path <> '' then
  begin
    FOneDriveWidth[ASide] := MulDiv(58, AList.CurrentPPI, 96);
    if not Assigned(FOneDriveTimer) then
    begin
      FOneDriveTimer := TTimer.Create(Self);
      FOneDriveTimer.Enabled := False;
      FOneDriveTimer.Interval := 250;
      FOneDriveTimer.OnTimer := OneDriveTimerTick;
    end;
    FOneDriveTimer.Enabled := True;
  end;
end;

// Nur lesender Zugriff auf dieselbe LMD-Cache-Zuordnung, die bereits
// fuer Navigation und Dateioperationen genutzt wird. Keine Auswahl aendern.
function TFreePDF64_Form.CaptureOneDriveRows(AList: TLMDShellList;
  ASide, First, Last: Integer; out Rows: TOneDriveRows): Boolean;
var
  Ctx: TRttiContext;
  Field: TRttiField;
  Cache, Obj: TObject;
  Raw: TList;
  Item: TLMDCustomShellItem;
  I, N, J: Integer;
  Direct, Reverse: Boolean;
  Caption, Path: string;
  function Matches(Index, CacheIndex: Integer): Boolean;
  var SI: TLMDCustomShellItem; C: string;
  begin
    Result := False;
    if not (TObject(Raw[CacheIndex]) is TLMDCustomShellItem) then Exit;
    SI := TLMDCustomShellItem(Raw[CacheIndex]);
    C := AList.Items[Index].Caption;
    Result := (C = SI.DisplayName) or (C = SI.ExtDisplayName);
  end;
begin
  Rows := nil;
  Result := False;
  Ctx := TRttiContext.Create;
  try
    try
      Field := Ctx.GetType(AList.ClassType).GetField('FItemsCache');
      if Field = nil then Exit;
      Cache := Field.GetValue(AList).AsObject;
      if Cache = nil then Exit;
      Field := Ctx.GetType(Cache.ClassType).GetField('FList');
      if Field = nil then Exit;
      Obj := Field.GetValue(Cache).AsObject;
      if not (Obj is TList) then Exit;
      Raw := TList(Obj);
      N := Raw.Count;
      if (N <> AList.Items.Count) or (First < 0) or (Last >= N) or
         (Last < First) then Exit;
      Direct := Matches(0, 0) and Matches(N-1, N-1);
      Reverse := Matches(0, N-1) and Matches(N-1, 0);
      // Auch bei sichtbaren Namensdubletten keine falschen Pfade raten.
      if Direct and Reverse and (N > 1) then
        for I := First to Last do
        begin
          if Direct then Direct := Matches(I, I);
          if Reverse then Reverse := Matches(I, N-1-I);
          if Direct <> Reverse then Break;
        end;
      if (not Direct and not Reverse) or (Direct and Reverse and (N > 1)) then Exit;
      SetLength(Rows, Last - First + 1);
      for I := First to Last do
      begin
        J := I - First;
        Rows[J].Index := I;
        Caption := AList.Items[I].Caption;
        Rows[J].Caption := Caption;
        if (Caption = '') or (Caption = '..') then Continue;
        if Reverse and not Direct then N := Raw.Count - 1 - I else N := I;
        if not (TObject(Raw[N]) is TLMDCustomShellItem) then Continue;
        Item := TLMDCustomShellItem(Raw[N]);
        if (Caption <> Item.DisplayName) and (Caption <> Item.ExtDisplayName) then Continue;
        Path := ExcludeTrailingPathDelimiter(Item.PathName);
        if SameText(ExtractFileDir(Path), FOneDrivePath[ASide]) then Rows[J].Path := Path;
      end;
      Result := True;
    except
      Rows := nil;
    end;
  finally
    Ctx.Free;
  end;
end;

procedure TFreePDF64_Form.RedrawOneDriveChanges(AList: TLMDShellList;
  const OldRows, NewRows: TOneDriveRows);
var
  I, Top, Last, FirstChanged, LastChanged, Count, Page: Integer;
  OldRow, NewRow: TOneDriveRow;
  HasOld, HasNew: Boolean;
  function RowAt(const Rows: TOneDriveRows; Index: Integer; out Row: TOneDriveRow): Boolean;
  var Offset: Integer;
  begin
    Row := Default(TOneDriveRow);
    Result := False;
    if Length(Rows) = 0 then Exit;
    Offset := Index - Rows[0].Index;
    if (Offset >= 0) and (Offset < Length(Rows)) and (Rows[Offset].Index = Index) then
    begin
      Row := Rows[Offset];
      Result := True;
    end;
  end;
begin
  if not AList.HandleAllocated or not AList.Visible then Exit;
  Count := AList.Items.Count;
  if Count = 0 then Exit;
  Top := Integer(SendMessage(AList.Handle, LVM_GETTOPINDEX, 0, 0));
  Page := Integer(SendMessage(AList.Handle, LVM_GETCOUNTPERPAGE, 0, 0));
  if (Top < 0) or (Top >= Count) or (Page <= 0) then Exit;
  Last := Min(Count - 1, Top + Page); // teilweise sichtbare letzte Zeile
  FirstChanged := -1;
  LastChanged := -1;
  for I := Top to Last do
  begin
    HasOld := RowAt(OldRows, I, OldRow);
    HasNew := RowAt(NewRows, I, NewRow);
    if (HasOld <> HasNew) or ((HasOld and HasNew) and
       ((OldRow.Caption <> NewRow.Caption) or (OldRow.Path <> NewRow.Path) or
        (OldRow.State <> NewRow.State))) then
    begin
      if FirstChanged < 0 then FirstChanged := I;
      LastChanged := I;
    end;
  end;
  if FirstChanged >= 0 then
    SendMessage(AList.Handle, LVM_REDRAWITEMS, FirstChanged, LastChanged);
end;

procedure TFreePDF64_Form.OneDriveTimerTick(Sender: TObject);
var
  Side, Top, Page, Count, Last: Integer;
  L: TLMDShellList;
  Folder: TLMDShellFolder;
  Rows, OldRows: TOneDriveRows;
  NowTick: UInt64;
begin
  if (csDestroying in ComponentState) or not FormLoaded or TransferUIActive or
     SearchShellGuardActive or (FRefreshDepth <> 0) or FFolderTabBusy or
     FFolderChangeActive1 or FFolderChangeActive2 or FParentBusy or
     Assigned(FParentNavigationList) then Exit;
  NowTick := GetTickCount64;
  for Side := 1 to 2 do
  begin
    if NowTick < FListInputUntil[Side] then Continue;
    if Side = 1 then begin L := LMDShellList1; Folder := LMDShellFolder1; end
    else begin L := LMDShellList2; Folder := LMDShellFolder2; end;
    if Assigned(FOneDriveJob[Side]) then
    begin
      if not FOneDriveJob[Side].TryRead(Rows) then Continue;
      FOneDriveJob[Side] := nil;
      if (FOneDrivePath[Side] <> '') and
         (FOneDriveJobRevision[Side] = FOneDriveRevision[Side]) and
         Assigned(Folder.ActiveFolder) and
         SameText(ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName), FOneDrivePath[Side]) and
         not Assigned(FZipViews[Side]) then
      begin
        OldRows := FOneDriveRows[Side];
        FOneDriveRows[Side] := Rows;
        if not FolderPaintLocked(Side) then RedrawOneDriveChanges(L, OldRows, Rows);
        OldRows := nil;
      end;
    end;
    if (FOneDrivePath[Side] = '') or not L.HandleAllocated or
       not L.Visible or IsIconic(Handle) or FFolderRedrawLocked[Side] or
       FNormalSortBusy[Side] or FParentOrderPending[Side] or L.IsEditing or
       Assigned(FZipViews[Side]) or not Assigned(Folder.ActiveFolder) or
       not SameText(ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName), FOneDrivePath[Side]) then Continue;
    Count := L.Items.Count;
    Top := Integer(SendMessage(L.Handle, LVM_GETTOPINDEX, 0, 0));
    Page := Integer(SendMessage(L.Handle, LVM_GETCOUNTPERPAGE, 0, 0));
    if (Count = 0) or (Page <= 0) then Continue;
    if (FOneDriveLastProbe[Side] <> 0) and
       (NowTick - FOneDriveLastProbe[Side] < 2000) and
       (Top = FOneDriveTop[Side]) and (Count = FOneDriveCount[Side]) and
       (Page = FOneDrivePage[Side]) then Continue;
    FOneDriveTop[Side] := Top;
    FOneDriveCount[Side] := Count;
    FOneDrivePage[Side] := Page;
    FOneDriveLastProbe[Side] := NowTick;
    Last := Min(Count-1, Top + Page + 2);
    if not CaptureOneDriveRows(L, Side, Top, Last, Rows) then Continue;
    try
      FOneDriveJobRevision[Side] := FOneDriveRevision[Side];
      FOneDriveJob[Side] := NewOneDriveJob(Rows);
    except
      // Optionale Statusanzeige darf den Dateimanager nicht beeintraechtigen.
    end;
  end;
  FOneDriveTimer.Enabled := (FOneDrivePath[1] <> '') or (FOneDrivePath[2] <> '') or
    Assigned(FOneDriveJob[1]) or Assigned(FOneDriveJob[2]);
end;

function TFreePDF64_Form.OneDriveRowState(ASide, Index: Integer;
  const Caption: string): TOneDriveState;
var
  I: Integer;
begin
  Result := odsUnknown;
  if not FOneDrivePaintValid[ASide] or (Length(FOneDriveRows[ASide]) = 0) or
     (Caption = '..') or Assigned(FZipViews[ASide]) then Exit;
  I := Index - FOneDriveRows[ASide][0].Index;
  if (I >= 0) and (I < Length(FOneDriveRows[ASide])) and
     (FOneDriveRows[ASide][I].Index = Index) and
     (FOneDriveRows[ASide][I].Caption = Caption) then
    Result := FOneDriveRows[ASide][I].State;
end;

procedure TFreePDF64_Form.DrawOneDriveCell(AList: TLMDShellList; ASide: Integer;
  var Msg: TMessage);
var
  CD: PNMLVCustomDraw;
  R, Edge: TRect;
  I, X, Y, Saved: Integer;
  DC: HDC;
  Back: COLORREF;
  Brush: HBRUSH;
  State: TOneDriveState;
  Folder: TLMDShellFolder;
begin
  if (FOneDriveWidth[ASide] <= 0) or Assigned(FZipViews[ASide]) or
     (Msg.Msg <> CN_NOTIFY) or (Msg.LParam = 0) then Exit;
  if (PNMHdr(Msg.LParam)^.hwndFrom <> AList.Handle) or
     (PNMHdr(Msg.LParam)^.code <> NM_CUSTOMDRAW) then Exit;
  CD := PNMLVCustomDraw(Msg.LParam);
  case CD^.nmcd.dwDrawStage of
    CDDS_PREPAINT:
      begin
        if ASide = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;
        FOneDrivePaintValid[ASide] := (FOneDrivePath[ASide] <> '') and
          Assigned(Folder.ActiveFolder) and
          SameText(ExcludeTrailingPathDelimiter(Folder.ActiveFolder.PathName), FOneDrivePath[ASide]);
        Msg.Result := Msg.Result or CDRF_NOTIFYITEMDRAW;
      end;
    CDDS_ITEMPREPAINT: Msg.Result := Msg.Result or CDRF_NOTIFYSUBITEMDRAW;
    CDDS_ITEMPREPAINT or CDDS_SUBITEM:
      begin
        if CD^.iSubItem <> 5 then Exit;
        I := Integer(CD^.nmcd.dwItemSpec);
        if (I < 0) or (I >= AList.Items.Count) then Exit;
        R.Left := LVIR_BOUNDS;
        R.Top := 5;
        if SendMessage(AList.Handle, LVM_GETSUBITEMRECT, I, LPARAM(@R)) = 0 then Exit;
        if IsRectEmpty(R) then Exit;
        DC := CD^.nmcd.hdc;
        Saved := SaveDC(DC);
        if Saved = 0 then Exit;
        try
          // Gleicher Hintergrund wie in der Nachbarspalte, Cursor-/Auswahl-
          // rahmen nicht uebermalen. Nur diese eine Zelle wird ersetzt.
          X := R.Left - 3;
          Back := CLR_INVALID;
          if X >= 0 then Back := GetPixel(DC, X, (R.Top + R.Bottom) div 2);
          if Back = CLR_INVALID then
            if (SendMessage(AList.Handle, LVM_GETITEMSTATE, I, LVIS_SELECTED) and LVIS_SELECTED) <> 0 then
              Back := GetSysColor(COLOR_HIGHLIGHT)
            else Back := ColorToRGB(AList.Color);
          Brush := CreateSolidBrush(Back);
          if Brush <> 0 then
          begin
            FillRect(DC, R, Brush);
            DeleteObject(Brush);
          end;
          if X >= 0 then
            for Y := 0 to 1 do
            begin
              Edge := R;
              if Y = 0 then Edge.Bottom := Edge.Top + 1 else Edge.Top := Edge.Bottom - 1;
              Back := GetPixel(DC, X, Edge.Top);
              if Back = CLR_INVALID then Continue;
              Brush := CreateSolidBrush(Back);
              if Brush <> 0 then
              begin
                FillRect(DC, Edge, Brush);
                DeleteObject(Brush);
              end;
            end;
          IntersectClipRect(DC, R.Left, R.Top+1, R.Right, R.Bottom-1);
          State := OneDriveRowState(ASide, I, AList.Items[I].Caption);
          DrawOneDriveState(DC, R, AList.CurrentPPI, State);
        finally
          RestoreDC(DC, Saved);
        end;
        Msg.Result := CDRF_SKIPDEFAULT;
      end;
  end;
end;

procedure TFreePDF64_Form.SetSizeColumnValues(Side: Integer;
  const Path: string; const Values: TSizeColumnValues);
var I: Integer; Changed: Boolean;
begin
  if (Path = '') or StartsWithColons(Path) then Exit;
  Changed := not SameText(FSizeColumnPath[Side], IncludeTrailingPathDelimiter(Path));
  for I := Low(Values) to High(Values) do
    if FSizeColumnValues[Side][I] <> Values[I] then Changed := True;
  if not Changed and (FSizeColumnWidth[Side] > 0) then Exit;
  FSizeColumnPath[Side] := IncludeTrailingPathDelimiter(Path);
  FSizeColumnValues[Side] := Values;
  FSizeColumnDirty[Side] := True;
  if FormLoaded and HandleAllocated then
    PostMessage(Handle, WM_APP + 173, Side, 0);
end;

procedure TFreePDF64_Form.UpdateSizeColumn(AList: TLMDShellList; Side: Integer);
var Values: TSizeColumnValues; Folder: TLMDShellFolder;
  Prefix, Path, Text, Extra: string; Pair: TPair<string, string>;
  C: TCanvas; DC: HDC; W, MaxW: Integer;
begin
  if Assigned(FZipViews[Side]) then Exit;
  if Side = 1 then Folder := LMDShellFolder1 else Folder := LMDShellFolder2;
  if not Assigned(Folder.ActiveFolder) then Exit;
  Path := Folder.ActiveFolder.PathName;
  if not SameText(IncludeTrailingPathDelimiter(Path), FSizeColumnPath[Side]) then Exit;
  if FSizeColumnDirty[Side] or (FSizeColumnWidth[Side] = 0) or
     (FSizeColumnPPI[Side] <> AList.CurrentPPI) or
     (FSizeColumnFont[Side] <> AList.Font.Handle) then
  begin
    Values := FSizeColumnValues[Side];
    Extra := '';
    // Nur bereits berechnete Ordnergroessen, keine rekursive Suche.
    if Assigned(FDirectorySizes) and (FDirectorySizes.Count > 0) then
    begin
      Prefix := DirectorySizeKey(AList, '');
      if Prefix <> '' then
      begin
        C := TCanvas.Create;
        try
          DC := GetDC(AList.Handle);
          C.Handle := DC;
          try
            C.Font.Assign(AList.Font);
            MaxW := 0;
            for Pair in FDirectorySizes do
              if StartsText(Prefix, Pair.Key) then
              begin
                Text := Pair.Value;
                W := C.TextWidth(Text);
                if W > MaxW then
                begin MaxW := W; Extra := Text; end;
              end;
          finally
            C.Handle := 0;
            ReleaseDC(AList.Handle, DC);
          end;
        finally C.Free; end;
      end;
    end;
    FSizeColumnWidth[Side] := SizeColumnWidth(AList, AList.Font, Values, Extra);
    FSizeColumnPPI[Side] := AList.CurrentPPI;
    FSizeColumnFont[Side] := AList.Font.Handle;
    FSizeColumnDirty[Side] := False;
  end;
  FStableWidths[Side, 1] := FSizeColumnWidth[Side];
end;

procedure TFreePDF64_Form.FitShellListColumns(AList: TLMDShellList);
var

  Available, OtherTotal, I, NameWidth, ActualNameWidth, ActualCloudWidth: Integer;
  HeaderHandle: HWND;
  ActualWidths: array[1..4] of Integer;
  ClientRect: TRect;
  ScrollInfo: TScrollInfo;
  Side: Integer;
  RedrawLocked, WidthsChanged: Boolean;
begin

  if FFolderChangeActive1 or FFolderChangeActive2 then
    Exit;

  if (AList = nil) or not AList.HandleAllocated or (AList.ClientWidth <= 0) then
    Exit;

  HeaderHandle := SendMessage(AList.Handle, LVM_GETHEADER, 0, 0);
  if (HeaderHandle = 0) or
     (SendMessage(HeaderHandle, HDM_GETITEMCOUNT, 0, 0) < 5) then
    Exit;

  if AList = LMDShellList1 then Side := 1 else Side := 2;
  if FColumnQuietUntil[Side] <> 0 then Exit;
  FFitColumns := True;
  RedrawLocked := False;
  WidthsChanged := False;
  try
  UpdateSizeColumn(AList, Side);
  UpdateOneDrivePane(AList, Side, HeaderHandle);
  ActualCloudWidth := 0;
  if SendMessage(HeaderHandle, HDM_GETITEMCOUNT, 0, 0) = 6 then
    ActualCloudWidth := SendMessage(AList.Handle, LVM_GETCOLUMNWIDTH, 5, 0);
  OtherTotal := FOneDriveWidth[Side];
  if ActualCloudWidth <> FOneDriveWidth[Side] then WidthsChanged := True;
  for I := 1 to 4 do
  begin
    ActualWidths[I] := SendMessage(AList.Handle, LVM_GETCOLUMNWIDTH, I, 0);
    if FStableWidths[Side, I] <= 0 then FStableWidths[Side, I] := ActualWidths[I];
    Inc(OtherTotal, FStableWidths[Side, I]);
    if ActualWidths[I] <> FStableWidths[Side, I] then
      WidthsChanged := True;
  end;
  // Die native Scrollbar erscheint ausschliesslich bei echtem Scrollbedarf.
  // Ohne Scrollbedarf reservieren wir denselben Platz und zeichnen dort
  // nur eine leere Rinne ohne Thumb und ohne Pfeile.
  ZeroMemory(@ScrollInfo, SizeOf(ScrollInfo));
  ScrollInfo.cbSize := SizeOf(ScrollInfo);
  ScrollInfo.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
  if not Winapi.Windows.GetClientRect(AList.Handle, ClientRect) then Exit;
  Available := ClientRect.Right - ClientRect.Left;
  if not (GetScrollInfo(AList.Handle, SB_VERT, ScrollInfo) and
    (ScrollInfo.nPage > 0) and
    ((ScrollInfo.nMax - ScrollInfo.nMin + 1) > Integer(ScrollInfo.nPage))) then
    Dec(Available, GetSystemMetricsForDpi(SM_CXVSCROLL, AList.CurrentPPI));
  NameWidth := Available - OtherTotal;
  if NameWidth < 40 then
    NameWidth := 40;

  FStableWidths[Side, 0] := NameWidth;
  ActualNameWidth := SendMessage(AList.Handle, LVM_GETCOLUMNWIDTH, 0, 0);
  if ActualNameWidth <> NameWidth then WidthsChanged := True;
  if WidthsChanged then
  begin
    // Bei einer Elternnavigation bleibt die äußere Redraw-Sperre aktiv.
    if (FParentNavigationList <> AList) and not FFolderRedrawLocked[Side] then
    begin
      SendMessage(AList.Handle, WM_SETREDRAW, 0, 0);
      if HeaderHandle <> 0 then SendMessage(HeaderHandle, WM_SETREDRAW, 0, 0);
      RedrawLocked := True;
    end;
    for I := 1 to 4 do
      if ActualWidths[I] <> FStableWidths[Side, I] then
        SendMessage(AList.Handle, LVM_SETCOLUMNWIDTH, I, FStableWidths[Side, I]);
    // Erst Platz freigeben, dann die andere Spalte verbreitern. So
    // entsteht beim Statuswechsel keine voruebergehende Ueberbreite.
    if ActualNameWidth > NameWidth then
      SendMessage(AList.Handle, LVM_SETCOLUMNWIDTH, 0, NameWidth);
    if ActualCloudWidth <> FOneDriveWidth[Side] then
      SendMessage(AList.Handle, LVM_SETCOLUMNWIDTH, 5, FOneDriveWidth[Side]);
    if ActualNameWidth < NameWidth then
      SendMessage(AList.Handle, LVM_SETCOLUMNWIDTH, 0, NameWidth);
  end;
  finally
    if RedrawLocked then
    begin
      if HeaderHandle <> 0 then SendMessage(HeaderHandle, WM_SETREDRAW, 1, 0);
      SendMessage(AList.Handle, WM_SETREDRAW, 1, 0);
      if ActualCloudWidth <> FOneDriveWidth[Side] then
        RedrawWindow(AList.Handle, nil, 0,
          RDW_INVALIDATE or RDW_ERASE or RDW_FRAME or RDW_ALLCHILDREN)
      else
        RedrawWindow(AList.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN);
    end;
    FFitColumns := False;
  end;
end;

procedure TFreePDF64_Form.PanelLResize(Sender: TObject);
begin
  if Assigned(FFolderTabs[1]) then QueueFolderTabLayout(FFolderTabs[1]);
  if FormLoaded and Assigned(FZipViews[1]) then
    ZipPathChanged(FZipViews[1]);
  if FormLoaded and FavoritePopupVisible(1) then
    LayoutFavorites(1);
  if FormLoaded then
    PostMessage(Handle, WM_APP + 173, 0, 0);
end;

procedure TFreePDF64_Form.PanelRResize(Sender: TObject);
begin
  if Assigned(FFolderTabs[2]) then QueueFolderTabLayout(FFolderTabs[2]);
  if FormLoaded and Assigned(FZipViews[2]) then
    ZipPathChanged(FZipViews[2]);
  if FormLoaded and FavoritePopupVisible(2) then
    LayoutFavorites(2);
  if FormLoaded then
    PostMessage(Handle, WM_APP + 173, 0, 0);
end;

procedure TFreePDF64_Form.Papierkorb1Click(Sender: TObject);
begin
  ShowSpecialFolder(CSIDL_BITBUCKET);
end;

procedure TFreePDF64_Form.FreePDF64inibearbeiten1Click(Sender: TObject);
var
  FreePDF64Ini: String;
begin
  FreePDF64Ini := IncludeTrailingBackslash(ExtractFilePath(Application.ExeName))
    + 'FreePDF64.ini';
  // Wenn die FreePDF64.ini vorhanden ist, dann...
  if FileExists(FreePDF64Ini) then
    // Editor aufrufen...
    if Einstellungen_Form.Edit2.Text = '' then
      Einstellungen_Form.Edit2.Text := 'notepad.exe';
  ShellExecute(Application.Handle, 'open', PChar(Einstellungen_Form.Edit2.Text),
    PChar(' "' + FreePDF64Ini + '"'), NIL, SW_SHOWNORMAL)
end;

procedure TFreePDF64_Form.FreePDFHowTo1Click(Sender: TObject);
var
  s: String;
begin
  s := IncludeTrailingBackslash(ExtractFilePath(Application.ExeName)) +
    'FreePDF64-HowTo.pdf';
  if not FileExists(s) then
    ShowMessage('''' + s +
      ''' scheint nicht vorhanden zu sein! Bitte FreePDF64 nochmals neu downloaden.')
  else
  begin
    // Der portable Launcher leitet die Datei an eine bereits laufende
    // Viewer-Instanz weiter oder startet den Viewer bei Bedarf.
    OpenPDFPortable(s);

    Application.ProcessMessages;
  end;
end;

function NowUTC: TDateTime;
var
  SystemTime: TSystemTime;
begin
  GetSystemTime(SystemTime);
  Result := SystemTimeToDateTime(SystemTime);
end;

procedure TFreePDF64_Form.PDF_ErstellungMouseLeave(Sender: TObject);
begin
  FormatBtn.Enabled := True;
end;

procedure TFreePDF64_Form.PfadimExplorerffnen1Click(Sender: TObject);
begin
  ShellExecute(Handle, NIL, PChar('explorer'),
    PChar(ExtractFilePath(Application.ExeName)), NIL, SW_Show);
end;

procedure TFreePDF64_Form.PDF_ErstellungClick(Sender: TObject);
var
  c, I, j, k, R, Komprimierung: Integer;
  AnzahlDateien: Integer;
  UeberwachungsAufruf: Boolean;
  Res: Boolean;
  StartUp: TStartupInfo;
  Process: TProcessInformation;
  InpHandle, OutpHandle: THandle;
  fExitCode: Cardinal;
  AP1, AP1_1, AP1_2, AP1_3, AP1_4, AP1_5, AP3_1, DokuSicherheit, AX, Memozeile,
    DS1, DS2, DS3, DS4, DS5, Spin1, Spin2, VonSpin, BisSpin, Ziel3, Zielanz,
    PZiel, NZiel, QPDFZiel, QPDF_Zeile, z, JV, Endzielname, Datei_Vorne,
    QPDF_ExtractFile, Datei_Hinten, DateiEndung, Buttontext: String;
  F: TextFile;
  CreatedPDFViewerRequested, ZipSource, IsSourceFolder: Boolean;
  ZipRoot, OriginalSource, ImageSource, ImageTarget: string;
  CreatorResult: TPdfToolResult;
const
  PDFLevels : array[0..3] of string = ('1.4', '1.5', '1.6', '1.7');
  DPIs:       array[0..5] of string = ('72', '96', '150', '300', '600', '720');
  DistParams: array[0..4] of string = ('/default', '/screen', '/ebook', '/printer', '/prepress');
  PDFAParams: array[0..2] of string = ('-dNOSAFER -dPDFA -sColorConversionStrategy=RGB ',
                                       '-dNOSAFER -dPDFA=2 -sColorConversionStrategy=RGB ',
                                       '-dNOSAFER -dPDFA=3 -sColorConversionStrategy=RGB ');
  AutoRotateParams: array[0..2] of string = ('-dAutoRotatePages=/None ',
                                             '-dAutoRotatePages=/All ',
                                             '-dAutoRotatePages=/PageByPage ');
begin
  { --------------------------------------------------------------- }
  { Automatische Verarbeitung aus dem Überwachungsordner             }
  { --------------------------------------------------------------- }
  if PDFImageConversionActive then Exit;
  PDFImageCreationOK := False;
  CreatedPDFViewerRequested := False;
  UeberwachungsAufruf := Überwachung_Erstellung and (PDF_UeberwachungsDatei <> '');

  if UeberwachungsAufruf then
    AnzahlDateien := 1
  else
    AnzahlDateien := LMDShellList1.SelCount;

  if not UeberwachungsAufruf then
    if PDFCreationSelectionCount(LMDShellList1) = 0 then Exit;

  FavClose;

  // Wenn FreePDF64 NICHT im Tray, dann...
  // Bei einer automatischen Überwachung darf die aktuelle
  // LMDShellList-Ansicht nicht verändert werden.
  if (not UeberwachungsAufruf) and (TrayIcon1.Visible = False) then
  begin
    // Was war die letzte aktive Komponente?
    if Assigned(wcPrevious) then
    begin
      if wcPrevious = LMDShellList1 then
        LMDShellList1.SetFocus
      else if wcPrevious = LMDShellList2 then
        LMDShellList2.SetFocus;
    end;
  end;


  FormatBtn.Enabled := True;
  // Ist der Pfad zum Ghostscript-Programm in den Einstellungen eingetragen?
  if not FileExists(Einstellungen_Form.Edit1.Text) then
  begin
    MessageDlgCenter
      ('Der Pfad zum Ghostscriptprogramm ''gswin64c.exe'' fehlt in den Einstellungen'
      + #13 +
      'oder ist falsch. Ohne eines dieser Programme arbeitet FreePDF64 leider nicht!',
      mtInformation, [mbOk]);
    Exit;
  end;

  // ACHTUNG: Ziel = Watchfolder der Überwachungsfunktion!
  if ((IncludeTrailingBackslash(Ziel) = IncludeTrailingBackslash
    (FreePDF64_Notify.LMDShellNotify.WatchFolder)) and
    FreePDF64_Notify.LMDShellNotify.Active) then
  begin
    MessageDlgCenter('Achtung: Zielverzeichnis = Überwachungsverzeichnis' + #13
      + #13 + 'Das kann zu unkontrolliertem Verhalten bei der' + #13 +
      'Erstellung führen. Bitte ändern oder solange die' + #13 +
      'Überwachungsfunktion deaktivieren!', mtWarning, [mbOk]);
    Exit
  end;

  if not FileExists(ExtractFilePath(Application.ExeName) + 'pdfmarks') then
    DokuInfo_Form.BitBtn1.Click;

  // Ist keine Datei ausgewählt, dann diese Prozedur beenden...
  // Bei der automatischen Überwachung kommt die Quelldatei direkt
  // aus PDF_UeberwachungsDatei und nicht aus LMDShellList1.
  if not UeberwachungsAufruf then
  begin
    if (LMDShellList1.Focused and (LMDShellList1.SelCount = 0)) or
       LMDShellList2.Focused then
      Exit;
  end;

  ZipSource := not UeberwachungsAufruf and ZipFolder(LMDShellList1);
  if ZipSource and not DirectoryExists(Ziel) then
  begin
    MessageDlgCenter('Bitte ein Zielverzeichnis außerhalb des ZIP-Archivs auswählen.',
      mtWarning, [mbOk]);
    Exit;
  end;
  ZipRoot := '';
  Ziel := IncludeTrailingBackslash(Ziel);
  Ziel3 := Ziel;
  FillChar(StartUp, SizeOf(StartUp), #0);
  FillChar(Process, SizeOf(Process), #0);
  StartUp.cb := SizeOf(StartUp);
  StartUp.dwFlags := STARTF_USESHOWWINDOW or STARTF_USESTDHANDLES;
  StartUp.wShowWindow := SW_HIDE;
  InpHandle := 0;
  OutpHandle := 0;
  try
  try
    Memo1.Clear;
    // Wo liegt das Ghostscript-Programm 'gswin64c.exe'?
    Ghostscript := Einstellungen_Form.Edit1.Text;
    // Wo liegt das QPDF-Programm?
    QPDF := Einstellungen_Form.Edit4.Text;
    Hochkommata := '"';

    // PDF-Level
    AP1_1 := ' -dCompatibilityLevel=' + PDFLevels[Einstellungen_Form.PDFLevel.ItemIndex];
    // Schriftarten/Füllmuster-DPI
    AP1_2 := ' -r' +  DPIs[Einstellungen_Form.SchriftParams.ItemIndex];
    // Welcher Distiller-Parameter?
    AP1_3 := ' -DPDFSETTINGS=' + DistParams[Einstellungen_Form.DistParam.ItemIndex];
    // PDF/A-Level
    if Einstellungen_Form.PDFA_CB.Checked then
      AP1_4 := PDFAParams[Einstellungen_Form.PDFA.ItemIndex]
    else
      Einstellungen_Form.PDFA_CB.Checked := False;

    // PDF/X-3-Level
    if Einstellungen_Form.PDFX.Checked = True then
      AP1_4 := '-dPDFX=3 -sColorConversionStrategy=CMYK '
    else
      Einstellungen_Form.PDFX.Checked := False;

    // PDF/X-4a-Level
    if Einstellungen_Form.PDFX4.Checked = True then
      AP1_4 := '-dPDFX=4 -sColorConversionStrategy=CMYK '
    else
      Einstellungen_Form.PDFX4.Checked := False;

    // Schnelle Webanzeige
    if Einstellungen_Form.FastCB.Checked then
      AP1_5 := ' -dFastWebView'
    else
      AP1_5 := '';

    AP4 := AutoRotateParams[Einstellungen_Form.AutoRP.ItemIndex];

    // Parameter und Abfrage auf PDF, PS, JPEG oder TIFF
    Spin1 := IntToStr(Einstellungen_Form.SpinEdit2.Value);
    Spin2 := IntToStr(Einstellungen_Form.SpinEdit1.Value);

    // Seitenentnahme von - bis
    VonSpin := IntToStr(Seiten_Form.VonSE.Value);
    BisSpin := IntToStr(Seiten_Form.BisSE.Value);
    if (Seiten_Form.VonSE.Value > 0) or (Seiten_Form.BisSE.Value > 0) then
      AP6 := '-dFirstPage=' + VonSpin + ' -dLastPage=' + BisSpin + ' '
    else
      AP6 := '';

    case Einstellungen_Form.AuswahlRG.ItemIndex of
      0:
        AP1 := '-dNOPAUSE -dDOPDFMARKS -dBATCH -dPreserveMarkedContent=true ' +
          AP6 + AP4 + '-sDEVICE=pdfwrite' + AP1_5; // PDF
      1:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-dSAFER -sDEVICE=ps2write'; // PS
      2:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-sDEVICE=docxwrite'; // DOCX
      3:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-sDEVICE=txtwrite'; // TXT
      4:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-sDEVICE=bmp256 ' + '-r' + Spin2;
      // BMP
      5:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-sDEVICE=jpeg -dJPEGQ=' + Spin1 +
          ' ' + '-r' + Spin2; // JPEG
      6:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-sDEVICE=png16m ' + '-r' + Spin2;
      // PNG
      7:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-sDEVICE=tiffg4 ' + '-r' + Spin2;
      // TIFF G4
      8:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-sDEVICE=tifflzw ' + '-r' + Spin2;
      // TIFF LZW
      9:
        AP1 := '-dNOPAUSE -dBATCH ' + AP6 + '-sDEVICE=tiff24nc ' + '-r' + Spin2;
      // TIFF - 24-bit RGB output (8 bits per component) uncompressed
      11:
        AP1 := '-dNOPAUSE -dNOSAFER -dBATCH -sDEVICE=pdfwrite' + AP1_5;
      // JPEG zu PDF
    end;

    // -------------------------------------------------------------------------
    {
      # permission: <number>
      # => The sum of following numbers ---> allows
      # 0 ----------> all rights prohibited  (default)
      # 4    --> printing
      # 8    --> modifying
      # 16   --> copying contents
      # 32   --> adding / changing text annotations
      # 256  --> filling in (existing) formulary fields
      # 512  --> extracting text / graphics
      # 1024 --> assembling the document
      # 2048 --> adding / changing text annotations
      # -1 ----------> all rights permitted

      // Verschlüsselungseinstellungen zuweisen
      Encrypt_Form.EncryptCombo.ItemIndex := Versch1;
      Encrypt_Form.BerechtigungE.Text     := Versch3;
      Encrypt_Form.KennwortE.Text         := Versch5;
      Encrypt_Form.DruckenCB.Checked      := Versch6;
      Encrypt_Form.DokuaenderCB.Checked   := Versch7;
      Encrypt_Form.KopEntCB.Checked       := Versch8;
      Encrypt_Form.InhaltCB.Checked       := Versch9;
      Encrypt_Form.FormularCB.Checked     := Versch10;
      Encrypt_Form.HQCB.Checked           := Versch11;
    }
    // Die erzeugte PDF-Datei in 128-AES oder 265-AES umwandeln...
    if (Encrypt_Form.BerechtigungCB.Checked or Encrypt_Form.KennwortCB.Checked)
    then
    begin
      if Encrypt_Form.DruckenCB.Checked then
        DS1 := ' --print=none';
      if Encrypt_Form.HQCB.Checked then
        DS2 := ' --print=low';
      if Encrypt_Form.FormularCB.Checked then
        DS3 := ' --annotate=n --form=n';
      if Encrypt_Form.KopEntCB.Checked then
        DS4 := ' --extract=n';
      if Encrypt_Form.DokuAenderCB.Checked then
        DS5 := ' --modify-other=n';
      DokuSicherheit := DS1 + DS2 + DS3 + DS4 + DS5;
      if Encrypt_Form.DruckenCB.Checked and Encrypt_Form.FormularCB.Checked and
        Encrypt_Form.KopEntCB.Checked and Encrypt_Form.DokuAenderCB.Checked then
        // Alles verboten
        DokuSicherheit := DokuSicherheit + ' --assemble=n';
    end;
    // -------------------------------------------------------------------------

    // Records bereits vor dem äußeren try initialisiert.

    j := 0;
    z := Ziel;
    FAbbrechen := False;

    if Einstellungen_Form.PDFA_CB.Checked then
      AX := ' "' + PDFA_1 + '" ';
    if Einstellungen_Form.PDFX.Checked or Einstellungen_Form.PDFX4.Checked then
      AX := ' "' + PDFX_1 + '" ';
    if (Einstellungen_Form.PDFA_CB.Checked = False) and
       (Einstellungen_Form.PDFX.Checked = False) and
       (Einstellungen_Form.PDFX4.Checked = False) then
      AX := ' ';

    // ----> START
    begin
      AbbrechenPn.Visible := True;

      // Bei der automatischen Überwachung genau eine Datei verarbeiten.
      // Bei der normalen Bedienung bleibt die bisherige Verarbeitung
      // aller markierten Dateien unverändert.
      for I := 0 to AnzahlDateien - 1 do
      begin
        DeleteZipRoot(ZipRoot);
        ZipRoot := '';
        if FAbbrechen then Break;
        // Für jede Datei den Status und den Anzeigepfad neu bestimmen.
        PDFImageCreationOK := False;
        Zielanz := '';
        if not UeberwachungsAufruf then
        begin
          if not Assigned(LMDShellList1.Selected) then Break;
          if LMDShellList1.Selected.Caption = '..' then
          begin
            LMDShellList1.Selected.Selected := False;
            Continue;
          end;
        end;
        INC(Counter);
        SaveCounter;
        if (Einstellungen_Form.PDFA_CB.Checked = False) and
           (Einstellungen_Form.PDFX.Checked = False) and
           (Einstellungen_Form.PDFX4.Checked = False) then
          AP1_4 := '';
        ProgressBar1.Position := 0;
        // AP3: Welche Datei soll verarbeitet werden?
        if UeberwachungsAufruf then
          AP3 := PDF_UeberwachungsDatei
        else
          AP3 := LMDShellList1.SelectedItem.PathName;

        // Verzeichnisse können nicht in PDF umgewandelt werden.
        // Deshalb das Verzeichnis entmarkieren und sofort mit dem
        // nächsten markierten Eintrag weitermachen.
        IsSourceFolder := DirectoryExists(AP3);
        if ZipSource then
          IsSourceFolder := LMDShellList1.SelectedItem.IsFolder;
        if IsSourceFolder then
        begin
          if not UeberwachungsAufruf then
            LMDShellList1.Items[LMDShellList1.Selected.Index].Selected := False;

          Continue;
        end;

        // Bei einer automatischen Überwachung darf die aktuelle
        // LMDShellList-Auswahl nicht verändert werden.
        if not UeberwachungsAufruf then
          LMDShellList1.Items[LMDShellList1.Selected.Index].Selected := False;

        // Nicht unterstützte Dateiformate vor der Verarbeitung abfangen.
        // Zulässig sind ausschließlich PS, PRN, PDF, BMP, JPEG, JPG,
        // PNG und TIF (Groß-/Kleinschreibung wird ignoriert).
        DateiEndung := UpperCase(ExtractFileExt(AP3));
        if not ((DateiEndung = '.PS') or (DateiEndung = '.PRN') or
          (DateiEndung = '.PDF') or (DateiEndung = '.BMP') or
          (DateiEndung = '.JPEG') or (DateiEndung = '.JPG') or
          (DateiEndung = '.PNG') or (DateiEndung = '.TIF') or (DateiEndung = '.TIFF')) then
        begin
          MessageDlgCenter(
              'Dateiformat nicht unterstützt' + #13#13 +
              'Die ausgewählte Datei "' + ExtractFileName(AP3) + '"' + #13 +
              'kann nicht verarbeitet werden, da ihr Dateiformat' + #13 +
              'nicht unterstützt wird.' + #13#13 +
              'Bitte wähle eine Datei in einem der folgenden' + #13 +
              'Formate aus: PDF, PRN, PS, BMP, JPEG, JPG, PNG, TIF oder TIFF.',
          mtWarning, [mbOk]);
          Continue;
        end;

        OriginalSource := AP3;
        if ZipSource then
        begin
          ZipRoot := ZipTempRoot;
          AP3 := ExtractZipPreviewFile(OriginalSource, ZipRoot);
        end;

        if UeberwachungsAufruf or FreePDF64_Form.AutoFormat.Checked then
        begin
          HinweisAutoFormat := False;
          { ---------------------------------------------------------- }
          { Dateiendung ermitteln und AuswahlRG automatisch einstellen }
          { ---------------------------------------------------------- }
          DateiEndung := UpperCase(ExtractFileExt(AP3));

          if (DateiEndung = '.PDF') or (DateiEndung = '.PS') or (DateiEndung = '.PRN') or (DateiEndung = '') then
          begin
            Einstellungen_Form.AuswahlRG.ItemIndex := 0;
            FormatBtn.Caption := 'Formatauswahl: PS/PDF zu PDF ';
          end else
          if DateiEndung = '.BMP' then
          begin
            Einstellungen_Form.AuswahlRG.ItemIndex := 10;
            FormatBtn.Caption := 'Formatauswahl: BMP zu PDF ';
          end else
          if (DateiEndung = '.JPG') or (DateiEndung = '.JPEG') then
          begin
            Einstellungen_Form.AuswahlRG.ItemIndex := 11;
            FormatBtn.Caption := 'Formatauswahl: JPEG zu PDF ';
          end else
          if DateiEndung = '.PNG' then
          begin
            Einstellungen_Form.AuswahlRG.ItemIndex := 12;
            FormatBtn.Caption := 'Formatauswahl: PNG zu PDF ';
          end else
          if (DateiEndung = '.TIFF') or (DateiEndung = '.TIF') then
          begin
            Einstellungen_Form.AuswahlRG.ItemIndex := 13;
            FormatBtn.Caption := 'Formatauswahl: TIFF zu PDF ';
          end;
        end;

        { ---------------------------------------------------------- }
        { AP1 nach der automatischen Formaterkennung erneut aufbauen }
        { Wichtig: AP1 wurde oben vor Kenntnis der Überwachungsdatei }
        { aufgebaut. Für den Überwachungsaufruf muss jetzt der       }
        { aktuelle ItemIndex verwendet werden.                       }
        { ---------------------------------------------------------- }
        if UeberwachungsAufruf or (ZipSource and AutoFormat.Checked) then
        begin
          case Einstellungen_Form.AuswahlRG.ItemIndex of
            0:
              AP1 := '-dNOPAUSE -dDOPDFMARKS -dBATCH -dPreserveMarkedContent=true ' +
                AP6 + AP4 + '-sDEVICE=pdfwrite' + AP1_5;
            11:
              AP1 := '-dNOPAUSE -dNOSAFER -dBATCH -sDEVICE=pdfwrite' + AP1_5;
          end;
        end;

        { --------------------------------------------------------- }
        { PDF-Erstellung erst nach der Endungsprüfung               }
        { --------------------------------------------------------- }

        // AP3 bleibt immer unverändert und zeigt auf die tatsächliche Quelldatei.
        // Endzielname bestimmt ausschließlich den Namen der Zieldatei.
        Endzielname := OriginalSource;

        if Einstellungen_Form.ZusatzAnAus.Checked = True then
        begin
          try
            begin
              // ZusatzCB verändert nur den Zieldateinamen.
              // Die Quelldatei AP3 wird NICHT umbenannt.
              for c := 0 to Zusatz_Form.ZusatzCB.Items.Count - 1 do
              begin
                Endzielname := StringReplace(Endzielname,
                  Zusatz_Form.ZusatzCB.Items.Strings[c],
                  '', [rfReplaceAll, rfIgnoreCase]);
              end;
            end;
          finally
            Application.ProcessMessages;
          end;
        end;


        if Einstellungen_Form.AuswahlRG.ItemIndex in [0, 10, 11, 12, 13] then // PDF
          Ziel := (IncludeTrailingBackslash(z) +
            ChangeFileExt(ExtractFileName(Endzielname), '.pdf'))
        else if Einstellungen_Form.AuswahlRG.ItemIndex = 1 then // PS
          Ziel := (IncludeTrailingBackslash(z) +
            ChangeFileExt(ExtractFileName(Endzielname), '.ps'))
        else if Einstellungen_Form.AuswahlRG.ItemIndex = 2 then // DOCX
          Ziel := (IncludeTrailingBackslash(z) +
            ChangeFileExt(ExtractFileName(Endzielname), '.docx'))
        else if Einstellungen_Form.AuswahlRG.ItemIndex = 3 then // TXT
          Ziel := (IncludeTrailingBackslash(z) +
            ChangeFileExt(ExtractFileName(Endzielname), '.txt'))
        else if Einstellungen_Form.AuswahlRG.ItemIndex = 4 then // BMP
          Ziel := (IncludeTrailingBackslash(z) +
            ChangeFileExt(ExtractFileName(Endzielname), '_%03d.bmp'))
        else if Einstellungen_Form.AuswahlRG.ItemIndex = 5 then // JPEG
          Ziel := (IncludeTrailingBackslash(z) +
            ChangeFileExt(ExtractFileName(Endzielname), '_%03d.jpg'))
        else if Einstellungen_Form.AuswahlRG.ItemIndex = 6 then // PNG
          Ziel := (IncludeTrailingBackslash(z) +
            ChangeFileExt(ExtractFileName(Endzielname), '_%03d.png'))
        else if (Einstellungen_Form.AuswahlRG.ItemIndex > 6) and
          (Einstellungen_Form.AuswahlRG.ItemIndex < 10) then // TIF
          Ziel := (IncludeTrailingBackslash(z) +
            ChangeFileExt(ExtractFileName(Endzielname), '.tif'));

        // Anonymous Pipe erzeugen
        if CreatePipe(InpHandle, OutpHandle, NIL, 0) then
        begin
          try
            // I/O-Handles setzen
          StartUp.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
          StartUp.hStdOutput := OutpHandle;
          StartUp.hStdError := GetStdHandle(STD_ERROR_HANDLE);;
          // -----------------------------------------------------------------------------
          // Hinweise
          // ========
          // Programmdatei: gswin64c.exe
          // AP1:           Ghostscript-Parameter ('-dNOPAUSE -dDOPDFMARKS -dBATCH -sDEVICE=pdfwrite')
          // Ziel:          Name und Verzeichnis der Zieldatei
          // AP3:           Welche Datei(en) sollen in PDF umgewandelt werden?
          // AP1_1:         ist der PDF-Level
          // AP1_2:         sind die dpi
          // AP1_3:         sind die 'distiller parameters'
          // AP1_4:         Specify the -dPDFA option: PDF/A-1b, -dPDFA=2 for PDF/A-2b or -dPDFA=3 for PDF/A-3b
          // or -dPDFX=3 for PDF/X-3 or -dPDFX=4 for PDF/X-4a
          // AP1_5:         Schnelle Webanzeige
          // AP5:           sind die PDFmarks
          // -----------------------------------------------------------------------------
          Application.ProcessMessages;

          // PDFmarks -> Titel (Dateiname ohne Endung), Erstell- und Geändert-Datum
          if DokuInfo_Form.MetadatenCB.Checked = False then
          begin
            if DokuInfo_Form.TitelEdit.Text = '' then
              DokuInfo_Form.TitelEdit.Text :=
                ChangeFileExt(ExtractFileName(Ziel), '');

            if DokuInfo_Form.CreationDateEdit.Text = '' then
              DokuInfo_Form.CreationDateEdit.Text :=
                FormatDateTime('yyyymmddhhnnss', NowUTC);

            if DokuInfo_Form.ModDateEdit.Text = '' then
              DokuInfo_Form.ModDateEdit.Text :=
                FormatDateTime('yyyymmddhhnnss', NowUTC);
          end;

          // PDFmarks speichern...
          DokuInfo_Form.BitBtn1.Click;
          AP5 := ' "' + (ExtractFilePath(Application.ExeName) + 'pdfmarks"');
          Application.HandleMessage;

          // PDFmarks wieder löschen auf Standardeinträge
          if DokuInfo_Form.MetadatenCB.Checked = False then
            DokuInfo_Form.Clear.Click;
          // Variable Ziel zwischenspeichern
          Ziel3 := Ziel;

          // Wenn Erstellung Formatfolder angehakt...
          if Formatverz.Checked then
          begin
            // Verzeichnis erstellen der gewünschten Endung (z.B. \PDF)
            if System.SysUtils.ForceDirectories
              (Uppercase(ExtractFilePath(Ziel) + ExtractFileExtensionWithoutDot
              (Ziel))) then
              Ziel := (IncludeTrailingBackslash(ExtractFilePath(Ziel) +
                ExtractFileExtensionWithoutDot(Uppercase(Ziel)))) +
                ExtractFileName(Ziel);
          end
          else
            // Wenn Erstellung Formatfolder mit Datum angehakt...
            if Formatverz_Date.Checked then
            begin
              // Verzeichnis erstellen der gewünschten Endung (z.B. \PDF)
              if System.SysUtils.ForceDirectories
                (Uppercase(ExtractFilePath(Ziel) +
                ExtractFileExtensionWithoutDot(Ziel) + ' ' + DateToStr(Now)))
              then
                Ziel := (IncludeTrailingBackslash(ExtractFilePath(Ziel) +
                  ExtractFileExtensionWithoutDot(Uppercase(Ziel)) + ' ' +
                  DateToStr(Now))) + ExtractFileName(Ziel);
            end;
          // Wenn Erstellung Formatfolder only Datum angehakt...
          if Formatverz_OnlyDate.Checked then
          begin
            if System.SysUtils.ForceDirectories
              (Uppercase(ExtractFilePath(Ziel) + DateToStr(Now))) then
              Ziel := (IncludeTrailingBackslash(ExtractFilePath(Ziel) +
                DateToStr(Now))) + ExtractFileName(Ziel);
          end;

          // Wenn die Zieldatei schon vorhanden ist, dann umbenennen...
          begin
            repeat
              Ziel2 := ChangeFileExt(Ziel, '') + ExtractFileExt(Ziel);
              // Gibt es Ziel2, dann INC...
              if FileExists(Ziel2) then
              begin
                INC(j);
                Ziel2 := ChangeFileExt(Ziel, '') + '_' + IntToStr(j) +
                  ExtractFileExt(Ziel);
              end;
              // Wiederhole alles solange...
            until not FileExists(Ziel2);
            Ziel := Ziel2;
          end;

          // Für die Erstellung JPEG zu PDF
          AP3_1 := AP3;
          // IncludeTrailingBackslash zu Slash umwandeln
          for k := 1 to Length(AP3_1) do
          begin
            if AP3_1[k] = '\' then
              AP3_1[k] := '/';
          end;

          if (Einstellungen_Form.PDFA_CB.Checked or
            Einstellungen_Form.PDFX.Checked or Einstellungen_Form.PDFX4.Checked)
          then
            JV := ' -sOutputFile="' + Ziel + '" ' + AX + ' "' + ViewJPEG +
              '" -c "(' + AP3_1 +
              ') <</PageSize 2 index viewJPEGgetsize 2 array astore>> setpagedevice viewJPEG"'
          else
            JV := ' -sOutputFile="' + Ziel + '" "' + ViewJPEG + '" -c "(' +
              AP3_1 +
              ') <</PageSize 2 index viewJPEGgetsize 2 array astore>> setpagedevice viewJPEG"';

          // BMP/PNG/TIFF direkt mit PDFium und Windows-Grafikdecoder erstellen.
          if Einstellungen_Form.AuswahlRG.ItemIndex in [10, 12, 13] then
          begin
            Res := False;
            ImageSource := AP3;
            ImageTarget := Ziel;
            Memozeile := 'PDFium: ' + PdfQuoteArg(ImageSource) + ' -> ' + PdfQuoteArg(ImageTarget);
            PDFImageConversionActive := True;
            try
              PDFImageCreationOK := CreateImagePDF(ImageSource, ImageTarget,
                function(Done, Total: Integer): Boolean
                begin
                  if Total > 0 then ProgressBar1.Position := MulDiv(Done, 95, Total);
                  Application.ProcessMessages;
                  Result := not FAbbrechen;
                end);
            finally
              PDFImageConversionActive := False;
              AP3 := ImageSource;
              Ziel := ImageTarget;
            end;
            if not PDFImageCreationOK then
            begin
              AppendMemoText('Bildkonvertierung abgebrochen.');
              Break;
            end;
            // Die bisherige Creator-Angabe beibehalten, soweit ExifTool verfügbar ist.
            // Ohne diese optionale Metadatenangabe bleibt die erzeugte PDF gültig.
            if FileExists(ExifTool) then
            begin
              if not RunPdfTool(ExifTool, '-overwrite_original ' +
                PdfQuoteArg('-PDF:Creator=FreePDF64 (https://github.com/FreePDF64)') +
                ' ' + PdfQuoteArg(ImageTarget), CreatorResult) or
                (CreatorResult.ExitCode <> 0) then
                Memozeile := Memozeile + sLineBreak +
                  'Hinweis: Creator-Metadaten konnten nicht gesetzt werden.';
            end
            else
              Memozeile := Memozeile + sLineBreak +
                'Hinweis: Creator-Metadaten nicht gesetzt (ExifTool fehlt).';
          end;

          // PDF-Erstellung von 128-Bit PS/PDF
          if (Einstellungen_Form.AuswahlRG.ItemIndex = 0) then // 128-Bit PS/PDF
            Res := CreateProcess(NIL,
              PChar(Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_2 + AP1_1 +
              ' ' + '-sOutputFile="' + Ziel + '"' + AX + (Hochkommata + AP3 +
              Hochkommata + AP5)), NIL, NIL, True, CREATE_DEFAULT_ERROR_MODE or
              CREATE_NEW_CONSOLE or NORMAL_PRIORITY_CLASS, NIL, NIL,
              StartUp, Process)

            // PDF-Erstellung von JPEG zu PDF, PDF verkleinern nicht gewünscht
          else if (Einstellungen_Form.PDF_Shrink.Checked = False) and
            (Einstellungen_Form.AuswahlRG.ItemIndex = 11) then
            Res := CreateProcess(NIL,
              PChar(Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_1 + JV), NIL,
              NIL, True, CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
              NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process)

            // PDF-Erstellung von JPEG zu PDF, PDF verkleinern ist gewünscht
          else if Einstellungen_Form.PDF_Shrink.Checked and
            (Einstellungen_Form.AuswahlRG.ItemIndex = 11) then
            Res := CreateProcess(NIL, PChar(Ghostscript + ' ' + AP1 + JV), NIL,
              NIL, True, CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
              NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process)

            // Erstellung JPEG/TIFF
          else if (Einstellungen_Form.AuswahlRG.ItemIndex > 0) and
            (Einstellungen_Form.AuswahlRG.ItemIndex < 10) then
            Res := CreateProcess(NIL,
              PChar(Ghostscript + ' ' + AP1_4 + AP1 + ' ' + '-sOutputFile="' +
              Ziel + '"' + AX + (Hochkommata + AP3 + Hochkommata + AP5)), NIL,
              NIL, True, CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
              NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);

          if Res then
          // Warte auf Beendigung der PDF-Erstellung!
          begin
            repeat
              // Auf Process warten
              // ==================
              // The WaitForSingleObject function returns when one of the following occurs:
              // - The specified object is in the signaled state.
              // - The time-out interval elapses.
              //
              // time-out interval in milliseconds von 500 auf 1000 höher setzen!
              // oder besser: INFINITE
              //
              R := WaitForSingleObject(Process.hProcess, 200); // INFINITE);
              ProgressBar1.Position := ProgressBar1.Position + 5;
              GetExitCodeProcess(Process.hProcess, fExitCode);
              Application.ProcessMessages;

              // Abbruch auch während eines laufenden Ghostscript-Prozesses
              // sofort berücksichtigen. Der Prozess wird beendet und danach
              // werden seine Handles wie gewohnt geschlossen.
              if FAbbrechen then
              begin
                TerminateProcess(Process.hProcess, 1);
                WaitForSingleObject(Process.hProcess, INFINITE);
                R := WAIT_OBJECT_0;
              end;
            until R <> WAIT_TIMEOUT;
            CloseHandle(Process.hThread);
            Process.hThread := 0;
            CloseHandle(Process.hProcess);
            Process.hProcess := 0;
            if FAbbrechen then
              Break;
            // FERTIG! Genug gewartet - Weiter gehts!!!
            // Dateianlage vorne/hinten anfügen - wenn gewünscht
            if (Dateianlage_Form.Datei1.Text <> '') or
              (Dateianlage_Form.Datei2.Text <> '') then
            begin
              if Dateianlage_Form.Datei1.Text <> '' then
                Datei_Vorne := Hochkommata + Dateianlage_Form.Datei1.Text +
                  Hochkommata
              else
                Datei_Vorne := '';
              if Dateianlage_Form.Datei2.Text <> '' then
                Datei_Hinten := Hochkommata + Dateianlage_Form.Datei2.Text +
                  Hochkommata
              else
                Datei_Hinten := '';
              Res := CreateProcess(NIL,
                PChar(Ghostscript + ' ' + AP1 + ' ' + '-sOutputFile="' + Ziel +
                '" ' + (Datei_Vorne + ' ' + Hochkommata + AP3 + Hochkommata +
                ' ' + Datei_Hinten + AP5)), NIL, NIL, True,
                CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
                NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
              if Res then
              begin
                repeat
                  R := WaitForSingleObject(Process.hProcess, 200);
                  ProgressBar1.Position := ProgressBar1.Position + 5;
                  GetExitCodeProcess(Process.hProcess, fExitCode);
                  Application.ProcessMessages;

                  // Abbruch auch während eines laufenden Prozesses
                  // sofort durchführen.
                  if FAbbrechen then
                  begin
                    TerminateProcess(Process.hProcess, 1);
                    WaitForSingleObject(Process.hProcess, INFINITE);
                    R := WAIT_OBJECT_0;
                  end;
                until R <> WAIT_TIMEOUT;
                CloseHandle(Process.hThread);
                Process.hThread := 0;
                CloseHandle(Process.hProcess);
                Process.hProcess := 0;
                if FAbbrechen then
                  Break;
              end;
              Application.ProcessMessages;
            end;

            // ========= PDF-Erstellung von PDF zu PDF/JPEG zu PDF, PDF verkleinern ist gewünscht ======
            if Einstellungen_Form.PDF_Shrink.Checked then
            begin
              // Nun die Erstellung von PDF zu PS
              Res := CreateProcess(NIL,
                PChar(Ghostscript +
                ' -dNOPAUSE -dBATCH -dSAFER -sDEVICE=ps2write -sOutputFile="' +
                Ziel + '.ps' + '" ' + (Hochkommata + Ziel + Hochkommata)), NIL,
                NIL, True, CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
                NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
              if Res then
              begin
                repeat
                  R := WaitForSingleObject(Process.hProcess, 200);
                  ProgressBar1.Position := ProgressBar1.Position + 5;
                  GetExitCodeProcess(Process.hProcess, fExitCode);
                  Application.ProcessMessages;

                  // Abbruch auch während eines laufenden Prozesses
                  // sofort durchführen.
                  if FAbbrechen then
                  begin
                    TerminateProcess(Process.hProcess, 1);
                    WaitForSingleObject(Process.hProcess, INFINITE);
                    R := WAIT_OBJECT_0;
                  end;
                until R <> WAIT_TIMEOUT;
                CloseHandle(Process.hThread);
                Process.hThread := 0;
                CloseHandle(Process.hProcess);
                Process.hProcess := 0;
                if FAbbrechen then
                  Break;
              end;
              Application.ProcessMessages;
              // Nun die Erstellung wieder zurück von PS zu PDF
              Res := CreateProcess(NIL,
                PChar(Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_2 + AP1_1 +
                ' ' + '-sOutputFile="' + ExtractFilePath(Ziel) + 'K_'
                + ExtractFileName(Ziel) + '"' + AX + (Hochkommata + Ziel + '.ps'
                + Hochkommata + AP5)), NIL, NIL, True,
                CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
                NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
              if Res then
              begin
                repeat
                  R := WaitForSingleObject(Process.hProcess, 200);
                  ProgressBar1.Position := ProgressBar1.Position + 5;
                  GetExitCodeProcess(Process.hProcess, fExitCode);
                  Application.ProcessMessages;

                  // Abbruch auch während eines laufenden Prozesses
                  // sofort durchführen.
                  if FAbbrechen then
                  begin
                    TerminateProcess(Process.hProcess, 1);
                    WaitForSingleObject(Process.hProcess, INFINITE);
                    R := WAIT_OBJECT_0;
                  end;
                until R <> WAIT_TIMEOUT;
                CloseHandle(Process.hThread);
                Process.hThread := 0;
                CloseHandle(Process.hProcess);
                Process.hProcess := 0;
                if FAbbrechen then
                  Break;
              end;
              Application.ProcessMessages;
              // Löschen der .ps-Datei des Zwischenerstellschritts
              if not DeleteFile(Ziel + '.ps') then
              begin
                if Einstellungen_Form.SystemklangCB.Checked then
                  PlaySoundFile(ExtractFilePath(Application.ExeName) +
                    'sounds\alert.wav');
                ShowMessage(SysErrorMessage(GetLastError));
              end;
            end;

            if Einstellungen_Form.PDF_Shrink2.Checked then
            begin
              if not Einstellungen_Form.Shrink2CB.Checked then
              begin
                QPDF_ExtractFile := 'K_' + ExtractFileName(Ziel);
                QPDF_Zeile := (QPDF + ' --optimize-images --object-streams=generate --compression-level=9 --recompress-flate "'
                               + Ziel + '" "' + ExtractFilePath(Ziel) + QPDF_ExtractFile + Hochkommata);
              end else
              begin
                QPDF_Zeile := (QPDF + ' --replace-input --optimize-images --object-streams=generate --compression-level=9 --recompress-flate "'
                               + Ziel + Hochkommata);
              end;
              Res := CreateProcess(NIL, PChar(QPDF_Zeile), NIL, NIL, True,
                CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
                NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
              if Res then
              begin
                repeat
                  R := WaitForSingleObject(Process.hProcess, 200);
                  ProgressBar1.Position := ProgressBar1.Position + 5;
                  GetExitCodeProcess(Process.hProcess, fExitCode);
                  Application.ProcessMessages;

                  // Abbruch auch während eines laufenden Prozesses
                  // sofort durchführen.
                  if FAbbrechen then
                  begin
                    TerminateProcess(Process.hProcess, 1);
                    WaitForSingleObject(Process.hProcess, INFINITE);
                    R := WAIT_OBJECT_0;
                  end;
                until R <> WAIT_TIMEOUT;
                CloseHandle(Process.hThread);
                Process.hThread := 0;
                CloseHandle(Process.hProcess);
                Process.hProcess := 0;
                if FAbbrechen then
                  Break;
              end;
              Application.ProcessMessages;
            end;

            // =================================================================
            // Nun die 128-Bit RC4 PDF-Erstellung, wenn gewünscht... ===========
            if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
              ((Encrypt_Form.BerechtigungCB.Checked = True) or
              (Encrypt_Form.KennwortCB.Checked = True)) then
            begin
              PZiel := ExtractFilePath(Ziel);
              NZiel := ExtractFileName(Ziel);
              QPDFZiel := (PZiel + 'QPDF_' + NZiel);

              QPDF_Zeile :=
                (QPDF + ' --allow-weak-crypto --encrypt --user-password="' +
                Encrypt_Form.KennwortE.Text + '" --owner-password="' +
                Encrypt_Form.BerechtigungE.Text + '" --bits=128' +
                DokuSicherheit + ' -- "' + Ziel + '" "' + QPDFZiel + '"');

              Res := CreateProcess(NIL, PChar(QPDF_Zeile), NIL, NIL, True,
                CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
                NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
              if Res then
              begin
                repeat
                  R := WaitForSingleObject(Process.hProcess, 200); // INFINITE);
                  ProgressBar1.Position := ProgressBar1.Position + 5;
                  GetExitCodeProcess(Process.hProcess, fExitCode);


                  Application.ProcessMessages;


                  // Abbruch auch während eines laufenden Prozesses sofort durchführen.

                  if FAbbrechen then

                  begin

                    TerminateProcess(Process.hProcess, 1);

                    WaitForSingleObject(Process.hProcess, INFINITE);

                    R := WAIT_OBJECT_0;

                  end;

                until R <> WAIT_TIMEOUT;
                CloseHandle(Process.hThread);
                Process.hThread := 0;
                CloseHandle(Process.hProcess);
                Process.hProcess := 0;
                if FAbbrechen then
                  Break;
              end;
              if FileExists(Ziel) then
                DeleteFile(Ziel);

              if not RenameFile(QPDFZiel, PZiel + NZiel) then
              begin
                if Einstellungen_Form.SystemklangCB.Checked then
                  PlaySoundFile(ExtractFilePath(Application.ExeName) +
                    'sounds\alert.wav');
                ShowMessage('Error renaming file!');
              end
            end
            else
              // .. bis hierhin ==================================================
              // =================================================================
              // Nun die 128-Bit AES PDF-Erstellung, wenn gewünscht... ===========
              if (Encrypt_Form.EncryptCombo.ItemIndex = 1) and
                ((Encrypt_Form.BerechtigungCB.Checked = True) or
                (Encrypt_Form.KennwortCB.Checked = True)) then
              begin
                PZiel := ExtractFilePath(Ziel);
                NZiel := ExtractFileName(Ziel);
                QPDFZiel := (PZiel + 'QPDF_' + NZiel);

                QPDF_Zeile := (QPDF + ' --encrypt --user-password="' +
                  Encrypt_Form.KennwortE.Text + '" --owner-password="' +
                  Encrypt_Form.BerechtigungE.Text + '" --bits=128 --use-aes=y' +
                  DokuSicherheit + ' -- "' + Ziel + '" "' + QPDFZiel + '"');

                Res := CreateProcess(NIL, PChar(QPDF_Zeile), NIL, NIL, True,
                  CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
                  NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
                if Res then
                begin
                  repeat
                    R := WaitForSingleObject(Process.hProcess, 200);
                    // INFINITE);
                    ProgressBar1.Position := ProgressBar1.Position + 5;
                    GetExitCodeProcess(Process.hProcess, fExitCode);


                    Application.ProcessMessages;


                    // Abbruch auch während eines laufenden Prozesses sofort durchführen.

                    if FAbbrechen then

                    begin

                      TerminateProcess(Process.hProcess, 1);

                      WaitForSingleObject(Process.hProcess, INFINITE);

                      R := WAIT_OBJECT_0;

                    end;

                  until R <> WAIT_TIMEOUT;
                  CloseHandle(Process.hThread);
                  Process.hThread := 0;
                  CloseHandle(Process.hProcess);
                  Process.hProcess := 0;
                  if FAbbrechen then
                    Break;
                end;
                if FileExists(Ziel) then
                  DeleteFile(Ziel);

                if not RenameFile(QPDFZiel, PZiel + NZiel) then
                begin
                  if Einstellungen_Form.SystemklangCB.Checked then
                    PlaySoundFile(ExtractFilePath(Application.ExeName) +
                      'sounds\alert.wav');
                  ShowMessage('Error renaming file!');
                end
              end
              else
                // .. bis hierhin ==================================================
                // =================================================================
                // Nun die 256-Bit AES PDF-Erstellung, wenn gewünscht... ===========
                if (Encrypt_Form.EncryptCombo.ItemIndex = 2) and
                  ((Encrypt_Form.BerechtigungCB.Checked = True) or
                  (Encrypt_Form.KennwortCB.Checked = True)) then
                begin
                  PZiel := ExtractFilePath(Ziel);
                  NZiel := ExtractFileName(Ziel);
                  QPDFZiel := (PZiel + 'QPDF_' + NZiel);
                  QPDF_Zeile := (QPDF + ' --encrypt --user-password="' +
                    Encrypt_Form.KennwortE.Text + '" --owner-password="' +
                    Encrypt_Form.BerechtigungE.Text + '" --bits=256' +
                    DokuSicherheit + ' --allow-insecure -- "' + Ziel + '" "' +
                    QPDFZiel + '"');

                  Res := CreateProcess(NIL, PChar(QPDF_Zeile), NIL, NIL, True,
                    CREATE_DEFAULT_ERROR_MODE or CREATE_NEW_CONSOLE or
                    NORMAL_PRIORITY_CLASS, NIL, NIL, StartUp, Process);
                  if Res then
                  begin
                    repeat
                      R := WaitForSingleObject(Process.hProcess, 200);
                      // INFINITE);
                      ProgressBar1.Position := ProgressBar1.Position + 5;
                      GetExitCodeProcess(Process.hProcess, fExitCode);


                      Application.ProcessMessages;


                      // Abbruch auch während eines laufenden Prozesses sofort durchführen.

                      if FAbbrechen then

                      begin

                        TerminateProcess(Process.hProcess, 1);

                        WaitForSingleObject(Process.hProcess, INFINITE);

                        R := WAIT_OBJECT_0;

                      end;

                    until R <> WAIT_TIMEOUT;
                    CloseHandle(Process.hThread);
                    Process.hThread := 0;
                    CloseHandle(Process.hProcess);
                    Process.hProcess := 0;
                    if FAbbrechen then
                      Break;
                  end;
                  if FileExists(Ziel) then
                    DeleteFile(Ziel);

                  if not RenameFile(QPDFZiel, PZiel + NZiel) then
                  begin
                    if Einstellungen_Form.SystemklangCB.Checked then
                      PlaySoundFile(ExtractFilePath(Application.ExeName) +
                        'sounds\alert.wav');
                    ShowMessage('Error renaming file!');
                  end;
                end;
            // .. bis hierhin ==================================================

          end;

          // Memo füllen...
          if (Einstellungen_Form.PDF_Shrink.Enabled and Einstellungen_Form.PDF_Shrink.Checked) or
             (Einstellungen_Form.PDF_Shrink2.Enabled and Einstellungen_Form.PDF_Shrink2.Checked) then
          begin
            AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_2 + AP1_1 + ' ' +
                                '-sOutputFile="' + ExtractFilePath(Ziel) + 'K_' + ExtractFileName(Ziel) + '"' +
                                AX + (Hochkommata + Ziel + '.ps"' + AP5 + ' ')));
            if Einstellungen_Form.PDF_Shrink2.Enabled and
              Einstellungen_Form.PDF_Shrink2.Checked then
            begin
              if not Einstellungen_Form.Shrink2CB.Checked then
              begin
                QPDF_ExtractFile := 'K_' + ExtractFileName(Ziel);
                AppendMemoText((QPDF + ' --optimize-images --object-streams=generate --compression-level=9 --recompress-flate "' + Ziel +
                                    '" "' + ExtractFilePath(Ziel) + QPDF_ExtractFile + Hochkommata));
              end else
                AppendMemoText((QPDF + ' --replace-input --optimize-images --object-streams=generate --compression-level=9 --recompress-flate "' +
                                    Ziel + Hochkommata));
            end
          end
          else
          begin
            if (Einstellungen_Form.AuswahlRG.ItemIndex = 0) then
            // Auswahl ist PDF
            begin
              if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
                ((Encrypt_Form.BerechtigungCB.Checked = True) or
                (Encrypt_Form.KennwortCB.Checked = True)) then // 128 RC4 ?
              begin
                AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_2 + AP1_1 + ' '
                  + '-sOutputFile="' + Ziel + '"' + AX +
                  (Hochkommata + AP3 + Hochkommata + AP5 + #13)));
                Zielanz := Ziel;
                AppendMemoText((QPDF + ' --allow-weak-crypto --encrypt --user-password="' +
                  Versch5 + '" --owner-password="' + Versch3 + '" --bits=128' +
                  DokuSicherheit + ' -- "' + Ziel + '" "' + Ziel +
                  '" <- 128-Bit RC4'));
              end
              else if (Encrypt_Form.EncryptCombo.ItemIndex = 1) and
                ((Encrypt_Form.BerechtigungCB.Checked = True) or
                (Encrypt_Form.KennwortCB.Checked = True)) then // 128 AES ?
              begin
                AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_2 + AP1_1 + ' '
                  + '-sOutputFile="' + Ziel + '"' + AX +
                  (Hochkommata + AP3 + Hochkommata + AP5 + #13)));
                Zielanz := Ziel;
                AppendMemoText((QPDF + ' --encrypt --user-password="' + Versch5 +
                  '" --owner-password="' + Versch3 + '" --bits=128 --use-aes=y'
                  + DokuSicherheit + ' -- "' + Ziel + '" "' + Ziel +
                  '" <- 128-Bit AES'));
              end
              else if (Encrypt_Form.EncryptCombo.ItemIndex = 2) and
                ((Encrypt_Form.BerechtigungCB.Checked = True) or
                (Encrypt_Form.KennwortCB.Checked = True)) then // 256 AES ?
              begin
                AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_2 + AP1_1 + ' '
                  + '-sOutputFile="' + Ziel + '"' + AX +
                  (Hochkommata + AP3 + Hochkommata + AP5 + #13)));
                Zielanz := Ziel;
                AppendMemoText((QPDF + ' --encrypt --user-password="' + Versch5 +
                  '" --owner-password="' + Versch3 + '" --bits=256' +
                  DokuSicherheit + ' --allow-insecure -- "' + Ziel + '" "' +
                  Ziel + '" <- 256-Bit AES'));
              end
              else if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
                ((Encrypt_Form.BerechtigungCB.Checked) or
                (Encrypt_Form.KennwortCB.Checked = True)) then // 128 AES ?
              begin
                AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_2 + AP1_1 + ' '
                  + '-sOutputFile="' + Ziel + '"' + AX +
                  (Hochkommata + AP3 + Hochkommata + AP5 +
                  ' <- 128-Bit RC4' + #13)));
                Zielanz := Ziel;
              end
              else
              begin
                AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_2 + AP1_1 + ' '
                  + '-sOutputFile="' + Ziel + '"' + AX +
                  (Hochkommata + AP3 + Hochkommata + AP5 + #13)));
                Zielanz := Ziel;
              end;
              // Dateianlage vorne/hinten angefügt
              if Dateianlage_Form.Datei1.Text <> '' then
                AppendMemoText('Datei vorne angefügt:  '
                  + Dateianlage_Form.Datei1.Text + #13);
              if Dateianlage_Form.Datei2.Text <> '' then
                AppendMemoText('Datei hinten angefügt: '
                  + Dateianlage_Form.Datei2.Text);
            end
            else if Einstellungen_Form.AuswahlRG.ItemIndex = 11 then
            // JPEG zu PDF
            begin
              AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + AP1_3 + AP1_1 + JV));
              Zielanz := Ziel;
            end
            else
              // BMP/PNG/TIFF zu PDF
              if Einstellungen_Form.AuswahlRG.ItemIndex in [10, 12, 13] then
                Memo1.Lines.Text := Memozeile
              else
              begin
                if (Einstellungen_Form.AuswahlRG.ItemIndex > 0) and
                  (Einstellungen_Form.AuswahlRG.ItemIndex < 10) then
                  // Auswahl ist PS, TXT, BMP, JPG, PNG, TIFF
                  AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + ' ' + '-sOutputFile="' +
                    Ziel + '"' + AX + (Hochkommata + AP3 + Hochkommata + #13)))
                else
                  AppendMemoText((Ghostscript + ' ' + AP1_4 + AP1 + ' ' + '-sOutputFile="' +
                    Ziel + '"' + AX + (Hochkommata + AP3 + Hochkommata +
                    AP5 + #13)));
              end;
          end;

          // Logdatei (FreePDF64Log.txt) öffnen/beschreiben etc.
          if (FreePDF64_Form.Logdatei.Checked) then
          begin
            AssignFile(F, PChar(ExtractFilePath(Application.ExeName) +
              'FreePDF64Log.txt'));
            try
              Append(F);
            except
              Rewrite(F)
            end;
            if Einstellungen_Form.PDF_Shrink2.Enabled and
              Einstellungen_Form.PDF_Shrink2.Checked then
            begin
              QPDF_ExtractFile := 'K_' + ExtractFileName(Ziel);
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' =======> FORMATAUSWAHL: Erstellte PDF zu PDF - komprimiert'));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -              Befehle: ' + Ghostscript + ' ' + AP1_4 + AP1 +
                      AP1_3 + AP1_2 + AP1_1));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -           Quelldatei: ' + AP3));
              Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -           Dateigröße: ' + FormatByteString(MyFileSize(AP3))));

              if not Einstellungen_Form.Shrink2CB.Checked then
              begin
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -            Zieldatei: ' + Ziel));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -           Dateigröße: ' + FormatByteString(MyFileSize(Ziel))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -              Befehle: ' +
                                (QPDF + ' --optimize-images --object-streams=generate --compression-level=9 --recompress-flate "' + Ziel +
                                 '" ' + '"' + ExtractFilePath(Ziel) + QPDF_ExtractFile + Hochkommata)));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -            Zieldatei: ' + ExtractFilePath(Ziel) +
                           QPDF_ExtractFile));

                Komprimierung := (FileSizePercent(ExtractFilePath(Ziel) + QPDF_ExtractFile, AP3));
                Komprimierung := 100 - Komprimierung;
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(ExtractFilePath(Ziel) + QPDF_ExtractFile))) + ' (um ' + IntToStr(Komprimierung) +
                                   '% komprimiert vom Original)');
              end else
              begin
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -              Befehle: ' +
                                (QPDF + ' --replace-input --optimize-images --object-streams=generate --compression-level=9 --recompress-flate --recompress-flate "' +
                                 Ziel + Hochkommata)));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -            Zieldatei: ' + Ziel));

                Komprimierung := (FileSizePercent(Ziel, AP3));
                Komprimierung := 100 - Komprimierung;
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))) + ' (um ' + IntToStr(Komprimierung) +
                                   '% komprimiert vom Original)');
              end;
            end else
            begin
              Buttontext := StringReplace(FormatBtn.Caption, 'Formatauswahl:', '', [rfReplaceAll]);
              if Einstellungen_Form.PDF_Shrink.Enabled and
                Einstellungen_Form.PDF_Shrink.Checked then
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' =======> FORMATAUSWAHL: Erstellte PDF zu PDF ' + '- komprimiert')
                  ) // PS/PDF/JPEG zu PDF/JPEG/TIFF'
              else
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' =======> FORMATAUSWAHL:' + Buttontext));
              // PS/PDF/JPEG zu PDF/JPEG/TIFF'

              if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
                ((Encrypt_Form.BerechtigungCB.Checked = True) or
                (Encrypt_Form.KennwortCB.Checked = True)) then // 128 RC4
              begin
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -              Befehle: ' + Ghostscript + ' ' + AP1_4 + AP1
                  + AP1_3 + AP1_2 + AP1_1));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Quelldatei: ' + AP3));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(AP3))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -            Zieldatei: ' + Ziel));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -              Befehle: ' +
                  (QPDF + ' --allow-weak-crypto --encrypt --user-password="' +
                  Versch5 + '" --owner-password="' + Versch3 + '" --bits=128' +
                  DokuSicherheit + ' -- "' + Ziel + '" "' + Ziel + '"')));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Quelldatei: ' + Ziel));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -            Zieldatei: ' + Ziel + ' <- 128-Bit RC4'));

                Komprimierung := (FileSizePercent(Ziel, AP3));
                Komprimierung := 100 - Komprimierung;
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -           Dateigröße: ' +
                        FormatByteString(MyFileSize(Ziel))) + ' (um ' +
                        IntToStr(Komprimierung) + '% komprimiert vom Original)');
              end;

              if (Encrypt_Form.EncryptCombo.ItemIndex = 1) and
                ((Encrypt_Form.BerechtigungCB.Checked = True) or
                (Encrypt_Form.KennwortCB.Checked = True)) then // 128 AES
              begin
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -              Befehle: ' + Ghostscript + ' ' + AP1_4 + AP1
                  + AP1_3 + AP1_2 + AP1_1));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Quelldatei: ' + AP3));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(AP3))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -            Zieldatei: ' + Ziel));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -              Befehle: ' +
                  (QPDF + ' --encrypt --user-password="' + Versch5 +
                  '" --owner-password="' + Versch3 + '" --bits=128 --use-aes=y'
                  + DokuSicherheit + ' -- "' + Ziel + '" "' + Ziel + '"')));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Quelldatei: ' + Ziel));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -            Zieldatei: ' + Ziel + ' <- 128-Bit AES'));

                Komprimierung :=
                  (FileSizePercent(Ziel, AP3));
                Komprimierung := 100 - Komprimierung;
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))) + ' (um ' +
                  IntToStr(Komprimierung) + '% komprimiert vom Original)');
              end;

              if (Encrypt_Form.EncryptCombo.ItemIndex = 2) and
                ((Encrypt_Form.BerechtigungCB.Checked = True) or
                (Encrypt_Form.KennwortCB.Checked = True)) then // 256 AES
              begin
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -              Befehle: ' + Ghostscript + ' ' + AP1_4 + AP1
                  + AP1_3 + AP1_2 + AP1_1));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Quelldatei: ' + AP3));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(AP3))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -            Zieldatei: ' + Ziel));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -              Befehle: ' +
                  (QPDF + ' --encrypt --user-password="' + Versch5 +
                  '" --owner-password="' + Versch3 + '" --bits=256' +
                  DokuSicherheit + ' --allow-insecure -- "' + Ziel + '" "' +
                  Ziel + '"')));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Quelldatei: ' + Ziel));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))));
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -            Zieldatei: ' + Ziel + ' <- 256-Bit AES'));

                Komprimierung :=
                  (FileSizePercent(Ziel, AP3));
                Komprimierung := 100 - Komprimierung;
                Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                  ' -           Dateigröße: ' +
                  FormatByteString(MyFileSize(Ziel))) +
                  ' (keine Komprimierung)');
              end;

              if ((Encrypt_Form.BerechtigungCB.Checked = False) and
                (Encrypt_Form.KennwortCB.Checked = False)) then
              begin
                if (Einstellungen_Form.AuswahlRG.ItemIndex = 0) then // PDF
                begin
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -              Befehle: ' + Ghostscript + ' ' + AP1_4 +
                    AP1 + AP1_3 + AP1_2 + AP1_1));
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -           Quelldatei: ' + AP3));
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -           Dateigröße: ' +
                    FormatByteString(MyFileSize(AP3))));
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -            Zieldatei: ' + Ziel));
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -           Dateigröße: ' +
                    FormatByteString(MyFileSize(Ziel))));

                  if Einstellungen_Form.PDF_Shrink.Enabled and
                    Einstellungen_Form.PDF_Shrink.Checked then
                  begin
                    if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
                      (Encrypt_Form.BerechtigungCB.Checked or
                      Encrypt_Form.KennwortCB.Checked) then // 128 RC4
                      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                        Now) + ' -            Zieldatei: ' +
                        ExtractFilePath(Ziel) + 'K_' +
                        ExtractFileName(Ziel) + ' <- 128-Bit RC4'))
                    else
                      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                        Now) + ' -            Zieldatei: ' +
                        ExtractFilePath(Ziel) + 'K_' +
                        ExtractFileName(Ziel)))
                  end
                  else if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
                    (Encrypt_Form.BerechtigungCB.Checked or
                    Encrypt_Form.KennwortCB.Checked) then // 128 RC4
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -            Zieldatei: ' + Ziel +
                      ' <- 128-Bit RC4'));

                  if Einstellungen_Form.PDF_Shrink.Enabled and
                    Einstellungen_Form.PDF_Shrink.Checked then
                  begin
                    Komprimierung :=
                      (FileSizePercent(ExtractFilePath(Ziel) + 'K_'
                      + ExtractFileName(Ziel), AP3));
                    Komprimierung := 100 - Komprimierung;
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -           Dateigröße: ' +
                      FormatByteString(MyFileSize(ExtractFilePath(Ziel) +
                      'K_' + ExtractFileName(Ziel)))) + ' (um ' +
                      IntToStr(Komprimierung) + '% komprimiert vom Original)');
                  end;

                  // Dateianlage vorne/hinten angefügt
                  if Dateianlage_Form.Datei1.Text <> '' then
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -  Datei vorne anfügen: ' +
                      IncludeTrailingBackslash(ExtractFilePath
                      (Dateianlage_Form.Datei1.Text)) +
                      ExtractFileName(Dateianlage_Form.Datei1.Text)));
                  if Dateianlage_Form.Datei2.Text <> '' then
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' - Datei hinten anfügen: ' +
                      IncludeTrailingBackslash(ExtractFilePath
                      (Dateianlage_Form.Datei2.Text)) +
                      ExtractFileName(Dateianlage_Form.Datei2.Text)));

                end
                else if Einstellungen_Form.AuswahlRG.ItemIndex = 11 then // PDF
                begin
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -              Befehle: ' + Ghostscript + ' ' + AP1_4 +
                    AP1 + AP1_3 + AP1_1 + JV));
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -           Quelldatei: ' + AP3));
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -           Dateigröße: ' +
                    FormatByteString(MyFileSize(AP3))));
                  if (Encrypt_Form.EncryptCombo.ItemIndex = 0) and
                    (Encrypt_Form.BerechtigungCB.Checked or
                    Encrypt_Form.KennwortCB.Checked) then // 128 RC4
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -            Zieldatei: ' + Ziel +
                      ' <- 128-Bit RC4'))
                  else
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -            Zieldatei: ' + Ziel));
                  Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) +
                    ' -           Dateigröße: ' +
                    FormatByteString(MyFileSize(Ziel))));

                  if (Einstellungen_Form.PDF_Shrink.Checked = True) then
                  begin
                    Komprimierung := (FileSizePercent(ExtractFilePath(Ziel) + 'K_' + ExtractFileName(Ziel), AP3));
                    Komprimierung := 100 - Komprimierung;
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -            Zieldatei: ' + ExtractFilePath(Ziel) +
                                     'K_' + ExtractFileName(Ziel)));
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss', Now) + ' -           Dateigröße: ' +
                                     FormatByteString(MyFileSize(ExtractFilePath(Ziel) + 'K_' + ExtractFileName(Ziel)))) + ' (um ' +
                                     IntToStr(Komprimierung) + '% komprimiert vom Original)');
                  end;

                end
                else
                  // PS/DOCX/TXT/TIFF
                  if Einstellungen_Form.AuswahlRG.ItemIndex in [1, 2, 3, 7, 8, 9] then
                  begin
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -              Befehle: ' + Ghostscript + ' ' +
                      AP1_4 + AP1));
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -           Quelldatei: ' + AP3));
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -           Dateigröße: ' +
                      FormatByteString(MyFileSize(AP3))));
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -            Zieldatei: ' + Ziel));
                    Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                      Now) + ' -           Dateigröße: ' +
                      FormatByteString(MyFileSize(Ziel))));
                  end
                  else
                    // BMP, JPEG, PNG
                    if Einstellungen_Form.AuswahlRG.ItemIndex in [4, 5, 6] then
                    begin
                      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                        Now) + ' -              Befehle: ' + Ghostscript + ' ' +
                        AP1_4 + AP1));
                      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                        Now) + ' -           Quelldatei: ' + AP3));
                      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                        Now) + ' -           Dateigröße: ' +
                        FormatByteString(MyFileSize(AP3))));
                      Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                        Now) + ' -            Zieldatei: ' + Ziel));
                    end
                    else
                      // BMP, JPEG, PNG, TIFF zu PDF
                      if Einstellungen_Form.AuswahlRG.ItemIndex in [10, 12, 13] then
                      begin
                        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                          Now) + ' -              Befehle: ' + Memozeile));
                        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                          Now) + ' -           Quelldatei: ' + AP3));
                        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                          Now) + ' -           Dateigröße: ' +
                          FormatByteString(MyFileSize(AP3))));
                        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                          Now) + ' -            Zieldatei: ' + Ziel));
                        Writeln(F, PChar(FormatDateTime('dd.mm.yyyy hh:mm:ss',
                          Now) + ' -           Dateigröße: ' +
                          FormatByteString(MyFileSize(Ziel))))
                      end;
              end;
            end;
            Closefile(F);
          end;
          // Ende von FreePDF64Log.txt

          // Dateieinträge der Dateianlage wieder löschen
          if Dateianlage_Form.DateianlageCB.Checked = False then
            Dateianlage_Form.Clear.Click;
          finally
            if InpHandle <> 0 then
            begin
              CloseHandle(InpHandle);
              InpHandle := 0;
            end;
            if OutpHandle <> 0 then
            begin
              CloseHandle(OutpHandle);
              OutpHandle := 0;
            end;
            StartUp.hStdInput := 0;
            StartUp.hStdOutput := 0;
            StartUp.hStdError := 0;
          end;
        end;
        // Erst nach abgeschlossener Erstellung und nur auf Wunsch anzeigen.
        // BMP/PNG/TIFF werden direkt mit PDFium erzeugt und benötigen
        // einen eigenen, erreichbaren Anzeigezweig.
        if Einstellungen_Form.AnzeigenCB.Checked and not FAbbrechen then
        begin
          if Einstellungen_Form.AuswahlRG.ItemIndex in [10, 12, 13] then
          begin
            if PDFImageCreationOK and FileExists(ImageTarget) and
              SameText(ExtractFileExt(ImageTarget), '.pdf') then
            begin
              OpenCreatedPDFInViewer(ImageTarget);
              CreatedPDFViewerRequested := True;
            end;
          end
          else if Einstellungen_Form.AuswahlRG.ItemIndex in [0, 11] then
          begin
            // Die endgültige PDF, gegebenenfalls die komprimierte Kopie,
            // anzeigen (nicht die Ausgabe einer zuvor verarbeiteten Datei).
            Zielanz := Ziel;
            if Einstellungen_Form.PDF_Shrink2.Enabled and
              Einstellungen_Form.PDF_Shrink2.Checked then
            begin
              if not Einstellungen_Form.Shrink2CB.Checked then
                Zielanz := ExtractFilePath(Ziel) + 'K_' + ExtractFileName(Ziel);
            end
            else if Einstellungen_Form.PDF_Shrink.Enabled and
              Einstellungen_Form.PDF_Shrink.Checked then
              Zielanz := ExtractFilePath(Ziel) + 'K_' + ExtractFileName(Ziel);

            // Bestehende AES-Anzeigelogik beibehalten.
            if (Encrypt_Form.EncryptCombo.ItemIndex = 1) and FileExists(Ziel) then
              Zielanz := Ziel;

            if FileExists(Zielanz) then
            begin
              OpenCreatedPDFInViewer(Zielanz);
              CreatedPDFViewerRequested := True;
            end;
          end
          else if Einstellungen_Form.AuswahlRG.ItemIndex in [1, 3] then // PS/TXT
          begin
            if Einstellungen_Form.Edit2.Text = '' then
              ShellExecute(Application.Handle, NIL, PChar('"' + Ziel + '"'),
                NIL, NIL, SW_SHOWNORMAL)
            else
              ShellExecute(Application.Handle, 'open', PChar(Einstellungen_Form.Edit2.Text),
                PChar('"' + Ziel + '"'), NIL, SW_SHOWNORMAL);
          end
          else if (Einstellungen_Form.AuswahlRG.ItemIndex > 6) and
            (Einstellungen_Form.AuswahlRG.ItemIndex < 10) then // TIFF
            ShellExecute(Application.Handle, NIL, PChar('"' + Ziel + '"'),
              NIL, NIL, SW_SHOWNORMAL);
        end;
        // Progressbar
        ProgressBar1.Position := 100;
        // Abbrechen-Taste gedrückt...
        if FAbbrechen = True then
        begin
          ProgressBar1.Position := 0;
          AbbrechenPn.BevelOuter := BvLowered;
          FAbbrechen := False;
          Break;
        end;
      end;
    end;
  except
    on E: Exception do
    begin
      if Process.hThread <> 0 then
      begin
        CloseHandle(Process.hThread);
        Process.hThread := 0;
      end;
      if Process.hProcess <> 0 then
      begin
        CloseHandle(Process.hProcess);
        Process.hProcess := 0;
      end;
      if InpHandle <> 0 then
      begin
        CloseHandle(InpHandle);
        InpHandle := 0;
      end;
      if OutpHandle <> 0 then
      begin
        CloseHandle(OutpHandle);
        OutpHandle := 0;
      end;
      // Wird im Falle eines Fehlers ausgeführt...
      ShowMessage(E.ClassName + ': ' + E.Message);
      if Einstellungen_Form.SystemklangCB.Checked then
        PlaySoundFile(ExtractFilePath(Application.ExeName) +
          'sounds\alert.wav');
    end;
  end;

  finally
    DeleteZipRoot(ZipRoot);
  end;

  UpdatePrinterStatus;

  if Einstellungen_Form.SystemklangCB.Checked then
    PlaySoundFile(ExtractFilePath(Application.ExeName) +
      'sounds\confirmation.wav');
  FAbbrechen := False;
  AbbrechenPn.Visible := False;
  AbbrechenPn.BevelOuter := BvRaised;

  SB_Left;
  SB_Right;

  // Variable Ziel wieder zurücksetzen
  if ZipSource then Ziel := z else Ziel := Ziel3;

  // Nach einer normalen manuellen Erstellung wieder ins
  // LMDShellList1 gehen. Bei der automatischen Überwachung darf
  // die aktuelle Benutzeransicht nicht verändert werden.
  if (not UeberwachungsAufruf) and (not ZipSource) and (not CreatedPDFViewerRequested) and
    FreePDF64_Form.Visible then
  begin
    LMDShellList1.SetFocus;
    keybd_event(VK_SPACE, MapVirtualKey(VK_SPACE, 0), KEYEVENTF_EXTENDEDKEY, 0);
    // SPACE drücken
  end;

  // Seiten wieder zurückstellen
  Seiten_Form.VonSE.Value := 0;
  Seiten_Form.BisSE.Value := 0;

  Ziel := ExtractFilePath(Ziel);
  z := Ziel;
  ProgressBar1.Position := 0;

  // Bei einer automatischen Überwachung keine Shell-Ansicht
  // aktualisieren oder umschalten.
  if not UeberwachungsAufruf then
  begin
    LMDShellList1.RefreshData;
    LMDShellList2.RefreshData;
  end;

  Überwachung_Erstellung := False;

  // Die PDF wurde bereits über OpenPDFPortable an den externen Viewer
  // übergeben. Der Launcher aktiviert bei einem Erststart das neue Fenster;
  // eine laufende Viewer-Instanz aktiviert sich nach der IPC-Übergabe selbst.
  // Deshalb ist hier keine Abhängigkeit von der alten Tab-Unit mehr nötig.
  if CreatedPDFViewerRequested then
    CreatedPDFViewerRequested := False;
end;

procedure ShowPDFVerknuepfungsDialog(SettingsGeoeffnet: Boolean);
var
  Dlg: TForm;
  Kopf: TPanel;
  Titel, Info, VorteileTitel, Vorteile,
  HinweisTitel, Hinweis: TLabel;
  BtnOK: TButton;
  PPI: Integer;
  W, H: Integer;

  function S(Value: Integer): Integer;
  begin
    Result := MulDiv(Value, PPI, 96);
  end;

begin
  Dlg := TForm.Create(nil);
  try
    Dlg.Caption := 'FreePDF64 - PDF-Verknüpfung';
    Dlg.BorderStyle := bsDialog;
    Dlg.BorderIcons := [biSystemMenu];
    Dlg.Position := poScreenCenter;
    Dlg.Scaled := True;
    Dlg.Font.Name := 'Segoe UI';
    Dlg.Font.Size := 10;
    Dlg.Color := clWindow;

    { DPI der aktuellen VCL-Umgebung ermitteln }
    Dlg.HandleNeeded;
    PPI := Dlg.CurrentPPI;
    if PPI <= 0 then
      PPI := 96;

    { Fenstergröße in logischen 96-DPI-Pixeln }
    W := S(660);
    H := S(460);

    Dlg.ClientWidth := W;
    Dlg.ClientHeight := H;

    { Blauer Kopfbereich }
    Kopf := TPanel.Create(Dlg);
    Kopf.Parent := Dlg;
    Kopf.SetBounds(0, 0, W, S(76));
    Kopf.Anchors := [akLeft, akTop, akRight];
    Kopf.BevelOuter := bvNone;
    Kopf.ParentBackground := False;
    Kopf.Color := $00B06020;
    Kopf.ParentFont := False;

    { Überschrift }
    Titel := TLabel.Create(Dlg);
    Titel.Parent := Kopf;
    Titel.SetBounds(S(24), S(18), W - S(48), S(42));
    Titel.AutoSize := False;
    Titel.ParentFont := False;
    Titel.Font.Name := 'Segoe UI';
    Titel.Font.Size := 16;
    Titel.Font.Style := [fsBold];
    Titel.Font.Color := clWhite;
    Titel.Transparent := True;
    Titel.Caption := 'PDF-Verknüpfung vorbereitet';

    { Einleitung }
    Info := TLabel.Create(Dlg);
    Info.Parent := Dlg;
    Info.SetBounds(S(24), S(96), W - S(48), S(36));
    Info.AutoSize := False;
    Info.WordWrap := True;
    Info.Caption :=
      'FreePDF64-Viewer (mit FreePDF64) wurde bei Windows als PDF-Anwendung registriert.';

    { Vorteile - Überschrift }
    VorteileTitel := TLabel.Create(Dlg);
    VorteileTitel.Parent := Dlg;
    VorteileTitel.SetBounds(
      S(24), S(150), W - S(48), S(24));
    VorteileTitel.AutoSize := False;
    VorteileTitel.Font.Style := [fsBold];
    VorteileTitel.Caption := 'Ihre Vorteile';

    { Vorteile - Beschreibung }
    Vorteile := TLabel.Create(Dlg);
    Vorteile.Parent := Dlg;
    Vorteile.SetBounds(
      S(24), S(178), W - S(48), S(104));
    Vorteile.AutoSize := False;
    Vorteile.WordWrap := True;
    Vorteile.Caption :=
      '- PDF-Dateien öffnen sich per Doppelklick im Explorer direkt ' +
      'im FreePDF64-PDF-Viewer.' + sLineBreak +
      '- Das Hauptprogramm können Sie weiterhin normal starten ' +
      'und parallel zum PDF-Viewer verwenden.';

    { Hinweis - Überschrift }
    HinweisTitel := TLabel.Create(Dlg);
    HinweisTitel.Parent := Dlg;
    HinweisTitel.SetBounds(
      S(24), S(292), W - S(48), S(24));
    HinweisTitel.AutoSize := False;
    HinweisTitel.Font.Style := [fsBold];

    { Hinweis - Beschreibung }
    Hinweis := TLabel.Create(Dlg);
    Hinweis.Parent := Dlg;
    Hinweis.SetBounds(
      S(24), S(320), W - S(48), S(88));
    Hinweis.AutoSize := False;
    Hinweis.WordWrap := True;

    if SettingsGeoeffnet then
    begin
      HinweisTitel.Caption := 'Noch ein Schritt';
      Hinweis.Caption :=
        'Wählen Sie in den geöffneten Windows-Einstellungen ' +
        'FreePDF64-Viewer (mit FreePDF64) als Standard-App für PDF-Dateien (.pdf) aus.' +
        sLineBreak +
        'Windows verlangt diese Bestätigung aus Sicherheitsgründen.';
    end
    else
    begin
      HinweisTitel.Caption := 'Standard-App manuell auswählen';
      Hinweis.Caption :=
        'Die Windows-Einstellungen konnten nicht automatisch ' +
        'geöffnet werden. Öffnen Sie Einstellungen > Apps > ' +
        'Standard-Apps und wählen Sie FreePDF64-Viewer (mit FreePDF64) für .pdf aus.';
    end;

    { OK-Schaltfläche }
    BtnOK := TButton.Create(Dlg);
    BtnOK.Parent := Dlg;
    BtnOK.Caption := 'OK';
    BtnOK.ModalResult := mrOk;
    BtnOK.SetBounds(
      W - S(120),
      H - S(42),
      S(96),
      S(30)
    );
    BtnOK.Anchors := [akRight, akBottom];
    BtnOK.Default := True;
    BtnOK.Cancel := True;

    Dlg.ActiveControl := BtnOK;
    Dlg.ShowModal;
  finally
    Dlg.Free;
  end;
end;

procedure TFreePDF64_Form.PDFVerknuepfungClick(Sender: TObject);
var
  Reg: TRegistry;
  ExePath, CommandLine: string;
  ProgId: string;
  RegisteredAppsPath: string;
  LegacyAppsPath: string;
begin
  ExePath := IncludeTrailingPathDelimiter(ExtractFilePath(Application.ExeName)) + 'FreePDF64ViewerPortable.exe';
  if not FileExists(ExePath) then
  begin
    MessageDlg('FreePDF64ViewerPortable.exe fehlt im Programmverzeichnis.', mtError, [mbOK], 0);
    Exit;
  end;
  ProgId := 'FreePDF64ViewerIntegrated.PDF';
  CommandLine := '"' + ExePath + '" "%1"';
  RegisteredAppsPath := 'Software\FreePDF64ViewerIntegrated\Capabilities';
  LegacyAppsPath := 'Software\FreePDF64\ViewerIntegration\Capabilities';

  if MessageDlg(
    'Möchten Sie FreePDF64 als Standardprogramm für PDF-Dateien einrichten?' +
    sLineBreak + sLineBreak +
    'Vorteile einer PDF-Verknüpfung:' + sLineBreak +
    '• PDF-Dateien lassen sich per Doppelklick im Windows-Explorer' +
    ' direkt mit dem FreePDF64-Viewer öffnen' + sLineBreak +
    '• Sie müssen FreePDF64 nicht vorher starten oder die PDF-Datei' +
    ' manuell auswählen' + sLineBreak +
    sLineBreak +
    'Wenn Sie auf Ja klicken, wird die bisherige Verknüpfungsfunktion' +
    ' gestartet. Die Auswahl als' + #13 +
    'Standard-App bestätigen Sie anschließend in den Windows-Einstellungen.' + sLineBreak +
    sLineBreak + 'Möchten Sie fortfahren?',
  mtInformation, [mbYes, mbNo], 0) <> mrYes then
    Exit;

  // Registrierung nur für den aktuellen Benutzer; keine Adminrechte nötig.
  Reg := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey := HKEY_CURRENT_USER;

    if Reg.OpenKey('Software\Classes\' + ProgId + '\DefaultIcon', True) then
    begin
      Reg.WriteString('', '"' + ExePath + '",0');
      Reg.CloseKey;
    end;

    if Reg.OpenKey('Software\Classes\' + ProgId + '\shell\open\command', True) then
    begin
      Reg.WriteString('', CommandLine);
      Reg.CloseKey;
    end;

    // Keine gemeinsame Applications\EXE-Registrierung: Beide Viewer haben denselben EXE-Namen.
    if Reg.OpenKey('Software\Classes\' + ProgId, True) then
    begin
      Reg.WriteString('', 'FreePDF64-Viewer (mit FreePDF64) PDF-Dokument');
      Reg.WriteString('FriendlyTypeName', 'FreePDF64-Viewer (mit FreePDF64)');
      Reg.WriteString('ApplicationName', 'FreePDF64-Viewer (mit FreePDF64)');
      Reg.CloseKey;
    end;

    if Reg.OpenKey('Software\Classes\' + ProgId + '\shell\open', True) then
    begin
      Reg.WriteString('FriendlyAppName', 'FreePDF64-Viewer (mit FreePDF64)');
      Reg.CloseKey;
    end;

    // Die ProgID als auswählbare Anwendung für .pdf bekannt machen.
    if Reg.OpenKey('Software\Classes\.pdf\OpenWithProgids', True) then
    begin
      Reg.WriteString(ProgId, '');
      Reg.CloseKey;
    end;

    if Reg.OpenKey(RegisteredAppsPath, True) then
    begin
      Reg.WriteString('ApplicationName', 'FreePDF64-Viewer (mit FreePDF64)');
      Reg.WriteString('ApplicationDescription', 'PDF-Dateien mit FreePDF64 anzeigen');
      Reg.WriteString('ApplicationIcon', ExePath + ',0');
      Reg.CloseKey;
    end;

    if Reg.OpenKey(RegisteredAppsPath + '\FileAssociations', True) then
    begin
      Reg.WriteString('.pdf', ProgId);
      Reg.CloseKey;
    end;

    if Reg.OpenKey('Software\RegisteredApplications', True) then
    begin
      // Nur eine kanonische Anmeldung fuer den integrierten Viewer.
      // Vorherige Bezeichnungen ausschliesslich entfernen, wenn sie
      // nachweislich auf eine unserer integrierten Capabilities zeigen.
      if Reg.ValueExists('FreePDF64-Viewer Integrated') and
         SameText(Reg.ReadString('FreePDF64-Viewer Integrated'), RegisteredAppsPath) then
        Reg.DeleteValue('FreePDF64-Viewer Integrated');

      if Reg.ValueExists('FreePDF64-Viewer (mit FreePDF64)') and
         SameText(Reg.ReadString('FreePDF64-Viewer (mit FreePDF64)'), LegacyAppsPath) then
        Reg.DeleteValue('FreePDF64-Viewer (mit FreePDF64)');

      Reg.WriteString('FreePDF64-Viewer (mit FreePDF64)', RegisteredAppsPath);
      Reg.CloseKey;
    end;
  finally
    Reg.Free;
  end;

  // Windows über die aktualisierte Anwendungsliste informieren.
  SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nil, nil);

  // Windows verlangt eine Bestätigung der Standard-App durch den Benutzer.
  if ShellExecute(Handle, 'open', 'ms-settings:defaultapps', nil, nil, SW_SHOWNORMAL) <= 32 then
    ShowPDFVerknuepfungsDialog(False)
  else
    ShowPDFVerknuepfungsDialog(True);
end;

procedure TFreePDF64_Form.FreePDF64Viewerffnen1Click(Sender: TObject);
begin
  OpenPortableViewer;
end;

end.

