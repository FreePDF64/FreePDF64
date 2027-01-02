unit Anleitung_Unit;
interface
uses Winapi.Windows, Winapi.RichEdit, Winapi.Messages, System.SysUtils, System.StrUtils, System.Classes, System.IniFiles, Vcl.Graphics, Vcl.Controls,
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, System.Types, uFreePDFOneDrive;
type
  // Nur im Hilfefenster: native RichEdit-Textanzeige mit drei kleinen
  // Symbolen an den Textpositionen der OneDrive-Erklaerungen.
  TOneDriveHelpRichEdit = class(TRichEdit)
  private
    FIconStates: set of TOneDriveState;
    FIconPositions: array[odsOnlineOnly..odsPinned] of Integer;
    procedure PaintOneDriveIcons(DC: HDC);
  protected
    procedure WndProc(var Message: TMessage); override;
  public
    procedure ClearOneDriveIcons;
    procedure LocateOneDriveIcons;
  end;

  TAnleitung_Form = class(TForm)
    Memo1: TMemo;
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FChapters, FContent: TStringList;
    FNav: TListBox;
    FText: TOneDriveHelpRichEdit;
    FSearch: TEdit;
    FSearching: Boolean;
    FLastQuery: string;
    FStatus: TLabel;
    FHitChapter, FHitPos: Integer;
    procedure SaveWindowSize(Sender: TObject; var Action: TCloseAction);
    procedure FocusSearchOnShow(Sender: TObject);
    procedure SelectChapter(Sender: TObject);
    procedure SearchChanged(Sender: TObject);
    procedure NextHit(Sender: TObject);
    procedure PrevHit(Sender: TObject);
    procedure FindHit(Direction: Integer);
    procedure RenderChapter(Index: Integer);
  public
    procedure PrepareForShow;
    destructor Destroy; override;
  end;
var Anleitung_Form: TAnleitung_Form;
implementation
{$R *.dfm}

procedure TOneDriveHelpRichEdit.ClearOneDriveIcons;
begin
  FIconStates := [];
end;

procedure TOneDriveHelpRichEdit.LocateOneDriveIcons;
const
  Labels: array[odsOnlineOnly..odsPinned] of string =
    ('Blaue Wolke:', 'Grüner umrandeter Haken:', 'Ausgefüllter grüner Haken:');
var
  State: TOneDriveState;
  P: Integer;
begin
  FIconStates := [];
  // FindText liefert native RichEdit-Zeichenindizes (einschliesslich Tab).
  for State := odsOnlineOnly to odsPinned do
  begin
    P := FindText(Labels[State], 0, GetTextLen, []);
    if P >= 0 then
    begin
      FIconPositions[State] := P;
      Include(FIconStates, State);
    end;
  end;
end;

procedure TOneDriveHelpRichEdit.PaintOneDriveIcons(DC: HDC);
var
  State: TOneDriveState;
  TextRect, IconRect, VisibleRect: TRect;
  Posn: TPoint;
  Saved, IconSize, Gap: Integer;
  PackedPos: LRESULT;
begin
  if (DC = 0) or (FIconStates = []) or not HandleAllocated then Exit;
  TextRect := Default(TRect);
  Perform(EM_GETRECT, 0, LPARAM(@TextRect));
  if IsRectEmpty(TextRect) then Exit;
  IconSize := MulDiv(22, CurrentPPI, 96);
  Gap := MulDiv(6, CurrentPPI, 96);
  Saved := SaveDC(DC);
  if Saved = 0 then Exit;
  try
    IntersectClipRect(DC, TextRect.Left, TextRect.Top,
      TextRect.Right, TextRect.Bottom);
    for State := odsOnlineOnly to odsPinned do
      if State in FIconStates then
      begin
        // RichEdit 3 und neuer: POINTL enthaelt die Clientkoordinaten.
        Posn := Point(Low(Integer), Low(Integer));
        Perform(EM_POSFROMCHAR, WPARAM(@Posn), FIconPositions[State]);
        if (Posn.X = Low(Integer)) or (Posn.Y = Low(Integer)) then
        begin
          // Rueckfall auf die RichEdit-2-Schnittstelle mit gepackten Koordinaten.
          PackedPos := Perform(EM_POSFROMCHAR, FIconPositions[State], 0);
          if PackedPos = -1 then Continue;
          Posn.X := SmallInt(LoWord(PackedPos));
          Posn.Y := SmallInt(HiWord(PackedPos));
        end;
        IconRect := Rect(Posn.X - Gap - IconSize, Posn.Y,
          Posn.X - Gap, Posn.Y + IconSize);
        if IntersectRect(VisibleRect, IconRect, TextRect) then
          DrawOneDriveState(DC, IconRect, CurrentPPI, State);
      end;
  finally
    RestoreDC(DC, Saved);
  end;
end;

procedure TOneDriveHelpRichEdit.WndProc(var Message: TMessage);
const
  HelpGetScrollPos = WM_USER + 221; // EM_GETSCROLLPOS, RichEdit 3+
var
  UpdateRegion: HRGN;
  DC: HDC;
  BeforeScroll, AfterScroll: TPoint;
  CheckScroll, ForcePaint: Boolean;
begin
  // Ohne OneDrive-Abschnitt keine zusaetzlichen Zeichen- oder Scrollabfragen.
  if (FIconStates = []) or not HandleAllocated then
  begin
    inherited WndProc(Message);
    Exit;
  end;
  if Message.Msg = WM_PAINT then
  begin
    if Message.WParam <> 0 then
    begin
      inherited WndProc(Message);
      PaintOneDriveIcons(HDC(Message.WParam));
      Exit;
    end;
    // Das native RichEdit zeichnet zuerst. Danach nur im urspruenglichen
    // Updatebereich die Symbole ergaenzen, nicht ueber schon fertige Pixel.
    UpdateRegion := CreateRectRgn(0, 0, 0, 0);
    if UpdateRegion = 0 then
    begin
      inherited WndProc(Message);
      Exit;
    end;
    try
      ForcePaint := GetUpdateRgn(Handle, UpdateRegion, False) > NULLREGION;
      inherited WndProc(Message);
      if ForcePaint and HandleAllocated then
      begin
        DC := GetDC(Handle);
        if DC <> 0 then
        try
          if SelectClipRgn(DC, UpdateRegion) > NULLREGION then
            PaintOneDriveIcons(DC);
        finally
          ReleaseDC(Handle, DC);
        end;
      end;
    finally
      DeleteObject(UpdateRegion);
    end;
    Exit;
  end;
  if (Message.Msg = WM_PRINTCLIENT) and (Message.WParam <> 0) then
  begin
    inherited WndProc(Message);
    PaintOneDriveIcons(HDC(Message.WParam));
    Exit;
  end;
  CheckScroll := False;
  ForcePaint := Message.Msg = WM_SIZE;
  case Message.Msg of
    WM_VSCROLL, WM_HSCROLL, WM_MOUSEWHEEL, WM_KEYDOWN, WM_LBUTTONDOWN,
    WM_LBUTTONUP, WM_TIMER, EM_SCROLL, EM_LINESCROLL, EM_SCROLLCARET:
      CheckScroll := True;
    WM_MOUSEMOVE:
      CheckScroll := (Message.WParam and MK_LBUTTON) <> 0;
  end;
  if CheckScroll then
  begin
    BeforeScroll := Point(0, 0);
    Perform(HelpGetScrollPos, 0, LPARAM(@BeforeScroll));
  end;
  inherited WndProc(Message);
  if CheckScroll and HandleAllocated then
  begin
    AfterScroll := Point(0, 0);
    Perform(HelpGetScrollPos, 0, LPARAM(@AfterScroll));
    ForcePaint := (BeforeScroll.X <> AfterScroll.X) or
      (BeforeScroll.Y <> AfterScroll.Y);
  end;
  if ForcePaint and HandleAllocated then InvalidateRect(Handle, nil, False);
end;

procedure TAnleitung_Form.FormCreate(Sender: TObject);
var Bar: TPanel; B: TButton; Split: TSplitter;
begin
  Position := poMainFormCenter;
  Caption := 'FreePDF64 – Funktionsübersicht';
  KeyPreview := True;
  Color := RGB(231, 235, 240);
  BorderStyle := bsSizeable;
  ClientWidth := MulDiv(1000, CurrentPPI, 96);
  ClientHeight := MulDiv(650, CurrentPPI, 96);
  Constraints.MinWidth := MulDiv(650, CurrentPPI, 96);
  Constraints.MinHeight := MulDiv(400, CurrentPPI, 96);
  Memo1.Visible := False;
  Memo1.Align := alNone;
  FChapters := TStringList.Create;
  FContent := TStringList.Create;
  FChapters.Add('Einführung');
  FContent.Add('FreePDF64 ist ein Zwei-Fenster-Dateimanager mit integrierten PDF-Werkzeugen zum Erzeugen, Zusammenfügen, Drucken, Entnehmen von Seiten, Extrahieren von Bildern, Verschlüsseln (128-Bit RC4/AES oder 256-Bit AES), Hinzufügen von Wasserzeichen oder Stempeln und vielem mehr.' + #10 + 'Dateien auswählen und das gewünschte Werkzeug im Menü oder in der Toolbar aufrufen.');
  FChapters.Add('Funktionen');
  FContent.Add('PDF-Dateien erzeugen, zusammenfügen, drucken, Seiten entnehmen, Bilder extrahieren, verschlüsseln und mit Wasserzeichen oder Stempeln versehen.' + #10 +
    'Aus Windows-Anwendungen über den FreePDF64-Postscript-Drucker drucken. PDF-Dateien können bei entsprechender Explorer-Zuordnung direkt im Viewer geöffnet werden. Das Installationspaket enthält die benötigten Programme und voreingestellte Pfade.' + #10 +
    '01: PS (Postscript) in PDF, BMP, JPEG, PNG, TIFF und TXT umwandeln.' + #10 +
    '02: PDF in verschlüsselte PDF, PS, BMP, JPEG, PNG, TIFF, TXT und DOCX umwandeln.' + #10 +
    '03: BMP, PNG und TIFF (auch mehrseitig) mit PDFium in PDF umwandeln; JPEG über Ghostscript.' + #10 +
    '04: PDF vor oder nach der Erstellung verschlüsseln (128-Bit RC4/AES oder 256-Bit AES).' + #10 +
    '05: PDF-Passwortschutz entfernen.' + #10 +
    '06: PDF-Informationen anzeigen; Schriftarten mit PDFium analysieren (Einbettung, Schriftprogramm und Seiten).' + #10 +
    '07: PDF/A-1b bis PDF/A-3b zur Langzeitarchivierung erstellen.' + #10 +
    '08: PDF/X-3 und PDF/X-4a für digitale Druckvorlagen erstellen.' + #10 +
    '09: PDF-Metadaten (PDFMarks, Titel, Verfasser, Thema usw.) bei der Erstellung ändern.' + #10 +
    '10: Mehrere PS/PDF-Dateien zu einer PDF zusammenfügen.' + #10 +
    '11: Distiller-Parameter anpassen (Acrobat 5–8 kompatibel).' + #10 +
    '12: TIFF-Formate auswählen und DPI für BMP, JPEG und TIFF einstellen.' + #10 +
    '13: PDF, PS, TXT und TIFF nach der Erstellung mit dem zugewiesenen Anzeiger öffnen.' + #10 +
    '14: Ausgewählte Seiten aus allen unterstützten Formaten entnehmen.' + #10 +
    '15: Schnelle Webanzeige (PDF-Optimierung).' + #10 +
    '16: PDF-Dateien komprimieren.' + #10 +
    '17: PDF mit PDFium in HTML konvertieren (Seitenlayout und durchsuchbarer Text).' + #10 +
    '18: Wasserzeichen im Hintergrund oder Stempel im Vordergrund mit qpdf hinzufügen.' + #10 +
    '19: PS- oder PDF-Datei vorne oder hinten an die zu erstellende PDF anfügen.' + #10 +
    '20: Bilder und PDF-Anlagen mit PDFium extrahieren; PDF-Anlagen hinzufügen.' + #10 +
    '21: Dateien suchen, auch innerhalb von PDF-Dateien.' + #10 +
    '22: PDF-Prüfbericht erstellen.' + #10 +
    '23: Markierte Dateien per E-Mail versenden.' + #10 +
    '24: Automatische Überwachung eingehender Dateien mit sofortiger Erstellung.' + #10 +
    'Weitere Informationen: Hilfe – FreePDF64-HowTo.');
  FChapters.Add('Dateifenster und Navigation');
  FContent.Add('@Navigation' + #10 +
    'Tab|Zwischen den Dateifenstern wechseln.' + #10 +
    'Rücktaste|Eine Verzeichnisebene nach oben wechseln.' + #10 +
    'Alt+F1 / Alt+F2|Laufwerk links bzw. rechts auswählen.' + #10 +
    'Doppelklick|Datei oder Verzeichnis öffnen; die Erstellungsoptionen beachten.' + #10 +
    '@Dateien markieren' + #10 +
    'Strg+A|Alle Einträge markieren.' + #10 +
    'Strg+Klick|Rote Markierung umschalten.' + #10 +
    'Umschalt+Klick|Einen Bereich markieren.' + #10 +
    'Umschalt+Pfeil hoch/runter|Ausgangseintrag bei jedem neuen Tastendruck umschalten. Beim Halten der Pfeiltaste bleibt der Markier- oder Entmarkiermodus erhalten.' + #10 +
    'Einfacher Klick hebt rote Mehrfachmarkierungen auf.' + #10 +
    '@Verzeichnisgrößen' + #10 +
    'Leertaste|Datei oder Verzeichnis unter dem Cursor markieren oder entmarkieren. Beim Markieren eines Verzeichnisses zusätzlich seine Größe einschließlich Unterverzeichnissen ermitteln. Die Cursorposition und bereits ermittelte Größen bleiben erhalten.' + #10 +
    'Umschalt+Leertaste|Größen aller angezeigten Verzeichnisse im aktiven Dateifenster ermitteln (alternativ im Menü Dateien). Bei laufender Dateisystemberechnung erneut drücken, um abzubrechen.' + #10 +
    'Die Summe wird bytegenau berechnet und wie bei Dateien in Byte, KB, MB, GB oder TB angezeigt (größere Einheiten mit zwei Nachkommastellen). Im Dateisystem läuft die Berechnung im Hintergrund, … steht für eine laufende Ermittlung. Versteckte Dateien in Unterordnern werden mitgezählt. ≥ kennzeichnet eine unvollständige Summe; – bedeutet nicht ermittelbar oder übersprungen (z. B. Verzeichnisverknüpfungen). Cloud-Dateien werden anhand ihrer Metadaten gezählt, ohne Dateiinhalte zu laden. Die Statuszeile addiert die ermittelten Verzeichnisgrößen zur Dateisumme. ≥ zeigt an, dass noch Verzeichnisse fehlen oder unvollständig ermittelt wurden. In geöffneten ZIP-, TAR- und unterstützten GZIP-Archiven zeigen beide Tastenkombinationen die unkomprimierten Verzeichnisgrößen aus dem bereits eingelesenen Archivindex an, ohne zusätzlich zu entpacken.' + #10 +
    '@Favoriten' + #10 +
    'Lesezeichen-Symbol|Favoritenliste des jeweiligen Dateifensters öffnen oder schließen.' + #10 +
    'Strg+D|Favoritenliste des aktiven Dateifensters öffnen (wenn das Lesezeichen-Symbol verfügbar ist).' + #10 +
    'Esc|Geöffnete Favoritenliste schließen und zum Dateifenster zurückkehren.' + #10 +
    'Pfeil hoch/runter, Pos1, Ende|In der geöffneten Favoritenliste blättern und den Eintrag auswählen.' + #10 +
    'Eingabetaste oder Klick|Zum ausgewählten Favoritenverzeichnis wechseln.' + #10 +
    'Strg+Linksklick|Favoritenverzeichnis in einer neuen Registerkarte desselben Dateifensters öffnen. Die bisherige Registerkarte bleibt erhalten.' + #10 +
    'Hinzufügen zu Favoriten|Das aktuelle Verzeichnis über den Eintrag am unteren Listenende speichern, auch bei leerer Liste.' + #10 +
    'Rechtsklick|Favoriten umbenennen, den markierten Favoriten oder die komplette Favoritenliste löschen.' + #10 +
    'F2|Ausgewählten Favoriten umbenennen. Nur die Bezeichnung ändert sich, das Zielverzeichnis bleibt erhalten.' + #10 +
    'Die Favoriten verwenden unabhängig von der Hauptfensterschrift die Windows-Menüschrift. Die Listenbreite passt sich den Favoritennamen an. Bei vielen Einträgen nutzt die Liste die verfügbare Fensterhöhe, auch bei geöffnetem Ausgabebereich (Memo).' + #10 +
    'Mauszeiger|Favoriten hervorheben, ohne die Listenposition zu verschieben. Bei Bedarf mit dem Mausrad oder der Scrollleiste blättern.' + #10 +
    'Der Eintrag Hinzufügen zu Favoriten ist durch eine Trennlinie abgesetzt und bleibt am unteren Ende auch beim Scrollen sichtbar.' + #10 +
    'Linke und rechte Favoriten werden getrennt gespeichert. Änderungen werden sofort in die FreePDF64.ini übernommen.' + #10 +
    '@Verzeichnis-History' + #10 +
    'Schriftquelle|Unter Optionen > Schriftarten zwischen Dateilistenschrift (Standard), Windows-Menüschrift und eigener Schrift wählen. Das Suchfeld verwendet dieselbe Schrift wie die History-Liste.' + #10 +
    'Pfeil neben Favoriten|Eigene History-Liste des jeweiligen Dateifensters öffnen oder schließen.' + #10 +
    'Alt+Pfeil runter|Verzeichnis-History des aktiven Dateifensters öffnen, auch im Archivmodus.' + #10 +
    'Suchfeld|Beim Öffnen sofort einen Teil des Verzeichnispfads eingeben. Die History wird live gefiltert, ohne auf Laufwerke zuzugreifen; Fensterbreite und -höhe bleiben beim Filtern unverändert. Mit den Pfeiltasten zum Treffer und mit Enter öffnen. Strg+F aktiviert das Suchfeld; leeres Suchfeld zeigt alle Einträge.' + #10 +
    'Linksklick oder Eingabetaste|Ein Verzeichnis aus der History im aktuellen Tab öffnen.' + #10 +
    'Strg+Linksklick|Das History-Verzeichnis in einer neuen Registerkarte desselben Dateifensters öffnen. Die bisherige Registerkarte bleibt erhalten, auch bei geöffnetem Archiv.' + #10 +
    'Rechtsklick|Kontextmenü öffnen, die History-Liste bleibt sichtbar. In neuer Registerkarte links öffnen oder In neuer Registerkarte rechts öffnen wählen. Die bisherigen Registerkarten bleiben erhalten, auch bei geöffnetem Archiv. Eintrag entfernen löscht nur den ausgewählten History-Eintrag, nicht das Verzeichnis.' + #10 +
    'Mauszeiger oder Cursortasten|Einträge blau hervorheben und mit Bild hoch/runter, Pos1 oder Ende durch die History blättern. Das kompakte Menü mit Ordnersymbolen passt seine Breite an die Pfade und seine Höhe an die Anzahl der Einträge an. Beide Seiten nutzen bei langen Listen dieselbe maximale Unterkante; das Suchfeld bleibt unten. Bei Platzmangel erscheint ein vertikaler Scrollbalken. Alternativ kann mit dem Mausrad oder den Pfeiltasten geblättert werden; bei abgeschnittenen Pfaden zeigt ein Tooltip den vollständigen Verzeichnispfad.' + #10 +
    'Esc oder Klick außerhalb|Die History-Liste schließen, ohne das aktuelle Verzeichnis zu wechseln.' + #10 +
    'Nicht erreichbare Einträge bleiben in der History erhalten. Beim Öffnungsversuch erscheint ein Hinweis; ein weiterhin erreichbarer aktueller Tab bleibt unverändert. Später kann der Eintrag erneut geöffnet werden.' + #10 +
    'Verzeichnis-History löschen|Beide History-Listen nach Bestätigung leeren, ohne die Verzeichnisse zu löschen.' + #10 +
    'Pro Dateifenster werden maximal 200 Verzeichnisse in der History gespeichert. Zuletzt verwendete Verzeichnisse stehen oben. Beim Beenden von FreePDF64 werden beide History-Listen automatisch in FreePDF64.ini gespeichert.' + #10 +
    '@Dateiattribute' + #10 +
    'Die Spalte Attr. zeigt in beiden normalen Dateifenstern vier feste Attributpositionen in der Reihenfolge RASH an:' + #10 +
    'R|Schreibgeschützt (Read-only).' + #10 +
    'A|Archiv.' + #10 +
    'S|Systemdatei.' + #10 +
    'H|Versteckt (Hidden).' + #10 +
    '-|Das Attribut an dieser Position ist nicht gesetzt.' + #10 +
    'Beispiele: ---- = keines der vier Attribute gesetzt; -A-- = Archiv; -A-H = Archiv und Versteckt; -ASH = Archiv, System und Versteckt; RASH = alle vier Attribute gesetzt.' + #10 +
    'Ein Klick auf die Spaltenüberschrift sortiert nach Attributen. Die Spaltenbreite wird über Alle Einstellungen speichern gesichert. ZIP-Ansichten behalten ihre bisherigen Spalten.' + #10 +
    'Ansicht – Systemdateien anzeigen|Systemdateien in beiden Dateilisten lokaler Laufwerke unabhängig von der Explorer-Einstellung anzeigen. Versteckte Systemdateien erfordern zusätzlich Versteckte Dateien anzeigen. Die Einstellung wird über Alle Einstellungen speichern gesichert. Für Baumansichten gelten weiterhin die Einschränkungen der Windows-Shell.' + #10 +
    '@OneDrive-Status' + #10 +
    'In erkannten OneDrive-Verzeichnissen erscheint in beiden Dateifenstern die Spalte Status.' + #10 +
    'Blaue Wolke: Nur online bzw. nicht vollständig lokal verfügbar.' + #10 +
    'Grüner umrandeter Haken: Lokal verfügbar.' + #10 +
    'Ausgefüllter grüner Haken: Immer auf diesem Gerät verfügbar.' + #10 +
    'Keine OneDrive-Tooltips in den Dateifenstern.' + #10 +
    'Die Symbole zeigen die Dateiverfügbarkeit, nicht den Synchronisierungsfortschritt oder Fehler. Die Anzeige liest nur Metadaten, lädt keine Dateiinhalte und wird im Hintergrund aktualisiert. Die Statusspalte dient nur der Anzeige; alle bisherigen Sortierspalten bleiben nutzbar.');
  FChapters.Add('Registerkarten');
  FContent.Add('@Registerkarten öffnen und schließen' + #10 +
    'Strg+T|Neue Registerkarte.' + #10 +
    'Doppelklick|Auf die freie Fläche hinter den Registerkarten klicken, um eine neue Registerkarte zu öffnen (nicht in ZIP-Ansicht).' + #10 +
    'Strg+Klick|Auf einen Laufwerksbuchstaben klicken, um dessen Stammverzeichnis in einer neuen Registerkarte des betreffenden Dateifensters zu öffnen (nicht in ZIP-Ansicht).' + #10 +
    'Leere Wechseldatenträger werden automatisch ausgeblendet und nach Einlegen eines Mediums wieder angezeigt. Gespeicherte Netzlaufwerke bleiben sichtbar.' + #10 +
    'Die Laufwerksleiste zeigt freien und gesamten Speicher in GB bzw. ab 1.024 GB in TB an.' + #10 +
    'Strg+W|Aktive Registerkarte schließen.' + #10 +
    'Doppelklick|Angeklickte Registerkarte schließen (nicht bei gesperrten Tabs oder in ZIP-Ansichten).' + #10 +
    'Strg+Tab|Nächste Registerkarte.' + #10 +
    'Strg+Umschalt+Tab|Vorherige Registerkarte.' + #10 +
    '@Darstellung und Navigation' + #10 +
    'Beide Dateifenster besitzen eigene Registerkartenleisten. Normale Registerkarten zeigen das Laufwerkssymbol und den Laufwerksbuchstaben mit dem letzten Verzeichnisnamen (z. B. C:PDF). Im Stammverzeichnis steht nur der Laufwerksbuchstabe (z. B. C:).' + #10 +
    'Die aktive Registerkarte ist hellblau hervorgehoben. Bei einzeiliger Anzeige erscheinen bei Platzmangel Navigationspfeile: Blau bedeutet, dass weitere Registerkarten in dieser Richtung vorhanden sind; Hellgrau kennzeichnet das Ende.' + #10 +
    'Mehrzeilige Registerkarten|Im Menü Ansicht unter Mehrzeilige Registerkarten aktivieren. Die Auswahl wird erst über Alle Einstellungen speichern dauerhaft gesichert. Die Leiste passt ihre Höhe automatisch an. Wenn sonst zu wenig Platz für die Dateiliste bleibt, wird vorübergehend einzeilig angezeigt.' + #10 +
    'Rechtsklick|Auf die freie Fläche der Registerkartenleiste klicken, um sofort alle Registerkarten des betreffenden Dateifensters anzuzeigen. Auf einer Registerkarte erscheint die Liste direkt unter den Befehlen des Kontextmenüs.' + #10 +
    'Bei einem programmgesteuerten Neustart mit Administratorrechten werden die geöffneten Registerkarten wiederhergestellt.' + #10 +
    '@Registerkarten verwalten' + #10 +
    'Rechtsklick|Kontextmenü zum Öffnen, Duplizieren, Umbenennen und Schließen. Alle Tabs schließen lässt die aktive und alle gesperrten Registerkarten geöffnet. Ein leerer individueller Name stellt den Verzeichnisnamen wieder her. Eigene Namen werden über Alle Einstellungen speichern gesichert.' + #10 +
    'Registerkarten lassen sich innerhalb derselben Leiste mit gedrückter linker Maustaste umsortieren.' + #10 +
    'Über das Kontextmenü kann eine Registerkarte ins andere Dateifenster verschoben werden. Die letzte Registerkarte bleibt erhalten. In ZIP-Ansichten ist das Verschieben nicht verfügbar.' + #10 +
    'Registerkarte sperren oder entsperren: Gesperrte Tabs tragen ein Sternchen (*) vor dem Namen, bleiben beim Schließen erhalten und öffnen bei Verzeichniswechsel einen neuen Tab. Der Sperrzustand wird über Alle Einstellungen speichern gesichert.' + #10 +
    'Der Mauszeiger über einer Registerkarte zeigt den vollständigen Pfad. Beim Wechsel normaler Registerkarten werden Cursorposition, sichtbarer Listenbereich, Sortierung und rote Markierungen innerhalb der Sitzung gespeichert. ZIP-Archive können ebenfalls in Registerkarten geöffnet und beim Wechsel erneut angezeigt werden.');
  FChapters.Add('Dateioperationen');
  FContent.Add('@Dateien öffnen und umbenennen' + #10 +
    'F2|Ausgewählte Datei oder ausgewählten Ordner umbenennen (auch innerhalb eines beschreibbaren ZIP-Archivs).' + #10 +
    'F3|PS/PDF/Bilder sowie Textdateien anzeigen. Archive (ZIP, GZ, TGZ, TAR, TAR.GZ) mit Enter öffnen.' + #10 +
    'F4|Im Editor öffnen.' + #10 +
    '@Dateien und Ordner verwalten' + #10 +
    'F5|Dateien und Ordner zwischen normalen Verzeichnissen kopieren.' + #10 +
    'F6|Dateien und Ordner zwischen normalen Verzeichnissen bewegen.' + #10 +
    'OK startet den normalen Transfer mit modalem Fortschrittsfenster. Im Hintergrund starten (F2) zeigt sofort das kleine Kontrollfenster oben links am Monitorrand; das Hauptfenster bleibt bedienbar. Mit Hintergrund oder X im großen Fortschrittsfenster kehrt man zum kleinen Kontrollfenster zurück. Andere Fenster können es überdecken; es übernimmt keinen Tastaturfokus.' + #10 +
    'Im kleinen Kontrollfenster nur mit Öffnen zum großen Dialog zurückkehren. Ein Klick auf den Fortschritt oder den Titel öffnet ihn nicht. Pause/Fortsetzen und Abbruch sind direkt verfügbar. X blendet nur das kleine Fenster aus; der Auftrag läuft weiter. Über den Statusleisten-Eintrag oder das Menü Hintergrundübertragungen jederzeit wieder öffnen. Nach Ende aller Aufträge wird das Kontrollfenster automatisch ausgeblendet.' + #10 +
    'Weitere Hintergrundaufträge werden nacheinander abgearbeitet. F5 und F6 bleiben auch bei einem laufenden Hintergrundauftrag verfügbar: Mit OK startet ein normaler Transfer sofort, mit F2 (In Warteschlange) wird ein weiterer Hintergrundauftrag eingereiht. Unabhängige Datei- und Ordnerpfade können gleichzeitig übertragen werden. Bei sich überschneidenden Pfaden schützt FreePDF64 vor gleichzeitigen Zugriffen; ein normaler Auftrag bietet dann Wiederholen, Überspringen oder Abbruch an.' + #10 +
    'Abbruch beendet nur den aktuellen Hintergrundauftrag; Wartende löschen entfernt die noch nicht gestarteten Aufträge. Bei Konflikten erfolgt wie bisher eine Rückfrage. Neue Markierungen und die aktuelle Tab-Auswahl bleiben beim Abschluss eines Hintergrundauftrags unberührt.' + #10 +
    'Archiv- und Suchfenster-Transfers verwenden weiterhin ihre bisherigen Fortschrittsdialoge. Vor dem Beenden von FreePDF64 müssen alle Hintergrundaufträge abgeschlossen oder abgebrochen sein.' + #10 +
    'F7|Neuer Ordner.' + #10 +
    'F8 / Entf|In den Papierkorb löschen, sofern verfügbar. Andernfalls warnt Windows vor endgültigem Löschen.' + #10 +
    'Umschalt+F8 / Umschalt+Entf|Nach Sicherheitsabfrage endgültig löschen (ohne Papierkorb).' + #10 +
    'Umschalt+Klick auf Löschen|Ausgewählte Dateien und Ordner nach Sicherheitsabfrage endgültig löschen.' + #10 +
    '@Weitere Befehle' + #10 +
    'Alt+Eingabetaste|Windows-Eigenschaften der Datei oder des Ordners anzeigen (nicht im ZIP-Archiv).' + #10 +
    'F9|Datei- oder Ordnerinformationen.');
  FChapters.Add('Archive (ZIP, GZ, TGZ, TAR)');
  FContent.Add('Alt+F5|Packen (nur ZIP).' + #10 +
    'Alt+F9|Entpacken.' + #10 +
    'Enter|Archive und Archiveinträge öffnen.' + #10 +
    'F2|Datei oder Ordner im geöffneten ZIP umbenennen. Bei Ordnern werden alle enthaltenen Einträge mit umbenannt. Vorhandene Namen werden nicht überschrieben; das Archiv wird erst nach erfolgreicher Prüfung ersetzt.' + #10 +
    'F3 / F4|Vorschau bzw. Editor. Archive selbst werden nicht als Text angezeigt.' + #10 +
    'F5 / F6|Dateien aus dem Archiv kopieren; Bewegen nur bei ZIP.' + #10 +
    'Leertaste|Archiveintrag markieren oder entmarkieren; beim Markieren eines Archivordners zusätzlich seine unkomprimierte Größe anzeigen.' + #10 +
    'Umschalt+Leertaste|Größen aller Archivordner der aktuellen Ebene anzeigen. Die Statuszeile berücksichtigt die ermittelten Größen.' + #10 +
    'Strg+A|Archiveinträge markieren.' + #10 +
    'Umschalt+Pfeil hoch/runter|Verlassene Einträge markieren oder entmarkieren (wie in normalen Dateifenstern).' + #10 +
    'F7|Neuen Ordner erstellen (nur ZIP).' + #10 +
    'F8 / Entf / Umschalt+F8 / Umschalt+Entf|Markierte Archiveinträge nach Bestätigung endgültig löschen (nur ZIP).' + #10 +
    'Löschen-Button (auch mit Umschalt)|Archiveinträge nach Bestätigung endgültig löschen (nur ZIP).' + #10 +
    'Rücktaste / .. öffnen|Eine Ebene nach oben wechseln. Auf der obersten Ebene eines inneren Archivs zum übergeordneten Archiv zurückkehren.' + #10 +
    'GZ, TGZ, TAR und TAR.GZ sind schreibgeschützt. Öffnen, Vorschau, Kopieren und Entpacken sind möglich. Verknüpfungen und nicht Windows-kompatible Pfade werden nicht übernommen.' + #10 +
    '@Verschachtelte Archive' + #10 +
    'Doppelklick oder Enter|Ein unterstütztes Archiv innerhalb eines Archivs direkt in derselben FreePDF64-Dateiliste öffnen, auch über mehrere Ebenen.' + #10 +
    'Innere Archive sind schreibgeschützt. Vorschau (F3), Schnellsuche und Kopieren (F5) in normale Verzeichnisse sind möglich. Umbenennen, Bearbeiten, Bewegen, Löschen und Kopieren in innere Archive sind nicht möglich.' + #10 +
    '@Temporäre Arbeitsdateien' + #10 +
    'FreePDF64 bereinigt nicht mehr benötigte eigene ZIP-Tempordner automatisch, soweit das gefahrlos möglich ist. Bei älteren oder nicht eindeutig zuordenbaren externen Arbeitskopien kann beim Beenden eine Rückfrage erscheinen.' + #10 +
    'Behalten ist die Standardaktion. Endgültig löschen nur wählen, wenn alle betreffenden externen Programme geschlossen sind und die Dateien nicht mehr benötigt werden. Gesperrte, zur Löschung freigegebene Dateien werden bei einem späteren Start erneut geprüft.');
  FChapters.Add('Suche');
  FContent.Add('@Funktionsübersicht' + #10 +
    'F1|Funktionsübersicht öffnen. Das Suchfeld ist beim Öffnen leer. Die Volltextsuche startet während der Eingabe.' + #10 +
    'F3 / Umschalt+F3|Nächste bzw. vorherige Fundstelle.' + #10 +
    '@Suchfenster' + #10 +
    'Strg+F / Alt+F7|Suchfenster in einem separaten Prozess öffnen (Strg+F außerhalb des Memo-Felds).' + #10 +
    'Vorteile: Auch bei umfangreichen Suchvorgängen kann im Dateimanager uneingeschränkt weitergearbeitet werden. Mehrere Suchfenster können gleichzeitig mit unterschiedlichen Suchaufträgen laufen.' + #10 +
    'Jedes Suchfenster ist unabhängig über Alt+Tab erreichbar und bleibt auch beim Beenden des Hauptprogramms geöffnet. F3 (Textvorschau), F9 (Datei-Informationen) und F10 (Gehe zu) benötigen ein geöffnetes Hauptprogramm.' + #10 +
    'Bei der Inhaltssuche mit aktivierter Option inkl. PDF werden PDF-Dateien direkt mit PDFium durchsucht (auch in ZIP-Archiven). Reine Bildscans ohne Textebene benötigen weiterhin OCR.' + #10 +
    'Das Suchfenster klappt erst beim Suchstart auf. Treffer werden während der Suche in zwei Gruppen ergänzt: zuerst alle Verzeichnisse, darunter alle Dateien. Bei Dateisystem-Suchen folgen die Unterverzeichnisse direkt auf ihr Elternverzeichnis; erst danach folgt der nächste Verzeichniszweig. Dateien eines Verzeichnisses erscheinen nach den Dateien seiner Unterverzeichnisse. Die Statuszeile zeigt die Trefferanzahl und den aktuellen Suchpfad. Nach Ende oder Abbruch wird die Liste nicht erneut umsortiert.' + #10 +
    '@Schnellsuche in der Dateiliste' + #10 +
    'Strg+Umschalt+F|Schnellsuche in der Dateiliste.' + #10 +
    'F3|Nächster Treffer bei aktiver Schnellsuche.' + #10 +
    'Umschalt+F3|Vorheriger Treffer bei aktiver Schnellsuche.' + #10 +
    'Esc|Schnellsuche schließen.' + #10 +
    '@Textsuche im Ausgabebereich (Memo)' + #10 +
    'Das Suchfeld ist dauerhaft oberhalb des Memo-Felds sichtbar und erhält beim Öffnen einer Textvorschau automatisch den Fokus. Strg+F bei Fokus im Memo setzt den Fokus ins Suchfeld.' + #10 +
    'Enter / F3|Nächster Treffer; bei Bedarf automatisch ins Sichtfeld scrollen.' + #10 +
    'Umschalt+F3|Vorheriger Treffer.' + #10 +
    'Esc|Suchbegriff löschen und zum Memo zurückkehren; bei leerem Suchfeld die Vorschau schließen.' + #10 +
    'Optionen > Schriftarten|Drei Schriftgruppen mit Vorschau und portabler Speicherung: Dateiliste (auch ZIP), Hauptfenster (inkl. Laufwerksleisten, Registerkarten, Funktionstasten und Statuszeilen) und Dialogfenster (8 bis 10 pt). Die Favoriten verwenden die Windows-Menüschrift; für die History ist die Schriftquelle wählbar.' + #10 +
    'Zusatzabstand|Der vertikale Zeilenabstand in beiden Dateifenstern (auch Archive) ist von -1 bis 10 logischen Pixeln einstellbar (-1 = kompakter, 0 = Standard). Bei -1 können Symbole geringfügig proportional verkleinert werden.' + #10 +
    'Strg+Mausrad|Schriftgröße im Memo ändern (8 bis 32 pt), auch bei Fokus im Suchfeld. Die neue Schriftgröße wird automatisch in der FreePDF64.ini gespeichert.' + #10 +
    'Bild hoch / Bild runter|Im Memo seitenweise blättern, auch bei Fokus im Suchfeld.' + #10 +
    'Pos1 / Ende|Bei Fokus im Memo oder im leeren Suchfeld zum Textanfang bzw. Textende springen.' + #10 +
    'Große Textdateien|F3 lädt bei Dateien über 128 KiB zwei benachbarte Abschnitte. Beim Scrollen über Anfang/Ende wird automatisch nachgeladen. Strg+Bild hoch/runter wechselt den Abschnitt. Die Suchleiste zeigt die ungefähre Dateiposition in Prozent; ein Klick darauf ermöglicht den direkten Sprung (0 bis 100 %).' + #10 +
    'Pos1 / Ende|Bei großen Dateien zum tatsächlichen Dateianfang beziehungsweise Dateiende springen.' + #10 +
    'Suche bei großen Dateien|Die Suche gilt nur für den aktuell geladenen Text. Beim automatischen Nachladen wird die Trefferzahl aktualisiert, ohne die Scrollposition zu ändern. F4 im Dateifenster öffnet die vollständige Datei im eingestellten Editor.' + #10 +
    '@Dateioperationen im Suchfenster' + #10 +
    'F3|Anzeigen: PDF- und unterstützte Bilddateien im Viewer, alle übrigen Dateien außer ZIP-Dateien direkt im Ausgabebereich (auch aus ZIP-Archiven), soweit ihr Inhalt im Memo darstellbar ist. Beim Schließen der Textvorschau erscheint das Suchfenster mit den bisherigen Ergebnissen.' + #10 +
    'F5|Kopieren.' + #10 +
    'F6|Bewegen.' + #10 +
    'F8 / Entf|In den Papierkorb löschen, sofern verfügbar. Andernfalls warnt Windows vor endgültigem Löschen.' + #10 +
    'Umschalt+F8 / Umschalt+Entf|Nach Sicherheitsabfrage endgültig löschen (ohne Papierkorb).' + #10 +
    'Bei ZIP-Treffern zusätzlich F4 und F9.');
  FChapters.Add('PDF-Erstellung');
  FContent.Add('Aus PS-Dateien PDF, BMP, JPEG, PNG, TIFF und TXT erzeugen. PDF-Dateien auch nach PS oder DOCX konvertieren. BMP, PNG und mehrseitige TIFF-Dateien direkt mit PDFium und dem Windows-Grafikdecoder in PDF umwandeln; JPEG weiterhin mit Ghostscript.' + #10 +
    'Über den FreePDF64-Postscript-Drucker aus Windows-Anwendungen drucken.' + #10 +
    'PDF/A-1b bis PDF/A-3b und PDF/X-3 bzw. PDF/X-4a erstellen. Metadaten, Distiller-Parameter, Auflösung und TIFF-Format einstellen.' + #10 +
    'Seiten entnehmen, PS/PDF-Dateien vorne oder hinten anfügen, schnelle Webanzeige und Komprimierung nutzen.');
  FChapters.Add('PDF-Werkzeuge');
  FContent.Add('Alt+V|PS/PDF zusammenfügen.' + #10 +
    'Alt+W|Wasserzeichen (Hintergrund) oder Stempel (Vordergrund) mit qpdf einfügen. Die erste Seite der Vorlage wird auf alle Seiten angewendet.' + #10 +
    'Strg+X|PDF-Anlagen (auch aus Kommentaren) mit PDFium anzeigen und in den Ordner Anlagen neben der PDF extrahieren. Vorhandene Dateien werden nicht überschrieben.' + #10 +
    'Alt+B|Eingebettete PDF-Bilder mit PDFium extrahieren: Original-JPEG oder PNG. Ausgabe im Zielverzeichnis, auch aus verschachtelten Formobjekten.' + #10 +
    'Strg+H|PDF mit PDFium zu HTML konvertieren. Im HTML-Zielordner index.html öffnen; wahlweise Seiten- oder Textansicht, Seitenauswahl und Browser-Volltextsuche. Reine Bildscans haben ohne OCR keine Textebene.' + #10 +
    'Alt+P|PDF-Passwortschutz entfernen.' + #10 +
    'Weitere Werkzeuge: Schriftarten mit PDFium auflisten (Name, Einbettungsstatus, Schriftprogramm, Seiten), PDF komprimieren, PDF-Prüfbericht erstellen (Dokumentinformationen, Textebene, Anlagen und Schriftarten mit PDFium prüfen), Anlagen hinzufügen und PDF verschlüsseln (128-Bit RC4/AES oder 256-Bit AES).');
  FChapters.Add('Einstellungen und Ausgabe');
  FContent.Add('Strg+E|Einstellungen öffnen. Benötigte Werkzeuge: Ghostscript, qpdf und ExifTool. pdfium.dll liegt neben FreePDF64.exe.' + #10 +
    'Strg+L|Logdatei ansehen.' + #10 +
    'Strg+P|PortMonitor.log ansehen.' + #10 +
    'Strg+R|Letzten PDF-Prüfbericht anzeigen.' + #10 +
    'Strg+I|FreePDF64.ini bearbeiten.' + #10 +
    'Strg+Alt+F|FreePDF64 global aus dem Infobereich oder der Taskleiste wiederherstellen und in den Vordergrund holen. Unter Optionen > Windows-Integration ein- oder ausschalten. Die Einstellung wird sofort gespeichert.' + #10 +
    'Alle Einstellungen speichern: Startverzeichnisse, Registerkarten und Zustand des unteren Ausgabebereichs sichern.' + #10 +
    'Die Pfeilschaltfläche klappt den Ausgabebereich ein oder aus. Bei ausgeklapptem Ausgabebereich ist die Memo-Suchleiste immer sichtbar. Die automatische Überwachung kann eingehende Dateien verarbeiten.' + #10 +
    'Beim Wiederherstellen aus der Taskleiste sowie beim ersten Aufruf aus dem Infobereich (Tray) wird das Hauptfenster vor der Anzeige fertig gezeichnet.');
  FChapters.Add('StartBox');
  FContent.Add('@Programmstarter' + #10 +
    'StartBox über die Symbolleiste, Anderes > StartBox, Alt+S oder das Tray-Menü als Dropdown direkt unter der StartBox-Schaltfläche öffnen.' + #10 +
    'Programme und Dateien über Hinzufügen > Datei(en) auswählen eintragen (Mehrfachauswahl möglich). Ordner, Pfade und Webseiten über Pfad / Internetadresse eingeben oder per Drag & Drop hinzufügen. ZIP-Einträge zuerst entpacken.' + #10 +
    'Rechtsklick auf einen Eintrag: umbenennen, Ziel ändern, verschieben, löschen oder als Administrator ausführen. Buttons per Ziehen umsortieren.' + #10 +
    'Office-Programme werden beim ersten Aufruf erkannt (erneut über Rechtsklick auf freie Fläche). Alle Einträge werden sofort in der FreePDF64.ini gespeichert.' + #10 +
    'Beim Anklicken eines Programmeintrags wird das Dropdown automatisch geschlossen. Ein erneuter Klick auf die StartBox-Schaltfläche, ESC oder ein Klick außerhalb im Hauptfenster schließt es ebenfalls.');
  FChapters.Add('Weitere Befehle');
  FContent.Add('Strg+N|Netzwerkverbindungen.' + #10 +
    'Strg+S|Statusinformationen. Die Systemsteuerung ist über das Menü erreichbar.' + #10 +
    'Strg+T|Neue Registerkarte.' + #10 +
    'F1|Funktionsübersicht öffnen (auch in ZIP-Ansichten).' + #10 +
    'Alt+S|Beenden.' + #10 +
    'Weitere Menüfunktionen: Drucker, Netzlaufwerke, Papierkorb, externer Editor und Kommandozeile.');
  Bar := TPanel.Create(Self); Bar.Parent := Self; Bar.Align := alTop;
  Bar.Height := MulDiv(28, CurrentPPI, 96); Bar.BevelOuter := bvNone;
  Bar.ParentBackground := False; Bar.Color := RGB(231, 235, 240);
  FSearch := TEdit.Create(Self); FSearch.Parent := Bar; FSearch.Align := alClient;
  FSearch.TextHint := 'Funktionsübersicht durchsuchen';
  B := TButton.Create(Self); B.Parent := Bar; B.Align := alRight; B.Caption := 'Weiter'; B.OnClick := NextHit;
  B.Width := MulDiv(72, CurrentPPI, 96);
  B := TButton.Create(Self); B.Parent := Bar; B.Align := alRight; B.Caption := 'Zurück'; B.OnClick := PrevHit;
  B.Width := MulDiv(72, CurrentPPI, 96);
  FStatus := TLabel.Create(Self); FStatus.Parent := Self; FStatus.Align := alBottom;
  FStatus.Caption := 'Kapitel auswählen oder Suchbegriff eingeben.';
  FNav := TListBox.Create(Self); FNav.Parent := Self; FNav.Align := alLeft;
  FNav.Color := RGB(221, 230, 240); FNav.Font.Color := RGB(32, 45, 60);
  FNav.Width := MulDiv(230, CurrentPPI, 96); FNav.Items.Assign(FChapters); FNav.OnClick := SelectChapter;
  Split := TSplitter.Create(Self); Split.Parent := Self; Split.Align := alLeft;
  FText := TOneDriveHelpRichEdit.Create(Self); FText.Parent := Self; FText.Align := alClient;
  FText.ReadOnly := True; FText.ScrollBars := ssVertical; FText.WordWrap := True;
  FText.Font.Name := 'Segoe UI'; FText.Font.Size := 10;
  FText.Color := RGB(245, 246, 248);
  FText.Font.Color := RGB(32, 38, 46);
  FText.HideSelection := False;
  FText.Perform(EM_SETMARGINS, EC_LEFTMARGIN or EC_RIGHTMARGIN,
    MakeLParam(MulDiv(12, CurrentPPI, 96), MulDiv(12, CurrentPPI, 96)));
  FNav.ItemIndex := 0; RenderChapter(0); SearchChanged(nil);
  FSearch.OnChange := SearchChanged;
  OnClose := SaveWindowSize;
  ActiveControl := FSearch;
end;
procedure TAnleitung_Form.PrepareForShow;
begin
  FocusSearchOnShow(nil);
end;
procedure TAnleitung_Form.FocusSearchOnShow(Sender: TObject);
var Ini: TIniFile; W, H: Integer; Area: TRect;
begin
  Ini := TIniFile.Create(ExtractFilePath(Application.ExeName) + 'FreePDF64.ini');
  try
    W := Ini.ReadInteger('Funktionsuebersicht', 'Breite', 0);
    H := Ini.ReadInteger('Funktionsuebersicht', 'Hoehe', 0);
  finally
    Ini.Free;
  end;
  if (W > 0) and (H > 0) then begin
    Area := Monitor.WorkareaRect;
    W := MulDiv(W, CurrentPPI, 96);
    H := MulDiv(H, CurrentPPI, 96);
    if W > Area.Right - Area.Left then W := Area.Right - Area.Left;
    if H > Area.Bottom - Area.Top then H := Area.Bottom - Area.Top;
    if W < Constraints.MinWidth then W := Constraints.MinWidth;
    if H < Constraints.MinHeight then H := Constraints.MinHeight;
    SetBounds(Area.Left + (Area.Right - Area.Left - W) div 2,
      Area.Top + (Area.Bottom - Area.Top - H) div 2, W, H);
  end;
  FSearching := True;
  try
    FSearch.Clear;
  finally
    FSearching := False;
  end;
  FLastQuery := '';
  FHitChapter := -1; FHitPos := -1;
  RenderChapter(FNav.ItemIndex);
  SearchChanged(nil);
  ActiveControl := FSearch;
end;
procedure TAnleitung_Form.SaveWindowSize(Sender: TObject; var Action: TCloseAction);
var Ini: TIniFile; Placement: TWindowPlacement; W, H: Integer;
begin
  W := Width; H := Height;
  if WindowState <> wsNormal then begin
    Placement.length := SizeOf(Placement);
    if not GetWindowPlacement(Handle, @Placement) then Exit;
    W := Placement.rcNormalPosition.Right - Placement.rcNormalPosition.Left;
    H := Placement.rcNormalPosition.Bottom - Placement.rcNormalPosition.Top;
  end;
  try
    Ini := TIniFile.Create(ExtractFilePath(Application.ExeName) + 'FreePDF64.ini');
    try
      Ini.WriteInteger('Funktionsuebersicht', 'Breite', MulDiv(W, 96, CurrentPPI));
      Ini.WriteInteger('Funktionsuebersicht', 'Hoehe', MulDiv(H, 96, CurrentPPI));
    finally
      Ini.Free;
    end;
  except
    on E: Exception do OutputDebugString(PChar('Funktionsuebersicht: ' + E.Message));
  end;
end;
destructor TAnleitung_Form.Destroy;
begin
  FContent.Free; FChapters.Free; inherited;
end;
procedure TAnleitung_Form.RenderChapter(Index: Integer);
var Lines: TStringList; S, KeyText: string; P, I, RowStart: Integer;
  WasShortcut, HasSection: Boolean;
  procedure Add(const Value: string; Bold: Boolean; Size: Integer);
  begin
    FText.SelStart := FText.GetTextLen; FText.SelLength := 0;
    FText.SelAttributes.Style := []; if Bold then FText.SelAttributes.Style := [fsBold];
    if Size > 10 then FText.SelAttributes.Color := RGB(30, 65, 105)
    else FText.SelAttributes.Color := RGB(32, 38, 46);
    FText.SelAttributes.Size := Size; FText.SelText := Value;
  end;
  procedure Heading(const Value: string);
  begin
    Add(Value, True, 12); Add(#13#10, False, 10);
  end;
  procedure AddOneDriveLine(const Value: string);
  var Start: Integer;
  begin
    FText.SelStart := FText.GetTextLen;
    FText.SelLength := 0;
    Start := FText.SelStart;
    // Ein grosser Tab reserviert Breite und Zeilenhoehe fuer das Symbol.
    Add(#9, False, 14);
    Add(Value, False, 10);
    FText.SelStart := Start;
    FText.SelLength := FText.GetTextLen - Start;
    FText.Paragraph.LeftIndent := 24;
    FText.Paragraph.FirstIndent := -24;
    FText.Paragraph.TabCount := 1;
    FText.Paragraph.Tab[0] := 24;
    Add(#13#10, False, 10);
    FText.SelStart := FText.GetTextLen;
    FText.SelLength := 0;
    FText.Paragraph.LeftIndent := 0;
    FText.Paragraph.FirstIndent := 0;
    FText.Paragraph.TabCount := 0;
  end;
begin
  if (Index < 0) or (Index >= FContent.Count) then Exit;
  Lines := TStringList.Create;
  try
    Lines.Text := FContent[Index]; FText.Lines.BeginUpdate;
    try
      FText.ClearOneDriveIcons;
      FText.Clear;
      Add(FChapters[Index] + #13#10, True, 16);
      Add(#13#10, False, 10);
      WasShortcut := False;
      HasSection := False;
      for I := 0 to Lines.Count - 1 do begin
        S := Lines[I];
        if (S <> '') and (S[1] = '@') then begin
          if I > 0 then Add(#13#10, False, 10);
          Heading(Copy(S, 2, MaxInt));
          WasShortcut := False;
          HasSection := True;
          Continue;
        end;
        P := Pos('|', S);
        if P > 0 then begin
          if not WasShortcut and not HasSection then begin
            if I > 0 then Add(#13#10, False, 10);
            Heading('Tastatur und Maus');
          end;
          KeyText := Copy(S, 1, P-1);
          RowStart := FText.GetTextLen;
          Add(KeyText, True, 10);
          if Length(KeyText) <= 23 then begin
            Add(#9 + Copy(S, P+1, MaxInt), False, 10);
            // VCL paragraph distances are in points, not screen pixels.
            FText.SelStart := RowStart;
            FText.SelLength := FText.GetTextLen - RowStart;
            FText.Paragraph.LeftIndent := 155;
            FText.Paragraph.FirstIndent := -155;
            FText.Paragraph.TabCount := 1;
            FText.Paragraph.Tab[0] := 155;
          end else begin
            Add(#13#10, False, 10);
            Add(Copy(S, P+1, MaxInt), False, 10);
          end;
          Add(#13#10, False, 10);
          FText.SelStart := FText.GetTextLen;
          FText.SelLength := 0;
          FText.Paragraph.LeftIndent := 0;
          FText.Paragraph.FirstIndent := 0;
          FText.Paragraph.TabCount := 0;
        end else begin
          if WasShortcut then begin
            Add(#13#10, False, 10); Heading('Weitere Hinweise');
          end;
          if FChapters[Index] = 'Funktionen' then begin
            if Copy(S, 1, 3) = '01:' then begin
              Add(#13#10, False, 10); Heading('Funktionsumfang');
            end;
            if (Length(S) >= 3) and (S[3] = ':') and
              (S[1] in ['0'..'9']) and (S[2] in ['0'..'9']) then begin
              Add(Copy(S, 1, 3), True, 10);
              Add(Copy(S, 4, MaxInt), False, 10);
            end else begin
              if I > 0 then Add(#13#10, False, 10);
              Add(S, False, 10);
            end;
          end else begin
            if (FChapters[Index] = 'Dateifenster und Navigation') and
              (StartsText('Blaue Wolke:', S) or
               StartsText('Grüner umrandeter Haken:', S) or
               StartsText('Ausgefüllter grüner Haken:', S)) then
            begin
              if StartsText('Blaue Wolke:', S) then Add(#13#10, False, 10);
              AddOneDriveLine(S);
              WasShortcut := False;
              Continue;
            end;
            if (I > 0) and not WasShortcut then Add(#13#10, False, 10);
            Add(S, False, 10);
          end;
          Add(#13#10, False, 10);
        end;
        WasShortcut := P > 0;
      end;
      if FChapters[Index] = 'Dateifenster und Navigation' then
        FText.LocateOneDriveIcons;
      FText.SelStart := 0; FText.SelLength := 0;
      FText.Perform(EM_SCROLLCARET,0,0);
    finally FText.Lines.EndUpdate; end;
    FText.Invalidate;
  finally Lines.Free; end;
end;
procedure TAnleitung_Form.SelectChapter(Sender: TObject);
begin
  if FSearching then Exit;
  RenderChapter(FNav.ItemIndex); SearchChanged(nil);
end;
procedure TAnleitung_Form.SearchChanged(Sender: TObject);
begin
  if FSearching or not Assigned(FText) or not Assigned(FStatus) then Exit;
  FLastQuery := FSearch.Text;
  FHitChapter := -1; FHitPos := -1;
  FText.SelLength := 0;
  if Trim(FSearch.Text) = '' then
    FStatus.Caption := 'Kapitel auswählen oder Suchbegriff eingeben.'
  else begin
    FStatus.Caption := 'Suche …';
    FindHit(1);
  end;
end;
procedure TAnleitung_Form.FindHit(Direction: Integer);
var C, I, P, Start, OriginalChapter: Integer; Q, S: string;
begin
  if FSearching then Exit;
  Q := LowerCase(Trim(FSearch.Text)); if Q = '' then Exit;
  FSearching := True;
  try
  OriginalChapter := FNav.ItemIndex;
  C := FHitChapter; if C < 0 then C := FNav.ItemIndex;
  if C < 0 then C := 0;
  for I := 0 to FContent.Count do begin
    FNav.ItemIndex := C; RenderChapter(C); S := LowerCase(StringReplace(FText.Text, #13#10, #13, [rfReplaceAll]));
    if Direction > 0 then begin
      Start := 1; if (I=0) and (C=FHitChapter) then Start := FHitPos+2;
      P := PosEx(Q, S, Start);
    end else begin
      Start := Length(S)-Length(Q)+1;
      if (I=0) and (C=FHitChapter) then Start := FHitPos;
      P := Start; while (P>0) and (Copy(S,P,Length(Q))<>Q) do Dec(P);
    end;
    if P>0 then begin
      FHitChapter := C; FHitPos := P-1; FText.SelStart := FHitPos;
      FText.SelLength := Length(Q);
      FText.Perform(EM_HIDESELECTION, 0, 0);
      FText.Perform(EM_SCROLLCARET, 0, 0);
      FText.Invalidate;
      FStatus.Caption := 'Fundstelle: '+FChapters[C]; Exit;
    end;
    C := (C+Direction+FContent.Count) mod FContent.Count;
  end;
  FNav.ItemIndex := OriginalChapter;
  RenderChapter(OriginalChapter);
  FHitChapter := -1; FHitPos := -1;
  FStatus.Caption := 'Keine Fundstelle.';
  finally
    FSearching := False;
  end;
end;
procedure TAnleitung_Form.NextHit(Sender: TObject);
begin
  if FLastQuery <> FSearch.Text then SearchChanged(nil) else FindHit(1);
end;
procedure TAnleitung_Form.PrevHit(Sender: TObject);
begin
  if FLastQuery <> FSearch.Text then SearchChanged(nil) else FindHit(-1);
end;
procedure TAnleitung_Form.Button1Click(Sender: TObject); begin Close; end;
procedure TAnleitung_Form.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key=VK_ESCAPE then begin Key:=0; Close; end
  else if (Key=VK_F3) or ((Key=VK_RETURN) and FSearch.Focused) then begin
    if ssShift in Shift then PrevHit(nil) else NextHit(nil); Key:=0;
  end else if (Key=Ord('F')) and (Shift=[ssCtrl]) then begin FSearch.SetFocus; Key:=0; end;
end;
end.
