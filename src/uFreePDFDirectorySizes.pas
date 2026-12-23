unit uFreePDFDirectorySizes;

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.SyncObjs,
  System.Generics.Collections;

type
  TDirectorySizeTask = record
    Path, Caption: string;
  end;

  TDirectorySizeUpdate = record
    Path, Caption, Display: string;
    Bytes: UInt64;
    HasSize, Partial: Boolean;
  end;

  IDirectorySizeJob = interface
    procedure Execute;
    procedure Cancel;
    function TryAppend(const Task: TDirectorySizeTask): Boolean;
    function ReadUpdates(out Done: Boolean): TArray<TDirectorySizeUpdate>;
  end;

function NewDirectorySizeJob(const Tasks: TArray<TDirectorySizeTask>): IDirectorySizeJob;
function DirectorySizeLongPath(const Path: string): string;
function DirectorySizeDisplayText(Bytes: UInt64): string;

implementation

type
  TDirectorySizeJob = class(TInterfacedObject, IDirectorySizeJob)
  private
    FLock: TObject;
    FTasks: TQueue<TDirectorySizeTask>;
    FUpdates: TQueue<TDirectorySizeUpdate>;
    FKnown: TDictionary<string, Byte>;
    FCancelled: Integer;
    FDone: Boolean;
    function Cancelled: Boolean;
    function NextTask(out Task: TDirectorySizeTask): Boolean;
    procedure Publish(const Task: TDirectorySizeTask; const Display: string;
      Bytes: UInt64 = 0; HasSize: Boolean = False; Partial: Boolean = False);
    function Measure(const Path: string; out Bytes: UInt64;
      out HasSize, Partial: Boolean): string;
  public
    constructor Create(const Tasks: TArray<TDirectorySizeTask>);
    destructor Destroy; override;
    procedure Execute;
    procedure Cancel;
    function TryAppend(const Task: TDirectorySizeTask): Boolean;
    function ReadUpdates(out Done: Boolean): TArray<TDirectorySizeUpdate>;
  end;

function DirSizeThreadErrorMode(NewMode: DWORD; OldMode: PDWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'SetThreadErrorMode';

function DirectorySizeLongPath(const Path: string): string;
begin
  Result := Path;
  if Path.StartsWith('\\?\') or Path.StartsWith('\\.\') then Exit;
  if Path.StartsWith('\\') then
    Result := '\\?\UNC\' + Copy(Path, 3, MaxInt)
  else if (Length(Path) >= 3) and (Path[2] = ':') and (Path[3] = '\') then
    Result := '\\?\' + Path;
end;

// Die Summe bleibt als UInt64 bytegenau; nur die Anzeige wird wie bei
// normalen Dateien auf die passende Einheit mit zwei Dezimalstellen gerundet.
function DirectorySizeDisplayText(Bytes: UInt64): string;
begin
  if Bytes < 1024 then
    Result := UIntToStr(Bytes) + ' Byte'
  else if Bytes < UInt64(1024) * 1024 then
    Result := FormatFloat('0.00', Bytes / 1024.0) + ' KB'
  else if Bytes < UInt64(1024) * 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0)) + ' MB'
  else if Bytes < UInt64(1024) * 1024 * 1024 * 1024 then
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0 * 1024.0)) + ' GB'
  else
    Result := FormatFloat('0.00', Bytes / (1024.0 * 1024.0 * 1024.0 * 1024.0)) + ' TB';
end;

function CanTraverse(const Data: TWin32FindData): Boolean;
begin
  // Keine Junctions, symbolischen Links, Mountpoints oder unbekannten
  // Verzeichnis-Reparse-Points verfolgen. Cloud-Platzhalter sind dagegen
  // normale logische Ordner; nur Metadaten auflisten, keine Dateien oeffnen.
  Result := ((Data.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) = 0) or
    ((Data.dwReserved0 and $FFFF0FFF) = $9000001A);
end;

constructor TDirectorySizeJob.Create(const Tasks: TArray<TDirectorySizeTask>);
var Task: TDirectorySizeTask;
begin
  inherited Create;
  FLock := TObject.Create;
  FTasks := TQueue<TDirectorySizeTask>.Create;
  FUpdates := TQueue<TDirectorySizeUpdate>.Create;
  FKnown := TDictionary<string, Byte>.Create;
  for Task in Tasks do TryAppend(Task);
end;

destructor TDirectorySizeJob.Destroy;
begin
  FKnown.Free;
  FUpdates.Free;
  FTasks.Free;
  FLock.Free;
  inherited;
end;

function TDirectorySizeJob.Cancelled: Boolean;
begin
  Result := TInterlocked.CompareExchange(FCancelled, 0, 0) <> 0;
end;

procedure TDirectorySizeJob.Cancel;
begin
  TInterlocked.Exchange(FCancelled, 1);
  TMonitor.Enter(FLock);
  try
    FTasks.Clear;
    FUpdates.Clear;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDirectorySizeJob.TryAppend(const Task: TDirectorySizeTask): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := not FDone and not Cancelled;
    if Result and not FKnown.ContainsKey(Task.Caption) then
    begin
      FKnown.Add(Task.Caption, 0);
      FTasks.Enqueue(Task);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDirectorySizeJob.NextTask(out Task: TDirectorySizeTask): Boolean;
begin
  TMonitor.Enter(FLock);
  try
    Result := not Cancelled and (FTasks.Count > 0);
    if Result then Task := FTasks.Dequeue
    else FDone := True;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TDirectorySizeJob.Publish(const Task: TDirectorySizeTask; const Display: string;
  Bytes: UInt64; HasSize, Partial: Boolean);
var Update: TDirectorySizeUpdate;
begin
  Update.Path := Task.Path;
  Update.Caption := Task.Caption;
  Update.Display := Display;
  Update.Bytes := Bytes;
  Update.HasSize := HasSize;
  Update.Partial := Partial;
  TMonitor.Enter(FLock);
  try
    if not Cancelled then FUpdates.Enqueue(Update);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDirectorySizeJob.ReadUpdates(out Done: Boolean): TArray<TDirectorySizeUpdate>;
var Count, I: Integer;
begin
  TMonitor.Enter(FLock);
  try
    Count := FUpdates.Count;
    // UI-Arbeit pro Timerdurchlauf begrenzen.
    if Count > 512 then Count := 512;
    SetLength(Result, Count);
    for I := 0 to Count - 1 do Result[I] := FUpdates.Dequeue;
    Done := FDone and (FUpdates.Count = 0);
  finally
    TMonitor.Exit(FLock);
  end;
end;

function TDirectorySizeJob.Measure(const Path: string; out Bytes: UInt64;
  out HasSize, Partial: Boolean): string;
var
  Pending: TStack<string>;
  Base, Name, Root: string;
  H: THandle;
  Data: TWin32FindData;
  FileBytes: UInt64;
  Enumerated: Boolean;
  ErrorCode: DWORD;
begin
  Result := '–';
  Bytes := 0;
  HasSize := False;
  Partial := False;
  if Cancelled then Exit;
  Root := DirectorySizeLongPath(ExcludeTrailingPathDelimiter(Path));
  H := Winapi.Windows.FindFirstFile(PChar(Root), Data);
  if H = INVALID_HANDLE_VALUE then Exit;
  Winapi.Windows.FindClose(H);
  // Archive im Shell-Namespace sind physische Dateien, keine Ordner.
  if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) = 0 then Exit('');
  if not CanTraverse(Data) then Exit;

  Bytes := 0;
  Partial := False;
  Enumerated := False;
  Pending := TStack<string>.Create;
  try
    Pending.Push(Root);
    // Iterativ, damit auch sehr tiefe Verzeichnisse den Thread-Stack nicht
    // erschoepfen. Jeweils nur ein offener FindFirstFile-Suchhandle.
    while (Pending.Count > 0) and not Cancelled do
    begin
      Base := IncludeTrailingPathDelimiter(Pending.Pop);
      H := Winapi.Windows.FindFirstFile(PChar(Base + '*'), Data);
      if H = INVALID_HANDLE_VALUE then
      begin
        ErrorCode := GetLastError;
        if ErrorCode <> ERROR_FILE_NOT_FOUND then Partial := True
        else
          // Je nach Dateisystem meldet ein leerer Ordner FILE_NOT_FOUND.
          // Einen verschwundenen/unlesbaren Ordner nicht als leer ausgeben.
          if GetFileAttributes(PChar(ExcludeTrailingPathDelimiter(Base))) = INVALID_FILE_ATTRIBUTES then
            Partial := True
          else Enumerated := True;
        Continue;
      end;
      Enumerated := True;
      try
        repeat
          if Cancelled then Exit;
          Name := string(PChar(@Data.cFileName[0]));
          if (Name <> '.') and (Name <> '..') then
          begin
            if (Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
            begin
              if CanTraverse(Data) then Pending.Push(Base + Name)
              else Partial := True;
            end
            else if ((Data.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) and
              ((Data.dwReserved0 and $20000000) <> 0) then
              Partial := True // Dateiverknuepfung, nicht das Ziel zaehlen.
            else
            begin
              FileBytes := (UInt64(Data.nFileSizeHigh) shl 32) or UInt64(Data.nFileSizeLow);
              if FileBytes > High(UInt64) - Bytes then
              begin
                Bytes := High(UInt64);
                Partial := True;
              end
              else Bytes := Bytes + FileBytes;
            end;
          end;
          if not Winapi.Windows.FindNextFile(H, Data) then
          begin
            if GetLastError <> ERROR_NO_MORE_FILES then Partial := True;
            Break;
          end;
        until False;
      finally
        Winapi.Windows.FindClose(H);
      end;
    end;
  finally
    Pending.Free;
  end;
  if Cancelled or not Enumerated then Exit;
  HasSize := True;
  Result := DirectorySizeDisplayText(Bytes);
  if Partial then Result := '≥ ' + Result;
end;

procedure TDirectorySizeJob.Execute;
var Task: TDirectorySizeTask; Display: string; Bytes: UInt64;
    HasSize, Partial: Boolean; OldMode: DWORD; ModeChanged: Boolean;
begin
  OldMode := 0;
  ModeChanged := DirSizeThreadErrorMode(SEM_FAILCRITICALERRORS, @OldMode);
  try
    while NextTask(Task) do
    begin
      Publish(Task, '…');
      Bytes := 0;
      HasSize := False;
      Partial := False;
      try
        Display := Measure(Task.Path, Bytes, HasSize, Partial);
      except
        Display := '–';
        HasSize := False;
      end;
      Publish(Task, Display, Bytes, HasSize, Partial);
    end;
  finally
    if ModeChanged then DirSizeThreadErrorMode(OldMode, nil);
    TMonitor.Enter(FLock);
    try
      FDone := True;
    finally
      TMonitor.Exit(FLock);
    end;
  end;
end;

function NewDirectorySizeJob(const Tasks: TArray<TDirectorySizeTask>): IDirectorySizeJob;
var Job: IDirectorySizeJob; Worker: TThread;
begin
  Job := TDirectorySizeJob.Create(Tasks);
  Worker := TThread.CreateAnonymousThread(
    procedure
    begin
      Job.Execute;
    end);
  Worker.Priority := tpLower;
  Worker.Start;
  Result := Job;
end;

end.
