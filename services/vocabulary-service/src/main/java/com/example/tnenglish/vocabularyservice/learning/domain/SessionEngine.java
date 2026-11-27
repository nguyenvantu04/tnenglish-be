package com.example.tnenglish.vocabularyservice.learning.domain;

import com.example.tnenglish.common.exception.AppException;
import com.example.tnenglish.vocabularyservice.exception.VocabularyErrorCode;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;
import java.util.UUID;

/**
 * Engine thuần. AGAIN requeue tối đa 3 lần là provisional, chưa phải parity đã audit.
 */
public final class SessionEngine {
    public static final ZoneId REVIEW_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    public static final Duration TTL = Duration.ofHours(24);
    public static final int MAX_LIMIT = 50;
    public static final int MAX_AGAIN = 3;
    public static final String AGAIN_POLICY = "PROVISIONAL_MAX_3_UNRESOLVED_PARITY";
    private static final java.util.Set<String> ALLOWED_MODES = java.util.Set.of(
            "FLASHCARD", "REVERSE", "TYPING", "LISTENING", "CLOZE", "MIXED"
    );
    private final LegacySm2Scheduler scheduler = new LegacySm2Scheduler();

    public PlannedSession plan(PlanInput input, Clock clock) {
        if (!ALLOWED_MODES.contains(input.mode())) {
            throw new AppException(VocabularyErrorCode.MODE_NOT_AVAILABLE);
        }
        if (!"SRS".equals(input.intent()) && !"CRAM".equals(input.intent())) {
            throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        }
        if (!"WORD_SET".equals(input.source()) && !"DAILY_DUE".equals(input.source())) {
            throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        }
        int limit = input.limit() == null ? 20 : input.limit();
        if (limit < 1 || limit > MAX_LIMIT) {
            throw new AppException(VocabularyErrorCode.INVALID_PAGE);
        }
        Instant now = clock.instant();
        Instant cutoff = endOfToday(clock);
        List<EligibleWord> selected = select(input, cutoff, limit);
        if (selected.isEmpty()) {
            throw new AppException(VocabularyErrorCode.INSUFFICIENT_ELIGIBLE_WORDS);
        }
        UUID sessionId = input.sessionId();
        List<SessionItem> items = new ArrayList<>();
        int position = 0;
        for (EligibleWord word : selected) {
            ProgressState progress = input.progress().getOrDefault(word.id(), ProgressState.fresh());
            items.add(SessionItem.create(
                    UUID.randomUUID(),
                    sessionId,
                    word,
                    position,
                    position == 0 ? "QUESTION" : "QUEUED",
                    1,
                    progress,
                    input.mode(),
                    input.seed()));
            position++;
        }
        SessionState session = new SessionState(
                sessionId,
                input.userId(),
                input.source(),
                input.sourceId(),
                input.intent(),
                input.mode(),
                "ACTIVE",
                0,
                input.seed(),
                now.plus(TTL),
                countSummary(items, 0),
                0);
        return new PlannedSession(session, items);
    }

    public Transition reveal(SessionState session, List<SessionItem> items, UUID occurrenceId, int expectedRevision, Instant now) {
        assertActive(session, now, expectedRevision);
        SessionItem item = requireItem(items, occurrenceId);
        if (!"QUESTION".equals(item.state())) {
            throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        }
        List<SessionItem> nextItems = replace(items, item.withState("REVEALED")
                .withCheckOutcome("REVEALED")
                .withPreviewAsOf(now));
        return new Transition(session.withRevision(session.revision() + 1), nextItems, null, null, false, false);
    }

    public Transition check(
            SessionState session,
            List<SessionItem> items,
            UUID occurrenceId,
            int expectedRevision,
            String typedAnswer,
            Instant now) {
        assertActive(session, now, expectedRevision);
        SessionItem item = requireItem(items, occurrenceId);
        if (!"QUESTION".equals(item.state())) {
            throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        }
        boolean isCorrect = isAnswerMatch(typedAnswer, item.promptWord());
        String outcome = isCorrect ? "CORRECT" : "INCORRECT";
        SessionItem updatedItem = item.withState("REVEALED")
                .withCheckOutcome(outcome)
                .withUserAnswer(typedAnswer)
                .withPreviewAsOf(now);
        List<SessionItem> nextItems = replace(items, updatedItem);
        return new Transition(session.withRevision(session.revision() + 1), nextItems, null, null, false, false);
    }

    public Transition rate(
            SessionState session,
            List<SessionItem> items,
            ProgressState progress,
            UUID occurrenceId,
            int expectedSessionRevision,
            int expectedProgressRevision,
            String rating,
            Instant now) {
        assertActive(session, now, expectedSessionRevision);
        SessionItem item = requireItem(items, occurrenceId);
        if (!"REVEALED".equals(item.state())) {
            throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        }
        int quality = quality(rating);
        boolean cram = "CRAM".equals(session.intent());
        if (!cram && !pinnedMatches(item, progress, expectedProgressRevision)) {
            throw new AppException(VocabularyErrorCode.REVISION_CONFLICT);
        }
        List<SessionItem> nextItems = replace(items, item.withState("DONE"));
        ProgressState updated = progress;
        ReviewFact review = null;
        boolean srs = "SRS".equals(session.intent());
        if (srs) {
            LegacySm2Scheduler.ScheduleStep step = scheduler.apply(
                    progress.easeFactor(), progress.intervalDays(), progress.repetitions(), quality, now);
            updated = progress.after(step);
            review = new ReviewFact(progress, updated, quality, item.vocabularyId());
        }
        boolean requeued = false;
        if (quality < 3 && item.exposureCount() < MAX_AGAIN) {
            int maxPosition = nextItems.stream().mapToInt(SessionItem::queuePosition).max().orElse(0);
            nextItems.add(item.requeue(UUID.randomUUID(), maxPosition + 1, updated));
            requeued = true;
        }
        nextItems = activateNext(nextItems);
        return new Transition(
                session.withRevision(session.revision() + 1),
                nextItems,
                srs ? updated : null,
                review,
                requeued,
                quality < 3 && !requeued);
    }

    public SessionState finish(SessionState session, List<SessionItem> items, int expectedRevision, Instant now, boolean abandon) {
        if ("COMPLETED".equals(session.status()) && !abandon) {
            return session;
        }
        if ("ABANDONED".equals(session.status()) && abandon) {
            return session;
        }
        if (!"ACTIVE".equals(session.status())) {
            throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        }
        assertOwnerAlive(session, now);
        if (session.revision() != expectedRevision) {
            throw new AppException(VocabularyErrorCode.REVISION_CONFLICT);
        }
        boolean open = items.stream().anyMatch(item -> "QUESTION".equals(item.state()) || "REVEALED".equals(item.state()) || "QUEUED".equals(item.state()));
        if (!abandon && open) {
            throw new AppException(VocabularyErrorCode.NOT_FINISHED);
        }
        return session.withStatus(abandon ? "ABANDONED" : "COMPLETED").withRevision(session.revision() + 1);
    }

    public static Instant endOfToday(Clock clock) {
        return LocalDate.now(clock.withZone(REVIEW_ZONE)).plusDays(1).atStartOfDay(REVIEW_ZONE).toInstant();
    }

    public static List<RatingPreview> previews(ProgressState progress, Instant now) {
        LegacySm2Scheduler scheduler = new LegacySm2Scheduler();
        List<RatingPreview> previews = new ArrayList<>();
        for (String rating : List.of("AGAIN", "HARD", "GOOD", "EASY")) {
            LegacySm2Scheduler.ScheduleStep step = scheduler.apply(
                    progress.easeFactor(), progress.intervalDays(), progress.repetitions(), quality(rating), now);
            previews.add(new RatingPreview(rating, step.intervalDays(), step.status(), step.nextReviewAt()));
        }
        return previews;
    }

    private List<EligibleWord> select(PlanInput input, Instant cutoff, int limit) {
        Map<Long, ProgressState> progress = input.progress();
        // Filter before due/new ordering, CRAM shuffle and limit.
        List<EligibleWord> pool = new ArrayList<>(input.words().stream().filter(word ->
                (!"LISTENING".equals(input.mode()) || canListen(word))
                && (!"CLOZE".equals(input.mode()) || makeClozePrompt(word.word(), word.example()) != null)).toList());
        if ("CRAM".equals(input.intent())) {
            pool.sort(Comparator.comparingLong(EligibleWord::id));
            Random random = new Random(input.seed());
            for (int i = pool.size() - 1; i > 0; i--) {
                int swap = random.nextInt(i + 1);
                EligibleWord left = pool.get(i);
                pool.set(i, pool.get(swap));
                pool.set(swap, left);
            }
            return pool.stream().limit(limit).toList();
        }
        List<EligibleWord> due = pool.stream()
                .filter(word -> isDue(progress.get(word.id()), cutoff))
                .sorted(Comparator
                        .comparing((EligibleWord word) -> progress.get(word.id()).nextReviewAt())
                        .thenComparingLong(EligibleWord::id))
                .toList();
        List<EligibleWord> selected = new ArrayList<>(due);
        if ("WORD_SET".equals(input.source())) {
            pool.stream()
                    .filter(word -> !progress.containsKey(word.id()) || "NEW".equals(progress.get(word.id()).status()))
                    .sorted(Comparator.comparingInt(EligibleWord::displayOrder).thenComparingLong(EligibleWord::id))
                    .forEach(selected::add);
        }
        return selected.stream().limit(limit).toList();
    }

    private static boolean isDue(ProgressState progress, Instant cutoff) {
        return progress != null
                && !"NEW".equals(progress.status())
                && progress.nextReviewAt() != null
                && progress.nextReviewAt().isBefore(cutoff);
    }

    private static void assertActive(SessionState session, Instant now, int expectedRevision) {
        assertOwnerAlive(session, now);
        if (!"ACTIVE".equals(session.status())) {
            throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        }
        if (session.revision() != expectedRevision) {
            throw new AppException(VocabularyErrorCode.REVISION_CONFLICT);
        }
    }

    private static void assertOwnerAlive(SessionState session, Instant now) {
        if (!now.isBefore(session.expiresAt())) {
            throw new AppException(VocabularyErrorCode.SESSION_EXPIRED);
        }
    }

    private static SessionItem requireItem(List<SessionItem> items, UUID occurrenceId) {
        return items.stream()
                .filter(item -> item.occurrenceId().equals(occurrenceId))
                .findFirst()
                .orElseThrow(() -> new AppException(VocabularyErrorCode.INVALID_SESSION_STATE));
    }

    private static List<SessionItem> replace(List<SessionItem> items, SessionItem updated) {
        List<SessionItem> next = new ArrayList<>();
        for (SessionItem item : items) {
            next.add(item.occurrenceId().equals(updated.occurrenceId()) ? updated : item);
        }
        return next;
    }

    private static List<SessionItem> activateNext(List<SessionItem> items) {
        boolean active = items.stream().anyMatch(item -> "QUESTION".equals(item.state()) || "REVEALED".equals(item.state()));
        if (active) {
            return items;
        }
        List<SessionItem> next = new ArrayList<>(items);
        next.stream()
                .filter(item -> "QUEUED".equals(item.state()))
                .min(Comparator.comparingInt(SessionItem::queuePosition))
                .ifPresent(item -> {
                    int index = next.indexOf(item);
                    next.set(index, item.withState("QUESTION"));
                });
        return next;
    }

    public static int quality(String rating) {
        return switch (rating) {
            case "AGAIN" -> 0;
            case "HARD" -> 2;
            case "GOOD" -> 4;
            case "EASY" -> 5;
            default -> throw new AppException(VocabularyErrorCode.INVALID_SESSION_STATE);
        };
    }

    public record EligibleWord(
            long id,
            String word,
            String meaning,
            String ipa,
            int displayOrder,
            boolean premium,
            boolean published,
            String example,
            String imageUrl,
            String audioUrl) {
        public EligibleWord(long id, String word, String meaning, String ipa, int displayOrder) {
            this(id, word, meaning, ipa, displayOrder, false, true, null, null, null);
        }
    }

    public record ProgressState(
            long vocabularyId,
            double easeFactor,
            int intervalDays,
            int repetitions,
            String status,
            Instant nextReviewAt,
            int revision,
            int totalCorrect,
            int totalIncorrect,
            boolean existing) {
        public static ProgressState fresh() {
            return new ProgressState(0, 2.5, 0, 0, "NEW", null, 0, 0, 0, false);
        }

        public ProgressState withVocabularyId(long vocabularyId) {
            return new ProgressState(vocabularyId, easeFactor, intervalDays, repetitions, status, nextReviewAt,
                    revision, totalCorrect, totalIncorrect, existing);
        }

        public ProgressState after(LegacySm2Scheduler.ScheduleStep step) {
            return new ProgressState(
                    vocabularyId,
                    step.easeFactor(),
                    step.intervalDays(),
                    step.repetitions(),
                    step.status(),
                    step.nextReviewAt(),
                    revision + 1,
                    totalCorrect + (step.correct() ? 1 : 0),
                    totalIncorrect + (step.correct() ? 0 : 1),
                    true);
        }
    }

    public record PlanInput(
            UUID sessionId,
            String userId,
            String source,
            Long sourceId,
            String intent,
            String mode,
            Integer limit,
            long seed,
            List<EligibleWord> words,
            Map<Long, ProgressState> progress) {
    }

    public record SessionState(
            UUID id,
            String userId,
            String source,
            Long sourceId,
            String intent,
            String mode,
            String status,
            int revision,
            long seed,
            Instant expiresAt,
            String summary,
            int reinforcementCount) {
        public SessionState withRevision(int revision) {
            return new SessionState(id, userId, source, sourceId, intent, mode, status, revision, seed, expiresAt, summary, reinforcementCount);
        }

        public SessionState withStatus(String status) {
            return new SessionState(id, userId, source, sourceId, intent, mode, status, revision, seed, expiresAt, summary, reinforcementCount);
        }

        public SessionState withSummary(String summary) {
            return new SessionState(id, userId, source, sourceId, intent, mode, status, revision, seed, expiresAt, summary, reinforcementCount);
        }

        public SessionState withReinforcement(int reinforcementCount) {
            return new SessionState(id, userId, source, sourceId, intent, mode, status, revision, seed, expiresAt, summary, reinforcementCount);
        }
    }

    public record SessionItem(
            UUID occurrenceId,
            UUID sessionId,
            long vocabularyId,
            int queuePosition,
            String state,
            int exposureCount,
            int expectedProgressRevision,
            String promptWord,
            String promptMeaning,
            String promptIpa,
            String example,
            String imageUrl,
            String audioUrl,
            boolean premium,
            boolean published,
            double pinnedEase,
            int pinnedInterval,
            int pinnedRepetitions,
            String pinnedStatus,
            Instant pinnedNextReviewAt,
            Instant previewAsOf,
            String itemMode,
            String clozePrompt,
            String checkOutcome,
            String userAnswer) {
        public static SessionItem create(
                UUID occurrenceId,
                UUID sessionId,
                EligibleWord word,
                int position,
                String state,
                int exposure,
                ProgressState progress,
                String sessionMode,
                long seed) {
            ProgressState pinned = progress == null ? ProgressState.fresh() : progress;
            String resolvedMode = resolveItemMode(sessionMode, word, position, seed);
            String cloze = "CLOZE".equals(resolvedMode)
                    ? makeClozePrompt(word.word(), word.example())
                    : null;
            return new SessionItem(occurrenceId, sessionId, word.id(), position, state, exposure, pinned.revision(),
                    word.word(), word.meaning(), word.ipa(), word.example(), word.imageUrl(), word.audioUrl(),
                    word.premium(), word.published(), pinned.easeFactor(), pinned.intervalDays(), pinned.repetitions(),
                    pinned.status(), pinned.nextReviewAt(), null, resolvedMode, cloze, null, null);
        }

        public SessionItem withState(String state) {
            return new SessionItem(occurrenceId, sessionId, vocabularyId, queuePosition, state, exposureCount,
                    expectedProgressRevision, promptWord, promptMeaning, promptIpa, example, imageUrl, audioUrl,
                    premium, published, pinnedEase, pinnedInterval, pinnedRepetitions, pinnedStatus,
                    pinnedNextReviewAt, previewAsOf, itemMode, clozePrompt, checkOutcome, userAnswer);
        }

        public SessionItem withPreviewAsOf(Instant previewAsOf) {
            return new SessionItem(occurrenceId, sessionId, vocabularyId, queuePosition, state, exposureCount,
                    expectedProgressRevision, promptWord, promptMeaning, promptIpa, example, imageUrl, audioUrl,
                    premium, published, pinnedEase, pinnedInterval, pinnedRepetitions, pinnedStatus,
                    pinnedNextReviewAt, previewAsOf, itemMode, clozePrompt, checkOutcome, userAnswer);
        }

        public SessionItem withCheckOutcome(String checkOutcome) {
            return new SessionItem(occurrenceId, sessionId, vocabularyId, queuePosition, state, exposureCount,
                    expectedProgressRevision, promptWord, promptMeaning, promptIpa, example, imageUrl, audioUrl,
                    premium, published, pinnedEase, pinnedInterval, pinnedRepetitions, pinnedStatus,
                    pinnedNextReviewAt, previewAsOf, itemMode, clozePrompt, checkOutcome, userAnswer);
        }

        public SessionItem withUserAnswer(String userAnswer) {
            return new SessionItem(occurrenceId, sessionId, vocabularyId, queuePosition, state, exposureCount,
                    expectedProgressRevision, promptWord, promptMeaning, promptIpa, example, imageUrl, audioUrl,
                    premium, published, pinnedEase, pinnedInterval, pinnedRepetitions, pinnedStatus,
                    pinnedNextReviewAt, previewAsOf, itemMode, clozePrompt, checkOutcome, userAnswer);
        }

        public SessionItem requeue(UUID occurrenceId, int position, ProgressState pinned) {
            ProgressState next = pinned == null ? ProgressState.fresh() : pinned;
            return new SessionItem(occurrenceId, sessionId, vocabularyId, position, "QUEUED", exposureCount + 1, next.revision(),
                    promptWord, promptMeaning, promptIpa, example, imageUrl, audioUrl, premium, published,
                    next.easeFactor(), next.intervalDays(), next.repetitions(), next.status(), next.nextReviewAt(), null,
                    itemMode, clozePrompt, null, null);
        }
    }

    public static String resolveItemMode(String sessionMode, EligibleWord word, int position, long seed) {
        if (!"MIXED".equals(sessionMode)) {
            return sessionMode;
        }
        List<String> viable = new ArrayList<>();
        viable.add("FLASHCARD");
        viable.add("REVERSE");
        viable.add("TYPING");
        if (canListen(word)) {
            viable.add("LISTENING");
        }
        if (word.example() != null && containsWord(word.example(), word.word())) {
            viable.add("CLOZE");
        }
        int idx = (int) Math.abs((seed + position * 31L) % viable.size());
        return viable.get(idx);
    }

    /** Ưu tiên bản ghi âm; từ có chữ vẫn nghe được bằng TTS tiếng Anh của thiết bị. */
    public static boolean canListen(EligibleWord word) {
        return (word.audioUrl() != null && !word.audioUrl().isBlank())
                || (word.word() != null && word.word().codePoints().anyMatch(Character::isLetter));
    }

    public static String makeClozePrompt(String word, String example) {
        if (example == null || example.isBlank() || word == null || word.isBlank()) {
            return null;
        }
        String pattern = "(?i)\\b" + java.util.regex.Pattern.quote(word.trim()) + "\\b";
        String replaced = example.replaceAll(pattern, "______");
        // An unchanged sentence is not a cloze prompt; never fall back to embedded substrings.
        return replaced.equals(example) ? null : replaced;
    }

    public static boolean containsWord(String sentence, String word) {
        return makeClozePrompt(word, sentence) != null;
    }

    public static boolean isAnswerMatch(String userInput, String targetWord) {
        if (userInput == null || targetWord == null) return false;
        String normUser = normalizeAnswer(userInput);
        String normTarget = normalizeAnswer(targetWord);
        return !normUser.isEmpty() && normUser.equals(normTarget);
    }

    public static String normalizeAnswer(String input) {
        if (input == null) return "";
        String s = java.text.Normalizer.normalize(input, java.text.Normalizer.Form.NFKC);
        s = s.replace('’', '\'').replace('‘', '\'').replace('`', '\'');
        s = s.replace('—', '-').replace('–', '-');
        s = s.replaceAll("\\s+", " ").trim();
        return s.toLowerCase(java.util.Locale.ROOT);
    }

    public record PlannedSession(SessionState session, List<SessionItem> items) {
    }

    public record ReviewFact(ProgressState before, ProgressState after, int quality, long vocabularyId) {
    }

    public record Transition(
            SessionState session,
            List<SessionItem> items,
            ProgressState progressWrite,
            ReviewFact review,
            boolean againRequeued,
            boolean reinforcement) {
    }

    public record RatingPreview(String rating, int intervalDays, String status, Instant nextReviewAt) {
    }

    public static int uniqueCompleted(List<SessionItem> items) {
        Map<Long, Boolean> open = new LinkedHashMap<>();
        for (SessionItem item : items) {
            open.merge(item.vocabularyId(), !"DONE".equals(item.state()), (left, right) -> left || right);
        }
        int done = 0;
        for (boolean stillOpen : open.values()) {
            if (!stillOpen) {
                done++;
            }
        }
        return done;
    }

    /** Không chứa plaintext của từ. */
    public static String countSummary(List<SessionItem> items, int reinforcement) {
        int unique = (int) items.stream().map(SessionItem::vocabularyId).distinct().count();
        return uniqueCompleted(items) + "/" + unique + ";reinforcement=" + reinforcement;
    }

    private static boolean pinnedMatches(SessionItem item, ProgressState progress, int expectedProgressRevision) {
        return expectedProgressRevision == item.expectedProgressRevision()
                && progress.revision() == item.expectedProgressRevision()
                && progress.intervalDays() == item.pinnedInterval()
                && progress.repetitions() == item.pinnedRepetitions()
                && Double.compare(progress.easeFactor(), item.pinnedEase()) == 0;
    }

    public static Map<Long, ProgressState> index(List<ProgressState> rows) {
        Map<Long, ProgressState> map = new LinkedHashMap<>();
        for (ProgressState row : rows) {
            map.put(row.vocabularyId(), row);
        }
        return map;
    }
}
