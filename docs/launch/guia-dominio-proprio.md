# Guia — domínio próprio para o Remédio na Hora

Hoje o app vive em `https://remedios-app-flutter.vercel.app`. Um domínio
próprio (`remedionahora.com.br`, por exemplo) é o que faz o produto parecer
"de verdade" para quem compra: link memorável para divulgar, e2e em cartões
digitais, e a URL nos Termos de Uso deixa de ser de provedor gratuito.

Este guia assume Vercel (deploy atual). Passos em ordem; nada aqui exige
escrever código além de 3 constantes no final.

## 1. Escolher e registrar o domínio

**Onde registrar (escolha um):**

| Registradora | Domínio | Custo aprox. | Observação |
| --- | --- | --- | --- |
| registro.br | `*.com.br` | ~R$ 40/ano | Domínio brasileiro, confiança alta para público de saúde; pagamento em BRL, PIX/boleto |
| Cloudflare Registrar | `*.com` | ~US$ 10/ano | Preço sem markup; DNS rápido e gratuito |
| Namecheap / GoDaddy | `*.com` | ~US$ 12–15/ano | Suporte em português (GoDaddy) |

**Dicas de nome:**
- Verifique disponibilidade de `remedionahora.com.br` e `remedionahora.com`
  (o nome do produto é "Remédio na Hora" — sem acento no domínio).
- Registrar os dois (.com.br e .com) e redirecionar um para o outro evita
  que alguém "campe" o par — mas só o principal precisa ficar no Vercel.
- O `.com.br` exige CPF ou CNPJ do titular no registro.br.

## 2. Apontar o domínio para a Vercel

1. Vercel → projeto `remedios-app-flutter` → **Settings → Domains → Add**.
2. Digite o domínio (ex.: `remedionahora.com.br`) e, se quiser, também
   `www.remedionahora.com.br`.
3. A Vercel mostra os registros DNS a criar. Na registradora, crie:
   - **APEX** (`remedionahora.com.br`): registro `A` para `76.76.21.21`.
   - **www**: registro `CNAME` para `cname.vercel-dns.com`.
4. (registro.br) DNS: "Registros" → adicionar os dois itens acima. A
   propagação costuma levar de minutos a ~2 h.
5. A Vercel valida sozinha e emite o certificado HTTPS automaticamente
   (Let's Encrypt). Sem passo manual de SSL.

**Confirmação:** `https://remedionahora.com.br/#/landing` abre a landing e
`https://remedionahora.com.br` abre o app normal.

## 3. O passo que quebra a IA se esquecido — allowlist do Worker

O app web chama o proxy de IA direto do navegador:

```
https://remedios-ai-proxy.alexsantossp71.workers.dev/v1/chat/completions
```

O Worker valida o header `Origin` contra a variável de ambiente
`ALLOWED_ORIGINS` (config externa ao repo — dashboard do Cloudflare).
Hoje a lista tem as origens publicadas: `alexsantossp71-lgtm.github.io` e
`remedios-app-flutter.vercel.app`.

- [ ] Cloudflare Dashboard → Workers → `remedios-ai-proxy` → Settings →
      Variables → `ALLOWED_ORIGINS` → **adicionar o novo domínio**
      (`https://remedionahora.com.br`) junto dos existentes (não substituir).
- [ ] Save & Deploy do Worker.
- [ ] Testar em produção: abrir o app no novo domínio e disparar uma leitura
      de receita (se der 403 no console, a origem ainda não está na lista).

## 4. Atualizar as constantes do app (código, ~3 linhas)

Com o domínio no ar, atualize e suba:

1. **API das funções serverless** — `lib/services/ai_proxy_client.dart`
   (chamadas fixas `https://remedios-app-flutter.vercel.app$path`): trocar
   para o novo domínio (ou usar `Uri.base` no web — avaliar).
2. **`nativeOrigin`** no mesmo arquivo (`ai_proxy_client.dart`): origem
   publicada usada em clientes nativos — trocar para o novo domínio.
3. **Termos** — `lib/core/legal/terms_of_use.dart` e
   `docs/legal/termos-de-uso.md`: citar o domínio na identificação.
4. `web/index.html`: URLs canônicas/OG (`og:url`, `og:image`) apontando para
   o novo domínio.
5. Opcional: `web/manifest.json` está desatualizado (nome/theme) — atualizar
   no mesmo commit (nome "Remédio na Hora", theme `#0F766E`).

## 5. Checklist final do domínio

- [ ] `https://remedionahora.com.br` abre o BootLoader normal (cofre OK).
- [ ] `https://remedionahora.com.br/#/landing` abre a landing.
- [ ] `https://remedionahora.com.br/#/termos` abre os Termos de Uso (rota
      pública — é a URL a citar na Play Store).
- [ ] `www.` redireciona para o apex.
- [ ] HTTP → HTTPS redireciona (a Vercel faz por padrão).
- [ ] Leitura de receita por foto funciona no novo domínio (Worker
      allowlisted — seção 3).
- [ ] Termos citam o novo domínio (tela do app e docs).
- [ ] `remedios-app-flutter.vercel.app` continua funcionando (a Vercel
      mantém o alias; considerar redirecionar 301 para o domínio novo —
      Settings → Domains → redirecionamento).

## Custo total estimado

| Item | Custo |
| --- | --- |
| Domínio `.com.br` | ~R$ 40/ano |
| Domínio `.com` (opcional) | ~R$ 60/ano |
| Vercel Hobby (atual) | R$ 0 |
| Cloudflare Worker (atual) | R$ 0 (plano free) |
| Sentry plano developer | R$ 0 |
| **Total para "produto com domínio"** | **~R$ 100/ano** |
