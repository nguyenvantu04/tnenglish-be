# Build from repository root; no prebuilt/unreviewed host JAR is copied into the image.
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /workspace
COPY pom.xml ./
COPY ai-core ./ai-core
COPY common ./common
COPY media-core ./media-core
COPY gateway ./gateway
COPY services ./services
RUN mvn -B -pl services/listening-service -am -Dmaven.test.skip=true package

# ONNX and Azure speech bindings require glibc, not Alpine/musl.
FROM node:22-bullseye-slim AS node-runtime
FROM eclipse-temurin:21-jre-jammy
COPY --from=node-runtime /usr/local/bin/node /usr/local/bin/node
WORKDIR /app
RUN sed -i 's|http://|https://|g' /etc/apt/sources.list \
    && apt-get update -o APT::Update::Error-Mode=any && apt-get install -y --no-install-recommends \
      ffmpeg curl ca-certificates python3 python3-venv libgomp1 libstdc++6 libasound2 libssl3 \
    && rm -rf /var/lib/apt/lists/* \
    && python3 -m venv /opt/yt-dlp \
    && /opt/yt-dlp/bin/pip install --no-cache-dir "yt-dlp[default]" \
    && ln -s /opt/yt-dlp/bin/yt-dlp /usr/local/bin/yt-dlp \
    && groupadd --gid 10001 tnenglish \
    && useradd --uid 10001 --gid 10001 --no-create-home tnenglish \
    && mkdir -p /app/uploads /app/models /app/private-media \
    && chown -R tnenglish:tnenglish /app
COPY --from=build --chown=10001:10001 /workspace/services/listening-service/target/tnenglish-listening-service-*.jar app.jar
USER 10001:10001
EXPOSE 8084
HEALTHCHECK --interval=15s --timeout=5s --start-period=90s --retries=4 \
  CMD curl --fail --silent http://127.0.0.1:8084/actuator/health || exit 1
ENTRYPOINT ["java", "-Djava.security.egd=file:/dev/./urandom", "-jar", "app.jar"]
