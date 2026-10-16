# Current BE architecture

The backend is currently a modular monorepo with two independently runnable
Spring Boot applications:

```text
be-tnenglish/
├── gateway/
│   └── src/
├── services/
│   ├── api/
│   │   └── src/
│   └── dictation-service/
│       └── src/
├── docs/
├── pom.xml
├── mvnw
└── mvnw.cmd
```

## Request and service communication

The gateway owns public port `8080`, which keeps the existing frontend API
base URL unchanged. It forwards HTTP requests and the `/ws` WebSocket endpoint
to the API service on internal port `8081`.

```text
Frontend :8080
    |
    v
Gateway :8080
    |
    v
API service :8081
```

The API and dictation worker communicate asynchronously through RabbitMQ:

```text
API service
    └── dictation.exchange
          └── dictation.video-download.external.queue
                    |
                    v
             Dictation worker
                    |
                    v
          dictation.processing.completed
                    |
                    v
API service completion consumer
```

There are currently no other backend services. Therefore auth, learning,
premium, and notification are still modules of the API service rather than
independent network services.

## API service

`services/api` is the current application-facing service. It owns the
existing REST API, authentication, users, vocabulary, learning progress,
dictation domain data, premium payments, administration, uploads, and
WebSocket endpoints. It remains one deployable application for now so the
frontend API contract and local development flow stay unchanged.

The code is intentionally kept in its current packages during this structural
step. Future domain extraction should first create a bounded context inside
this application, then move that context to its own service only when its
ownership and integration contract are stable.

## Dictation service

`services/dictation-service` is the existing standalone media worker. It
consumes and publishes RabbitMQ messages and does not own the API database.
The API service remains the owner of dictation lessons, sentences, results,
and user-facing notifications.

## Extraction rules

- Do not share JPA entities between services.
- Share only versioned integration contracts and small technical libraries.
- A service owns its entities, repositories, migrations, and business rules.
- Cross-service references use identifiers and messages/API contracts.
- Keep the API service as the compatibility boundary until a domain has been
  extracted and verified independently.
