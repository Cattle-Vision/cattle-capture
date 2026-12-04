# CattleCapture — Plataforma de Captura e Curadoria de Dataset Bovino

> **Diferença entre CattleCapture e CattleVision**
>
> | Recurso | **CattleCapture** (`cattle-capture`) | **CattleVision** (`cattle-vision-frontend` + `cattle-vision-backend`) |
> |---|---|---|
> | **Finalidade principal** | **Captura padronizada e curadoria do dataset zootécnico** | **Avaliação zootécnica completa com escore corporal (ICS)** |
> | **IA de Identificação / Enquadramento (`identifier.onnx` + guardas)** | **Sim** (Edge ONNX no navegador + validação no servidor) | **Sim** (Edge ONNX no navegador + validação no servidor) |
> | **IA de Avaliação de ICS (`YOLO26m` / Escala 1,0–5,0)** | **Não possui** (intencionalmente removida) | **Sim** (motor `ics_yolo26m.onnx` + fila persistente `IcsJob`) |
> | **Prontuário, Saúde, GPS, Guarda Compartilhada, BLE RFID & Offline PWA** | **Sim** | **Sim** |
> | **Arquitetura** | Monólito Next.js App Router + NextAuth v5 + Prisma (PostgreSQL) | Frontend Next.js + Backend NestJS + PostgreSQL + ONNX |

---

## 1. Descrição Geral do Sistema

### Objetivo do Software
Atuar como ferramenta dedicada exclusivamente à **coleta padronizada em campo e curadoria de datasets fotográficos de bovinos**, garantindo enquadramento anatômico válido da garupa e exportação organizada dos dados (`ZIP` com imagens, `metadata.csv` e `manifest.json`) para futuro treinamento/especialização de modelos de ICS.

### Principais Funcionalidades
- **Captura Guiada & Edge AI (`onnxruntime-web` + `onnxruntime-node`)**:
  - `identifier.onnx` (`9,64 MiB`, `512×512`): **Treinado pela equipe (YOLOv8 customizado)** — detecta a garupa bovina em tempo real (`300 ms`) no navegador e recalibra no servidor com segunda passada central (`68%`).
  - `yolo11n.onnx` (`10,22 MiB`, `640×640`): **Pré-treinado oficial Ultralytics YOLO11n (COCO 80 classes)** — guarda semântico de bovino vs pessoas/objetos.
  - `version-RFB-320.onnx` (`1,21 MiB`, `320×240`): **Pré-treinado externo open-source (UltraFace / RFB-320)** — bloqueia rostos humanos/selfies na frente da câmera.
  - *(Nota: não possui modelo ou módulo de cálculo de ICS.)*
- **Leitor RFID BLE**: Integração Web Bluetooth com firmware ESP32 (`CattleVision-RFID`) para identificação e vinculação rápida do brinco.
- **Prontuário Zootécnico Completo**: Biometria, histórico de vacinas, doenças, localizações GPS/piquetes, observações, guarda compartilhada e transferência de posse.
- **PWA Offline-First**: IndexedDB (`idb`) + fila de sincronização automática offline (`SyncManager`).
- **Painel Administrativo & Exportação**: Gestão de usuários (`USER`/`ADMIN`), recalibração em lote e geração de pacote ZIP do dataset.

### Arquitetura Geral
Aplicação **monolítica full-stack** em **Next.js 16 (App Router)** unindo interface React, NextAuth v5, Route Handlers de API (`/api/*`), inferência ONNX (`onnxruntime-web` no cliente e `onnxruntime-node` no servidor) e persistência PostgreSQL via Prisma ORM.

### Diagrama de Arquitetura

```mermaid
flowchart LR
  USER["Operador / Navegador PWA"] --> UI["Páginas Next.js App Router<br/>(/dashboard, /camera, /animal/[id], /admin)"]
  UI --> EDGE["Edge AI no Navegador<br/>onnxruntime-web (identifier, yolo11n, RFB-320)"]
  UI --> BLE["Web Bluetooth<br/>(ESP32 CattleVision-RFID)"]
  UI --> IDB["IndexedDB + SyncManager<br/>(Fila Offline)"]
  UI --> API["Route Handlers Next.js (/api/*)<br/>+ NextAuth v5"]
  API --> NODE_AI["onnxruntime-node + sharp<br/>(Validação e Redimensionamento)"]
  API --> BLOB["Vercel Blob<br/>(ou Data URI no Banco)"]
  API --> DB[("PostgreSQL 16<br/>Prisma ORM")]
```

---

## 2. Ambiente de Desenvolvimento

- **Sistema Operacional:** Windows (desenvolvimento local) e Linux Debian `node:22-slim` / Vercel (produção).
- **Compiladores / Runtimes:** Node.js `v22.12.0` (`npm 11.2.0`), TypeScript `^5`, Next.js `16.3.6` (build `--webpack`).
- **Ferramentas Adicionais:** Visual Studio Code, Git, Docker / Docker Compose (`postgres:16-alpine`), Vercel CLI.

---

## 3. Dependências

Extraídas de [`package.json`](package.json):

- **Framework e Autenticação:** `next` `16.3.6`, `react` `19.2.8`, `react-dom` `19.2.8`, `next-auth` `^5.0.0-beta.32`, `bcryptjs` `^3.0.3`
- **ORM e Banco de Dados:** `prisma` `^5.22.0`, `@prisma/client` `^5.22.0`
- **Visão Computacional, Mídia e Exportação:** `onnxruntime-web` `^1.31.1`, `onnxruntime-node` `^1.30.0`, `sharp` `^0.35.5`, `@vercel/blob` `^2.8.0`, `adm-zip` `^0.6.1`
- **UI, Offline e Telemetria:** `idb` `^8.0.3`, `lucide-react` `^1.48.0`, `@vercel/analytics` `^2.0.1`
- **Desenvolvimento (`devDependencies`):** `tailwindcss` `^4`, `@tailwindcss/postcss` `^4`, `eslint` `^9`, `eslint-config-next` `16.3.6`, `typescript` `^5`, `@types/node` `^20`, `@types/react` `^19`, `@types/react-dom` `^19`, `@types/bcryptjs` `^2.4.6`

---

## 4. Instalação e Configuração das Variáveis de Ambiente

### Pré-requisitos
- Node.js `20+` (recomendado `22+`), `npm` e um banco PostgreSQL `16+` **dedicado e separado** do CattleVision.

### Passo a Passo de Instalação

```bash
cd cattle-capture
npm install
cp .env.example .env       # No PowerShell: Copy-Item .env.example .env
```

### Variáveis de Ambiente (`.env`)

Baseado em [`.env.example`](.env.example):

| Variável | Obrigatória | Padrão / Exemplo | Descrição |
|---|---|---|---|
| `DATA_POSTGRES_PRISMA_URL` | **Sim (Local/Vercel)** | `postgresql://...?schema=public` | String de conexão PostgreSQL principal (no Docker é resolvida automaticamente para `@postgres:5432`) |
| `DATA_POSTGRES_URL_NON_POOLING` | **Sim (Local/Vercel)** | `postgresql://...?schema=public` | Conexão PostgreSQL direta para `prisma migrate deploy` |
| `POSTGRES_USER` / `POSTGRES_PASSWORD` / `POSTGRES_DB` | Não | `postgres` / `postgres` / `cattle_capture` | Credenciais do banco PostgreSQL dentro do Docker Compose (`postgres:5432`, volume `postgres_data`) |
| `AUTH_SECRET` | **Sim** | string hex/aleatória >= 32 chars | Chave secreta usada pelo NextAuth v5 para assinar sessões JWT |
| `AUTH_TRUST_HOST` | **Sim** | `true` | Obrigatório atrás de Docker, proxy reverso ou Vercel |
| `ADMIN_EMAIL` | **Sim** | `admin@cattlecapture.com` | E-mail do administrador padrão |
| `ADMIN_PASSWORD` | **Sim** | senha forte em produção | Senha do administrador padrão |
| `ADMIN_NAME` | Não | `Administrador CattleCapture` | Nome exibido do usuário administrador |
| `STORAGE_MODE` | Não | `local` (Docker) | Com `local`, salva fotos em `/app/storage/uploads` (volume Docker `capture_storage`), ignorando Vercel Blob |
| `BLOB_STORE_ID` | Não | `store_...` | ID da Vercel Blob Store |
| `BLOB_READ_WRITE_TOKEN` | Recomendada (Vercel) | token Vercel Blob | Na Vercel, salva fotos no Vercel Blob (quando vazio, usa Data URI no PostgreSQL) |

---

## 5. Configuração Local e Banco de Dados

```bash
cd cattle-capture
npx prisma generate
npx prisma migrate deploy     # Aplica migrações versionadas em prisma/migrations/
npm run seed                  # Provisiona administrador padrão
npm run dev                   # Inicia Next.js dev HTTPS local
```

*(Nota: em `package.json`, `predev` executa `scripts/prepare-dev.mjs`, `prisma generate` e `scripts/build-db.mjs` com `prisma migrate deploy` de forma aditiva.)*

---

## 6. Colocando em Produção

### Opção A: Produção via Docker

> O [`.dockerignore`](.dockerignore) libera todos os modelos `.onnx`, e o [`docker-compose.yml`](docker-compose.yml) sobe `web` (`3000`) + `postgres:16-alpine` (`5433` no host) usando **volumes gerenciados pelo Docker** para o banco (`postgres_data`) e para as imagens enviadas (`capture_storage:/app/storage` com `STORAGE_MODE=local`). Mesmo que o `.env` local possua `localhost:5432` para dev, o Compose conecta automaticamente no container `@postgres:5432` (a menos que `DOCKER_DATABASE_URL` seja definida).

1. Crie o `.env` (`cp .env.example .env` ou `Copy-Item .env.example .env` no PowerShell) com as variáveis para o Docker:
   ```env
   AUTH_SECRET="sua-chave-secreta-jwt-com-32-ou-mais-caracteres"
   AUTH_TRUST_HOST="true"
   ADMIN_EMAIL="admin@cattlecapture.com"
   ADMIN_PASSWORD="sua-senha-admin-forte"
   ADMIN_NAME="Administrador CattleCapture"

   POSTGRES_USER="postgres"
   POSTGRES_PASSWORD="sua-senha-postgres"
   POSTGRES_DB="cattle_capture"

   STORAGE_MODE="local"
   BLOB_STORE_ID=""
   BLOB_READ_WRITE_TOKEN=""
   ```
   *(Não é necessário alterar `DATA_POSTGRES_PRISMA_URL` para rodar no Docker — o Compose já aponta automaticamente para `@postgres:5432` usando `POSTGRES_*`.)*
2. Construa e inicie os containers:
   ```bash
   cd cattle-capture
   docker compose up -d --build
   ```
   O container aguarda o `postgres` saudável, executa `npx prisma migrate deploy && npm run start` e escuta em `0.0.0.0:3000`.
3. Opcionalmente execute o seed: `docker exec -it cattle-capture-web npm run seed`.
4. **URLs de acesso e banco (Docker):**
   - Aplicação Web / PWA: `http://localhost:3000` (fora de `localhost`, câmera e Web Bluetooth BLE exigem **HTTPS** via proxy reverso ou Vercel).
   - Healthcheck: `http://localhost:3000/api/health`
   - PostgreSQL interno do Docker: `postgres:5432` (exposto no host em `localhost:5433` para não conflitar com `5432`).

### Opção B: Produção via Vercel

> O `scripts/build-db.mjs` pula migrações automáticas durante o build na Vercel (`VERCEL=1`); portanto, aplique as migrações antes do deploy.

1. Crie um banco PostgreSQL dedicado (Neon / Supabase / Vercel Postgres) e opcionalmente uma store **Vercel Blob**.
2. Aplique schema e seed no banco de produção a partir da sua máquina:
   ```bash
   cd cattle-capture
   npx prisma migrate deploy
   npm run seed
   ```
3. Configure todas as Environment Variables no painel da Vercel (`DATA_POSTGRES_PRISMA_URL`, `DATA_POSTGRES_URL_NON_POOLING`, `AUTH_SECRET`, `AUTH_TRUST_HOST=true`, `ADMIN_*` e `BLOB_*` opcionais).
4. Publique manualmente quando desejado (`npm run build` já inclui os `.onnx` via `outputFileTracingIncludes` no [`next.config.ts`](next.config.ts)):
   ```bash
   npx vercel link         # primeira vez
   npx vercel --prod
   ```

---

## 7. Estrutura do Código

```text
cattle-capture/
├── identifier.onnx             # Modelo YOLO de enquadramento usado no servidor
├── models/                     # Modelos auxiliares server-side (yolo11n.onnx, version-RFB-320.onnx)
├── public/                     # Modelos Edge ONNX (/models/*.onnx), WASM (/ort/*) e Service Worker
├── prisma/                     # schema.prisma (PostgreSQL), migrations/ e seed.ts
├── scripts/                    # prepare-dev.mjs e build-db.mjs
└── src/
    ├── proxy.ts                # Proteção de rotas NextAuth
    ├── app/
    │   ├── api/                # Route Handlers (auth, animals, photos, admin, health)
    │   ├── dashboard/          # Painel de animais coletados
    │   ├── identify/           # Busca e leitura BLE RFID
    │   ├── camera/             # Captura guiada com Edge AI
    │   ├── animal/[id]/        # Prontuário completo, saúde, GPS e custódia
    │   ├── admin/              # Curadoria e exportação ZIP do dataset
    │   └── SyncManager.tsx     # Sincronização da fila offline
    ├── components/             # AppShell, PhotoGrid, PhotoLightbox, AnimalHealthTabs, FarmLocationFields
    └── lib/                    # ai.ts, auth.ts, bluetooth-rfid.ts, local-onnx.ts, prisma.ts, storage.ts, sync.ts
```

---

## 8. Interface e Fluxo de Navegação

```mermaid
flowchart LR
  A["/ (Landing)"] --> B["/login ou /register"]
  B --> C["/dashboard (Lote Coletado)"]
  C --> D["/identify (BLE RFID / Busca)"]
  D --> E["/animal/new (Cadastro)"]
  D --> F["/animal/[id] (Prontuário & Fotos)"]
  E --> F
  C --> G["/camera (Captura Guiada)"]
  G --> F
  C --> H["/admin (Exportação ZIP do Dataset)"]
  C --> I["/profile (Perfil)"]
```

Principais telas implementadas: `/login` e `/register`, `/dashboard` (lote de capturas), `/identify` (leitura RFID BLE e busca por brinco), `/camera` (retícula anatômica com validação Edge ONNX), `/animal/[id]` (prontuário completo, galeria, saúde, GPS e custódia) e `/admin` (curadoria e exportação ZIP com `metadata.csv` e `manifest.json`).

---

## 9. APIs

Route Handlers consolidados em `src/app/api/` (autenticados via sessão NextAuth v5):

| Método | URL | Descrição |
|---|---|---|
| `GET` | `/api/health` | Status da aplicação (`mode: "dataset-capture"`) |
| `POST` / `GET` | `/api/auth/[...nextauth]` · `/api/auth/register` · `/api/auth/me` | Login NextAuth, cadastro e perfil |
| `GET` / `POST` / `PATCH` / `DELETE` | `/api/animals` · `/api/animals/:id` · `rfid-scan` · `collaborators` · `vaccines` · `diseases` · `locations` · `observations` | CRUD de animais, RFID, custódia e prontuário |
| `GET` / `POST` / `DELETE` | `/api/photos/:id` · `/api/photos/score` (`/api/ai/score`) · `/api/photos/upload` (`/api/upload`) · `recalibrate` | Upload, score de enquadramento, entrega WebP e recalibração |
| `GET` / `POST` / `PATCH` / `DELETE` | `/api/admin/stats` · `animals` · `users` · `recalibrate` · `export` (`/api/export`) | Gestão administrativa e exportação ZIP (`metadata.csv` + `manifest.json` + fotos) |

**Exemplo de Requisição e Resposta (`GET /api/health`):**

Requisição:
```http
GET /api/health
```

Resposta (`200 OK`):
```json
{
  "status": "ok",
  "service": "cattle-capture",
  "mode": "dataset-capture",
  "timestamp": "2026-12-02T00:00:00.000Z"
}
```

---

## 10. Testes e Verificação

Não há suíte de testes unitários automatizados configurada em `src/`. A validação é realizada por checagem estática TypeScript, lint e build de produção:

```bash
npx tsc --noEmit     # Checagem estática de tipos
npm run lint         # Análise ESLint
npm run build        # prepare-dev + prisma generate + build-db + next build --webpack
```

---

## Melhorias para a Próxima Equipe (Roadmap / Handoff)

1. **Utilizar este sistema de coleta desenvolvido (`CattleCapture`) para gerar um dataset próprio:** Coletar capturas padronizadas em campo com guarda de enquadramento (`identifier.onnx`), metadados zootécnicos e exportação em ZIP/CSV.
2. **Consultar especialista para realizar anotações do dataset:** Contar com médico-veterinário ou zootecnista para auditar e atribuir os rótulos de Índice de Condição Corporal (ICS `1,0–5,0`) nas imagens exportadas.
3. **Separar a IA de ICS do backend principal (se necessário):** No ecossistema **CattleVision**, avaliar a separação do serviço de inferência ICS para um worker/microserviço independente conforme demanda de memória e escala.
4. **Adicionar a nova IA de ICS gerada com o dataset próprio no sistema:** Treinar o modelo de ICS com o dataset próprio anotado e incorporá-lo ao **CattleVision** mantendo o **CattleCapture** focado em coleta contínua.
