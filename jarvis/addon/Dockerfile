ARG BUILD_FROM
FROM $BUILD_FROM
RUN apk add --no-cache nodejs npm bash curl git jq ripgrep libgcc libstdc++ \
 && npm install -g @anthropic-ai/claude-code
ENV USE_BUILTIN_RIPGREP=0
COPY server.js /app/server.js
COPY www /app/www
COPY ha-state /usr/local/bin/ha-state
COPY run.sh /run.sh
RUN chmod +x /run.sh /usr/local/bin/ha-state
CMD ["/run.sh"]
