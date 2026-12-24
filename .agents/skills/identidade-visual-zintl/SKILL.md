---
name: identidade-visual-zintl
description: >-
  Aplica o sistema de design oficial da ZINTL v2 (Carbon Command Center — estetica moderna
  de ferramentas dev/ops Win64 inspirada no ZTail, com superficies grafite/carbono, dot-grid
  tecnico, navbar translucida, cards Bento com glow, icones vetoriais finos 1.6px e acentos
  em Laranja Vibrante + Ambar Dourado). Use sempre que o usuario pedir para criar ou estilizar
  aplicacoes Delphi (VCL/FMX), paineis web (HTML/CSS), e-mails SMTP, relatorios, diagramas,
  icones ou temas (Dark/Light) com a identidade visual da ZINTL.
---

# Sistema de Design Oficial — ZINTL v2 (*Carbon Command Center*)

Identidade visual proprietária da suíte **ZINTL** (*Utilitários Nativos Win64*), nascida no **ZTail** e expandida para toda a família **Z** (**ZTail**, **ZVisor**, etc.).

## 1. Personalidade e Diferenciação Visual

O visual **ZINTL** tem estética de **ferramenta de engenharia / Command Center moderno** (tipo cockpit técnico, limpo, geométrico e rápido) — **NUNCA** estilo "sistema corporativo tradicional".

### O que DEFINE a cara da ZINTL (faça sempre)
1. **Atmosfera técnica sutil:** no tema escuro, fundo `#0B0D12` com textura bem sutil de **grade pontilhada (*dot-grid*)** e um **halo radial discreto** em Laranja (`rgba(255,115,15,0.08)`) no topo — profundidade sem poluição.
2. **Topbar flutuante translúcida (sem faixa institucional pesada):** cabeçalho em `rgba(17,20,28,0.82)` com `backdrop-filter: blur(12px)`, borda inferior fina de `1px` (`#282F3F`) e navegação por **Segmented Control** (pílula deslizante em `#141720`) integrada no topo.
3. **Cards *Carbon Bento* (sem borda esquerda grossa):** cards com borda fina `1px solid #282F3F`, cantos `12px`, **micro-barra superior de `2px`** ou **ponto de status com *glow* luminoso** (esmeralda `#34D399`, âmbar `#FFBA2E`, coral `#FF5C5C`) e elevação suave no hover (`translateY(-2px)` + borda quente).
4. **Dock de Telemetria unificado (HUD):** em vez de 4 caixas soltas genéricas, agrupar os KPIs numa barra/dock horizontal contínua com divisores verticais finos `1px`, números em **`Cascadia Mono` bold tabular** e barra proporcional de saúde da frota.
5. **Botões com energia Laranja + Ícones Vetoriais Finos (`1.6px`):**
   - CTA principal com gradiente sutil `linear-gradient(135deg, #FF730F, #F97316)` e sombra luminosa (`0 4px 14px rgba(255,115,15,0.28)`).
   - Ações secundárias em superfície `#1E2330` com borda `1px` e **ícones SVG stroke `1.6px` `round`** (mesma linguagem visual de `ZTail.Icons.pas`).
6. **Modais estilo *Command Palette*:** borda `1px` luminosa, sombra profunda, abas internas em **Segmented Control** (pílula) em vez de abas sublinhadas antigas.
7. **Assinatura da suíte:** `Desenvolvido por ZINTL` / `<App> | ZINTL` (adicionar indicação de licença por produto apenas quando aplicável — ex.: `Freeware` no ZTail, badge `FREE` / `PRO` no ZVisor).

### O que EVITAR (anti-padrões que deixam cara corporativa antiga)
- **NÃO** usar faixa sólida chapada com filete grosso de `4px` no cabeçalho ou nos modais.
- **NÃO** usar `border-left: 5px solid` em cards.
- **NÃO** usar botões contornados secos em excesso quando superfícies `#1E2330` / `#EEF0F5` com ícones finos ficam mais modernas.
- **Tema inicial:** iniciar em **Crisp Clean Light** por padrão (preferência do usuário nos apps ZINTL, como no ZTail), sempre oferecendo alternância instantânea de 1 clique (e atalho `Ctrl+Shift+D`) para o **Carbon Dark**.

## 2. Símbolo e Família de Ícones

Assets vetoriais em `./resources/marca/`:
- [`simbolo-zintl.svg`](./resources/marca/simbolo-zintl.svg)
- [`logo-zintl-escuro.svg`](./resources/marca/logo-zintl-escuro.svg)
- [`logo-zintl-claro.svg`](./resources/marca/logo-zintl-claro.svg)

Cada utilitário da suíte (**ZTail**, **ZVisor**, etc.) herda a **mesma base** (quadrado arredondado `rx=24%` com gradiente diagonal `#FF730F → #FFBA2E` + **Z** branco arredondado) e adiciona um **distintivo funcional** próprio (ex.: *pulse dot* creme no ZTail; cantos HUD + semáforo esmeralda `#34D399` no ZVisor).

## 3. Paleta Oficial (Dark Carbon & Light Clean)

Tokens CSS completos em [`./references/tokens-interface.css`](./references/tokens-interface.css).

### Modo Escuro — **Carbon Dark** (alternância rápida)
- **Superfícies:** `AppBg #0B0D12` · `PanelBg #11141C` · `ToolbarBg #141720` · `ElevatedBg #1E2330` · `InputBg #0D1017`
- **Bordas:** `Border #3A4356` · `BorderSubtle #282F3F` · `Divider #FF6B00`
- **Textos:** `Primary #F5F8FF` · `Secondary #C2CCDE` · `Muted #8491A8`
- **Acentos:** `Orange #FF730F` · `OrangeHover #FF9138` · `OrangeSoft #42200A` · `Amber #FFBA2E`
- **Semânticas:** `OK #34D399` · `Warn #FFBA2E` · `Error #FF5C5C` · `Info #60AFFF`

### Modo Claro — **Crisp Clean Light** (padrão inicial)
- **Superfícies:** `AppBg #F6F7FA` · `PanelBg #FFFFFF` · `ElevatedBg #EEF0F5` · `InputBg #FFFFFF`
- **Bordas:** `Border #C4CCDA` · `BorderSubtle #DCE2EC`
- **Textos:** `Primary #0F172A` · `Secondary #374151` · `Muted #64748B`
- **Acentos:** `Orange #EA580C` · `OrangeHover #F97316` · `OrangeSoft #FFEDD5` · `Amber #D97706`
- **Semânticas:** `OK #059669` · `Warn #D97706` · `Error #DC2626` · `Info #2563EB`

### Sintaxe (Logs, JSON, XML, Código)
- **Dark:** Key `#FF9E44` · String `#86EFAC` · Number `#FFD666` · Bool/Null `#C4B5FD` · Tag `#FF8424` · Attr `#FDE047` · Comment `#7C8AA2`
- **Light:** Key `#C2410C` · String `#15803D` · Number `#B45309` · Bool/Null `#6D28D9` · Tag `#EA580C` · Attr `#A16207` · Comment `#94A3B8`

## 4. Tipografia Oficial

- **Interface (UI):** `'Segoe UI Variable Text', 'Segoe UI', Tahoma, system-ui, sans-serif`
- **Dados / Logs / Telemetria / Código:** `'Cascadia Mono', 'JetBrains Mono', Consolas, monospace` (`font-variant-numeric: tabular-nums`)

## 5. E-mails HTML e Aplicações Delphi

- **E-mails HTML:** barra superior gradiente fina `3px` (`#FF730F → #FFBA2E`), cabeçalho compacto em `#11141C` com badge de severidade com ponto luminoso, grade técnica de metadados em monospace e rodapé `Desenvolvido por ZINTL`.
- **Delphi VCL/FMX:** barra de título nativa Dark via `DwmSetWindowAttribute(DWMWA_USE_IMMERSIVE_DARK_MODE)`, paleta `TZThemePalette`, ícones vetoriais GDI+ `1.6px` (`DrawVectorIcon` / `DrawBrandLogoGP`).
