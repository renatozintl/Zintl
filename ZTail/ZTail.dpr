program ZTail;

{$R 'assets\ZTail.res'}

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Forms,
  ZTail.Theme in 'src\ZTail.Theme.pas',
  ZTail.Icons in 'src\ZTail.Icons.pas',
  ZTail.Settings in 'src\ZTail.Settings.pas',
  ZTail.EventLog in 'src\ZTail.EventLog.pas',
  ZTail.LogEngine in 'src\ZTail.LogEngine.pas',
  ZTail.Formatters in 'src\ZTail.Formatters.pas',
  ZTail.Controls in 'src\ZTail.Controls.pas',
  ZTail.TabBar in 'src\ZTail.TabBar.pas',
  ZTail.LogView in 'src\ZTail.LogView.pas',
  ZTail.Inspector in 'src\ZTail.Inspector.pas',
  ZTail.HighlightDlg in 'src\ZTail.HighlightDlg.pas',
  ZTail.EventLogDlg in 'src\ZTail.EventLogDlg.pas',
  ZTail.LogPane in 'src\ZTail.LogPane.pas',
  ZTail.MainForm in 'src\ZTail.MainForm.pas';

var
  MainFrm: TZMainForm;

begin
  Application.Initialize;
  Application.MainFormOnTaskbar := True;
  Application.Title := 'ZTail - Desenvolvido por ZINTL';
  Application.CreateForm(TZMainForm, MainFrm);
  MainFrm.OpenCommandLineFiles;
  Application.Run;
end.
