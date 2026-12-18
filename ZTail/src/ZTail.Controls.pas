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
        BorderCol := FPalette.Border;
        TextCol := FPalette.TextPrimary;
      end;
    end;
  end;

  if (BgCol <> clNone) or (BorderCol <> clNone) then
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
    DotX := CurX;
    DotY := (Height - 7) div 2;
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := FBadgeColor;
    Canvas.Pen.Color := FBadgeColor;
    Canvas.Ellipse(DotX, DotY, DotX + 7, DotY + 7);
    Inc(CurX, 11);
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

end.
