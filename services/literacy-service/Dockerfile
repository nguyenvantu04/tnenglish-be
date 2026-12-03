FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /workspace
COPY pom.xml ./
COPY ai-core ./ai-core
COPY common ./common
COPY media-core ./media-core
COPY gateway ./gateway
COPY services ./services
RUN mvn -B -pl services/literacy-service -am -Dmaven.test.skip=true package

FROM eclipse-temurin:21-jre-jammy
WORKDIR /app
RUN sed -i 's|http://|https://|g' /etc/apt/sources.list \
    && apt-get update -o APT::Update::Error-Mode=any && apt-get install -y --no-install-recommends curl ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 10001 tnenglish \
    && useradd --uid 10001 --gid 10001 --no-create-home tnenglish \
    && chown tnenglish:tnenglish /app
COPY --from=build --chown=10001:10001 /workspace/services/literacy-service/target/tnenglish-literacy-service-*.jar app.jar
USER 10001:10001
EXPOSE 8087
HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=4 \
  CMD curl --fail --silent http://127.0.0.1:8087/actuator/health || exit 1
ENTRYPOINT ["java", "-Djava.security.egd=file:/dev/./urandom", "-jar", "app.jar"]
