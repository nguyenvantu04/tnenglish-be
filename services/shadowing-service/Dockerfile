# ONNX Runtime uses glibc native libraries; Alpine/musl is not compatible.
FROM node:22-bullseye-slim AS node-runtime
FROM eclipse-temurin:21-jre-jammy
COPY --from=node-runtime /usr/local/bin/node /usr/local/bin/node
WORKDIR /app

# Media tools and the yt-dlp JavaScript runtime; image refreshes pick up extractor fixes.
RUN apt-get update && apt-get install -y --no-install-recommends \
        ffmpeg curl ca-certificates python3 python3-venv libgomp1 libstdc++6 libasound2 libssl3 \
    && rm -rf /var/lib/apt/lists/* \
    && python3 -m venv /opt/yt-dlp \
    && /opt/yt-dlp/bin/pip install --no-cache-dir "yt-dlp[default]" \
    && ln -s /opt/yt-dlp/bin/yt-dlp /usr/local/bin/yt-dlp \
    && groupadd --gid 10001 tnenglish \
    && useradd --uid 10001 --gid 10001 --no-create-home tnenglish \
    && mkdir -p /app/uploads /app/models /app/private-media \
    && chown -R tnenglish:tnenglish /app

COPY --chown=10001:10001 target/tnenglish-shadowing-service-*.jar app.jar

USER 10001:10001
EXPOSE 8082
ENTRYPOINT ["java", "-Djava.security.egd=file:/dev/./urandom", "-jar", "app.jar"]
