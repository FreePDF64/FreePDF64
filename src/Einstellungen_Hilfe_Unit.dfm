object Einstellungen_Hilfe_Form: TEinstellungen_Hilfe_Form
  Left = 0
  Top = 0
  Margins.Left = 4
  Margins.Top = 4
  Margins.Right = 4
  Margins.Bottom = 4
  BorderIcons = [biSystemMenu]
  Caption = 'Hilfe zu den Einstellungen'
  ClientHeight = 671
  ClientWidth = 1063
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -15
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  OnCreate = FormCreate
  OnKeyDown = FormKeyDown
  PixelsPerInch = 120
  TextHeight = 20
  object RichEdit1: TRichEdit
    Left = 0
    Top = 0
    Width = 1063
    Height = 635
    Margins.Left = 4
    Margins.Top = 4
    Margins.Right = 4
    Margins.Bottom = 4
    Align = alClient
    Color = clBtnFace
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -15
    Font.Name = 'Segoe UI'
    Font.Style = []
    Lines.Strings = (
      'Verschl'#252'sselung:'
      
        'PDF-Dateien verschl'#252'sseln mit 128-Bit RC4/AES oder 256-Bit AES' +
        '.'
      ''
      'Schriftarten/F'#252'llmuster:'
      
        'Gibt die Aufl'#246'sung (in dpi) der Schriftarten/F'#252'llmuster an, di' +
        'e konvertiert werden m'#252'ssen.'
      ''
      'Formatauswahl:'
      #8226#9'PS (Postscript) zu PDF, BMP, JPEG, PNG, TIFF, TXT.'
      
        #8226#9'PDF zu PDF-verschl'#252'sselt, PS, BMP, JPEG, PNG, TIFF, TXT, DOC' +
        'X.'
      #8226#9'TIFF (G6 - BW): G4 fax encoding, Schwarz/Weiss-Ausgabe.'
      
        #8226#9'TIFF (LZW - BW): LZW-kompatibel, komprimierte Schwarz/Weiss-' +
        'Ausgabe.'
      
        #8226#9'TIFF (uncompressed): 24-bit RGB, unkomprimierte Ausgabe (8 b' +
        'its per component).'
      #8226#9'BMP zu PDF.'
      #8226#9'JPEG zu PDF.'
      #8226#9'PNG zu PDF.'
      #8226#9'TIFF zu PDF.'
      
        'Hinweis: Ein Sternchen (*) hinter der Formatauswahl bedeutet, ' +
        'das dieses Format automatisch aufgrund der Dateiendung ausgew'#228 +
        'hlt wird (optional).'
      ''
      'PDF-Metadaten (die sogenannten PDFMarks):'
      
        #196'ndern von Titel, Verfasser, Thema, Schl'#252'sselw'#246'rter, Erstellda' +
        'tum, '#196'nderungsdatum, Anwendung.'
      ''
      'Distiller Parameter:'
      
        #8226#9'Default = mittelgro'#223'e PDFs, Acrobat 4 kompatibel (Farbe = 72' +
        ' dpi, Graustufen = 72 dpi, S/W = 300 dpi).'
      
        #8226#9'Screen Optimized = kleine PDFs, Acrobat 3 kompatibel (Farbe ' +
        '= 72 dpi, Graustufen = 72 dpi, S/W = 300 dpi).'
      
        #8226#9'eBook = f'#252'r PDFs, die vorwiegend am Bildschirm gelesen werde' +
        'n. Acrobat 4 kompatibel (Farbe = 150 dpi, Graustufen = 150 dpi' +
        ', S/W = 300 dpi).'
      
        #8226#9'Printer Optimized = speziell f'#252'r die Druckerausgabe (= gute ' +
        'Qualit'#228't). Acrobat 4 kompatibel (Farbe = 300 dpi, Graustufen =' +
        ' 300 dpi, S/W = 1200 dpi).'
      
        #8226#9'Prepress Optimized = speziell f'#252'r die Druckvorstufe (= h'#246'chs' +
        'te Qualit'#228't). Acrobat 4 kompatibel (Farbe = 300 dpi, Graustufe' +
        'n = 300 dpi, S/W = 1200 dpi).'
      ''
      'Ausgabe:'
      'DPI und Qualit'#228't f'#252'r BMP/JPEG/TIFF einstellen.'
      ''
      'PDF-Kompatibilit'#228'tslevel:'
      
        'Auswahl zwischen den verschiedenen Version PDF 1.4 bis PDF 1.7' +
        '. Auch Kompatibilit'#228'tsstufe genannt.'
      ''
      'Erstellen von PDF/A:'
      
        'PDF/A-1b bis PDF/A-3b ist ein Dateiformat zur Langzeitarchivie' +
        'rung. Ziel des PDF/A-Standards ist, dass PDF-Dokumente erstell' +
        't werden k'#246'nnen, deren visuelles Erscheinungsbild '#252'ber die Zei' +
        't erhalten bleibt.'
      
        #8226#9'PDF/A-1b - Konzentriert sich haupts'#228'chlich auf die Erhaltung' +
        ' der visuellen Darstellung eines Dokument.'
      
        #8226#9'PDF/A-2b - Enth'#228'lt mehrere Erg'#228'nzungen wie z.B. eine JPEG 20' +
        '00-Kompression, optionale Inhaltsebenen und PDF-Pakete. Integr' +
        'ation von Dateianh'#228'ngen m'#246'glich (sofern PDF/A-konform).'
      
        #8226#9'PDF/A-3b - Fast identisch mit PDF/A-2b. Der einzige Untersch' +
        'ied ist, dass er es erlaubt, beliebige Dateiformate in PDF/A-k' +
        'onforme Dateien zu integrieren.'
      ''
      'Erstellen von PDF/X:'
      
        #8226#9'PDF/X-3 ist ein Dateiformat f'#252'r den Austausch digitaler Druc' +
        'kvorlagen.'
      
        #8226#9'PDF/X-4a soll dem Anspruch an einen m'#246'glichst medienneutrale' +
        'n Austausch gerecht werden.'
      ''
      'Seiten automatisch drehen:'
      'Nein, Alle oder Seite f'#252'r Seite.'
      ''
      'Schnelle Webanzeige:'
      
        'PDF-Datei wird optimiert f'#252'r schnelle Webanzeige. Beachte, das' +
        's die Konvertierung dadurch etwas langsamer ist und die PDF-Da' +
        'tei in der Regel etwas gr'#246#223'er wird. Diese Option ist nicht mit' +
        ' der Erstellung einer verschl'#252'sselten (passwortgesch'#252'tzten) PD' +
        'F-Datei kompatibel.'
      ''
      'Erstellte Datei(en) anzeigen:'
      
        'PDF/PS/TXT/TIFF-Dateien werden direkt nach der Erstellung mit ' +
        'dem zugewiesenen Anzeiger ge'#246'ffnet.'
      ''
      'Vol. -> Systemklang nach Erstellung:'
      
        'Als akustischer Hinweis wird ein Systemklang nach der Erstellu' +
        'ng abgespielt. F'#252'r eigenen Sound einfach die beiden WAV-Dateie' +
        'n im Sounds-Verzeichnis von FreePDF64 austauschen. Das Anpasse' +
        'n der Lautst'#228'rke des Systemklangs ist mit dem SpinEdit im Eins' +
        'tellunsgfenster m'#246'glich oder direkt in der FreePDF64.ini: [For' +
        'mat] - [System Sound Volume 0-65535]. Wobei '#39'0'#39' Ton aus und '#39'6' +
        '5535'#39' Ton am lautesten bedeutet.'
      ''
      'PDF-Datei(en) komprimieren:'
      
        'Bei der Erstellung der PDF-Datei wird diese erst in eine Posts' +
        'cript-Datei (PS) umgewandelt und von dort wieder in eine PDF-D' +
        'atei. Diese Prozedur komprimiert die erstellte PDF-Datei meist' +
        ' um ein Vielfaches.'
      ''
      'Seiten entnehmen:'
      
        'Ausw'#228'hlen der Seiten, welche dann aus allen Formaten bei der E' +
        'rstellung entnommen werden.'
      ''
      'Datei vorne/hinten anf'#252'gen:'
      
        'Eine ausgew'#228'hlte Postscript- oder PDF-Datei als als erste und/' +
        'oder letzte Datei an die zu erstellende PDF-Datei anf'#252'gen. Geh' +
        't nur bei Formatauswahl: PS (Postscript)/PDF zu PDF.'
      ''
      'Zeichenketten:'
      
        'Entfernt definierte Zeichenketten aus dem beim Drucken ermitte' +
        'lten Dateinamen.'
      
        'Beispiel: Beim Drucken einer Word-Datei auf den FreePDF64 Post' +
        'Script-Drucker beginnt der Dateiname h'#228'ufig mit '#8222'Microsoft Wor' +
        'd - '#8220' und endet mit ".docx'#8220'. Werden diese beiden Zeichenketten' +
        ' hier eingetragen, entfernt FreePDF64 sie bei der PDF-Erstellu' +
        'ng automatisch. Aus dem Dateinamen "Microsoft Word - Testdatei' +
        '.docx'#8220' wird dadurch die PDF-Datei "Testdatei.pdf'#8220'.'
      ''
      #220'berwachung:'
      
        'Hier kann man die automatische '#220'berwachung aktivieren. Ein Goo' +
        'die des Programms!'
      
        'Das '#220'berwachungsverzeichnis (Standard: C:\FreePDF64\Quellverze' +
        'ichnis) wird auf jede neu eingehende Datei (oder mehrere) '#252'ber' +
        'wacht. Sobald dort eine Datei vorliegt, wird diese automatisch' +
        ' in das gew'#252'nschte Format erstellt. Der FreePDF64 Postscript-D' +
        'rucker druckt ebenso in das '#220'berwachungsverzeichnis! (siehe da' +
        'zu unter dem Men'#252'punkt Hilfe - FreePDF64-HowTo und dort Abschn' +
        'itt "Der FreePDF64 Postscript-Drucker"). Des Weiteren kann die' +
        ' Einstellung der Wartezeit bis zum Erstellvorgang angepa'#223't wer' +
        'den.'
      ''
      
        'HINWEIS bzgl. Entfernung des PDF-Passworts aus PDF-Dateien dur' +
        'ch erneute PDF-Erstellung mit FreePDF64:'
      #8226#9'128-Bit RC4 verschl'#252'sselt, mit Berechtigungspasswort: GEHT'
      
        #8226#9'128-Bit RC4 verschl'#252'sselt, mit Passwort zum '#214'ffnen des Dokum' +
        'ents: GEHT NICHT'
      #8226#9'128-Bit AES verschl'#252'sselt, mit Berechtigungspasswort: GEHT'
      
        #8226#9'128-Bit AES verschl'#252'sselt, mit Passwort zum '#214'ffnen des Dokum' +
        'ents: GEHT NICHT'
      #8226#9'256-Bit AES verschl'#252'sselt, mit Berechtigungspasswort: GEHT'
      
        #8226#9'256-Bit AES verschl'#252'sselt, mit Passwort zum '#214'ffnen des Dokum' +
        'ents: GEHT'
      
        '===> Daf'#252'r sollte man am besten die Funktion "PDF-Passwortschu' +
        'tz entfernen" (siehe in der Symbolleiste) nutzen!')
    ParentFont = False
    PlainText = True
    ReadOnly = True
    ScrollBars = ssVertical
    TabOrder = 0
    WantTabs = True
    WordWrap = True
  end
  object Button1: TButton
    Left = 0
    Top = 635
    Width = 1063
    Height = 36
    Margins.Left = 4
    Margins.Top = 4
    Margins.Right = 4
    Margins.Bottom = 4
    Align = alBottom
    Caption = 'Schlie'#223'en'
    TabOrder = 1
    OnClick = Button1Click
  end
end
