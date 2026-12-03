FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /workspace
COPY pom.xml ./
COPY ai-core ./ai-core
COPY common ./common
COPY media-core ./media-core
COPY gateway ./gateway
COPY services ./services
RUN mvn -B -pl services/vocabulary-service -am -Dmaven.test.skip=true package

FROM eclipse-temurin:21-jre-alpine
WORKDIR /app

RUN addgroup -g 10001 -S tnenglish && adduser -u 10001 -S tnenglish -G tnenglish \
    && mkdir -p /app/uploads \
    && chown -R tnenglish:tnenglish /app

COPY --from=build --chown=10001:10001 /workspace/services/vocabulary-service/target/tnenglish-vocabulary-service-*.jar app.jar

USER 10001:10001
EXPOSE 8085

ENTRYPOINT ["java", "-Djava.security.egd=file:/dev/./urandom", "-jar", "app.jar"]
