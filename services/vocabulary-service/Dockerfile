FROM eclipse-temurin:21-jre-alpine
WORKDIR /app

RUN addgroup -g 10001 -S tnenglish && adduser -u 10001 -S tnenglish -G tnenglish \
    && mkdir -p /app/uploads \
    && chown -R tnenglish:tnenglish /app

COPY --chown=10001:10001 target/tnenglish-vocabulary-service-*.jar app.jar

USER 10001:10001
EXPOSE 8085

ENTRYPOINT ["java", "-Djava.security.egd=file:/dev/./urandom", "-jar", "app.jar"]
