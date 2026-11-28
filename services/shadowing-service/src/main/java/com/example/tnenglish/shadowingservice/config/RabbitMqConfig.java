package com.example.tnenglish.shadowingservice.config;

import org.springframework.amqp.core.Binding;
import org.springframework.amqp.core.BindingBuilder;
import org.springframework.amqp.core.DirectExchange;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.QueueBuilder;
import org.springframework.amqp.rabbit.connection.ConnectionFactory;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.amqp.support.converter.Jackson2JsonMessageConverter;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.lang.NonNull;

/**
 * Topology RabbitMQ RIÊNG của shadowing-service (không đụng exchange của dictation):
 *
 * <pre>
 *   shadowing.exchange (direct)
 *     ├── shadowing.scoring.queue        ← api-side submit publish; chính service consume
 *     │     (DLX → shadowing.scoring.dlq khi retry 3 lần vẫn lỗi, ví dụ poison message)
 *     └── shadowing.scoring.dlq          ← quan sát/manual replay khi cần
 *   shadowing.dlx (direct)
 * </pre>
 *
 * Service TỰ consume queue của mình: HTTP request chỉ lưu file + row PENDING rồi
 * publish — toàn bộ phần AI (ffmpeg/Groq/Azure) chạy ở consumer nên timeout hay
 * outage bên thứ ba không ảnh hưởng request path.
 */
@Configuration
public class RabbitMqConfig {

    public static final String SHADOWING_EXCHANGE = "shadowing.exchange";
    public static final String SHADOWING_SCORING_QUEUE = "shadowing.scoring.queue";
    public static final String SHADOWING_SCORING_ROUTING_KEY = "shadowing.scoring";
    public static final String SHADOWING_DLX = "shadowing.dlx";
    public static final String SHADOWING_SCORING_DLQ = "shadowing.scoring.dlq";
    public static final String SHADOWING_SCORING_DL_ROUTING_KEY = "shadowing.scoring.dead";
    public static final String SHADOWING_IMPORT_QUEUE = "shadowing.import.queue";
    public static final String SHADOWING_IMPORT_ROUTING_KEY = "shadowing.import";
    public static final String SHADOWING_IMPORT_DLQ = "shadowing.import.dlq";
    public static final String SHADOWING_IMPORT_DL_ROUTING_KEY = "shadowing.import.dead";

    @Bean
    DirectExchange shadowingExchange() {
        return new DirectExchange(SHADOWING_EXCHANGE);
    }

    @Bean
    Queue shadowingScoringQueue() {
        return QueueBuilder.durable(SHADOWING_SCORING_QUEUE)
                .withArgument("x-dead-letter-exchange", SHADOWING_DLX)
                .withArgument("x-dead-letter-routing-key", SHADOWING_SCORING_DL_ROUTING_KEY)
                .build();
    }

    @Bean
    Binding shadowingScoringBinding(Queue shadowingScoringQueue, DirectExchange shadowingExchange) {
        return BindingBuilder.bind(shadowingScoringQueue)
                .to(shadowingExchange)
                .with(SHADOWING_SCORING_ROUTING_KEY);
    }

    @Bean
    DirectExchange shadowingDeadLetterExchange() {
        return new DirectExchange(SHADOWING_DLX);
    }

    @Bean
    Queue shadowingScoringDeadLetterQueue() {
        return QueueBuilder.durable(SHADOWING_SCORING_DLQ).build();
    }

    @Bean
    Binding shadowingScoringDeadLetterBinding(
            Queue shadowingScoringDeadLetterQueue, DirectExchange shadowingDeadLetterExchange) {
        return BindingBuilder.bind(shadowingScoringDeadLetterQueue)
                .to(shadowingDeadLetterExchange)
                .with(SHADOWING_SCORING_DL_ROUTING_KEY);
    }

    @Bean
    Queue shadowingImportQueue() {
        return QueueBuilder.durable(SHADOWING_IMPORT_QUEUE)
                .withArgument("x-dead-letter-exchange", SHADOWING_DLX)
                .withArgument("x-dead-letter-routing-key", SHADOWING_IMPORT_DL_ROUTING_KEY)
                .build();
    }

    @Bean
    Binding shadowingImportBinding(Queue shadowingImportQueue, DirectExchange shadowingExchange) {
        return BindingBuilder.bind(shadowingImportQueue)
                .to(shadowingExchange)
                .with(SHADOWING_IMPORT_ROUTING_KEY);
    }

    @Bean
    Queue shadowingImportDeadLetterQueue() {
        return QueueBuilder.durable(SHADOWING_IMPORT_DLQ).build();
    }

    @Bean
    Binding shadowingImportDeadLetterBinding(
            Queue shadowingImportDeadLetterQueue, DirectExchange shadowingDeadLetterExchange) {
        return BindingBuilder.bind(shadowingImportDeadLetterQueue)
                .to(shadowingDeadLetterExchange)
                .with(SHADOWING_IMPORT_DL_ROUTING_KEY);
    }

    @Bean
    MessageConverter rabbitJsonMessageConverter() {
        return new Jackson2JsonMessageConverter();
    }

    @Bean
    RabbitTemplate rabbitTemplate(
            @NonNull ConnectionFactory connectionFactory,
            @NonNull MessageConverter rabbitJsonMessageConverter) {
        RabbitTemplate rabbitTemplate = new RabbitTemplate(connectionFactory);
        rabbitTemplate.setMessageConverter(rabbitJsonMessageConverter);
        return rabbitTemplate;
    }
}
