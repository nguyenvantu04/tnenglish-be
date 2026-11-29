# Debian/glibc is required by the LiveKit native RTC bindings (do not use Alpine).
FROM node:24-bookworm-slim
ENV NODE_ENV=production
WORKDIR /app
# Native RTC bindings and outbound TLS need glibc and a CA bundle.
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/*
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts --no-audit --no-fund && npm cache clean --force
COPY --chown=node:node src ./src
COPY --chown=node:node docker-entrypoint.mjs ./docker-entrypoint.mjs
USER node
CMD ["node", "docker-entrypoint.mjs"]
