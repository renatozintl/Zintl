unit ZTail.Settings;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.RegularExpressions,
  System.IOUtils,
  Vcl.Graphics,
  ZTail.Theme;

type
  THighlightRule = class
  private
    FCompiledRegex: TRegEx;
    FRegexValid: Boolean;
    FRegexCompiled: Boolean;
    FPattern: string;
    FIsRegex: Boolean;
    FCaseSensitive: Boolean;
    procedure InvalidateRegex;
  public
    Name: string;
    Enabled: Boolean;
    MatchWholeLine: Boolean;
    BgColorDark: TColor;
    FgColorDark: TColor;
    BgColorLight: TColor;
    FgColorLight: TColor;
    Bold: Boolean;
    Italic: Boolean;
    IsErrorAlert: Boolean; // Highlights background tab badge red when matched
    constructor Create;
    function Clone: THighlightRule;
    function Matches(const Line: string): Boolean;
    function FindMatchSpan(const Line: string; out MatchStart, MatchLen: Integer): Boolean;
    function ToJSON: TJSONObject;
    procedure FromJSON(Obj: TJSONObject);
    property Pattern: string read FPattern write FPattern;
    property IsRegex: Boolean read FIsRegex write FIsRegex;
    property CaseSensitive: Boolean read FCaseSensitive write FCaseSensitive;
    procedure Recompile;
  end;

  THighlightProfile = class
  public
    Name: string;
    Rules: TObjectList<THighlightRule>;
    constructor Create(const AName: string = '');
    destructor Destroy; override;
    function Clone: THighlightProfile;
    function ToJSON: TJSONObject;
    procedure FromJSON(Obj: TJSONObject);
  end;

  TZSettings = class
  private
    FConfigPath: string;
    function ResolveConfigPath: string;
    procedure CreateDefaultProfiles;
  public
    ThemeMode: TZThemeMode;
    FontName: string;
    FontSize: Integer;
    ShowLineNumbers: Boolean;
    FollowTailDefault: Boolean;
    PollIntervalMs: Integer;
    InspectorVisible: Boolean;
    InspectorHeight: Integer;
    ActiveProfileName: string;
    Profiles: TObjectList<THighlightProfile>;
    RecentFiles: TStringList;
    WindowLeft: Integer;
    WindowTop: Integer;
    WindowWidth: Integer;
    WindowHeight: Integer;
    WindowMaximized: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure Load;
    procedure Save;
    function GetActiveProfile: THighlightProfile;
    function FindProfile(const AName: string): THighlightProfile;
    procedure AddRecentFile(const FilePath: string);
    procedure ExportProfileToFile(Profile: THighlightProfile; const FilePath: string);
    function ImportProfileFromFile(const FilePath: string): THighlightProfile;
    property ConfigPath: string read FConfigPath;
  end;

implementation

uses
  Winapi.Windows,
  System.StrUtils;

{ THighlightRule }

constructor THighlightRule.Create;
begin
  inherited Create;
  Enabled := True;
  MatchWholeLine := True;
  BgColorDark := clNone;
  FgColorDark := clNone;
  BgColorLight := clNone;
  FgColorLight := clNone;
  Bold := False;
  Italic := False;
  IsErrorAlert := False;
  FRegexCompiled := False;
  FRegexValid := False;
end;

function THighlightRule.Clone: THighlightRule;
begin
  Result := THighlightRule.Create;
  Result.Name := Name;
  Result.FPattern := FPattern;
  Result.FIsRegex := FIsRegex;
  Result.FCaseSensitive := FCaseSensitive;
  Result.Enabled := Enabled;
  Result.MatchWholeLine := MatchWholeLine;
  Result.BgColorDark := BgColorDark;
  Result.FgColorDark := FgColorDark;
  Result.BgColorLight := BgColorLight;
  Result.FgColorLight := FgColorLight;
  Result.Bold := Bold;
  Result.Italic := Italic;
  Result.IsErrorAlert := IsErrorAlert;
end;

procedure THighlightRule.InvalidateRegex;
begin
  FRegexCompiled := False;
  FRegexValid := False;
end;

procedure THighlightRule.Recompile;
var
  Opts: TRegExOptions;
begin
  InvalidateRegex;
  if (not FIsRegex) or (FPattern = '') then
    Exit;
  Opts := [roCompiled];
  if not FCaseSensitive then
    Include(Opts, roIgnoreCase);
  try
    FCompiledRegex := TRegEx.Create(FPattern, Opts);
    FRegexValid := True;
  except
    FRegexValid := False;
  end;
  FRegexCompiled := True;
end;

function THighlightRule.Matches(const Line: string): Boolean;
begin
  if (not Enabled) or (FPattern = '') or (Line = '') then
    Exit(False);

  if FIsRegex then
  begin
    if not FRegexCompiled then
      Recompile;
    if not FRegexValid then
      Exit(False);
    try
      Result := FCompiledRegex.IsMatch(Line);
    except
      Result := False;
    end;
  end
  else
  begin
    if FCaseSensitive then
      Result := Pos(FPattern, Line) > 0
    else
      Result := ContainsText(Line, FPattern);
  end;
end;

function THighlightRule.FindMatchSpan(const Line: string; out MatchStart, MatchLen: Integer): Boolean;
var
  M: TMatch;
  P: Integer;
begin
  MatchStart := 0;
  MatchLen := 0;
  if (not Enabled) or (FPattern = '') or (Line = '') then
    Exit(False);

  if FIsRegex then
  begin
    if not FRegexCompiled then
      Recompile;
    if not FRegexValid then
      Exit(False);
    try
      M := FCompiledRegex.Match(Line);
      if M.Success then
      begin
        MatchStart := M.Index;
        MatchLen := M.Length;
        Exit(True);
      end;
    except
      Exit(False);
    end;
    Exit(False);
  end
  else
  begin
    if FCaseSensitive then
      P := Pos(FPattern, Line)
    else
      P := Pos(LowerCase(FPattern), LowerCase(Line));
    if P > 0 then
    begin
      MatchStart := P;
      MatchLen := Length(FPattern);
      Exit(True);
    end;
    Exit(False);
  end;
end;

function THighlightRule.ToJSON: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', Name);
  Result.AddPair('pattern', FPattern);
  Result.AddPair('isRegex', TJSONBool.Create(FIsRegex));
  Result.AddPair('caseSensitive', TJSONBool.Create(FCaseSensitive));
  Result.AddPair('enabled', TJSONBool.Create(Enabled));
  Result.AddPair('matchWholeLine', TJSONBool.Create(MatchWholeLine));
  Result.AddPair('bgDark', ColorToHex(BgColorDark));
  Result.AddPair('fgDark', ColorToHex(FgColorDark));
  Result.AddPair('bgLight', ColorToHex(BgColorLight));
  Result.AddPair('fgLight', ColorToHex(FgColorLight));
  Result.AddPair('bold', TJSONBool.Create(Bold));
  Result.AddPair('italic', TJSONBool.Create(Italic));
  Result.AddPair('isErrorAlert', TJSONBool.Create(IsErrorAlert));
end;

procedure THighlightRule.FromJSON(Obj: TJSONObject);
var
  S: string;
  B: Boolean;
begin
  if Obj = nil then
    Exit;
  if Obj.TryGetValue<string>('name', S) then Name := S;
  if Obj.TryGetValue<string>('pattern', S) then FPattern := S;
  if Obj.TryGetValue<Boolean>('isRegex', B) then FIsRegex := B;
  if Obj.TryGetValue<Boolean>('caseSensitive', B) then FCaseSensitive := B;
  if Obj.TryGetValue<Boolean>('enabled', B) then Enabled := B;
  if Obj.TryGetValue<Boolean>('matchWholeLine', B) then MatchWholeLine := B;
  if Obj.TryGetValue<string>('bgDark', S) then BgColorDark := HexToColor(S, clNone);
  if Obj.TryGetValue<string>('fgDark', S) then FgColorDark := HexToColor(S, clNone);
  if Obj.TryGetValue<string>('bgLight', S) then BgColorLight := HexToColor(S, clNone);
  if Obj.TryGetValue<string>('fgLight', S) then FgColorLight := HexToColor(S, clNone);
  if Obj.TryGetValue<Boolean>('bold', B) then Bold := B;
  if Obj.TryGetValue<Boolean>('italic', B) then Italic := B;
  if Obj.TryGetValue<Boolean>('isErrorAlert', B) then IsErrorAlert := B;
  InvalidateRegex;
end;

{ THighlightProfile }

constructor THighlightProfile.Create(const AName: string);
begin
  inherited Create;
  Name := AName;
  Rules := TObjectList<THighlightRule>.Create(True);
end;

destructor THighlightProfile.Destroy;
begin
  Rules.Free;
  inherited;
end;

function THighlightProfile.Clone: THighlightProfile;
var
  R: THighlightRule;
begin
  Result := THighlightProfile.Create(Name);
  for R in Rules do
    Result.Rules.Add(R.Clone);
end;

function THighlightProfile.ToJSON: TJSONObject;
var
  Arr: TJSONArray;
  R: THighlightRule;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', Name);
  Arr := TJSONArray.Create;
  for R in Rules do
    Arr.AddElement(R.ToJSON);
  Result.AddPair('rules', Arr);
end;

procedure THighlightProfile.FromJSON(Obj: TJSONObject);
var
  S: string;
  Arr: TJSONArray;
  I: Integer;
  R: THighlightRule;
begin
  if Obj = nil then
    Exit;
  if Obj.TryGetValue<string>('name', S) then
    Name := S;
  Rules.Clear;
  if Obj.TryGetValue<TJSONArray>('rules', Arr) then
  begin
    for I := 0 to Arr.Count - 1 do
    begin
      if Arr.Items[I] is TJSONObject then
      begin
        R := THighlightRule.Create;
        R.FromJSON(TJSONObject(Arr.Items[I]));
        Rules.Add(R);
      end;
    end;
  end;
end;

{ TZSettings }

constructor TZSettings.Create;
begin
  inherited Create;
  ThemeMode := tmDark;
  FontName := PickMonoFontName;
  FontSize := 10;
  ShowLineNumbers := True;
  FollowTailDefault := True;
  PollIntervalMs := 150;
  InspectorVisible := True;
  InspectorHeight := 190;
  WindowLeft := 120;
  WindowTop := 80;
  WindowWidth := 1340;
  WindowHeight := 820;
  WindowMaximized := False;
  Profiles := TObjectList<THighlightProfile>.Create(True);
  RecentFiles := TStringList.Create;
  FConfigPath := ResolveConfigPath;
  CreateDefaultProfiles;
end;

destructor TZSettings.Destroy;
begin
  RecentFiles.Free;
  Profiles.Free;
  inherited;
end;

function TZSettings.ResolveConfigPath: string;
var
  ExeDir, PortablePath, TestFile, AppDataDir: string;
  H: THandle;
begin
  ExeDir := ExtractFilePath(ParamStr(0));
  PortablePath := TPath.Combine(ExeDir, 'ZTail.json');

  // Prefer portable ZTail.json next to executable if directory is writable
  if FileExists(PortablePath) then
    Exit(PortablePath);

  TestFile := TPath.Combine(ExeDir, '.ztail_write_test');
  H := CreateFile(PChar(TestFile), GENERIC_WRITE, 0, nil, CREATE_ALWAYS,
    FILE_ATTRIBUTE_HIDDEN or FILE_FLAG_DELETE_ON_CLOSE, 0);
  if H <> INVALID_HANDLE_VALUE then
  begin
    CloseHandle(H);
    Exit(PortablePath);
  end;

  AppDataDir := TPath.Combine(TPath.GetHomePath, 'Zintl\ZTail');
  ForceDirectories(AppDataDir);
  Result := TPath.Combine(AppDataDir, 'ZTail.json');
end;

procedure TZSettings.CreateDefaultProfiles;
var
  P: THighlightProfile;
  function AddRule(Prof: THighlightProfile; const AName, APattern: string;
    AIsRegex, AWholeLine: Boolean;
    const ABgDark, AFgDark, ABgLight, AFgLight: string;
    ABold: Boolean = False; AItalic: Boolean = False; AErrorAlert: Boolean = False): THighlightRule;
  begin
    Result := THighlightRule.Create;
    Result.Name := AName;
    Result.Pattern := APattern;
    Result.IsRegex := AIsRegex;
    Result.CaseSensitive := False;
    Result.MatchWholeLine := AWholeLine;
    Result.BgColorDark := HexToColor(ABgDark, clNone);
    Result.FgColorDark := HexToColor(AFgDark, clNone);
    Result.BgColorLight := HexToColor(ABgLight, clNone);
    Result.FgColorLight := HexToColor(AFgLight, clNone);
    Result.Bold := ABold;
    Result.Italic := AItalic;
    Result.IsErrorAlert := AErrorAlert;
    Prof.Rules.Add(Result);
  end;
begin
  Profiles.Clear;

  // Profile 1: Logs Gerais (Default)
  P := THighlightProfile.Create('Padrao (Logs Gerais)');
  AddRule(P, 'Fatal / Critical', '\b(FATAL|CRITICAL|PANIC|CRASH)\b', True, True,
    '#4C121D', '#FDA4AF', '#FFE4E6', '#9F1239', True, False, True);
  AddRule(P, 'Error / Exception', '\b(ERROR|ERR|EXCEPTION|FAIL|FAILED|STACKTRACE)\b', True, True,
    '#3B1419', '#FCA5A5', '#FEE2E2', '#B91C1C', True, False, True);
  AddRule(P, 'Warning', '\b(WARN|WARNING|ALERT)\b', True, True,
    '#3B280D', '#FDE68A', '#FEF3C7', '#92400E', False, False, False);
  AddRule(P, 'Success / OK', '\b(SUCCESS|SUCCEEDED|OK|READY|STARTED|CONNECTED)\b', True, False,
    '#0E3228', '#6EE7B7', '#D1FAE5', '#065F46', False, False, False);
  AddRule(P, 'Info', '\b(INFO|NOTICE)\b', True, False,
    '#102845', '#93C5FD', '#DBEAFE', '#1E40AF', False, False, False);
  AddRule(P, 'Debug / Trace', '\b(DEBUG|TRACE|VERBOSE)\b', True, True,
    '', '#64748B', '', '#94A3B8', False, True, False);
  Profiles.Add(P);

  // Profile 2: HTTP / API
  P := THighlightProfile.Create('HTTP / API');
  AddRule(P, 'HTTP 5xx Server Error', '\b5[0-9]{2}\b', True, True,
    '#45131B', '#FCA5A5', '#FEE2E2', '#991B1B', True, False, True);
  AddRule(P, 'HTTP 4xx Client Error', '\b4[0-9]{2}\b', True, True,
    '#3B280D', '#FCD34D', '#FEF3C7', '#92400E', False, False, False);
  AddRule(P, 'HTTP 2xx OK', '\b2[0-9]{2}\b', True, False,
    '#0E3228', '#6EE7B7', '#D1FAE5', '#065F46', False, False, False);
  AddRule(P, 'Metodos HTTP', '\b(GET|POST|PUT|PATCH|DELETE|OPTIONS)\b', True, False,
    '#1E2A4A', '#A5B4FC', '#E0E7FF', '#3730A3', True, False, False);
  AddRule(P, 'Timeout / Slow', '\b(TIMEOUT|TIMED OUT|SLOW|LATENCY)\b', True, True,
    '#3D1D36', '#F0ABFC', '#FAE8FF', '#86198F', True, False, True);
  Profiles.Add(P);

  // Profile 3: SQL / Banco de Dados
  P := THighlightProfile.Create('SQL / Banco de Dados');
  AddRule(P, 'Deadlock / SQL Error', '\b(DEADLOCK|ORA-[0-9]+|SQLSTATE|ERROR|ROLLBACK)\b', True, True,
    '#45131B', '#FCA5A5', '#FEE2E2', '#991B1B', True, False, True);
  AddRule(P, 'DML Write (INSERT/UPDATE/DELETE)', '\b(INSERT|UPDATE|DELETE|MERGE|TRUNCATE|DROP)\b', True, False,
    '#3B280D', '#FDBA74', '#FFEDD5', '#9A3412', True, False, False);
  AddRule(P, 'SELECT / Query', '\b(SELECT|FROM|WHERE|JOIN)\b', True, False,
    '#102845', '#7DD3FC', '#E0F2FE', '#075985', False, False, False);
  AddRule(P, 'COMMIT / BEGIN', '\b(COMMIT|BEGIN TRANSACTION|START TRANSACTION)\b', True, False,
    '#0E3228', '#6EE7B7', '#D1FAE5', '#065F46', False, False, False);
  Profiles.Add(P);

  ActiveProfileName := Profiles[0].Name;
end;

procedure TZSettings.Load;
var
  JsonStr, S: string;
  Root: TJSONValue;
  Obj: TJSONObject;
  Arr: TJSONArray;
  I, N: Integer;
  B: Boolean;
  P: THighlightProfile;
begin
  if not FileExists(FConfigPath) then
    Exit;
  try
    JsonStr := TFile.ReadAllText(FConfigPath, TEncoding.UTF8);
    Root := TJSONObject.ParseJSONValue(JsonStr);
    if not (Root is TJSONObject) then
    begin
      Root.Free;
      Exit;
    end;
    try
      Obj := TJSONObject(Root);
      if Obj.TryGetValue<string>('theme', S) then
      begin
        if SameText(S, 'light') then
          ThemeMode := tmLight
        else
          ThemeMode := tmDark;
      end;
      if Obj.TryGetValue<string>('fontName', S) and (S <> '') then FontName := S;
      if Obj.TryGetValue<Integer>('fontSize', N) and (N >= 7) and (N <= 28) then FontSize := N;
      if Obj.TryGetValue<Boolean>('showLineNumbers', B) then ShowLineNumbers := B;
      if Obj.TryGetValue<Boolean>('followTailDefault', B) then FollowTailDefault := B;
      if Obj.TryGetValue<Integer>('pollIntervalMs', N) and (N >= 50) and (N <= 5000) then PollIntervalMs := N;
      if Obj.TryGetValue<Boolean>('inspectorVisible', B) then InspectorVisible := B;
      if Obj.TryGetValue<Integer>('inspectorHeight', N) and (N >= 90) and (N <= 600) then InspectorHeight := N;
      if Obj.TryGetValue<string>('activeProfile', S) then ActiveProfileName := S;

      if Obj.TryGetValue<Integer>('windowLeft', N) then WindowLeft := N;
      if Obj.TryGetValue<Integer>('windowTop', N) then WindowTop := N;
      if Obj.TryGetValue<Integer>('windowWidth', N) and (N >= 640) then WindowWidth := N;
      if Obj.TryGetValue<Integer>('windowHeight', N) and (N >= 420) then WindowHeight := N;
      if Obj.TryGetValue<Boolean>('windowMaximized', B) then WindowMaximized := B;

      if Obj.TryGetValue<TJSONArray>('recentFiles', Arr) then
      begin
        RecentFiles.Clear;
        for I := 0 to Arr.Count - 1 do
          if Arr.Items[I] is TJSONString then
            RecentFiles.Add(TJSONString(Arr.Items[I]).Value);
      end;

      if Obj.TryGetValue<TJSONArray>('profiles', Arr) and (Arr.Count > 0) then
      begin
        Profiles.Clear;
        for I := 0 to Arr.Count - 1 do
        begin
          if Arr.Items[I] is TJSONObject then
          begin
            P := THighlightProfile.Create;
            P.FromJSON(TJSONObject(Arr.Items[I]));
            Profiles.Add(P);
          end;
        end;
      end;
    finally
      Root.Free;
    end;
  except
    // Keep defaults if config file is corrupted
  end;
  if Profiles.Count = 0 then
    CreateDefaultProfiles;
end;

procedure TZSettings.Save;
var
  Obj: TJSONObject;
  Arr: TJSONArray;
  P: THighlightProfile;
  I: Integer;
begin
  Obj := TJSONObject.Create;
  try
    if ThemeMode = tmLight then
      Obj.AddPair('theme', 'light')
    else
      Obj.AddPair('theme', 'dark');
    Obj.AddPair('fontName', FontName);
    Obj.AddPair('fontSize', TJSONNumber.Create(FontSize));
    Obj.AddPair('showLineNumbers', TJSONBool.Create(ShowLineNumbers));
    Obj.AddPair('followTailDefault', TJSONBool.Create(FollowTailDefault));
    Obj.AddPair('pollIntervalMs', TJSONNumber.Create(PollIntervalMs));
    Obj.AddPair('inspectorVisible', TJSONBool.Create(InspectorVisible));
    Obj.AddPair('inspectorHeight', TJSONNumber.Create(InspectorHeight));
    Obj.AddPair('activeProfile', ActiveProfileName);
    Obj.AddPair('windowLeft', TJSONNumber.Create(WindowLeft));
    Obj.AddPair('windowTop', TJSONNumber.Create(WindowTop));
    Obj.AddPair('windowWidth', TJSONNumber.Create(WindowWidth));
    Obj.AddPair('windowHeight', TJSONNumber.Create(WindowHeight));
    Obj.AddPair('windowMaximized', TJSONBool.Create(WindowMaximized));

    Arr := TJSONArray.Create;
    for I := 0 to RecentFiles.Count - 1 do
      Arr.Add(RecentFiles[I]);
    Obj.AddPair('recentFiles', Arr);

    Arr := TJSONArray.Create;
    for P in Profiles do
      Arr.AddElement(P.ToJSON);
    Obj.AddPair('profiles', Arr);

    try
      TFile.WriteAllText(FConfigPath, Obj.Format(2), TEncoding.UTF8);
    except
      // Ignore write failures silently
    end;
  finally
    Obj.Free;
  end;
end;

function TZSettings.FindProfile(const AName: string): THighlightProfile;
var
  P: THighlightProfile;
begin
  for P in Profiles do
    if SameText(P.Name, AName) then
      Exit(P);
  Result := nil;
end;

function TZSettings.GetActiveProfile: THighlightProfile;
begin
  Result := FindProfile(ActiveProfileName);
  if (Result = nil) and (Profiles.Count > 0) then
  begin
    Result := Profiles[0];
    ActiveProfileName := Result.Name;
  end;
end;

procedure TZSettings.AddRecentFile(const FilePath: string);
var
  Idx: Integer;
begin
  if Trim(FilePath) = '' then
    Exit;
  Idx := RecentFiles.IndexOf(FilePath);
  if Idx >= 0 then
    RecentFiles.Delete(Idx);
  RecentFiles.Insert(0, FilePath);
  while RecentFiles.Count > 15 do
    RecentFiles.Delete(RecentFiles.Count - 1);
end;

procedure TZSettings.ExportProfileToFile(Profile: THighlightProfile; const FilePath: string);
var
  Obj: TJSONObject;
begin
  if Profile = nil then
    Exit;
  Obj := Profile.ToJSON;
  try
    TFile.WriteAllText(FilePath, Obj.Format(2), TEncoding.UTF8);
  finally
    Obj.Free;
  end;
end;

function TZSettings.ImportProfileFromFile(const FilePath: string): THighlightProfile;
var
  JsonStr: string;
  Val: TJSONValue;
  BaseName: string;
  Counter: Integer;
begin
  Result := nil;
  JsonStr := TFile.ReadAllText(FilePath, TEncoding.UTF8);
  Val := TJSONObject.ParseJSONValue(JsonStr);
  if not (Val is TJSONObject) then
  begin
    Val.Free;
    Exit;
  end;
  try
    Result := THighlightProfile.Create;
    Result.FromJSON(TJSONObject(Val));
    if Trim(Result.Name) = '' then
      Result.Name := TPath.GetFileNameWithoutExtension(FilePath);
    BaseName := Result.Name;
    Counter := 2;
    while FindProfile(Result.Name) <> nil do
    begin
      Result.Name := Format('%s (%d)', [BaseName, Counter]);
      Inc(Counter);
    end;
    Profiles.Add(Result);
  finally
    Val.Free;
  end;
end;

end.
