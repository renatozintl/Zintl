# ZTail — Desenvolvido por ZINTL

> **Desenvolvido por ZINTL** • 100% Freeware • Executavel unico nativo Win64

Visualizador de logs em tempo real inspirado em BareTail / SnakeTail, 100% freeware, nativo Win64 em **um unico executavel** (`bin\ZTail.exe`), sem dependencias externas e sem travar arquivos em uso.

## Recursos (v1.0)
- **Executavel unico nativo (Delphi 11 VCL Win64)**: leve (~4,5 MB), ~19 MB de RAM, abertura instantanea, configuracao salva automaticamente em `%APPDATA%\ZINTL\ZTail\ZTail.json`.
- **Tema Escuro (Dark) e Claro (Light)** com barra de titulo nativa do Windows 10/11 (`Ctrl+Shift+D`).
- **Multiplas Abas + Split View**:
  - Abas customizadas com indicador de atividade em segundo plano (verde-agua = novas linhas; vermelho = erro/alerta).
  - Visualizacao dividida (**Lado a Lado** ou **Empilhada**, `Ctrl+\`) com paineis totalmente independentes — inclusive permitindo abrir o mesmo log com filtros diferentes em cada lado.
  - **Drag & Drop** de um ou varios arquivos direto na janela ou no painel desejado, alem de abertura por linha de comando (`ZTail.exe app.log api.log`).
- **Motor para Arquivos Gigantes (GBs)**:
  - Leitura em blocos com indice de offsets `Int64` e cache LRU de 1 MB (250.000 linhas indexadas em ~35 ms).
  - **Zero lock de arquivo**: nunca bloqueia gravacao, truncate ou rotacao por outros processos.
  - Deteccao automatica de **rotacao e truncate** (reabre e recarrega automaticamente) e **encoding** (`Auto UTF-8 / fallback ANSI 1252`, `UTF-8`, `ANSI`, `UTF-16 LE/BE`).
- **Windows Event Viewer em Tempo Real (`Ctrl+E`)**:
  - Leitura nativa via `wevtapi.dll` (zero dependencias externas) de logs classicos (`Application`, `System`, `Security`, `Setup`) e de todos os canais operacionais do Windows (PowerShell, TaskScheduler, Defender, IIS, etc.).
  - Funciona em abas normais e no Split View com filtros, destaques automaticos (`ERROR`/`WARN`/`INFO`), bookmarks e **Inspetor XML** automatico para cada evento.
- **Destaques por Cor & Perfis**:
  - Perfis salvos em JSON (`Padrao (Logs Gerais)`, `HTTP / API`, `SQL / Banco de Dados`) com gerenciador completo (`Ctrl+H`), suporte a texto ou Regex, linha inteira ou trecho, cores Dark/Light independentes e importar/exportar JSON.
- **Filtro em Tempo Real + Busca Avancada + Bookmarks**:
  - Filtro instantaneo (`Ctrl+Shift+F`) com Texto, Regex (`.*`), Maiusculas (`Aa`), Inverter/Excluir (`!=`) e Somente Bookmarks (`BM`).
  - Busca (`Ctrl+F`) com contagem de ocorrencias, realce inline e navegacao `F3` / `Shift+F3`.
  - Bookmarks clicando na margem esquerda ou com `Ctrl+F2` (`F2` / `Shift+F2` para navegar).
  - Copiar ou exportar linhas filtradas/visiveis para arquivo `.log`.
- **Inspetor de Linha com Auto-Formatacao JSON e XML (`Ctrl+I`)**:
  - Extrai e formata automaticamente payloads **JSON** e **XML** mesmo quando embutidos no meio de uma linha de log (ex.: apos timestamp e `[INFO]`), com syntax highlight e botoes para copiar formatado ou bruto.

## Atalhos Principais
| Atalho | Acao |
| --- | --- |
| `Ctrl+O` | Abrir arquivo(s) de log |
| `Ctrl+E` | Abrir Windows Event Viewer em tempo real |
| `Ctrl+W` | Fechar aba ativa |
| `Ctrl+Tab` / `Ctrl+Shift+Tab` | Alternar abas no painel ativo |
| `Ctrl+\` | Alternar Split View (Off / Lado a Lado / Empilhado) |
| `Ctrl+T` | Ativar / Desativar Seguir Tail |
| `Ctrl+Shift+F` | Focar barra de Filtro em tempo real |
| `Ctrl+F` | Focar barra de Busca |
| `F3` / `Shift+F3` | Proxima / Anterior ocorrencia da busca |
| `Ctrl+F2` | Marcar / Desmarcar Bookmark na linha atual |
| `F2` / `Shift+F2` | Proximo / Anterior Bookmark |
| `Ctrl+H` | Abrir Gerenciador de Perfis de Destaque |
| `Ctrl+I` | Mostrar / Ocultar Inspetor JSON/XML |
| `Ctrl+L` / `Ctrl+Shift+L` | Limpar visualizacao a partir daqui / Restaurar todas as linhas |
| `Ctrl+C` / `Ctrl+Shift+C` | Copiar linhas selecionadas / Copiar JSON ou XML formatado |
| `Ctrl+Shift+D` | Alternar Tema Escuro / Claro |
| `Ctrl+Roda do Mouse` ou `Ctrl++`/`Ctrl+-` | Aumentar / Diminuir tamanho da fonte |

## Compilacao
```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Platform Win64 -Config Release
```
Saida: `bin\ZTail.exe`
