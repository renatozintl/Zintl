# ZINTL — Suíte de Utilitários Freeware Win64

> **Desenvolvido por ZINTL** • 100% Freeware • Executáveis únicos nativos Win64

Coleção de ferramentas nativas leves, rápidas e sem dependências externas, construídas com identidade visual própria (**Dark & Light em Laranja Vibrante**).

## Projetos

| # | Projeto | Descrição | Pasta |
| --- | --- | --- | --- |
| 1 | **ZTail** | Visualizador de logs em tempo real (arquivos gigantes sem lock, abas, Split View, perfis de destaque Regex, filtro/busca, bookmarks, Inspetor JSON/XML e **Windows Event Viewer** ao vivo) | [`ZTail/`](./ZTail) |

## Como compilar
Cada subpasta contém seu próprio script `build.ps1` para gerar o executável único Win64 em `bin\`.

Exemplo (ZTail):
```powershell
cd ZTail
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Platform Win64 -Config Release
```
