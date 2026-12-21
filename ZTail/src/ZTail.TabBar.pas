unit ZTail.TabBar;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  System.Math,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Menus,
  ZTail.Theme,
  ZTail.Icons;

type
  TZTabActivity = (taNone, taNewLines, taErrorAlert);

  TZTabItem = class
  public
    Title: string;
    FilePath: string;
    Activity: TZTabActivity;
    FollowTail: Boolean;
    Data: TObject; // Owned externally (e.g. TZLogSession)
    Rect: TRect;
    CloseRect: TRect;
  end;

  TZTabIndexEvent = procedure(Sender: TObject; Index: Integer) of object;

  TZTabBar = class(TCustomControl)
  private
    FPalette: TZThemePalette;
    FTabs: TObjectList<TZTabItem>;
    FActiveIndex: Integer;
    FHoverIndex: Integer;
    FHoverCloseIndex: Integer;
    FHoverAdd: Boolean;
    FAddRect: TRect;
    FIsFocusedPane: Boolean;
    FOnTabSelect: TZTabIndexEvent;
    FOnTabClose: TZTabIndexEvent;
    FOnAddClick: TNotifyEvent;
    FOnTabSendToSplit: TZTabIndexEvent;
    FContextMenu: TPopupMenu;
    FContextTabIndex: Integer;

    procedure LayoutTabs;
    function HitTestTab(X, Y: Integer; out OnCloseBtn: Boolean): Integer;
    procedure SetActiveIndex(Value: Integer);
    procedure SetIsFocusedPane(Value: Boolean);
    procedure CMMouseLeave(var Msg: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure BuildContextMenu;
    procedure MenuCloseClick(Sender: TObject);
    procedure MenuCloseOthersClick(Sender: TObject);
    procedure MenuSendSplitClick(Sender: TObject);
    procedure MenuCopyPathClick(Sender: TObject);
    procedure MenuOpenFolderClick(Sender: TObject);
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyPalette(const APalette: TZThemePalette);
    function AddTab(const Title, FilePath: string; Data: TObject): Integer;
    procedure RemoveTab(Index: Integer);
    function TabCount: Integer;
    function GetTab(Index: Integer): TZTabItem;
    procedure MarkTabActivity(Index: Integer; Activity: TZTabActivity);

    property ActiveIndex: Integer read FActiveIndex write SetActiveIndex;
    property IsFocusedPane: Boolean read FIsFocusedPane write SetIsFocusedPane;
    property OnTabSelect: TZTabIndexEvent read FOnTabSelect write FOnTabSelect;
    property OnTabClose: TZTabIndexEvent read FOnTabClose write FOnTabClose;
    property OnAddClick: TNotifyEvent read FOnAddClick write FOnAddClick;
    property OnTabSendToSplit: TZTabIndexEvent read FOnTabSendToSplit write FOnTabSendToSplit;
  end;

implementation

uses
  Winapi.ShellAPI,
  Vcl.Clipbrd;

constructor TZTabBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  Height := 34;
  FTabs := TObjectList<TZTabItem>.Create(True);
  FActiveIndex := -1;
  FHoverIndex := -1;
  FHoverCloseIndex := -1;
  FIsFocusedPane := True;
  FPalette := GetDarkPalette;
  Font.Name := PickUIFontName;
  Font.Size := 9;
  ShowHint := True;
  BuildContextMenu;
end;

destructor TZTabBar.Destroy;
begin
  FContextMenu.Free;
  FTabs.Free;
  inherited;
end;

procedure TZTabBar.BuildContextMenu;
  procedure AddItem(const ACaption: string; AOnClick: TNotifyEvent);
  var M: TMenuItem;
  begin
    M := TMenuItem.Create(FContextMenu);
    M.Caption := ACaption;
    M.OnClick := AOnClick;
    FContextMenu.Items.Add(M);
  end;
begin
  FContextMenu := TPopupMenu.Create(Self);
  AddItem('Fechar aba', MenuCloseClick);
  AddItem('Fechar outras abas', MenuCloseOthersClick);
  AddItem('-', nil);
  AddItem('Abrir tambem no painel dividido (Split)', MenuSendSplitClick);
  AddItem('-', nil);
  AddItem('Copiar caminho completo', MenuCopyPathClick);
  AddItem('Abrir pasta no Explorer', MenuOpenFolderClick);
end;

procedure TZTabBar.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Invalidate;
end;

function TZTabBar.AddTab(const Title, FilePath: string; Data: TObject): Integer;
var
  Item: TZTabItem;
begin
  Item := TZTabItem.Create;
  Item.Title := Title;
  Item.FilePath := FilePath;
  Item.Data := Data;
  Item.Activity := taNone;
  Item.FollowTail := True;
  Result := FTabs.Add(Item);
  LayoutTabs;
  Invalidate;
end;

procedure TZTabBar.RemoveTab(Index: Integer);
begin
  if (Index < 0) or (Index >= FTabs.Count) then
    Exit;
  FTabs.Delete(Index);
  if FActiveIndex >= FTabs.Count then
    FActiveIndex := FTabs.Count - 1;
  LayoutTabs;
  Invalidate;
end;

function TZTabBar.TabCount: Integer;
begin
  Result := FTabs.Count;
end;

function TZTabBar.GetTab(Index: Integer): TZTabItem;
begin
  if (Index >= 0) and (Index < FTabs.Count) then
    Result := FTabs[Index]
  else
    Result := nil;
end;

procedure TZTabBar.MarkTabActivity(Index: Integer; Activity: TZTabActivity);
begin
  if (Index < 0) or (Index >= FTabs.Count) then
    Exit;
  if (Index = FActiveIndex) and (Activity <> taNone) then
    Exit;
  // Error alert takes priority over normal new-lines dot
  if (FTabs[Index].Activity = taErrorAlert) and (Activity = taNewLines) then
    Exit;
  if FTabs[Index].Activity <> Activity then
  begin
    FTabs[Index].Activity := Activity;
    Invalidate;
  end;
end;

procedure TZTabBar.SetActiveIndex(Value: Integer);
begin
  if Value >= FTabs.Count then
    Value := FTabs.Count - 1;
  if FActiveIndex <> Value then
  begin
    FActiveIndex := Value;
    if (FActiveIndex >= 0) and (FActiveIndex < FTabs.Count) then
      FTabs[FActiveIndex].Activity := taNone;
    Invalidate;
  end;
end;

procedure TZTabBar.SetIsFocusedPane(Value: Boolean);
begin
  if FIsFocusedPane <> Value then
  begin
    FIsFocusedPane := Value;
    Invalidate;
  end;
end;

procedure TZTabBar.LayoutTabs;
var
  I, X, MaxTabW, TabW, AvailW: Integer;
  Item: TZTabItem;
  Bmp: TBitmap;
begin
  X := 6;
  AvailW := Max(60, Width - 42);
  if FTabs.Count > 0 then
    MaxTabW := Min(220, Max(105, AvailW div FTabs.Count))
  else
    MaxTabW := 180;

  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(Font);
    for I := 0 to FTabs.Count - 1 do
    begin
      Item := FTabs[I];
      TabW := Bmp.Canvas.TextWidth(Item.Title) + 46;
      TabW := EnsureRange(TabW, 100, MaxTabW);
      Item.Rect := Rect(X, 4, X + TabW, Height);
      Item.CloseRect := Rect(Item.Rect.Right - 22, Item.Rect.Top + 7,
                             Item.Rect.Right - 6, Item.Rect.Top + 23);
      X := Item.Rect.Right + 3;
    end;
  finally
    Bmp.Free;
  end;

  FAddRect := Rect(Min(X + 2, Width - 30), 6, Min(X + 28, Width - 4), Height - 6);
end;

procedure TZTabBar.Resize;
begin
  inherited;
  LayoutTabs;
  Invalidate;
end;

function TZTabBar.HitTestTab(X, Y: Integer; out OnCloseBtn: Boolean): Integer;
var
  I: Integer;
  Pt: TPoint;
begin
  OnCloseBtn := False;
  Pt := Point(X, Y);
  for I := 0 to FTabs.Count - 1 do
  begin
    if PtInRect(FTabs[I].Rect, Pt) then
    begin
      OnCloseBtn := PtInRect(FTabs[I].CloseRect, Pt);
      Exit(I);
    end;
  end;
  Result := -1;
end;

procedure TZTabBar.CMMouseLeave(var Msg: TMessage);
begin
  inherited;
  FHoverIndex := -1;
  FHoverCloseIndex := -1;
  FHoverAdd := False;
  Invalidate;
end;

procedure TZTabBar.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TZTabBar.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Idx, NewClose: Integer;
  OnClose, NewAdd: Boolean;
begin
  inherited;
  Idx := HitTestTab(X, Y, OnClose);
  if OnClose then NewClose := Idx else NewClose := -1;
  NewAdd := PtInRect(FAddRect, Point(X, Y));

  if (Idx <> FHoverIndex) or (NewClose <> FHoverCloseIndex) or (NewAdd <> FHoverAdd) then
  begin
    FHoverIndex := Idx;
    FHoverCloseIndex := NewClose;
    FHoverAdd := NewAdd;
    if (Idx >= 0) or NewAdd then
      Cursor := crHandPoint
    else
      Cursor := crDefault;

    if Idx >= 0 then
      Hint := FTabs[Idx].FilePath
    else if NewAdd then
      Hint := 'Abrir arquivo de log (Ctrl+O)'
    else
      Hint := '';

    Invalidate;
  end;
end;

procedure TZTabBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Idx: Integer;
  OnClose: Boolean;
  Pt: TPoint;
begin
  inherited;
  if (Button = mbLeft) and PtInRect(FAddRect, Point(X, Y)) then
  begin
    if Assigned(FOnAddClick) then
      FOnAddClick(Self);
    Exit;
  end;

  Idx := HitTestTab(X, Y, OnClose);
  if Idx < 0 then
    Exit;

  if (Button = mbMiddle) or ((Button = mbLeft) and OnClose) then
  begin
    if Assigned(FOnTabClose) then
      FOnTabClose(Self, Idx);
    Exit;
  end;

  if Button = mbLeft then
  begin
    ActiveIndex := Idx;
    if Assigned(FOnTabSelect) then
      FOnTabSelect(Self, Idx);
  end
  else if Button = mbRight then
  begin
    FContextTabIndex := Idx;
    Pt := ClientToScreen(Point(X, Y));
    FContextMenu.Popup(Pt.X, Pt.Y);
  end;
end;

procedure TZTabBar.MenuCloseClick(Sender: TObject);
begin
  if (FContextTabIndex >= 0) and (FContextTabIndex < FTabs.Count) and Assigned(FOnTabClose) then
    FOnTabClose(Self, FContextTabIndex);
end;

procedure TZTabBar.MenuCloseOthersClick(Sender: TObject);
var
  I: Integer;
begin
  if (FContextTabIndex < 0) or (FContextTabIndex >= FTabs.Count) then
    Exit;
  for I := FTabs.Count - 1 downto 0 do
    if (I <> FContextTabIndex) and Assigned(FOnTabClose) then
      FOnTabClose(Self, I);
end;

procedure TZTabBar.MenuSendSplitClick(Sender: TObject);
begin
  if (FContextTabIndex >= 0) and (FContextTabIndex < FTabs.Count) and Assigned(FOnTabSendToSplit) then
    FOnTabSendToSplit(Self, FContextTabIndex);
end;

procedure TZTabBar.MenuCopyPathClick(Sender: TObject);
begin
  if (FContextTabIndex >= 0) and (FContextTabIndex < FTabs.Count) then
    Clipboard.AsText := FTabs[FContextTabIndex].FilePath;
end;

procedure TZTabBar.MenuOpenFolderClick(Sender: TObject);
var
  FP: string;
begin
  if (FContextTabIndex >= 0) and (FContextTabIndex < FTabs.Count) then
  begin
    FP := FTabs[FContextTabIndex].FilePath;
    if FileExists(FP) then
      ShellExecute(0, 'open', 'explorer.exe', PChar('/select,"' + FP + '"'), nil, SW_SHOWNORMAL);
  end;
end;

procedure TZTabBar.Paint;
var
  I: Integer;
  Item: TZTabItem;
  R, TextR, CloseR: TRect;
  IsActive, IsHover: Boolean;
  BgCol, TextCol, DotCol: TColor;
begin
  LayoutTabs;

  // Strip background
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := FPalette.TabBg;
  Canvas.FillRect(ClientRect);

  // Bottom border line
  Canvas.Pen.Color := FPalette.BorderSubtle;
  Canvas.MoveTo(0, Height - 1);
  Canvas.LineTo(Width, Height - 1);

  for I := 0 to FTabs.Count - 1 do
  begin
    Item := FTabs[I];
    R := Item.Rect;
    if R.Left >= Width then
      Break;

    IsActive := (I = FActiveIndex);
    IsHover := (I = FHoverIndex);

    if IsActive then
      BgCol := FPalette.TabActiveBg
    else if IsHover then
      BgCol := FPalette.TabHoverBg
    else
      BgCol := FPalette.TabBg;

    // Tab body
    Canvas.Brush.Style := bsSolid;
    Canvas.Brush.Color := BgCol;
    Canvas.Pen.Color := IfThen(IsActive, FPalette.Border, FPalette.BorderSubtle);
    Canvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom + 4, 6, 6);

    // Clear bottom seam for active tab
    if IsActive then
    begin
      Canvas.FillRect(Rect(R.Left + 1, Height - 2, R.Right - 1, Height));
      // ZINTL v2 2px gradient micro-bar (#FF730F -> #FFBA2E)
      if FIsFocusedPane then
        DrawGradientBarGP(Canvas, Rect(R.Left + 4, R.Top, R.Right - 4, R.Top + 2),
          FPalette.Accent, FPalette.SecondaryAccent)
      else
      begin
        Canvas.Brush.Color := FPalette.TextMuted;
        Canvas.FillRect(Rect(R.Left + 4, R.Top, R.Right - 4, R.Top + 2));
      end;
    end;

    // Activity or Follow luminous glow dot on left side of tab
    DotCol := clNone;
    if Item.Activity = taErrorAlert then
      DotCol := FPalette.ErrorColor
    else if Item.Activity = taNewLines then
      DotCol := FPalette.Accent
    else if IsActive and Item.FollowTail then
      DotCol := FPalette.SuccessColor;

    TextR := Rect(R.Left + 10, R.Top + 2, Item.CloseRect.Left - 2, R.Bottom);
    if DotCol <> clNone then
    begin
      DrawGlowDotGP(Canvas, R.Left + 13, R.Top + 15, 3.0, DotCol, 95);
      Inc(TextR.Left, 12);
    end;

    // Tab title
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Assign(Font);
    if IsActive then
    begin
      Canvas.Font.Style := [fsBold];
      TextCol := FPalette.TextPrimary;
    end
    else
    begin
      Canvas.Font.Style := [];
      TextCol := FPalette.TextSecondary;
    end;
    Canvas.Font.Color := TextCol;
    DrawText(Canvas.Handle, PChar(Item.Title), Length(Item.Title), TextR,
      DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);

    // Close 'x' button (visible on active or hover)
    if IsActive or IsHover then
    begin
      CloseR := Item.CloseRect;
      if I = FHoverCloseIndex then
      begin
        DrawRoundedRectGP(Canvas, CloseR, 4.0, FPalette.ButtonHoverBg, clNone, 0);
        DrawVectorIcon(Canvas, ziClose, CloseR.Left + 3, CloseR.Top + 3, 10, FPalette.Accent, 1.7);
      end
      else
        DrawVectorIcon(Canvas, ziClose, CloseR.Left + 3, CloseR.Top + 3, 10, FPalette.TextMuted, 1.5);
    end;
  end;

  // '+' Open file button
  if FHoverAdd then
    DrawRoundedRectGP(Canvas, FAddRect, 6.0, FPalette.ButtonHoverBg, FPalette.Accent, 1.0);
  DrawVectorIcon(Canvas, ziPlus,
    FAddRect.Left + (FAddRect.Width - 12) div 2,
    FAddRect.Top + (FAddRect.Height - 12) div 2,
    12, IfThen(FHoverAdd, FPalette.Accent, FPalette.TextSecondary), 1.8);
end;

end.
