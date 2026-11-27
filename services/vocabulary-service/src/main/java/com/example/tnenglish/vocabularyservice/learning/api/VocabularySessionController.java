package com.example.tnenglish.vocabularyservice.learning.api;

import com.example.tnenglish.common.dto.ApiResponse;
import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.catalog.domain.AccessPlan;
import com.example.tnenglish.vocabularyservice.catalog.domain.AccessRequest;
import com.example.tnenglish.vocabularyservice.catalog.domain.CatalogAccessPolicy;
import com.example.tnenglish.vocabularyservice.catalog.domain.ContentKind;
import com.example.tnenglish.vocabularyservice.catalog.domain.EntitlementLookup;
import com.example.tnenglish.vocabularyservice.catalog.domain.Learner;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;
import com.example.tnenglish.vocabularyservice.integration.auth.AuthEntitlementClient;
import com.example.tnenglish.vocabularyservice.learning.application.EligibleWordSource;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.CreateCommand;
import com.example.tnenglish.vocabularyservice.learning.application.SessionApplicationService.SessionView;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine;
import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/vocabulary/me/sessions")
public class VocabularySessionController {
    private final SessionApplicationService sessions;
    private final EligibleWordSource words;
    private final CatalogAccessPolicy access;
    private final AuthEntitlementClient entitlements;
    private final java.time.Clock clock;

    public VocabularySessionController(
            SessionApplicationService sessions,
            EligibleWordSource words,
            CatalogAccessPolicy access,
            AuthEntitlementClient entitlements,
            java.time.Clock clock) {
        this.sessions = sessions;
        this.words = words;
        this.access = access;
        this.entitlements = entitlements;
        this.clock = clock;
    }

    @PostMapping
    public ResponseEntity<ApiResponse<SessionView>> create(
            @RequestHeader(value = "Idempotency-Key", required = false) UUID idempotencyKey,
            @Valid @RequestBody CreateSessionBody body) {
        Learner learner = Learner.fromSecurityContext();
        validateCreate(body);
        if (idempotencyKey == null) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        SessionView view = sessions.create(learner, idempotencyKey, new CreateCommand(
                body.source(), body.sourceId(), body.intent(), body.mode(), body.limit(), body.seed() == null ? 1L : body.seed()),
                lookup -> loadEligible(learner, body, lookup));
        return ResponseEntity.ok(ApiResponse.success("Đã tạo phiên học", view));
    }

    public record SessionAvailability(java.util.Map<String, Long> counts, int maxSessionWords) { }

    @GetMapping("/availability")
    public ResponseEntity<ApiResponse<SessionAvailability>> availability(
            @RequestParam String source,
            @RequestParam(required = false) Long sourceId,
            @RequestParam String intent) {
        Learner learner = Learner.fromSecurityContext();
        validateCreate(new CreateSessionBody(source, sourceId, intent, "FLASHCARD", 1, 1L));
        SessionAvailability result = sessions.availability(learner, lookup -> {
            assertParentAccess(learner, source, sourceId, lookup);
            boolean excludePremium = lookup != EntitlementLookup.PREMIUM && !learner.admin();
            java.time.Instant cutoff = SessionEngine.endOfToday(clock);
            java.util.Map<String, Long> counts = new java.util.LinkedHashMap<>();
            for (String mode : List.of("FLASHCARD", "TYPING", "LISTENING", "REVERSE", "CLOZE", "MIXED")) {
                long count = List.of("TYPING", "REVERSE", "MIXED").contains(mode)
                        ? counts.get("FLASHCARD")
                        : words.count(new EligibleWordSource.Selection(learner.userId(), source, sourceId,
                                intent, excludePremium, cutoff, SessionEngine.MAX_LIMIT, 1L, mode));
                counts.put(mode, count);
            }
            return new SessionAvailability(counts, SessionEngine.MAX_LIMIT);
        });
        return ResponseEntity.ok(ApiResponse.success("Số từ khả dụng", result));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<SessionView>> get(@PathVariable UUID id) {
        return ResponseEntity.ok(ApiResponse.success("Phiên học", sessions.get(Learner.fromSecurityContext(), id)));
    }

    @PostMapping("/{id}/actions")
    public ResponseEntity<ApiResponse<SessionView>> action(@PathVariable UUID id, @RequestBody ActionBody body) {
        validateAction(body);
        Learner learner = Learner.fromSecurityContext();
        int expectedSessionRevision = body.expectedSessionRevision();
        SessionView view = switch (body.action()) {
            case "REVEAL" -> sessions.reveal(learner, id, body.clientEventId(), body.occurrenceId(), expectedSessionRevision);
            case "RATE" -> sessions.rate(learner, id, body.clientEventId(), body.occurrenceId(),
                    expectedSessionRevision, body.expectedProgressRevision(), body.rating());
            case "CHECK" -> sessions.check(learner, id, body.clientEventId(), body.occurrenceId(),
                    expectedSessionRevision, body.text() == null ? "" : body.text());
            default -> throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        };
        return ResponseEntity.ok(ApiResponse.success("Đã ghi nhận thao tác", view));
    }

    @PostMapping("/{id}/complete")
    public ResponseEntity<ApiResponse<SessionView>> complete(@PathVariable UUID id, @Valid @RequestBody TerminalBody body) {
        validateTerminal(body);
        return ResponseEntity.ok(ApiResponse.success("Đã kết thúc phiên",
                sessions.complete(Learner.fromSecurityContext(), id, body.clientEventId(), body.expectedSessionRevision())));
    }

    @PostMapping("/{id}/abandon")
    public ResponseEntity<ApiResponse<SessionView>> abandon(@PathVariable UUID id, @Valid @RequestBody TerminalBody body) {
        validateTerminal(body);
        return ResponseEntity.ok(ApiResponse.success("Đã rời phiên",
                sessions.abandon(Learner.fromSecurityContext(), id, body.clientEventId(), body.expectedSessionRevision())));
    }

    private List<EligibleWord> loadEligible(Learner learner, CreateSessionBody body, EntitlementLookup lookup) {
        assertParentAccess(learner, body.source(), body.sourceId(), lookup);
        boolean excludePremium = lookup != EntitlementLookup.PREMIUM && !learner.admin();
        int limit = body.limit() == null ? 20 : body.limit();
        return words.select(new EligibleWordSource.Selection(
                learner.userId(), body.source(), body.sourceId(), body.intent(), excludePremium,
                SessionEngine.endOfToday(clock), limit, body.seed() == null ? 1L : body.seed(), body.mode()));
    }

    private void assertParentAccess(Learner learner, String source, Long sourceId, EntitlementLookup resolved) {
        if (!"WORD_SET".equals(source)) {
            if (!"DAILY_DUE".equals(source)) {
                throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
            }
            return;
        }
        if (sourceId == null || sourceId <= 0) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        EligibleWordSource.ParentAccess parent = words.parent(sourceId);
        EntitlementLookup lookup = resolved == null ? EntitlementLookup.NOT_CONSULTED : resolved;
        if (parent.plan() == AccessPlan.PREMIUM && learner.authenticated() && !learner.admin()
                && lookup == EntitlementLookup.NOT_CONSULTED) {
            lookup = entitlements.lookup(learner.userId());
        }
        var decision = access.decide(new AccessRequest(
                parent.exists(), parent.published(), parent.plan(), ContentKind.PROTECTED, false, learner, lookup));
        if (decision.name().equals("ALLOW")) {
            return;
        }
        throw new AppException(switch (decision) {
            case NOT_FOUND -> VocabularyErrorCode.RESOURCE_NOT_FOUND;
            case AUTH_REQUIRED -> VocabularyErrorCode.AUTH_REQUIRED;
            case PREMIUM_REQUIRED -> VocabularyErrorCode.PREMIUM_REQUIRED;
            case ENTITLEMENT_UNAVAILABLE -> VocabularyErrorCode.ENTITLEMENT_UNAVAILABLE;
            case ACCOUNT_DEACTIVATED -> VocabularyErrorCode.ACCOUNT_DEACTIVATED;
            case ACCOUNT_NOT_FOUND -> VocabularyErrorCode.ACCOUNT_NOT_FOUND;
            case ALLOW -> VocabularyErrorCode.RESOURCE_NOT_FOUND;
        });
    }

    public record CreateSessionBody(
            @NotBlank String source,
            Long sourceId,
            @NotBlank String intent,
            @NotBlank String mode,
            @com.fasterxml.jackson.databind.annotation.JsonDeserialize(using = WholeWordCountDeserializer.class) Integer limit,
            Long seed) {
    }

    /** Không để Jackson tự cắt số thập phân thành số nguyên hoặc nhận chuỗi số. */
    public static class WholeWordCountDeserializer extends com.fasterxml.jackson.databind.JsonDeserializer<Integer> {
        @Override
        public Integer deserialize(com.fasterxml.jackson.core.JsonParser parser,
                com.fasterxml.jackson.databind.DeserializationContext context) throws java.io.IOException {
            if (!parser.hasToken(com.fasterxml.jackson.core.JsonToken.VALUE_NUMBER_INT)) {
                return (Integer) context.handleUnexpectedToken(Integer.class, parser);
            }
            return parser.getIntValue();
        }
    }

    private void validateCreate(CreateSessionBody body) {
        if (body == null || body.source() == null || body.intent() == null || body.mode() == null) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if (!"WORD_SET".equals(body.source()) && !"DAILY_DUE".equals(body.source())) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if (!"SRS".equals(body.intent()) && !"CRAM".equals(body.intent())) {
            throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        }
        if (!List.of("FLASHCARD", "REVERSE", "TYPING", "LISTENING", "CLOZE", "MIXED").contains(body.mode())) {
            throw new AppException(VocabularyErrorCode.MODE_NOT_AVAILABLE);
        }
        if ("WORD_SET".equals(body.source()) && (body.sourceId() == null || body.sourceId() <= 0)) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if ("DAILY_DUE".equals(body.source()) && body.sourceId() != null) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if (body.limit() != null && (body.limit() < 1 || body.limit() > 50)) {
            throw new AppException(VocabularyErrorCode.INVALID_PAGE);
        }
    }

    private void validateAction(ActionBody body) {
        if (body == null || body.clientEventId() == null || body.occurrenceId() == null || body.action() == null) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if (body.expectedSessionRevision() == null || body.expectedSessionRevision() < 0) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if (!"REVEAL".equals(body.action()) && !"RATE".equals(body.action()) && !"CHECK".equals(body.action())) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
        if ("CHECK".equals(body.action())) {
            if (body.text() == null) {
                throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
            }
        }
        if ("RATE".equals(body.action())) {
            if (body.rating() == null || body.expectedProgressRevision() == null || body.expectedProgressRevision() < 0) {
                throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
            }
            if (!List.of("AGAIN", "HARD", "GOOD", "EASY").contains(body.rating())) {
                throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
            }
        }
    }

    public record ActionBody(
            @NotNull UUID clientEventId,
            @NotNull UUID occurrenceId,
            @NotNull Integer expectedSessionRevision,
            Integer expectedProgressRevision,
            @NotBlank String action,
            String rating,
            String text) {
    }

    public record TerminalBody(@NotNull UUID clientEventId, @NotNull Integer expectedSessionRevision) {
    }

    private void validateTerminal(TerminalBody body) {
        if (body == null || body.clientEventId() == null || body.expectedSessionRevision() == null
                || body.expectedSessionRevision() < 0) {
            throw new AppException(VocabularyErrorCode.REQUEST_INVALID);
        }
    }
}
