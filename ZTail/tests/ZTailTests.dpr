program ZTailTests;

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  System.IOUtils,
  ZTail.Theme in '..\src\ZTail.Theme.pas',
  ZTail.Settings in '..\src\ZTail.Settings.pas',
  ZTail.EventLog in '..\src\ZTail.EventLog.pas',
  ZTail.LogEngine in '..\src\ZTail.LogEngine.pas',
  ZTail.Formatters in '..\src\ZTail.Formatters.pas';

var
  Passed, Failed: Integer;

procedure Check(Cond: Boolean; const Msg: string);
begin
  if Cond then
  begin
    Inc(Passed);
    WriteLn('  [OK] ', Msg);
  end
  else
  begin
    Inc(Failed);
    WriteLn('  [FAIL] ', Msg);
  end;
end;

procedure TestLargeFileAndTailing(const TempDir: string);
var
  LogFile, RotatedBackup: string;
  SW: TStopwatch;
  Writer: TStreamWriter;
  I: Integer;
  Eng: TLogEngine;
  Poll: TPollResult;
  Filt: TFilterOptions;
  Srch: TSearchOptions;
  MIdx, Row: Integer;
  Spans: TArray<TSearchSpan>;
  FS: TFileStream;
  AppendBytes: TBytes;
begin
  WriteLn('--- 1. Large File (250k lines), Chunked Read, Filter, Search, Bookmarks ---');
  LogFile := TPath.Combine(TempDir, 'large_test.log');
  Writer := TStreamWriter.Create(LogFile, False, TEncoding.UTF8);
  try
    for I := 1 to 250000 do
    begin
      if (I mod 50000) = 0 then
        Writer.WriteLine(Format('2026-12-18 16:00:00 [ERROR] Falha na requisicao #%d payload={"id":%d,"ok":false}', [I, I]))
      else if (I mod 10000) = 0 then
        Writer.WriteLine(Format('2026-12-18 16:00:00 [WARN] Latencia alta #%d', [I]))
      else
        Writer.WriteLine(Format('2026-12-18 16:00:00 [INFO] Processando evento padrao numero %d com sucesso', [I]));
    end;
  finally
    Writer.Free;
  end;

  Eng := TLogEngine.Create;
  try
    SW := TStopwatch.StartNew;
    Check(Eng.OpenFile(LogFile), 'Abrir arquivo de 250.000 linhas (~19 MB)');
    SW.Stop;
    WriteLn(Format('  Tempo de indexacao 250k linhas: %d ms (%s)', [SW.ElapsedMilliseconds, FormatFileSize(Eng.FileSize)]));
    Check(Eng.TotalLineCount = 250000, Format('TotalLineCount = 250000 (atual=%d)', [Eng.TotalLineCount]));
    Check(Pos('numero 1 com', Eng.GetRealLine(0)) > 0, 'Leitura linha 1 correta');
    Check(Pos('requisicao #150000', Eng.GetRealLine(149999)) > 0, 'Leitura aleatoria linha 150000 correta');
    Check(Pos('requisicao #250000', Eng.GetRealLine(249999)) > 0, 'Leitura ultima linha 250000 correta');

    // Filter Regex
    FillChar(Filt, SizeOf(Filt), 0);
    Filt.Pattern := '\[ERROR\]';
    Filt.IsRegex := True;
    Eng.SetFilter(Filt);
    Check(Eng.VisibleLineCount = 5, Format('Filtro Regex [ERROR] retornou 5 linhas (atual=%d)', [Eng.VisibleLineCount]));

    // Bookmarks
    Eng.ToggleBookmark(49999);
    Eng.ToggleBookmark(249999);
    Check(Eng.BookmarkCount = 2, 'Bookmarks count = 2');
    Filt.Pattern := '';
    Filt.BookmarksOnly := True;
    Eng.SetFilter(Filt);
    Check(Eng.VisibleLineCount = 2, Format('Filtro apenas Bookmarks = 2 (atual=%d)', [Eng.VisibleLineCount]));

    // Clear filter & test search
    FillChar(Filt, SizeOf(Filt), 0);
    Eng.SetFilter(Filt);
    FillChar(Srch, SizeOf(Srch), 0);
    Srch.Pattern := '[ERROR]';
    Srch.IsRegex := False;
    Srch.CaseSensitive := True;
    Eng.SetSearch(Srch);
    Check(Eng.SearchMatchRowCount = 5, Format('Busca [ERROR] encontrou 5 linhas (atual=%d)', [Eng.SearchMatchRowCount]));
    Row := Eng.FindNextSearchRow(-1, True, MIdx);
    Check((Row = 49999) and (MIdx = 0), Format('Primeira ocorrencia na linha 49999 (atual=%d)', [Row]));
    Spans := Eng.FindSearchSpans(Eng.GetVisibleLine(Row));
    Check(Length(Spans) = 1, 'FindSearchSpans encontrou 1 trecho na linha');

    // Live incremental append (verifying file is NOT locked)
    WriteLn('--- 2. Live Tail Append, Truncation & Log Rotation ---');
    FS := TFileStream.Create(LogFile, fmOpenReadWrite or fmShareDenyNone);
    try
      FS.Seek(0, soEnd);
      AppendBytes := TEncoding.UTF8.GetBytes('2026-12-18 16:01:00 [ERROR] Nova linha em tempo real #250001' + sLineBreak);
      FS.WriteBuffer(AppendBytes[0], Length(AppendBytes));
    finally
      FS.Free;
    end;

    Poll := Eng.PollChanges(nil);
    Check(Poll.Changed and (not Poll.Rotated) and (Poll.NewLinesCount = 1),
      Format('Tail incremental detectou 1 nova linha (new=%d)', [Poll.NewLinesCount]));
    Check(Eng.TotalLineCount = 250001, 'TotalLineCount atualizado para 250001');
    Check(Eng.SearchMatchRowCount = 6, Format('Busca atualizada incrementalmente para 6 ocorrencias (atual=%d)', [Eng.SearchMatchRowCount]));

    // Truncation test
    TFile.WriteAllText(LogFile, '2026-12-18 16:02:00 [INFO] Arquivo truncado' + sLineBreak, TEncoding.UTF8);
    Poll := Eng.PollChanges(nil);
    Check(Poll.Rotated and (Eng.TotalLineCount = 1),
      Format('Truncate detectado e recarregado (rotated=%s, lines=%d)', [BoolToStr(Poll.Rotated, True), Eng.TotalLineCount]));

    // Log rotation (rename old + create new at same path)
    RotatedBackup := TPath.Combine(TempDir, 'large_test.log.1');
    if FileExists(RotatedBackup) then TFile.Delete(RotatedBackup);
    Check(MoveFile(PChar(LogFile), PChar(RotatedBackup)), 'Renomear arquivo aberto (FILE_SHARE_DELETE) funcionou');
    TFile.WriteAllText(LogFile, '2026-12-18 16:03:00 [INFO] Novo arquivo apos rotacao' + sLineBreak, TEncoding.UTF8);
    Poll := Eng.PollChanges(nil);
    Check(Poll.Rotated and (Pos('apos rotacao', Eng.GetRealLine(0)) > 0),
      'Rotacao de arquivo (rename+recreate) detectada com sucesso');
  finally
    Eng.Free;
  end;
end;

procedure TestEncodings(const TempDir: string);
var
  AnsiFile, Utf16File: string;
  Eng: TLogEngine;
  AnsiBytes: TBytes;
begin
  WriteLn('--- 3. Encoding Auto-Detection (UTF-8, ANSI 1252, UTF-16 LE) ---');
  AnsiFile := TPath.Combine(TempDir, 'ansi_test.log');
  AnsiBytes := TEncoding.ANSI.GetBytes('Linha em ANSI: excecao de conexao acao' + #$E7#$E3 + 'o' + sLineBreak);
  TFile.WriteAllBytes(AnsiFile, AnsiBytes);

  Eng := TLogEngine.Create;
  try
    Check(Eng.OpenFile(AnsiFile), 'Abrir arquivo ANSI');
    Check(Pos('excecao', Eng.GetRealLine(0)) > 0, 'Decodificacao Auto->ANSI preservou texto');
    Check(Pos(#$00E7#$00E3'o', Eng.GetRealLine(0)) > 0, 'Caracteres acentuados ANSI (cao) preservados sem mojibake');

    Utf16File := TPath.Combine(TempDir, 'utf16_test.log');
    TFile.WriteAllText(Utf16File, 'Primeira linha UTF-16' + sLineBreak + 'Segunda linha UTF-16' + sLineBreak, TEncoding.Unicode);
    Check(Eng.OpenFile(Utf16File), 'Abrir arquivo UTF-16 LE com BOM');
    Check(Eng.DetectedEncoding = leUTF16LE, 'DetectedEncoding = leUTF16LE');
    Check(Eng.TotalLineCount = 2, Format('UTF-16 LE TotalLineCount = 2 (atual=%d)', [Eng.TotalLineCount]));
    Check(Eng.GetRealLine(1) = 'Segunda linha UTF-16', 'Linha 2 UTF-16 decodificada corretamente');
  finally
    Eng.Free;
  end;
end;

procedure TestFormatters;
var
  JsonLine, XmlLine: string;
  Fmt: TFormattedPayload;
  Tokens: TArray<TSyntaxToken>;
begin
  WriteLn('--- 4. JSON & XML Auto-Formatting + Syntax Tokenizing ---');
  JsonLine := '2026-12-18 16:20:01 [INFO] Response: {"user":{"id":42,"name":"Renato"},"active":true,"tags":["ztail","freeware"]} done';
  Check(DetectPayloadKindFast(JsonLine) = pkJSON, 'DetectPayloadKindFast detectou JSON');
  Fmt := DetectAndFormatLine(JsonLine);
  Check(Fmt.Kind = pkJSON, 'DetectAndFormatLine extraiu JSON embutido na linha de log');
  Check(Pos('"name": "Renato"', Fmt.FormattedBody) > 0, 'JSON formatado com indentacao');
  Check(Pos('Response:', Fmt.Prefix) > 0, 'Prefixo do log preservado');
  Check(Fmt.Suffix = 'done', 'Sufixo do log preservado');
  Tokens := TokenizeLine('  "active": true,', pkJSON);
  Check(Length(Tokens) >= 4, 'TokenizeLine JSON gerou tokens de syntax highlight');

  XmlLine := '2026-12-18 16:21:00 [DEBUG] SOAP: <Envelope version="1.0"><Body><Status>OK</Status></Body></Envelope>';
  Check(DetectPayloadKindFast(XmlLine) = pkXML, 'DetectPayloadKindFast detectou XML');
  Fmt := DetectAndFormatLine(XmlLine);
  Check(Fmt.Kind = pkXML, 'DetectAndFormatLine extraiu XML embutido na linha de log');
  Check(Pos('<Status>OK</Status>', Fmt.FormattedBody) > 0, 'XML formatado corretamente');
  Tokens := TokenizeLine('  <Envelope version="1.0">', pkXML);
  Check(Length(Tokens) >= 4, 'TokenizeLine XML gerou tokens de syntax highlight');
end;

procedure TestSettingsAndProfiles(const TempDir: string);
var
  S: TZSettings;
  ExportFile: string;
  Imp: THighlightProfile;
begin
  WriteLn('--- 5. Highlight Profiles & JSON Export/Import ---');
  S := TZSettings.Create;
  try
    Check(S.Profiles.Count >= 3, 'Perfis padrao criados (Logs Gerais, HTTP/API, SQL)');
    Check(S.GetActiveProfile <> nil, 'Perfil ativo disponivel');
    Check(S.GetActiveProfile.Rules[1].Matches('2026-12-18 [ERROR] Crash'), 'Regra Regex ERROR bateu corretamente');

    ExportFile := TPath.Combine(TempDir, 'profile_export.json');
    S.ExportProfileToFile(S.GetActiveProfile, ExportFile);
    Check(FileExists(ExportFile), 'Exportacao de perfil para JSON criada');
    Imp := S.ImportProfileFromFile(ExportFile);
    Check((Imp <> nil) and (Imp.Rules.Count = S.GetActiveProfile.Rules.Count),
      'Importacao de perfil JSON preservou todas as regras');
  finally
    S.Free;
  end;
end;

procedure TestWindowsEventViewer;
var
  Channels: TArray<string>;
  Eng: TLogEngine;
  Fmt: TFormattedPayload;
begin
  WriteLn('--- 6. Windows Event Viewer (Native wevtapi.dll) ---');
  Channels := ListEventLogChannels;
  Check(Length(Channels) >= 4, Format('Canais do Windows Event Viewer listados (%d canais)', [Length(Channels)]));
  Check(SameText(Channels[0], 'Application'), 'Primeiro canal classico = Application');

  Eng := TLogEngine.Create;
  try
    Check(Eng.OpenEventLog('Application', 25), 'Abrir canal Application do Windows Event Viewer');
    Check(Eng.IsEventLog and (Eng.TotalLineCount > 0), Format('Eventos carregados do canal Application (%d eventos)', [Eng.TotalLineCount]));
    Check(Pos('<Event', Eng.GetRealLineInspectText(0)) > 0, 'XML completo do evento disponivel para o Inspetor');
    Fmt := DetectAndFormatLine(Eng.GetRealLineInspectText(0));
    Check(Fmt.Kind = pkXML, 'Inspetor detectou e formatou XML do evento do Windows');
  finally
    Eng.Free;
  end;
end;

var
  TempDir: string;
begin
  Passed := 0;
  Failed := 0;
  TempDir := TPath.Combine(TPath.GetTempPath, 'ZTailTestRun_' + IntToStr(GetTickCount));
  ForceDirectories(TempDir);
  try
    try
      TestLargeFileAndTailing(TempDir);
      TestEncodings(TempDir);
      TestFormatters;
      TestSettingsAndProfiles(TempDir);
      TestWindowsEventViewer;
    except
      on E: Exception do
      begin
        Inc(Failed);
        WriteLn('  [EXCEPTION] ', E.ClassName, ': ', E.Message);
      end;
    end;
  finally
    try TDirectory.Delete(TempDir, True); except end;
  end;

  WriteLn;
  WriteLn(Format('=== RESULTADO: %d passaram, %d falharam ===', [Passed, Failed]));
  if Failed > 0 then
    ExitCode := 1
  else
    ExitCode := 0;
end.
