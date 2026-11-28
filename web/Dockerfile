# Clappin web. Build from the repository root (docker-compose.yml does this), because the app also reads ../shared.
FROM node:22-alpine

ENV NODE_ENV=production \
    PORT=3000

WORKDIR /app

# No dependencies to install: the server uses only what Node ships with.
COPY web/package.json ./package.json
COPY web/server.js ./server.js
COPY web/lib ./lib
COPY web/public ./public
COPY shared ./shared

USER node
EXPOSE 3000

HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- "http://127.0.0.1:${PORT}/api/health" >/dev/null || exit 1

CMD ["node", "server.js"]
