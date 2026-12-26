# Changelog

## [3.7.0](https://github.com/Alexsantossp71/remedios_app_flutter/compare/v3.6.0...v3.7.0) (2026-12-26)


### Features

* **observability:** capturador global de erros independente do Sentry (M3) ([69170be](https://github.com/Alexsantossp71/remedios_app_flutter/commit/69170be99fe5bffa8748ffb68ecf414ef8232e1e))


### Bug Fixes

* **ci:** primeiro ciclo de correcoes da onda 2 — assinaturas do SDK ([326d02c](https://github.com/Alexsantossp71/remedios_app_flutter/commit/326d02cd018fd17aaff49b07cc0c6bbfb3502829))
* **ci:** total de cobertura calculado fora do pipe do awk (M4) ([b2f84bc](https://github.com/Alexsantossp71/remedios_app_flutter/commit/b2f84bc93f9ae78fdf32df45ae8a483399a007e9))
* **consultation:** reverter status limpa returnDate herdado em vez de lancar ([a9a9ae4](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a9a9ae4e8dcb05f110a6a90761e013fae37bacb8))

## [3.6.0](https://github.com/Alexsantossp71/remedios_app_flutter/compare/v3.5.0...v3.6.0) (2026-12-26)


### Features

* **backup:** checksum SHA-256 de integridade no envelope do backup ([5944ad8](https://github.com/Alexsantossp71/remedios_app_flutter/commit/5944ad8237e0b8d5e8151fa4b55d6e12c9778da8))
* **backup:** prévia do conteúdo real antes de restaurar ([e9592b5](https://github.com/Alexsantossp71/remedios_app_flutter/commit/e9592b5c67d39b91816d0ebb958766d3813ad488))
* **reminders:** status verificável dos lembretes do sistema ([f361a1a](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f361a1a47552a8d2fd2b39e0968b03792f2051ee))


### Bug Fixes

* **reminders:** CTA do banner em closures — VoidCallback não aceita Future ([401899b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/401899bbf00ffa5465887538ac0f83d86701c084))
* **reminders:** CTA do banner pede a permissão direto — API correta da v20.1.0 ([976ad2b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/976ad2b2e1d2f3a25dbbb0586cdf31aad1abb9de))

## [3.5.0](https://github.com/Alexsantossp71/remedios_app_flutter/compare/v3.4.0...v3.5.0) (2026-12-25)


### Features

* **boot:** carregamento 0-100% em toda abertura + fix do splash 12s ([ebd319f](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ebd319f511439697514f233fd74baad14c6922a4))
* **boot:** para em 100% e mostra Entrar/Demo — WelcomeScreen removida ([1cd5060](https://github.com/Alexsantossp71/remedios_app_flutter/commit/1cd5060ee1c5fa5d47427ff0a798d8d60c6aea2b))
* **brand:** produto renomeado para Meus Remédios — resolve conflito de nome (F2) ([8859d17](https://github.com/Alexsantossp71/remedios_app_flutter/commit/8859d178581e152a390ce755e4f7175543610f1c))
* **crypto:** criptografia em repouso nas plataformas nativas — iOS, macOS, Windows e Linux ([23f5a4c](https://github.com/Alexsantossp71/remedios_app_flutter/commit/23f5a4ce11910a02465c55b72ac30753a1e11cd7))
* **dados:** apagar meus dados remove o cofre e reinicia como novo aparelho ([c5e78ab](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c5e78abe7c76cea29f92ac2f4524c10a5369bd1c))
* **design:** 2-column grid, dedup hero, absolute time, empty CTA ([6f23c3a](https://github.com/Alexsantossp71/remedios_app_flutter/commit/6f23c3af1e0a4c76825414dc32f27e13482100e0))
* **design:** CPF demo, save full-width, dose labels, stat consistency ([2ac7786](https://github.com/Alexsantossp71/remedios_app_flutter/commit/2ac77864435a15480e7d05a6f1dbdff1dea735bc))
* **design:** dose icon, grid ratio, upcoming consult, menu tooltip ([40bfae4](https://github.com/Alexsantossp71/remedios_app_flutter/commit/40bfae49e23eb2c8b8cde1fea28803bedb3229f0))
* **design:** Perfil 2-column form + input label padding ([ab7dd57](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ab7dd576299d83363f5d0f8bae61e90bec702814))
* **design:** scrollbars + DoseCard hover elevation ([60432bd](https://github.com/Alexsantossp71/remedios_app_flutter/commit/60432bd4e19e6221a912349999fbd3a36e8b2b9a))
* **desktop:** barra lateral com abas + seção Registros (Médicos, Exames, Laudos, Planos, Progresso) ([e049888](https://github.com/Alexsantossp71/remedios_app_flutter/commit/e0498883570ae8ea8a8697c410ed058b01fff4b1))
* **desktop:** barra lateral sem cabeçalhos de seção e sem chevron ([bbcae7e](https://github.com/Alexsantossp71/remedios_app_flutter/commit/bbcae7e872406af6ea53c1d27f189dd2f758411d))
* **desktop:** Registros abrem dentro do shell com a lateral visível ([24dcf34](https://github.com/Alexsantossp71/remedios_app_flutter/commit/24dcf34c3f22949061a16bb5cbeb5ebf767dc6b7))
* **ia:** gerenciador de provedores em src/ai/ com Groq na cadeia ([6dd3162](https://github.com/Alexsantossp71/remedios_app_flutter/commit/6dd3162fe1da59e7fff818dcde5aa223765d7e2b))
* **ia:** histórico das checagens de interações salvo automaticamente ([0fa4fce](https://github.com/Alexsantossp71/remedios_app_flutter/commit/0fa4fceb985151199dbdb2bd5cc87121c146336b))
* **launch:** landing #/landing, Termos de Uso no app e checklist de publicação ([467b9f6](https://github.com/Alexsantossp71/remedios_app_flutter/commit/467b9f641859288cd156d200fa186661e8f2865b))
* **legal:** rota publica #/termos e PWA manifest do produto ([ddc8b89](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ddc8b89e243b2bec07f3c21b362c4849e50b0e63))
* **navegacao:** Registros por uso recente e bloqueio do cofre no web ([20e591e](https://github.com/Alexsantossp71/remedios_app_flutter/commit/20e591e70f336f9bb18398f2569e066099b3356c))
* **onboarding:** contatos de emergência no convite inicial e consentimento de cookies ([6f727f0](https://github.com/Alexsantossp71/remedios_app_flutter/commit/6f727f06f0a861c61f74c4f7201f6e7c9601fb86))
* **perfil:** convite para preencher o perfil logo após criar o cofre ([5cc3441](https://github.com/Alexsantossp71/remedios_app_flutter/commit/5cc34416ad0e620dd5ff013223c12b3538c072b4))
* **receita:** medico lido por IA quando o OCR nao le carimbo/assinatura ([cc72e1b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/cc72e1b16155fe1dac13af2c4d8475aae3d33c10))
* **vault:** PIN de 6 dígitos na criação do cofre ([3279870](https://github.com/Alexsantossp71/remedios_app_flutter/commit/327987016e110fc99f66efdb8b8b250716b725cf))
* **vault:** PIN só na 1ª interação no aparelho ou recuperação de backup ([d346a0c](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d346a0c89c912b69f704ecaa5a7e3df8d4e4474f))


### Bug Fixes

* 'frequency': 'daily' (Amoxicilina é daily com 3 dose_times: 8h, 16h, 0h = 8/8h dentro de daily). ([a4e9f26](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a4e9f26dd799809d86389816e08090b1feed7caf))
* **a11y:** gate sem autofill de senha — elimina nós fantasmas na semântica ([88826b5](https://github.com/Alexsantossp71/remedios_app_flutter/commit/88826b5ca850a1769de3459103f97f79023525df))
* **a11y:** onboarding monta a coluna inteira — botões da dobra na semântica ([8aad4ff](https://github.com/Alexsantossp71/remedios_app_flutter/commit/8aad4ffb1f3160399e6ba63ee08a775120c6fad4))
* **ai:** corrige timeouts na checagem de interações ([8f8427c](https://github.com/Alexsantossp71/remedios_app_flutter/commit/8f8427ccb006474ca0066129cb1ae04b2489fdd2))
* **analyze:** remove dead null-aware em prescriberName ([c1aad77](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c1aad77e9f3148fb96bdc45961d68c6fb827a3a2))
* **backup:** senha mínima de 6 caracteres + alerta exibido por inteiro ([761c68c](https://github.com/Alexsantossp71/remedios_app_flutter/commit/761c68cbe3c58efcd466bc41b371c1157e99222b))
* **ci+crypto:** primeiro ciclo de CI das plataformas nativas — 6 correções ([a70d2d9](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a70d2d9fe44be46f663a9840e1160ed68ca92c05))
* **core:** revisão completa — perda de dados, LGPD e robustez ([4efcc76](https://github.com/Alexsantossp71/remedios_app_flutter/commit/4efcc76606f852299831ef88cb2d7ed82629e8e5))
* cria databaseFactoryWebDemo com SqfliteFfiWebOptions(inMemory: true) que usa o flag nativo da factory web para bancos em memória (sem OPFS, sem persistência). _initDemoDatabase() agora checa kIsWeb e usa databaseFactoryWebDemo.openDatabase('demo.db') em Web, openDatabase(inMemoryDatabasePath) em native. ([ee6f3c1](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ee6f3c1929043bbae8b8417fb2a9e913dac3433f))
* **demo:** match dose_events schema ([cee08f0](https://github.com/Alexsantossp71/remedios_app_flutter/commit/cee08f0743ccae24069ae5316f595b5195629665))
* **demo:** use inMemory factory option for web demo database ([#89](https://github.com/Alexsantossp71/remedios_app_flutter/issues/89)) ([ee6f3c1](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ee6f3c1929043bbae8b8417fb2a9e913dac3433f))
* **demo:** use valid TreatmentFrequency enum value ([#90](https://github.com/Alexsantossp71/remedios_app_flutter/issues/90)) ([a4e9f26](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a4e9f26dd799809d86389816e08090b1feed7caf))
* **design:** constrain Perfil form width + fix streak ([a624906](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a62490674768b888336140653662aba5c0b7952c))
* **design:** consultation notes contrast + QuickAction maxLines + bottom padding ([63bf176](https://github.com/Alexsantossp71/remedios_app_flutter/commit/63bf17670418021e0734e6043686ba3447da3ccf))
* **design:** consultation time, skip color, estoque label, streak copy ([605ef3f](https://github.com/Alexsantossp71/remedios_app_flutter/commit/605ef3f4d1bfad17031ac601d5448af4ca3eb112))
* **design:** dose subtitle + prescriber chip + instructions padding ([1d634d6](https://github.com/Alexsantossp71/remedios_app_flutter/commit/1d634d688b912c8886348b46be97602c0f54fca4))
* **design:** FAB centerDocked → endFloat ([a008809](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a0088095d686f9b81ce3fd78bf89544dea53db89))
* **design:** final 4 fixes for 10/10 ([cbf89f8](https://github.com/Alexsantossp71/remedios_app_flutter/commit/cbf89f840d8b9362cf1918e37b70bf962f557346))
* **design:** grid 2-column ratio fix ([f57de30](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f57de30fe5281c2a8f2b4426293ae7547a69bd58))
* **design:** grid aspect 4.5→3.8 ([66d6966](https://github.com/Alexsantossp71/remedios_app_flutter/commit/66d6966ea6031a32fa10b3a4b4fd01383ba54d99))
* **design:** grid ratio 4.0 + consultation card contrast WCAG AA ([d35ab80](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d35ab8099a18945db6f283e4c2d5b36dfef2545f))
* **design:** hide FAB on Perfil tab + capitalize Penicilina ([efd97f6](https://github.com/Alexsantossp71/remedios_app_flutter/commit/efd97f621fa8aab44c63d5264fcf16c4284e0f83))
* **design:** layout responsivo — dose card sem overflow, vão de 'Em uso' e cards em telas estreitas ([70fc9df](https://github.com/Alexsantossp71/remedios_app_flutter/commit/70fc9dfdff76f0f8698d0fbe83101d668935e32d))
* **design:** mobile web — cabeçalho dos médicos, stats de exames e laudo do demo ([cfefc3a](https://github.com/Alexsantossp71/remedios_app_flutter/commit/cfefc3a4fd5f04bd4aa6ca20594085b32764cba0))
* **design:** Perfil wider form + compact spacing ([c72766b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c72766bc5047cd946baac52a96bd928148a3a146))
* **design:** QuickAction affordance + emergency card timestamp ([ca9bd63](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ca9bd630b3773a56574f8d5ee3023386b1daac64))
* **design:** remove duplicate desktop FAB + Today bottom padding ([a6f85b5](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a6f85b559efc39842822c2e00f6b0183fe34c78e))
* **design:** resolve 7 design audit issues ([#93](https://github.com/Alexsantossp71/remedios_app_flutter/issues/93)) ([d743254](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d7432545340a027ea1dfcb93181e2a9a6b47e034))
* **desktop:** barra lateral mantém o contrato role=tab que o E2E navega ([2c72c24](https://github.com/Alexsantossp71/remedios_app_flutter/commit/2c72c242ee8bb6f9ed8aeca5c2f13e8e8e139442))
* **e2e:** estabiliza cofre + convite de perfil no Playwright ([541ff9f](https://github.com/Alexsantossp71/remedios_app_flutter/commit/541ff9f56d4d2deaf9dbee47acba92c2e4bdbe75))
* **emergencia:** cartão lista todos os contatos de emergência ([b4135d3](https://github.com/Alexsantossp71/remedios_app_flutter/commit/b4135d37744e3bc8170e17d670822db5c3e9b211))
* FloatingActionButtonLocation.centerDocked → endFloat. FAB moves to bottom-right corner. BottomAppBar shape changed from CircularNotchedRectangle (center notch) to AutomaticNotchedShape (right-side notch, barely visible). Content in center of screen no longer overlaps with FAB. ([a008809](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a0088095d686f9b81ce3fd78bf89544dea53db89))
* **ia:** consultor de horários com timeout de 45s por modelo ([7486e0b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/7486e0b9636c5fc95d9d14cbcbb67cba565f2f84))
* **ia:** consultor de horários pela API serverless da Vercel ([223f65b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/223f65b8075774280bf5621bd6dfad1e22dd9183))
* **ia:** reasoning_effort low restaura interações e consultor de horário ([8236db5](https://github.com/Alexsantossp71/remedios_app_flutter/commit/8236db5142bce3e6737e143e52ab94b9a7b10c00))
* **ia:** resposta truncada por orçamento de tokens cai no fallback ([bb18cf4](https://github.com/Alexsantossp71/remedios_app_flutter/commit/bb18cf48e82b27fc97117f4706dab62c6c7fd662))
* **ia:** web sem X-App-Token restaura chamadas CORS do Worker ([4918271](https://github.com/Alexsantossp71/remedios_app_flutter/commit/4918271ce96530fcf17db23a099b8ff29a3ef546))
* **legal:** URL publica #/termos sobrevive a F5 (setUrlStrategy null) ([2efe51c](https://github.com/Alexsantossp71/remedios_app_flutter/commit/2efe51ca023e441c883a79d229952c8db09edfd6))
* **nativo:** segundo ciclo de CI — iOS Keychain, macOS messenger, gradle e testes ([734371c](https://github.com/Alexsantossp71/remedios_app_flutter/commit/734371c27596a8311a5df33774cb3a4759da5cb9))
* **perfil:** auto-save do bloco de emergência + contatos após Observações ([f7e0378](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f7e03785c60c510a46538e7f02b61cd7bec0a120))
* **preset:** 1ª dose do tratamento novo ancora no agora, não em 08h fixo ([9d198bb](https://github.com/Alexsantossp71/remedios_app_flutter/commit/9d198bb90413423e70c9eae992132a44dca6b33a))
* **receita:** leitura do medico por IA na cadeia de provedores da Vercel ([bde1e55](https://github.com/Alexsantossp71/remedios_app_flutter/commit/bde1e55d5da874d96bf59f72a285ee36ed545ea2))
* remove duplicate tooltip parameter ([40e727b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/40e727b9a52c2bdf5ac911dab9172f4d8122ae10))
* **test:** consultas relativas ao agora no teste 320px (elimina bomba-relógio) ([2c0d020](https://github.com/Alexsantossp71/remedios_app_flutter/commit/2c0d020195a35e6a8b39fbac5c5509346354cf62))
* **tratamento:** quem receitou vira opcional — venda livre sem fricção ([b8afcc1](https://github.com/Alexsantossp71/remedios_app_flutter/commit/b8afcc1f014586a131a7bc7edaf11ef0f2a5c137))
* **ui:** ordem fixa nos atalhos de Registros (lateral e card) ([ba62f7d](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ba62f7de31ec0a8591a0b8432d994d57ac89cf32))


### Performance Improvements

* **boot:** catálogo sob demanda + Inter subsetada — primeiro carregamento ~2,75 MB → ~1,6 MB ([a93a946](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a93a9460538aee0fe41e8d0a78db640ce80d8ec2))

## [3.4.0](https://github.com/Alexsantossp71/remedios_app_flutter/compare/v3.3.0...v3.4.0) (2026-11-22)


### Features

* **demo:** real demo mode with in-memory DB and mock data ([#86](https://github.com/Alexsantossp71/remedios_app_flutter/issues/86)) ([3b09306](https://github.com/Alexsantossp71/remedios_app_flutter/commit/3b093069a2ccdc98fb9c79d64cd214f9ed44bb89))

## [3.3.0](https://github.com/Alexsantossp71/remedios_app_flutter/compare/v3.2.0...v3.3.0) (2026-11-22)


### Features

* auditoria v4 quick wins (P0 + P1 + P2) ([#81](https://github.com/Alexsantossp71/remedios_app_flutter/issues/81)) ([baa49f7](https://github.com/Alexsantossp71/remedios_app_flutter/commit/baa49f721c903745cb73a702beb6c3829939f100))
* **sentry:** pass SENTRY_DSN as --dart-define in the Vercel build ([#78](https://github.com/Alexsantossp71/remedios_app_flutter/issues/78)) ([6ceb364](https://github.com/Alexsantossp71/remedios_app_flutter/commit/6ceb3647bb127728300b64fe2f0666079414c468))


### Bug Fixes

* **sentry:** pass SENTRY_DSN via GitHub Actions env (Vercel Secret can't be pulled by local CLI) ([#80](https://github.com/Alexsantossp71/remedios_app_flutter/issues/80)) ([ed4f8b7](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ed4f8b73b591f2973003f79a25b259ecad77eca6))

## [3.2.0](https://github.com/Alexsantossp71/remedios_app_flutter/compare/v3.1.0...v3.2.0) (2026-11-20)


### Features

* **observability:** Sentry wiring with PII/PHI scrubbing, dormant by default (P3-2) ([#76](https://github.com/Alexsantossp71/remedios_app_flutter/issues/76)) ([f333582](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f3335829e0e6cb85677b5f12fe9d69e3a4a5795d))

## [3.1.0](https://github.com/Alexsantossp71/remedios_app_flutter/compare/v3.0.0...v3.1.0) (2026-11-20)


### Features

* **a11y+marca:** crachá do médico, carteirinha do plano e jardim da adesão ([0f8bbaf](https://github.com/Alexsantossp71/remedios_app_flutter/commit/0f8bbafe55ca84ba8a053cea6917b1bf82c385d3))
* **a11y+marca:** crachá do médico, carteirinha do plano e jardim da adesão ([620b2ba](https://github.com/Alexsantossp71/remedios_app_flutter/commit/620b2baf77241a5c47522dbf429b05bf7cafaa03))
* ações do DoseCard em botões circulares verde/vermelho com borda por estado ([40c9610](https://github.com/Alexsantossp71/remedios_app_flutter/commit/40c9610023bb836194b7aef02788af7e6116b3ca))
* ações do DoseCard em botões circulares verde/vermelho com borda por estado ([b3aaca2](https://github.com/Alexsantossp71/remedios_app_flutter/commit/b3aaca27407e258f217bdbd318630c7fa60210aa))
* add health plan card capture, user profile and CRM lookup ([5ba8480](https://github.com/Alexsantossp71/remedios_app_flutter/commit/5ba848002d07b58c79b12edd5e1f9c2f06dea3f5))
* add health plan catalog with plans screen and profile integration ([49bfbca](https://github.com/Alexsantossp71/remedios_app_flutter/commit/49bfbcad7bc2421dd98d52f72c63ff97e323fbef))
* add quick-pick 08:00/12:00/18:00 dose time chips in treatment form ([d377968](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d377968d86c58f2a1f746e62ff2da035d6ed5f38))
* Add Vercel deployment configuration and GitHub Actions workflow ([afda6c5](https://github.com/Alexsantossp71/remedios_app_flutter/commit/afda6c5df7066d5bc02c7e9c6d4e7d76f7478bba))
* **ai:** ferramentas de IA do PWA React no Flutter via proxy Cloudflare ([#31](https://github.com/Alexsantossp71/remedios_app_flutter/issues/31)) ([2937b65](https://github.com/Alexsantossp71/remedios_app_flutter/commit/2937b6542c52904ed1cf111a4592027bd936ae50))
* **backup:** exportar e restaurar todos os dados em JSON ([d0e35a7](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d0e35a7d251612cbbdb563b3982249906e5386de))
* **backup:** exportar e restaurar todos os dados em JSON ([df389c7](https://github.com/Alexsantossp71/remedios_app_flutter/commit/df389c744db7429cbcd2c36009db33fbc3755e27))
* cadastro de médico no padrão tratamentos — receita (nome+CRM), CRM CREMESP e endereço via OSM ([a6db75c](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a6db75ca60a30a457d6ce4a5108c49524671958f))
* cadastro de médico no padrão tratamentos (receita, CRM e endereço OSM) ([79eb6ff](https://github.com/Alexsantossp71/remedios_app_flutter/commit/79eb6ffe08a651d0e6c147c02213e7109e2d0242))
* cadastro facilitado — código de barras + presets de horário ([5a45029](https://github.com/Alexsantossp71/remedios_app_flutter/commit/5a450296a841ceffbe3064f9021705a53818c94a))
* cadastro pela foto do receituário (OCR no servidor) ([eeb7aec](https://github.com/Alexsantossp71/remedios_app_flutter/commit/eeb7aec58d49c83560a93f4330b9916dd9d805f0))
* cadastro pela foto do receituário (OCR no servidor) ([4b0c11d](https://github.com/Alexsantossp71/remedios_app_flutter/commit/4b0c11d407f75ba072d55e9e18f6867f555aef27))
* cadastro por código de barras com o catálogo local ([0714b4b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/0714b4b631a6fb004956dc239d03106c6df1eba8))
* **cartão:** condições crônicas no cartão de emergência + compartilhar como imagem ([#26](https://github.com/Alexsantossp71/remedios_app_flutter/issues/26)) ([71a6458](https://github.com/Alexsantossp71/remedios_app_flutter/commit/71a6458ded0d58b6b8540d2be2bf4bfdc776137a))
* **ci:** multi-OS matrix, Playwright e2e workflow, Release-Please (P3-1, P3-3, P3-4) ([#72](https://github.com/Alexsantossp71/remedios_app_flutter/issues/72)) ([733130a](https://github.com/Alexsantossp71/remedios_app_flutter/commit/733130a5be6c95eb51c5389f85bd0e70bf27113a))
* conferência da receita sugere entrada do catálogo ANVISA ([9f48910](https://github.com/Alexsantossp71/remedios_app_flutter/commit/9f4891006bf503a57b760fc4f3f12bdf79271cd8))
* conferência da receita sugere entrada do catálogo ANVISA + primeira execução real da suíte (9 bugs corrigidos) ([c79d547](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c79d54764cc0b4b137b1fd56ce6623078f660612))
* conferência gera horários do intervalo e frequência vem da receita ([f9dc10e](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f9dc10e1411266d142e6a55c8d14a8b8bdd707de))
* **create:** menu central "+" com todas as funcionalidades e pergunta manual × foto ([#36](https://github.com/Alexsantossp71/remedios_app_flutter/issues/36)) ([d450793](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d45079396f5851f620762ed53f3e00dc448fe1d0))
* design V3 "Clínico calmo" — tema, dark mode, hierarquia e ilustrações ([c30fe33](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c30fe33fe596ab501f8be82ec3e940137596a313))
* design V3 "Clínico calmo" — tema, dark mode, hierarquia e ilustrações ([dcc8f40](https://github.com/Alexsantossp71/remedios_app_flutter/commit/dcc8f4084817769fdf970f88c0d7d7e4faafb873))
* **design:** identidade visual do PWA React no Flutter — tema V5 + design system ([#29](https://github.com/Alexsantossp71/remedios_app_flutter/issues/29)) ([6454208](https://github.com/Alexsantossp71/remedios_app_flutter/commit/6454208e2e3e1f6e3ed9de280912b2499542de56))
* **design:** RxKit — tokens, componentes compartilhados e cores 100% semânticas ([777af81](https://github.com/Alexsantossp71/remedios_app_flutter/commit/777af8106ab5cb9132301ca4419bfb9568212bf8))
* **design:** RxKit — tokens, componentes compartilhados e cores semânticas ([5a3f940](https://github.com/Alexsantossp71/remedios_app_flutter/commit/5a3f94041aa0607d77297ef0dc64a43e7b129be5))
* **design:** Tratamentos, Consultas e Perfil migram para o design system V5 ([#30](https://github.com/Alexsantossp71/remedios_app_flutter/issues/30)) ([971836a](https://github.com/Alexsantossp71/remedios_app_flutter/commit/971836a20cc0b88fb0f38c8d82bde2983fa7ecf9))
* **di:** introduce get_it service locator for testable bootstrap (P2-2) ([#70](https://github.com/Alexsantossp71/remedios_app_flutter/issues/70)) ([790a38e](https://github.com/Alexsantossp71/remedios_app_flutter/commit/790a38e7f78148647366206c378363ec79bc8050))
* dose pendente ganha botões Tomei e Pular direto no card ([2d90bab](https://github.com/Alexsantossp71/remedios_app_flutter/commit/2d90baba4ed829a540d8ca13902720519be419dc))
* enforce domain model rules from grilling session ([5edf6fd](https://github.com/Alexsantossp71/remedios_app_flutter/commit/5edf6fdabfe9fe34d0fcd26da170730d02a470a4))
* **exams:** módulo Exames com leitura do pedido por IA ([#32](https://github.com/Alexsantossp71/remedios_app_flutter/issues/32)) ([13303d8](https://github.com/Alexsantossp71/remedios_app_flutter/commit/13303d8505f5a5bb606efd4b82739d9feba7b039))
* **forms:** cadastros em passos — jornada com progresso e deleites CRM/CEP ([7163a5d](https://github.com/Alexsantossp71/remedios_app_flutter/commit/7163a5d175d0c848011cffcd7047e6e27cc0dbb3))
* **forms:** cadastros em passos — jornada com progresso, CRM com check e CEP que cresce ([6a26aae](https://github.com/Alexsantossp71/remedios_app_flutter/commit/6a26aae400510aef5cafb7eb49a0e04606e32f19))
* frequência semanal (N vezes por semana) da receita ao agendamento ([0fe873b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/0fe873b2f5e8fb9ff2e8c4e034faa5e21a711df5))
* frequência semanal (N vezes por semana) da receita ao agendamento ([a492cd2](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a492cd259ed12d2c5d95ddb97002f5f658983e3e))
* improve medicine catalog search ([d195929](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d195929f142754867ec3aa511bfbf56cb2146260))
* **lab-results:** Resultados de laboratório com extração de valores por IA ([#33](https://github.com/Alexsantossp71/remedios_app_flutter/issues/33)) ([c6f2377](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c6f2377295ba573f0db1b87b1c06fef758cbbbc9))
* **medico:** colar e preencher com IA, especialidade em lista fixa e portal do CFM ([#41](https://github.com/Alexsantossp71/remedios_app_flutter/issues/41)) ([55e51dc](https://github.com/Alexsantossp71/remedios_app_flutter/commit/55e51dc9cfebc056d0dd75dd903a536a512acd43))
* **medico:** consulta, tratamento e exame exigem médico cadastrado ([#40](https://github.com/Alexsantossp71/remedios_app_flutter/issues/40)) ([3e58dc8](https://github.com/Alexsantossp71/remedios_app_flutter/commit/3e58dc88e4c191df0d8604fba4243db7bfd5eda8))
* **medico:** leitura de receita completa o cadastro em vez de duplicar ([#42](https://github.com/Alexsantossp71/remedios_app_flutter/issues/42)) ([854c4cb](https://github.com/Alexsantossp71/remedios_app_flutter/commit/854c4cb4ede0e542af362e080b243ffa15285409))
* **motion:** haptics, skeletons, desfazer e crossfade de abas ([ccbf534](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ccbf5341959cdc2f5b5c4f2de54181450a763fdf))
* **motion:** o app ganha tato — haptics, skeletons, desfazer e crossfade de abas ([9d9bcac](https://github.com/Alexsantossp71/remedios_app_flutter/commit/9d9bcacc89369c953228e1001f4196d421995b21))
* **nav:** 4 abas + FAB central radial + rail em telas largas ([4279cd1](https://github.com/Alexsantossp71/remedios_app_flutter/commit/4279cd11655c5a849496e6069ca052dbedfe4074))
* **nav:** V4 — 4 abas + FAB central com menu radial + rail em telas largas ([4d49763](https://github.com/Alexsantossp71/remedios_app_flutter/commit/4d497632d807c8f6e38b38c0c9d4ab876e785843))
* notificação do sistema no horário da dose no APK ([c519be8](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c519be8ed562c5df3ee2bec8ed2a36fc30bd3def))
* notificação do sistema no horário da dose no APK (ADR 0005) ([9c8481b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/9c8481bf8722383fb908e8af6550684e08a2b9b0))
* **ocr:** preprocessamento de imagem + parser calibrado nas carteirinhas reais ([#27](https://github.com/Alexsantossp71/remedios_app_flutter/issues/27)) ([6ea51ff](https://github.com/Alexsantossp71/remedios_app_flutter/commit/6ea51fff16fa9bfc6a303d250ac8b8f2ffef7dff))
* parser só aceita medicamento com evidência; nome limpo pela ANVISA ([410a44b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/410a44bd4dbcbb806beb7954b01a0f97cf9fa6fa))
* planos de saúde e consultas no padrão do cadastro de tratamentos ([d6514de](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d6514de18ce7edede4a82f8748005831a2e77982))
* presets de horário e prévia das próximas doses no cadastro ([ca9938e](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ca9938edee223fb6cac91edb3deaef52983e19b9))
* **receita:** quem receitou e em que dia ficam no registro do tratamento ([#37](https://github.com/Alexsantossp71/remedios_app_flutter/issues/37)) ([ec152c4](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ec152c40caeda1ecafb09cbea673070c9008e146))
* replace LLM vision cascade with deterministic Tesseract OCR for card reading ([9580fe5](https://github.com/Alexsantossp71/remedios_app_flutter/commit/9580fe5d1f0cb4972d6a056e91f584abefa4b3ef))
* **security:** integrate SQLite3MultipleCiphers encryption for Android and Web ([7cedfab](https://github.com/Alexsantossp71/remedios_app_flutter/commit/7cedfab9b35311a0da2adb27305ba72ae06694fb))
* **security:** P1 plan execution ([#65](https://github.com/Alexsantossp71/remedios_app_flutter/issues/65)) ([2062187](https://github.com/Alexsantossp71/remedios_app_flutter/commit/20621873467e447a1c8c23629e1f37b3f31df3da))
* Simplify Vercel deployment with direct static deploy ([f081cf9](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f081cf9f91d5d653d026592818b0d47f7d8384a1))
* **today:** Hoje como trilha do dia — timeline, próxima dose viva, streak e confete ([f83aa5d](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f83aa5d1f9fe4b14f493fb42731a0631cbb54d2f))
* **today:** trilha do dia — timeline, próxima dose viva, streak e confete ([37ac91b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/37ac91bdcf5d64147f543b98b192bf9e85660909))
* **web:** lembrete de dose no navegador enquanto o app está aberto ([1968547](https://github.com/Alexsantossp71/remedios_app_flutter/commit/19685475f28fb1ea41c1af402eb5666a0dad7f4e))
* **web:** lembrete de dose no navegador enquanto o app está aberto ([b54cb4b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/b54cb4b5ed7ade8b65b2ca00b4c128f835dcf840))


### Bug Fixes

* **ai:** leitura de documentos com modelos de raciocínio de visão ([#34](https://github.com/Alexsantossp71/remedios_app_flutter/issues/34)) ([8e98bb5](https://github.com/Alexsantossp71/remedios_app_flutter/commit/8e98bb51a0e9eba7a7d9b57c6424d71355565834))
* **ai:** timeout de 30s para modelos de raciocínio ([#35](https://github.com/Alexsantossp71/remedios_app_flutter/issues/35)) ([38da5ef](https://github.com/Alexsantossp71/remedios_app_flutter/commit/38da5ef1ff7d5e40f28a02162777f33c2c441817))
* **analyzer:** zero analyzer issues - material_ui migration + lint cleanup ([#69](https://github.com/Alexsantossp71/remedios_app_flutter/issues/69)) ([63fcb86](https://github.com/Alexsantossp71/remedios_app_flutter/commit/63fcb861617e859dd1d4b499693e173f83748101))
* **android:** configure built-in Kotlin compiler target ([d3d287b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d3d287b2faf6af543872c4389e226f0cf985a0ee))
* **android:** restore Kotlin plugin compatibility for Flutter plugins ([2b868f0](https://github.com/Alexsantossp71/remedios_app_flutter/commit/2b868f08273285234ec13451022efc4da8e60d43))
* **android:** use AGP built-in Kotlin support ([13b79e3](https://github.com/Alexsantossp71/remedios_app_flutter/commit/13b79e30436fc4902e9b224d69920d4c1c5c6ad7))
* **android:** use plugin-compatible Android Gradle version ([b1e3cfb](https://github.com/Alexsantossp71/remedios_app_flutter/commit/b1e3cfbc49f9329c528dc0f3f3975375bd9ae2f0))
* **backup:** include exams and lab results in full backup ([0d6739a](https://github.com/Alexsantossp71/remedios_app_flutter/commit/0d6739ac9beb726dce25291d520a7d18eb10283f))
* build OCR function as CommonJS so tesseract.js can load ([6589515](https://github.com/Alexsantossp71/remedios_app_flutter/commit/6589515e0ac13f1e8fbbb18888f7b36ec0b28f6d))
* busca recursiva das pastas .func na injeção do WASM ([cdd7fba](https://github.com/Alexsantossp71/remedios_app_flutter/commit/cdd7fbad79f35776fe60b670b91a4fc630cc4434))
* call handlers the way the Node launcher does ([357f13d](https://github.com/Alexsantossp71/remedios_app_flutter/commit/357f13d0fefc9bd4c3f61dd152215cb1d55e0723))
* **ci:** align Android POC with supported Dart SDK ([bf6fc27](https://github.com/Alexsantossp71/remedios_app_flutter/commit/bf6fc279099c50410c2f411eb9285a486485ca40))
* **ci:** pin compatible Flutter for Android keystore POC ([c066445](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c066445d3d0040b7ae8fe2c8a61d495eebb585ea))
* **ci:** pin Flutter release compatible with Dart and Android toolchain ([3d4b6c3](https://github.com/Alexsantossp71/remedios_app_flutter/commit/3d4b6c33f78ca09909178fcd4c4c9bce6bfb17f5))
* **ci:** restore green CI — unused import + formatting cleanup ([#66](https://github.com/Alexsantossp71/remedios_app_flutter/issues/66)) ([68f0c2b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/68f0c2bf05e5b28cf69185783b000d4a7098144f))
* **ci:** use googleapis/release-please-action@v4 + document repo setting ([#73](https://github.com/Alexsantossp71/remedios_app_flutter/issues/73)) ([e822551](https://github.com/Alexsantossp71/remedios_app_flutter/commit/e822551551b11e4d3cb9d078edd56cffcc19c6fb))
* **ci:** use Gradle version compatible with Android plugin ([f5cd3ba](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f5cd3ba7ecaf360e628d6425f8d4ce2c8d77681a))
* **ci:** use supported Flutter version input ([075478f](https://github.com/Alexsantossp71/remedios_app_flutter/commit/075478f4c3a8c559fd402058e39ae28ffe936a19))
* Correct Dart SDK version constraint and simplify Flutter action ([06072a5](https://github.com/Alexsantossp71/remedios_app_flutter/commit/06072a5d642de33bde1705d2a1367b57d591487a))
* **design:** quick wins — saudação viva, nav em linha única, título triplo e folga de FAB ([3a35a71](https://github.com/Alexsantossp71/remedios_app_flutter/commit/3a35a71d255306546f1cc9f43549e3607b70dcd1))
* **design:** saudação viva, rótulo da nav em linha única, título triplo e folga de FAB nos planos ([80808b7](https://github.com/Alexsantossp71/remedios_app_flutter/commit/80808b76fa7a42bcda65ebcade69edeac5e5a48c))
* expand UF dropdowns in doctor form to stop RenderFlex overflow ([a6edd94](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a6edd94c820c3109a5edbd542a44ae7e27c5730c))
* import de DoseTime na conferência da receita ([ca53136](https://github.com/Alexsantossp71/remedios_app_flutter/commit/ca531368a90a8ac5ccf24db39f6a5292bda7200e))
* includeFiles como string único com expansão de chaves ([530730f](https://github.com/Alexsantossp71/remedios_app_flutter/commit/530730f7fecae0f0c2da7cb26db75cc341d8794c))
* inclui o binário WASM do Tesseract no bundle da função ([472cc55](https://github.com/Alexsantossp71/remedios_app_flutter/commit/472cc558cf0fbb148c71f28eb6e544645920730d))
* initialize sqflite FFI on desktop and reuse in-memory test database ([92d3dfc](https://github.com/Alexsantossp71/remedios_app_flutter/commit/92d3dfc1c7a412bbab0148968cded4d130e1d4f6))
* injeta o WASM do Tesseract no bundle da função antes do gate ([2bc0b6f](https://github.com/Alexsantossp71/remedios_app_flutter/commit/2bc0b6fa3a8ac29f5bcb43aeb882c71c8c9226e0))
* injeta também o modelo de português; includeFiles não entrega nada ([46c30b9](https://github.com/Alexsantossp71/remedios_app_flutter/commit/46c30b9a154f39e5a1e5c4fdc86a1f395c76b985))
* **laudo:** orçamento de 5.000 tokens para o modelo de visão ([#43](https://github.com/Alexsantossp71/remedios_app_flutter/issues/43)) ([97992df](https://github.com/Alexsantossp71/remedios_app_flutter/commit/97992df511469d153c4d51b1efcd90c2806b010f))
* leitura do cartão travava para sempre antes de enviar a imagem ([4d17895](https://github.com/Alexsantossp71/remedios_app_flutter/commit/4d17895f982c8910ec7ee267d1c1e5b36da5dc76))
* load OCR function under Vercel's CommonJS bundle ([96549ca](https://github.com/Alexsantossp71/remedios_app_flutter/commit/96549caae21923ca16d5b4c746d83b5becef681c))
* load the function bundle as the module format the builder emits ([82e2705](https://github.com/Alexsantossp71/remedios_app_flutter/commit/82e27057a261e888856113128b57881f0376055f))
* **notifications:** use deterministic persisted alarm identifiers ([303c630](https://github.com/Alexsantossp71/remedios_app_flutter/commit/303c63030db58247faaf67a9c6a6ddce0d5d9ae3))
* OCR com prazo nos dois estágios e sem queda para o CDN ([0912687](https://github.com/Alexsantossp71/remedios_app_flutter/commit/091268763922e422671d91c7e541a46e392c533e))
* **ocr:** linhas em branco entre rótulo e valor não podem perder o campo ([#28](https://github.com/Alexsantossp71/remedios_app_flutter/issues/28)) ([5729f88](https://github.com/Alexsantossp71/remedios_app_flutter/commit/5729f886aa40b6c2dc924c6de66028a2428f837d))
* **parser:** cabeçalhos de instituição de saúde não viram medicamento ([e21aa6e](https://github.com/Alexsantossp71/remedios_app_flutter/commit/e21aa6e0785ae56f3a86defea6448ed92e3626dd))
* **perfil:** cartão de emergência ao vivo — alergias aparecem antes de salvar ([de78a59](https://github.com/Alexsantossp71/remedios_app_flutter/commit/de78a59a8425000a64d1ff9d17a420e03f592e58))
* **perfil:** cartão de emergência mostra alergias ao vivo, antes de salvar ([7758123](https://github.com/Alexsantossp71/remedios_app_flutter/commit/7758123d12727a99c76dd516ac9ffc616c4ea185))
* **perfil:** salvar nunca fica mudo — rola até o campo com erro e confirma ([4ae0fb0](https://github.com/Alexsantossp71/remedios_app_flutter/commit/4ae0fb0bccf2d12d19aa7e199e745abeef5f0bf3))
* **perfil:** salvar nunca fica mudo — rola até o campo com erro e confirma com o SnackBar do RxKit ([e394260](https://github.com/Alexsantossp71/remedios_app_flutter/commit/e39426008ef0b53ac03c72c4a807792a636abb4b))
* **privacy:** correct Dart string concatenation ([e31d7ed](https://github.com/Alexsantossp71/remedios_app_flutter/commit/e31d7ed0a5d77b39aa24dd7f89f3f33ff8200caf))
* **receita:** grava o tratamento antes do registro de receita (FK 787) ([dee2533](https://github.com/Alexsantossp71/remedios_app_flutter/commit/dee25338f2ba4b98fd9c0baa25fa4f48a394d5e2))
* **release-please:** use yaml updater with jsonpath for pubspec version ([#75](https://github.com/Alexsantossp71/remedios_app_flutter/issues/75)) ([1e3e968](https://github.com/Alexsantossp71/remedios_app_flutter/commit/1e3e96892dbc8aa2241b41ce88ddf67f5e62be54))
* resolve SQLite web worker error for Chrome and Android ([cac6fae](https://github.com/Alexsantossp71/remedios_app_flutter/commit/cac6fae85bb43095ef92ca7d1e5d11de7dbc7534))
* resolve traineddata bundle path and reset failed OCR worker ([dde40f7](https://github.com/Alexsantossp71/remedios_app_flutter/commit/dde40f720f832d60db9501fe8418e4fecdac0d12))
* Restore FLUTTER_BASE_HREF placeholder in index.html ([37e9039](https://github.com/Alexsantossp71/remedios_app_flutter/commit/37e9039ad52b81e0c45f9eaa9fe9ff962f67ca9e))
* ship function handlers as CommonJS ([a732d9b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a732d9b57c321f44d52cc0f3792ab12d852b35de))
* stop publishing the parser and its test suite as live endpoints ([c5e4463](https://github.com/Alexsantossp71/remedios_app_flutter/commit/c5e4463c86a7f1f821d8cc56eb3315d260f11cf2))
* suíte roda de verdade — compilação e 9 falhas que o master já tinha ([73a8a8b](https://github.com/Alexsantossp71/remedios_app_flutter/commit/73a8a8b84bd2e35b176e01acd235cd87d995f2ce))
* Update Flutter version to 3.27.0 for Vercel deploy ([d5f8130](https://github.com/Alexsantossp71/remedios_app_flutter/commit/d5f81303363ab0d9be64a8c9cd94dcd6db261353))
* Update Flutter version to 3.28.0 to match SDK ^3.9.2 ([736ea42](https://github.com/Alexsantossp71/remedios_app_flutter/commit/736ea4216de2f529e6c9f4dc822e5fd9dc093d8e))
* use rewrites instead of redirects so /api functions are reachable ([9aba494](https://github.com/Alexsantossp71/remedios_app_flutter/commit/9aba4941ee48bb4db961306cfe22487f3e2608e9))
* use sqlite3 compatible with Flutter test SDK ([a4073df](https://github.com/Alexsantossp71/remedios_app_flutter/commit/a4073dff995558f3564339d6ac1b7b1449942f25))
* v20 do plugin exige parâmetros nomeados em initialize e zonedSchedule ([f3bd566](https://github.com/Alexsantossp71/remedios_app_flutter/commit/f3bd566e636f11bd106a865fc3ab2bdd7b9faf62))
