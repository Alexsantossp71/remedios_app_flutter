# ADR 0011 — App monolíngue em português (pt-BR), sem infraestrutura de i18n

- **Status:** ativo
- **Data:** 27/12/2026 (Onda 2 da avaliação pós-3.5.0, item M10)

## Contexto

As strings da interface estão escritas diretamente em português em todas as telas — não há extração para `.arb`, nenhum arquivo de tradução e nenhum provedor de locale além dos delegates padrão do framework. Ao mesmo tempo, o `supportedLocales` declarava `en-US` junto com `pt-BR` (nos dois `MaterialApp` do bootstrap) sem que existisse uma única string traduzida: um visitante com o sistema em inglês recebia textos mistos (labels do framework em inglês, conteúdo do app em português). O custo real dessa declaração era só incongruência — não havia decisão formal sobre idioma nem um caminho documentado para quando a internacionalização se tornar necessária.

## Decision

O app é **monolíngue em português (pt-BR)** — decisão registrada e materializada no código:

1. `supportedLocales` passa a declarar apenas `Locale('pt', 'BR')`, no único builder de `MaterialApp` (consolidação feita no mesmo pacote de mudanças, ADR aplicada em `lib/core/app_bootstrap.dart`);
2. as strings continuam escritas direto em português no código, sem `.arb` nem `intl` de mensagens — a extração agora seria custo de manutenção sem retorno;
3. o caminho de extração futuro fica documentado aqui: quando (e se) houver demanda real de expansão, migrar por tela — extrair as strings de uma tela para `.arb`, adicionar `gen_l10n` ao build, traduzir, subir a tela seguinte — começando pelas telas públicas (landing e Termos), que são a vitrine para outro idioma.

## Consequences

- **Positivo:** telas deixam de misturar labels de framework em inglês com conteúdo em português; o locale declarado reflete o idioma real; o custo de escrever novas telas segue o mesmo (string literal em português).
- **Negativo:** quando a internacionalização for necessária, haverá um esforço de extração proporcional ao número de telas (reduzido pela consolidação do `MaterialApp`, que garante locale único); a decisão deve ser revisitada se o produto passar a mirar público hispanofalante ou lusófono fora do Brasil — os primeiros mercados naturais.
- **Neutro:** os delegates de localização do framework permanecem (datas, números e formatação do Material dependem deles); `initializeDateFormatting('pt_BR')` no boot segue necessário.
