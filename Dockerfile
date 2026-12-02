# ============================================================================
# CattleCapture — Dockerfile Multi-Stage de Produção (Next.js + Prisma + ONNX)
# ============================================================================
FROM node:22-slim AS builder

RUN apt-get update -y && apt-get install -y openssl python3 make g++ && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY package*.json ./
RUN npm ci --ignore-scripts --network-timeout=1000000 || npm install --ignore-scripts --network-timeout=1000000

ENV DATA_POSTGRES_PRISMA_URL="postgresql://postgres:postgres@localhost:5432/cattle_capture?schema=public"
ENV DATA_POSTGRES_URL_NON_POOLING="postgresql://postgres:postgres@localhost:5432/cattle_capture?schema=public"
ENV NEXT_TELEMETRY_DISABLED=1

COPY prisma ./prisma/
RUN npx prisma generate

COPY . .

RUN npx next build --webpack

FROM node:22-slim AS runner

RUN apt-get update -y && apt-get install -y openssl && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=builder /app ./

RUN mkdir -p /app/storage/uploads

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"
ENV AUTH_TRUST_HOST="true"

EXPOSE 3000

CMD ["sh", "-c", "npx prisma migrate deploy && npm run start"]
