unit ZTail.EventLogDlg;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.StrUtils,
  System.Math,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  ZTail.Theme,
  ZTail.Icons,
  ZTail.Controls,
  ZTail.EventLog;

type
  TEventLogPickerForm = class(TForm)
  private
    FPalette: TZThemePalette;
    FAllChannels: TArray<string>;
    FSelectedChannel: string;
    FMaxEvents: Integer;

    FTopStripe: TPanel;
    FLblTitle: TLabel;
    FLblQuick: TLabel;
    FBtnApp: TZFlatButton;
    FBtnSys: TZFlatButton;
    FBtnSec: TZFlatButton;
    FBtnSetup: TZFlatButton;
    FSearchBox: TZInputBox;
    FLstChannels: TListBox;
    FLblCount: TLabel;
    FLblMax: TLabel;
    FCmbMax: TComboBox;
    FBtnOpen: TZFlatButton;
    FBtnCancel: TZFlatButton;

    procedure BuildUI;
    procedure ApplyTheme;
    procedure PopulateFilteredChannels;
    procedure HandleQuickClick(Sender: TObject);
    procedure HandleSearchChange(Sender: TObject);
    procedure HandleListDblClick(Sender: TObject);
    procedure HandleListDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure HandleOpenClick(Sender: TObject);
    procedure HandleCancelClick(Sender: TObject);
    function GetChosenMaxEvents: Integer;
  public
    constructor CreatePicker(AOwner: TComponent; const APalette: TZThemePalette);
    property SelectedChannel: string read FSelectedChannel;
    property MaxEvents: Integer read FMaxEvents;
  end;

function ShowEventLogPicker(AOwner: TComponent; const APalette: TZThemePalette;
  out ChannelName: string; out MaxEvents: Integer): Boolean;

implementation

function ShowEventLogPicker(AOwner: TComponent; const APalette: TZThemePalette;
  out ChannelName: string; out MaxEvents: Integer): Boolean;
var
  Frm: TEventLogPickerForm;
begin
  Result := False;
  ChannelName := '';
  MaxEvents := 500;
  Frm := TEventLogPickerForm.CreatePicker(AOwner, APalette);
  try
    if Frm.ShowModal = mrOk then
    begin
      ChannelName := Frm.SelectedChannel;
      MaxEvents := Frm.MaxEvents;
      Result := ChannelName <> '';
    end;
  finally
    Frm.Free;
  end;
end;

constructor TEventLogPickerForm.CreatePicker(AOwner: TComponent; const APalette: TZThemePalette);
begin
  inherited CreateNew(AOwner);
  FPalette := APalette;
  FMaxEvents := 500;
  Caption := 'ZTail - Abrir Windows Event Viewer';
  Width := 620;
  Height := 520;
  Position := poOwnerFormCenter;
  BorderStyle := bsSizeable;
  Constraints.MinWidth := 520;
  Constraints.MinHeight := 420;
  Font.Name := PickUIFontName;
  Font.Size := 9;

  FAllChannels := ListEventLogChannels;
  BuildUI;
  ApplyTheme;
  PopulateFilteredChannels;
end;

procedure TEventLogPickerForm.BuildUI;
  function MakeQuickBtn(const ACaption: string; X: Integer): TZFlatButton;
  begin
    Result := TZFlatButton.Create(Self);
    Result.Parent := Self;
    Result.Caption := ACaption;
    Result.Icon := ziEventLog;
    Result.IconSize := 13;
    Result.SetBounds(X, 62, 118, 30);
    Result.OnClick := HandleQuickClick;
  end;
begin
  FTopStripe := TPanel.Create(Self);
  FTopStripe.Parent := Self;
  FTopStripe.Align := alTop;
  FTopStripe.Height := 3;
  FTopStripe.BevelOuter := bvNone;

  FLblTitle := TLabel.Create(Self);
  FLblTitle.Parent := Self;
  FLblTitle.Caption := 'Windows Event Viewer  (Monitoramento em Tempo Real)';
  FLblTitle.Font.Size := 12;
  FLblTitle.Font.Style := [fsBold];
  FLblTitle.SetBounds(16, 14, 560, 22);

  FLblQuick := TLabel.Create(Self);
  FLblQuick.Parent := Self;
  FLblQuick.Caption := 'Logs Classicos do Windows (1 clique):';
  FLblQuick.Font.Size := 8;
  FLblQuick.SetBounds(16, 42, 320, 16);

  FBtnApp := MakeQuickBtn('Application', 16);
  FBtnSys := MakeQuickBtn('System', 142);
  FBtnSec := MakeQuickBtn('Security', 268);
  FBtnSetup := MakeQuickBtn('Setup', 394);

  FSearchBox := TZInputBox.Create(Self);
  FSearchBox.Parent := Self;
  FSearchBox.LeadingIcon := ziSearch;
  FSearchBox.Placeholder := 'Filtrar todos os canais do Windows (ex: PowerShell, Defender, TaskScheduler, IIS)...';
  FSearchBox.Anchors := [akLeft, akTop, akRight];
  FSearchBox.SetBounds(16, 104, ClientWidth - 32, 30);
  FSearchBox.OnChange := HandleSearchChange;
  FSearchBox.OnEnterKey := HandleOpenClick;

  FLstChannels := TListBox.Create(Self);
  FLstChannels.Parent := Self;
  FLstChannels.Style := lbOwnerDrawFixed;
  FLstChannels.ItemHeight := 26;
  FLstChannels.BorderStyle := bsNone;
  FLstChannels.Anchors := [akLeft, akTop, akRight, akBottom];
  FLstChannels.SetBounds(16, 142, ClientWidth - 32, ClientHeight - 210);
  FLstChannels.OnDblClick := HandleListDblClick;
  FLstChannels.OnDrawItem := HandleListDrawItem;

  FLblCount := TLabel.Create(Self);
  FLblCount.Parent := Self;
  FLblCount.Font.Size := 8;
  FLblCount.Anchors := [akLeft, akBottom];
  FLblCount.SetBounds(16, ClientHeight - 58, 220, 16);

  FLblMax := TLabel.Create(Self);
  FLblMax.Parent := Self;
  FLblMax.Caption := 'Carregar:';
  FLblMax.Anchors := [akLeft, akBottom];
  FLblMax.SetBounds(16, ClientHeight - 36, 56, 18);

  FCmbMax := TComboBox.Create(Self);
  FCmbMax.Parent := Self;
  FCmbMax.Style := csDropDownList;
  FCmbMax.Anchors := [akLeft, akBottom];
  FCmbMax.SetBounds(74, ClientHeight - 40, 170, 24);
  FCmbMax.Items.Add('Ultimos 250 eventos');
  FCmbMax.Items.Add('Ultimos 500 eventos');
  FCmbMax.Items.Add('Ultimos 1000 eventos');
  FCmbMax.Items.Add('Ultimos 2500 eventos');
  FCmbMax.ItemIndex := 1;

  FBtnCancel := TZFlatButton.Create(Self);
  FBtnCancel.Parent := Self;
  FBtnCancel.Caption := 'Cancelar';
  FBtnCancel.Anchors := [akRight, akBottom];
  FBtnCancel.SetBounds(ClientWidth - 224, ClientHeight - 42, 92, 30);
  FBtnCancel.OnClick := HandleCancelClick;

  FBtnOpen := TZFlatButton.Create(Self);
  FBtnOpen.Parent := Self;
  FBtnOpen.ButtonStyle := bsAccent;
  FBtnOpen.Icon := ziEventLog;
  FBtnOpen.Caption := 'Abrir Canal';
  FBtnOpen.Anchors := [akRight, akBottom];
  FBtnOpen.SetBounds(ClientWidth - 124, ClientHeight - 42, 108, 30);
  FBtnOpen.OnClick := HandleOpenClick;
end;

procedure TEventLogPickerForm.ApplyTheme;
begin
  ApplyWindowTitleBarTheme(Handle, FPalette.Mode = tmDark);
  Color := FPalette.AppBg;
  FTopStripe.Color := FPalette.Accent;
  FLblTitle.Font.Color := FPalette.Accent;
  FLblQuick.Font.Color := FPalette.TextSecondary;
  FLblCount.Font.Color := FPalette.TextMuted;
  FLblMax.Font.Color := FPalette.TextSecondary;
  FLstChannels.Color := FPalette.InputBg;
  FCmbMax.Color := FPalette.InputBg;
  FCmbMax.Font.Color := FPalette.TextPrimary;

  FBtnApp.ApplyPalette(FPalette);
  FBtnSys.ApplyPalette(FPalette);
  FBtnSec.ApplyPalette(FPalette);
  FBtnSetup.ApplyPalette(FPalette);
  FSearchBox.ApplyPalette(FPalette);
  FBtnOpen.ApplyPalette(FPalette);
  FBtnCancel.ApplyPalette(FPalette);
end;

procedure TEventLogPickerForm.PopulateFilteredChannels;
var
  Q, Ch: string;
begin
  Q := Trim(FSearchBox.Text);
  FLstChannels.Items.BeginUpdate;
  try
    FLstChannels.Items.Clear;
    for Ch in FAllChannels do
      if (Q = '') or ContainsText(Ch, Q) then
        FLstChannels.Items.Add(Ch);
  finally
    FLstChannels.Items.EndUpdate;
  end;
  if FLstChannels.Items.Count > 0 then
    FLstChannels.ItemIndex := 0;
  FLblCount.Caption := Format('%d canais disponiveis no Windows', [FLstChannels.Items.Count]);
end;

function TEventLogPickerForm.GetChosenMaxEvents: Integer;
begin
  case FCmbMax.ItemIndex of
    0: Result := 250;
    1: Result := 500;
    2: Result := 1000;
    3: Result := 2500;
  else
    Result := 500;
  end;
end;

procedure TEventLogPickerForm.HandleQuickClick(Sender: TObject);
begin
  FSelectedChannel := TZFlatButton(Sender).Caption;
  FMaxEvents := GetChosenMaxEvents;
  ModalResult := mrOk;
end;

procedure TEventLogPickerForm.HandleSearchChange(Sender: TObject);
begin
  PopulateFilteredChannels;
end;

procedure TEventLogPickerForm.HandleListDblClick(Sender: TObject);
begin
  HandleOpenClick(Self);
end;

procedure TEventLogPickerForm.HandleListDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  C: TCanvas;
  TextR: TRect;
  Ch: string;
begin
  if (Index < 0) or (Index >= FLstChannels.Items.Count) then Exit;
  C := FLstChannels.Canvas;
  Ch := FLstChannels.Items[Index];

  C.Brush.Style := bsSolid;
  if odSelected in State then
    C.Brush.Color := FPalette.SelectionBg
  else if (Index and 1) = 1 then
    C.Brush.Color := FPalette.LogAltBg
  else
    C.Brush.Color := FPalette.InputBg;
  C.FillRect(Rect);

  if odSelected in State then
  begin
    C.Brush.Color := FPalette.Accent;
    C.FillRect(System.Types.Rect(Rect.Left, Rect.Top, Rect.Left + 3, Rect.Bottom));
  end;

  DrawVectorIcon(C, ziEventLog, Rect.Left + 10, Rect.Top + 6, 13,
    IfThen(odSelected in State, FPalette.Accent, FPalette.TextMuted), 1.5);

  C.Brush.Style := bsClear;
  C.Font.Name := PickUIFontName;
  C.Font.Size := 9;
  if odSelected in State then
  begin
    C.Font.Style := [fsBold];
    C.Font.Color := FPalette.TextPrimary;
  end
  else
  begin
    C.Font.Style := [];
    C.Font.Color := FPalette.TextSecondary;
  end;
  TextR := System.Types.Rect(Rect.Left + 30, Rect.Top, Rect.Right - 8, Rect.Bottom);
  DrawText(C.Handle, PChar(Ch), Length(Ch), TextR, DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
end;

procedure TEventLogPickerForm.HandleOpenClick(Sender: TObject);
begin
  if (FLstChannels.ItemIndex >= 0) and (FLstChannels.ItemIndex < FLstChannels.Items.Count) then
  begin
    FSelectedChannel := FLstChannels.Items[FLstChannels.ItemIndex];
    FMaxEvents := GetChosenMaxEvents;
    ModalResult := mrOk;
  end;
end;

procedure TEventLogPickerForm.HandleCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

end.
