package com.example.tnenglish.rabbitmq.constant;

public final class RabbitMqConstants {

    private RabbitMqConstants() {
    }

    public static final String DICTATION_EXCHANGE = "dictation.exchange";

    public static final String DICTATION_VIDEO_DOWNLOAD_QUEUE = "dictation.video-download.queue";

    public static final String DICTATION_VIDEO_DOWNLOAD_ROUTING_KEY = "dictation.video-download";

    /**
     * Routing key dành cho media worker tách rời.
     * Giữ routing key cũ để rollback về consumer trong monolith không cần đổi schema hay API.
     */
    public static final String DICTATION_EXTERNAL_VIDEO_DOWNLOAD_QUEUE =
            "dictation.video-download.external.queue";

    public static final String DICTATION_EXTERNAL_VIDEO_DOWNLOAD_ROUTING_KEY =
            "dictation.video-download.external";

    public static final String DICTATION_PROCESSING_COMPLETED_QUEUE =
            "dictation.processing.completed.v1.queue";

    public static final String DICTATION_PROCESSING_COMPLETED_ROUTING_KEY =
            "dictation.processing.completed";

    public static final String DICTATION_PROCESSING_COMPLETED_DLQ =
            "dictation.processing.completed.dlq";

    public static final String DICTATION_PROCESSING_COMPLETED_DL_ROUTING_KEY =
            "dictation.processing.completed.dl";

    // Dead-letter exchange + queue cho message bị reject / hết retry.
    // Khi consumer fail vĩnh viễn, message được route vào DLX thay vì bị mất → có thể inspect/replay.
    public static final String DICTATION_DLX = "dictation.dlx";

    public static final String DICTATION_VIDEO_DOWNLOAD_DLQ = "dictation.video-download.dlq";

    public static final String DICTATION_VIDEO_DOWNLOAD_DL_ROUTING_KEY = "dictation.video-download.dl";
}
