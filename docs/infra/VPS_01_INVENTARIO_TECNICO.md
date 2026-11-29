# [VPS 01] Inventário técnico e diagnóstico da infraestrutura atual

**Jira:** NI2-1032 (épico NI2-1031) · **Data:** 29/11/2026 · **Base:** codebase `Nutri_II`, branch `moliveirabr01-ni2-1032-inventario-infra`
**Escopo:** somente leitura. Sem segredos, sem dados clínicos, sem alteração de produção ou DNS.

Legenda: ✅ confirmado no código/ambiente local · ⏳ depende de coleta no HostGator (produção) com o script e comandos da seção 9.

## 1. Resumo

- O ClyoNutri **não é Laravel**. É um monólito PHP próprio (`src/Core`, `src/Domain`, `src/Application`), com `artisan` e `bootstrap/app.php` de compatibilidade. Os documentos `RUNBOOK_HOSTGATOR_LARAVEL13.md` e `inventario-migracao-laravel.md` descrevem um alvo que não existe no código. Não há Horizon, Redis nem Sanctum.
- Dependências Composer mínimas: `dompdf/dompdf` 3.1.6 e `phpmailer/phpmailer` 6.12.0 (mais 4 transitivas).
- Fila e agendador rodam em lote por cron (`bin/cron_scheduler.php`). Não há daemon.
- Gargalos prováveis na KVM 1 (1 vCPU, 4 GB): geração de PDF (dompdf), cron a cada minuto e MySQL no mesmo host.

## 2. Linguagem e framework

| Item | Valor | Fonte |
|---|---|---|
| PHP exigido | `>=8.1` | `composer.json` |
| PHP no HostGator (documentado) | 8.3 (`/opt/cpanel/ea-php83/...`) ⏳ | `bin/cron_scheduler.php`, `docs/infra/RUNBOOK_HOSTGATOR_LARAVEL13.md` |
| PHP no ambiente local | 8.5.11 NTS, OPcache ✅ | `php -v` |
| Compatibilidade lock | todas as dependências aceitam PHP 8.1–8.5 ✅ | `composer.lock` |
| Framework | MVC próprio, namespaces `ClyoNutri\` (`src/`) e `App\` (`app/`) ✅ | `composer.json`, `src/` |
| Entrada web | `public/index.php`, rotas em `routes/{web,api,console}.php` ✅ | `routes/` |
| Código | 2389 arquivos versionados; 100 migrations; `database/schema_mysql8.sql` com 76 tabelas ✅ | git, `database/` |

**Conclusão para a KVM 1:** usar PHP 8.3 (versão alvo já adotada na documentação). É compatível com todas as dependências. PHP 8.5 também é aceito pelo lock, mas ainda não foi validado em produção.

## 3. Extensões PHP

Usadas pelo código (`extension_loaded`, dompdf, PHPMailer, criptografia clínica): `pdo`, `pdo_mysql`, `pdo_sqlite` (testes), `mbstring`, `openssl`, `sodium`, `fileinfo`, `dom`, `xml`, `intl`, `zip`, `gd`, `curl`, `ctype`, `json`, `tokenizer`.

Presentes no ambiente local ✅: todas as acima. A lista do servidor atual ⏳ deve sair de `php bin/hostgator_spike.php` e `php -m`.

Pacotes sugeridos para a VPS (Ubuntu + PHP 8.3-fpm, a confirmar no NI2-1033): `php8.3-{fpm,cli,mysql,mbstring,xml,intl,zip,gd,curl}` e OPcache.

## 4. Dependências Composer

| Pacote | Versão | PHP exigido |
|---|---|---|
| dompdf/dompdf | v3.1.6 | ^7.1 \|\| ^8.0 |
| dompdf/php-font-lib | 1.0.2 | ^7.1 \|\| ^8.0 |
| dompdf/php-svg-lib | 1.0.2 | ^7.1 \|\| ^8.0 |
| masterminds/html5 | 2.12.0 | >=7.4 |
| phpmailer/phpmailer | v6.12.0 | >=5.5.0 |
| sabberworm/php-css-parser | v9.5.0 | ~8.0 a ~8.5 |

`vendor/` não está versionado (só `.htaccess`). Gerar com `composer install --no-dev --optimize-autoloader` no build.

## 5. Banco de dados

| Item | Valor |
|---|---|
| Alvo | MySQL 8.0 (`schema_mysql8.sql`, `instalacao_mysql8.sql`) ✅ |
| Engine / charset | InnoDB, `utf8mb4` ✅ |
| Collation no schema | **não declarada**; assume o padrão do servidor. `DB_COLLATION` existe no `.env.hostgator.example` ⏳ |
| Local | MySQL 8.0.46 (Homebrew) disponível ✅ |
| Limite HostGator | 25 conexões simultâneas (documentado) ⏳ |
| Tamanho e collation reais | ⏳ consultas da seção 9 |

**Risco:** MySQL 5.7 (servidores CentOS 7) é incompatível. Na VPS, fixar `utf8mb4_0900_ai_ci` ou `utf8mb4_unicode_ci` de forma explícita no `CREATE DATABASE` e na conexão, e comparar com o servidor atual antes do restore para evitar erro de collation mista.

Scripts já existentes: `bin/migrate.php`, `bin/migration_preflight.php`, `bin/compare_migrations_schema.php`, `bin/backup_database.sh`, `bin/restore_database.sh`.

## 6. Cron, fila e agendador

- `bin/cron_scheduler.php`: lembretes de consulta, entrega de notificações (e-mail e push em lotes de 100), recibos do Expo, heartbeat, limpeza de tokens, sessões e `login_attempts`. Tem trava em `storage/` contra execução concorrente.
- Agenda atual: `* * * * *` (ou `*/15` se o plano restringir). Variável `CRON_CONFIGURED`, e `HEALTHCHECK_REQUIRE_CRON` e `HEALTHCHECK_HEARTBEAT_FILE` para monitoramento.
- Outros comandos operacionais em `bin/`: `healthcheck.php`, `chat_retention.php`, `backup_database.sh`.
- Na VPS: substituir o cron do cPanel por cron do sistema ou container `scheduler` (`php bin/cron_scheduler.php`). Não é necessário Redis nem worker para manter o comportamento atual.

## 7. Armazenamento e uploads

| Área | Local | Variável |
|---|---|---|
| Uploads e app | `storage/app`, `storage/uploads` | — |
| PDFs de exames | `EXAM_PDF_STORAGE_DIR` | |
| Materiais | `MATERIALS_STORAGE_DIR` | |
| Apostilas da Academy | `ACADEMY_HANDOUTS_DIR` | |
| Sessões, cache, logs, backups | `storage/{sessions,cache,logs,backups}` | |
| Antivírus de exames | `EXAM_FILES_ANTIVIRUS` | |

Tamanho real dos uploads em produção ⏳. Na VPS, esses diretórios devem ficar em volume persistente fora do código, com permissões restritas, e entrar no backup externo cifrado. Limites PHP do ambiente local: `upload_max_filesize=2M`, `post_max_size=8M`, `memory_limit=128M`. Os limites do servidor atual ⏳ devem ser reproduzidos na VPS.

## 8. Integrações externas

| Integração | Uso | Configuração (só nomes) |
|---|---|---|
| SMTP / PHPMailer | e-mails transacionais, driver `smtp\|mail\|log\|null` | `MAIL_DRIVER`, `MAIL_HOST`, `MAIL_PORT`, `MAIL_ENCRYPTION`, `MAIL_USERNAME`, `MAIL_PASSWORD`, `MAIL_FROM_*` |
| Asaas (cobrança) | checkout e **webhook** (`AsaasWebhookController`) | `ASAAS_ENV`, `ASAAS_API_KEY`, `ASAAS_BASE_URL`, `ASAAS_WEBHOOK_TOKEN` |
| Expo Push | avisos no app móvel (`exp.host`) | `PUSH_ENABLED`, `EXPO_ACCESS_TOKEN` |
| Teleconsulta | WebRTC P2P (padrão) ou Daily (`api.daily.co`); STUN/TURN opcionais | `TELECONSULT_*`, `DAILY_*` |
| USDA FDC | importação de alimentos (`bin/importar_usda_fdc.php`, só sob demanda) | — |
| DNS / HTTPS | domínios `clyonutri.com` e `clyonutri.com.br`; HTTPS forçado, HSTS | `APP_URL`, `FORCE_HTTPS`, `HSTS_MAX_AGE`, `TRUSTED_PROXIES` |

Impactos da migração:
- O webhook do Asaas precisa de URL pública estável. Só trocar a URL no painel do Asaas no cutover.
- Com proxy reverso (Nginx), configurar `TRUSTED_PROXIES` para o `X-Forwarded-Proto` ser aceito.
- Registros SPF, DKIM e DMARC ⏳ (`dig TXT`) precisam incluir o IP/provedor da VPS antes de enviar e-mail por ela.
- `MOBILE_WEB_ORIGINS` (CORS) deve ser mantido.

## 9. Coleta pendente em produção (somente leitura)

Executar no HostGator, sem colar saída com segredos:

```bash
php -v && php -m | sort
php -i | grep -E "^(memory_limit|upload_max_filesize|post_max_size|max_execution_time|opcache.enable) "
php bin/hostgator_spike.php
crontab -l | sed -E 's/(=)[^ ]+/\1<omitido>/g'
du -sh storage/* ~/clyonutri/shared/storage 2>/dev/null
dig +short A clyonutri.com.br; dig +short MX clyonutri.com.br; dig +short TXT clyonutri.com.br
```

```sql
SELECT VERSION(), @@character_set_server, @@collation_server, @@max_user_connections;
SELECT table_schema, ROUND(SUM(data_length+index_length)/1048576,1) AS mb, COUNT(*) AS tabelas
  FROM information_schema.tables WHERE table_schema = DATABASE() GROUP BY table_schema;
SELECT table_collation, COUNT(*) FROM information_schema.tables
  WHERE table_schema = DATABASE() GROUP BY table_collation;
```

Baseline de latência: `scripts/infra/baseline_latency.sh https://<host> [n]` (25 requisições por rota por padrão; só rotas públicas, sem autenticação).

## 10. Baseline de recursos (a preencher)

| Métrica | HostGator (atual) | Alvo KVM 1 |
|---|---|---|
| CPU | compartilhada ⏳ | 1 vCPU |
| RAM | 512 MB por processo PHP (limite documentado) ⏳ | 4 GB totais |
| Disco | ⏳ | 50 GB NVMe |
| Latência `/` e `/login` (p50/p95) | ⏳ | medir na VPS |
| Banco (MB) / uploads (MB) | ⏳ | caber em 50 GB com backups |

Orçamento de RAM sugerido na KVM 1 (a validar em carga): MySQL ~1 GB (`innodb_buffer_pool_size` 768M), PHP-FPM 4–6 workers × ~80 MB, Nginx e SO ~300 MB, margem para cron e dompdf. Adicionar swap de 1–2 GB.

### 10.1 Estado atual da VPS Hostinger (coleta somente leitura em 29/11/2026)

| Item | Valor |
|---|---|
| Hostname | `srv2200656.hstgr.cloud` |
| SO / kernel | Ubuntu 24.04.5 LTS, 6.8.0-151-generic |
| CPU / RAM | 1 vCPU / 3,8 GiB (476 MiB em uso, 3,4 GiB disponíveis) |
| Disco | 48 GB em `/`, 1,8 GB usados |
| Swap | nenhuma |
| Portas em escuta | 22, 80, 443 (públicas); 25 e 53 (somente loopback). 3306 e 6379 fechadas externamente |
| Proxy | Traefik já responde em 80/443 (certificado padrão, 404 sem rota; HTTP redireciona para HTTPS) |
| Firewall | `ufw` ativo |
| Docker | um único container: `traefik-traefik-1` (`traefik:latest`, up 3 dias); projeto Compose `traefik` em `/docker/traefik/docker-compose.yml`; redes padrão (bridge, host, none); volumes `traefik-letsencrypt` e `traefik_traefik-letsencrypt` |

Pendências: regras do `ufw` (exige sudo) e criação de swap. A decisão entre manter o Traefik ou usar Nginx fica para o NI2-1033.

## 11. Riscos

| Sev. | Risco | Mitigação |
|---|---|---|
| Alto | Docs de infra assumem Laravel 13/Horizon/Sanctum, que não existem | Corrigir o TRD (NI2-1033) com base neste inventário |
| Alto | 1 vCPU / 4 GB com MySQL e PHP no mesmo host; dompdf consome memória | Teste de carga, `memory_limit` por pool, geração de PDF fora do pico |
| Médio | Collation não declarada: divergência entre origem e VPS | Fixar collation e comparar com `bin/compare_migrations_schema.php` |
| Médio | Cron a cada minuto e trava em `storage/` | Volume persistente e monitorar heartbeat |
| Médio | Webhook Asaas e SPF/DKIM no cutover | Trocar só após go/no-go; baixar TTL do DNS antes |
| Médio | Uploads clínicos sensíveis | Volume privado, backup cifrado externo, sem dados reais em staging |
| Baixo | PHP 8.5 local ≠ 8.3 alvo | Validar suíte em 8.3 |

## 12. Reversão

Esta história não altera produção nem DNS. Para desfazer: remover este documento e `scripts/infra/baseline_latency.sh`. A reversão do cutover é tratada em história própria do épico (rollback para HostGator, que continua ativo até o go/no-go).
