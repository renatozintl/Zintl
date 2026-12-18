unit ZTail.MainForm;

interface

uses
  Winapi.Windows,
  Winapi.Messages,
  Winapi.ShellAPI,
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Math,
  System.UITypes,
  System.RegularExpressions,
  System.IOUtils,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.StdCtrls,
  Vcl.Graphics,
  Vcl.Dialogs,
  Vcl.Menus,
  Vcl.Clipbrd,
  ZTail.Theme,
  ZTail.Icons,
  ZTail.Settings,
  ZTail.LogEngine,
  ZTail.Controls,
  ZTail.LogPane,
  ZTail.Inspector,
  ZTail.HighlightDlg,
  ZTail.EventLogDlg;

type
  TZSplitMode = (smNone, smVertical, smHorizontal);

  TZMainForm = class(TForm)
  private
    FSettings: TZSettings;
    FPalette: TZThemePalette;
    FSplitMode: TZSplitMode;
    FActivePane: TZLogPane;
    FSyncingBars: Boolean;

    // Header / Primary Toolbar
    FToolbar: TPanel;
    FToolbarAccentLine: TPanel;
    FBrandBadge: TZBrandBadge;
    FBtnOpen: TZFlatButton;
    FBtnRecent: TZFlatButton;
    FBtnEventLog: TZFlatButton;
    FBtnFollow: TZFlatButton;
    FBtnPause: TZFlatButton;
    FBtnSplit: TZFlatButton;
    FBtnHighlights: TZFlatButton;
    FBtnEncoding: TZFlatButton;
    FBtnInspector: TZFlatButton;
    FBtnExport: TZFlatButton;
    FBtnClear: TZFlatButton;
    FBtnTheme: TZFlatButton;
    FBtnAbout: TZFlatButton;

    // Filter & Search Bar
    FFilterBar: TPanel;
    FLblFilter: TLabel;
    FEdtFilter: TZInputBox;
    FBtnFilterRegex: TZFlatButton;
    FBtnFilterCase: TZFlatButton;
    FBtnFilterExclude: TZFlatButton;
    FBtnFilterBookmarks: TZFlatButton;
    FBtnFilterClear: TZFlatButton;
    FLblFilterCount: TLabel;

    FLblSearch: TLabel;
    FEdtSearch: TZInputBox;
    FBtnSearchRegex: TZFlatButton;
    FBtnSearchCase: TZFlatButton;
    FBtnSearchPrev: TZFlatButton;
    FBtnSearchNext: TZFlatButton;
    FBtnSearchClear: TZFlatButton;
    FLblSearchCount: TLabel;

    // Main Workspace
    FWorkArea: TPanel;
    FPane1: TZLogPane;
    FSplitSplitter: TSplitter;
    FPane2: TZLogPane;

    // Bottom Inspector Drawer
    FInspectorSplitter: TSplitter;
    FInspector: TZInspectorPanel;

    // Status Bar
    FStatusBar: TPanel;
    FLblStatusBrand: TLabel;
    FLblStatusFile: TLabel;
    FLblStatusSize: TLabel;
    FLblStatusLines: TLabel;
    FLblStatusBookmarks: TLabel;
    FLblStatusEncoding: TLabel;
    FLblStatusTail: TLabel;

    // Popups & Timers
    FRecentMenu: TPopupMenu;
    FProfileMenu: TPopupMenu;
    FEncodingMenu: TPopupMenu;
    FExportMenu: TPopupMenu;
    FPollTimer: TTimer;
    FFilterDebounce: TTimer;
    FSearchDebounce: TTimer;

    procedure BuildUI;
    procedure BuildMenus;
    procedure LayoutTopBars;
    procedure LayoutStatusBar;
    procedure ApplyTheme;
    procedure ApplySplitMode(Mode: TZSplitMode);
    procedure ApplyInspectorVisible(VisibleState: Boolean);
    procedure SetActivePane(Pane: TZLogPane);
    procedure SyncToolbarAndFilterBar;
    procedure UpdateStatusBar;
    procedure UpdateInspectorForActivePane;
    procedure OpenFilesWithDialog(TargetPane: TZLogPane);
    procedure OpenFileInPane(TargetPane: TZLogPane; const FilePath: string);

    // Event handlers
    procedure HandleFormResize(Sender: TObject);
    procedure HandleFormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure HandleFormClose(Sender: TObject; var Action: TCloseAction);
    procedure HandlePollTimer(Sender: TObject);
    procedure HandleFilterDebounce(Sender: TObject);
    procedure HandleSearchDebounce(Sender: TObject);

    procedure HandleOpenClick(Sender: TObject);
    procedure HandleRecentClick(Sender: TObject);
    procedure HandleRecentItemClick(Sender: TObject);
    procedure HandleEventLogClick(Sender: TObject);
    procedure HandleFollowClick(Sender: TObject);
    procedure HandlePauseClick(Sender: TObject);
    procedure HandleSplitClick(Sender: TObject);
    procedure HandleHighlightsClick(Sender: TObject);
    procedure HandleProfileItemClick(Sender: TObject);
    procedure HandleManageHighlightsClick(Sender: TObject);
    procedure HandleEncodingClick(Sender: TObject);
    procedure HandleEncodingItemClick(Sender: TObject);
    procedure HandleInspectorToggleClick(Sender: TObject);
    procedure HandleExportClick(Sender: TObject);
    procedure HandleExportToFileClick(Sender: TObject);
    procedure HandleCopyAllVisibleClick(Sender: TObject);
    procedure HandleClearClick(Sender: TObject);
    procedure HandleThemeToggleClick(Sender: TObject);
    procedure HandleAboutClick(Sender: TObject);
    procedure HandleAboutCloseBtnClick(Sender: TObject);

    procedure HandleFilterInputChange(Sender: TObject);
    procedure HandleFilterOptionToggle(Sender: TObject);
    procedure HandleFilterClear(Sender: TObject);
    procedure HandleFilterEscape(Sender: TObject);
    procedure HandleSearchInputChange(Sender: TObject);
    procedure HandleSearchOptionToggle(Sender: TObject);
    procedure HandleSearchNext(Sender: TObject);
    procedure HandleSearchPrev(Sender: TObject);
    procedure HandleSearchClear(Sender: TObject);
    procedure HandleSearchEscape(Sender: TObject);

    procedure HandlePaneActivated(Sender: TObject);
    procedure HandlePaneStateChanged(Sender: TObject);
    procedure HandlePaneOpenRequested(Sender: TObject);
    procedure HandlePaneSendToSplit(Sender: TObject; const FilePath: string);
    procedure HandlePaneLineSelected(Sender: TObject; VisibleRow, RealLineIdx: Integer);
    procedure HandlePaneFontSizeChanged(Sender: TObject; NewSize: Integer);
    procedure HandleInspectorClose(Sender: TObject);

    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;
  protected
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure OpenCommandLineFiles;
  end;

implementation

const
  FILTER_DEBOUNCE_MS = 120;

constructor TZMainForm.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner);
  FSettings := TZSettings.Create;
  FSettings.Load;
  FPalette := ZTail.Theme.GetPalette(FSettings.ThemeMode);

  Caption := 'ZTail  |  Desenvolvido por ZINTL';
  KeyPreview := True;
  Font.Name := PickUIFontName;
  Font.Size := 9;
  Constraints.MinWidth := 820;
  Constraints.MinHeight := 500;

  Left := FSettings.WindowLeft;
  Top := FSettings.WindowTop;
  Width := FSettings.WindowWidth;
  Height := FSettings.WindowHeight;
  if FSettings.WindowMaximized then
    WindowState := wsMaximized;

  OnResize := HandleFormResize;
  OnKeyDown := HandleFormKeyDown;
  OnClose := HandleFormClose;

  BuildUI;
  BuildMenus;
  ApplyTheme;
  ApplySplitMode(smNone);
  ApplyInspectorVisible(FSettings.InspectorVisible);
  SetActivePane(FPane1);

  FPollTimer := TTimer.Create(Self);
  FPollTimer.Interval := FSettings.PollIntervalMs;
  FPollTimer.OnTimer := HandlePollTimer;
  FPollTimer.Enabled := True;

  FFilterDebounce := TTimer.Create(Self);
  FFilterDebounce.Interval := FILTER_DEBOUNCE_MS;
  FFilterDebounce.Enabled := False;
  FFilterDebounce.OnTimer := HandleFilterDebounce;

  FSearchDebounce := TTimer.Create(Self);
  FSearchDebounce.Interval := FILTER_DEBOUNCE_MS;
  FSearchDebounce.Enabled := False;
  FSearchDebounce.OnTimer := HandleSearchDebounce;
end;

destructor TZMainForm.Destroy;
begin
  FSettings.Free;
  inherited;
end;

procedure TZMainForm.CreateWnd;
begin
  inherited;
  DragAcceptFiles(Handle, True);
  ApplyWindowTitleBarTheme(Handle, FPalette.Mode = tmDark);
end;

procedure TZMainForm.DestroyWnd;
begin
  if HandleAllocated then
    DragAcceptFiles(Handle, False);
  inherited;
end;

procedure TZMainForm.BuildUI;
  function CreateToolBtn(AParent: TWinControl; const ACaption, AHint: string;
    AWidth: Integer; AStyle: TZButtonStyle; AOnClick: TNotifyEvent;
    AIcon: TZIconKind = ziNone; ADropdown: Boolean = False): TZFlatButton;
  begin
    Result := TZFlatButton.Create(AParent);
    Result.Parent := AParent;
    Result.Caption := ACaption;
    Result.Hint := AHint;
    Result.ShowHint := True;
    Result.Width := AWidth;
    Result.Height := 28;
    Result.ButtonStyle := AStyle;
    Result.Icon := AIcon;
    Result.DropdownArrow := ADropdown;
    Result.OnClick := AOnClick;
  end;
begin
  // 1. Primary Header / Toolbar
  FToolbar := TPanel.Create(Self);
  FToolbar.Parent := Self;
  FToolbar.Align := alTop;
  FToolbar.Height := 46;
  FToolbar.BevelOuter := bvNone;
  FToolbar.Caption := '';

  FToolbarAccentLine := TPanel.Create(FToolbar);
  FToolbarAccentLine.Parent := FToolbar;
  FToolbarAccentLine.Align := alBottom;
  FToolbarAccentLine.Height := 2;
  FToolbarAccentLine.BevelOuter := bvNone;
  FToolbarAccentLine.Caption := '';

  FBrandBadge := TZBrandBadge.Create(FToolbar);
  FBrandBadge.Parent := FToolbar;
  FBrandBadge.SetBounds(10, 7, 88, 30);

  FBtnOpen := CreateToolBtn(FToolbar, 'Abrir', 'Abrir arquivo(s) de log (Ctrl+O)', 72, bsAccent, HandleOpenClick, ziOpenFolder);
  FBtnRecent := CreateToolBtn(FToolbar, 'Recentes', 'Arquivos abertos recentemente', 92, bsDefault, HandleRecentClick, ziClock, True);
  FBtnEventLog := CreateToolBtn(FToolbar, 'Event Log', 'Abrir Windows Event Viewer em tempo real (Ctrl+E)', 94, bsDefault, HandleEventLogClick, ziEventLog);
  FBtnFollow := CreateToolBtn(FToolbar, 'Seguir Tail', 'Acompanhar final do arquivo automaticamente (Ctrl+T)', 104, bsToggle, HandleFollowClick, ziFollowTail);
  FBtnFollow.ShowBadge := True;
  FBtnPause := CreateToolBtn(FToolbar, 'Pausar', 'Pausar atualizacao da aba atual', 78, bsToggle, HandlePauseClick, ziPause);
  FBtnSplit := CreateToolBtn(FToolbar, 'Split: Off', 'Alternar visualizacao dividida (Ctrl+\)', 96, bsToggle, HandleSplitClick, ziSplitOff);
  FBtnHighlights := CreateToolBtn(FToolbar, 'Destaques', 'Trocar ou gerenciar perfis de destaque (Ctrl+H)', 98, bsDefault, HandleHighlightsClick, ziPalette, True);
  FBtnEncoding := CreateToolBtn(FToolbar, 'Auto UTF-8', 'Alternar codificacao do arquivo', 102, bsDefault, HandleEncodingClick, ziEncoding, True);
  FBtnExport := CreateToolBtn(FToolbar, 'Exportar', 'Copiar ou exportar linhas filtradas', 88, bsDefault, HandleExportClick, ziExport, True);
  FBtnClear := CreateToolBtn(FToolbar, 'Limpar', 'Ocultar linhas anteriores (Shift+Clique para restaurar) [Ctrl+L]', 74, bsDefault, HandleClearClick, ziClear);

  FBtnInspector := CreateToolBtn(FToolbar, 'Inspetor', 'Mostrar/ocultar painel inspetor JSON/XML (Ctrl+I)', 84, bsToggle, HandleInspectorToggleClick, ziInspector);
  FBtnTheme := CreateToolBtn(FToolbar, 'Escuro', 'Alternar tema Claro / Escuro (Ctrl+Shift+D)', 76, bsDefault, HandleThemeToggleClick, ziMoon);
  FBtnAbout := CreateToolBtn(FToolbar, 'Sobre', 'Sobre o ZTail (Desenvolvido por ZINTL)', 68, bsGhost, HandleAboutClick, ziInfo);

  // 2. Filter & Search Bar
  FFilterBar := TPanel.Create(Self);
  FFilterBar.Parent := Self;
  FFilterBar.Align := alTop;
  FFilterBar.Height := 40;
  FFilterBar.BevelOuter := bvNone;
  FFilterBar.Caption := '';

  FLblFilter := TLabel.Create(FFilterBar);
  FLblFilter.Parent := FFilterBar;
  FLblFilter.AutoSize := False;
  FLblFilter.Alignment := taLeftJustify;
  FLblFilter.Caption := 'Filtro:';
  FLblFilter.Font.Style := [fsBold];

  FEdtFilter := TZInputBox.Create(FFilterBar);
  FEdtFilter.Parent := FFilterBar;
  FEdtFilter.LeadingIcon := ziFilter;
  FEdtFilter.Placeholder := 'Filtrar linhas em tempo real (Ctrl+Shift+F)...';
  FEdtFilter.OnChange := HandleFilterInputChange;
  FEdtFilter.OnEscapeKey := HandleFilterEscape;

  FBtnFilterRegex := CreateToolBtn(FFilterBar, '.*', 'Usar Expressao Regular (Regex) no filtro', 28, bsToggle, HandleFilterOptionToggle);
  FBtnFilterCase := CreateToolBtn(FFilterBar, 'Aa', 'Diferenciar maiusculas/minusculas no filtro', 30, bsToggle, HandleFilterOptionToggle);
  FBtnFilterExclude := CreateToolBtn(FFilterBar, '!=', 'Inverter filtro (excluir linhas que batem)', 28, bsToggle, HandleFilterOptionToggle);
  FBtnFilterBookmarks := CreateToolBtn(FFilterBar, '', 'Mostrar apenas linhas com Bookmark', 30, bsToggle, HandleFilterOptionToggle, ziBookmark);
  FBtnFilterClear := CreateToolBtn(FFilterBar, '', 'Limpar filtro', 26, bsGhost, HandleFilterClear, ziClose);
  FBtnFilterClear.IconSize := 12;

  FLblFilterCount := TLabel.Create(FFilterBar);
  FLblFilterCount.Parent := FFilterBar;
  FLblFilterCount.Caption := '';
  FLblFilterCount.Font.Size := 8;

  FLblSearch := TLabel.Create(FFilterBar);
  FLblSearch.Parent := FFilterBar;
  FLblSearch.AutoSize := False;
  FLblSearch.Alignment := taLeftJustify;
  FLblSearch.Caption := 'Buscar:';
  FLblSearch.Font.Style := [fsBold];

  FEdtSearch := TZInputBox.Create(FFilterBar);
  FEdtSearch.Parent := FFilterBar;
  FEdtSearch.LeadingIcon := ziSearch;
  FEdtSearch.Placeholder := 'Localizar no log (Ctrl+F)...';
  FEdtSearch.OnChange := HandleSearchInputChange;
  FEdtSearch.OnEnterKey := HandleSearchNext;
  FEdtSearch.OnEscapeKey := HandleSearchEscape;

  FBtnSearchRegex := CreateToolBtn(FFilterBar, '.*', 'Usar Regex na busca', 28, bsToggle, HandleSearchOptionToggle);
  FBtnSearchCase := CreateToolBtn(FFilterBar, 'Aa', 'Diferenciar maiusculas/minusculas na busca', 30, bsToggle, HandleSearchOptionToggle);
  FBtnSearchPrev := CreateToolBtn(FFilterBar, '', 'Ocorrencia anterior (Shift+F3)', 28, bsDefault, HandleSearchPrev, ziChevronLeft);
  FBtnSearchNext := CreateToolBtn(FFilterBar, '', 'Proxima ocorrencia (F3)', 28, bsDefault, HandleSearchNext, ziChevronRight);
  FBtnSearchClear := CreateToolBtn(FFilterBar, '', 'Limpar busca', 26, bsGhost, HandleSearchClear, ziClose);
  FBtnSearchClear.IconSize := 12;

  FLblSearchCount := TLabel.Create(FFilterBar);
  FLblSearchCount.Parent := FFilterBar;
  FLblSearchCount.Caption := '';
  FLblSearchCount.Font.Size := 8;

  // 3. Status Bar (Bottom)
  FStatusBar := TPanel.Create(Self);
  FStatusBar.Parent := Self;
  FStatusBar.Align := alBottom;
  FStatusBar.Height := 28;
  FStatusBar.BevelOuter := bvNone;
  FStatusBar.Caption := '';

  FLblStatusBrand := TLabel.Create(FStatusBar);
  FLblStatusBrand.Parent := FStatusBar;
  FLblStatusBrand.Caption := 'Desenvolvido por ZINTL';
  FLblStatusBrand.Font.Style := [fsBold];

  FLblStatusFile := TLabel.Create(FStatusBar);
  FLblStatusFile.Parent := FStatusBar;
  FLblStatusFile.AutoSize := False;
  FLblStatusFile.EllipsisPosition := epPathEllipsis;

  FLblStatusSize := TLabel.Create(FStatusBar);
  FLblStatusSize.Parent := FStatusBar;
  FLblStatusSize.Alignment := taRightJustify;

  FLblStatusLines := TLabel.Create(FStatusBar);
  FLblStatusLines.Parent := FStatusBar;
  FLblStatusLines.Alignment := taRightJustify;

  FLblStatusBookmarks := TLabel.Create(FStatusBar);
  FLblStatusBookmarks.Parent := FStatusBar;
  FLblStatusBookmarks.Alignment := taRightJustify;

  FLblStatusEncoding := TLabel.Create(FStatusBar);
  FLblStatusEncoding.Parent := FStatusBar;
  FLblStatusEncoding.Alignment := taRightJustify;

  FLblStatusTail := TLabel.Create(FStatusBar);
  FLblStatusTail.Parent := FStatusBar;
  FLblStatusTail.Alignment := taRightJustify;
  FLblStatusTail.Font.Style := [fsBold];

  // 4. Collapsible Inspector Drawer (above StatusBar)
  FInspector := TZInspectorPanel.Create(Self);
  FInspector.Parent := Self;
  FInspector.Align := alBottom;
  FInspector.Height := FSettings.InspectorHeight;
  FInspector.OnCloseClick := HandleInspectorClose;

  FInspectorSplitter := TSplitter.Create(Self);
  FInspectorSplitter.Parent := Self;
  FInspectorSplitter.Align := alBottom;
  FInspectorSplitter.Height := 4;
  FInspectorSplitter.Top := FInspector.Top - 4;

  // 5. Main Workspace with Split Panes
  FWorkArea := TPanel.Create(Self);
  FWorkArea.Parent := Self;
  FWorkArea.Align := alClient;
  FWorkArea.BevelOuter := bvNone;
  FWorkArea.Caption := '';

  FPane1 := TZLogPane.Create(FWorkArea);
  FPane1.Parent := FWorkArea;
  FPane1.Align := alClient;
  FPane1.FollowDefault := FSettings.FollowTailDefault;
  FPane1.SetShowLineNumbers(FSettings.ShowLineNumbers);
  FPane1.ApplyFont(FSettings.FontName, FSettings.FontSize);
  FPane1.SetProfile(FSettings.GetActiveProfile);
  FPane1.OnActivated := HandlePaneActivated;
  FPane1.OnStateChanged := HandlePaneStateChanged;
  FPane1.OnOpenRequested := HandlePaneOpenRequested;
  FPane1.OnSendToSplit := HandlePaneSendToSplit;
  FPane1.OnLineSelected := HandlePaneLineSelected;
  FPane1.OnFontSizeChanged := HandlePaneFontSizeChanged;

  FSplitSplitter := TSplitter.Create(FWorkArea);
  FSplitSplitter.Parent := FWorkArea;
  FSplitSplitter.Align := alRight;
  FSplitSplitter.Width := 4;
  FSplitSplitter.Visible := False;

  FPane2 := TZLogPane.Create(FWorkArea);
  FPane2.Parent := FWorkArea;
  FPane2.Align := alRight;
  FPane2.Width := 420;
  FPane2.Visible := False;
  FPane2.FollowDefault := FSettings.FollowTailDefault;
  FPane2.SetShowLineNumbers(FSettings.ShowLineNumbers);
  FPane2.ApplyFont(FSettings.FontName, FSettings.FontSize);
  FPane2.SetProfile(FSettings.GetActiveProfile);
  FPane2.OnActivated := HandlePaneActivated;
  FPane2.OnStateChanged := HandlePaneStateChanged;
  FPane2.OnOpenRequested := HandlePaneOpenRequested;
  FPane2.OnSendToSplit := HandlePaneSendToSplit;
  FPane2.OnLineSelected := HandlePaneLineSelected;
  FPane2.OnFontSizeChanged := HandlePaneFontSizeChanged;

  FInspector.ApplyFont(FSettings.FontName, FSettings.FontSize);
  LayoutTopBars;
  LayoutStatusBar;
end;

procedure TZMainForm.BuildMenus;
  procedure AddEncItem(const ACaption: string; Enc: TLogEncoding);
  var M: TMenuItem;
  begin
    M := TMenuItem.Create(FEncodingMenu);
    M.Caption := ACaption;
    M.Tag := Ord(Enc);
    M.OnClick := HandleEncodingItemClick;
    FEncodingMenu.Items.Add(M);
  end;
var
  M: TMenuItem;
begin
  FRecentMenu := TPopupMenu.Create(Self);
  FProfileMenu := TPopupMenu.Create(Self);

  FEncodingMenu := TPopupMenu.Create(Self);
  AddEncItem('Auto (UTF-8 / fallback ANSI)', leAuto);
  AddEncItem('UTF-8', leUTF8);
  AddEncItem('ANSI (Windows-1252)', leANSI);
  AddEncItem('UTF-16 LE', leUTF16LE);
  AddEncItem('UTF-16 BE', leUTF16BE);

  FExportMenu := TPopupMenu.Create(Self);
  M := TMenuItem.Create(FExportMenu);
  M.Caption := 'Copiar todas as linhas visiveis/filtradas';
  M.OnClick := HandleCopyAllVisibleClick;
  FExportMenu.Items.Add(M);

  M := TMenuItem.Create(FExportMenu);
  M.Caption := 'Exportar linhas visiveis/filtradas para arquivo (.log)...';
  M.OnClick := HandleExportToFileClick;
  FExportMenu.Items.Add(M);
end;

procedure TZMainForm.LayoutTopBars;
var
  X, RX, BarW, HalfW, FilterInputW, SearchInputW: Integer;
begin
  // Primary Toolbar layout
  X := 102;
  FBtnOpen.SetBounds(X, 8, FBtnOpen.Width, 28); Inc(X, FBtnOpen.Width + 5);
  FBtnRecent.SetBounds(X, 8, FBtnRecent.Width, 28); Inc(X, FBtnRecent.Width + 5);
  FBtnEventLog.SetBounds(X, 8, FBtnEventLog.Width, 28); Inc(X, FBtnEventLog.Width + 8);
  FBtnFollow.SetBounds(X, 8, FBtnFollow.Width, 28); Inc(X, FBtnFollow.Width + 5);
  FBtnPause.SetBounds(X, 8, FBtnPause.Width, 28); Inc(X, FBtnPause.Width + 8);
  FBtnSplit.SetBounds(X, 8, FBtnSplit.Width, 28); Inc(X, FBtnSplit.Width + 5);
  FBtnHighlights.SetBounds(X, 8, FBtnHighlights.Width, 28); Inc(X, FBtnHighlights.Width + 5);
  FBtnEncoding.SetBounds(X, 8, FBtnEncoding.Width, 28); Inc(X, FBtnEncoding.Width + 5);
  FBtnExport.SetBounds(X, 8, FBtnExport.Width, 28); Inc(X, FBtnExport.Width + 5);
  FBtnClear.SetBounds(X, 8, FBtnClear.Width, 28);

  RX := FToolbar.ClientWidth - 10;
  Dec(RX, FBtnAbout.Width);
  FBtnAbout.SetBounds(RX, 8, FBtnAbout.Width, 28);
  Dec(RX, FBtnTheme.Width + 6);
  FBtnTheme.SetBounds(RX, 8, FBtnTheme.Width, 28);
  Dec(RX, FBtnInspector.Width + 6);
  FBtnInspector.SetBounds(RX, 8, FBtnInspector.Width, 28);

  // Filter & Search Bar layout
  BarW := FFilterBar.ClientWidth;
  HalfW := Max(400, Round(BarW * 0.54));

  FLblFilter.SetBounds(14, 12, 48, 18);
  FilterInputW := Max(110, HalfW - 310);
  FEdtFilter.SetBounds(64, 6, FilterInputW, 28);
  X := FEdtFilter.Left + FEdtFilter.Width + 5;
  FBtnFilterRegex.SetBounds(X, 6, 28, 28); Inc(X, 32);
  FBtnFilterCase.SetBounds(X, 6, 30, 28); Inc(X, 34);
  FBtnFilterExclude.SetBounds(X, 6, 28, 28); Inc(X, 32);
  FBtnFilterBookmarks.SetBounds(X, 6, 30, 28); Inc(X, 34);
  FBtnFilterClear.SetBounds(X, 6, 26, 28); Inc(X, 30);
  FLblFilterCount.SetBounds(X, 13, 94, 16);

  // Search controls on the right half
  X := Max(FLblFilterCount.Left + 98, HalfW + 8);
  FLblSearch.SetBounds(X, 12, 52, 18); Inc(X, 54);
  SearchInputW := Max(100, BarW - X - 234);
  FEdtSearch.SetBounds(X, 6, SearchInputW, 28);
  X := FEdtSearch.Left + FEdtSearch.Width + 5;
  FBtnSearchRegex.SetBounds(X, 6, 28, 28); Inc(X, 32);
  FBtnSearchCase.SetBounds(X, 6, 30, 28); Inc(X, 34);
  FBtnSearchPrev.SetBounds(X, 6, 28, 28); Inc(X, 32);
  FBtnSearchNext.SetBounds(X, 6, 28, 28); Inc(X, 32);
  FBtnSearchClear.SetBounds(X, 6, 26, 28); Inc(X, 30);
  FLblSearchCount.SetBounds(X, 13, Max(36, BarW - X - 8), 16);
end;

procedure TZMainForm.LayoutStatusBar;
var
  RX: Integer;
begin
  FLblStatusBrand.SetBounds(12, 6, 148, 16);
  RX := FStatusBar.ClientWidth - 12;
  Dec(RX, 115); FLblStatusTail.SetBounds(RX, 6, 115, 16);
  Dec(RX, 130); FLblStatusEncoding.SetBounds(RX, 6, 122, 16);
  Dec(RX, 96);  FLblStatusBookmarks.SetBounds(RX, 6, 88, 16);
  Dec(RX, 175); FLblStatusLines.SetBounds(RX, 6, 166, 16);
  Dec(RX, 86);  FLblStatusSize.SetBounds(RX, 6, 78, 16);
  FLblStatusFile.SetBounds(168, 6, Max(60, RX - 178), 16);
end;

procedure TZMainForm.ApplyTheme;
var
  I: Integer;
  procedure ThemeChildren(P: TWinControl);
  var J: Integer; C: TControl;
  begin
    for J := 0 to P.ControlCount - 1 do
    begin
      C := P.Controls[J];
      if C is TZFlatButton then
        TZFlatButton(C).ApplyPalette(FPalette)
      else if C is TZInputBox then
        TZInputBox(C).ApplyPalette(FPalette)
      else if C is TLabel then
        TLabel(C).Font.Color := FPalette.TextSecondary;
    end;
  end;
begin
  FPalette := ZTail.Theme.GetPalette(FSettings.ThemeMode);
  if HandleAllocated then
    ApplyWindowTitleBarTheme(Handle, FPalette.Mode = tmDark);

  Color := FPalette.AppBg;
  FToolbar.Color := FPalette.ToolbarBg;
  FToolbarAccentLine.Color := FPalette.Accent;
  FFilterBar.Color := FPalette.PanelBg;
  FWorkArea.Color := FPalette.AppBg;
  FStatusBar.Color := FPalette.StatusBarBg;
  FSplitSplitter.Color := FPalette.Divider;
  FInspectorSplitter.Color := FPalette.Divider;

  ThemeChildren(FToolbar);
  ThemeChildren(FFilterBar);
  ThemeChildren(FStatusBar);

  FBrandBadge.ApplyPalette(FPalette);
  FLblFilter.Font.Color := FPalette.TextPrimary;
  FLblSearch.Font.Color := FPalette.TextPrimary;
  FLblStatusBrand.Font.Color := FPalette.Accent;
  FLblStatusFile.Font.Color := FPalette.TextPrimary;

  if FPalette.Mode = tmDark then
  begin
    FBtnTheme.Caption := 'Escuro';
    FBtnTheme.Icon := ziMoon;
  end
  else
  begin
    FBtnTheme.Caption := 'Claro';
    FBtnTheme.Icon := ziSun;
  end;

  FPane1.ApplyPalette(FPalette);
  FPane2.ApplyPalette(FPalette);
  FInspector.ApplyPalette(FPalette);

  for I := 0 to ControlCount - 1 do
    Controls[I].Invalidate;

  SyncToolbarAndFilterBar;
  UpdateStatusBar;
end;

procedure TZMainForm.ApplySplitMode(Mode: TZSplitMode);
begin
  FSplitMode := Mode;
  case Mode of
    smNone:
      begin
        FPane2.Visible := False;
        FSplitSplitter.Visible := False;
        FBtnSplit.Caption := 'Split: Off';
        FBtnSplit.Icon := ziSplitOff;
        FBtnSplit.Checked := False;
        SetActivePane(FPane1);
      end;
    smVertical:
      begin
        FPane2.Align := alRight;
        FPane2.Width := Max(260, FWorkArea.ClientWidth div 2);
        FSplitSplitter.Align := alRight;
        FSplitSplitter.Width := 4;
        FPane2.Visible := True;
        FSplitSplitter.Visible := True;
        FSplitSplitter.Left := FPane2.Left - 4;
        FBtnSplit.Caption := 'Split: Lado';
        FBtnSplit.Icon := ziSplitVert;
        FBtnSplit.Checked := True;
      end;
    smHorizontal:
      begin
        FPane2.Align := alBottom;
        FPane2.Height := Max(180, FWorkArea.ClientHeight div 2);
        FSplitSplitter.Align := alBottom;
        FSplitSplitter.Height := 4;
        FPane2.Visible := True;
        FSplitSplitter.Visible := True;
        FSplitSplitter.Top := FPane2.Top - 4;
        FBtnSplit.Caption := 'Split: Empilh.';
        FBtnSplit.Icon := ziSplitHorz;
        FBtnSplit.Checked := True;
      end;
  end;
end;

procedure TZMainForm.ApplyInspectorVisible(VisibleState: Boolean);
begin
  FSettings.InspectorVisible := VisibleState;
  FInspector.Visible := VisibleState;
  FInspectorSplitter.Visible := VisibleState;
  if VisibleState then
    FInspectorSplitter.Top := FInspector.Top - 4;
  FBtnInspector.Checked := VisibleState;
end;

procedure TZMainForm.SetActivePane(Pane: TZLogPane);
begin
  if Pane = nil then Pane := FPane1;
  FActivePane := Pane;
  FPane1.IsFocusedPane := (FActivePane = FPane1);
  FPane2.IsFocusedPane := (FActivePane = FPane2);
  SyncToolbarAndFilterBar;
  UpdateStatusBar;
  UpdateInspectorForActivePane;
end;

procedure TZMainForm.SyncToolbarAndFilterBar;
var
  Sess: TZLogSession;
begin
  FSyncingBars := True;
  try
    if FActivePane <> nil then
      Sess := FActivePane.ActiveSession
    else
      Sess := nil;

    if Sess = nil then
    begin
      FBtnFollow.Checked := False;
      FBtnFollow.BadgeColor := FPalette.TextMuted;
      FBtnPause.Checked := False;
      FBtnPause.Icon := ziPause;
      FBtnPause.Caption := 'Pausar';
      FBtnEncoding.Caption := 'Auto UTF-8';
      FEdtFilter.Text := '';
      FBtnFilterRegex.Checked := False;
      FBtnFilterCase.Checked := False;
      FBtnFilterExclude.Checked := False;
      FBtnFilterBookmarks.Checked := False;
      FLblFilterCount.Caption := '';
      FEdtSearch.Text := '';
      FBtnSearchRegex.Checked := False;
      FBtnSearchCase.Checked := False;
      FLblSearchCount.Caption := '';
    end
    else
    begin
      FBtnFollow.Checked := Sess.FollowTail;
      if Sess.Paused then
        FBtnFollow.BadgeColor := FPalette.WarningColor
      else if Sess.FollowTail then
        FBtnFollow.BadgeColor := FPalette.SuccessColor
      else
        FBtnFollow.BadgeColor := FPalette.TextMuted;
      FBtnPause.Checked := Sess.Paused;
      if Sess.Paused then
      begin
        FBtnPause.Icon := ziPlay;
        FBtnPause.Caption := 'Retomar';
      end
      else
      begin
        FBtnPause.Icon := ziPause;
        FBtnPause.Caption := 'Pausar';
      end;

      case Sess.Engine.Encoding of
        leAuto: FBtnEncoding.Caption := 'Auto UTF-8';
        leUTF8: FBtnEncoding.Caption := 'UTF-8';
        leANSI: FBtnEncoding.Caption := 'ANSI';
        leUTF16LE: FBtnEncoding.Caption := 'UTF-16LE';
        leUTF16BE: FBtnEncoding.Caption := 'UTF-16BE';
      end;

      FEdtFilter.Text := Sess.SavedFilter.Pattern;
      FBtnFilterRegex.Checked := Sess.SavedFilter.IsRegex;
      FBtnFilterCase.Checked := Sess.SavedFilter.CaseSensitive;
      FBtnFilterExclude.Checked := Sess.SavedFilter.ExcludeMatch;
      FBtnFilterBookmarks.Checked := Sess.SavedFilter.BookmarksOnly;

      if Sess.Engine.Filter.IsActive then
        FLblFilterCount.Caption := Format('%d / %d', [Sess.Engine.VisibleLineCount, Sess.Engine.TotalLineCount])
      else
        FLblFilterCount.Caption := '';

      FEdtSearch.Text := Sess.SavedSearch.Pattern;
      FBtnSearchRegex.Checked := Sess.SavedSearch.IsRegex;
      FBtnSearchCase.Checked := Sess.SavedSearch.CaseSensitive;

      if Sess.Engine.Search.IsActive then
      begin
        if Sess.Engine.SearchMatchRowCount = 0 then
          FLblSearchCount.Caption := '0 / 0'
        else if Sess.SearchMatchIdx >= 0 then
          FLblSearchCount.Caption := Format('%d / %d (%d)',
            [Sess.SearchMatchIdx + 1, Sess.Engine.SearchMatchRowCount, Sess.Engine.SearchTotalOccurrences])
        else
          FLblSearchCount.Caption := Format('%d linhas', [Sess.Engine.SearchMatchRowCount]);
      end
      else
        FLblSearchCount.Caption := '';
    end;
  finally
    FSyncingBars := False;
  end;
end;

procedure TZMainForm.UpdateStatusBar;
var
  Sess: TZLogSession;
  Eng: TLogEngine;
begin
  if FActivePane <> nil then
    Sess := FActivePane.ActiveSession
  else
    Sess := nil;

  if Sess = nil then
  begin
    FLblStatusFile.Caption := '|   Pronto - Arraste arquivos .log para abrir (Freeware)';
    FLblStatusSize.Caption := '';
    FLblStatusLines.Caption := '';
    FLblStatusBookmarks.Caption := '';
    FLblStatusEncoding.Caption := '';
    FLblStatusTail.Caption := 'OCIOSO';
    FLblStatusTail.Font.Color := FPalette.TextMuted;
    Caption := 'ZTail  |  Desenvolvido por ZINTL';
    Exit;
  end;

  Eng := Sess.Engine;
  FLblStatusFile.Caption := '|   ' + Eng.FilePath;
  FLblStatusSize.Caption := FormatFileSize(Eng.FileSize);

  if Eng.Filter.IsActive then
    FLblStatusLines.Caption := Format('%d / %d linhas', [Eng.VisibleLineCount, Eng.TotalLineCount])
  else
    FLblStatusLines.Caption := Format('%d linhas', [Eng.TotalLineCount]);

  if Eng.BookmarkCount > 0 then
    FLblStatusBookmarks.Caption := Format('BM: %d', [Eng.BookmarkCount])
  else
    FLblStatusBookmarks.Caption := '';

  FLblStatusEncoding.Caption := Eng.GetEffectiveEncodingName;

  if Sess.Paused then
  begin
    FLblStatusTail.Caption := 'PAUSADO';
    FLblStatusTail.Font.Color := FPalette.WarningColor;
  end
  else if Eng.Status = lsWaiting then
  begin
    FLblStatusTail.Caption := 'AGUARDANDO...';
    FLblStatusTail.Font.Color := FPalette.WarningColor;
  end
  else if Eng.Status = lsRotated then
  begin
    FLblStatusTail.Caption := 'ROTACIONADO';
    FLblStatusTail.Font.Color := FPalette.InfoColor;
  end
  else if Sess.FollowTail then
  begin
    FLblStatusTail.Caption := 'SEGUINDO TAIL';
    FLblStatusTail.Font.Color := FPalette.SuccessColor;
  end
  else
  begin
    FLblStatusTail.Caption := 'LIVRE';
    FLblStatusTail.Font.Color := FPalette.TextSecondary;
  end;

  if Eng.IsEventLog then
    Caption := Format('WinLog: %s  -  ZTail (Desenvolvido por ZINTL)', [Eng.EventChannel])
  else
    Caption := Format('%s  -  ZTail (Desenvolvido por ZINTL)', [TPath.GetFileName(Eng.FilePath)]);
end;

procedure TZMainForm.UpdateInspectorForActivePane;
var
  Sess: TZLogSession;
  RealIdx: Integer;
begin
  if (FActivePane = nil) or (FActivePane.ActiveSession = nil) then
  begin
    FInspector.ClearInspection;
    Exit;
  end;

  Sess := FActivePane.ActiveSession;
  if FActivePane.LogView.CursorRow < 0 then
  begin
    FInspector.ClearInspection;
    Exit;
  end;

  RealIdx := Sess.Engine.VisibleRowToRealLine(FActivePane.LogView.CursorRow);
  if RealIdx < 0 then
  begin
    FInspector.ClearInspection;
    Exit;
  end;

  FInspector.InspectLine(
    RealIdx,
    Sess.Engine.GetLineByteOffset(RealIdx),
    Sess.Engine.GetRealLineInspectText(RealIdx),
    Sess.Engine.GetEffectiveEncodingName
  );
end;

procedure TZMainForm.OpenFileInPane(TargetPane: TZLogPane; const FilePath: string);
begin
  if TargetPane = nil then TargetPane := FPane1;
  if TargetPane.OpenFile(FilePath) then
  begin
    FSettings.AddRecentFile(FilePath);
    SetActivePane(TargetPane);
  end;
end;

procedure TZMainForm.OpenFilesWithDialog(TargetPane: TZLogPane);
var
  Dlg: TOpenDialog;
  I: Integer;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Title := 'Abrir Arquivo(s) de Log - ZTail';
    Dlg.Filter := 'Arquivos de Log (*.log;*.txt;*.json;*.xml;*.csv;*.out)|*.log;*.txt;*.json;*.xml;*.csv;*.out|Todos os Arquivos (*.*)|*.*';
    Dlg.Options := [ofAllowMultiSelect, ofFileMustExist, ofEnableSizing];
    if Dlg.Execute then
      for I := 0 to Dlg.Files.Count - 1 do
        OpenFileInPane(TargetPane, Dlg.Files[I]);
  finally
    Dlg.Free;
  end;
end;

procedure TZMainForm.OpenCommandLineFiles;
var
  I: Integer;
  FP: string;
begin
  for I := 1 to ParamCount do
  begin
    FP := ParamStr(I);
    if FileExists(FP) then
      OpenFileInPane(FPane1, FP);
  end;
end;

procedure TZMainForm.WMDropFiles(var Msg: TWMDropFiles);
var
  Count, I, Len: Integer;
  Buf: array[0..MAX_PATH * 2] of Char;
  DropPt: TPoint;
  TargetPane: TZLogPane;
  FP: string;
begin
  try
    TargetPane := FPane1;
    if (FSplitMode <> smNone) and DragQueryPoint(Msg.Drop, DropPt) then
    begin
      if PtInRect(FPane2.BoundsRect, FWorkArea.ScreenToClient(ClientToScreen(DropPt))) then
        TargetPane := FPane2;
    end;

    Count := DragQueryFile(Msg.Drop, $FFFFFFFF, nil, 0);
    for I := 0 to Count - 1 do
    begin
      Len := DragQueryFile(Msg.Drop, I, Buf, Length(Buf));
      if Len > 0 then
      begin
        FP := string(Buf);
        if FileExists(FP) then
          OpenFileInPane(TargetPane, FP);
      end;
    end;
  finally
    DragFinish(Msg.Drop);
  end;
end;

procedure TZMainForm.HandleFormResize(Sender: TObject);
begin
  LayoutTopBars;
  LayoutStatusBar;
end;

procedure TZMainForm.HandleFormClose(Sender: TObject; var Action: TCloseAction);
begin
  FSettings.WindowMaximized := (WindowState = wsMaximized);
  if WindowState = wsNormal then
  begin
    FSettings.WindowLeft := Left;
    FSettings.WindowTop := Top;
    FSettings.WindowWidth := Width;
    FSettings.WindowHeight := Height;
  end;
  if FInspector.Visible then
    FSettings.InspectorHeight := FInspector.Height;
  FSettings.Save;
end;

procedure TZMainForm.HandleFormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (ssCtrl in Shift) and (Key = Ord('O')) then
  begin
    OpenFilesWithDialog(FActivePane);
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = Ord('E')) then
  begin
    HandleEventLogClick(Self);
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = Ord('W')) then
  begin
    if FActivePane <> nil then FActivePane.CloseActiveTab;
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = VK_TAB) then
  begin
    if FActivePane <> nil then FActivePane.SwitchNextTab(not (ssShift in Shift));
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = Ord('F')) then
  begin
    if ssShift in Shift then
      FEdtFilter.FocusInput(True)
    else
      FEdtSearch.FocusInput(True);
    Key := 0;
  end
  else if Key = VK_F3 then
  begin
    if FActivePane <> nil then
      FActivePane.JumpSearchMatch(not (ssShift in Shift));
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = Ord('T')) then
  begin
    HandleFollowClick(Self);
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = VK_OEM_5) then // Ctrl+\
  begin
    HandleSplitClick(Self);
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = Ord('H')) then
  begin
    HandleManageHighlightsClick(Self);
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = Ord('I')) then
  begin
    HandleInspectorToggleClick(Self);
    Key := 0;
  end
  else if (ssCtrl in Shift) and (Key = Ord('L')) then
  begin
    if FActivePane <> nil then
    begin
      if ssShift in Shift then FActivePane.ResetClearView
      else FActivePane.ClearView;
    end;
    Key := 0;
  end
  else if (ssCtrl in Shift) and (ssShift in Shift) and (Key = Ord('D')) then
  begin
    HandleThemeToggleClick(Self);
    Key := 0;
  end
  else if (ssCtrl in Shift) and ((Key = VK_OEM_PLUS) or (Key = VK_ADD)) then
  begin
    HandlePaneFontSizeChanged(Self, FSettings.FontSize + 1);
    Key := 0;
  end
  else if (ssCtrl in Shift) and ((Key = VK_OEM_MINUS) or (Key = VK_SUBTRACT)) then
  begin
    HandlePaneFontSizeChanged(Self, FSettings.FontSize - 1);
    Key := 0;
  end;
end;

procedure TZMainForm.HandlePollTimer(Sender: TObject);
var
  Prof: THighlightProfile;
begin
  Prof := FSettings.GetActiveProfile;
  FPane1.PollAllSessions(Prof);
  if FSplitMode <> smNone then
    FPane2.PollAllSessions(Prof);
end;

procedure TZMainForm.HandleOpenClick(Sender: TObject);
begin
  OpenFilesWithDialog(FActivePane);
end;

procedure TZMainForm.HandleRecentClick(Sender: TObject);
var
  I: Integer;
  M: TMenuItem;
  Pt: TPoint;
begin
  FRecentMenu.Items.Clear;
  if FSettings.RecentFiles.Count = 0 then
  begin
    M := TMenuItem.Create(FRecentMenu);
    M.Caption := '(Nenhum arquivo recente)';
    M.Enabled := False;
    FRecentMenu.Items.Add(M);
  end
  else
  begin
    for I := 0 to FSettings.RecentFiles.Count - 1 do
    begin
      M := TMenuItem.Create(FRecentMenu);
      M.Caption := FSettings.RecentFiles[I];
      M.Tag := I;
      M.OnClick := HandleRecentItemClick;
      FRecentMenu.Items.Add(M);
    end;
  end;
  Pt := FBtnRecent.ClientToScreen(Point(0, FBtnRecent.Height));
  FRecentMenu.Popup(Pt.X, Pt.Y);
end;

procedure TZMainForm.HandleRecentItemClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := TMenuItem(Sender).Tag;
  if (Idx >= 0) and (Idx < FSettings.RecentFiles.Count) then
    OpenFileInPane(FActivePane, FSettings.RecentFiles[Idx]);
end;

procedure TZMainForm.HandleEventLogClick(Sender: TObject);
var
  Channel: string;
  MaxEvts: Integer;
  TargetPane: TZLogPane;
begin
  if ShowEventLogPicker(Self, FPalette, Channel, MaxEvts) then
  begin
    TargetPane := FActivePane;
    if TargetPane = nil then TargetPane := FPane1;
    Screen.Cursor := crHourGlass;
    try
      if TargetPane.OpenEventLog(Channel, MaxEvts) then
        SetActivePane(TargetPane)
      else
        ShowMessage('Nao foi possivel abrir o canal "' + Channel + '".' + sLineBreak +
          'Dica: canais como "Security" exigem executar o ZTail como Administrador.');
    finally
      Screen.Cursor := crDefault;
    end;
  end;
end;

procedure TZMainForm.HandleFollowClick(Sender: TObject);
begin
  if FActivePane <> nil then
    FActivePane.ToggleFollowTail;
end;

procedure TZMainForm.HandlePauseClick(Sender: TObject);
begin
  if FActivePane <> nil then
    FActivePane.TogglePaused;
end;

procedure TZMainForm.HandleSplitClick(Sender: TObject);
begin
  case FSplitMode of
    smNone: ApplySplitMode(smVertical);
    smVertical: ApplySplitMode(smHorizontal);
    smHorizontal: ApplySplitMode(smNone);
  end;
end;

procedure TZMainForm.HandleHighlightsClick(Sender: TObject);
var
  I: Integer;
  M: TMenuItem;
  Pt: TPoint;
begin
  FProfileMenu.Items.Clear;
  for I := 0 to FSettings.Profiles.Count - 1 do
  begin
    M := TMenuItem.Create(FProfileMenu);
    M.Caption := FSettings.Profiles[I].Name;
    M.Checked := SameText(FSettings.Profiles[I].Name, FSettings.ActiveProfileName);
    M.Tag := I;
    M.OnClick := HandleProfileItemClick;
    FProfileMenu.Items.Add(M);
  end;

  M := TMenuItem.Create(FProfileMenu);
  M.Caption := '-';
  FProfileMenu.Items.Add(M);

  M := TMenuItem.Create(FProfileMenu);
  M.Caption := 'Gerenciar Perfis e Regras... (Ctrl+H)';
  M.OnClick := HandleManageHighlightsClick;
  FProfileMenu.Items.Add(M);

  Pt := FBtnHighlights.ClientToScreen(Point(0, FBtnHighlights.Height));
  FProfileMenu.Popup(Pt.X, Pt.Y);
end;

procedure TZMainForm.HandleProfileItemClick(Sender: TObject);
var
  Idx: Integer;
begin
  Idx := TMenuItem(Sender).Tag;
  if (Idx >= 0) and (Idx < FSettings.Profiles.Count) then
  begin
    FSettings.ActiveProfileName := FSettings.Profiles[Idx].Name;
    FPane1.SetProfile(FSettings.GetActiveProfile);
    FPane2.SetProfile(FSettings.GetActiveProfile);
    FSettings.Save;
  end;
end;

procedure TZMainForm.HandleManageHighlightsClick(Sender: TObject);
begin
  if ShowHighlightManager(Self, FSettings, FPalette) then
  begin
    FPane1.SetProfile(FSettings.GetActiveProfile);
    FPane2.SetProfile(FSettings.GetActiveProfile);
  end;
end;

procedure TZMainForm.HandleEncodingClick(Sender: TObject);
var
  Pt: TPoint;
  I: Integer;
  CurEnc: TLogEncoding;
begin
  CurEnc := leAuto;
  if (FActivePane <> nil) and (FActivePane.ActiveSession <> nil) then
    CurEnc := FActivePane.ActiveSession.Engine.Encoding;
  for I := 0 to FEncodingMenu.Items.Count - 1 do
    FEncodingMenu.Items[I].Checked := (FEncodingMenu.Items[I].Tag = Ord(CurEnc));

  Pt := FBtnEncoding.ClientToScreen(Point(0, FBtnEncoding.Height));
  FEncodingMenu.Popup(Pt.X, Pt.Y);
end;

procedure TZMainForm.HandleEncodingItemClick(Sender: TObject);
begin
  if FActivePane <> nil then
    FActivePane.SetEncoding(TLogEncoding(TMenuItem(Sender).Tag));
end;

procedure TZMainForm.HandleInspectorToggleClick(Sender: TObject);
begin
  ApplyInspectorVisible(not FInspector.Visible);
end;

procedure TZMainForm.HandleExportClick(Sender: TObject);
var
  Pt: TPoint;
begin
  Pt := FBtnExport.ClientToScreen(Point(0, FBtnExport.Height));
  FExportMenu.Popup(Pt.X, Pt.Y);
end;

procedure TZMainForm.HandleCopyAllVisibleClick(Sender: TObject);
begin
  if (FActivePane <> nil) and (FActivePane.ActiveSession <> nil) then
    Clipboard.AsText := FActivePane.ActiveSession.Engine.CollectVisibleLinesText(50000);
end;

procedure TZMainForm.HandleExportToFileClick(Sender: TObject);
var
  Dlg: TSaveDialog;
begin
  if (FActivePane = nil) or (FActivePane.ActiveSession = nil) then Exit;
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Title := 'Exportar Linhas Filtradas / Visiveis';
    Dlg.Filter := 'Arquivo de Log (*.log)|*.log|Arquivo de Texto (*.txt)|*.txt';
    Dlg.DefaultExt := 'log';
    Dlg.FileName := TPath.GetFileNameWithoutExtension(FActivePane.ActiveSession.Engine.FilePath) + '_filtrado.log';
    if Dlg.Execute then
      FActivePane.ActiveSession.Engine.ExportVisibleLinesToFile(Dlg.FileName);
  finally
    Dlg.Free;
  end;
end;

procedure TZMainForm.HandleClearClick(Sender: TObject);
begin
  if FActivePane = nil then Exit;
  if GetKeyState(VK_SHIFT) < 0 then
    FActivePane.ResetClearView
  else
    FActivePane.ClearView;
end;

procedure TZMainForm.HandleThemeToggleClick(Sender: TObject);
begin
  if FSettings.ThemeMode = tmDark then
    FSettings.ThemeMode := tmLight
  else
    FSettings.ThemeMode := tmDark;
  ApplyTheme;
  FSettings.Save;
end;

procedure TZMainForm.HandleAboutCloseBtnClick(Sender: TObject);
begin
  if (Sender is TControl) and (TControl(Sender).Parent is TForm) then
    TForm(TControl(Sender).Parent).ModalResult := mrOk;
end;

procedure TZMainForm.HandleAboutClick(Sender: TObject);
var
  Dlg: TForm;
  TopStripe: TPanel;
  LblTitle, LblAuthor, LblDesc: TLabel;
  BtnOk: TZFlatButton;
begin
  Dlg := TForm.CreateNew(Self);
  try
    Dlg.Caption := 'Sobre o ZTail';
    Dlg.Width := 460;
    Dlg.Height := 300;
    Dlg.Position := poOwnerFormCenter;
    Dlg.BorderStyle := bsDialog;
    Dlg.Color := FPalette.AppBg;
    Dlg.Font.Name := PickUIFontName;
    Dlg.Font.Size := 9;
    ApplyWindowTitleBarTheme(Dlg.Handle, FPalette.Mode = tmDark);

    TopStripe := TPanel.Create(Dlg);
    TopStripe.Parent := Dlg;
    TopStripe.Align := alTop;
    TopStripe.Height := 4;
    TopStripe.BevelOuter := bvNone;
    TopStripe.Color := FPalette.Accent;

    LblTitle := TLabel.Create(Dlg);
    LblTitle.Parent := Dlg;
    LblTitle.Caption := 'ZTail v1.0';
    LblTitle.Font.Size := 20;
    LblTitle.Font.Style := [fsBold];
    LblTitle.Font.Color := FPalette.Accent;
    LblTitle.SetBounds(24, 22, 400, 34);

    LblAuthor := TLabel.Create(Dlg);
    LblAuthor.Parent := Dlg;
    LblAuthor.Caption := 'Desenvolvido por ZINTL  |  100% Freeware';
    LblAuthor.Font.Size := 10;
    LblAuthor.Font.Style := [fsBold];
    LblAuthor.Font.Color := FPalette.TextPrimary;
    LblAuthor.SetBounds(24, 62, 400, 22);

    LblDesc := TLabel.Create(Dlg);
    LblDesc.Parent := Dlg;
    LblDesc.AutoSize := False;
    LblDesc.WordWrap := True;
    LblDesc.Font.Color := FPalette.TextSecondary;
    LblDesc.Caption :=
      'Visualizador de logs em tempo real em executavel unico Win64, ' +
      'com suporte a arquivos gigantes (GBs), zero lock de arquivo, ' +
      'multiplas abas, Split View, perfis de destaque por cor/Regex, ' +
      'filtro instantaneo, bookmarks e inspetor automatico de JSON/XML.' + sLineBreak + sLineBreak +
      'Configuracao portatil: ' + FSettings.ConfigPath;
    LblDesc.SetBounds(24, 96, 404, 116);

    BtnOk := TZFlatButton.Create(Dlg);
    BtnOk.Parent := Dlg;
    BtnOk.ButtonStyle := bsAccent;
    BtnOk.Caption := 'Fechar';
    BtnOk.ApplyPalette(FPalette);
    BtnOk.SetBounds(328, 222, 100, 30);
    BtnOk.OnClick := HandleAboutCloseBtnClick;

    Dlg.ShowModal;
  finally
    Dlg.Free;
  end;
end;

procedure TZMainForm.HandleFilterInputChange(Sender: TObject);
begin
  if FSyncingBars then Exit;
  FFilterDebounce.Enabled := False;
  FFilterDebounce.Enabled := True;
end;

procedure TZMainForm.HandleFilterOptionToggle(Sender: TObject);
var
  Btn: TZFlatButton;
begin
  Btn := Sender as TZFlatButton;
  Btn.Checked := not Btn.Checked;
  HandleFilterDebounce(Self);
end;

procedure TZMainForm.HandleFilterClear(Sender: TObject);
begin
  FSyncingBars := True;
  try
    FEdtFilter.Text := '';
    FBtnFilterBookmarks.Checked := False;
    FBtnFilterExclude.Checked := False;
    FEdtFilter.InvalidState := False;
  finally
    FSyncingBars := False;
  end;
  HandleFilterDebounce(Self);
end;

procedure TZMainForm.HandleFilterEscape(Sender: TObject);
begin
  if FEdtFilter.Text <> '' then
    HandleFilterClear(Self)
  else if (FActivePane <> nil) and FActivePane.LogView.CanFocus then
    FActivePane.LogView.SetFocus;
end;

procedure TZMainForm.HandleFilterDebounce(Sender: TObject);
var
  Opt: TFilterOptions;
  Valid: Boolean;
begin
  FFilterDebounce.Enabled := False;
  if FActivePane = nil then Exit;

  Opt.Pattern := FEdtFilter.Text;
  Opt.IsRegex := FBtnFilterRegex.Checked;
  Opt.CaseSensitive := FBtnFilterCase.Checked;
  Opt.ExcludeMatch := FBtnFilterExclude.Checked;
  Opt.BookmarksOnly := FBtnFilterBookmarks.Checked;

  Valid := True;
  if Opt.IsRegex and (Opt.Pattern <> '') then
  begin
    try
      TRegEx.Create(Opt.Pattern);
    except
      Valid := False;
    end;
  end;
  FEdtFilter.InvalidState := not Valid;
  if Valid then
    FActivePane.ApplyFilterToActive(Opt);
end;

procedure TZMainForm.HandleSearchInputChange(Sender: TObject);
begin
  if FSyncingBars then Exit;
  FSearchDebounce.Enabled := False;
  FSearchDebounce.Enabled := True;
end;

procedure TZMainForm.HandleSearchOptionToggle(Sender: TObject);
var
  Btn: TZFlatButton;
begin
  Btn := Sender as TZFlatButton;
  Btn.Checked := not Btn.Checked;
  HandleSearchDebounce(Self);
end;

procedure TZMainForm.HandleSearchDebounce(Sender: TObject);
var
  Opt: TSearchOptions;
  Valid: Boolean;
begin
  FSearchDebounce.Enabled := False;
  if FActivePane = nil then Exit;

  Opt.Pattern := FEdtSearch.Text;
  Opt.IsRegex := FBtnSearchRegex.Checked;
  Opt.CaseSensitive := FBtnSearchCase.Checked;

  Valid := True;
  if Opt.IsRegex and (Opt.Pattern <> '') then
  begin
    try
      TRegEx.Create(Opt.Pattern);
    except
      Valid := False;
    end;
  end;
  FEdtSearch.InvalidState := not Valid;
  if Valid then
    FActivePane.ApplySearchToActive(Opt, True);
end;

procedure TZMainForm.HandleSearchNext(Sender: TObject);
begin
  if FActivePane <> nil then
    FActivePane.JumpSearchMatch(True);
end;

procedure TZMainForm.HandleSearchPrev(Sender: TObject);
begin
  if FActivePane <> nil then
    FActivePane.JumpSearchMatch(False);
end;

procedure TZMainForm.HandleSearchClear(Sender: TObject);
begin
  FSyncingBars := True;
  try
    FEdtSearch.Text := '';
    FEdtSearch.InvalidState := False;
  finally
    FSyncingBars := False;
  end;
  HandleSearchDebounce(Self);
end;

procedure TZMainForm.HandleSearchEscape(Sender: TObject);
begin
  if FEdtSearch.Text <> '' then
    HandleSearchClear(Self)
  else if (FActivePane <> nil) and FActivePane.LogView.CanFocus then
    FActivePane.LogView.SetFocus;
end;

procedure TZMainForm.HandlePaneActivated(Sender: TObject);
begin
  if Sender is TZLogPane then
    SetActivePane(TZLogPane(Sender));
end;

procedure TZMainForm.HandlePaneStateChanged(Sender: TObject);
begin
  if Sender = FActivePane then
  begin
    SyncToolbarAndFilterBar;
    UpdateStatusBar;
  end;
end;

procedure TZMainForm.HandlePaneOpenRequested(Sender: TObject);
begin
  if Sender is TZLogPane then
    OpenFilesWithDialog(TZLogPane(Sender))
  else
    OpenFilesWithDialog(FActivePane);
end;

procedure TZMainForm.HandlePaneSendToSplit(Sender: TObject; const FilePath: string);
var
  TargetPane: TZLogPane;
begin
  if FSplitMode = smNone then
    ApplySplitMode(smVertical);

  if Sender = FPane1 then
    TargetPane := FPane2
  else
    TargetPane := FPane1;

  if Pos('EventLog://', FilePath) = 1 then
  begin
    if TargetPane.OpenEventLog(Copy(FilePath, Length('EventLog://') + 1, MaxInt), 500) then
      SetActivePane(TargetPane);
  end
  else
    OpenFileInPane(TargetPane, FilePath);
end;

procedure TZMainForm.HandlePaneLineSelected(Sender: TObject; VisibleRow, RealLineIdx: Integer);
begin
  if Sender = FActivePane then
    UpdateInspectorForActivePane;
end;

procedure TZMainForm.HandlePaneFontSizeChanged(Sender: TObject; NewSize: Integer);
begin
  FSettings.FontSize := EnsureRange(NewSize, 7, 24);
  FPane1.ApplyFont(FSettings.FontName, FSettings.FontSize);
  FPane2.ApplyFont(FSettings.FontName, FSettings.FontSize);
  FInspector.ApplyFont(FSettings.FontName, FSettings.FontSize);
end;

procedure TZMainForm.HandleInspectorClose(Sender: TObject);
begin
  ApplyInspectorVisible(False);
end;

end.
