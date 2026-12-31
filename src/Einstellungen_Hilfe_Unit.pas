//
// Programmname: FreePDF64
//

unit Einstellungen_Hilfe_Unit;

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls;

type
  TEinstellungen_Hilfe_Form = class(TForm)
    RichEdit1: TRichEdit;
    Button1: TButton;
    procedure Button1Click(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    procedure FormatiereText(const AText: string; AAlle: Boolean = False);
    procedure FormatiereAufzaehlungen;
  end;

var
  Einstellungen_Hilfe_Form: TEinstellungen_Hilfe_Form;

implementation

{$R *.dfm}

procedure TEinstellungen_Hilfe_Form.Button1Click(Sender: TObject);
begin
  Close;
end;

procedure TEinstellungen_Hilfe_Form.FormatiereText(const AText: string;
  AAlle: Boolean);
var
  SuchPos, Gefunden, TextLaenge: Integer;
begin
  TextLaenge := RichEdit1.GetTextLen;
  SuchPos := 0;
  while SuchPos < TextLaenge do
  begin
    Gefunden := RichEdit1.FindText(AText, SuchPos, TextLaenge - SuchPos,
      [stMatchCase]);
    if Gefunden < 0 then
      Break;
    RichEdit1.SelStart := Gefunden;
    RichEdit1.SelLength := Length(AText);
    RichEdit1.SelAttributes.Style := [fsBold];
    if not AAlle then
      Break;
    SuchPos := Gefunden + Length(AText);
  end;
end;

procedure TEinstellungen_Hilfe_Form.FormatiereAufzaehlungen;
var
  MerkPos, SuchPos, TextLaenge: Integer;
begin
  // Wie in der Suche-Hilfe: haengender Einzug in typografischen Punkten.
  TextLaenge := RichEdit1.GetTextLen;
  SuchPos := 0;
  while SuchPos < TextLaenge do
  begin
    MerkPos := RichEdit1.FindText(#$2022, SuchPos, TextLaenge - SuchPos, []);
    if MerkPos < 0 then
      Break;
    RichEdit1.SelStart := MerkPos;
    RichEdit1.SelLength := 1;
    RichEdit1.Paragraph.LeftIndent := 12;
    RichEdit1.Paragraph.FirstIndent := -12;
    RichEdit1.Paragraph.TabCount := 1;
    RichEdit1.Paragraph.Tab[0] := 12;
    SuchPos := MerkPos + 1;
  end;
end;

procedure TEinstellungen_Hilfe_Form.FormCreate(Sender: TObject);
begin
  Position := poMainFormCenter;
  KeyPreview := True;
  BorderStyle := bsSizeable;

  RichEdit1.ScrollBars := ssVertical;
  RichEdit1.ReadOnly := True;
  RichEdit1.WordWrap := True;
  RichEdit1.PlainText := False;

  // Abschnittsueberschriften wie in der Suche-Hilfe hervorheben.
  FormatiereText('Verschlüsselung:');
  FormatiereText('Schriftarten/Füllmuster:');
  FormatiereText('Formatauswahl:');
  FormatiereText('PDF-Metadaten (die sogenannten PDFMarks):');
  FormatiereText('Distiller Parameter:');
  FormatiereText('Ausgabe:');
  FormatiereText('PDF-Kompatibilitätslevel:');
  FormatiereText('Erstellen von PDF/A:');
  FormatiereText('Erstellen von PDF/X:');
  FormatiereText('Seiten automatisch drehen:');
  FormatiereText('Schnelle Webanzeige:');
  FormatiereText('Erstellte Datei(en) anzeigen:');
  FormatiereText('Vol. -> Systemklang nach Erstellung:');
  FormatiereText('PDF-Datei(en) komprimieren:');
  FormatiereText('Seiten entnehmen:');
  FormatiereText('Datei vorne/hinten anfügen:');
  FormatiereText('Zeichenketten:');
  FormatiereText('Überwachung:');
  FormatiereText('HINWEIS bzgl. Entfernung des PDF-Passworts aus PDF-Dateien durch erneute PDF-Erstellung mit FreePDF64:');

  // Kennzeichnungen und Profilnamen hervorheben.
  FormatiereText('Hinweis:');
  FormatiereText('Beispiel:');
  FormatiereText('Default =');
  FormatiereText('Screen Optimized =');
  FormatiereText('eBook =');
  FormatiereText('Printer Optimized =');
  FormatiereText('Prepress Optimized =');
  FormatiereText('PDF/A-1b -');
  FormatiereText('PDF/A-2b -');
  FormatiereText('PDF/A-3b -');
  FormatiereText('PDF/X-3');
  FormatiereText('PDF/X-4a');
  FormatiereText('GEHT', True);
  FormatiereText('GEHT NICHT', True);
  FormatiereText('PDF-Passwortschutz entfernen');
  FormatiereAufzaehlungen;

  RichEdit1.SelStart := 0;
  RichEdit1.SelLength := 0;
end;

procedure TEinstellungen_Hilfe_Form.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

end.
