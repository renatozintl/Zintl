unit ZTail.Controls;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  ZTail.Theme,
  ZTail.Icons;

type
  TZButtonStyle = (bsDefault, bsAccent, bsGhost, bsToggle);

  TZFlatButton = class(TCustomControl)
  private
    FPalette: TZThemePalette;
    FStyle: TZButtonStyle;
    FHover: Boolean;
    FPressed: Boolean;
    FChecked: Boolean;
    FBadgeColor: TColor;
    FShowBadge: Boolean;
    FTextAlign: TAlignment;
    FIcon: TZIconKind;
    FIconSize: Integer;
    FDropdownArrow: Boolean;
    procedure SetChecked(Value: Boolean);
    procedure SetStyle(Value: TZButtonStyle);
    procedure SetShowBadge(Value: Boolean);
    procedure SetBadgeColor(Value: TColor);
    procedure SetIcon(Value: TZIconKind);
    procedure SetDropdownArrow(Value: Boolean);
    procedure CMMouseEnter(var Msg: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Msg: TMessage); message CM_MOUSELEAVE;
    procedure CMTextChanged(var Msg: TMessage); message CM_TEXTCHANGED;
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyPalette(const APalette: TZThemePalette);
    procedure AutoSizeWidth(MinWidth: Integer = 28; PadX: Integer = 18);
    property Checked: Boolean read FChecked write SetChecked;
    property ButtonStyle: TZButtonStyle read FStyle write SetStyle;
    property ShowBadge: Boolean read FShowBadge write SetShowBadge;
    property BadgeColor: TColor read FBadgeColor write SetBadgeColor;
    property TextAlign: TAlignment read FTextAlign write FTextAlign;
    property Icon: TZIconKind read FIcon write SetIcon;
    property IconSize: Integer read FIconSize write FIconSize;
    property DropdownArrow: Boolean read FDropdownArrow write SetDropdownArrow;
    property Caption;
    property OnClick;
  end;

  TZInputBox = class(TCustomControl)
  private
    FPalette: TZThemePalette;
    FEdit: TEdit;
    FPlaceholder: string;
    FFocused: Boolean;
    FOnChange: TNotifyEvent;
    FOnEnterKey: TNotifyEvent;
    FOnEscapeKey: TNotifyEvent;
    FLeadingIcon: TZIconKind;
    FInvalidState: Boolean;
    procedure HandleEditChange(Sender: TObject);
    procedure HandleEditEnter(Sender: TObject);
    procedure HandleEditExit(Sender: TObject);
    procedure HandleEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure HandleEditKeyPress(Sender: TObject; var Key: Char);
    function GetText: string;
    procedure SetText(const Value: string);
    procedure SetPlaceholder(const Value: string);
    procedure SetInvalidState(Value: Boolean);
    procedure SetLeadingIcon(Value: TZIconKind);
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyPalette(const APalette: TZThemePalette);
    procedure FocusInput(SelectAll: Boolean = True);
    property Edit: TEdit read FEdit;
    property Text: string read GetText write SetText;
    property Placeholder: string read FPlaceholder write SetPlaceholder;
    property LeadingIcon: TZIconKind read FLeadingIcon write SetLeadingIcon;
    property InvalidState: Boolean read FInvalidState write SetInvalidState;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnEnterKey: TNotifyEvent read FOnEnterKey write FOnEnterKey;
    property OnEscapeKey: TNotifyEvent read FOnEscapeKey write FOnEscapeKey;
  end;

  TZBrandBadge = class(TCustomControl)
  private
    FPalette: TZThemePalette;
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyPalette(const APalette: TZThemePalette);
  end;

  TZSegmentedControl = class(TCustomControl)
  private
    FPalette: TZThemePalette;
    FItems: array of string;
    FIcons: array of TZIconKind;
    FSelectedIndex: Integer;
    FHoverIndex: Integer;
    FOnChange: TNotifyEvent;
    procedure SetSelectedIndex(Value: Integer);
    function HitTestSegment(X: Integer): Integer;
    procedure CMMouseLeave(var Msg: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyPalette(const APalette: TZThemePalette);
    procedure SetSegments(const Labels: array of string; const Icons: array of TZIconKind);
    property SelectedIndex: Integer read FSelectedIndex write SetSelectedIndex;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  TZTelemetryDock = class(TCustomControl)
  private
    FPalette: TZThemePalette;
    FBrandText: string;
    FFileText: string;
    FSizeText: string;
    FLinesText: string;
    FBookmarksText: string;
    FEncodingText: string;
    FStatusText: string;
    FStatusColor: TColor;
    FStatusGlow: Boolean;
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyPalette(const APalette: TZThemePalette);
    procedure SetTelemetry(const AFile, ASize, ALines, ABookmarks, AEncoding, AStatus: string;
      AStatusColor: TColor; AGlow: Boolean);
  end;

implementation

uses
  Winapi.CommCtrl;

{ TZFlatButton }

constructor TZFlatButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque, csCaptureMouse];
  DoubleBuffered := True;
  Width := 84;
  Height := 28;
  Cursor := crHandPoint;
  FStyle := bsDefault;
  FTextAlign := taCenter;
  FBadgeColor := clNone;
  FIcon := ziNone;
  FIconSize := 14;
  FDropdownArrow := False;
  FPalette := GetDarkPalette;
  Font.Name := PickUIFontName;
  Font.Size := 9;
end;

procedure TZFlatButton.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Invalidate;
end;

procedure TZFlatButton.AutoSizeWidth(MinWidth, PadX: Integer);
var
  Bmp: TBitmap;
  W: Integer;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(Font);
    if FStyle = bsAccent then
      Bmp.Canvas.Font.Style := [fsBold];
    W := Bmp.Canvas.TextWidth(Caption) + PadX;
    if FIcon <> ziNone then
      Inc(W, FIconSize + 6);
    if FShowBadge then
      Inc(W, 11);
    if FDropdownArrow then
      Inc(W, 14);
    Width := Max(MinWidth, W);
  finally
    Bmp.Free;
  end;
end;

procedure TZFlatButton.SetChecked(Value: Boolean);
begin
  if FChecked <> Value then
  begin
    FChecked := Value;
    Invalidate;
  end;
end;

procedure TZFlatButton.SetStyle(Value: TZButtonStyle);
begin
  if FStyle <> Value then
  begin
    FStyle := Value;
    Invalidate;
  end;
end;

procedure TZFlatButton.SetShowBadge(Value: Boolean);
begin
  if FShowBadge <> Value then
  begin
    FShowBadge := Value;
    Invalidate;
  end;
end;

procedure TZFlatButton.SetBadgeColor(Value: TColor);
begin
  if FBadgeColor <> Value then
  begin
    FBadgeColor := Value;
    Invalidate;
  end;
end;

procedure TZFlatButton.SetIcon(Value: TZIconKind);
begin
  if FIcon <> Value then
  begin
    FIcon := Value;
    Invalidate;
  end;
end;

procedure TZFlatButton.SetDropdownArrow(Value: Boolean);
begin
  if FDropdownArrow <> Value then
  begin
    FDropdownArrow := Value;
    Invalidate;
  end;
end;

procedure TZFlatButton.CMMouseEnter(var Msg: TMessage);
begin
  inherited;
  FHover := True;
  Invalidate;
end;

procedure TZFlatButton.CMMouseLeave(var Msg: TMessage);
begin
  inherited;
  FHover := False;
  FPressed := False;
  Invalidate;
end;

procedure TZFlatButton.CMTextChanged(var Msg: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TZFlatButton.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TZFlatButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button = mbLeft then
  begin
    FPressed := True;
    Invalidate;
  end;
end;

procedure TZFlatButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if FPressed then
  begin
    FPressed := False;
    Invalidate;
  end;
end;

procedure TZFlatButton.Paint;
var
  R, TextR: TRect;
  BgCol, BorderCol, TextCol, IconCol, ParentBg: TColor;
  DrawFlags: UINT;
  DotX, DotY, ContentW, TextW, CurX, IconY: Integer;
begin
  R := ClientRect;
  if Parent is TPanel then
    ParentBg := TPanel(Parent).Color
  else
    ParentBg := FPalette.ToolbarBg;

  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ParentBg;
  Canvas.FillRect(R);

  case FStyle of
    bsAccent:
      begin
        if not Enabled then
          BgCol := FPalette.ButtonBg
        else if FPressed then
          BgCol := BlendColor(FPalette.Accent, clBlack, 0.15)
        else if FHover then
          BgCol := FPalette.AccentHover
        else
          BgCol := FPalette.Accent;
        BorderCol := BgCol;
        if Enabled then TextCol := FPalette.AccentText else TextCol := FPalette.TextMuted;
      end;
    bsToggle:
      begin
        if FChecked then
        begin
          if FHover then
            BgCol := BlendColor(FPalette.AccentSoftBg, FPalette.Accent, 0.32)
          else
            BgCol := FPalette.AccentSoftBg;
          BorderCol := FPalette.Accent;
          if FPalette.Mode = tmDark then
            TextCol := FPalette.AccentHover
          else
            TextCol := FPalette.Accent;
        end
        else
        begin
          if FHover then
          begin
            BgCol := FPalette.ButtonHoverBg;
            BorderCol := FPalette.Accent;
            TextCol := FPalette.TextPrimary;
          end
          else
          begin
            BgCol := FPalette.ButtonBg;
            BorderCol := FPalette.Border;
            TextCol := FPalette.TextSecondary;
          end;
        end;
      end;
    bsGhost:
      begin
        if FChecked then
        begin
          BgCol := FPalette.AccentSoftBg;
          BorderCol := FPalette.Accent;
          TextCol := FPalette.Accent;
        end
        else if FHover then
        begin
          BgCol := FPalette.ButtonHoverBg;
          BorderCol := FPalette.Accent;
          TextCol := FPalette.TextPrimary;
        end
        else
        begin
          BgCol := clNone;
          BorderCol := clNone;
          TextCol := FPalette.TextSecondary;
        end;
      end;
  else
    begin
      if not Enabled then
      begin
        BgCol := FPalette.PanelBg;
        BorderCol := FPalette.BorderSubtle;
        TextCol := FPalette.TextMuted;
      end
      else if FPressed then
      begin
        BgCol := BlendColor(FPalette.ButtonHoverBg, FPalette.Accent, 0.16);
        BorderCol := FPalette.Accent;
        TextCol := FPalette.TextPrimary;
      end
      else if FHover then
      begin
        BgCol := FPalette.ButtonHoverBg;
        BorderCol := FPalette.Accent;
        TextCol := FPalette.TextPrimary;
      end
      else
      begin
        BgCol := FPalette.ButtonBg;
        BorderCol := FPalette.BorderSubtle;
        TextCol := FPalette.TextPrimary;
      end;
    end;
  end;

  if (FStyle = bsAccent) and Enabled then
  begin
    if FPressed then
      DrawGradientRoundedRectGP(Canvas, R, 6.0,
        BlendColor(FPalette.Accent, clBlack, 0.15),
        BlendColor(FPalette.AccentHover, clBlack, 0.12),
        clNone, FPalette.Accent, 40)
    else if FHover then
      DrawGradientRoundedRectGP(Canvas, R, 6.0,
        FPalette.AccentHover,
        FPalette.SecondaryAccent,
        clNone, FPalette.Accent, 105)
    else
      DrawGradientRoundedRectGP(Canvas, R, 6.0,
        FPalette.Accent,
        FPalette.AccentHover,
        clNone, FPalette.Accent, 72);
  end
  else if (BgCol <> clNone) or (BorderCol <> clNone) then
    DrawRoundedRectGP(Canvas, R, 6.0, BgCol, BorderCol, 1.0);

  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(Font);
  if (FStyle = bsAccent) or (FChecked and (FStyle = bsToggle)) then
    Canvas.Font.Style := [fsBold]
  else
    Canvas.Font.Style := [];
  Canvas.Font.Color := TextCol;

  // Slightly accent default icons on hover or when accent-styled
  if (FStyle = bsAccent) or FChecked then
    IconCol := TextCol
  else if FHover then
    IconCol := FPalette.Accent
  else
    IconCol := TextCol;

  // Icon-only mode (Caption = '')
  if (Caption = '') and (FIcon <> ziNone) then
  begin
    DrawVectorIcon(Canvas, FIcon, (Width - FIconSize) div 2, (Height - FIconSize) div 2, FIconSize, IconCol, 1.7);
    Exit;
  end;

  // Measure combined content width to center neatly
  TextW := Canvas.TextWidth(Caption);
  ContentW := TextW;
  if FShowBadge and (FBadgeColor <> clNone) then Inc(ContentW, 11);
  if FIcon <> ziNone then Inc(ContentW, FIconSize + 5);
  if FDropdownArrow then Inc(ContentW, 13);

  CurX := Max(7, (Width - ContentW) div 2);

  if FShowBadge and (FBadgeColor <> clNone) then
  begin
    DotX := CurX + 3;
    DotY := Height div 2;
    if FChecked then
      DrawGlowDotGP(Canvas, DotX, DotY, 3.2, FBadgeColor, 95)
    else
      DrawGlowDotGP(Canvas, DotX, DotY, 2.8, FBadgeColor, 28);
    Inc(CurX, 12);
    Canvas.Brush.Style := bsClear;
  end;

  if FIcon <> ziNone then
  begin
    IconY := (Height - FIconSize) div 2;
    DrawVectorIcon(Canvas, FIcon, CurX, IconY, FIconSize, IconCol, 1.6);
    Inc(CurX, FIconSize + 5);
  end;

  TextR := Rect(CurX, 0, Min(Width - 6, CurX + TextW + 2), Height);
  if FDropdownArrow then
    TextR.Right := Min(Width - 18, TextR.Right);

  DrawFlags := DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS;
  DrawText(Canvas.Handle, PChar(Caption), Length(Caption), TextR, DrawFlags);

  if FDropdownArrow then
  begin
    DrawVectorIcon(Canvas, ziChevronDown, TextR.Right + 2, (Height - 10) div 2, 10,
      IfThen(FStyle = bsAccent, TextCol, FPalette.TextMuted), 1.6);
  end;
end;

{ TZInputBox }

constructor TZInputBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  Width := 220;
  Height := 28;
  FLeadingIcon := ziNone;
  FPalette := GetDarkPalette;

  FEdit := TEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.BorderStyle := bsNone;
  FEdit.Font.Name := PickUIFontName;
  FEdit.Font.Size := 9;
  FEdit.OnChange := HandleEditChange;
  FEdit.OnEnter := HandleEditEnter;
  FEdit.OnExit := HandleEditExit;
  FEdit.OnKeyDown := HandleEditKeyDown;
  FEdit.OnKeyPress := HandleEditKeyPress;
end;

procedure TZInputBox.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  if FFocused then
    FEdit.Color := FPalette.InputFocusBg
  else
    FEdit.Color := FPalette.InputBg;
  FEdit.Font.Color := FPalette.TextPrimary;
  Invalidate;
end;

procedure TZInputBox.FocusInput(SelectAll: Boolean);
begin
  if FEdit.CanFocus then
  begin
    FEdit.SetFocus;
    if SelectAll then
      FEdit.SelectAll;
  end;
end;

function TZInputBox.GetText: string;
begin
  Result := FEdit.Text;
end;

procedure TZInputBox.SetText(const Value: string);
begin
  if FEdit.Text <> Value then
    FEdit.Text := Value;
end;

procedure TZInputBox.SetPlaceholder(const Value: string);
begin
  FPlaceholder := Value;
  if FEdit.HandleAllocated then
    SendMessage(FEdit.Handle, EM_SETCUEBANNER, WPARAM(1), LPARAM(PChar(FPlaceholder)));
end;

procedure TZInputBox.SetInvalidState(Value: Boolean);
begin
  if FInvalidState <> Value then
  begin
    FInvalidState := Value;
    Invalidate;
  end;
end;

procedure TZInputBox.SetLeadingIcon(Value: TZIconKind);
begin
  if FLeadingIcon <> Value then
  begin
    FLeadingIcon := Value;
    Resize;
    Invalidate;
  end;
end;

procedure TZInputBox.HandleEditChange(Sender: TObject);
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TZInputBox.HandleEditEnter(Sender: TObject);
begin
  FFocused := True;
  FEdit.Color := FPalette.InputFocusBg;
  Invalidate;
end;

procedure TZInputBox.HandleEditExit(Sender: TObject);
begin
  FFocused := False;
  FEdit.Color := FPalette.InputBg;
  Invalidate;
end;

procedure TZInputBox.HandleEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and Assigned(FOnEnterKey) then
  begin
    FOnEnterKey(Self);
    Key := 0;
  end
  else if (Key = VK_ESCAPE) and Assigned(FOnEscapeKey) then
  begin
    FOnEscapeKey(Self);
    Key := 0;
  end;
end;

procedure TZInputBox.HandleEditKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = #13) or (Key = #27) then
    Key := #0;
end;

procedure TZInputBox.Resize;
var
  PadLeft, EditH, TopY: Integer;
begin
  inherited;
  if FLeadingIcon <> ziNone then
    PadLeft := 28
  else
    PadLeft := 9;
  EditH := Abs(FEdit.Font.Height) + 4;
  if EditH < 16 then EditH := 16;
  TopY := Max(3, (Height - EditH) div 2);
  FEdit.SetBounds(PadLeft, TopY, Max(20, Width - PadLeft - 8), EditH);
  if (FPlaceholder <> '') and FEdit.HandleAllocated then
    SendMessage(FEdit.Handle, EM_SETCUEBANNER, WPARAM(1), LPARAM(PChar(FPlaceholder)));
end;

procedure TZInputBox.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TZInputBox.Paint;
var
  R: TRect;
  BgCol, BorderCol, IconCol: TColor;
begin
  R := ClientRect;
  if Parent is TPanel then
    Canvas.Brush.Color := TPanel(Parent).Color
  else
    Canvas.Brush.Color := FPalette.ToolbarBg;
  Canvas.FillRect(R);

  if FFocused then BgCol := FPalette.InputFocusBg else BgCol := FPalette.InputBg;
  if FInvalidState then BorderCol := FPalette.ErrorColor
  else if FFocused then BorderCol := FPalette.Accent
  else BorderCol := FPalette.Border;

  DrawRoundedRectGP(Canvas, R, 6.0, BgCol, BorderCol, IfThen(FFocused, 1.5, 1.0));

  if FLeadingIcon <> ziNone then
  begin
    if FFocused or (Text <> '') then
      IconCol := FPalette.Accent
    else
      IconCol := FPalette.TextMuted;
    DrawVectorIcon(Canvas, FLeadingIcon, 8, (Height - 14) div 2, 14, IconCol, 1.6);
  end;
end;

{ TZBrandBadge }

constructor TZBrandBadge.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  Width := 82;
  Height := 30;
  FPalette := GetDarkPalette;
end;

procedure TZBrandBadge.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Invalidate;
end;

procedure TZBrandBadge.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TZBrandBadge.Paint;
var
  ParentBg: TColor;
  R: TRect;
begin
  if Parent is TPanel then
    ParentBg := TPanel(Parent).Color
  else
    ParentBg := FPalette.ToolbarBg;

  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ParentBg;
  Canvas.FillRect(ClientRect);

  // Draw crisp mini orange gradient rounded square Z icon
  DrawBrandLogoGP(Canvas, 2, (Height - 24) div 2, 24, FPalette.Accent, FPalette.SecondaryAccent);

  // Draw "Tail" crisp bold text right beside it
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := PickUIFontName;
  Canvas.Font.Size := 13;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := FPalette.TextPrimary;
  R := Rect(31, 0, Width, Height);
  DrawText(Canvas.Handle, 'ZTail', 5, R, DT_LEFT or DT_VCENTER or DT_SINGLELINE);
end;

{ TZSegmentedControl }

constructor TZSegmentedControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  Width := 204;
  Height := 26;
  Cursor := crHandPoint;
  FSelectedIndex := 0;
  FHoverIndex := -1;
  FPalette := GetDarkPalette;
  Font.Name := PickUIFontName;
  Font.Size := 8;
end;

procedure TZSegmentedControl.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Invalidate;
end;

procedure TZSegmentedControl.SetSegments(const Labels: array of string; const Icons: array of TZIconKind);
var
  I: Integer;
begin
  SetLength(FItems, Length(Labels));
  SetLength(FIcons, Length(Labels));
  for I := 0 to High(Labels) do
  begin
    FItems[I] := Labels[I];
    if I <= High(Icons) then FIcons[I] := Icons[I] else FIcons[I] := ziNone;
  end;
  if FSelectedIndex >= Length(FItems) then FSelectedIndex := 0;
  Invalidate;
end;

procedure TZSegmentedControl.SetSelectedIndex(Value: Integer);
begin
  if (Length(FItems) = 0) then Exit;
  Value := EnsureRange(Value, 0, High(FItems));
  if FSelectedIndex <> Value then
  begin
    FSelectedIndex := Value;
    Invalidate;
  end;
end;

function TZSegmentedControl.HitTestSegment(X: Integer): Integer;
var
  SegW: Integer;
begin
  if Length(FItems) = 0 then Exit(-1);
  SegW := Max(1, (Width - 4) div Length(FItems));
  Result := EnsureRange((X - 2) div SegW, 0, High(FItems));
end;

procedure TZSegmentedControl.CMMouseLeave(var Msg: TMessage);
begin
  inherited;
  FHoverIndex := -1;
  Invalidate;
end;

procedure TZSegmentedControl.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TZSegmentedControl.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Idx: Integer;
begin
  inherited;
  Idx := HitTestSegment(X);
  if Idx <> FHoverIndex then
  begin
    FHoverIndex := Idx;
    Invalidate;
  end;
end;

procedure TZSegmentedControl.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Idx: Integer;
begin
  inherited;
  if Button = mbLeft then
  begin
    Idx := HitTestSegment(X);
    if (Idx >= 0) and (Idx <> FSelectedIndex) then
    begin
      FSelectedIndex := Idx;
      Invalidate;
      if Assigned(FOnChange) then
        FOnChange(Self);
    end;
  end;
end;

procedure TZSegmentedControl.Paint;
var
  ParentBg, TrackBg, PillBg, TextCol, IconCol: TColor;
  I, SegW, ContentW, TextW, CurX: Integer;
  SegR, TextR: TRect;
begin
  if Parent is TPanel then
    ParentBg := TPanel(Parent).Color
  else
    ParentBg := FPalette.PanelBg;

  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := ParentBg;
  Canvas.FillRect(ClientRect);

  if FPalette.Mode = tmDark then
    TrackBg := FPalette.InputBg
  else
    TrackBg := FPalette.ElevatedBg;

  // Outer pill track
  DrawRoundedRectGP(Canvas, ClientRect, 7.0, TrackBg, FPalette.BorderSubtle, 1.0);
  if Length(FItems) = 0 then Exit;

  SegW := (Width - 4) div Length(FItems);
  for I := 0 to High(FItems) do
  begin
    SegR := Rect(2 + I * SegW, 2, 2 + (I + 1) * SegW, Height - 2);
    if I = High(FItems) then SegR.Right := Width - 2;

    if I = FSelectedIndex then
    begin
      if FPalette.Mode = tmDark then
        PillBg := FPalette.ElevatedBg
      else
        PillBg := clWhite;
      DrawRoundedRectGP(Canvas, SegR, 5.5, PillBg, FPalette.Accent, 1.0);
      TextCol := FPalette.Accent;
      IconCol := FPalette.Accent;
      Canvas.Font.Style := [fsBold];
    end
    else
    begin
      if I = FHoverIndex then
        TextCol := FPalette.TextPrimary
      else
        TextCol := FPalette.TextSecondary;
      IconCol := TextCol;
      Canvas.Font.Style := [];
    end;

    Canvas.Brush.Style := bsClear;
    Canvas.Font.Name := Font.Name;
    Canvas.Font.Size := Font.Size;
    Canvas.Font.Color := TextCol;

    TextW := Canvas.TextWidth(FItems[I]);
    ContentW := TextW;
    if FIcons[I] <> ziNone then Inc(ContentW, 17);
    CurX := SegR.Left + Max(4, (SegR.Width - ContentW) div 2);

    if FIcons[I] <> ziNone then
    begin
      DrawVectorIcon(Canvas, FIcons[I], CurX, SegR.Top + (SegR.Height - 12) div 2, 12, IconCol, 1.6);
      Inc(CurX, 16);
    end;
    TextR := Rect(CurX, SegR.Top, SegR.Right - 3, SegR.Bottom);
    DrawText(Canvas.Handle, PChar(FItems[I]), Length(FItems[I]), TextR,
      DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  end;
end;

{ TZTelemetryDock }

constructor TZTelemetryDock.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  Height := 30;
  FPalette := GetDarkPalette;
  FBrandText := 'Desenvolvido por ZINTL';
  FFileText := 'Pronto - Arraste arquivos .log ou pressione Ctrl+E para Event Viewer';
  FStatusText := 'OCIOSO';
  FStatusColor := FPalette.TextMuted;
  FStatusGlow := False;
end;

procedure TZTelemetryDock.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Invalidate;
end;

procedure TZTelemetryDock.SetTelemetry(const AFile, ASize, ALines, ABookmarks, AEncoding, AStatus: string;
  AStatusColor: TColor; AGlow: Boolean);
begin
  FFileText := AFile;
  FSizeText := ASize;
  FLinesText := ALines;
  FBookmarksText := ABookmarks;
  FEncodingText := AEncoding;
  FStatusText := AStatus;
  FStatusColor := AStatusColor;
  FStatusGlow := AGlow;
  Invalidate;
end;

procedure TZTelemetryDock.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TZTelemetryDock.Paint;
var
  R, PillR, CellR: TRect;
  RX, BrandW, CellW: Integer;
  MonoFontName, UIFontName: string;

  procedure DrawDivider(XPos: Integer);
  begin
    Canvas.Pen.Color := FPalette.BorderSubtle;
    Canvas.MoveTo(XPos, 6);
    Canvas.LineTo(XPos, Height - 6);
  end;

  procedure DrawRightCell(const AText: string; AColor: TColor; UseMono, Bold: Boolean; Pad: Integer = 18);
  begin
    if AText = '' then Exit;
    Canvas.Brush.Style := bsClear;
    if UseMono then Canvas.Font.Name := MonoFontName else Canvas.Font.Name := UIFontName;
    Canvas.Font.Size := 8;
    if Bold then Canvas.Font.Style := [fsBold] else Canvas.Font.Style := [];
    Canvas.Font.Color := AColor;
    CellW := Canvas.TextWidth(AText) + Pad;
    Dec(RX, CellW);
    CellR := Rect(RX, 1, RX + CellW, Height);
    DrawText(Canvas.Handle, PChar(AText), Length(AText), CellR,
      DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
    DrawDivider(RX);
  end;
begin
  R := ClientRect;
  MonoFontName := PickMonoFontName;
  UIFontName := PickUIFontName;

  // Dock surface + crisp 1px top border
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := FPalette.StatusBarBg;
  Canvas.FillRect(R);
  Canvas.Pen.Color := FPalette.BorderSubtle;
  Canvas.MoveTo(0, 0);
  Canvas.LineTo(Width, 0);

  // Rightmost status pill with luminous glowing dot
  Canvas.Font.Name := MonoFontName;
  Canvas.Font.Size := 8;
  Canvas.Font.Style := [fsBold];
  CellW := Max(88, Canvas.TextWidth(FStatusText) + 30);
  RX := Width - 10 - CellW;
  PillR := Rect(RX, 4, Width - 10, Height - 4);

  if FStatusGlow then
    DrawRoundedRectGP(Canvas, PillR, 6.0,
      BlendColor(FPalette.StatusBarBg, FStatusColor, 0.16),
      BlendColor(FPalette.BorderSubtle, FStatusColor, 0.55), 1.0)
  else
    DrawRoundedRectGP(Canvas, PillR, 6.0, FPalette.ElevatedBg, FPalette.BorderSubtle, 1.0);

  if FStatusGlow then
    DrawGlowDotGP(Canvas, PillR.Left + 11, Height div 2, 3.0, FStatusColor, 105)
  else
    DrawGlowDotGP(Canvas, PillR.Left + 11, Height div 2, 2.6, FStatusColor, 30);

  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := FStatusColor;
  CellR := Rect(PillR.Left + 20, PillR.Top, PillR.Right - 6, PillR.Bottom);
  DrawText(Canvas.Handle, PChar(FStatusText), Length(FStatusText), CellR,
    DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);

  Dec(RX, 8);
  DrawDivider(RX);

  // Monospace tabular telemetry KPI cells right-to-left
  DrawRightCell(FEncodingText, FPalette.TextSecondary, False, False, 20);
  DrawRightCell(FBookmarksText, FPalette.BookmarkColor, True, True, 20);
  DrawRightCell(FLinesText, FPalette.TextPrimary, True, True, 22);
  DrawRightCell(FSizeText, FPalette.TextSecondary, True, False, 20);

  // Leftmost brand signature + divider + active file path
  DrawGlowDotGP(Canvas, 16, Height div 2, 3.0, FPalette.Accent, 75);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := UIFontName;
  Canvas.Font.Size := 8;
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := FPalette.Accent;
  BrandW := Canvas.TextWidth(FBrandText) + 8;
  CellR := Rect(26, 1, 26 + BrandW, Height);
  DrawText(Canvas.Handle, PChar(FBrandText), Length(FBrandText), CellR,
    DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);

  DrawDivider(26 + BrandW + 4);

  Canvas.Font.Name := UIFontName;
  Canvas.Font.Size := 8;
  Canvas.Font.Style := [];
  Canvas.Font.Color := FPalette.TextSecondary;
  CellR := Rect(26 + BrandW + 14, 1, Max(26 + BrandW + 24, RX - 10), Height);
  DrawText(Canvas.Handle, PChar(FFileText), Length(FFileText), CellR,
    DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_PATH_ELLIPSIS);
end;

end.
