# CattleCapture — Plataforma de Captura e Curadoria de Dataset Bovino

> **Importante — Diferença entre CattleCapture e CattleVision**
>
> O ecossistema possui dois sistemas que compartilham a mesma interface (**Agro Precisão**), fluxo de manejo, prontuário sanitário, modo offline e **IA de identificação/enquadramento anatômico**, mas têm **objetivos distintos**:
>
> | Recurso | **CattleCapture** (`cattle-capture`) | **CattleVision** (`cattle-vision-frontend` + `cattle-vision-backend`) |
> |---|---|---|
> | **Finalidade principal** | **Captura padronizada e curadoria do dataset zootécnico** | **Avaliação zootécnica completa com escore corporal (ICS)** |
> | **IA de Identificação / Enquadramento (`identifier.onnx` + guardas)** | **Sim** (Edge ONNX no navegador + validação no servidor) | **Sim** (Edge ONNX no navegador + validação no servidor) |
> | **IA de Avaliação de ICS (`YOLO26m` / Escala 1,0–5,0)** | **Não possui** (intencionalmente removida) | **Sim** (motor `YOLO26m` + fila persistente `IcsJob`) |
> | **Prontuário, Saúde, GPS, Guarda Compartilhada, BLE RFID & Offline PWA** | **Sim** | **Sim** |
> | **Arquitetura** | Monólito Next.js App Router + NextAuth v5 + Prisma (PostgreSQL) | Frontend Next.js + Backend NestJS + PostgreSQL + ONNX |

---

## Stack Tecnológica

- **Framework**: Next.js 16 (App Router, build `--webpack`) + React 19 + TypeScript 5 + Tailwind CSS 4
- **Autenticação**: NextAuth v5 (`next-auth` Credentials + JWT)
- **Banco de Dados**: PostgreSQL 16 com Prisma ORM v5 (`prisma/schema.prisma`)
- **Visão Computacional**: `onnxruntime-web` (client-side em `/public/models/*.onnx`) e `onnxruntime-node` + `sharp` (server-side em `identifier.onnx` + `models/*.onnx`)
- **Armazenamento & Exportação**: Vercel Blob (`@vercel/blob`) com fallback Data URI no PostgreSQL + `adm-zip`

---

## Configuração das Variáveis de Ambiente (`.env`)

Baseie-se no arquivo [`.env.example`](.env.example):

> **Atenção:** Utilize sempre um **banco PostgreSQL separado** do CattleVision para evitar conflitos de schema/migrações entre os dois sistemas.

| Variável | Obrigatória | Padrão / Exemplo | Descrição |
|---|---|---|---|
| `DATA_POSTGRES_PRISMA_URL` | **Sim** | `postgresql://...?schema=public` | String de conexão PostgreSQL principal (com pooler em cloud) |
| `DATA_POSTGRES_URL_NON_POOLING` | **Sim** | `postgresql://...?schema=public` | Conexão PostgreSQL direta (sem pooler) para migrações Prisma |
| `AUTH_SECRET` | **Sim** | string hex/aleatória >= 32 chars | Chave secreta usada pelo NextAuth v5 para assinar sessões JWT |
| `AUTH_TRUST_HOST` | **Sim** | `true` | Obrigatório atrás de Docker, reverse proxy ou Vercel para aceitar o cabeçalho `Host` |
| `ADMIN_EMAIL` | **Sim** | `admin@cattlecapture.com` | E-mail do administrador padrão (auto-provisionado no primeiro login ou `seed`) |
| `ADMIN_PASSWORD` | **Sim** | senha forte em prod | Senha do administrador padrão |
| `ADMIN_NAME` | Não | `Administrador CattleCapture` | Nome exibido do usuário administrador |
| `BLOB_STORE_ID` | Não | `store_...` | ID da store do Vercel Blob (se habilitado) |
| `BLOB_READ_WRITE_TOKEN` | Recomendada | token Vercel Blob | Quando presente, salva fotos no Vercel Blob; quando vazio, usa fallback Data URI no PostgreSQL |

---

## Desenvolvimento Local

```bash
cd cattle-capture
cp .env.example .env       # Configure banco PostgreSQL dedicado + AUTH_SECRET + ADMIN_*
npm install
npx prisma generate
npx prisma migrate deploy
npm run seed
npm run dev                # Inicia HTTPS local (scripts/prepare-dev.mjs + Next dev)
```

Para validar tipos e build localmente:
```bash
npx tsc --noEmit
npm run build
```

---

## Colocando em Produção — Docker

> O `.dockerignore` permite todos os arquivos `.onnx` (`identifier.onnx`, `models/*.onnx` e `public/models/*.onnx`) na imagem, e o `docker-compose.yml` já inclui um serviço dedicado de `postgres:16-alpine` com `healthcheck`.

1. **Ajuste as variáveis em produção** criando um arquivo `.env` na pasta `cattle-capture` (ou exportando no shell):
   ```env
   AUTH_SECRET=sua-chave-secreta-forte-aqui
   ADMIN_EMAIL=admin@seudominio.com
   ADMIN_PASSWORD=sua-senha-forte
   POSTGRES_USER=postgres
   POSTGRES_PASSWORD=senha-banco-forte
   POSTGRES_DB=cattle_capture
   BLOB_READ_WRITE_TOKEN=
   ```

2. **Construa e suba os containers (`web` + `postgres`):**
   ```bash
   cd cattle-capture
   docker compose up -d --build
   ```
   - O container `cattle-capture-web` aguarda o PostgreSQL ficar saudável (`service_healthy`), executa `npx prisma migrate deploy` automaticamente e inicia na porta `3000` (`HOSTNAME=0.0.0.0`).
   - O PostgreSQL fica mapeado em `5433` no host (`postgres:5432` na rede Docker) para não colidir com outro PostgreSQL na porta `5432`.

3. **Execute o seed inicial (opcional, já que o login admin faz upsert automático):**
   ```bash
   docker exec -it cattle-capture-web npm run seed
   ```

4. **Acesse:** `http://IP_DO_SERVIDOR:3000` (ou configure Nginx/Caddy com HTTPS apontando para `localhost:3000` — Web Bluetooth e câmera exigem HTTPS fora de `localhost`).

---

## Colocando em Produção — Vercel

> Atenção ao `scripts/build-db.mjs`: durante build na Vercel (`VERCEL=1`), migrações automáticas são puladas por segurança; portanto, aplique `prisma migrate deploy` manualmente antes do deploy.

1. **Crie um banco PostgreSQL exclusivo** para o CattleCapture (ex.: Neon / Supabase / Vercel Postgres) e opcionalmente uma store no **Vercel Blob**.

2. **Aplique o schema e o seed no banco de produção a partir da sua máquina:**
   ```bash
   cd cattle-capture
   # Com DATA_POSTGRES_PRISMA_URL e DATA_POSTGRES_URL_NON_POOLING apontando para o banco de produção:
   npx prisma migrate deploy
   npm run seed
   ```

3. **Configure as Environment Variables no projeto da Vercel (`cattle-capture`):**
   - `DATA_POSTGRES_PRISMA_URL`
   - `DATA_POSTGRES_URL_NON_POOLING`
   - `AUTH_SECRET`
   - `AUTH_TRUST_HOST` = `true`
   - `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `ADMIN_NAME`
   - `BLOB_READ_WRITE_TOKEN` e `BLOB_STORE_ID` *(opcionais)*

4. **Build Command na Vercel:**
   - Padrão do `package.json`: `npm run build` (`prisma generate` + `next build --webpack`; o `next.config.ts` já inclui `outputFileTracingIncludes` para empacotar `identifier.onnx` e `models/*.onnx` nas rotas de API).

5. **Publicação manual controlada:**
   ```bash
   cd cattle-capture
   npx vercel link         # apenas na primeira vez
   npx vercel --prod
   ```
