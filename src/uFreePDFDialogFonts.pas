unit uFreePDFDialogFonts;

interface

uses
  Vcl.Forms, Vcl.Graphics, System.UITypes;

procedure GetFreePDFDialogFont(out AName: string; out ASize: Integer;
  out AStyle: TFontStyles);
procedure SetFreePDFDialogFont(const AName: string; ASize: Integer;
  AStyle: TFontStyles);
procedure ApplyFreePDFDialogFont(AForm: TForm);
function ShowFreePDFDialog(AForm: TForm): Integer;

implementation

uses
  System.SysUtils, System.Math, System.IniFiles, System.TypInfo,
  Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls;

var
  Loaded: Boolean;
  DialogName: string;
  DialogSize: Integer;
  DialogStyle: TFontStyles;

procedure SetFreePDFDialogFont(const AName: string; ASize: Integer;
  AStyle: TFontStyles);
begin
  DialogName := AName;
  if (DialogName = '') or (Screen.Fonts.IndexOf(DialogName) < 0) then
    DialogName := 'Segoe UI';
  DialogSize := EnsureRange(ASize, 8, 10);
  DialogStyle := AStyle * [fsBold, fsItalic];
  Loaded := True;
end;

procedure LoadDialogFont;
var
  Ini: TIniFile;
  N: string;
  S, V: Integer;
  Styles: TFontStyles;
begin
  if Loaded then Exit;
  Ini := TIniFile.Create(ExtractFilePath(Application.ExeName) + 'FreePDF64.ini');
  try
    N := Ini.ReadString('InterfaceFonts', 'DialogName', 'Segoe UI');
    S := Ini.ReadInteger('InterfaceFonts', 'DialogSize', 9);
    V := Ini.ReadInteger('InterfaceFonts', 'DialogStyle', 0);
  finally
    Ini.Free;
  end;
  Styles := [];
  if (V and 1) <> 0 then Include(Styles, fsBold);
  if (V and 2) <> 0 then Include(Styles, fsItalic);
  SetFreePDFDialogFont(N, S, Styles);
end;

procedure GetFreePDFDialogFont(out AName: string; out ASize: Integer;
  out AStyle: TFontStyles);
begin
  LoadDialogFont;
  AName := DialogName;
  ASize := DialogSize;
  AStyle := DialogStyle;
end;

procedure ApplyFreePDFDialogFont(AForm: TForm);
  procedure ApplyFont(AFont: TFont);
  begin
    // Size ist in Punkt. VCL behaelt die DPI jedes einzelnen Controls.
    // Farben (z.B. Warnhinweise) und Zeichensatz bleiben unveraendert.
    if AFont.Name <> DialogName then AFont.Name := DialogName;
    if AFont.Size <> DialogSize then AFont.Size := DialogSize;
    if AFont.Style <> DialogStyle then AFont.Style := DialogStyle;
  end;
  procedure Visit(AParent: TWinControl);
  var
    I: Integer;
    C: TControl;
    P: PPropInfo;
    O: TObject;
  begin
    for I := 0 to AParent.ControlCount - 1 do
    begin
      C := AParent.Controls[I];
      // Dokument- und Protokolltexte sowie bewusst groessere Titel
      // besitzen eine eigene Typografie. Die Dialogbedienelemente dagegen
      // koennen im DFM ParentFont=False gesetzt haben.
      if not (C is TCustomMemo) and not (C is TCustomRichEdit) then
      begin
        P := GetPropInfo(C.ClassInfo, 'Font');
        if Assigned(P) then
        begin
          O := GetObjectProp(C, P);
          if O is TFont then
            if TFont(O).Size <= 10 then ApplyFont(TFont(O));
        end;
      end;
      if C is TWinControl then Visit(TWinControl(C));
    end;
  end;
begin
  if not Assigned(AForm) then Exit;
  LoadDialogFont;
  AForm.DisableAlign;
  try
    ApplyFont(AForm.Font);
    Visit(AForm);
  finally
    AForm.EnableAlign;
  end;
end;

function ShowFreePDFDialog(AForm: TForm): Integer;
begin
  ApplyFreePDFDialogFont(AForm);
  Result := AForm.ShowModal;
end;

end.
