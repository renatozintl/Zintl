unit ZTail.HighlightDlg;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  System.UITypes,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Vcl.Dialogs,
  ZTail.Theme,
  ZTail.Settings,
  ZTail.Controls;

type
  THighlightManagerForm = class(TForm)
  private
    FPalette: TZThemePalette;
    FSettings: TZSettings;
    FCurrentProfile: THighlightProfile;
    FLoadingUI: Boolean;

    FTopBar: TPanel;
    FCmbProfile: TComboBox;
    FBtnNewProf: TZFlatButton;
    FBtnDupProf: TZFlatButton;
    FBtnRenProf: TZFlatButton;
    FBtnDelProf: TZFlatButton;
    FBtnImport: TZFlatButton;
    FBtnExport: TZFlatButton;

    FLeftPanel: TPanel;
    FLstRules: TListBox;
    FBtnAddRule: TZFlatButton;
    FBtnDelRule: TZFlatButton;
    FBtnMoveUp: TZFlatButton;
    FBtnMoveDown: TZFlatButton;

    FRightPanel: TPanel;
    FEdtName: TEdit;
    FEdtPattern: TEdit;
    FChkEnabled: TCheckBox;
    FChkRegex: TCheckBox;
    FChkCase: TCheckBox;
    FChkWholeLine: TCheckBox;
    FChkBold: TCheckBox;
    FChkItalic: TCheckBox;
    FChkErrorAlert: TCheckBox;

    FPnlDarkBg: TPanel;
    FPnlDarkFg: TPanel;
    FPnlLightBg: TPanel;
    FPnlLightFg: TPanel;
    FBtnClrDarkBg: TZFlatButton;
    FBtnClrDarkFg: TZFlatButton;
    FBtnClrLightBg: TZFlatButton;
    FBtnClrLightFg: TZFlatButton;

    FPreviewPanel: TPanel;
    FBottomBar: TPanel;
    FBtnClose: TZFlatButton;

    procedure BuildUI;
    procedure ApplyTheme;
    procedure PopulateProfiles;
    procedure PopulateRules;
    procedure LoadSelectedRuleToEditor;
    procedure SaveEditorToSelectedRule;
    function SelectedRule: THighlightRule;
    procedure UpdateColorSwatches;
    procedure UpdatePreview;

    procedure HandleProfileChange(Sender: TObject);
    procedure HandleNewProfile(Sender: TObject);
    procedure HandleDupProfile(Sender: TObject);
    procedure HandleRenProfile(Sender: TObject);
    procedure HandleDelProfile(Sender: TObject);
    procedure HandleImportProfile(Sender: TObject);
    procedure HandleExportProfile(Sender: TObject);

    procedure HandleRuleSelect(Sender: TObject);
    procedure HandleRuleDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure HandleAddRule(Sender: TObject);
    procedure HandleDelRule(Sender: TObject);
    procedure HandleMoveUp(Sender: TObject);
    procedure HandleMoveDown(Sender: TObject);

    procedure HandleEditorChange(Sender: TObject);
    procedure HandleColorClick(Sender: TObject);
    procedure HandleClearColorClick(Sender: TObject);
    procedure HandleCloseClick(Sender: TObject);
  public
    constructor CreateManager(AOwner: TComponent; ASettings: TZSettings; const APalette: TZThemePalette);
  end;

function ShowHighlightManager(AOwner: TComponent; ASettings: TZSettings; const APalette: TZThemePalette): Boolean;

implementation

function ShowHighlightManager(AOwner: TComponent; ASettings: TZSettings; const APalette: TZThemePalette): Boolean;
var
  Frm: THighlightManagerForm;
begin
  Frm := THighlightManagerForm.CreateManager(AOwner, ASettings, APalette);
  try
    Frm.ShowModal;
    ASettings.Save;
    Result := True;
  finally
    Frm.Free;
  end;
end;

{ THighlightManagerForm }

constructor THighlightManagerForm.CreateManager(AOwner: TComponent; ASettings: TZSettings;
  const APalette: TZThemePalette);
begin
  inherited CreateNew(AOwner);
  FSettings := ASettings;
  FPalette := APalette;
  Caption := 'ZTail - Perfis e Regras de Destaque';
  Width := 860;
  Height := 580;
  Position := poOwnerFormCenter;
  BorderStyle := bsSizeable;
  Constraints.MinWidth := 760;
  Constraints.MinHeight := 500;
  Font.Name := PickUIFontName;
  Font.Size := 9;

  BuildUI;
  ApplyTheme;
  PopulateProfiles;
end;

procedure THighlightManagerForm.BuildUI;
var
  Lbl: TLabel;
  Y: Integer;

  function MakeLabel(AParent: TWinControl; const ACaption: string; X, YPos: Integer; Bold: Boolean = False): TLabel;
  begin
    Result := TLabel.Create(AParent);
    Result.Parent := AParent;
    Result.Left := X;
    Result.Top := YPos;
    Result.Caption := ACaption;
    Result.Font.Name := PickUIFontName;
    Result.Font.Size := 9;
    if Bold then Result.Font.Style := [fsBold];
  end;

  function MakeColorSwatch(AParent: TWinControl; X, YPos, ATag: Integer): TPanel;
  begin
    Result := TPanel.Create(AParent);
    Result.Parent := AParent;
    Result.SetBounds(X, YPos, 74, 26);
    Result.BevelOuter := bvNone;
    Result.ParentBackground := False;
    Result.Cursor := crHandPoint;
    Result.Tag := ATag;
    Result.Caption := 'Escolher';
    Result.OnClick := HandleColorClick;
  end;
begin
  // Top bar: Profile picker & actions
  FTopBar := TPanel.Create(Self);
  FTopBar.Parent := Self;
  FTopBar.Align := alTop;
  FTopBar.Height := 48;
  FTopBar.BevelOuter := bvNone;
  FTopBar.Caption := '';

  MakeLabel(FTopBar, 'Perfil:', 14, 16, True);

  FCmbProfile := TComboBox.Create(FTopBar);
  FCmbProfile.Parent := FTopBar;
  FCmbProfile.Style := csDropDownList;
  FCmbProfile.SetBounds(58, 12, 210, 24);
  FCmbProfile.OnChange := HandleProfileChange;

  FBtnNewProf := TZFlatButton.Create(FTopBar);
  FBtnNewProf.Parent := FTopBar;
  FBtnNewProf.Caption := '+ Novo';
  FBtnNewProf.SetBounds(278, 10, 66, 28);
  FBtnNewProf.OnClick := HandleNewProfile;

  FBtnDupProf := TZFlatButton.Create(FTopBar);
  FBtnDupProf.Parent := FTopBar;
  FBtnDupProf.Caption := 'Duplicar';
  FBtnDupProf.SetBounds(350, 10, 70, 28);
  FBtnDupProf.OnClick := HandleDupProfile;

  FBtnRenProf := TZFlatButton.Create(FTopBar);
  FBtnRenProf.Parent := FTopBar;
  FBtnRenProf.Caption := 'Renomear';
  FBtnRenProf.SetBounds(426, 10, 78, 28);
  FBtnRenProf.OnClick := HandleRenProfile;

  FBtnDelProf := TZFlatButton.Create(FTopBar);
  FBtnDelProf.Parent := FTopBar;
  FBtnDelProf.Caption := 'Excluir';
  FBtnDelProf.SetBounds(510, 10, 62, 28);
  FBtnDelProf.OnClick := HandleDelProfile;

  FBtnImport := TZFlatButton.Create(FTopBar);
  FBtnImport.Parent := FTopBar;
  FBtnImport.Caption := 'Importar JSON';
  FBtnImport.SetBounds(610, 10, 106, 28);
  FBtnImport.OnClick := HandleImportProfile;

  FBtnExport := TZFlatButton.Create(FTopBar);
  FBtnExport.Parent := FTopBar;
  FBtnExport.Caption := 'Exportar JSON';
  FBtnExport.SetBounds(722, 10, 106, 28);
  FBtnExport.OnClick := HandleExportProfile;

  // Bottom bar
  FBottomBar := TPanel.Create(Self);
  FBottomBar.Parent := Self;
  FBottomBar.Align := alBottom;
  FBottomBar.Height := 48;
  FBottomBar.BevelOuter := bvNone;
  FBottomBar.Caption := '';

  Lbl := MakeLabel(FBottomBar, 'As regras sao avaliadas de cima para baixo (a primeira que bater tem prioridade).', 14, 16);
  Lbl.Font.Size := 8;

  FBtnClose := TZFlatButton.Create(FBottomBar);
  FBtnClose.Parent := FBottomBar;
  FBtnClose.ButtonStyle := bsAccent;
  FBtnClose.Caption := 'Aplicar e Fechar';
  FBtnClose.Width := 130;
  FBtnClose.Height := 30;
  FBtnClose.Anchors := [akRight, akTop];
  FBtnClose.Left := Width - 160;
  FBtnClose.Top := 9;
  FBtnClose.OnClick := HandleCloseClick;

  // Left panel: Rules list
  FLeftPanel := TPanel.Create(Self);
  FLeftPanel.Parent := Self;
  FLeftPanel.Align := alLeft;
  FLeftPanel.Width := 340;
  FLeftPanel.BevelOuter := bvNone;
  FLeftPanel.Caption := '';

  MakeLabel(FLeftPanel, 'Regras do Perfil', 14, 10, True);

  FBtnAddRule := TZFlatButton.Create(FLeftPanel);
  FBtnAddRule.Parent := FLeftPanel;
  FBtnAddRule.ButtonStyle := bsAccent;
  FBtnAddRule.Caption := '+ Regra';
  FBtnAddRule.SetBounds(14, 34, 76, 26);
  FBtnAddRule.OnClick := HandleAddRule;

  FBtnDelRule := TZFlatButton.Create(FLeftPanel);
  FBtnDelRule.Parent := FLeftPanel;
  FBtnDelRule.Caption := 'Remover';
  FBtnDelRule.SetBounds(96, 34, 72, 26);
  FBtnDelRule.OnClick := HandleDelRule;

  FBtnMoveUp := TZFlatButton.Create(FLeftPanel);
  FBtnMoveUp.Parent := FLeftPanel;
  FBtnMoveUp.Caption := 'Subir';
  FBtnMoveUp.SetBounds(196, 34, 60, 26);
  FBtnMoveUp.OnClick := HandleMoveUp;

  FBtnMoveDown := TZFlatButton.Create(FLeftPanel);
  FBtnMoveDown.Parent := FLeftPanel;
  FBtnMoveDown.Caption := 'Descer';
  FBtnMoveDown.SetBounds(262, 34, 64, 26);
  FBtnMoveDown.OnClick := HandleMoveDown;

  FLstRules := TListBox.Create(FLeftPanel);
  FLstRules.Parent := FLeftPanel;
  FLstRules.Style := lbOwnerDrawFixed;
  FLstRules.ItemHeight := 40;
  FLstRules.BorderStyle := bsNone;
  FLstRules.Anchors := [akLeft, akTop, akRight, akBottom];
  FLstRules.SetBounds(14, 68, 312, 380);
  FLstRules.OnClick := HandleRuleSelect;
  FLstRules.OnDrawItem := HandleRuleDrawItem;

  // Right panel: Selected rule editor
  FRightPanel := TPanel.Create(Self);
  FRightPanel.Parent := Self;
  FRightPanel.Align := alClient;
  FRightPanel.BevelOuter := bvNone;
  FRightPanel.Caption := '';

  Y := 14;
  MakeLabel(FRightPanel, 'Editar Regra Selecionada', 18, Y, True);
  Inc(Y, 28);

  MakeLabel(FRightPanel, 'Nome da Regra:', 18, Y);
  FEdtName := TEdit.Create(FRightPanel);
  FEdtName.Parent := FRightPanel;
  FEdtName.SetBounds(18, Y + 18, 440, 24);
  FEdtName.Anchors := [akLeft, akTop, akRight];
  FEdtName.OnChange := HandleEditorChange;
  Inc(Y, 52);

  MakeLabel(FRightPanel, 'Padrao (Texto ou Expressao Regular):', 18, Y);
  FEdtPattern := TEdit.Create(FRightPanel);
  FEdtPattern.Parent := FRightPanel;
  FEdtPattern.Font.Name := PickMonoFontName;
  FEdtPattern.SetBounds(18, Y + 18, 440, 24);
  FEdtPattern.Anchors := [akLeft, akTop, akRight];
  FEdtPattern.OnChange := HandleEditorChange;
  Inc(Y, 54);

  FChkEnabled := TCheckBox.Create(FRightPanel);
  FChkEnabled.Parent := FRightPanel;
  FChkEnabled.Caption := 'Regra Ativa';
  FChkEnabled.SetBounds(18, Y, 110, 22);
  FChkEnabled.OnClick := HandleEditorChange;

  FChkRegex := TCheckBox.Create(FRightPanel);
  FChkRegex.Parent := FRightPanel;
  FChkRegex.Caption := 'Usar Regex (.*)';
  FChkRegex.SetBounds(140, Y, 130, 22);
  FChkRegex.OnClick := HandleEditorChange;

  FChkCase := TCheckBox.Create(FRightPanel);
  FChkCase.Parent := FRightPanel;
  FChkCase.Caption := 'Maiusculas/Minusculas';
  FChkCase.SetBounds(280, Y, 175, 22);
  FChkCase.OnClick := HandleEditorChange;
  Inc(Y, 28);

  FChkWholeLine := TCheckBox.Create(FRightPanel);
  FChkWholeLine.Parent := FRightPanel;
  FChkWholeLine.Caption := 'Destacar Linha Inteira';
  FChkWholeLine.SetBounds(18, Y, 160, 22);
  FChkWholeLine.OnClick := HandleEditorChange;

  FChkBold := TCheckBox.Create(FRightPanel);
  FChkBold.Parent := FRightPanel;
  FChkBold.Caption := 'Negrito';
  FChkBold.SetBounds(190, Y, 80, 22);
  FChkBold.OnClick := HandleEditorChange;

  FChkItalic := TCheckBox.Create(FRightPanel);
  FChkItalic.Parent := FRightPanel;
  FChkItalic.Caption := 'Italico';
  FChkItalic.SetBounds(280, Y, 80, 22);
  FChkItalic.OnClick := HandleEditorChange;
  Inc(Y, 28);

  FChkErrorAlert := TCheckBox.Create(FRightPanel);
  FChkErrorAlert.Parent := FRightPanel;
  FChkErrorAlert.Caption := 'Sinalizar alerta vermelho na aba em segundo plano';
  FChkErrorAlert.SetBounds(18, Y, 360, 22);
  FChkErrorAlert.OnClick := HandleEditorChange;
  Inc(Y, 36);

  // Colors section
  MakeLabel(FRightPanel, 'Cores no Tema Escuro (Dark):', 18, Y, True);
  Inc(Y, 22);
  MakeLabel(FRightPanel, 'Fundo:', 18, Y + 5);
  FPnlDarkBg := MakeColorSwatch(FRightPanel, 66, Y, 1);
  FBtnClrDarkBg := TZFlatButton.Create(FRightPanel);
  FBtnClrDarkBg.Parent := FRightPanel;
  FBtnClrDarkBg.Caption := 'X';
  FBtnClrDarkBg.Tag := 1;
  FBtnClrDarkBg.SetBounds(144, Y, 26, 26);
  FBtnClrDarkBg.OnClick := HandleClearColorClick;

  MakeLabel(FRightPanel, 'Texto:', 195, Y + 5);
  FPnlDarkFg := MakeColorSwatch(FRightPanel, 240, Y, 2);
  FBtnClrDarkFg := TZFlatButton.Create(FRightPanel);
  FBtnClrDarkFg.Parent := FRightPanel;
  FBtnClrDarkFg.Caption := 'X';
  FBtnClrDarkFg.Tag := 2;
  FBtnClrDarkFg.SetBounds(318, Y, 26, 26);
  FBtnClrDarkFg.OnClick := HandleClearColorClick;
  Inc(Y, 40);

  MakeLabel(FRightPanel, 'Cores no Tema Claro (Light):', 18, Y, True);
  Inc(Y, 22);
  MakeLabel(FRightPanel, 'Fundo:', 18, Y + 5);
  FPnlLightBg := MakeColorSwatch(FRightPanel, 66, Y, 3);
  FBtnClrLightBg := TZFlatButton.Create(FRightPanel);
  FBtnClrLightBg.Parent := FRightPanel;
  FBtnClrLightBg.Caption := 'X';
  FBtnClrLightBg.Tag := 3;
  FBtnClrLightBg.SetBounds(144, Y, 26, 26);
  FBtnClrLightBg.OnClick := HandleClearColorClick;

  MakeLabel(FRightPanel, 'Texto:', 195, Y + 5);
  FPnlLightFg := MakeColorSwatch(FRightPanel, 240, Y, 4);
  FBtnClrLightFg := TZFlatButton.Create(FRightPanel);
  FBtnClrLightFg.Parent := FRightPanel;
  FBtnClrLightFg.Caption := 'X';
  FBtnClrLightFg.Tag := 4;
  FBtnClrLightFg.SetBounds(318, Y, 26, 26);
  FBtnClrLightFg.OnClick := HandleClearColorClick;
  Inc(Y, 44);

  MakeLabel(FRightPanel, 'Pre-visualizacao:', 18, Y, True);
  FPreviewPanel := TPanel.Create(FRightPanel);
  FPreviewPanel.Parent := FRightPanel;
  FPreviewPanel.BevelOuter := bvNone;
  FPreviewPanel.ParentBackground := False;
  FPreviewPanel.Alignment := taLeftJustify;
  FPreviewPanel.Font.Name := PickMonoFontName;
  FPreviewPanel.Font.Size := 10;
  FPreviewPanel.Anchors := [akLeft, akTop, akRight];
  FPreviewPanel.SetBounds(18, Y + 22, 440, 34);
end;

procedure THighlightManagerForm.ApplyTheme;
var
  I: Integer;
  procedure StyleChildren(ParentCtrl: TWinControl);
  var J: Integer; C: TControl;
  begin
    for J := 0 to ParentCtrl.ControlCount - 1 do
    begin
      C := ParentCtrl.Controls[J];
      if C is TLabel then
        TLabel(C).Font.Color := FPalette.TextPrimary
      else if C is TCheckBox then
        TCheckBox(C).Font.Color := FPalette.TextPrimary
      else if C is TEdit then
      begin
        TEdit(C).Color := FPalette.InputBg;
        TEdit(C).Font.Color := FPalette.TextPrimary;
      end
      else if C is TZFlatButton then
        TZFlatButton(C).ApplyPalette(FPalette);
    end;
  end;
begin
  ApplyWindowTitleBarTheme(Handle, FPalette.Mode = tmDark);
  Color := FPalette.AppBg;
  FTopBar.Color := FPalette.ToolbarBg;
  FBottomBar.Color := FPalette.ToolbarBg;
  FLeftPanel.Color := FPalette.PanelBg;
  FRightPanel.Color := FPalette.AppBg;
  FLstRules.Color := FPalette.InputBg;
  FCmbProfile.Color := FPalette.InputBg;
  FCmbProfile.Font.Color := FPalette.TextPrimary;

  StyleChildren(FTopBar);
  StyleChildren(FBottomBar);
  StyleChildren(FLeftPanel);
  StyleChildren(FRightPanel);
  for I := 0 to ControlCount - 1 do
    if Controls[I] is TZFlatButton then
      TZFlatButton(Controls[I]).ApplyPalette(FPalette);
end;

procedure THighlightManagerForm.PopulateProfiles;
var
  I, SelIdx: Integer;
begin
  FCmbProfile.Items.BeginUpdate;
  try
    FCmbProfile.Items.Clear;
    SelIdx := 0;
    for I := 0 to FSettings.Profiles.Count - 1 do
    begin
      FCmbProfile.Items.Add(FSettings.Profiles[I].Name);
      if SameText(FSettings.Profiles[I].Name, FSettings.ActiveProfileName) then
        SelIdx := I;
    end;
    if FCmbProfile.Items.Count > 0 then
    begin
      FCmbProfile.ItemIndex := SelIdx;
      FCurrentProfile := FSettings.Profiles[SelIdx];
    end
    else
      FCurrentProfile := nil;
  finally
    FCmbProfile.Items.EndUpdate;
  end;
  PopulateRules;
end;

procedure THighlightManagerForm.PopulateRules;
var
  I, PrevIdx: Integer;
begin
  PrevIdx := FLstRules.ItemIndex;
  FLstRules.Items.BeginUpdate;
  try
    FLstRules.Items.Clear;
    if FCurrentProfile <> nil then
      for I := 0 to FCurrentProfile.Rules.Count - 1 do
        FLstRules.Items.Add(FCurrentProfile.Rules[I].Name);
  finally
    FLstRules.Items.EndUpdate;
  end;
  if FLstRules.Items.Count > 0 then
    FLstRules.ItemIndex := EnsureRange(PrevIdx, 0, FLstRules.Items.Count - 1)
  else
    FLstRules.ItemIndex := -1;
  LoadSelectedRuleToEditor;
end;

function THighlightManagerForm.SelectedRule: THighlightRule;
begin
  if (FCurrentProfile <> nil) and (FLstRules.ItemIndex >= 0) and
     (FLstRules.ItemIndex < FCurrentProfile.Rules.Count) then
    Result := FCurrentProfile.Rules[FLstRules.ItemIndex]
  else
    Result := nil;
end;

procedure THighlightManagerForm.LoadSelectedRuleToEditor;
var
  R: THighlightRule;
  HasRule: Boolean;
begin
  FLoadingUI := True;
  try
    R := SelectedRule;
    HasRule := R <> nil;
    FEdtName.Enabled := HasRule;
    FEdtPattern.Enabled := HasRule;
    FChkEnabled.Enabled := HasRule;
    FChkRegex.Enabled := HasRule;
    FChkCase.Enabled := HasRule;
    FChkWholeLine.Enabled := HasRule;
    FChkBold.Enabled := HasRule;
    FChkItalic.Enabled := HasRule;
    FChkErrorAlert.Enabled := HasRule;

    if HasRule then
    begin
      FEdtName.Text := R.Name;
      FEdtPattern.Text := R.Pattern;
      FChkEnabled.Checked := R.Enabled;
      FChkRegex.Checked := R.IsRegex;
      FChkCase.Checked := R.CaseSensitive;
      FChkWholeLine.Checked := R.MatchWholeLine;
      FChkBold.Checked := R.Bold;
      FChkItalic.Checked := R.Italic;
      FChkErrorAlert.Checked := R.IsErrorAlert;
    end
    else
    begin
      FEdtName.Text := '';
      FEdtPattern.Text := '';
      FChkEnabled.Checked := False;
      FChkRegex.Checked := False;
      FChkCase.Checked := False;
      FChkWholeLine.Checked := True;
      FChkBold.Checked := False;
      FChkItalic.Checked := False;
      FChkErrorAlert.Checked := False;
    end;
    UpdateColorSwatches;
    UpdatePreview;
  finally
    FLoadingUI := False;
  end;
end;

procedure THighlightManagerForm.SaveEditorToSelectedRule;
var
  R: THighlightRule;
begin
  if FLoadingUI then Exit;
  R := SelectedRule;
  if R = nil then Exit;
  R.Name := FEdtName.Text;
  R.Pattern := FEdtPattern.Text;
  R.Enabled := FChkEnabled.Checked;
  R.IsRegex := FChkRegex.Checked;
  R.CaseSensitive := FChkCase.Checked;
  R.MatchWholeLine := FChkWholeLine.Checked;
  R.Bold := FChkBold.Checked;
  R.Italic := FChkItalic.Checked;
  R.IsErrorAlert := FChkErrorAlert.Checked;
  R.Recompile;
  FLstRules.Invalidate;
  UpdatePreview;
end;

procedure THighlightManagerForm.UpdateColorSwatches;
var
  R: THighlightRule;
  procedure SetSwatch(P: TPanel; Col: TColor);
  begin
    if Col = clNone then
    begin
      P.Color := FPalette.ButtonBg;
      P.Font.Color := FPalette.TextMuted;
      P.Caption := '(Padrao)';
    end
    else
    begin
      P.Color := Col;
      P.Font.Color := IfThen((GetRValue(ColorToRGB(Col)) * 299 + GetGValue(ColorToRGB(Col)) * 587 + GetBValue(ColorToRGB(Col)) * 114) div 1000 > 130, clBlack, clWhite);
      P.Caption := ColorToHex(Col);
    end;
  end;
begin
  R := SelectedRule;
  if R = nil then
  begin
    SetSwatch(FPnlDarkBg, clNone);
    SetSwatch(FPnlDarkFg, clNone);
    SetSwatch(FPnlLightBg, clNone);
    SetSwatch(FPnlLightFg, clNone);
  end
  else
  begin
    SetSwatch(FPnlDarkBg, R.BgColorDark);
    SetSwatch(FPnlDarkFg, R.FgColorDark);
    SetSwatch(FPnlLightBg, R.BgColorLight);
    SetSwatch(FPnlLightFg, R.FgColorLight);
  end;
end;

procedure THighlightManagerForm.UpdatePreview;
var
  R: THighlightRule;
  BgCol, FgCol: TColor;
begin
  R := SelectedRule;
  if R = nil then
  begin
    FPreviewPanel.Color := FPalette.LogBg;
    FPreviewPanel.Font.Color := FPalette.LogText;
    FPreviewPanel.Caption := '  Selecione ou crie uma regra para visualizar';
    Exit;
  end;

  if FPalette.Mode = tmDark then
  begin
    BgCol := R.BgColorDark;
    FgCol := R.FgColorDark;
  end
  else
  begin
    BgCol := R.BgColorLight;
    FgCol := R.FgColorLight;
  end;

  if BgCol = clNone then BgCol := FPalette.LogBg;
  if FgCol = clNone then FgCol := FPalette.LogText;

  FPreviewPanel.Color := BgCol;
  FPreviewPanel.Font.Color := FgCol;
  FPreviewPanel.Font.Style := [];
  if R.Bold then FPreviewPanel.Font.Style := FPreviewPanel.Font.Style + [fsBold];
  if R.Italic then FPreviewPanel.Font.Style := FPreviewPanel.Font.Style + [fsItalic];
  FPreviewPanel.Caption := '  2026-12-18 16:25:01 [' + UpperCase(R.Name) + '] Exemplo de linha destacada';
end;

procedure THighlightManagerForm.HandleProfileChange(Sender: TObject);
begin
  if (FCmbProfile.ItemIndex >= 0) and (FCmbProfile.ItemIndex < FSettings.Profiles.Count) then
  begin
    FCurrentProfile := FSettings.Profiles[FCmbProfile.ItemIndex];
    FSettings.ActiveProfileName := FCurrentProfile.Name;
    PopulateRules;
  end;
end;

procedure THighlightManagerForm.HandleNewProfile(Sender: TObject);
var
  NewName: string;
  P: THighlightProfile;
begin
  NewName := 'Novo Perfil';
  if not InputQuery('Novo Perfil de Destaque', 'Nome do perfil:', NewName) then Exit;
  NewName := Trim(NewName);
  if NewName = '' then Exit;
  P := THighlightProfile.Create(NewName);
  FSettings.Profiles.Add(P);
  FSettings.ActiveProfileName := P.Name;
  PopulateProfiles;
end;

procedure THighlightManagerForm.HandleDupProfile(Sender: TObject);
var
  CloneP: THighlightProfile;
begin
  if FCurrentProfile = nil then Exit;
  CloneP := FCurrentProfile.Clone;
  CloneP.Name := FCurrentProfile.Name + ' (Copia)';
  FSettings.Profiles.Add(CloneP);
  FSettings.ActiveProfileName := CloneP.Name;
  PopulateProfiles;
end;

procedure THighlightManagerForm.HandleRenProfile(Sender: TObject);
var
  NewName: string;
begin
  if FCurrentProfile = nil then Exit;
  NewName := FCurrentProfile.Name;
  if not InputQuery('Renomear Perfil', 'Novo nome:', NewName) then Exit;
  NewName := Trim(NewName);
  if NewName = '' then Exit;
  FCurrentProfile.Name := NewName;
  FSettings.ActiveProfileName := NewName;
  PopulateProfiles;
end;

procedure THighlightManagerForm.HandleDelProfile(Sender: TObject);
var
  Idx: Integer;
begin
  if (FCurrentProfile = nil) or (FSettings.Profiles.Count <= 1) then
  begin
    ShowMessage('E necessario manter pelo menos um perfil de destaque.');
    Exit;
  end;
  Idx := FSettings.Profiles.IndexOf(FCurrentProfile);
  if Idx >= 0 then
  begin
    FSettings.Profiles.Delete(Idx);
    FSettings.ActiveProfileName := FSettings.Profiles[0].Name;
    PopulateProfiles;
  end;
end;

procedure THighlightManagerForm.HandleImportProfile(Sender: TObject);
var
  Dlg: TOpenDialog;
  P: THighlightProfile;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Filter := 'Perfil ZTail (*.json)|*.json|Todos os arquivos (*.*)|*.*';
    if Dlg.Execute then
    begin
      P := FSettings.ImportProfileFromFile(Dlg.FileName);
      if P <> nil then
      begin
        FSettings.ActiveProfileName := P.Name;
        PopulateProfiles;
      end;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure THighlightManagerForm.HandleExportProfile(Sender: TObject);
var
  Dlg: TSaveDialog;
begin
  if FCurrentProfile = nil then Exit;
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Filter := 'Perfil ZTail (*.json)|*.json';
    Dlg.DefaultExt := 'json';
    Dlg.FileName := FCurrentProfile.Name + '.json';
    if Dlg.Execute then
      FSettings.ExportProfileToFile(FCurrentProfile, Dlg.FileName);
  finally
    Dlg.Free;
  end;
end;

procedure THighlightManagerForm.HandleRuleSelect(Sender: TObject);
begin
  LoadSelectedRuleToEditor;
end;

procedure THighlightManagerForm.HandleRuleDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
var
  C: TCanvas;
  R: THighlightRule;
  BgCol, FgCol: TColor;
  TitleR, PatR: TRect;
  StatusMark: string;
begin
  C := FLstRules.Canvas;
  if (FCurrentProfile = nil) or (Index < 0) or (Index >= FCurrentProfile.Rules.Count) then
    Exit;

  R := FCurrentProfile.Rules[Index];
  if FPalette.Mode = tmDark then
  begin
    BgCol := R.BgColorDark;
    FgCol := R.FgColorDark;
  end
  else
  begin
    BgCol := R.BgColorLight;
    FgCol := R.FgColorLight;
  end;

  if BgCol = clNone then BgCol := FPalette.InputBg;
  if FgCol = clNone then FgCol := FPalette.TextPrimary;

  C.Brush.Style := bsSolid;
  if odSelected in State then
    C.Brush.Color := BlendColor(BgCol, FPalette.Accent, 0.25)
  else
    C.Brush.Color := BgCol;
  C.FillRect(Rect);

  if odSelected in State then
  begin
    C.Brush.Color := FPalette.Accent;
    C.FillRect(System.Types.Rect(Rect.Left, Rect.Top, Rect.Left + 4, Rect.Bottom));
  end;

  C.Brush.Style := bsClear;
  C.Font.Name := PickUIFontName;
  C.Font.Size := 9;
  C.Font.Color := IfThen(R.Enabled, FgCol, FPalette.TextMuted);
  if R.Bold then C.Font.Style := [fsBold] else C.Font.Style := [];
  if R.Enabled then StatusMark := '[ON] ' else StatusMark := '[OFF] ';

  TitleR := System.Types.Rect(Rect.Left + 10, Rect.Top + 4, Rect.Right - 8, Rect.Top + 20);
  DrawText(C.Handle, PChar(StatusMark + R.Name), -1, TitleR, DT_LEFT or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);

  C.Font.Name := PickMonoFontName;
  C.Font.Size := 8;
  C.Font.Style := [];
  C.Font.Color := FPalette.TextSecondary;
  PatR := System.Types.Rect(Rect.Left + 10, Rect.Top + 21, Rect.Right - 8, Rect.Bottom - 2);
  DrawText(C.Handle, PChar(R.Pattern), -1, PatR, DT_LEFT or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);

  C.Pen.Color := FPalette.BorderSubtle;
  C.MoveTo(Rect.Left, Rect.Bottom - 1);
  C.LineTo(Rect.Right, Rect.Bottom - 1);
end;

procedure THighlightManagerForm.HandleAddRule(Sender: TObject);
var
  R: THighlightRule;
begin
  if FCurrentProfile = nil then Exit;
  R := THighlightRule.Create;
  R.Name := 'Nova Regra';
  R.Pattern := 'PALAVRA';
  R.BgColorDark := HexToColor('#1E293B');
  R.FgColorDark := HexToColor('#38BDF8');
  R.BgColorLight := HexToColor('#E0F2FE');
  R.FgColorLight := HexToColor('#0369A1');
  FCurrentProfile.Rules.Add(R);
  PopulateRules;
  FLstRules.ItemIndex := FCurrentProfile.Rules.Count - 1;
  LoadSelectedRuleToEditor;
  FEdtName.SetFocus;
  FEdtName.SelectAll;
end;

procedure THighlightManagerForm.HandleDelRule(Sender: TObject);
var
  Idx: Integer;
begin
  if FCurrentProfile = nil then Exit;
  Idx := FLstRules.ItemIndex;
  if (Idx < 0) or (Idx >= FCurrentProfile.Rules.Count) then Exit;
  FCurrentProfile.Rules.Delete(Idx);
  PopulateRules;
end;

procedure THighlightManagerForm.HandleMoveUp(Sender: TObject);
var
  Idx: Integer;
begin
  if FCurrentProfile = nil then Exit;
  Idx := FLstRules.ItemIndex;
  if Idx <= 0 then Exit;
  FCurrentProfile.Rules.Exchange(Idx, Idx - 1);
  PopulateRules;
  FLstRules.ItemIndex := Idx - 1;
  LoadSelectedRuleToEditor;
end;

procedure THighlightManagerForm.HandleMoveDown(Sender: TObject);
var
  Idx: Integer;
begin
  if FCurrentProfile = nil then Exit;
  Idx := FLstRules.ItemIndex;
  if (Idx < 0) or (Idx >= FCurrentProfile.Rules.Count - 1) then Exit;
  FCurrentProfile.Rules.Exchange(Idx, Idx + 1);
  PopulateRules;
  FLstRules.ItemIndex := Idx + 1;
  LoadSelectedRuleToEditor;
end;

procedure THighlightManagerForm.HandleEditorChange(Sender: TObject);
begin
  SaveEditorToSelectedRule;
end;

procedure THighlightManagerForm.HandleColorClick(Sender: TObject);
var
  R: THighlightRule;
  Dlg: TColorDialog;
  CurCol: TColor;
begin
  R := SelectedRule;
  if R = nil then Exit;
  case TComponent(Sender).Tag of
    1: CurCol := R.BgColorDark;
    2: CurCol := R.FgColorDark;
    3: CurCol := R.BgColorLight;
    4: CurCol := R.FgColorLight;
  else
    CurCol := clNone;
  end;

  Dlg := TColorDialog.Create(Self);
  try
    Dlg.Options := [cdFullOpen];
    if CurCol <> clNone then Dlg.Color := CurCol;
    if Dlg.Execute then
    begin
      case TComponent(Sender).Tag of
        1: R.BgColorDark := Dlg.Color;
        2: R.FgColorDark := Dlg.Color;
        3: R.BgColorLight := Dlg.Color;
        4: R.FgColorLight := Dlg.Color;
      end;
      UpdateColorSwatches;
      UpdatePreview;
      FLstRules.Invalidate;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure THighlightManagerForm.HandleClearColorClick(Sender: TObject);
var
  R: THighlightRule;
begin
  R := SelectedRule;
  if R = nil then Exit;
  case TComponent(Sender).Tag of
    1: R.BgColorDark := clNone;
    2: R.FgColorDark := clNone;
    3: R.BgColorLight := clNone;
    4: R.FgColorLight := clNone;
  end;
  UpdateColorSwatches;
  UpdatePreview;
  FLstRules.Invalidate;
end;

procedure THighlightManagerForm.HandleCloseClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

end.
