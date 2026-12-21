unit ZTail.LogView;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  System.UITypes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.Menus,
  Vcl.Clipbrd,
  ZTail.Theme,
  ZTail.Icons,
  ZTail.Settings,
  ZTail.LogEngine,
  ZTail.Formatters;

type
  TZLineSelectedEvent = procedure(Sender: TObject; VisibleRow, RealLineIdx: Integer) of object;
  TZFilterByTextEvent = procedure(Sender: TObject; const Text: string) of object;
  TZFontSizeChangedEvent = procedure(Sender: TObject; NewSize: Integer) of object;

  TZLogView = class(TCustomControl)
  private
    FPalette: TZThemePalette;
    FEngine: TLogEngine;
    FProfile: THighlightProfile;
    FShowLineNumbers: Boolean;
    FFollowTail: Boolean;
    FTopRow: Integer;
    FLeftCol: Integer;
    FMaxCharsSeen: Integer;
    FCursorRow: Integer;
    FSelAnchorRow: Integer;
    FDraggingSel: Boolean;
    FLineHeight: Integer;
    FCharWidth: Integer;
    FGutterWidth: Integer;
    FBackBuffer: TBitmap;
    FContextMenu: TPopupMenu;
    FIsFocusedPane: Boolean;

    FOnLineSelected: TZLineSelectedEvent;
    FOnFollowChanged: TNotifyEvent;
    FOnOpenRequested: TNotifyEvent;
    FOnFilterByWord: TZFilterByTextEvent;
    FOnBookmarksChanged: TNotifyEvent;
    FOnClearViewRequested: TNotifyEvent;
    FOnResetClearRequested: TNotifyEvent;
    FOnFontSizeChanged: TZFontSizeChangedEvent;
    FOnPaneActivated: TNotifyEvent;

    procedure RecalcMetrics;
    procedure UpdateScrollBars;
    function VisiblePageRows: Integer;
    function VisiblePageCols: Integer;
    procedure SetTopRow(Value: Integer; FromUser: Boolean = False);
    procedure SetLeftCol(Value: Integer);
    procedure SetFollowTail(Value: Boolean);
    procedure SetShowLineNumbers(Value: Boolean);
    procedure SetEngine(Value: TLogEngine);
    procedure SetProfile(Value: THighlightProfile);
    procedure SetIsFocusedPane(Value: Boolean);
    function RowFromY(Y: Integer): Integer;
    procedure NotifyLineSelected;
    procedure BuildContextMenu;

    procedure MenuCopySelected(Sender: TObject);
    procedure MenuCopyFormatted(Sender: TObject);
    procedure MenuToggleBookmark(Sender: TObject);
    procedure MenuCopyAllVisible(Sender: TObject);
    procedure MenuClearView(Sender: TObject);
    procedure MenuResetView(Sender: TObject);
    procedure MenuOpenFolder(Sender: TObject);

    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMVScroll(var Msg: TWMVScroll); message WM_VSCROLL;
    procedure WMHScroll(var Msg: TWMHScroll); message WM_HSCROLL;
    procedure WMGetDlgCode(var Msg: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure WMSetFocus(var Msg: TWMSetFocus); message WM_SETFOCUS;

    procedure PaintEmptyState(C: TCanvas);
    procedure PaintLogRows(C: TCanvas);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    procedure ApplyPalette(const APalette: TZThemePalette);
    procedure ApplyFont(const AFontName: string; AFontSize: Integer);
    procedure SyncAfterDataChange(JumpIfFollowing: Boolean = True);
    procedure ScrollToBottom;
    procedure ScrollToTop;
    procedure JumpToVisibleRow(Row: Integer; SelectRow: Boolean = True);
    procedure SelectAllLines;
    procedure CopySelectionToClipboard;
    procedure CopySelectedFormattedToClipboard;
    procedure ToggleBookmarkAtCursor;
    procedure JumpNextBookmark(ForwardDir: Boolean);
    procedure GetSelectionRange(out StartRow, EndRow: Integer);

    property Engine: TLogEngine read FEngine write SetEngine;
    property Profile: THighlightProfile read FProfile write SetProfile;
    property FollowTail: Boolean read FFollowTail write SetFollowTail;
    property ShowLineNumbers: Boolean read FShowLineNumbers write SetShowLineNumbers;
    property CursorRow: Integer read FCursorRow;
    property TopRow: Integer read FTopRow;
    property IsFocusedPane: Boolean read FIsFocusedPane write SetIsFocusedPane;

    property OnLineSelected: TZLineSelectedEvent read FOnLineSelected write FOnLineSelected;
    property OnFollowChanged: TNotifyEvent read FOnFollowChanged write FOnFollowChanged;
    property OnOpenRequested: TNotifyEvent read FOnOpenRequested write FOnOpenRequested;
    property OnFilterByWord: TZFilterByTextEvent read FOnFilterByWord write FOnFilterByWord;
    property OnBookmarksChanged: TNotifyEvent read FOnBookmarksChanged write FOnBookmarksChanged;
    property OnClearViewRequested: TNotifyEvent read FOnClearViewRequested write FOnClearViewRequested;
    property OnResetClearRequested: TNotifyEvent read FOnResetClearRequested write FOnResetClearRequested;
    property OnFontSizeChanged: TZFontSizeChangedEvent read FOnFontSizeChanged write FOnFontSizeChanged;
    property OnPaneActivated: TNotifyEvent read FOnPaneActivated write FOnPaneActivated;
  end;

implementation

uses
  Winapi.ShellAPI;

constructor TZLogView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque, csClickEvents, csDoubleClicks];
  TabStop := True;
  FPalette := GetDarkPalette;
  FShowLineNumbers := True;
  FFollowTail := True;
  FTopRow := 0;
  FLeftCol := 0;
  FMaxCharsSeen := 140;
  FCursorRow := -1;
  FSelAnchorRow := -1;
  FIsFocusedPane := True;
  FBackBuffer := TBitmap.Create;
  FBackBuffer.PixelFormat := pf32bit;
  Font.Name := PickMonoFontName;
  Font.Size := 10;
  RecalcMetrics;
  BuildContextMenu;
end;

destructor TZLogView.Destroy;
begin
  FContextMenu.Free;
  FBackBuffer.Free;
  inherited;
end;

procedure TZLogView.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.Style := Params.Style or WS_VSCROLL or WS_HSCROLL;
end;

procedure TZLogView.BuildContextMenu;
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
  AddItem('Copiar linha(s) selecionada(s)  (Ctrl+C)', MenuCopySelected);
  AddItem('Copiar JSON/XML formatado  (Ctrl+Shift+C)', MenuCopyFormatted);
  AddItem('Copiar todas as linhas filtradas/visiveis', MenuCopyAllVisible);
  AddItem('-', nil);
  AddItem('Marcar / Desmarcar Bookmark  (Ctrl+F2)', MenuToggleBookmark);
  AddItem('-', nil);
  AddItem('Limpar visualizacao a partir daqui  (Ctrl+L)', MenuClearView);
  AddItem('Mostrar todas as linhas novamente', MenuResetView);
  AddItem('-', nil);
  AddItem('Abrir pasta do arquivo no Explorer', MenuOpenFolder);
end;

procedure TZLogView.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Invalidate;
end;

procedure TZLogView.ApplyFont(const AFontName: string; AFontSize: Integer);
begin
  Font.Name := AFontName;
  Font.Size := EnsureRange(AFontSize, 7, 28);
  RecalcMetrics;
  UpdateScrollBars;
  Invalidate;
end;

procedure TZLogView.RecalcMetrics;
var
  TM: TTextMetric;
  Digits: Integer;
begin
  FBackBuffer.Canvas.Font.Assign(Font);
  GetTextMetrics(FBackBuffer.Canvas.Handle, TM);
  FLineHeight := Max(16, TM.tmHeight + 5);
  FCharWidth := Max(6, TM.tmAveCharWidth);

  if FShowLineNumbers then
  begin
    if (FEngine <> nil) and (FEngine.TotalLineCount > 0) then
      Digits := Max(5, Length(IntToStr(FEngine.TotalLineCount)))
    else
      Digits := 5;
    FGutterWidth := 20 + Digits * FCharWidth + 12;
  end
  else
    FGutterWidth := 16; // Space for bookmark stripe
end;

function TZLogView.VisiblePageRows: Integer;
begin
  if FLineHeight <= 0 then RecalcMetrics;
  Result := Max(1, ClientHeight div FLineHeight);
end;

function TZLogView.VisiblePageCols: Integer;
begin
  if FCharWidth <= 0 then RecalcMetrics;
  Result := Max(10, (ClientWidth - FGutterWidth - 12) div FCharWidth);
end;

procedure TZLogView.UpdateScrollBars;
var
  SI: TScrollInfo;
  TotalRows, PageRows, PageCols: Integer;
begin
  if not HandleAllocated then
    Exit;

  if FEngine <> nil then
    TotalRows := FEngine.VisibleLineCount
  else
    TotalRows := 0;

  PageRows := VisiblePageRows;
  if FTopRow > Max(0, TotalRows - PageRows) then
    FTopRow := Max(0, TotalRows - PageRows);

  FillChar(SI, SizeOf(SI), 0);
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
  SI.nMin := 0;
  SI.nMax := Max(0, TotalRows - 1);
  SI.nPage := PageRows;
  SI.nPos := FTopRow;
  SetScrollInfo(Handle, SB_VERT, SI, True);

  PageCols := VisiblePageCols;
  FillChar(SI, SizeOf(SI), 0);
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
  SI.nMin := 0;
  SI.nMax := Max(PageCols, FMaxCharsSeen + 10);
  SI.nPage := PageCols;
  SI.nPos := FLeftCol;
  SetScrollInfo(Handle, SB_HORZ, SI, True);
end;

procedure TZLogView.SetTopRow(Value: Integer; FromUser: Boolean);
var
  TotalRows, MaxTop: Integer;
begin
  if FEngine <> nil then
    TotalRows := FEngine.VisibleLineCount
  else
    TotalRows := 0;

  MaxTop := Max(0, TotalRows - VisiblePageRows);
  Value := EnsureRange(Value, 0, MaxTop);

  if FromUser then
  begin
    if (Value < MaxTop) and FFollowTail then
    begin
      FFollowTail := False;
      if Assigned(FOnFollowChanged) then
        FOnFollowChanged(Self);
    end
    else if (Value = MaxTop) and (MaxTop > 0) and (not FFollowTail) then
    begin
      FFollowTail := True;
      if Assigned(FOnFollowChanged) then
        FOnFollowChanged(Self);
    end;
  end;

  if FTopRow <> Value then
  begin
    FTopRow := Value;
    UpdateScrollBars;
    Invalidate;
  end;
end;

procedure TZLogView.SetLeftCol(Value: Integer);
var
  MaxLeft: Integer;
begin
  MaxLeft := Max(0, FMaxCharsSeen + 10 - VisiblePageCols);
  Value := EnsureRange(Value, 0, MaxLeft);
  if FLeftCol <> Value then
  begin
    FLeftCol := Value;
    UpdateScrollBars;
    Invalidate;
  end;
end;

procedure TZLogView.SetFollowTail(Value: Boolean);
begin
  if FFollowTail <> Value then
  begin
    FFollowTail := Value;
    if FFollowTail then
      ScrollToBottom;
    if Assigned(FOnFollowChanged) then
      FOnFollowChanged(Self);
  end;
end;

procedure TZLogView.SetShowLineNumbers(Value: Boolean);
begin
  if FShowLineNumbers <> Value then
  begin
    FShowLineNumbers := Value;
    RecalcMetrics;
    UpdateScrollBars;
    Invalidate;
  end;
end;

procedure TZLogView.SetEngine(Value: TLogEngine);
begin
  FEngine := Value;
  FTopRow := 0;
  FLeftCol := 0;
  FMaxCharsSeen := 140;
  FCursorRow := -1;
  FSelAnchorRow := -1;
  RecalcMetrics;
  SyncAfterDataChange(True);
end;

procedure TZLogView.SetProfile(Value: THighlightProfile);
begin
  FProfile := Value;
  Invalidate;
end;

procedure TZLogView.SetIsFocusedPane(Value: Boolean);
begin
  if FIsFocusedPane <> Value then
  begin
    FIsFocusedPane := Value;
    Invalidate;
  end;
end;

procedure TZLogView.SyncAfterDataChange(JumpIfFollowing: Boolean);
var
  TotalRows: Integer;
begin
  RecalcMetrics;
  if FEngine <> nil then
    TotalRows := FEngine.VisibleLineCount
  else
    TotalRows := 0;

  if TotalRows = 0 then
  begin
    FCursorRow := -1;
    FSelAnchorRow := -1;
    FTopRow := 0;
  end
  else
  begin
    if FCursorRow >= TotalRows then
      FCursorRow := TotalRows - 1;
    if FSelAnchorRow >= TotalRows then
      FSelAnchorRow := TotalRows - 1;
    if JumpIfFollowing and FFollowTail then
      FTopRow := Max(0, TotalRows - VisiblePageRows);
  end;

  UpdateScrollBars;
  Invalidate;
end;

procedure TZLogView.ScrollToBottom;
var
  TotalRows: Integer;
begin
  if FEngine = nil then Exit;
  TotalRows := FEngine.VisibleLineCount;
  SetTopRow(Max(0, TotalRows - VisiblePageRows), False);
end;

procedure TZLogView.ScrollToTop;
begin
  SetTopRow(0, True);
end;

procedure TZLogView.JumpToVisibleRow(Row: Integer; SelectRow: Boolean);
var
  TotalRows, TargetTop: Integer;
begin
  if FEngine = nil then Exit;
  TotalRows := FEngine.VisibleLineCount;
  if (Row < 0) or (Row >= TotalRows) then Exit;

  if SelectRow then
  begin
    FCursorRow := Row;
    FSelAnchorRow := Row;
    NotifyLineSelected;
  end;

  // Center the row vertically in the viewport
  TargetTop := Row - (VisiblePageRows div 3);
  SetTopRow(TargetTop, True);
  Invalidate;
end;

procedure TZLogView.GetSelectionRange(out StartRow, EndRow: Integer);
begin
  if FCursorRow < 0 then
  begin
    StartRow := -1;
    EndRow := -1;
    Exit;
  end;
  if FSelAnchorRow < 0 then
    FSelAnchorRow := FCursorRow;
  StartRow := Min(FCursorRow, FSelAnchorRow);
  EndRow := Max(FCursorRow, FSelAnchorRow);
end;

procedure TZLogView.SelectAllLines;
var
  TotalRows: Integer;
begin
  if FEngine = nil then Exit;
  TotalRows := FEngine.VisibleLineCount;
  if TotalRows <= 0 then Exit;
  FSelAnchorRow := 0;
  FCursorRow := TotalRows - 1;
  Invalidate;
end;

procedure TZLogView.CopySelectionToClipboard;
var
  SRow, ERow, I, Count: Integer;
  SB: TStringBuilder;
begin
  if FEngine = nil then Exit;
  GetSelectionRange(SRow, ERow);
  if SRow < 0 then Exit;
  Count := Min(ERow - SRow + 1, 50000);
  SB := TStringBuilder.Create(Count * 100);
  try
    for I := SRow to SRow + Count - 1 do
    begin
      if I > SRow then SB.Append(sLineBreak);
      SB.Append(FEngine.GetVisibleLine(I));
    end;
    Clipboard.AsText := SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure TZLogView.CopySelectedFormattedToClipboard;
var
  LineText: string;
  RealIdx: Integer;
  Fmt: TFormattedPayload;
begin
  if (FEngine = nil) or (FCursorRow < 0) then Exit;
  RealIdx := FEngine.VisibleRowToRealLine(FCursorRow);
  LineText := FEngine.GetRealLineInspectText(RealIdx);
  Fmt := DetectAndFormatLine(LineText);
  Clipboard.AsText := Fmt.FormattedBody;
end;

procedure TZLogView.ToggleBookmarkAtCursor;
var
  RealIdx: Integer;
begin
  if (FEngine = nil) or (FCursorRow < 0) then Exit;
  RealIdx := FEngine.VisibleRowToRealLine(FCursorRow);
  if RealIdx >= 0 then
  begin
    FEngine.ToggleBookmark(RealIdx);
    SyncAfterDataChange(False);
    if Assigned(FOnBookmarksChanged) then
      FOnBookmarksChanged(Self);
  end;
end;

procedure TZLogView.JumpNextBookmark(ForwardDir: Boolean);
var
  NextRow: Integer;
begin
  if FEngine = nil then Exit;
  NextRow := FEngine.FindNextBookmarkVisibleRow(FCursorRow, ForwardDir);
  if NextRow >= 0 then
    JumpToVisibleRow(NextRow, True);
end;

function TZLogView.RowFromY(Y: Integer): Integer;
begin
  if FLineHeight <= 0 then RecalcMetrics;
  Result := FTopRow + (Y div FLineHeight);
end;

procedure TZLogView.NotifyLineSelected;
var
  RealIdx: Integer;
begin
  if Assigned(FOnLineSelected) then
  begin
    if (FEngine <> nil) and (FCursorRow >= 0) then
      RealIdx := FEngine.VisibleRowToRealLine(FCursorRow)
    else
      RealIdx := -1;
    FOnLineSelected(Self, FCursorRow, RealIdx);
  end;
end;

procedure TZLogView.Resize;
begin
  inherited;
  if FFollowTail and (FEngine <> nil) then
    FTopRow := Max(0, FEngine.VisibleLineCount - VisiblePageRows);
  UpdateScrollBars;
  Invalidate;
end;

procedure TZLogView.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TZLogView.WMGetDlgCode(var Msg: TWMGetDlgCode);
begin
  Msg.Result := DLGC_WANTARROWS;
end;

procedure TZLogView.WMSetFocus(var Msg: TWMSetFocus);
begin
  inherited;
  if Assigned(FOnPaneActivated) then
    FOnPaneActivated(Self);
end;

procedure TZLogView.WMVScroll(var Msg: TWMVScroll);
var
  SI: TScrollInfo;
  NewTop, TotalRows: Integer;
begin
  if FEngine = nil then Exit;
  TotalRows := FEngine.VisibleLineCount;
  NewTop := FTopRow;

  case Msg.ScrollCode of
    SB_LINEUP: Dec(NewTop, 1);
    SB_LINEDOWN: Inc(NewTop, 1);
    SB_PAGEUP: Dec(NewTop, VisiblePageRows);
    SB_PAGEDOWN: Inc(NewTop, VisiblePageRows);
    SB_TOP: NewTop := 0;
    SB_BOTTOM: NewTop := Max(0, TotalRows - VisiblePageRows);
    SB_THUMBTRACK, SB_THUMBPOSITION:
      begin
        FillChar(SI, SizeOf(SI), 0);
        SI.cbSize := SizeOf(SI);
        SI.fMask := SIF_TRACKPOS;
        if GetScrollInfo(Handle, SB_VERT, SI) then
          NewTop := SI.nTrackPos;
      end;
  end;

  SetTopRow(NewTop, True);
end;

procedure TZLogView.WMHScroll(var Msg: TWMHScroll);
var
  SI: TScrollInfo;
  NewLeft: Integer;
begin
  NewLeft := FLeftCol;
  case Msg.ScrollCode of
    SB_LINELEFT: Dec(NewLeft, 4);
    SB_LINERIGHT: Inc(NewLeft, 4);
    SB_PAGELEFT: Dec(NewLeft, VisiblePageCols div 2);
    SB_PAGERIGHT: Inc(NewLeft, VisiblePageCols div 2);
    SB_THUMBTRACK, SB_THUMBPOSITION:
      begin
        FillChar(SI, SizeOf(SI), 0);
        SI.cbSize := SizeOf(SI);
        SI.fMask := SIF_TRACKPOS;
        if GetScrollInfo(Handle, SB_HORZ, SI) then
          NewLeft := SI.nTrackPos;
      end;
  end;
  SetLeftCol(NewLeft);
end;

function TZLogView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  LinesDelta: Integer;
begin
  Result := True;
  if ssCtrl in Shift then
  begin
    if WheelDelta > 0 then
      ApplyFont(Font.Name, Font.Size + 1)
    else
      ApplyFont(Font.Name, Font.Size - 1);
    if Assigned(FOnFontSizeChanged) then
      FOnFontSizeChanged(Self, Font.Size);
    Exit;
  end;

  if ssShift in Shift then
  begin
    if WheelDelta > 0 then
      SetLeftCol(FLeftCol - 8)
    else
      SetLeftCol(FLeftCol + 8);
    Exit;
  end;

  LinesDelta := (WheelDelta div WHEEL_DELTA) * 4;
  if LinesDelta = 0 then
    if WheelDelta > 0 then LinesDelta := 3 else LinesDelta := -3;
  SetTopRow(FTopRow - LinesDelta, True);
end;

procedure TZLogView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Row, RealIdx: Integer;
  Pt: TPoint;
begin
  inherited;
  if CanFocus then SetFocus;
  if Assigned(FOnPaneActivated) then
    FOnPaneActivated(Self);

  if (FEngine = nil) or (FEngine.Status = lsClosed) then
  begin
    if (Button = mbLeft) and Assigned(FOnOpenRequested) then
      FOnOpenRequested(Self);
    Exit;
  end;

  if FEngine.VisibleLineCount = 0 then
    Exit;

  Row := EnsureRange(RowFromY(Y), 0, FEngine.VisibleLineCount - 1);

  if Button = mbLeft then
  begin
    // Clicking in gutter toggles bookmark directly
    if X < FGutterWidth then
    begin
      RealIdx := FEngine.VisibleRowToRealLine(Row);
      if RealIdx >= 0 then
      begin
        FEngine.ToggleBookmark(RealIdx);
        SyncAfterDataChange(False);
        if Assigned(FOnBookmarksChanged) then
          FOnBookmarksChanged(Self);
      end;
      Exit;
    end;

    FCursorRow := Row;
    if not (ssShift in Shift) then
      FSelAnchorRow := Row;
    FDraggingSel := True;
    NotifyLineSelected;
    Invalidate;
  end
  else if Button = mbRight then
  begin
    if (FCursorRow < 0) or (Row < Min(FCursorRow, FSelAnchorRow)) or
       (Row > Max(FCursorRow, FSelAnchorRow)) then
    begin
      FCursorRow := Row;
      FSelAnchorRow := Row;
      NotifyLineSelected;
      Invalidate;
    end;
    Pt := ClientToScreen(Point(X, Y));
    FContextMenu.Popup(Pt.X, Pt.Y);
  end;
end;

procedure TZLogView.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Row: Integer;
begin
  inherited;
  if (FEngine = nil) or (FEngine.Status = lsClosed) then
  begin
    Cursor := crHandPoint;
    Exit;
  end;

  if X < FGutterWidth then
    Cursor := crHandPoint
  else
    Cursor := crIBeam;

  if FDraggingSel and (ssLeft in Shift) and (FEngine.VisibleLineCount > 0) then
  begin
    Row := EnsureRange(RowFromY(Y), 0, FEngine.VisibleLineCount - 1);
    if Row <> FCursorRow then
    begin
      FCursorRow := Row;
      if FCursorRow < FTopRow then
        SetTopRow(FCursorRow, True)
      else if FCursorRow >= FTopRow + VisiblePageRows then
        SetTopRow(FCursorRow - VisiblePageRows + 1, True);
      NotifyLineSelected;
      Invalidate;
    end;
  end;
end;

procedure TZLogView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  FDraggingSel := False;
end;

procedure TZLogView.KeyDown(var Key: Word; Shift: TShiftState);
var
  TotalRows, NewRow: Integer;
begin
  inherited;
  if (FEngine = nil) or (FEngine.VisibleLineCount = 0) then
    Exit;

  TotalRows := FEngine.VisibleLineCount;

  if (ssCtrl in Shift) and (Key = Ord('C')) then
  begin
    if ssShift in Shift then
      CopySelectedFormattedToClipboard
    else
      CopySelectionToClipboard;
    Key := 0;
    Exit;
  end;

  if (ssCtrl in Shift) and (Key = Ord('A')) then
  begin
    SelectAllLines;
    Key := 0;
    Exit;
  end;

  if Key = VK_F2 then
  begin
    if ssCtrl in Shift then
      ToggleBookmarkAtCursor
    else
      JumpNextBookmark(not (ssShift in Shift));
    Key := 0;
    Exit;
  end;

  NewRow := FCursorRow;
  if NewRow < 0 then NewRow := FTopRow;

  case Key of
    VK_UP: Dec(NewRow, 1);
    VK_DOWN: Inc(NewRow, 1);
    VK_PRIOR: Dec(NewRow, VisiblePageRows);
    VK_NEXT: Inc(NewRow, VisiblePageRows);
    VK_HOME:
      if ssCtrl in Shift then NewRow := 0
      else begin SetLeftCol(0); Key := 0; Exit; end;
    VK_END:
      if ssCtrl in Shift then
      begin
        NewRow := TotalRows - 1;
        FollowTail := True;
      end
      else
      begin
        SetLeftCol(FMaxCharsSeen);
        Key := 0;
        Exit;
      end;
    VK_LEFT: begin SetLeftCol(FLeftCol - 4); Key := 0; Exit; end;
    VK_RIGHT: begin SetLeftCol(FLeftCol + 4); Key := 0; Exit; end;
  else
    Exit;
  end;

  NewRow := EnsureRange(NewRow, 0, TotalRows - 1);
  FCursorRow := NewRow;
  if not (ssShift in Shift) then
    FSelAnchorRow := NewRow;

  if FCursorRow < FTopRow then
    SetTopRow(FCursorRow, True)
  else if FCursorRow >= FTopRow + VisiblePageRows then
    SetTopRow(FCursorRow - VisiblePageRows + 1, True);

  NotifyLineSelected;
  Invalidate;
  Key := 0;
end;

procedure TZLogView.MenuCopySelected(Sender: TObject);
begin
  CopySelectionToClipboard;
end;

procedure TZLogView.MenuCopyFormatted(Sender: TObject);
begin
  CopySelectedFormattedToClipboard;
end;

procedure TZLogView.MenuToggleBookmark(Sender: TObject);
begin
  ToggleBookmarkAtCursor;
end;

procedure TZLogView.MenuCopyAllVisible(Sender: TObject);
begin
  if FEngine <> nil then
    Clipboard.AsText := FEngine.CollectVisibleLinesText(50000);
end;

procedure TZLogView.MenuClearView(Sender: TObject);
begin
  if Assigned(FOnClearViewRequested) then
    FOnClearViewRequested(Self);
end;

procedure TZLogView.MenuResetView(Sender: TObject);
begin
  if Assigned(FOnResetClearRequested) then
    FOnResetClearRequested(Self);
end;

procedure TZLogView.MenuOpenFolder(Sender: TObject);
begin
  if (FEngine <> nil) and FileExists(FEngine.FilePath) then
    ShellExecute(0, 'open', 'explorer.exe', PChar('/select,"' + FEngine.FilePath + '"'), nil, SW_SHOWNORMAL);
end;

procedure TZLogView.PaintEmptyState(C: TCanvas);
var
  CX, CY: Integer;
  CardR, BarR, R: TRect;
begin
  C.Brush.Style := bsSolid;
  C.Brush.Color := FPalette.AppBg;
  C.FillRect(ClientRect);

  // ZINTL v2 technical dot-grid + radial orange atmosphere halo
  DrawDotGridAndHaloGP(C, ClientRect, FPalette.Mode = tmDark, FPalette.Accent);

  CX := ClientWidth div 2;
  CY := ClientHeight div 2 - 12;

  // Carbon Bento Center Card (12px rounded, 1px subtle border, 2px top gradient micro-bar)
  CardR := Rect(CX - 265, CY - 126, CX + 265, CY + 132);
  DrawRoundedRectGP(C, CardR, 12.0, FPalette.PanelBg, FPalette.BorderSubtle, 1.0);
  BarR := Rect(CardR.Left + 14, CardR.Top + 1, CardR.Right - 14, CardR.Top + 3);
  DrawGradientBarGP(C, BarR, FPalette.Accent, FPalette.SecondaryAccent);

  // Brand emblem centered at top of card
  DrawBrandLogoGP(C, CX - 19, CardR.Top + 20, 38, FPalette.Accent, FPalette.SecondaryAccent);

  // ZTail title
  C.Brush.Style := bsClear;
  C.Font.Name := PickUIFontName;
  C.Font.Size := 19;
  C.Font.Style := [fsBold];
  C.Font.Color := FPalette.TextPrimary;
  R := Rect(CardR.Left + 20, CardR.Top + 64, CardR.Right - 20, CardR.Top + 98);
  DrawText(C.Handle, 'ZTail', 5, R, DT_CENTER or DT_VCENTER or DT_SINGLELINE);

  // ZINTL v2 subtitle badge
  C.Font.Size := 8;
  C.Font.Style := [fsBold];
  C.Font.Color := FPalette.Accent;
  R := Rect(CardR.Left + 20, CardR.Top + 98, CardR.Right - 20, CardR.Top + 116);
  DrawText(C.Handle, 'DESENVOLVIDO POR ZINTL   ' + #$2022 + '   CARBON COMMAND CENTER   ' + #$2022 + '   FREEWARE', -1, R,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE);

  C.Font.Size := 10;
  C.Font.Style := [];
  C.Font.Color := FPalette.TextPrimary;
  R := Rect(CardR.Left + 20, CardR.Top + 128, CardR.Right - 20, CardR.Top + 152);
  DrawText(C.Handle, 'Arraste arquivos de log aqui ou clique para abrir', -1, R,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE);

  // Monospace shortcuts panel inside card
  R := Rect(CardR.Left + 24, CardR.Top + 162, CardR.Right - 24, CardR.Bottom - 18);
  DrawRoundedRectGP(C, R, 8.0, FPalette.InputBg, FPalette.BorderSubtle, 1.0);

  C.Brush.Style := bsClear;
  C.Font.Name := PickMonoFontName;
  C.Font.Size := 8;
  C.Font.Color := FPalette.TextSecondary;
  InflateRect(R, -12, -10);
  DrawText(C.Handle,
    'Ctrl+O  Abrir arquivo     |   Ctrl+E  Windows Event Viewer' + sLineBreak +
    'Ctrl+\  Dividir tela      |   Ctrl+Shift+F  Filtro ao vivo' + sLineBreak +
    'Ctrl+F  Buscar (Regex)    |   Ctrl+H  Perfis de Destaque',
    -1, R, DT_CENTER or DT_WORDBREAK);
end;

procedure TZLogView.PaintLogRows(C: TCanvas);
var
  TotalRows, PageRows, I, Row, RealIdx, Y, TextX, SelStart, SelEnd: Integer;
  LineText, LineNumStr, BadgeText: string;
  BgCol, FgCol, RuleBg, RuleFg, BadgeCol: TColor;
  IsSelected, IsBookmarked, RuleBold, RuleItalic: Boolean;
  MatchedRule, R: THighlightRule;
  MatchStart, MatchLen: Integer;
  SearchSpans: TArray<TSearchSpan>;
  S: TSearchSpan;
  PayloadKind: TPayloadKind;
  DrawRect, GutterRect, BadgeRect, SpanRect: TRect;
  VisibleText: string;
  VisStartChar: Integer;

  function ExpandTabs(const Str: string): string;
  begin
    if Pos(#9, Str) > 0 then
      Result := StringReplace(Str, #9, '    ', [rfReplaceAll])
    else
      Result := Str;
  end;

  procedure DrawInlineBox(StartChar1Based, CharLen: Integer; BoxBg, BoxFg: TColor; BoldText: Boolean);
  var
    RelStart, RelEnd, X1, X2: Integer;
    Part: string;
  begin
    RelStart := StartChar1Based - 1 - FLeftCol;
    RelEnd := RelStart + CharLen;
    if (RelEnd <= 0) or (RelStart >= VisiblePageCols + 4) then
      Exit;
    if RelStart < 0 then
    begin
      CharLen := CharLen + RelStart;
      StartChar1Based := StartChar1Based - RelStart;
      RelStart := 0;
    end;
    if CharLen <= 0 then Exit;
    Part := Copy(LineText, StartChar1Based, CharLen);
    if Part = '' then Exit;

    X1 := TextX + RelStart * FCharWidth;
    X2 := X1 + Length(Part) * FCharWidth;
    SpanRect := Rect(X1 - 1, Y + 1, Min(ClientWidth - 2, X2 + 1), Y + FLineHeight - 1);
    C.Brush.Style := bsSolid;
    C.Brush.Color := BoxBg;
    C.FillRect(SpanRect);

    C.Brush.Style := bsClear;
    C.Font.Color := BoxFg;
    if BoldText then
      C.Font.Style := C.Font.Style + [fsBold];
    TextOut(C.Handle, X1, Y + 2, PChar(Part), Length(Part));
  end;
begin
  // Base background
  C.Brush.Style := bsSolid;
  C.Brush.Color := FPalette.LogBg;
  C.FillRect(ClientRect);

  // Gutter background
  C.Brush.Color := FPalette.GutterBg;
  C.FillRect(Rect(0, 0, FGutterWidth, ClientHeight));
  C.Pen.Color := FPalette.BorderSubtle;
  C.MoveTo(FGutterWidth - 1, 0);
  C.LineTo(FGutterWidth - 1, ClientHeight);

  TotalRows := FEngine.VisibleLineCount;
  if TotalRows = 0 then
  begin
    C.Brush.Style := bsClear;
    C.Font.Name := PickUIFontName;
    C.Font.Size := 10;
    C.Font.Color := FPalette.TextMuted;
    DrawRect := Rect(FGutterWidth + 20, 40, ClientWidth - 20, 90);
    if FEngine.Filter.IsActive then
      DrawText(C.Handle, 'Nenhuma linha corresponde ao filtro atual.', -1, DrawRect, DT_LEFT or DT_SINGLELINE)
    else if FEngine.BaseLineIndex > 0 then
      DrawText(C.Handle, 'Visualizacao limpa - aguardando novas linhas no arquivo...', -1, DrawRect, DT_LEFT or DT_SINGLELINE)
    else
      DrawText(C.Handle, 'Arquivo vazio - aguardando novas linhas...', -1, DrawRect, DT_LEFT or DT_SINGLELINE);
    Exit;
  end;

  GetSelectionRange(SelStart, SelEnd);
  PageRows := VisiblePageRows + 1;
  TextX := FGutterWidth + 10;

  for I := 0 to PageRows - 1 do
  begin
    Row := FTopRow + I;
    if Row >= TotalRows then
      Break;

    Y := I * FLineHeight;
    RealIdx := FEngine.VisibleRowToRealLine(Row);
    LineText := ExpandTabs(FEngine.GetRealLine(RealIdx));
    if Length(LineText) > FMaxCharsSeen then
      FMaxCharsSeen := Min(4000, Length(LineText));

    IsSelected := (SelStart >= 0) and (Row >= SelStart) and (Row <= SelEnd);
    IsBookmarked := FEngine.IsBookmarked(RealIdx);

    // Evaluate highlight rules (first matching rule wins for whole-line styling)
    MatchedRule := nil;
    RuleBg := clNone;
    RuleFg := clNone;
    RuleBold := False;
    RuleItalic := False;

    if FProfile <> nil then
    begin
      for R in FProfile.Rules do
      begin
        if R.Enabled and R.Matches(LineText) then
        begin
          MatchedRule := R;
          if FPalette.Mode = tmDark then
          begin
            RuleBg := R.BgColorDark;
            RuleFg := R.FgColorDark;
          end
          else
          begin
            RuleBg := R.BgColorLight;
            RuleFg := R.FgColorLight;
          end;
          RuleBold := R.Bold;
          RuleItalic := R.Italic;
          Break;
        end;
      end;
    end;

    // Row background
    if IsSelected then
      BgCol := FPalette.SelectionBg
    else if (MatchedRule <> nil) and MatchedRule.MatchWholeLine and (RuleBg <> clNone) then
      BgCol := RuleBg
    else if IsBookmarked then
      BgCol := FPalette.BookmarkBg
    else if (Row and 1) = 1 then
      BgCol := FPalette.LogAltBg
    else
      BgCol := FPalette.LogBg;

    C.Brush.Style := bsSolid;
    C.Brush.Color := BgCol;
    C.FillRect(Rect(FGutterWidth, Y, ClientWidth, Y + FLineHeight));

    // Active cursor subtle left accent bar
    if Row = FCursorRow then
    begin
      C.Brush.Color := FPalette.SelectionBorder;
      C.FillRect(Rect(FGutterWidth, Y, FGutterWidth + 3, Y + FLineHeight));
    end;

    // Gutter background + Bookmark marker + Line number
    GutterRect := Rect(0, Y, FGutterWidth - 1, Y + FLineHeight);
    if IsBookmarked then
    begin
      C.Brush.Color := BlendColor(FPalette.GutterBg, FPalette.BookmarkColor, 0.22);
      C.FillRect(GutterRect);
      C.Brush.Color := FPalette.BookmarkColor;
      C.Pen.Color := FPalette.BookmarkColor;
      C.Ellipse(5, Y + (FLineHeight - 8) div 2, 13, Y + (FLineHeight + 8) div 2);
    end
    else if Row = FCursorRow then
    begin
      C.Brush.Color := FPalette.CurrentLineBg;
      C.FillRect(GutterRect);
    end;

    if FShowLineNumbers then
    begin
      C.Brush.Style := bsClear;
      C.Font.Assign(Font);
      C.Font.Style := [];
      if Row = FCursorRow then
        C.Font.Color := FPalette.Accent
      else if IsBookmarked then
        C.Font.Color := FPalette.BookmarkColor
      else
        C.Font.Color := FPalette.GutterText;
      LineNumStr := IntToStr(RealIdx + 1);
      DrawRect := Rect(15, Y, FGutterWidth - 8, Y + FLineHeight);
      DrawText(C.Handle, PChar(LineNumStr), Length(LineNumStr), DrawRect,
        DT_RIGHT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
    end;

    // Log line text
    if (MatchedRule <> nil) and MatchedRule.MatchWholeLine and (RuleFg <> clNone) then
      FgCol := RuleFg
    else
      FgCol := FPalette.LogText;

    C.Brush.Style := bsClear;
    C.Font.Assign(Font);
    C.Font.Color := FgCol;
    if (MatchedRule <> nil) and MatchedRule.MatchWholeLine then
    begin
      if RuleBold then C.Font.Style := C.Font.Style + [fsBold];
      if RuleItalic then C.Font.Style := C.Font.Style + [fsItalic];
    end;

    VisStartChar := FLeftCol + 1;
    if VisStartChar <= Length(LineText) then
    begin
      VisibleText := Copy(LineText, VisStartChar, VisiblePageCols + 4);
      TextOut(C.Handle, TextX, Y + 2, PChar(VisibleText), Length(VisibleText));
    end;

    // If matched rule is match-only (not whole line), draw keyword pill highlight
    if (MatchedRule <> nil) and (not MatchedRule.MatchWholeLine) then
    begin
      if MatchedRule.FindMatchSpan(LineText, MatchStart, MatchLen) then
      begin
        if RuleBg = clNone then RuleBg := FPalette.AccentSoftBg;
        if RuleFg = clNone then RuleFg := FPalette.Accent;
        DrawInlineBox(MatchStart, MatchLen, RuleBg, RuleFg, RuleBold);
      end;
    end;

    // Search match spans overlay
    if FEngine.Search.IsActive then
    begin
      SearchSpans := FEngine.FindSearchSpans(LineText);
      for S in SearchSpans do
      begin
        if Row = FCursorRow then
          DrawInlineBox(S.StartPos, S.Length, FPalette.SearchCurrentBg, FPalette.SearchCurrentText, True)
        else
          DrawInlineBox(S.StartPos, S.Length, FPalette.SearchMatchBg, FPalette.SearchMatchText, True);
      end;
    end;

    // Subtle [JSON] or [XML] indicator pill on right edge
    if FEngine.IsEventLog then
      PayloadKind := pkXML
    else
      PayloadKind := DetectPayloadKindFast(LineText);
    if PayloadKind <> pkPlain then
    begin
      if PayloadKind = pkJSON then
      begin
        BadgeText := 'JSON';
        BadgeCol := FPalette.Accent;
      end
      else
      begin
        BadgeText := 'XML';
        BadgeCol := FPalette.SecondaryAccent;
      end;
      BadgeRect := Rect(ClientWidth - 46, Y + 2, ClientWidth - 6, Y + FLineHeight - 2);
      C.Brush.Style := bsSolid;
      C.Brush.Color := BlendColor(BgCol, BadgeCol, 0.22);
      C.Pen.Color := BlendColor(BgCol, BadgeCol, 0.55);
      C.RoundRect(BadgeRect.Left, BadgeRect.Top, BadgeRect.Right, BadgeRect.Bottom, 5, 5);
      C.Brush.Style := bsClear;
      C.Font.Name := PickUIFontName;
      C.Font.Size := 7;
      C.Font.Style := [fsBold];
      C.Font.Color := BadgeCol;
      DrawText(C.Handle, PChar(BadgeText), Length(BadgeText), BadgeRect,
        DT_CENTER or DT_VCENTER or DT_SINGLELINE);
    end;
  end;
end;

procedure TZLogView.Paint;
begin
  if (ClientWidth <= 0) or (ClientHeight <= 0) then
    Exit;

  if (FBackBuffer.Width <> ClientWidth) or (FBackBuffer.Height <> ClientHeight) then
    FBackBuffer.SetSize(ClientWidth, ClientHeight);

  if (FEngine = nil) or (FEngine.Status = lsClosed) then
    PaintEmptyState(FBackBuffer.Canvas)
  else
    PaintLogRows(FBackBuffer.Canvas);

  BitBlt(Canvas.Handle, 0, 0, ClientWidth, ClientHeight,
         FBackBuffer.Canvas.Handle, 0, 0, SRCCOPY);
end;

end.
