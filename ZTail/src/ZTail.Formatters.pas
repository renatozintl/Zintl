unit ZTail.Formatters;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections;

type
  TPayloadKind = (pkPlain, pkJSON, pkXML);

  TSyntaxTokenKind = (
    stPlain,
    stKey,
    stString,
    stNumber,
    stBoolNull,
    stPunct,
    stTag,
    stAttr,
    stComment
  );

  TSyntaxToken = record
    Kind: TSyntaxTokenKind;
    Text: string;
  end;

  TFormattedPayload = record
    Kind: TPayloadKind;
    Prefix: string;        // Text before embedded JSON/XML
    FormattedBody: string; // Pretty-printed JSON or XML (or raw line for pkPlain)
    Suffix: string;        // Text after embedded JSON/XML
    FullDisplayText: string;
  end;

function DetectPayloadKindFast(const Line: string): TPayloadKind;
function DetectAndFormatLine(const Line: string): TFormattedPayload;
function PrettyPrintXML(const XmlText: string): string;
function TokenizeLine(const LineText: string; Kind: TPayloadKind): TArray<TSyntaxToken>;

implementation

uses
  System.StrUtils,
  System.Character;

function ExtractBalancedJSON(const Line: string; SearchFrom: Integer; out StartIdx, EndIdx: Integer): Boolean;
var
  I, N, Depth: Integer;
  OpenCh, CloseCh, C: Char;
  InStr, Esc: Boolean;
begin
  Result := False;
  StartIdx := 0;
  EndIdx := 0;
  N := Length(Line);
  I := SearchFrom;
  if I < 1 then I := 1;
  while I <= N do
  begin
    if (Line[I] = '{') or (Line[I] = '[') then
    begin
      OpenCh := Line[I];
      if OpenCh = '{' then CloseCh := '}' else CloseCh := ']';
      Depth := 0;
      InStr := False;
      Esc := False;
      StartIdx := I;
      EndIdx := 0;
      while I <= N do
      begin
        C := Line[I];
        if InStr then
        begin
          if Esc then
            Esc := False
          else if C = '\' then
            Esc := True
          else if C = '"' then
            InStr := False;
        end
        else
        begin
          if C = '"' then
            InStr := True
          else if C = OpenCh then
            Inc(Depth)
          else if C = CloseCh then
          begin
            Dec(Depth);
            if Depth = 0 then
            begin
              EndIdx := I;
              // Require at least minimal valid structure (e.g. {"a":1} or [1])
              if (EndIdx - StartIdx) >= 2 then
                Exit(True)
              else
                Break;
            end;
          end;
        end;
        Inc(I);
      end;
      // Not balanced from this candidate -> continue searching after StartIdx
      I := StartIdx + 1;
    end
    else
      Inc(I);
  end;
end;

function ExtractBalancedXML(const Line: string; out StartIdx, EndIdx: Integer): Boolean;
var
  PStart, PEnd, TagEnd, ClosePos, I, N: Integer;
  TagName, CloseTag: string;
  C: Char;
begin
  Result := False;
  StartIdx := 0;
  EndIdx := 0;
  N := Length(Line);
  PStart := 1;
  while PStart < N do
  begin
    PStart := PosEx('<', Line, PStart);
    if (PStart = 0) or (PStart >= N) then
      Exit(False);

    // Skip XML declaration <?xml ...?> to find root tag or include from <?xml
    if (PStart + 1 <= N) and (Line[PStart + 1] = '?') then
    begin
      TagEnd := PosEx('?>', Line, PStart + 2);
      if TagEnd > 0 then
      begin
        // Try to find the full end '>' of the XML
        PEnd := N;
        while (PEnd > TagEnd) and (Line[PEnd] <> '>') do
          Dec(PEnd);
        if PEnd > TagEnd + 2 then
        begin
          StartIdx := PStart;
          EndIdx := PEnd;
          Exit(True);
        end;
      end;
      Inc(PStart);
      Continue;
    end;

    // Must start with letter or underscore for an element tag
    C := Line[PStart + 1];
    if not (C.IsLetter or (C = '_')) then
    begin
      Inc(PStart);
      Continue;
    end;

    // Parse tag name
    I := PStart + 1;
    while (I <= N) and (Line[I].IsLetterOrDigit or CharInSet(Line[I], ['_', '-', ':', '.'])) do
      Inc(I);
    TagName := Copy(Line, PStart + 1, I - (PStart + 1));
    TagEnd := PosEx('>', Line, I);
    if (TagName = '') or (TagEnd = 0) then
    begin
      Inc(PStart);
      Continue;
    end;

    // Self-closing tag <tag .../>
    if (TagEnd > PStart + 1) and (Line[TagEnd - 1] = '/') then
    begin
      StartIdx := PStart;
      EndIdx := TagEnd;
      Exit(True);
    end;

    // Look for matching closing tag </TagName>
    CloseTag := '</' + TagName + '>';
    ClosePos := PosEx(CloseTag, Line, TagEnd + 1);
    if ClosePos > 0 then
    begin
      // Find last occurrence in case of nested same-name tags
      while PosEx(CloseTag, Line, ClosePos + 1) > 0 do
        ClosePos := PosEx(CloseTag, Line, ClosePos + 1);
      StartIdx := PStart;
      EndIdx := ClosePos + Length(CloseTag) - 1;
      Exit(True);
    end;

    Inc(PStart);
  end;
end;

function DetectPayloadKindFast(const Line: string): TPayloadKind;
var
  P1, P2, N: Integer;
begin
  Result := pkPlain;
  N := Length(Line);
  if N < 6 then
    Exit;

  // Quick JSON heuristic: contains {" or [{" and closing }
  P1 := Pos('{"', Line);
  if (P1 > 0) and (PosEx('}', Line, P1 + 2) > 0) then
    Exit(pkJSON);
  P1 := Pos('[{', Line);
  if (P1 > 0) and (PosEx('}]', Line, P1 + 2) > 0) then
    Exit(pkJSON);

  // Quick XML heuristic: contains </ or <?xml
  if Pos('<?xml', Line) > 0 then
    Exit(pkXML);
  P1 := Pos('</', Line);
  if (P1 > 2) then
  begin
    P2 := Pos('<', Line);
    if (P2 > 0) and (P2 < P1) and (PosEx('>', Line, P1 + 2) > 0) then
      Exit(pkXML);
  end;
end;

function PrettyPrintXML(const XmlText: string): string;
var
  SB: TStringBuilder;
  I, N, Indent, TagEnd, TextEnd: Integer;
  Tag, InnerText: string;
  IsClosing, IsSelfClosing, IsSpecial: Boolean;

  procedure AppendIndent(Level: Integer);
  begin
    if Level > 0 then
      SB.Append(StringOfChar(' ', Level * 2));
  end;
begin
  SB := TStringBuilder.Create(Length(XmlText) * 2);
  try
    I := 1;
    N := Length(XmlText);
    Indent := 0;

    while I <= N do
    begin
      // Skip whitespace between tags
      while (I <= N) and XmlText[I].IsWhiteSpace do
        Inc(I);
      if I > N then
        Break;

      if XmlText[I] = '<' then
      begin
        // Comment <!-- ... --> or CDATA <![CDATA[ ... ]]>
        if Copy(XmlText, I, 4) = '<!--' then
        begin
          TagEnd := PosEx('-->', XmlText, I + 4);
          if TagEnd = 0 then TagEnd := N else Inc(TagEnd, 2);
          if SB.Length > 0 then SB.Append(sLineBreak);
          AppendIndent(Indent);
          SB.Append(Copy(XmlText, I, TagEnd - I + 1));
          I := TagEnd + 1;
          Continue;
        end
        else if Copy(XmlText, I, 9) = '<![CDATA[' then
        begin
          TagEnd := PosEx(']]>', XmlText, I + 9);
          if TagEnd = 0 then TagEnd := N else Inc(TagEnd, 2);
          if SB.Length > 0 then SB.Append(sLineBreak);
          AppendIndent(Indent);
          SB.Append(Copy(XmlText, I, TagEnd - I + 1));
          I := TagEnd + 1;
          Continue;
        end;

        TagEnd := PosEx('>', XmlText, I + 1);
        if TagEnd = 0 then
        begin
          SB.Append(Copy(XmlText, I, N - I + 1));
          Break;
        end;

        Tag := Copy(XmlText, I, TagEnd - I + 1);
        IsClosing := (Length(Tag) >= 2) and (Tag[2] = '/');
        IsSpecial := (Length(Tag) >= 2) and CharInSet(Tag[2], ['?', '!']);
        IsSelfClosing := (Length(Tag) >= 2) and (Tag[Length(Tag) - 1] = '/');

        if IsClosing then
        begin
          if Indent > 0 then Dec(Indent);
          if SB.Length > 0 then SB.Append(sLineBreak);
          AppendIndent(Indent);
          SB.Append(Tag);
        end
        else if IsSelfClosing or IsSpecial then
        begin
          if SB.Length > 0 then SB.Append(sLineBreak);
          AppendIndent(Indent);
          SB.Append(Tag);
        end
        else
        begin
          // Opening tag: check if immediately followed by short text + closing tag -> keep inline!
          if SB.Length > 0 then SB.Append(sLineBreak);
          AppendIndent(Indent);
          SB.Append(Tag);

          TextEnd := PosEx('<', XmlText, TagEnd + 1);
          if (TextEnd > TagEnd + 1) and (TextEnd + 1 <= N) and (XmlText[TextEnd + 1] = '/') then
          begin
            InnerText := Trim(Copy(XmlText, TagEnd + 1, TextEnd - TagEnd - 1));
            if (InnerText <> '') and (Length(InnerText) <= 120) then
            begin
              TagEnd := PosEx('>', XmlText, TextEnd + 2);
              if TagEnd > 0 then
              begin
                SB.Append(InnerText);
                SB.Append(Copy(XmlText, TextEnd, TagEnd - TextEnd + 1));
                I := TagEnd + 1;
                Continue;
              end;
            end;
          end;

          Inc(Indent);
        end;

        I := TagEnd + 1;
      end
      else
      begin
        TextEnd := PosEx('<', XmlText, I);
        if TextEnd = 0 then TextEnd := N + 1;
        InnerText := Trim(Copy(XmlText, I, TextEnd - I));
        if InnerText <> '' then
        begin
          if SB.Length > 0 then SB.Append(sLineBreak);
          AppendIndent(Indent);
          SB.Append(InnerText);
        end;
        I := TextEnd;
      end;
    end;

    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

function DetectAndFormatLine(const Line: string): TFormattedPayload;
var
  SIdx, EIdx, SearchPos: Integer;
  Candidate: string;
  JVal: TJSONValue;
  SB: TStringBuilder;
begin
  Result.Kind := pkPlain;
  Result.Prefix := '';
  Result.FormattedBody := Line;
  Result.Suffix := '';
  Result.FullDisplayText := Line;

  if Trim(Line) = '' then
    Exit;

  // 1. Try JSON extraction & validation (skip non-JSON bracket tags like [INFO])
  SearchPos := 1;
  while ExtractBalancedJSON(Line, SearchPos, SIdx, EIdx) do
  begin
    Candidate := Copy(Line, SIdx, EIdx - SIdx + 1);
    JVal := TJSONObject.ParseJSONValue(Candidate, False, False);
    if (JVal <> nil) and ((JVal is TJSONObject) or (JVal is TJSONArray)) then
    begin
      try
        Result.Kind := pkJSON;
        Result.Prefix := TrimRight(Copy(Line, 1, SIdx - 1));
        Result.FormattedBody := JVal.Format(2);
        Result.Suffix := Trim(Copy(Line, EIdx + 1, MaxInt));
      finally
        JVal.Free;
      end;
      SB := TStringBuilder.Create;
      try
        if Result.Prefix <> '' then
          SB.AppendLine('// ' + Result.Prefix);
        SB.Append(Result.FormattedBody);
        if Result.Suffix <> '' then
        begin
          SB.AppendLine;
          SB.Append('// ' + Result.Suffix);
        end;
        Result.FullDisplayText := SB.ToString;
      finally
        SB.Free;
      end;
      Exit;
    end
    else
      JVal.Free;

    SearchPos := SIdx + 1;
  end;

  // 2. Try XML extraction & formatting
  if ExtractBalancedXML(Line, SIdx, EIdx) then
  begin
    Candidate := Copy(Line, SIdx, EIdx - SIdx + 1);
    Result.Kind := pkXML;
    Result.Prefix := TrimRight(Copy(Line, 1, SIdx - 1));
    Result.FormattedBody := PrettyPrintXML(Candidate);
    Result.Suffix := Trim(Copy(Line, EIdx + 1, MaxInt));

    SB := TStringBuilder.Create;
    try
      if Result.Prefix <> '' then
        SB.AppendLine('<!-- ' + Result.Prefix + ' -->');
      SB.Append(Result.FormattedBody);
      if Result.Suffix <> '' then
      begin
        SB.AppendLine;
        SB.Append('<!-- ' + Result.Suffix + ' -->');
      end;
      Result.FullDisplayText := SB.ToString;
    finally
      SB.Free;
    end;
  end;
end;

function TokenizeJSONLine(const LineText: string): TArray<TSyntaxToken>;
var
  List: TList<TSyntaxToken>;
  I, N, StartI, PeekI: Integer;
  Esc: Boolean;
  WordStr: string;
  procedure Emit(K: TSyntaxTokenKind; const S: string);
  var T: TSyntaxToken;
  begin
    if S = '' then Exit;
    T.Kind := K;
    T.Text := S;
    List.Add(T);
  end;
begin
  List := TList<TSyntaxToken>.Create;
  try
    N := Length(LineText);
    if Copy(TrimLeft(LineText), 1, 2) = '//' then
    begin
      Emit(stComment, LineText);
      Exit(List.ToArray);
    end;

    I := 1;
    while I <= N do
    begin
      if LineText[I] = '"' then
      begin
        StartI := I;
        Inc(I);
        Esc := False;
        while I <= N do
        begin
          if Esc then Esc := False
          else if LineText[I] = '\' then Esc := True
          else if LineText[I] = '"' then
          begin
            Inc(I);
            Break;
          end;
          Inc(I);
        end;
        // Check if followed by ':' -> JSON Key
        PeekI := I;
        while (PeekI <= N) and (LineText[PeekI] = ' ') do Inc(PeekI);
        if (PeekI <= N) and (LineText[PeekI] = ':') then
          Emit(stKey, Copy(LineText, StartI, I - StartI))
        else
          Emit(stString, Copy(LineText, StartI, I - StartI));
      end
      else if CharInSet(LineText[I], ['{', '}', '[', ']', ':', ',']) then
      begin
        Emit(stPunct, LineText[I]);
        Inc(I);
      end
      else if CharInSet(LineText[I], ['-', '0'..'9']) then
      begin
        StartI := I;
        Inc(I);
        while (I <= N) and CharInSet(LineText[I], ['0'..'9', '.', 'e', 'E', '+', '-']) do
          Inc(I);
        Emit(stNumber, Copy(LineText, StartI, I - StartI));
      end
      else if LineText[I].IsLetter then
      begin
        StartI := I;
        while (I <= N) and LineText[I].IsLetter do Inc(I);
        WordStr := Copy(LineText, StartI, I - StartI);
        if SameText(WordStr, 'true') or SameText(WordStr, 'false') or SameText(WordStr, 'null') then
          Emit(stBoolNull, WordStr)
        else
          Emit(stPlain, WordStr);
      end
      else
      begin
        StartI := I;
        while (I <= N) and not CharInSet(LineText[I], ['"', '{', '}', '[', ']', ':', ',', '-', '0'..'9'])
              and (not LineText[I].IsLetter) do
          Inc(I);
        Emit(stPlain, Copy(LineText, StartI, I - StartI));
      end;
    end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function TokenizeXMLLine(const LineText: string): TArray<TSyntaxToken>;
var
  List: TList<TSyntaxToken>;
  I, N, StartI: Integer;
  QuoteCh: Char;
  procedure Emit(K: TSyntaxTokenKind; const S: string);
  var T: TSyntaxToken;
  begin
    if S = '' then Exit;
    T.Kind := K;
    T.Text := S;
    List.Add(T);
  end;
begin
  List := TList<TSyntaxToken>.Create;
  try
    N := Length(LineText);
    if Pos('<!--', TrimLeft(LineText)) = 1 then
    begin
      Emit(stComment, LineText);
      Exit(List.ToArray);
    end;

    I := 1;
    while I <= N do
    begin
      if LineText[I] = '<' then
      begin
        StartI := I;
        Inc(I);
        if (I <= N) and CharInSet(LineText[I], ['/', '?', '!']) then Inc(I);
        while (I <= N) and not CharInSet(LineText[I], [' ', #9, '>', '/']) do Inc(I);
        Emit(stTag, Copy(LineText, StartI, I - StartI));

        // Parse attributes inside tag until '>'
        while (I <= N) and (LineText[I] <> '>') do
        begin
          if LineText[I] = ' ' then
          begin
            StartI := I;
            while (I <= N) and (LineText[I] = ' ') do Inc(I);
            Emit(stPlain, Copy(LineText, StartI, I - StartI));
          end
          else if CharInSet(LineText[I], ['"', '''']) then
          begin
            QuoteCh := LineText[I];
            StartI := I;
            Inc(I);
            while (I <= N) and (LineText[I] <> QuoteCh) do Inc(I);
            if I <= N then Inc(I);
            Emit(stString, Copy(LineText, StartI, I - StartI));
          end
          else if CharInSet(LineText[I], ['=', '/', '?']) then
          begin
            Emit(stPunct, LineText[I]);
            Inc(I);
          end
          else
          begin
            StartI := I;
            while (I <= N) and not CharInSet(LineText[I], [' ', '=', '>', '/', '"', '''', '?']) do
              Inc(I);
            Emit(stAttr, Copy(LineText, StartI, I - StartI));
          end;
        end;
        if (I <= N) and (LineText[I] = '>') then
        begin
          Emit(stTag, '>');
          Inc(I);
        end;
      end
      else
      begin
        StartI := I;
        while (I <= N) and (LineText[I] <> '<') do Inc(I);
        Emit(stPlain, Copy(LineText, StartI, I - StartI));
      end;
    end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function TokenizeLine(const LineText: string; Kind: TPayloadKind): TArray<TSyntaxToken>;
var
  T: TSyntaxToken;
begin
  case Kind of
    pkJSON: Result := TokenizeJSONLine(LineText);
    pkXML: Result := TokenizeXMLLine(LineText);
  else
    SetLength(Result, 1);
    T.Kind := stPlain;
    T.Text := LineText;
    Result[0] := T;
  end;
end;

end.
