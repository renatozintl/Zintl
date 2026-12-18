unit ZTail.LogPane;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.IOUtils,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ZTail.Theme,
  ZTail.Settings,
  ZTail.LogEngine,
  ZTail.TabBar,
  ZTail.LogView;

type
  TZLogSession = class
  public
    Engine: TLogEngine;
    FollowTail: Boolean;
    Paused: Boolean;
    SavedFilter: TFilterOptions;
    SavedSearch: TSearchOptions;
    SearchMatchIdx: Integer;
    constructor Create(AFollowDefault: Boolean);
    destructor Destroy; override;
  end;

  TZPaneFileEvent = procedure(Sender: TObject; const FilePath: string) of object;

  TZLogPane = class(TPanel)
  private
    FPalette: TZThemePalette;
    FTabBar: TZTabBar;
    FLogView: TZLogView;
    FSessions: TObjectList<TZLogSession>;
    FActiveSession: TZLogSession;
    FFollowDefault: Boolean;
    FIsFocusedPane: Boolean;

    FOnActivated: TNotifyEvent;
    FOnStateChanged: TNotifyEvent;
    FOnOpenRequested: TNotifyEvent;
    FOnSendToSplit: TZPaneFileEvent;
    FOnLineSelected: TZLineSelectedEvent;
    FOnFontSizeChanged: TZFontSizeChangedEvent;

    procedure SetIsFocusedPane(Value: Boolean);
    procedure ActivateTabIndex(Index: Integer);
    procedure HandleTabSelect(Sender: TObject; Index: Integer);
    procedure HandleTabClose(Sender: TObject; Index: Integer);
    procedure HandleTabAddClick(Sender: TObject);
    procedure HandleTabSendSplit(Sender: TObject; Index: Integer);
    procedure HandleViewFollowChanged(Sender: TObject);
    procedure HandleViewLineSelected(Sender: TObject; VisibleRow, RealLineIdx: Integer);
    procedure HandleViewBookmarksChanged(Sender: TObject);
    procedure HandleViewClearRequested(Sender: TObject);
    procedure HandleViewResetClearRequested(Sender: TObject);
    procedure HandleViewPaneActivated(Sender: TObject);
    procedure HandleViewFontSizeChanged(Sender: TObject; NewSize: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;

    procedure ApplyPalette(const APalette: TZThemePalette);
    procedure ApplyFont(const AFontName: string; AFontSize: Integer);
    procedure SetProfile(AProfile: THighlightProfile);
    procedure SetShowLineNumbers(AShow: Boolean);

    function OpenFile(const FilePath: string): Boolean;
    function OpenEventLog(const ChannelName: string; InitialMaxEvents: Integer = 500): Boolean;
    procedure CloseActiveTab;
    procedure SwitchNextTab(ForwardDir: Boolean);
    procedure PollAllSessions(ActiveProfile: THighlightProfile);
    procedure ApplyFilterToActive(const AFilter: TFilterOptions);
    procedure ApplySearchToActive(const ASearch: TSearchOptions; JumpFirst: Boolean = True);
    procedure JumpSearchMatch(ForwardDir: Boolean);
    procedure ToggleFollowTail;
    procedure TogglePaused;
    procedure ClearView;
    procedure ResetClearView;
    procedure SetEncoding(AEncoding: TLogEncoding);

    property TabBar: TZTabBar read FTabBar;
    property LogView: TZLogView read FLogView;
    property ActiveSession: TZLogSession read FActiveSession;
    property FollowDefault: Boolean read FFollowDefault write FFollowDefault;
    property IsFocusedPane: Boolean read FIsFocusedPane write SetIsFocusedPane;

    property OnActivated: TNotifyEvent read FOnActivated write FOnActivated;
    property OnStateChanged: TNotifyEvent read FOnStateChanged write FOnStateChanged;
    property OnOpenRequested: TNotifyEvent read FOnOpenRequested write FOnOpenRequested;
    property OnSendToSplit: TZPaneFileEvent read FOnSendToSplit write FOnSendToSplit;
    property OnLineSelected: TZLineSelectedEvent read FOnLineSelected write FOnLineSelected;
    property OnFontSizeChanged: TZFontSizeChangedEvent read FOnFontSizeChanged write FOnFontSizeChanged;
  end;

implementation

{ TZLogSession }

constructor TZLogSession.Create(AFollowDefault: Boolean);
begin
  inherited Create;
  Engine := TLogEngine.Create;
  FollowTail := AFollowDefault;
  Paused := False;
  SearchMatchIdx := -1;
end;

destructor TZLogSession.Destroy;
begin
  Engine.Free;
  inherited;
end;

{ TZLogPane }

constructor TZLogPane.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  FPalette := GetDarkPalette;
  FFollowDefault := True;
  FIsFocusedPane := True;
  FSessions := TObjectList<TZLogSession>.Create(True);

  FTabBar := TZTabBar.Create(Self);
  FTabBar.Parent := Self;
  FTabBar.Align := alTop;
  FTabBar.OnTabSelect := HandleTabSelect;
  FTabBar.OnTabClose := HandleTabClose;
  FTabBar.OnAddClick := HandleTabAddClick;
  FTabBar.OnTabSendToSplit := HandleTabSendSplit;

  FLogView := TZLogView.Create(Self);
  FLogView.Parent := Self;
  FLogView.Align := alClient;
  FLogView.OnFollowChanged := HandleViewFollowChanged;
  FLogView.OnLineSelected := HandleViewLineSelected;
  FLogView.OnOpenRequested := HandleTabAddClick;
  FLogView.OnBookmarksChanged := HandleViewBookmarksChanged;
  FLogView.OnClearViewRequested := HandleViewClearRequested;
  FLogView.OnResetClearRequested := HandleViewResetClearRequested;
  FLogView.OnPaneActivated := HandleViewPaneActivated;
  FLogView.OnFontSizeChanged := HandleViewFontSizeChanged;
end;

destructor TZLogPane.Destroy;
begin
  FLogView.Engine := nil;
  FSessions.Free;
  inherited;
end;

procedure TZLogPane.ApplyPalette(const APalette: TZThemePalette);
begin
  FPalette := APalette;
  Color := FPalette.AppBg;
  FTabBar.ApplyPalette(APalette);
  FLogView.ApplyPalette(APalette);
end;

procedure TZLogPane.ApplyFont(const AFontName: string; AFontSize: Integer);
begin
  FLogView.ApplyFont(AFontName, AFontSize);
end;

procedure TZLogPane.SetProfile(AProfile: THighlightProfile);
begin
  FLogView.Profile := AProfile;
end;

procedure TZLogPane.SetShowLineNumbers(AShow: Boolean);
begin
  FLogView.ShowLineNumbers := AShow;
end;

procedure TZLogPane.SetIsFocusedPane(Value: Boolean);
begin
  if FIsFocusedPane <> Value then
  begin
    FIsFocusedPane := Value;
    FTabBar.IsFocusedPane := Value;
    FLogView.IsFocusedPane := Value;
  end;
end;

function TZLogPane.OpenFile(const FilePath: string): Boolean;
var
  I, TabIdx: Integer;
  Sess: TZLogSession;
  Title: string;
begin
  Result := False;
  if not FileExists(FilePath) then
    Exit;

  // If already open in this pane, just focus that tab
  for I := 0 to FSessions.Count - 1 do
  begin
    if SameText(FSessions[I].Engine.FilePath, FilePath) then
    begin
      ActivateTabIndex(I);
      Exit(True);
    end;
  end;

  Sess := TZLogSession.Create(FFollowDefault);
  if not Sess.Engine.OpenFile(FilePath) then
  begin
    Sess.Free;
    Exit(False);
  end;

  FSessions.Add(Sess);
  Title := TPath.GetFileName(FilePath);
  TabIdx := FTabBar.AddTab(Title, FilePath, Sess);
  FTabBar.GetTab(TabIdx).FollowTail := Sess.FollowTail;
  ActivateTabIndex(TabIdx);
  Result := True;
end;

function TZLogPane.OpenEventLog(const ChannelName: string; InitialMaxEvents: Integer): Boolean;
var
  I, TabIdx: Integer;
  Sess: TZLogSession;
  VirtualPath, Title: string;
begin
  Result := False;
  if Trim(ChannelName) = '' then
    Exit;

  VirtualPath := 'EventLog://' + ChannelName;
  for I := 0 to FSessions.Count - 1 do
  begin
    if SameText(FSessions[I].Engine.FilePath, VirtualPath) then
    begin
      ActivateTabIndex(I);
      Exit(True);
    end;
  end;

  Sess := TZLogSession.Create(FFollowDefault);
  if not Sess.Engine.OpenEventLog(ChannelName, InitialMaxEvents) then
  begin
    Sess.Free;
    Exit(False);
  end;

  FSessions.Add(Sess);
  Title := 'WinLog: ' + ChannelName;
  TabIdx := FTabBar.AddTab(Title, VirtualPath, Sess);
  FTabBar.GetTab(TabIdx).FollowTail := Sess.FollowTail;
  ActivateTabIndex(TabIdx);
  Result := True;
end;

procedure TZLogPane.ActivateTabIndex(Index: Integer);
begin
  if (Index < 0) or (Index >= FSessions.Count) then
  begin
    FActiveSession := nil;
    FTabBar.ActiveIndex := -1;
    FLogView.Engine := nil;
    if Assigned(FOnStateChanged) then
      FOnStateChanged(Self);
    if Assigned(FOnLineSelected) then
      FOnLineSelected(Self, -1, -1);
    Exit;
  end;

  FActiveSession := FSessions[Index];
  FTabBar.ActiveIndex := Index;
  FLogView.FollowTail := FActiveSession.FollowTail;
  FLogView.Engine := FActiveSession.Engine;
  if FActiveSession.FollowTail then
    FLogView.ScrollToBottom;

  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
  if Assigned(FOnLineSelected) then
    FOnLineSelected(Self, FLogView.CursorRow,
      FActiveSession.Engine.VisibleRowToRealLine(FLogView.CursorRow));
end;

procedure TZLogPane.CloseActiveTab;
begin
  if FTabBar.ActiveIndex >= 0 then
    HandleTabClose(Self, FTabBar.ActiveIndex);
end;

procedure TZLogPane.SwitchNextTab(ForwardDir: Boolean);
var
  Idx: Integer;
begin
  if FSessions.Count <= 1 then Exit;
  if ForwardDir then
    Idx := (FTabBar.ActiveIndex + 1) mod FSessions.Count
  else
    Idx := (FTabBar.ActiveIndex - 1 + FSessions.Count) mod FSessions.Count;
  ActivateTabIndex(Idx);
end;

procedure TZLogPane.HandleTabSelect(Sender: TObject; Index: Integer);
begin
  if Assigned(FOnActivated) then
    FOnActivated(Self);
  ActivateTabIndex(Index);
end;

procedure TZLogPane.HandleTabClose(Sender: TObject; Index: Integer);
var
  NextIdx: Integer;
begin
  if (Index < 0) or (Index >= FSessions.Count) then Exit;
  if FSessions[Index] = FActiveSession then
    FLogView.Engine := nil;

  FSessions.Delete(Index);
  FTabBar.RemoveTab(Index);

  if FSessions.Count = 0 then
    ActivateTabIndex(-1)
  else
  begin
    NextIdx := Index;
    if NextIdx >= FSessions.Count then
      NextIdx := FSessions.Count - 1;
    ActivateTabIndex(NextIdx);
  end;
end;

procedure TZLogPane.HandleTabAddClick(Sender: TObject);
begin
  if Assigned(FOnActivated) then
    FOnActivated(Self);
  if Assigned(FOnOpenRequested) then
    FOnOpenRequested(Self);
end;

procedure TZLogPane.HandleTabSendSplit(Sender: TObject; Index: Integer);
begin
  if (Index >= 0) and (Index < FSessions.Count) and Assigned(FOnSendToSplit) then
    FOnSendToSplit(Self, FSessions[Index].Engine.FilePath);
end;

procedure TZLogPane.HandleViewFollowChanged(Sender: TObject);
var
  Tab: TZTabItem;
begin
  if FActiveSession <> nil then
  begin
    FActiveSession.FollowTail := FLogView.FollowTail;
    Tab := FTabBar.GetTab(FTabBar.ActiveIndex);
    if Tab <> nil then
    begin
      Tab.FollowTail := FActiveSession.FollowTail;
      FTabBar.Invalidate;
    end;
    if Assigned(FOnStateChanged) then
      FOnStateChanged(Self);
  end;
end;

procedure TZLogPane.HandleViewLineSelected(Sender: TObject; VisibleRow, RealLineIdx: Integer);
begin
  if Assigned(FOnLineSelected) then
    FOnLineSelected(Self, VisibleRow, RealLineIdx);
end;

procedure TZLogPane.HandleViewBookmarksChanged(Sender: TObject);
begin
  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
end;

procedure TZLogPane.HandleViewClearRequested(Sender: TObject);
begin
  ClearView;
end;

procedure TZLogPane.HandleViewResetClearRequested(Sender: TObject);
begin
  ResetClearView;
end;

procedure TZLogPane.HandleViewPaneActivated(Sender: TObject);
begin
  if Assigned(FOnActivated) then
    FOnActivated(Self);
end;

procedure TZLogPane.HandleViewFontSizeChanged(Sender: TObject; NewSize: Integer);
begin
  if Assigned(FOnFontSizeChanged) then
    FOnFontSizeChanged(Self, NewSize);
end;

procedure TZLogPane.PollAllSessions(ActiveProfile: THighlightProfile);
var
  I: Integer;
  Sess: TZLogSession;
  Res: TPollResult;
  ActiveChanged: Boolean;
begin
  ActiveChanged := False;
  for I := 0 to FSessions.Count - 1 do
  begin
    Sess := FSessions[I];
    if Sess.Paused then
      Continue;

    Res := Sess.Engine.PollChanges(ActiveProfile);
    if Res.Changed or Res.Rotated then
    begin
      if Sess = FActiveSession then
      begin
        FLogView.SyncAfterDataChange(Sess.FollowTail);
        ActiveChanged := True;
      end
      else
      begin
        if Res.ErrorRuleHit then
          FTabBar.MarkTabActivity(I, taErrorAlert)
        else if Res.NewLinesCount > 0 then
          FTabBar.MarkTabActivity(I, taNewLines);
      end;
    end;
  end;

  if ActiveChanged and Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
end;

procedure TZLogPane.ApplyFilterToActive(const AFilter: TFilterOptions);
begin
  if FActiveSession = nil then Exit;
  FActiveSession.SavedFilter := AFilter;
  FActiveSession.Engine.SetFilter(AFilter);
  FLogView.SyncAfterDataChange(FActiveSession.FollowTail);
  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
end;

procedure TZLogPane.ApplySearchToActive(const ASearch: TSearchOptions; JumpFirst: Boolean);
var
  Row, MIdx: Integer;
begin
  if FActiveSession = nil then Exit;
  FActiveSession.SavedSearch := ASearch;
  FActiveSession.Engine.SetSearch(ASearch);
  FActiveSession.SearchMatchIdx := -1;
  if JumpFirst and ASearch.IsActive and (FActiveSession.Engine.SearchMatchRowCount > 0) then
  begin
    Row := FActiveSession.Engine.FindNextSearchRow(FLogView.CursorRow - 1, True, MIdx);
    if Row >= 0 then
    begin
      FActiveSession.SearchMatchIdx := MIdx;
      FLogView.JumpToVisibleRow(Row, True);
    end;
  end
  else
    FLogView.Invalidate;

  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
end;

procedure TZLogPane.JumpSearchMatch(ForwardDir: Boolean);
var
  Row, MIdx: Integer;
begin
  if (FActiveSession = nil) or (not FActiveSession.Engine.Search.IsActive) then Exit;
  Row := FActiveSession.Engine.FindNextSearchRow(FLogView.CursorRow, ForwardDir, MIdx);
  if Row >= 0 then
  begin
    FActiveSession.SearchMatchIdx := MIdx;
    FLogView.JumpToVisibleRow(Row, True);
    if Assigned(FOnStateChanged) then
      FOnStateChanged(Self);
  end;
end;

procedure TZLogPane.ToggleFollowTail;
begin
  if FActiveSession = nil then Exit;
  FLogView.FollowTail := not FLogView.FollowTail;
end;

procedure TZLogPane.TogglePaused;
begin
  if FActiveSession = nil then Exit;
  FActiveSession.Paused := not FActiveSession.Paused;
  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
end;

procedure TZLogPane.ClearView;
begin
  if FActiveSession = nil then Exit;
  FActiveSession.Engine.ClearViewToEnd;
  FLogView.SyncAfterDataChange(True);
  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
end;

procedure TZLogPane.ResetClearView;
begin
  if FActiveSession = nil then Exit;
  FActiveSession.Engine.ResetClearView;
  FLogView.SyncAfterDataChange(FActiveSession.FollowTail);
  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
end;

procedure TZLogPane.SetEncoding(AEncoding: TLogEncoding);
begin
  if FActiveSession = nil then Exit;
  FActiveSession.Engine.SetEncoding(AEncoding);
  FLogView.SyncAfterDataChange(FActiveSession.FollowTail);
  if Assigned(FOnStateChanged) then
    FOnStateChanged(Self);
end;

end.
