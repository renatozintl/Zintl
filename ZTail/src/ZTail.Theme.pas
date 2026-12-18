unit ZTail.Theme;

interface

uses
  Winapi.Windows,
  Winapi.Dwmapi,
  System.SysUtils,
  System.UITypes,
  Vcl.Graphics,
  Vcl.Forms,
  Vcl.Controls;

type
  TZThemeMode = (tmDark, tmLight);

  TZThemePalette = record
    Mode: TZThemeMode;
    // Surfaces
    AppBg: TColor;
    ToolbarBg: TColor;
    PanelBg: TColor;
    ElevatedBg: TColor;
    InputBg: TColor;
    InputFocusBg: TColor;
    LogBg: TColor;
    LogAltBg: TColor;
    GutterBg: TColor;
    InspectorBg: TColor;
    StatusBarBg: TColor;
    // Borders & Dividers
    Border: TColor;
    BorderSubtle: TColor;
    Divider: TColor;
    // Text
    TextPrimary: TColor;
    TextSecondary: TColor;
    TextMuted: TColor;
    LogText: TColor;
    GutterText: TColor;
    // Accents
    Accent: TColor;
    AccentHover: TColor;
    AccentText: TColor;
    AccentSoftBg: TColor;
    SecondaryAccent: TColor;
    // Interactive States
    ButtonBg: TColor;
    ButtonHoverBg: TColor;
    ButtonActiveBg: TColor;
    TabBg: TColor;
    TabHoverBg: TColor;
    TabActiveBg: TColor;
    // Log View specific
    SelectionBg: TColor;
    SelectionBorder: TColor;
    CurrentLineBg: TColor;
    SearchMatchBg: TColor;
    SearchMatchText: TColor;
    SearchCurrentBg: TColor;
    SearchCurrentText: TColor;
    BookmarkColor: TColor;
    BookmarkBg: TColor;
    // Status Badges
    SuccessColor: TColor;
    WarningColor: TColor;
    ErrorColor: TColor;
    InfoColor: TColor;
    // Syntax colors for JSON/XML Inspector
    SynKey: TColor;
    SynString: TColor;
    SynNumber: TColor;
    SynBoolNull: TColor;
    SynPunct: TColor;
    SynTag: TColor;
    SynAttr: TColor;
    SynComment: TColor;
  end;

function GetDarkPalette: TZThemePalette;
function GetLightPalette: TZThemePalette;
function GetPalette(Mode: TZThemeMode): TZThemePalette;
function ColorToHex(Color: TColor): string;
function HexToColor(const Hex: string; DefaultColor: TColor = clNone): TColor;
function BlendColor(C1, C2: TColor; Alpha: Single): TColor;
procedure ApplyWindowTitleBarTheme(Handle: HWND; IsDark: Boolean);
function PickMonoFontName: string;
function PickUIFontName: string;

implementation

uses
  System.Math;

function RGBColor(R, G, B: Byte): TColor; inline;
begin
  Result := TColor(RGB(R, G, B));
end;

function GetDarkPalette: TZThemePalette;
begin
  Result.Mode := tmDark;
  // High-contrast Carbon Dark palette with vibrant ZTail Orange & Amber accents
  Result.AppBg := RGBColor(11, 13, 18);           // #0B0D12
  Result.ToolbarBg := RGBColor(20, 23, 32);       // #141720
  Result.PanelBg := RGBColor(17, 20, 28);         // #11141C
  Result.ElevatedBg := RGBColor(30, 35, 48);      // #1E2330
  Result.InputBg := RGBColor(13, 16, 23);         // #0D1017
  Result.InputFocusBg := RGBColor(20, 24, 34);    // #141822
  Result.LogBg := RGBColor(11, 13, 18);           // #0B0D12
  Result.LogAltBg := RGBColor(15, 18, 25);        // #0F1219
  Result.GutterBg := RGBColor(16, 19, 27);        // #10131B
  Result.InspectorBg := RGBColor(14, 17, 24);     // #0E1118
  Result.StatusBarBg := RGBColor(20, 23, 32);     // #141720

  Result.Border := RGBColor(58, 67, 86);          // #3A4356 (crisp, never washed out)
  Result.BorderSubtle := RGBColor(40, 47, 63);    // #282F3F
  Result.Divider := RGBColor(255, 107, 0);        // Subtle orange-accented split handle

  Result.TextPrimary := RGBColor(245, 248, 255);  // #F5F8FF (bright crisp white)
  Result.TextSecondary := RGBColor(194, 204, 222);// #C2CCDE (high-readability silver)
  Result.TextMuted := RGBColor(132, 145, 168);    // #8491A8
  Result.LogText := RGBColor(238, 243, 252);      // #EEF3FC
  Result.GutterText := RGBColor(124, 138, 162);   // #7C8AA2

  Result.Accent := RGBColor(255, 115, 15);        // #FF730F (Vibrant Orange)
  Result.AccentHover := RGBColor(255, 145, 56);   // #FF9138 (Bright Hover Orange)
  Result.AccentText := RGBColor(255, 255, 255);   // Crisp White on Orange
  Result.AccentSoftBg := RGBColor(66, 32, 10);    // #42200A (Warm Glowing Orange Tint)
  Result.SecondaryAccent := RGBColor(255, 186, 46);// #FFBA2E (Warm Amber Gold)

  Result.ButtonBg := RGBColor(32, 37, 50);        // #202532
  Result.ButtonHoverBg := RGBColor(46, 53, 71);   // #2E3547
  Result.ButtonActiveBg := RGBColor(74, 36, 10);  // #4A240A

  Result.TabBg := RGBColor(17, 20, 28);
  Result.TabHoverBg := RGBColor(30, 35, 48);
  Result.TabActiveBg := RGBColor(11, 13, 18);

  Result.SelectionBg := RGBColor(68, 36, 14);     // #44240E (Rich warm orange selection)
  Result.SelectionBorder := RGBColor(255, 122, 24);// #FF7A18
  Result.CurrentLineBg := RGBColor(28, 32, 44);   // #1C202C

  Result.SearchMatchBg := RGBColor(146, 64, 14);  // #92400E
  Result.SearchMatchText := RGBColor(255, 243, 196);
  Result.SearchCurrentBg := RGBColor(255, 115, 15);// #FF730F
  Result.SearchCurrentText := RGBColor(255, 255, 255);

  Result.BookmarkColor := RGBColor(255, 140, 36); // #FF8C24
  Result.BookmarkBg := RGBColor(44, 26, 14);      // #2C1A0E

  Result.SuccessColor := RGBColor(52, 211, 153);  // #34D399
  Result.WarningColor := RGBColor(255, 186, 46);  // #FFBA2E
  Result.ErrorColor := RGBColor(255, 92, 92);     // #FF5C5C
  Result.InfoColor := RGBColor(96, 175, 255);     // #60AFFF

  Result.SynKey := RGBColor(255, 158, 68);        // #FF9E44 (Orange keys!)
  Result.SynString := RGBColor(134, 239, 172);    // #86EFAC (Fresh green strings)
  Result.SynNumber := RGBColor(255, 214, 102);    // #FFD666 (Warm gold numbers)
  Result.SynBoolNull := RGBColor(196, 181, 253);  // #C4B5FD (Violet bool/null)
  Result.SynPunct := RGBColor(168, 180, 200);     // #A8B4C8
  Result.SynTag := RGBColor(255, 132, 36);        // #FF8424 (Orange XML tags)
  Result.SynAttr := RGBColor(253, 224, 71);       // #FDE047 (Gold XML attrs)
  Result.SynComment := RGBColor(124, 138, 162);   // #7C8AA2
end;

function GetLightPalette: TZThemePalette;
begin
  Result.Mode := tmLight;
  // Crisp Clean Light palette with vivid ZTail Orange & Warm Amber accents
  Result.AppBg := RGBColor(250, 250, 252);        // #FAFAFC
  Result.ToolbarBg := RGBColor(255, 255, 255);    // #FFFFFF
  Result.PanelBg := RGBColor(244, 245, 248);      // #F4F5F8
  Result.ElevatedBg := RGBColor(255, 255, 255);   // #FFFFFF
  Result.InputBg := RGBColor(255, 255, 255);      // #FFFFFF
  Result.InputFocusBg := RGBColor(255, 253, 250);
  Result.LogBg := RGBColor(255, 255, 255);        // #FFFFFF
  Result.LogAltBg := RGBColor(252, 249, 246);     // Subtle warm ivory alt row
  Result.GutterBg := RGBColor(244, 245, 248);     // #F4F5F8
  Result.InspectorBg := RGBColor(250, 249, 247);  // #FAF9F7
  Result.StatusBarBg := RGBColor(244, 245, 248);  // #F4F5F8

  Result.Border := RGBColor(196, 204, 218);       // #C4CCDA
  Result.BorderSubtle := RGBColor(220, 226, 236); // #DCE2EC
  Result.Divider := RGBColor(249, 115, 22);       // Vibrant Orange split handle

  Result.TextPrimary := RGBColor(15, 23, 42);     // #0F172A
  Result.TextSecondary := RGBColor(55, 65, 81);   // #374151
  Result.TextMuted := RGBColor(120, 132, 150);    // #788496
  Result.LogText := RGBColor(18, 24, 38);         // #121826
  Result.GutterText := RGBColor(124, 136, 154);   // #7C889A

  Result.Accent := RGBColor(234, 88, 12);         // #EA580C (Vivid Deep Orange)
  Result.AccentHover := RGBColor(249, 115, 22);   // #F97316
  Result.AccentText := RGBColor(255, 255, 255);
  Result.AccentSoftBg := RGBColor(255, 237, 213); // #FFEDD5 (Warm Orange Pill)
  Result.SecondaryAccent := RGBColor(217, 119, 6);// #D97706 (Rich Amber)

  Result.ButtonBg := RGBColor(243, 244, 246);
  Result.ButtonHoverBg := RGBColor(254, 235, 214);// Warm orange hover
  Result.ButtonActiveBg := RGBColor(255, 237, 213);

  Result.TabBg := RGBColor(241, 243, 247);
  Result.TabHoverBg := RGBColor(254, 238, 222);
  Result.TabActiveBg := RGBColor(255, 255, 255);

  Result.SelectionBg := RGBColor(255, 237, 213);  // #FFEDD5
  Result.SelectionBorder := RGBColor(234, 88, 12);// #EA580C
  Result.CurrentLineBg := RGBColor(255, 247, 237);// #FFF7ED

  Result.SearchMatchBg := RGBColor(254, 240, 138);// #FEF08A
  Result.SearchMatchText := RGBColor(124, 45, 18);
  Result.SearchCurrentBg := RGBColor(234, 88, 12);// #EA580C
  Result.SearchCurrentText := RGBColor(255, 255, 255);

  Result.BookmarkColor := RGBColor(234, 88, 12);  // #EA580C
  Result.BookmarkBg := RGBColor(255, 244, 230);   // #FFF4E6

  Result.SuccessColor := RGBColor(5, 150, 105);   // #059669
  Result.WarningColor := RGBColor(217, 119, 6);   // #D97706
  Result.ErrorColor := RGBColor(220, 38, 38);     // #DC2626
  Result.InfoColor := RGBColor(37, 99, 235);      // #2563EB

  Result.SynKey := RGBColor(194, 65, 12);         // #C2410C (Burnt orange keys)
  Result.SynString := RGBColor(21, 128, 61);      // #15803D
  Result.SynNumber := RGBColor(180, 83, 9);       // #B45309
  Result.SynBoolNull := RGBColor(109, 40, 217);   // #6D28D9
  Result.SynPunct := RGBColor(100, 116, 139);     // #64748B
  Result.SynTag := RGBColor(234, 88, 12);         // #EA580C
  Result.SynAttr := RGBColor(161, 98, 7);         // #A16207
  Result.SynComment := RGBColor(148, 163, 184);   // #94A3B8
end;

function GetPalette(Mode: TZThemeMode): TZThemePalette;
begin
  if Mode = tmDark then
    Result := GetDarkPalette
  else
    Result := GetLightPalette;
end;

function ColorToHex(Color: TColor): string;
var
  C: COLORREF;
begin
  if Color = clNone then
    Exit('');
  C := ColorToRGB(Color);
  Result := Format('#%.2x%.2x%.2x', [GetRValue(C), GetGValue(C), GetBValue(C)]);
end;

function HexToColor(const Hex: string; DefaultColor: TColor): TColor;
var
  S: string;
  R, G, B: Integer;
begin
  S := Trim(Hex);
  if S = '' then
    Exit(DefaultColor);
  if S[1] = '#' then
    Delete(S, 1, 1);
  if Length(S) <> 6 then
    Exit(DefaultColor);
  if TryStrToInt('$' + Copy(S, 1, 2), R) and
     TryStrToInt('$' + Copy(S, 3, 2), G) and
     TryStrToInt('$' + Copy(S, 5, 2), B) then
    Result := TColor(RGB(R, G, B))
  else
    Result := DefaultColor;
end;

function BlendColor(C1, C2: TColor; Alpha: Single): TColor;
var
  RGB1, RGB2: COLORREF;
  R, G, B: Byte;
begin
  Alpha := EnsureRange(Alpha, 0.0, 1.0);
  RGB1 := ColorToRGB(C1);
  RGB2 := ColorToRGB(C2);
  R := Round(GetRValue(RGB1) * (1 - Alpha) + GetRValue(RGB2) * Alpha);
  G := Round(GetGValue(RGB1) * (1 - Alpha) + GetGValue(RGB2) * Alpha);
  B := Round(GetBValue(RGB1) * (1 - Alpha) + GetBValue(RGB2) * Alpha);
  Result := TColor(RGB(R, G, B));
end;

procedure ApplyWindowTitleBarTheme(Handle: HWND; IsDark: Boolean);
const
  DWMWA_USE_IMMERSIVE_DARK_MODE_BEFORE_20H1 = 19;
  DWMWA_USE_IMMERSIVE_DARK_MODE = 20;
var
  UseDark: BOOL;
begin
  if Handle = 0 then
    Exit;
  UseDark := IsDark;
  if Failed(DwmSetWindowAttribute(Handle, DWMWA_USE_IMMERSIVE_DARK_MODE, @UseDark, SizeOf(UseDark))) then
    DwmSetWindowAttribute(Handle, DWMWA_USE_IMMERSIVE_DARK_MODE_BEFORE_20H1, @UseDark, SizeOf(UseDark));
end;

function PickMonoFontName: string;
const
  Candidates: array[0..4] of string = (
    'Cascadia Mono',
    'JetBrains Mono',
    'Consolas',
    'Lucida Console',
    'Courier New'
  );
var
  I: Integer;
begin
  for I := Low(Candidates) to High(Candidates) do
    if Screen.Fonts.IndexOf(Candidates[I]) >= 0 then
      Exit(Candidates[I]);
  Result := 'Consolas';
end;

function PickUIFontName: string;
const
  Candidates: array[0..2] of string = (
    'Segoe UI Variable Text',
    'Segoe UI',
    'Tahoma'
  );
var
  I: Integer;
begin
  for I := Low(Candidates) to High(Candidates) do
    if Screen.Fonts.IndexOf(Candidates[I]) >= 0 then
      Exit(Candidates[I]);
  Result := 'Segoe UI';
end;

end.
