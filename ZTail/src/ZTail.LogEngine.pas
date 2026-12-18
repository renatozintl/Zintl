unit ZTail.LogEngine;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  System.StrUtils,
  System.Math,
  ZTail.Settings,
  ZTail.EventLog;

type
  TLogEncoding = (leAuto, leUTF8, leANSI, leUTF16LE, leUTF16BE);

  TLogFileStatus = (
    lsClosed,
    lsActive,
    lsWaiting,    // File temporarily missing (e.g., during rotation)
    lsRotated,    // File was rotated/truncated and reloaded
    lsError
  );

  TFilterOptions = record
    Pattern: string;
    IsRegex: Boolean;
    CaseSensitive: Boolean;
    ExcludeMatch: Boolean;
    BookmarksOnly: Boolean;
    function IsActive: Boolean;
    function Equals(const Other: TFilterOptions): Boolean;
  end;

  TSearchOptions = record
    Pattern: string;
    IsRegex: Boolean;
    CaseSensitive: Boolean;
    function IsActive: Boolean;
  end;

  TSearchSpan = record
    StartPos: Integer; // 1-based char index in line
    Length: Integer;
  end;

  TPollResult = record
    Changed: Boolean;
    Rotated: Boolean;
    NewLinesCount: Integer;
    ErrorRuleHit: Boolean;
  end;

  TLogEngine = class
  private
    const
      SCAN_BUFFER_SIZE = 1024 * 1024; // 1 MB chunked scan buffer
      PAGE_SIZE = 65536;              // 64 KB LRU read page
      MAX_CACHE_PAGES = 16;           // 1 MB total read cache per tab
      MAX_LINE_BYTES = 131072;        // 128 KB max single line decode safety cap
    type
      TCachePage = record
        PageOffset: Int64;
        ValidBytes: Integer;
        LastUsedTick: UInt64;
        Data: TBytes;
      end;
  private
    FFilePath: string;
    FHandle: THandle;
    FFileSize: Int64;
    FVolumeSerial: DWORD;
    FFileIndexHigh: DWORD;
    FFileIndexLow: DWORD;
    FStatus: TLogFileStatus;
    FLastError: string;
    FEncoding: TLogEncoding;
    FDetectedEncoding: TLogEncoding;
    FBomSize: Integer;

    // Line start offsets (0-based index -> byte offset in file).
    // FLineCount lines: line i occupies [FOffsets[i], FOffsets[i+1]) (or FFileSize for last)
    FOffsets: TArray<Int64>;
    FLineCount: Integer;
    FLastScannedOffset: Int64;
    FLastByteWasLF: Boolean;

    // Virtual baseline ("Clear View" hides lines < FBaseLineIndex)
    FBaseLineIndex: Integer;

    // Native Windows Event Log live stream mode
    FIsEventLog: Boolean;
    FEventChannel: string;
    FLastEventRecordId: UInt64;
    FLastEventPollTick: UInt64;
    FEventLines: TArray<string>;
    FEventXmls: TArray<string>;

    // LRU Page Cache for ultra-fast virtual scrolling
    FCache: array[0..MAX_CACHE_PAGES - 1] of TCachePage;
    FCacheClock: UInt64;

    // Bookmarks (real 0-based line index -> True)
    FBookmarks: TDictionary<Integer, Boolean>;

    // Filtering
    FFilter: TFilterOptions;
    FFilterRegex: TRegEx;
    FFilterRegexValid: Boolean;
    FFilteredLines: TArray<Integer>;
    FFilteredCount: Integer;

    // Search
    FSearch: TSearchOptions;
    FSearchRegex: TRegEx;
    FSearchRegexValid: Boolean;
    FSearchMatchRows: TArray<Integer>; // visible row indices that match
    FSearchMatchCount: Integer;
    FSearchTotalOccurrences: Integer;
    FSearchDirty: Boolean;

    // Strict UTF-8 decoder (raises on invalid sequence so Auto falls back to ANSI)
    FStrictUTF8: TUTF8Encoding;
    FANSIEncoding: TEncoding;

    procedure ResetCache;
    procedure CloseHandleOnly;
    function OpenInternal: Boolean;
    function EnsureHandleOpen: Boolean;
    procedure DetectBomAndEncoding;
    procedure EnsureOffsetsCapacity(Needed: Integer);
    procedure AppendOffset(Offset: Int64);
    procedure ScanRange(StartOffset, EndOffset: Int64);
    procedure ScanRangeUTF16(StartOffset, EndOffset: Int64; BigEndian: Boolean);
    function ReadBytesCached(Offset: Int64; Count: Integer; out OutBuf: TBytes): Integer;
    function DecodeLineBytes(const Buf: TBytes; Len: Integer): string;
    function LineMatchesFilter(RealLineIdx: Integer; const LineText: string): Boolean;
    procedure CompileFilterRegex;
    procedure CompileSearchRegex;
    procedure EnsureFilteredCapacity(Needed: Integer);
    procedure AppendFilteredLine(RealLineIdx: Integer);
    procedure AppendSearchMatchRow(VisibleRow: Integer; OccurrencesInRow: Integer);
    function CountSearchOccurrencesInLine(const LineText: string): Integer;
    function CheckPathIdentityChanged(out CurrentSize: Int64): Boolean;
  public
    constructor Create;
    destructor Destroy; override;

    function OpenFile(const AFilePath: string): Boolean;
    function OpenEventLog(const ChannelName: string; InitialMaxEvents: Integer = 500): Boolean;
    procedure Close;
    procedure Reload;
    function PollChanges(ActiveProfile: THighlightProfile = nil): TPollResult;

    // Line access
    function VisibleLineCount: Integer;
    function VisibleRowToRealLine(VisibleRow: Integer): Integer;
    function RealLineToVisibleRow(RealLineIdx: Integer): Integer;
    function GetRealLine(RealLineIdx: Integer): string;
    function GetRealLineInspectText(RealLineIdx: Integer): string;
    function GetVisibleLine(VisibleRow: Integer): string;
    function GetLineByteOffset(RealLineIdx: Integer): Int64;
    function GetLineByteLength(RealLineIdx: Integer): Integer;

    // Clear View (virtual baseline)
    procedure ClearViewToEnd;
    procedure ResetClearView;

    // Encoding
    procedure SetEncoding(AEncoding: TLogEncoding);
    function GetEffectiveEncodingName: string;

    // Filter
    procedure SetFilter(const AFilter: TFilterOptions);
    procedure RebuildFilter;

    // Bookmarks
    function IsBookmarked(RealLineIdx: Integer): Boolean;
    procedure ToggleBookmark(RealLineIdx: Integer);
    procedure ClearBookmarks;
    function BookmarkCount: Integer;
    function FindNextBookmarkVisibleRow(CurrentVisibleRow: Integer; ForwardDir: Boolean): Integer;

    // Search
    procedure SetSearch(const ASearch: TSearchOptions);
    procedure RebuildSearch;
    function FindSearchSpans(const LineText: string): TArray<TSearchSpan>;
    function FindNextSearchRow(CurrentVisibleRow: Integer; ForwardDir: Boolean; out MatchIndex: Integer): Integer;

    // Export / Copy helpers
    function CollectVisibleLinesText(MaxLines: Integer = 50000): string;
    procedure ExportVisibleLinesToFile(const DestFile: string);

    property FilePath: string read FFilePath;
    property IsEventLog: Boolean read FIsEventLog;
    property EventChannel: string read FEventChannel;
    property FileSize: Int64 read FFileSize;
    property TotalLineCount: Integer read FLineCount;
    property BaseLineIndex: Integer read FBaseLineIndex;
    property Status: TLogFileStatus read FStatus;
    property LastError: string read FLastError;
    property Encoding: TLogEncoding read FEncoding;
    property DetectedEncoding: TLogEncoding read FDetectedEncoding;
    property Filter: TFilterOptions read FFilter;
    property Search: TSearchOptions read FSearch;
    property SearchMatchRowCount: Integer read FSearchMatchCount;
    property SearchTotalOccurrences: Integer read FSearchTotalOccurrences;
  end;

function FormatFileSize(Bytes: Int64): string;

implementation

uses
  System.IOUtils;

function FormatFileSize(Bytes: Int64): string;
const
  KB = Int64(1024);
  MB = KB * 1024;
  GB = MB * 1024;
begin
  if Bytes < KB then
    Result := Format('%d B', [Bytes])
  else if Bytes < MB then
    Result := Format('%.1f KB', [Bytes / KB])
  else if Bytes < GB then
    Result := Format('%.2f MB', [Bytes / MB])
  else
    Result := Format('%.2f GB', [Bytes / GB]);
end;

{ TFilterOptions }

function TFilterOptions.IsActive: Boolean;
begin
  Result := (Pattern <> '') or BookmarksOnly;
end;

function TFilterOptions.Equals(const Other: TFilterOptions): Boolean;
begin
  Result := (Pattern = Other.Pattern) and
            (IsRegex = Other.IsRegex) and
            (CaseSensitive = Other.CaseSensitive) and
            (ExcludeMatch = Other.ExcludeMatch) and
            (BookmarksOnly = Other.BookmarksOnly);
end;

{ TSearchOptions }

function TSearchOptions.IsActive: Boolean;
begin
  Result := Pattern <> '';
end;

{ TLogEngine }

constructor TLogEngine.Create;
begin
  inherited Create;
  FHandle := INVALID_HANDLE_VALUE;
  FStatus := lsClosed;
  FEncoding := leAuto;
  FDetectedEncoding := leUTF8;
  FBookmarks := TDictionary<Integer, Boolean>.Create;
  FStrictUTF8 := TUTF8Encoding.Create(CP_UTF8, MB_ERR_INVALID_CHARS, 0);
  FANSIEncoding := TEncoding.ANSI;
  ResetCache;
end;

destructor TLogEngine.Destroy;
begin
  Close;
  FStrictUTF8.Free;
  FBookmarks.Free;
  inherited;
end;

procedure TLogEngine.ResetCache;
var
  I: Integer;
begin
  FCacheClock := 0;
  for I := 0 to MAX_CACHE_PAGES - 1 do
  begin
    FCache[I].PageOffset := -1;
    FCache[I].ValidBytes := 0;
    FCache[I].LastUsedTick := 0;
  end;
end;

procedure TLogEngine.CloseHandleOnly;
begin
  if FHandle <> INVALID_HANDLE_VALUE then
  begin
    CloseHandle(FHandle);
    FHandle := INVALID_HANDLE_VALUE;
  end;
end;

procedure TLogEngine.Close;
begin
  CloseHandleOnly;
  FFilePath := '';
  FFileSize := 0;
  FLineCount := 0;
  FOffsets := nil;
  FLastScannedOffset := 0;
  FLastByteWasLF := True;
  FBaseLineIndex := 0;
  FIsEventLog := False;
  FEventChannel := '';
  FLastEventRecordId := 0;
  FLastEventPollTick := 0;
  FEventLines := nil;
  FEventXmls := nil;
  FBookmarks.Clear;
  FFilteredLines := nil;
  FFilteredCount := 0;
  FSearchMatchRows := nil;
  FSearchMatchCount := 0;
  FSearchTotalOccurrences := 0;
  FStatus := lsClosed;
  FLastError := '';
  ResetCache;
end;

function TLogEngine.EnsureHandleOpen: Boolean;
begin
  if FHandle <> INVALID_HANDLE_VALUE then
    Exit(True);
  if FFilePath = '' then
    Exit(False);
  FHandle := CreateFile(
    PChar(FFilePath),
    GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil,
    OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN,
    0
  );
  Result := FHandle <> INVALID_HANDLE_VALUE;
end;

function TLogEngine.OpenInternal: Boolean;
var
  Info: TByHandleFileInformation;
  SizeLarge: LARGE_INTEGER;
begin
  CloseHandleOnly;
  FHandle := CreateFile(
    PChar(FFilePath),
    GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil,
    OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN,
    0
  );
  if FHandle = INVALID_HANDLE_VALUE then
  begin
    FLastError := SysErrorMessage(GetLastError);
    Exit(False);
  end;

  if GetFileInformationByHandle(FHandle, Info) then
  begin
    FVolumeSerial := Info.dwVolumeSerialNumber;
    FFileIndexHigh := Info.nFileIndexHigh;
    FFileIndexLow := Info.nFileIndexLow;
  end;

  SizeLarge.QuadPart := 0;
  if GetFileSizeEx(FHandle, SizeLarge.QuadPart) then
    FFileSize := SizeLarge.QuadPart
  else
    FFileSize := 0;

  Result := True;
end;

procedure TLogEngine.DetectBomAndEncoding;
var
  Buf: array[0..3] of Byte;
  BytesRead: DWORD;
  ZeroPos: LARGE_INTEGER;
begin
  FBomSize := 0;
  FDetectedEncoding := leUTF8;
  if (FHandle = INVALID_HANDLE_VALUE) or (FFileSize = 0) then
    Exit;

  ZeroPos.QuadPart := 0;
  SetFilePointerEx(FHandle, ZeroPos.QuadPart, nil, FILE_BEGIN);
  BytesRead := 0;
  if ReadFile(FHandle, Buf, SizeOf(Buf), BytesRead, nil) then
  begin
    if (BytesRead >= 3) and (Buf[0] = $EF) and (Buf[1] = $BB) and (Buf[2] = $BF) then
    begin
      FBomSize := 3;
      FDetectedEncoding := leUTF8;
    end
    else if (BytesRead >= 2) and (Buf[0] = $FF) and (Buf[1] = $FE) then
    begin
      FBomSize := 2;
      FDetectedEncoding := leUTF16LE;
    end
    else if (BytesRead >= 2) and (Buf[0] = $FE) and (Buf[1] = $FF) then
    begin
      FBomSize := 2;
      FDetectedEncoding := leUTF16BE;
    end;
  end;
end;

function TLogEngine.OpenFile(const AFilePath: string): Boolean;
begin
  Close;
  FFilePath := AFilePath;
  if not OpenInternal then
  begin
    FStatus := lsError;
    Exit(False);
  end;

  DetectBomAndEncoding;
  FLastScannedOffset := FBomSize;
  FLastByteWasLF := True;
  FLineCount := 0;
  FBaseLineIndex := 0;

  if FFileSize > FBomSize then
    ScanRange(FBomSize, FFileSize);
  CloseHandleOnly;

  FStatus := lsActive;
  RebuildFilter;
  if FSearch.IsActive then
    RebuildSearch;
  Result := True;
end;

function TLogEngine.OpenEventLog(const ChannelName: string; InitialMaxEvents: Integer): Boolean;
var
  Events: TArray<TWinEventItem>;
  Err: string;
  I: Integer;
begin
  Close;
  if not QueryEventLog(ChannelName, 0, InitialMaxEvents, Events, Err) then
  begin
    FLastError := Err;
    FStatus := lsError;
    Exit(False);
  end;

  FIsEventLog := True;
  FEventChannel := ChannelName;
  FFilePath := 'EventLog://' + ChannelName;
  FLineCount := Length(Events);
  SetLength(FEventLines, FLineCount);
  SetLength(FEventXmls, FLineCount);
  FFileSize := 0;
  FLastEventRecordId := 0;

  for I := 0 to FLineCount - 1 do
  begin
    FEventLines[I] := Events[I].DisplayLine;
    FEventXmls[I] := Events[I].RawXml;
    Inc(FFileSize, Length(Events[I].RawXml) * SizeOf(Char));
    if Events[I].RecordId > FLastEventRecordId then
      FLastEventRecordId := Events[I].RecordId;
  end;

  FLastEventPollTick := GetTickCount64;
  FStatus := lsActive;
  RebuildFilter;
  if FSearch.IsActive then
    RebuildSearch;
  Result := True;
end;

procedure TLogEngine.Reload;
var
  SavedPath, SavedChannel: string;
  SavedIsEvt: Boolean;
  SavedEnc: TLogEncoding;
  SavedFilter: TFilterOptions;
  SavedSearch: TSearchOptions;
begin
  SavedPath := FFilePath;
  SavedChannel := FEventChannel;
  SavedIsEvt := FIsEventLog;
  SavedEnc := FEncoding;
  SavedFilter := FFilter;
  SavedSearch := FSearch;
  FEncoding := SavedEnc;
  FFilter := SavedFilter;
  FSearch := SavedSearch;
  if SavedIsEvt and (SavedChannel <> '') then
    OpenEventLog(SavedChannel, 500)
  else if SavedPath <> '' then
    OpenFile(SavedPath);
end;

procedure TLogEngine.EnsureOffsetsCapacity(Needed: Integer);
var
  NewCap: Integer;
begin
  if Length(FOffsets) >= Needed then
    Exit;
  NewCap := Length(FOffsets);
  if NewCap < 4096 then
    NewCap := 4096;
  while NewCap < Needed do
    NewCap := NewCap * 2;
  SetLength(FOffsets, NewCap);
end;

procedure TLogEngine.AppendOffset(Offset: Int64);
begin
  EnsureOffsetsCapacity(FLineCount + 1);
  FOffsets[FLineCount] := Offset;
  Inc(FLineCount);
end;

procedure TLogEngine.ScanRange(StartOffset, EndOffset: Int64);
var
  EffEnc: TLogEncoding;
  Buf: TBytes;
  PosOff, Remaining: Int64;
  ToRead, BytesRead: DWORD;
  I: Integer;
  P: PByte;
begin
  if (FHandle = INVALID_HANDLE_VALUE) or (EndOffset <= StartOffset) then
    Exit;

  EffEnc := FEncoding;
  if EffEnc = leAuto then
    EffEnc := FDetectedEncoding;

  if (EffEnc = leUTF16LE) or (EffEnc = leUTF16BE) then
  begin
    ScanRangeUTF16(StartOffset, EndOffset, EffEnc = leUTF16BE);
    Exit;
  end;

  SetLength(Buf, SCAN_BUFFER_SIZE);
  PosOff := StartOffset;
  SetFilePointerEx(FHandle, PosOff, nil, FILE_BEGIN);

  while PosOff < EndOffset do
  begin
    Remaining := EndOffset - PosOff;
    if Remaining > SCAN_BUFFER_SIZE then
      ToRead := SCAN_BUFFER_SIZE
    else
      ToRead := DWORD(Remaining);

    BytesRead := 0;
    if (not ReadFile(FHandle, Buf[0], ToRead, BytesRead, nil)) or (BytesRead = 0) then
      Break;

    P := @Buf[0];
    for I := 0 to Integer(BytesRead) - 1 do
    begin
      if FLastByteWasLF then
      begin
        AppendOffset(PosOff + I);
        FLastByteWasLF := False;
      end;
      if P[I] = 10 then // LF (#10)
        FLastByteWasLF := True;
    end;

    Inc(PosOff, BytesRead);
  end;

  FLastScannedOffset := PosOff;
end;

procedure TLogEngine.ScanRangeUTF16(StartOffset, EndOffset: Int64; BigEndian: Boolean);
var
  Buf: TBytes;
  PosOff, Remaining: Int64;
  ToRead, BytesRead: DWORD;
  I: Integer;
  W: Word;
begin
  SetLength(Buf, SCAN_BUFFER_SIZE);
  PosOff := StartOffset;
  SetFilePointerEx(FHandle, PosOff, nil, FILE_BEGIN);

  while PosOff + 1 < EndOffset do
  begin
    Remaining := EndOffset - PosOff;
    if Remaining > SCAN_BUFFER_SIZE then
      ToRead := SCAN_BUFFER_SIZE
    else
      ToRead := DWORD(Remaining and (not Int64(1)));
    if ToRead < 2 then
      Break;

    BytesRead := 0;
    if (not ReadFile(FHandle, Buf[0], ToRead, BytesRead, nil)) or (BytesRead < 2) then
      Break;

    I := 0;
    while I + 1 < Integer(BytesRead) do
    begin
      if FLastByteWasLF then
      begin
        AppendOffset(PosOff + I);
        FLastByteWasLF := False;
      end;
      if BigEndian then
        W := (Word(Buf[I]) shl 8) or Word(Buf[I + 1])
      else
        W := Word(Buf[I]) or (Word(Buf[I + 1]) shl 8);
      if W = 10 then
        FLastByteWasLF := True;
      Inc(I, 2);
    end;
    Inc(PosOff, BytesRead);
  end;

  FLastScannedOffset := PosOff;
end;

function TLogEngine.CheckPathIdentityChanged(out CurrentSize: Int64): Boolean;
var
  ProbeHandle: THandle;
  Info: TByHandleFileInformation;
  SizeLarge: LARGE_INTEGER;
begin
  Result := False;
  CurrentSize := FFileSize;

  // Probe the path on disk to detect file rename/recreation/size without locking
  ProbeHandle := CreateFile(
    PChar(FFilePath),
    GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil,
    OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL,
    0
  );

  if ProbeHandle = INVALID_HANDLE_VALUE then
  begin
    // File disappeared from path (mid-rotation or deleted)
    FStatus := lsWaiting;
    Exit(False);
  end;

  try
    if GetFileInformationByHandle(ProbeHandle, Info) then
    begin
      if (Info.dwVolumeSerialNumber <> FVolumeSerial) or
         (Info.nFileIndexHigh <> FFileIndexHigh) or
         (Info.nFileIndexLow <> FFileIndexLow) then
      begin
        Exit(True); // New file created at the same path -> rotated!
      end;
    end;

    SizeLarge.QuadPart := 0;
    if GetFileSizeEx(ProbeHandle, SizeLarge.QuadPart) then
      CurrentSize := SizeLarge.QuadPart;
  finally
    CloseHandle(ProbeHandle);
  end;
end;

function TLogEngine.PollChanges(ActiveProfile: THighlightProfile): TPollResult;
var
  CurrentSize: Int64;
  PrevLineCount, PrevFilteredCount, I, RealIdx, Occ, NewCap: Integer;
  LineText, Err: string;
  R: THighlightRule;
  Rotated: Boolean;
  NewEvents: TArray<TWinEventItem>;
  NowTick: UInt64;
begin
  Result.Changed := False;
  Result.Rotated := False;
  Result.NewLinesCount := 0;
  Result.ErrorRuleHit := False;

  if FIsEventLog then
  begin
    NowTick := GetTickCount64;
    if (NowTick - FLastEventPollTick) < 900 then
      Exit;
    FLastEventPollTick := NowTick;

    if not QueryEventLog(FEventChannel, FLastEventRecordId, 200, NewEvents, Err) then
      Exit;
    if Length(NewEvents) = 0 then
      Exit;

    PrevLineCount := FLineCount;
    NewCap := Length(FEventLines);
    if NewCap < FLineCount + Length(NewEvents) then
    begin
      if NewCap < 512 then NewCap := 512;
      while NewCap < FLineCount + Length(NewEvents) do
        NewCap := NewCap * 2;
      SetLength(FEventLines, NewCap);
      SetLength(FEventXmls, NewCap);
    end;

    for I := 0 to High(NewEvents) do
    begin
      FEventLines[FLineCount] := NewEvents[I].DisplayLine;
      FEventXmls[FLineCount] := NewEvents[I].RawXml;
      Inc(FFileSize, Length(NewEvents[I].RawXml) * SizeOf(Char));
      if NewEvents[I].RecordId > FLastEventRecordId then
        FLastEventRecordId := NewEvents[I].RecordId;
      Inc(FLineCount);
    end;

    Result.Changed := True;
    Result.NewLinesCount := FLineCount - PrevLineCount;

    for RealIdx := Max(FBaseLineIndex, PrevLineCount) to FLineCount - 1 do
    begin
      LineText := FEventLines[RealIdx];
      if FFilter.IsActive then
      begin
        if LineMatchesFilter(RealIdx, LineText) then
        begin
          AppendFilteredLine(RealIdx);
          if FSearch.IsActive then
          begin
            Occ := CountSearchOccurrencesInLine(LineText);
            if Occ > 0 then
              AppendSearchMatchRow(FFilteredCount - 1, Occ);
          end;
        end;
      end
      else if FSearch.IsActive then
      begin
        Occ := CountSearchOccurrencesInLine(LineText);
        if Occ > 0 then
          AppendSearchMatchRow(RealIdx - FBaseLineIndex, Occ);
      end;

      if (not Result.ErrorRuleHit) and (ActiveProfile <> nil) then
      begin
        for R in ActiveProfile.Rules do
          if R.Enabled and R.IsErrorAlert and R.Matches(LineText) then
          begin
            Result.ErrorRuleHit := True;
            Break;
          end;
      end;
    end;
    Exit;
  end;

  if FFilePath = '' then
    Exit;

  // If previously waiting or error, try to reopen
  if (FStatus = lsWaiting) or (FStatus = lsError) then
  begin
    if FileExists(FFilePath) then
    begin
      if OpenInternal then
      begin
        try
          DetectBomAndEncoding;
          FLineCount := 0;
          FBaseLineIndex := 0;
          FBookmarks.Clear;
          FLastScannedOffset := FBomSize;
          FLastByteWasLF := True;
          ResetCache;
          if FFileSize > FBomSize then
            ScanRange(FBomSize, FFileSize);
        finally
          CloseHandleOnly;
        end;
        FStatus := lsRotated;
        RebuildFilter;
        if FSearch.IsActive then
          RebuildSearch;
        Result.Changed := True;
        Result.Rotated := True;
        Result.NewLinesCount := FLineCount;
      end;
    end;
    Exit;
  end;

  Rotated := CheckPathIdentityChanged(CurrentSize);
  if FStatus = lsWaiting then
    Exit;

  if Rotated or (CurrentSize < FFileSize) then
  begin
    // File was rotated or truncated -> reopen cleanly from start
    if OpenInternal then
    begin
      try
        DetectBomAndEncoding;
        FLineCount := 0;
        FBaseLineIndex := 0;
        FBookmarks.Clear;
        FLastScannedOffset := FBomSize;
        FLastByteWasLF := True;
        ResetCache;
        if FFileSize > FBomSize then
          ScanRange(FBomSize, FFileSize);
      finally
        CloseHandleOnly;
      end;
      FStatus := lsRotated;
      RebuildFilter;
      if FSearch.IsActive then
        RebuildSearch;
      Result.Changed := True;
      Result.Rotated := True;
      Result.NewLinesCount := FLineCount;
    end
    else
      FStatus := lsWaiting;
    Exit;
  end;

  if CurrentSize > FFileSize then
  begin
    PrevLineCount := FLineCount;
    PrevFilteredCount := FFilteredCount;

    // Invalidate cache page covering the old EOF because bytes were appended there
    for I := 0 to MAX_CACHE_PAGES - 1 do
      if (FCache[I].PageOffset >= 0) and
         (FCache[I].PageOffset + PAGE_SIZE >= FFileSize) then
        FCache[I].PageOffset := -1;

    FFileSize := CurrentSize;
    if EnsureHandleOpen then
    begin
      try
        ScanRange(FLastScannedOffset, FFileSize);
      finally
        CloseHandleOnly;
      end;
    end;
    if FStatus = lsRotated then
      FStatus := lsActive;

    Result.Changed := True;
    Result.NewLinesCount := FLineCount - PrevLineCount;

    // Incremental update of filter, search, and error-alert detection
    if Result.NewLinesCount > 0 then
    begin
      for RealIdx := Max(FBaseLineIndex, PrevLineCount) to FLineCount - 1 do
      begin
        LineText := '';
        if FFilter.IsActive then
        begin
          LineText := GetRealLine(RealIdx);
          if LineMatchesFilter(RealIdx, LineText) then
          begin
            AppendFilteredLine(RealIdx);
            if FSearch.IsActive then
            begin
              Occ := CountSearchOccurrencesInLine(LineText);
              if Occ > 0 then
                AppendSearchMatchRow(FFilteredCount - 1, Occ);
            end;
          end;
        end
        else if FSearch.IsActive then
        begin
          LineText := GetRealLine(RealIdx);
          Occ := CountSearchOccurrencesInLine(LineText);
          if Occ > 0 then
            AppendSearchMatchRow(RealIdx - FBaseLineIndex, Occ);
        end;

        // Check if any ErrorAlert rule matched (for tab indicator badge)
        if (not Result.ErrorRuleHit) and (ActiveProfile <> nil) then
        begin
          if LineText = '' then
            LineText := GetRealLine(RealIdx);
          for R in ActiveProfile.Rules do
            if R.Enabled and R.IsErrorAlert and R.Matches(LineText) then
            begin
              Result.ErrorRuleHit := True;
              Break;
            end;
        end;
      end;

      if (FFilter.IsActive) and (FFilteredCount = PrevFilteredCount) then
        Result.Changed := True;
    end;
  end;
end;

function TLogEngine.ReadBytesCached(Offset: Int64; Count: Integer; out OutBuf: TBytes): Integer;
var
  PageOff: Int64;
  PageIdx, BestSlot, I, InPageOff, CopyLen, Written: Integer;
  OldestTick: UInt64;
  BytesRead: DWORD;
  OpenedLocally: Boolean;
begin
  Result := 0;
  if (FFilePath = '') or (Count <= 0) or (Offset >= FFileSize) then
    Exit;

  if Offset + Count > FFileSize then
    Count := Integer(FFileSize - Offset);
  if Count <= 0 then
    Exit;

  SetLength(OutBuf, Count);
  Written := 0;
  OpenedLocally := False;
  try
    while Written < Count do
    begin
      PageOff := ((Offset + Written) div PAGE_SIZE) * PAGE_SIZE;
      PageIdx := -1;
      for I := 0 to MAX_CACHE_PAGES - 1 do
        if FCache[I].PageOffset = PageOff then
        begin
          PageIdx := I;
          Break;
        end;

      if PageIdx < 0 then
      begin
        if FHandle = INVALID_HANDLE_VALUE then
        begin
          if not EnsureHandleOpen then
            Break;
          OpenedLocally := True;
        end;

        // Evict LRU slot
        BestSlot := 0;
        OldestTick := High(UInt64);
        for I := 0 to MAX_CACHE_PAGES - 1 do
        begin
          if FCache[I].PageOffset < 0 then
          begin
            BestSlot := I;
            Break;
          end;
          if FCache[I].LastUsedTick < OldestTick then
          begin
            OldestTick := FCache[I].LastUsedTick;
            BestSlot := I;
          end;
        end;

        PageIdx := BestSlot;
        if Length(FCache[PageIdx].Data) < PAGE_SIZE then
          SetLength(FCache[PageIdx].Data, PAGE_SIZE);

        SetFilePointerEx(FHandle, PageOff, nil, FILE_BEGIN);
        BytesRead := 0;
        if ReadFile(FHandle, FCache[PageIdx].Data[0], PAGE_SIZE, BytesRead, nil) then
        begin
          FCache[PageIdx].PageOffset := PageOff;
          FCache[PageIdx].ValidBytes := Integer(BytesRead);
        end
        else
        begin
          FCache[PageIdx].PageOffset := -1;
          FCache[PageIdx].ValidBytes := 0;
          Break;
        end;
      end;

      Inc(FCacheClock);
      FCache[PageIdx].LastUsedTick := FCacheClock;

      InPageOff := Integer((Offset + Written) - PageOff);
      if InPageOff >= FCache[PageIdx].ValidBytes then
        Break;

      CopyLen := Min(Count - Written, FCache[PageIdx].ValidBytes - InPageOff);
      Move(FCache[PageIdx].Data[InPageOff], OutBuf[Written], CopyLen);
      Inc(Written, CopyLen);
    end;
  finally
    if OpenedLocally then
      CloseHandleOnly;
  end;

  Result := Written;
end;

function TLogEngine.DecodeLineBytes(const Buf: TBytes; Len: Integer): string;
var
  EffEnc: TLogEncoding;
  TrimLen: Integer;
begin
  if Len <= 0 then
    Exit('');

  EffEnc := FEncoding;
  if EffEnc = leAuto then
    EffEnc := FDetectedEncoding;

  // Strip trailing CR/LF
  TrimLen := Len;
  if (EffEnc = leUTF16LE) then
  begin
    while (TrimLen >= 2) and (Buf[TrimLen - 1] = 0) and
          ((Buf[TrimLen - 2] = 10) or (Buf[TrimLen - 2] = 13)) do
      Dec(TrimLen, 2);
    if TrimLen <= 0 then Exit('');
    Exit(TEncoding.Unicode.GetString(Buf, 0, TrimLen));
  end
  else if (EffEnc = leUTF16BE) then
  begin
    while (TrimLen >= 2) and (Buf[TrimLen - 2] = 0) and
          ((Buf[TrimLen - 1] = 10) or (Buf[TrimLen - 1] = 13)) do
      Dec(TrimLen, 2);
    if TrimLen <= 0 then Exit('');
    Exit(TEncoding.BigEndianUnicode.GetString(Buf, 0, TrimLen));
  end;

  while (TrimLen > 0) and ((Buf[TrimLen - 1] = 10) or (Buf[TrimLen - 1] = 13)) do
    Dec(TrimLen);
  if TrimLen <= 0 then
    Exit('');

  if FEncoding = leANSI then
    Exit(FANSIEncoding.GetString(Buf, 0, TrimLen))
  else if FEncoding = leUTF8 then
    Exit(TEncoding.UTF8.GetString(Buf, 0, TrimLen));

  // Auto mode: try strict UTF-8, fallback to ANSI (Windows-1252) cleanly
  try
    Result := FStrictUTF8.GetString(Buf, 0, TrimLen);
  except
    Result := FANSIEncoding.GetString(Buf, 0, TrimLen);
  end;
end;

function TLogEngine.GetLineByteOffset(RealLineIdx: Integer): Int64;
begin
  if FIsEventLog or (RealLineIdx < 0) or (RealLineIdx >= FLineCount) then
    Exit(0);
  Result := FOffsets[RealLineIdx];
end;

function TLogEngine.GetLineByteLength(RealLineIdx: Integer): Integer;
var
  StartOff, EndOff, Diff: Int64;
begin
  if (RealLineIdx < 0) or (RealLineIdx >= FLineCount) then
    Exit(0);
  if FIsEventLog then
    Exit(Length(FEventLines[RealLineIdx]));
  StartOff := FOffsets[RealLineIdx];
  if RealLineIdx + 1 < FLineCount then
    EndOff := FOffsets[RealLineIdx + 1]
  else
    EndOff := FFileSize;
  Diff := EndOff - StartOff;
  if Diff < 0 then Diff := 0;
  if Diff > MAX_LINE_BYTES then Diff := MAX_LINE_BYTES;
  Result := Integer(Diff);
end;

function TLogEngine.GetRealLine(RealLineIdx: Integer): string;
var
  StartOff: Int64;
  ByteLen, Got: Integer;
  Buf: TBytes;
begin
  if (RealLineIdx < 0) or (RealLineIdx >= FLineCount) then
    Exit('');
  if FIsEventLog then
    Exit(FEventLines[RealLineIdx]);
  StartOff := FOffsets[RealLineIdx];
  ByteLen := GetLineByteLength(RealLineIdx);
  if ByteLen <= 0 then
    Exit('');
  Got := ReadBytesCached(StartOff, ByteLen, Buf);
  Result := DecodeLineBytes(Buf, Got);
end;

function TLogEngine.GetRealLineInspectText(RealLineIdx: Integer): string;
begin
  if (RealLineIdx < 0) or (RealLineIdx >= FLineCount) then
    Exit('');
  if FIsEventLog and (FEventXmls[RealLineIdx] <> '') then
    Result := FEventLines[RealLineIdx] + ' ' + FEventXmls[RealLineIdx]
  else
    Result := GetRealLine(RealLineIdx);
end;

function TLogEngine.VisibleLineCount: Integer;
begin
  if FFilter.IsActive then
    Result := FFilteredCount
  else
    Result := Max(0, FLineCount - FBaseLineIndex);
end;

function TLogEngine.VisibleRowToRealLine(VisibleRow: Integer): Integer;
begin
  if (VisibleRow < 0) or (VisibleRow >= VisibleLineCount) then
    Exit(-1);
  if FFilter.IsActive then
    Result := FFilteredLines[VisibleRow]
  else
    Result := FBaseLineIndex + VisibleRow;
end;

function TLogEngine.RealLineToVisibleRow(RealLineIdx: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  if RealLineIdx < FBaseLineIndex then
    Exit(-1);
  if not FFilter.IsActive then
  begin
    Result := RealLineIdx - FBaseLineIndex;
    if Result >= VisibleLineCount then
      Result := -1;
    Exit;
  end;

  // Binary search in sorted FFilteredLines
  Lo := 0;
  Hi := FFilteredCount - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) shr 1;
    if FFilteredLines[Mid] = RealLineIdx then
      Exit(Mid)
    else if FFilteredLines[Mid] < RealLineIdx then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := -1;
end;

function TLogEngine.GetVisibleLine(VisibleRow: Integer): string;
var
  RealIdx: Integer;
begin
  RealIdx := VisibleRowToRealLine(VisibleRow);
  if RealIdx < 0 then
    Exit('');
  Result := GetRealLine(RealIdx);
end;

procedure TLogEngine.ClearViewToEnd;
begin
  FBaseLineIndex := FLineCount;
  RebuildFilter;
  if FSearch.IsActive then
    RebuildSearch;
end;

procedure TLogEngine.ResetClearView;
begin
  if FBaseLineIndex = 0 then
    Exit;
  FBaseLineIndex := 0;
  RebuildFilter;
  if FSearch.IsActive then
    RebuildSearch;
end;

procedure TLogEngine.SetEncoding(AEncoding: TLogEncoding);
var
  NeedRescan: Boolean;
begin
  if FEncoding = AEncoding then
    Exit;
  NeedRescan := (AEncoding in [leUTF16LE, leUTF16BE]) or
                (FEncoding in [leUTF16LE, leUTF16BE]);
  FEncoding := AEncoding;
  if NeedRescan and (FFilePath <> '') then
    Reload
  else if FFilter.IsActive then
    RebuildFilter;
end;

function TLogEngine.GetEffectiveEncodingName: string;
begin
  if FIsEventLog then
    Exit('Windows Event Log');
  case FEncoding of
    leAuto:
      case FDetectedEncoding of
        leUTF16LE: Result := 'Auto (UTF-16 LE)';
        leUTF16BE: Result := 'Auto (UTF-16 BE)';
      else
        Result := 'Auto (UTF-8/ANSI)';
      end;
    leUTF8: Result := 'UTF-8';
    leANSI: Result := 'ANSI (1252)';
    leUTF16LE: Result := 'UTF-16 LE';
    leUTF16BE: Result := 'UTF-16 BE';
  end;
end;

procedure TLogEngine.CompileFilterRegex;
var
  Opts: TRegExOptions;
begin
  FFilterRegexValid := False;
  if (not FFilter.IsRegex) or (FFilter.Pattern = '') then
    Exit;
  Opts := [roCompiled];
  if not FFilter.CaseSensitive then
    Include(Opts, roIgnoreCase);
  try
    FFilterRegex := TRegEx.Create(FFilter.Pattern, Opts);
    FFilterRegexValid := True;
  except
    FFilterRegexValid := False;
  end;
end;

procedure TLogEngine.CompileSearchRegex;
var
  Opts: TRegExOptions;
begin
  FSearchRegexValid := False;
  if (not FSearch.IsRegex) or (FSearch.Pattern = '') then
    Exit;
  Opts := [roCompiled];
  if not FSearch.CaseSensitive then
    Include(Opts, roIgnoreCase);
  try
    FSearchRegex := TRegEx.Create(FSearch.Pattern, Opts);
    FSearchRegexValid := True;
  except
    FSearchRegexValid := False;
  end;
end;

function TLogEngine.LineMatchesFilter(RealLineIdx: Integer; const LineText: string): Boolean;
var
  Hit: Boolean;
begin
  if FFilter.BookmarksOnly and (not IsBookmarked(RealLineIdx)) then
    Exit(False);

  if FFilter.Pattern = '' then
    Exit(True);

  if FFilter.IsRegex then
  begin
    if not FFilterRegexValid then
      Exit(False);
    try
      Hit := FFilterRegex.IsMatch(LineText);
    except
      Hit := False;
    end;
  end
  else
  begin
    if FFilter.CaseSensitive then
      Hit := Pos(FFilter.Pattern, LineText) > 0
    else
      Hit := ContainsText(LineText, FFilter.Pattern);
  end;

  if FFilter.ExcludeMatch then
    Result := not Hit
  else
    Result := Hit;
end;

procedure TLogEngine.EnsureFilteredCapacity(Needed: Integer);
var
  NewCap: Integer;
begin
  if Length(FFilteredLines) >= Needed then
    Exit;
  NewCap := Length(FFilteredLines);
  if NewCap < 1024 then
    NewCap := 1024;
  while NewCap < Needed do
    NewCap := NewCap * 2;
  SetLength(FFilteredLines, NewCap);
end;

procedure TLogEngine.AppendFilteredLine(RealLineIdx: Integer);
begin
  EnsureFilteredCapacity(FFilteredCount + 1);
  FFilteredLines[FFilteredCount] := RealLineIdx;
  Inc(FFilteredCount);
end;

procedure TLogEngine.SetFilter(const AFilter: TFilterOptions);
begin
  if FFilter.Equals(AFilter) then
    Exit;
  FFilter := AFilter;
  CompileFilterRegex;
  RebuildFilter;
  if FSearch.IsActive then
    RebuildSearch;
end;

procedure TLogEngine.RebuildFilter;
var
  I: Integer;
  LineText: string;
begin
  FFilteredCount := 0;
  if not FFilter.IsActive then
    Exit;

  CompileFilterRegex;
  if not FIsEventLog then
    EnsureHandleOpen;
  try
    for I := FBaseLineIndex to FLineCount - 1 do
    begin
      if FFilter.BookmarksOnly and (not IsBookmarked(I)) then
        Continue;
      if FFilter.Pattern = '' then
        AppendFilteredLine(I)
      else
      begin
        LineText := GetRealLine(I);
        if LineMatchesFilter(I, LineText) then
          AppendFilteredLine(I);
      end;
    end;
  finally
    if not FIsEventLog then
      CloseHandleOnly;
  end;
end;

function TLogEngine.IsBookmarked(RealLineIdx: Integer): Boolean;
begin
  Result := FBookmarks.ContainsKey(RealLineIdx);
end;

procedure TLogEngine.ToggleBookmark(RealLineIdx: Integer);
begin
  if (RealLineIdx < 0) or (RealLineIdx >= FLineCount) then
    Exit;
  if FBookmarks.ContainsKey(RealLineIdx) then
    FBookmarks.Remove(RealLineIdx)
  else
    FBookmarks.Add(RealLineIdx, True);

  if FFilter.BookmarksOnly then
    RebuildFilter;
end;

procedure TLogEngine.ClearBookmarks;
begin
  FBookmarks.Clear;
  if FFilter.BookmarksOnly then
    RebuildFilter;
end;

function TLogEngine.BookmarkCount: Integer;
begin
  Result := FBookmarks.Count;
end;

function TLogEngine.FindNextBookmarkVisibleRow(CurrentVisibleRow: Integer; ForwardDir: Boolean): Integer;
var
  Keys: TArray<Integer>;
  I, VisRow: Integer;
begin
  Result := -1;
  if FBookmarks.Count = 0 then
    Exit;

  Keys := FBookmarks.Keys.ToArray;
  TArray.Sort<Integer>(Keys);

  if ForwardDir then
  begin
    for I := 0 to High(Keys) do
    begin
      VisRow := RealLineToVisibleRow(Keys[I]);
      if (VisRow >= 0) and (VisRow > CurrentVisibleRow) then
        Exit(VisRow);
    end;
    // Wrap around
    for I := 0 to High(Keys) do
    begin
      VisRow := RealLineToVisibleRow(Keys[I]);
      if VisRow >= 0 then
        Exit(VisRow);
    end;
  end
  else
  begin
    for I := High(Keys) downto 0 do
    begin
      VisRow := RealLineToVisibleRow(Keys[I]);
      if (VisRow >= 0) and (VisRow < CurrentVisibleRow) then
        Exit(VisRow);
    end;
    // Wrap around
    for I := High(Keys) downto 0 do
    begin
      VisRow := RealLineToVisibleRow(Keys[I]);
      if VisRow >= 0 then
        Exit(VisRow);
    end;
  end;
end;

procedure TLogEngine.AppendSearchMatchRow(VisibleRow, OccurrencesInRow: Integer);
var
  NewCap: Integer;
begin
  if Length(FSearchMatchRows) <= FSearchMatchCount then
  begin
    NewCap := Length(FSearchMatchRows);
    if NewCap < 512 then NewCap := 512 else NewCap := NewCap * 2;
    SetLength(FSearchMatchRows, NewCap);
  end;
  FSearchMatchRows[FSearchMatchCount] := VisibleRow;
  Inc(FSearchMatchCount);
  Inc(FSearchTotalOccurrences, OccurrencesInRow);
end;

function TLogEngine.CountSearchOccurrencesInLine(const LineText: string): Integer;
var
  Matches: TMatchCollection;
  Sub, Hay: string;
  P, Step: Integer;
begin
  Result := 0;
  if (not FSearch.IsActive) or (LineText = '') then
    Exit;

  if FSearch.IsRegex then
  begin
    if not FSearchRegexValid then
      Exit(0);
    try
      Matches := FSearchRegex.Matches(LineText);
      Result := Matches.Count;
    except
      Result := 0;
    end;
  end
  else
  begin
    if FSearch.CaseSensitive then
    begin
      Sub := FSearch.Pattern;
      Hay := LineText;
    end
    else
    begin
      Sub := LowerCase(FSearch.Pattern);
      Hay := LowerCase(LineText);
    end;
    Step := Length(Sub);
    if Step = 0 then Exit(0);
    P := Pos(Sub, Hay);
    while P > 0 do
    begin
      Inc(Result);
      P := PosEx(Sub, Hay, P + Step);
    end;
  end;
end;

procedure TLogEngine.SetSearch(const ASearch: TSearchOptions);
begin
  if (FSearch.Pattern = ASearch.Pattern) and
     (FSearch.IsRegex = ASearch.IsRegex) and
     (FSearch.CaseSensitive = ASearch.CaseSensitive) then
    Exit;
  FSearch := ASearch;
  CompileSearchRegex;
  RebuildSearch;
end;

procedure TLogEngine.RebuildSearch;
var
  Row, VisCount, Occ: Integer;
begin
  FSearchMatchCount := 0;
  FSearchTotalOccurrences := 0;
  FSearchDirty := False;

  if not FSearch.IsActive then
    Exit;

  CompileSearchRegex;
  VisCount := VisibleLineCount;
  if not FIsEventLog then
    EnsureHandleOpen;
  try
    for Row := 0 to VisCount - 1 do
    begin
      Occ := CountSearchOccurrencesInLine(GetVisibleLine(Row));
      if Occ > 0 then
        AppendSearchMatchRow(Row, Occ);
    end;
  finally
    if not FIsEventLog then
      CloseHandleOnly;
  end;
end;

function TLogEngine.FindSearchSpans(const LineText: string): TArray<TSearchSpan>;
var
  List: TList<TSearchSpan>;
  Matches: TMatchCollection;
  M: TMatch;
  Span: TSearchSpan;
  Sub, Hay: string;
  P, Step: Integer;
begin
  Result := nil;
  if (not FSearch.IsActive) or (LineText = '') then
    Exit;

  List := TList<TSearchSpan>.Create;
  try
    if FSearch.IsRegex then
    begin
      if FSearchRegexValid then
      begin
        try
          Matches := FSearchRegex.Matches(LineText);
          for M in Matches do
            if M.Length > 0 then
            begin
              Span.StartPos := M.Index;
              Span.Length := M.Length;
              List.Add(Span);
              if List.Count >= 64 then Break;
            end;
        except
        end;
      end;
    end
    else
    begin
      if FSearch.CaseSensitive then
      begin
        Sub := FSearch.Pattern;
        Hay := LineText;
      end
      else
      begin
        Sub := LowerCase(FSearch.Pattern);
        Hay := LowerCase(LineText);
      end;
      Step := Length(Sub);
      if Step > 0 then
      begin
        P := Pos(Sub, Hay);
        while P > 0 do
        begin
          Span.StartPos := P;
          Span.Length := Step;
          List.Add(Span);
          if List.Count >= 64 then Break;
          P := PosEx(Sub, Hay, P + Step);
        end;
      end;
    end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function TLogEngine.FindNextSearchRow(CurrentVisibleRow: Integer; ForwardDir: Boolean; out MatchIndex: Integer): Integer;
var
  I: Integer;
begin
  MatchIndex := -1;
  Result := -1;
  if FSearchMatchCount = 0 then
    Exit;

  if ForwardDir then
  begin
    for I := 0 to FSearchMatchCount - 1 do
      if FSearchMatchRows[I] > CurrentVisibleRow then
      begin
        MatchIndex := I;
        Exit(FSearchMatchRows[I]);
      end;
    // Wrap to first match
    MatchIndex := 0;
    Result := FSearchMatchRows[0];
  end
  else
  begin
    for I := FSearchMatchCount - 1 downto 0 do
      if FSearchMatchRows[I] < CurrentVisibleRow then
      begin
        MatchIndex := I;
        Exit(FSearchMatchRows[I]);
      end;
    // Wrap to last match
    MatchIndex := FSearchMatchCount - 1;
    Result := FSearchMatchRows[FSearchMatchCount - 1];
  end;
end;

function TLogEngine.CollectVisibleLinesText(MaxLines: Integer): string;
var
  SB: TStringBuilder;
  I, Total: Integer;
begin
  Total := Min(VisibleLineCount, MaxLines);
  SB := TStringBuilder.Create(Total * 96);
  try
    for I := 0 to Total - 1 do
    begin
      if I > 0 then
        SB.Append(sLineBreak);
      SB.Append(GetVisibleLine(I));
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure TLogEngine.ExportVisibleLinesToFile(const DestFile: string);
var
  Writer: TStreamWriter;
  I, Total: Integer;
begin
  Total := VisibleLineCount;
  Writer := TStreamWriter.Create(DestFile, False, TEncoding.UTF8);
  try
    for I := 0 to Total - 1 do
      Writer.WriteLine(GetVisibleLine(I));
  finally
    Writer.Free;
  end;
end;

end.
