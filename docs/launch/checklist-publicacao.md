# Checklist de publicação — Remédio na Hora

Plano para levar o app do "software maduro" ao "produto vendável" (item 3 do
plano de venda). Marque cada item ao concluir. A referência do que JÁ está
pronto no código está em cada seção — a maioria dos itens é configuração de
conta/serviço, não desenvolvimento.

## 0. Pré-lançamento — qualidade (depende de desenvolvimento)

- [ ] Re-diagnosticar o "consultor de horários" com caso real (autorizado;
      parâmetros atuais: `maxTokens 1100`, `temperature 0.2`, `maxModels 3`,
      timeout 45s em `lib/services/ai_service.dart`).
- [ ] Caçar o erro visual reportado no mobile web (reproduzir com viewport
      390×844 nos fluxos principais).
- [ ] Design review nas modalidades: celular / tablet / desktop × tema claro
      e escuro (landing e Termos já responsivos; varrer o app inteiro).
- [ ] `flutter analyze` limpo, `flutter test` verde (baseline: 553 + novos),
      build web OK, CI 5/5.

## 1. Monitoramento de erros (Sentry) — CÓDIGO JÁ PRONTO

O app já tem Sentry totalmente integrado (`lib/core/observability.dart`,
P3-2 da auditoria): redação de PII/PHI antes do envio, sem IP/headers/user,
`maxBreadcrumbs` limitado, e **gate por consentimento** — só envia se o
visitante clicou "Aceitar todos" no banner. Hoje está dormente apenas por
falta do DSN.

- [ ] Criar conta em sentry.io (plano developer gratuito) e criar projeto
      "Flutter".
- [ ] Copiar o DSN do projeto (`https://<key>@o<org>.ingest.sentry.io/<id>`).
- [ ] Adicionar o DSN ao build do Vercel: Project Settings → Environment
      Variables → `SENTRY_DSN` (não é segredo de servidor, mas mantenha fora
      do repo; o app o lê via `--dart-define` — ver
      `.github/workflows/*deploy*` para injetar `--dart-define=SENTRY_DSN=$SENTRY_DSN`
      no `flutter build web --release`).
- [ ] Conferir no painel do Sentry: os erros chegam **só** de sessões com
      "Aceitar todos" e **nada de conteúdo clínico** aparece (a redação é
      testada em `lib/core/observability.dart` — `redactPii`).
- [ ] (Opcional) Alertas por e-mail para novos issues.

## 2. Domínio próprio — GUIA SEPARADO

- [ ] Seguir `docs/launch/guia-dominio-proprio.md` (registro de domínio, DNS
      no Vercel, allowlist do Worker de IA, atualização dos termos).
- [ ] Pós-troca: validar produção com o novo domínio (landing, boot, cofre,
      OCR de receita, consultor, interações).

## 3. Termos de uso e legal — FEITO, falta preencher dados

- [x] Termos de Uso completos dentro do app (Perfil → Sobre o app;
      fonte única `lib/core/legal/terms_of_use.dart`) com aviso de saúde,
      IA auxiliar, LGPD art. 18, arrependimento CDC art. 49.
- [x] Landing page `#/landing` com aviso médico, FAQ e link dos Termos.
- [x] Documento espelhado em `docs/legal/termos-de-uso.md`.
- [ ] Preencher 【…】 do `docs/legal/termos-de-uso.md` (nome completo, CPF ou
      CNPJ, endereço, e-mail de suporte, domínio) e atualizar as constantes
      `kResponsibleName`/`kResponsibleContact` + versão/data em
      `lib/core/legal/terms_of_use.dart`.
- [ ] Definir o canal real de suporte (e-mail dedicado recomendado) e citá-lo
      nos Termos e na landing.
- [ ] Se optar por vender com conta/sincronização (item 2 do plano):
      revisar Termos (item 4/6) e o aviso de privacidade para refletir o
      tratamento em servidor.

## 4. Play Store (Android) — a publicação "de verdade"

O app é Flutter, então pode gerar APK/AAB nativo além do web. Requisitos e
ordem sugerida:

- [ ] Conta Google Play Console (taxa única de US$ 25).
- [ ] `flutter build appbundle --release` (assinatura: gerar keystore próprio,
      guardar senha com backup — a assinatura define a identidade do app
      para sempre).
- [ ] Ficha da loja: nome, descrição curta/completa, ícone 512×512, banner,
      screenshots (mín. 2; capturar de celular real, tema claro), categoria
      "Medicina" / "Saúde e fitness".
- [ ] **URL da Política de Privacidade (obrigatória)**: apontar para a
      página de privacidade — opção simples: publicar o conteúdo do aviso de
      privacidade + Termos numa rota pública do site (ex.: `#/termos`) ou num
      Notion/Google Docs público; ideal: rota própria no app.
- [ ] Classificação de conteúdo (questionário IARC) e declaração " Saúde":
      apps de saúde podem exigir declarações extras — o app não faz
      diagnóstico nem vende medicamento (defesa nos Termos §2).
- [ ] Declaração de dados do Play Console (o app coleta? Não coleta dados
      pessoais fora do aparelho; telemetria Sentry opcional e redacionada —
      responder "não coleta" ou declarar o mínimo, coerente com os Termos).
- [ ] Teste interno primeiro (faixa de testadores), depois produção fechada,
      depois produção aberta.
- [ ] Prazo mental: primeira revisão do Google para apps de saúde pode levar
      dias úteis — não prometer data de lançamento antes de passar.

Alternativas/adições:
- [ ] Web app "instalável" (PWA): `web/manifest.json` está desatualizado
      (nome/theme errados) — atualizar nome para "Remédio na Hora" e
      theme_color para a paleta V5 (`#15857A`/`#0F766E`) antes de divulgar.
- [ ] iOS: exige Mac + conta Apple Developer (US$ 99/ano) — decidir depois
      da tração Android/web.

## 5. Monetização (item 2 do plano — decisão pendente)

- [ ] Decidir o modelo: sem conta/sincronização → venda "as is" (preço
      único/assinar via mercadopago/kit de compra direta) OU construir conta
      + sincronização (muda preço e público; aumenta muito a responsabilidade
      legal e o custo de operação).
- [ ] A landing não promete nada de preço hoje — ao decidir, adicionar a
      seção de preço na landing e o item 10 dos Termos é atualizado.
- [ ] Nota fiscal / MEI: para vender no Brasil formalmente, avaliar abrir
      MEI (atividade de desenvolvimento de software) — emite NF para
      clientes e protege o CNPJ.

## 6. Pós-lançamento

- [ ] Sentry ativo + revisão semanal de issues no primeiro mês.
- [ ] Canal de suporte monitorado (responder em até X dias — prometer só o
      que consegue cumprir).
- [ ] Backup do repositório (GitHub já é o backup; manter CI verde).
- [ ] Coletar feedback dos primeiros usuários antes de investir em item 2
      (conta/sincronização) — o pedido mais frequente deve guiar o roadmap.

## Ordem sugerida para "começar a vender"

1. Fechar os 2 defeitos reportados (seção 0) — sem isso, não divulgue.
2. Preencher os dados do fornecedor nos Termos (seção 3).
3. Ativar Sentry (seção 1) — 30 minutos, protege a reputação.
4. Registrar domínio e trocar de `vercel.app` (seção 2).
5. Publicar na Play Store em faixa de testes (seção 4) enquanto o domínio
   assenta.
6. Divulgar (landing `#/landing` pronta para isso) e só então decidir preço
   (seção 5) com feedback real.
