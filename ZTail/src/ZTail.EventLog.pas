unit ZTail.EventLog;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.DateUtils,
  System.StrUtils,
  System.Math;

type
  TWinEventItem = record
    RecordId: UInt64;
    EventId: Integer;
    Level: Integer;
    LevelName: string;
    Timestamp: string;
    Provider: string;
    MessageText: string;
    DisplayLine: string;
    RawXml: string;
  end;

function ListEventLogChannels: TArray<string>;
function QueryEventLog(const ChannelName: string; AfterRecordId: UInt64;
  MaxEvents: Integer; out Events: TArray<TWinEventItem>; out ErrorMsg: string): Boolean;

implementation

type
  EVT_HANDLE = THandle;

const
  WEVTAPI_DLL = 'wevtapi.dll';

  EvtQueryChannelPath       = $00000001;
  EvtQueryForwardDirection  = $00000100;
  EvtQueryReverseDirection  = $00000200;
  EvtQueryTolerateQueryErrors = $00001000;

  EvtRenderEventXml         = 1;

  EvtFormatMessageEvent     = 1;

  ERROR_INSUFFICIENT_BUFFER = 122;
  ERROR_NO_MORE_ITEMS       = 259;

function EvtOpenChannelEnum(Session: EVT_HANDLE; Flags: DWORD): EVT_HANDLE; stdcall; external WEVTAPI_DLL;
function EvtNextChannelPath(ChannelEnum: EVT_HANDLE; ChannelPathBufferSize: DWORD;
  ChannelPathBuffer: PWideChar; var ChannelPathBufferUsed: DWORD): BOOL; stdcall; external WEVTAPI_DLL;
function EvtQuery(Session: EVT_HANDLE; Path, Query: PWideChar; Flags: DWORD): EVT_HANDLE; stdcall; external WEVTAPI_DLL;
function EvtNext(ResultSet: EVT_HANDLE; EventsSize: DWORD; Events: PHandle;
  Timeout: DWORD; Flags: DWORD; var Returned: DWORD): BOOL; stdcall; external WEVTAPI_DLL;
function EvtRender(Context: EVT_HANDLE; Fragment: EVT_HANDLE; Flags: DWORD;
  BufferSize: DWORD; Buffer: Pointer; var BufferUsed: DWORD; var PropertyCount: DWORD): BOOL; stdcall; external WEVTAPI_DLL;
function EvtOpenPublisherMetadata(Session: EVT_HANDLE; PublisherId, LogFilePath: PWideChar;
  Locale: LCID; Flags: DWORD): EVT_HANDLE; stdcall; external WEVTAPI_DLL;
function EvtFormatMessage(PublisherMetadata: EVT_HANDLE; Event: EVT_HANDLE;
  MessageId: DWORD; ValueCount: DWORD; Values: Pointer; Flags: DWORD;
  BufferSize: DWORD; Buffer: PWideChar; var BufferUsed: DWORD): BOOL; stdcall; external WEVTAPI_DLL;
function EvtClose(ObjectHandle: EVT_HANDLE): BOOL; stdcall; external WEVTAPI_DLL;

function ListEventLogChannels: TArray<string>;
const
  ClassicTop: array[0..4] of string = ('Application', 'System', 'Security', 'Setup', 'ForwardedEvents');
var
  EnumH: EVT_HANDLE;
  Buf: array[0..511] of WideChar;
  Used: DWORD;
  Others: TStringList;
  Name: string;
  IsClassic: Boolean;
  I: Integer;
  ResList: TList<string>;
begin
  ResList := TList<string>.Create;
  Others := TStringList.Create;
  try
    Others.Sorted := True;
    Others.Duplicates := dupIgnore;
    Others.CaseSensitive := False;

    for I := Low(ClassicTop) to High(ClassicTop) do
      ResList.Add(ClassicTop[I]);

    EnumH := EvtOpenChannelEnum(0, 0);
    if EnumH <> 0 then
    begin
      try
        while True do
        begin
          Used := 0;
          if not EvtNextChannelPath(EnumH, Length(Buf), @Buf[0], Used) then
          begin
            if GetLastError = ERROR_NO_MORE_ITEMS then
              Break;
            if GetLastError = ERROR_INSUFFICIENT_BUFFER then
              Continue;
            Break;
          end;
          Name := string(Buf);
          if Name = '' then Continue;
          IsClassic := False;
          for I := Low(ClassicTop) to High(ClassicTop) do
            if SameText(Name, ClassicTop[I]) then
            begin
              IsClassic := True;
              Break;
            end;
          if not IsClassic then
            Others.Add(Name);
        end;
      finally
        EvtClose(EnumH);
      end;
    end;

    for I := 0 to Others.Count - 1 do
      ResList.Add(Others[I]);

    Result := ResList.ToArray;
  finally
    Others.Free;
    ResList.Free;
  end;
end;

function RenderEventXml(EventH: EVT_HANDLE): string;
var
  Used, PropCount: DWORD;
  Buf: TArray<WideChar>;
begin
  Result := '';
  Used := 0;
  PropCount := 0;
  EvtRender(0, EventH, EvtRenderEventXml, 0, nil, Used, PropCount);
  if (GetLastError <> ERROR_INSUFFICIENT_BUFFER) or (Used = 0) then
    Exit;

  SetLength(Buf, (Used div SizeOf(WideChar)) + 2);
  if EvtRender(0, EventH, EvtRenderEventXml, Used, @Buf[0], Used, PropCount) then
    Result := PWideChar(@Buf[0]);
end;

function ExtractTagInnerText(const Xml, TagName: string): string;
var
  OpenTag, CloseTag: string;
  P1, P2, PEnd: Integer;
begin
  Result := '';
  OpenTag := '<' + TagName;
  P1 := Pos(OpenTag, Xml);
  if P1 = 0 then Exit;
  P2 := PosEx('>', Xml, P1 + Length(OpenTag));
  if P2 = 0 then Exit;
  if (P2 > 1) and (Xml[P2 - 1] = '/') then Exit;
  CloseTag := '</' + TagName + '>';
  PEnd := PosEx(CloseTag, Xml, P2 + 1);
  if PEnd = 0 then Exit;
  Result := Copy(Xml, P2 + 1, PEnd - P2 - 1);
end;

function ExtractAttrValue(const Xml, TagName, AttrName: string): string;
var
  P1, PEnd, PA, PQuoteEnd: Integer;
  TagSlice, LookFor: string;
begin
  Result := '';
  P1 := Pos('<' + TagName, Xml);
  if P1 = 0 then Exit;
  PEnd := PosEx('>', Xml, P1);
  if PEnd = 0 then Exit;
  TagSlice := Copy(Xml, P1, PEnd - P1 + 1);
  LookFor := AttrName + '=''';
  PA := Pos(LookFor, TagSlice);
  if PA > 0 then
  begin
    Inc(PA, Length(LookFor));
    PQuoteEnd := PosEx('''', TagSlice, PA);
    if PQuoteEnd > PA then
      Exit(Copy(TagSlice, PA, PQuoteEnd - PA));
  end;
  LookFor := AttrName + '="';
  PA := Pos(LookFor, TagSlice);
  if PA > 0 then
  begin
    Inc(PA, Length(LookFor));
    PQuoteEnd := PosEx('"', TagSlice, PA);
    if PQuoteEnd > PA then
      Exit(Copy(TagSlice, PA, PQuoteEnd - PA));
  end;
end;

function FormatIsoTimestampLocal(const IsoUtc: string): string;
var
  DT: TDateTime;
begin
  if IsoUtc = '' then
    Exit('');
  try
    DT := ISO8601ToDate(IsoUtc, False); // Convert UTC to local time
    Result := FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', DT);
  except
    // Fallback: simple cleanup of ISO string
    Result := StringReplace(Copy(IsoUtc, 1, 23), 'T', ' ', []);
  end;
end;

function LevelToName(Level: Integer): string;
begin
  case Level of
    1: Result := 'CRITICAL';
    2: Result := 'ERROR';
    3: Result := 'WARN';
    4, 0: Result := 'INFO';
    5: Result := 'DEBUG';
  else
    Result := 'INFO';
  end;
end;

function FlattenWhitespace(const S: string): string;
var
  SB: TStringBuilder;
  I: Integer;
  LastSpace: Boolean;
  C: Char;
begin
  if S = '' then Exit('');
  SB := TStringBuilder.Create(Length(S));
  try
    LastSpace := True;
    for I := 1 to Length(S) do
    begin
      C := S[I];
      if (C = #13) or (C = #10) or (C = #9) or (C = ' ') then
      begin
        if not LastSpace then
        begin
          SB.Append(' ');
          LastSpace := True;
        end;
      end
      else
      begin
        SB.Append(C);
        LastSpace := False;
      end;
    end;
    Result := Trim(SB.ToString);
  finally
    SB.Free;
  end;
end;

function ExtractFallbackEventData(const Xml: string): string;
var
  PStart, PEnd, PValEnd: Integer;
  Val: string;
  Parts: TStringList;
begin
  Result := '';
  PStart := Pos('<EventData', Xml);
  if PStart = 0 then Exit;
  Parts := TStringList.Create;
  try
    PStart := PosEx('<Data', Xml, PStart);
    while (PStart > 0) and (Parts.Count < 8) do
    begin
      PEnd := PosEx('>', Xml, PStart);
      if PEnd = 0 then Break;
      if Xml[PEnd - 1] <> '/' then
      begin
        PValEnd := PosEx('</Data>', Xml, PEnd + 1);
        if PValEnd > PEnd then
        begin
          Val := FlattenWhitespace(Copy(Xml, PEnd + 1, PValEnd - PEnd - 1));
          if Val <> '' then
            Parts.Add(Val);
          PStart := PosEx('<Data', Xml, PValEnd + 7);
          Continue;
        end;
      end;
      PStart := PosEx('<Data', Xml, PEnd + 1);
    end;
    if Parts.Count > 0 then
    begin
      Parts.Delimiter := '|';
      Parts.StrictDelimiter := True;
      Result := StringReplace(Parts.DelimitedText, '|', ' | ', [rfReplaceAll]);
    end;
  finally
    Parts.Free;
  end;
end;

function FormatEventMessageCached(EventH: EVT_HANDLE; const Provider: string;
  PubCache: TDictionary<string, EVT_HANDLE>): string;
var
  PubH: EVT_HANDLE;
  Used: DWORD;
  Buf: TArray<WideChar>;
begin
  Result := '';
  if Provider = '' then Exit;

  if not PubCache.TryGetValue(Provider, PubH) then
  begin
    PubH := EvtOpenPublisherMetadata(0, PWideChar(Provider), nil, 0, 0);
    PubCache.Add(Provider, PubH);
  end;
  if PubH = 0 then Exit;

  Used := 0;
  EvtFormatMessage(PubH, EventH, 0, 0, nil, EvtFormatMessageEvent, 0, nil, Used);
  if (GetLastError <> ERROR_INSUFFICIENT_BUFFER) or (Used = 0) then
    Exit;

  SetLength(Buf, Used + 2);
  if EvtFormatMessage(PubH, EventH, 0, 0, nil, EvtFormatMessageEvent, Used, @Buf[0], Used) then
    Result := FlattenWhitespace(PWideChar(@Buf[0]));
end;

function QueryEventLog(const ChannelName: string; AfterRecordId: UInt64;
  MaxEvents: Integer; out Events: TArray<TWinEventItem>; out ErrorMsg: string): Boolean;
const
  BATCH_SIZE = 64;
var
  QueryStr: string;
  Flags: DWORD;
  QueryH: EVT_HANDLE;
  Batch: array[0..BATCH_SIZE - 1] of EVT_HANDLE;
  Returned, I: DWORD;
  ToFetch: DWORD;
  List: TList<TWinEventItem>;
  PubCache: TDictionary<string, EVT_HANDLE>;
  PubH: EVT_HANDLE;
  Item: TWinEventItem;
  XmlStr, RecIdStr, EvtIdStr, LvlStr, TimeStr: string;
  J, N: Integer;
  Temp: TWinEventItem;
begin
  Result := False;
  Events := nil;
  ErrorMsg := '';
  if ChannelName = '' then Exit;
  if MaxEvents <= 0 then MaxEvents := 500;

  if AfterRecordId > 0 then
  begin
    QueryStr := Format('*[System[EventRecordID > %u]]', [AfterRecordId]);
    Flags := EvtQueryChannelPath or EvtQueryForwardDirection or EvtQueryTolerateQueryErrors;
  end
  else
  begin
    QueryStr := '*';
    Flags := EvtQueryChannelPath or EvtQueryReverseDirection or EvtQueryTolerateQueryErrors;
  end;

  QueryH := EvtQuery(0, PWideChar(ChannelName), PWideChar(QueryStr), Flags);
  if QueryH = 0 then
  begin
    ErrorMsg := SysErrorMessage(GetLastError);
    Exit(False);
  end;

  List := TList<TWinEventItem>.Create;
  PubCache := TDictionary<string, EVT_HANDLE>.Create;
  try
    try
      while List.Count < MaxEvents do
      begin
        ToFetch := Min(BATCH_SIZE, MaxEvents - List.Count);
        Returned := 0;
        if not EvtNext(QueryH, ToFetch, @Batch[0], 250, 0, Returned) then
        begin
          if GetLastError = ERROR_NO_MORE_ITEMS then
            Break;
          Break;
        end;
        if Returned = 0 then
          Break;

        for I := 0 to Returned - 1 do
        begin
          try
            XmlStr := RenderEventXml(Batch[I]);
            if XmlStr <> '' then
            begin
              RecIdStr := ExtractTagInnerText(XmlStr, 'EventRecordID');
              EvtIdStr := ExtractTagInnerText(XmlStr, 'EventID');
              LvlStr := ExtractTagInnerText(XmlStr, 'Level');
              TimeStr := ExtractAttrValue(XmlStr, 'TimeCreated', 'SystemTime');

              Item.RecordId := StrToUInt64Def(RecIdStr, 0);
              Item.EventId := StrToIntDef(EvtIdStr, 0);
              Item.Level := StrToIntDef(LvlStr, 4);
              Item.LevelName := LevelToName(Item.Level);
              Item.Timestamp := FormatIsoTimestampLocal(TimeStr);
              Item.Provider := ExtractAttrValue(XmlStr, 'Provider', 'Name');
              Item.RawXml := XmlStr;

              Item.MessageText := FormatEventMessageCached(Batch[I], Item.Provider, PubCache);
              if Item.MessageText = '' then
                Item.MessageText := ExtractFallbackEventData(XmlStr);
              if Length(Item.MessageText) > 500 then
                Item.MessageText := Copy(Item.MessageText, 1, 500) + '...';

              if Item.MessageText <> '' then
                Item.DisplayLine := Format('%s [%s] [ID:%d] [%s] %s',
                  [Item.Timestamp, Item.LevelName, Item.EventId, Item.Provider, Item.MessageText])
              else
                Item.DisplayLine := Format('%s [%s] [ID:%d] [%s]',
                  [Item.Timestamp, Item.LevelName, Item.EventId, Item.Provider]);

              List.Add(Item);
            end;
          finally
            EvtClose(Batch[I]);
          end;
        end;
      end;

      // Initial load queried in reverse (newest first) -> reverse to chronological order
      if AfterRecordId = 0 then
      begin
        N := List.Count;
        for J := 0 to (N div 2) - 1 do
        begin
          Temp := List[J];
          List[J] := List[N - 1 - J];
          List[N - 1 - J] := Temp;
        end;
      end;

      Events := List.ToArray;
      Result := True;
    finally
      EvtClose(QueryH);
      for PubH in PubCache.Values do
        if PubH <> 0 then
          EvtClose(PubH);
    end;
  finally
    PubCache.Free;
    List.Free;
  end;
end;

end.
