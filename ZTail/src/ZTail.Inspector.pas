unit ZTail.Inspector;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.Graphics,
  Vcl.Clipbrd,
  ZTail.Theme,
  ZTail.Icons,
  ZTail.Controls,
  ZTail.Formatters,
  ZTail.LogEngine;

type
  TZInspectorCanvas = class(TCustomControl)
  private
    FPalette: TZThemePalette;
    FLines: TStringList;
    FPayloadKind: TPayloadKind;
    FRawMode: Boolean;
    FTopLine: Integer;
    FLeftCol: Integer;
    FLineHeight: Integer;
    FCharWidth: Integer;
    FBackBuffer: TBitmap;
    procedure RecalcMetrics;
    procedure UpdateScrollBars;
    function PageLines: Integer;
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMVScroll(var Msg: TWMVScroll); message WM_VSCROLL;
    procedure WMHScroll(var Msg: TWMHScroll); message WM_HSCROLL;
    function TokenColor(Kind: TSyntaxTokenKind): TColor;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
    procedure Resize; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyPalette(const APalette: TZThemePalette);
    procedure ApplyFont(const AFontName: string; AFontSize: Integer);
    procedure SetContent(const AText: string; AKind: TPayloadKind; ARawMode: Boolean);
  end;

  TZInspectorPanel = class(TPanel)
  private
    FPalette: TZThemePalette;
    FHeader: TPanel;
    FMetaLabel: TLabel;
    FBadgeLabel: TLabel;
    FBtnFormatted: TZFlatButton;
    FBtnRaw: TZFlatButton;
    FBtnCopyFmt: TZFlatButton;
    FBtnCopyRaw: TZFlatButton;
    FBtnClose: TZFlatButton;
    FCanvas: TZInspectorCanvas;

    FRawLine: string;
    FFormatted: TFormattedPayload;
    FShowRaw: Boolean;
    FOnCloseClick: TNotifyEvent;

    procedure UpdateDisplay;
    procedure HandleModeFormatted(Sender: TObject);
    procedure HandleModeRaw(Sender: TObject);
    procedure HandleCopyFormatted(Sender: TObject);
    procedure HandleCopyRaw(Sender: TObject);
    procedure HandleCloseClick(Sender: TObject);
    procedure LayoutHeader;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyPalette(const APalette: TZThemePalette);
    procedure ApplyFont(const AFontName: string; AFontSize: Integer);
    procedure InspectLine(RealLineIdx: Integer; ByteOffset: Int64; const LineText, EncodingName: string);
    procedure ClearInspection;
    property OnCloseClick: TNotifyEvent read FOnCloseClick write FOnCloseClick;
  end;

implementation

{ TZInspectorCanvas }

constructor TZInspectorCanvas.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  FLines := TStringList.Create;
  FBackBuffer := TBitmap.Create;
  FBackBuffer.PixelFormat := pf32bit;
  FPalette := GetDarkPalette;
  Font.Name := PickMonoFontName;
  Font.Size := 10;
  RecalcMetrics;
end;

destructor TZInspectorCanvas.Destroy;
begin
  FBackBuffer.Free;
  FLines.Free;
  inherited;
end;

procedure TZInspectorCanvas.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.Style := Params.Style or WS_VSCROLL or WS_HSCROLL;
end;

procedure TZInspectorCanvas.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Invalidate;
end;

procedure TZInspectorCanvas.ApplyFont(const AFontName: string; AFontSize: Integer);
begin
  Font.Name := AFontName;
  Font.Size := EnsureRange(AFontSize, 8, 22);
  RecalcMetrics;
  UpdateScrollBars;
  Invalidate;
end;

procedure TZInspectorCanvas.RecalcMetrics;
var
  TM: TTextMetric;
begin
  FBackBuffer.Canvas.Font.Assign(Font);
  GetTextMetrics(FBackBuffer.Canvas.Handle, TM);
  FLineHeight := Max(16, TM.tmHeight + 4);
  FCharWidth := Max(6, TM.tmAveCharWidth);
end;

function TZInspectorCanvas.PageLines: Integer;
begin
  if FLineHeight <= 0 then RecalcMetrics;
  Result := Max(1, (ClientHeight - 10) div FLineHeight);
end;

procedure TZInspectorCanvas.SetContent(const AText: string; AKind: TPayloadKind; ARawMode: Boolean);
var
  MaxCols, PosI, Len: Integer;
begin
  FPayloadKind := AKind;
  FRawMode := ARawMode;
  FLines.BeginUpdate;
  try
    FLines.Clear;
    if ARawMode then
    begin
      // Soft word-wrap raw line into readable rows
      MaxCols := Max(40, (ClientWidth - 28) div Max(6, FCharWidth));
      Len := Length(AText);
      PosI := 1;
      if Len = 0 then
        FLines.Add('')
      else
      begin
        while PosI <= Len do
        begin
          FLines.Add(Copy(AText, PosI, MaxCols));
          Inc(PosI, MaxCols);
        end;
      end;
    end
    else
      FLines.Text := AText;
  finally
    FLines.EndUpdate;
  end;
  FTopLine := 0;
  FLeftCol := 0;
  UpdateScrollBars;
  Invalidate;
end;

procedure TZInspectorCanvas.UpdateScrollBars;
var
  SI: TScrollInfo;
  MaxLen, I, PageCols: Integer;
begin
  if not HandleAllocated then Exit;

  FillChar(SI, SizeOf(SI), 0);
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
  SI.nMin := 0;
  SI.nMax := Max(0, FLines.Count - 1);
  SI.nPage := PageLines;
  SI.nPos := FTopLine;
  SetScrollInfo(Handle, SB_VERT, SI, True);

  MaxLen := 0;
  for I := 0 to Min(FLines.Count - 1, 200) do
    if Length(FLines[I]) > MaxLen then
      MaxLen := Length(FLines[I]);
  PageCols := Max(10, (ClientWidth - 20) div Max(6, FCharWidth));

  FillChar(SI, SizeOf(SI), 0);
  SI.cbSize := SizeOf(SI);
  SI.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
  SI.nMin := 0;
  SI.nMax := Max(PageCols, MaxLen + 4);
  SI.nPage := PageCols;
  SI.nPos := FLeftCol;
  SetScrollInfo(Handle, SB_HORZ, SI, True);
end;

procedure TZInspectorCanvas.Resize;
begin
  inherited;
  UpdateScrollBars;
  Invalidate;
end;

procedure TZInspectorCanvas.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TZInspectorCanvas.WMVScroll(var Msg: TWMVScroll);
var
  SI: TScrollInfo;
  MaxTop, NewTop: Integer;
begin
  MaxTop := Max(0, FLines.Count - PageLines);
  NewTop := FTopLine;
  case Msg.ScrollCode of
    SB_LINEUP: Dec(NewTop);
    SB_LINEDOWN: Inc(NewTop);
    SB_PAGEUP: Dec(NewTop, PageLines);
    SB_PAGEDOWN: Inc(NewTop, PageLines);
    SB_THUMBTRACK, SB_THUMBPOSITION:
      begin
        FillChar(SI, SizeOf(SI), 0);
        SI.cbSize := SizeOf(SI);
        SI.fMask := SIF_TRACKPOS;
        if GetScrollInfo(Handle, SB_VERT, SI) then
          NewTop := SI.nTrackPos;
      end;
  end;
  FTopLine := EnsureRange(NewTop, 0, MaxTop);
  UpdateScrollBars;
  Invalidate;
end;

procedure TZInspectorCanvas.WMHScroll(var Msg: TWMHScroll);
var
  SI: TScrollInfo;
  NewLeft: Integer;
begin
  NewLeft := FLeftCol;
  case Msg.ScrollCode of
    SB_LINELEFT: Dec(NewLeft, 4);
    SB_LINERIGHT: Inc(NewLeft, 4);
    SB_PAGELEFT: Dec(NewLeft, 20);
    SB_PAGERIGHT: Inc(NewLeft, 20);
    SB_THUMBTRACK, SB_THUMBPOSITION:
      begin
        FillChar(SI, SizeOf(SI), 0);
        SI.cbSize := SizeOf(SI);
        SI.fMask := SIF_TRACKPOS;
        if GetScrollInfo(Handle, SB_HORZ, SI) then
          NewLeft := SI.nTrackPos;
      end;
  end;
  FLeftCol := Max(0, NewLeft);
  UpdateScrollBars;
  Invalidate;
end;

function TZInspectorCanvas.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  MaxTop: Integer;
begin
  Result := True;
  MaxTop := Max(0, FLines.Count - PageLines);
  if WheelDelta > 0 then
    FTopLine := EnsureRange(FTopLine - 3, 0, MaxTop)
  else
    FTopLine := EnsureRange(FTopLine + 3, 0, MaxTop);
  UpdateScrollBars;
  Invalidate;
end;

function TZInspectorCanvas.TokenColor(Kind: TSyntaxTokenKind): TColor;
begin
  case Kind of
    stKey: Result := FPalette.SynKey;
    stString: Result := FPalette.SynString;
    stNumber: Result := FPalette.SynNumber;
    stBoolNull: Result := FPalette.SynBoolNull;
    stPunct: Result := FPalette.SynPunct;
    stTag: Result := FPalette.SynTag;
    stAttr: Result := FPalette.SynAttr;
    stComment: Result := FPalette.SynComment;
  else
    Result := FPalette.LogText;
  end;
end;

procedure TZInspectorCanvas.Paint;
var
  C: TCanvas;
  I, LineIdx, Y, X: Integer;
  LineStr: string;
  Tokens: TArray<TSyntaxToken>;
  T: TSyntaxToken;
begin
  if (ClientWidth <= 0) or (ClientHeight <= 0) then Exit;
  if (FBackBuffer.Width <> ClientWidth) or (FBackBuffer.Height <> ClientHeight) then
    FBackBuffer.SetSize(ClientWidth, ClientHeight);

  C := FBackBuffer.Canvas;
  C.Brush.Style := bsSolid;
  C.Brush.Color := FPalette.InspectorBg;
  C.FillRect(ClientRect);

  if FLines.Count = 0 then
  begin
    C.Brush.Style := bsClear;
    C.Font.Name := PickUIFontName;
    C.Font.Size := 9;
    C.Font.Color := FPalette.TextMuted;
    TextOut(C.Handle, 14, 14, 'Selecione qualquer linha do log para inspecionar detalhes e formatar JSON / XML automaticamente.', 96);
  end
  else
  begin
    C.Brush.Style := bsClear;
    C.Font.Assign(Font);
    for I := 0 to PageLines do
    begin
      LineIdx := FTopLine + I;
      if LineIdx >= FLines.Count then Break;
      Y := 6 + I * FLineHeight;
      LineStr := FLines[LineIdx];

      if FRawMode or (FPayloadKind = pkPlain) then
      begin
        C.Font.Color := FPalette.LogText;
        TextOut(C.Handle, 12 - FLeftCol * FCharWidth, Y, PChar(LineStr), Length(LineStr));
      end
      else
      begin
        X := 12 - FLeftCol * FCharWidth;
        Tokens := TokenizeLine(LineStr, FPayloadKind);
        for T in Tokens do
        begin
          C.Font.Color := TokenColor(T.Kind);
          if T.Kind = stKey then
            C.Font.Style := [fsBold]
          else
            C.Font.Style := [];
          TextOut(C.Handle, X, Y, PChar(T.Text), Length(T.Text));
          Inc(X, C.TextWidth(T.Text));
        end;
      end;
    end;
  end;

  BitBlt(Canvas.Handle, 0, 0, ClientWidth, ClientHeight, C.Handle, 0, 0, SRCCOPY);
end;

{ TZInspectorPanel }

constructor TZInspectorPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  Height := 190;
  FPalette := GetDarkPalette;

  FHeader := TPanel.Create(Self);
  FHeader.Parent := Self;
  FHeader.Align := alTop;
  FHeader.Height := 34;
  FHeader.BevelOuter := bvNone;
  FHeader.Caption := '';

  FBadgeLabel := TLabel.Create(FHeader);
  FBadgeLabel.Parent := FHeader;
  FBadgeLabel.Font.Name := PickUIFontName;
  FBadgeLabel.Font.Size := 8;
  FBadgeLabel.Font.Style := [fsBold];
  FBadgeLabel.Caption := 'INSPETOR';

  FMetaLabel := TLabel.Create(FHeader);
  FMetaLabel.Parent := FHeader;
  FMetaLabel.Font.Name := PickUIFontName;
  FMetaLabel.Font.Size := 9;
  FMetaLabel.Caption := 'Nenhuma linha selecionada';

  FBtnFormatted := TZFlatButton.Create(FHeader);
  FBtnFormatted.Parent := FHeader;
  FBtnFormatted.ButtonStyle := bsToggle;
  FBtnFormatted.Icon := ziCode;
  FBtnFormatted.IconSize := 13;
  FBtnFormatted.Caption := 'Formatado';
  FBtnFormatted.Checked := True;
  FBtnFormatted.Height := 24;
  FBtnFormatted.Width := 94;
  FBtnFormatted.OnClick := HandleModeFormatted;

  FBtnRaw := TZFlatButton.Create(FHeader);
  FBtnRaw.Parent := FHeader;
  FBtnRaw.ButtonStyle := bsToggle;
  FBtnRaw.Icon := ziWrap;
  FBtnRaw.IconSize := 13;
  FBtnRaw.Caption := 'Bruto (Wrap)';
  FBtnRaw.Checked := False;
  FBtnRaw.Height := 24;
  FBtnRaw.Width := 104;
  FBtnRaw.OnClick := HandleModeRaw;

  FBtnCopyFmt := TZFlatButton.Create(FHeader);
  FBtnCopyFmt.Parent := FHeader;
  FBtnCopyFmt.Icon := ziCopy;
  FBtnCopyFmt.IconSize := 13;
  FBtnCopyFmt.Caption := 'Copiar Formatado';
  FBtnCopyFmt.Height := 24;
  FBtnCopyFmt.Width := 130;
  FBtnCopyFmt.OnClick := HandleCopyFormatted;

  FBtnCopyRaw := TZFlatButton.Create(FHeader);
  FBtnCopyRaw.Parent := FHeader;
  FBtnCopyRaw.Icon := ziCopy;
  FBtnCopyRaw.IconSize := 13;
  FBtnCopyRaw.Caption := 'Copiar Bruto';
  FBtnCopyRaw.Height := 24;
  FBtnCopyRaw.Width := 104;
  FBtnCopyRaw.OnClick := HandleCopyRaw;

  FBtnClose := TZFlatButton.Create(FHeader);
  FBtnClose.Parent := FHeader;
  FBtnClose.ButtonStyle := bsGhost;
  FBtnClose.Icon := ziClose;
  FBtnClose.IconSize := 12;
  FBtnClose.Caption := '';
  FBtnClose.Hint := 'Ocultar Inspetor (Ctrl+I)';
  FBtnClose.ShowHint := True;
  FBtnClose.Height := 24;
  FBtnClose.Width := 26;
  FBtnClose.OnClick := HandleCloseClick;

  FCanvas := TZInspectorCanvas.Create(Self);
  FCanvas.Parent := Self;
  FCanvas.Align := alClient;

  LayoutHeader;
end;

procedure TZInspectorPanel.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Color := FPalette.InspectorBg;
  FHeader.Color := FPalette.PanelBg;
  FMetaLabel.Font.Color := FPalette.TextSecondary;
  FBadgeLabel.Font.Color := FPalette.Accent;
  FBtnFormatted.ApplyPalette(APalette);
  FBtnRaw.ApplyPalette(APalette);
  FBtnCopyFmt.ApplyPalette(APalette);
  FBtnCopyRaw.ApplyPalette(APalette);
  FBtnClose.ApplyPalette(APalette);
  FCanvas.ApplyPalette(APalette);
end;

procedure TZInspectorPanel.ApplyFont(const AFontName: string; AFontSize: Integer);
begin
  FCanvas.ApplyFont(AFontName, AFontSize);
end;

procedure TZInspectorPanel.LayoutHeader;
var
  RX: Integer;
begin
  FBadgeLabel.SetBounds(12, 10, 68, 16);
  FMetaLabel.SetBounds(86, 9, Max(80, FHeader.Width - 570), 18);

  RX := FHeader.Width - 8;
  Dec(RX, FBtnClose.Width);
  FBtnClose.SetBounds(RX, 5, FBtnClose.Width, 24);

  Dec(RX, FBtnCopyRaw.Width + 6);
  FBtnCopyRaw.SetBounds(RX, 5, FBtnCopyRaw.Width, 24);

  Dec(RX, FBtnCopyFmt.Width + 6);
  FBtnCopyFmt.SetBounds(RX, 5, FBtnCopyFmt.Width, 24);

  Dec(RX, FBtnRaw.Width + 12);
  FBtnRaw.SetBounds(RX, 5, FBtnRaw.Width, 24);

  Dec(RX, FBtnFormatted.Width + 4);
  FBtnFormatted.SetBounds(RX, 5, FBtnFormatted.Width, 24);
end;

procedure TZInspectorPanel.Resize;
begin
  inherited;
  LayoutHeader;
  if FShowRaw and (FRawLine <> '') then
    UpdateDisplay;
end;

procedure TZInspectorPanel.InspectLine(RealLineIdx: Integer; ByteOffset: Int64;
  const LineText, EncodingName: string);
var
  KindStr: string;
begin
  FRawLine := LineText;
  FFormatted := DetectAndFormatLine(LineText);

  case FFormatted.Kind of
    pkJSON:
      begin
        KindStr := 'JSON';
        FBadgeLabel.Font.Color := FPalette.Accent;
      end;
    pkXML:
      begin
        KindStr := 'XML';
        FBadgeLabel.Font.Color := FPalette.SecondaryAccent;
      end;
  else
    KindStr := 'TEXTO';
    FBadgeLabel.Font.Color := FPalette.TextMuted;
  end;

  FBadgeLabel.Caption := KindStr;
  FMetaLabel.Caption := Format('Linha #%d   |   Offset: %s   |   %d caracteres   |   %s',
    [RealLineIdx + 1, FormatFileSize(ByteOffset), Length(LineText), EncodingName]);

  UpdateDisplay;
end;

procedure TZInspectorPanel.ClearInspection;
begin
  FRawLine := '';
  FFormatted.Kind := pkPlain;
  FFormatted.FullDisplayText := '';
  FFormatted.FormattedBody := '';
  FBadgeLabel.Caption := 'INSPETOR';
  FBadgeLabel.Font.Color := FPalette.Accent;
  FMetaLabel.Caption := 'Nenhuma linha selecionada';
  FCanvas.SetContent('', pkPlain, False);
end;

procedure TZInspectorPanel.UpdateDisplay;
begin
  if FRawLine = '' then
  begin
    FCanvas.SetContent('', pkPlain, False);
    Exit;
  end;

  if FShowRaw then
    FCanvas.SetContent(FRawLine, pkPlain, True)
  else if FFormatted.Kind <> pkPlain then
    FCanvas.SetContent(FFormatted.FullDisplayText, FFormatted.Kind, False)
  else
    FCanvas.SetContent(FRawLine, pkPlain, True);
end;

procedure TZInspectorPanel.HandleModeFormatted(Sender: TObject);
begin
  FShowRaw := False;
  FBtnFormatted.Checked := True;
  FBtnRaw.Checked := False;
  UpdateDisplay;
end;

procedure TZInspectorPanel.HandleModeRaw(Sender: TObject);
begin
  FShowRaw := True;
  FBtnFormatted.Checked := False;
  FBtnRaw.Checked := True;
  UpdateDisplay;
end;

procedure TZInspectorPanel.HandleCopyFormatted(Sender: TObject);
begin
  if FFormatted.FormattedBody <> '' then
    Clipboard.AsText := FFormatted.FormattedBody
  else if FRawLine <> '' then
    Clipboard.AsText := FRawLine;
end;

procedure TZInspectorPanel.HandleCopyRaw(Sender: TObject);
begin
  if FRawLine <> '' then
    Clipboard.AsText := FRawLine;
end;

procedure TZInspectorPanel.HandleCloseClick(Sender: TObject);
begin
  if Assigned(FOnCloseClick) then
    FOnCloseClick(Self);
end;

end.
