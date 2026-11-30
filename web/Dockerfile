# Clappin web. Build from the repository root (docker-compose.yml does this), because the app also reads ../shared.
FROM node:22-alpine

# CLAPPIN_API is the shared platform that holds the paid keys. It is set here so the image works however it is started
# (docker compose, docker run, or the Docker Desktop Run button). Override it, or set AZURE_SPEECH_KEY, to change that.
ENV NODE_ENV=production \
    PORT=3000 \
    CLAPPIN_API=https://api.clappin.app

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
