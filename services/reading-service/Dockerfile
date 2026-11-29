FROM eclipse-temurin:21-jre-alpine
WORKDIR /app

RUN addgroup -g 10001 -S tnenglish && adduser -u 10001 -S tnenglish -G tnenglish

COPY --chown=10001:10001 target/tnenglish-reading-service-*.jar app.jar

USER 10001:10001
EXPOSE 8087

ENTRYPOINT ["java", "-Djava.security.egd=file:/dev/./urandom", "-jar", "app.jar"]
