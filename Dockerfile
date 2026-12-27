# openGym all-in-one: api (node) + frontend (nginx) num único container,
# para rodar como um serviço combinado na Northflank (plano free).
# O código-fonte é clonado no build — este repo só precisa destes 3 arquivos.

ARG OPENGYM_REF=v1.4.7

# ---- fonte -----------------------------------------------------------------
FROM alpine/git:latest AS src
ARG OPENGYM_REF
RUN git clone --depth 1 --branch ${OPENGYM_REF} https://github.com/DuarteSantos8/openGym /src

# ---- build do frontend (React/Vite) ----------------------------------------
FROM node:26-alpine AS build
# frontend importa ../../../api/coach/core/*, então a posição relativa importa
WORKDIR /app/frontend
COPY --from=src /src/frontend/package.json /src/frontend/package-lock.json ./
RUN npm ci --ignore-scripts
COPY --from=src /src/api/coach/core/ /app/api/coach/core/
COPY --from=src /src/frontend/ ./
RUN npm run build

# ---- dependências da api ----------------------------------------------------
FROM node:26-alpine AS apideps
WORKDIR /app
COPY --from=src /src/api/package.json /src/api/package-lock.json ./
RUN npm ci --omit=dev --omit=optional && npm cache clean --force

# ---- dependências do mcp ------------------------------------------------------
FROM node:26-alpine AS mcpdeps
WORKDIR /app
COPY --from=src /src/mcp/package.json /src/mcp/package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

# ---- imagem final: node + nginx ---------------------------------------------
FROM node:26-alpine
RUN apk add --no-cache nginx && apk upgrade --no-cache

WORKDIR /app
COPY --from=src /src/api/ /app/
COPY --from=apideps /app/node_modules /app/node_modules

# MCP sobre HTTPS (conectores Claude/ChatGPT/Gemini): mcp/src/http.js na porta 3100.
# Importa helpers por caminho relativo, então a árvore replica o layout do repo:
# /app/mcp, /app/frontend/src/lib e /app/api/coach/core, cada um com seu package.json.
COPY --from=src /src/mcp/src/ /app/mcp/src/
COPY --from=src /src/mcp/package.json /app/mcp/package.json
COPY --from=mcpdeps /app/node_modules /app/mcp/node_modules
COPY --from=src /src/frontend/package.json /app/frontend/package.json
COPY --from=src /src/frontend/src/lib/ /app/frontend/src/lib/
COPY --from=src /src/api/package.json /app/api/package.json
COPY --from=src /src/api/coach/core/ /app/api/coach/core/

COPY --from=build /app/frontend/dist /usr/share/nginx/html
# mídia dos exercícios (licenciada para uso no openGym)
COPY --from=src /src/catalogue/media/ /usr/share/nginx/html/exercise-media/

COPY nginx.conf /etc/nginx/http.d/default.conf
COPY start.sh /start.sh
RUN sed -i 's/\r$//' /start.sh && chmod +x /start.sh

ENV NODE_ENV=production
ENV PORT=3000
ENV DATA_DIR=/data
# atrás do ingress da Northflank; nginx sobrescreve o X-Forwarded-For
ENV TRUST_PROXY=1

# porta pública do serviço na Northflank
EXPOSE 8080

CMD ["/start.sh"]
