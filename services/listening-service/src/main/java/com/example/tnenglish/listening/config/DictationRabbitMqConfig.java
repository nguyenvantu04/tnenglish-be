package com.example.tnenglish.listening.config;

import com.example.tnenglish.listening.dto.DictationProcessingCompletedMessage;
import com.example.tnenglish.listening.dto.DictationVideoDownloadMessage;
import com.example.tnenglish.listening.dto.DictationSentencePayload;
import com.example.tnenglish.listening.dto.DictationWordTiming;
import com.example.tnenglish.listening.dto.ShadowingImportMessage;
import com.example.tnenglish.listening.dto.ShadowingScoringMessage;
import org.springframework.amqp.core.Binding;
import org.springframework.amqp.core.BindingBuilder;
import org.springframework.amqp.core.DirectExchange;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.QueueBuilder;
import org.springframework.amqp.rabbit.connection.ConnectionFactory;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.amqp.support.converter.Jackson2JsonMessageConverter;
import org.springframework.amqp.support.converter.DefaultJackson2JavaTypeMapper;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class DictationRabbitMqConfig {

    public static final String EXCHANGE = "dictation.exchange";
    public static final String INPUT_QUEUE = "dictation.video-download.external.queue";
    public static final String INPUT_ROUTING_KEY = "dictation.video-download.external";
    public static final String COMPLETED_ROUTING_KEY = "dictation.processing.completed";
    public static final String COMPLETED_QUEUE = "dictation.processing.completed.v1.queue";
    public static final String DLX = "dictation.dlx";
    public static final String DL_ROUTING_KEY = "dictation.video-download.dl";
    public static final String COMPLETED_DLQ = "dictation.processing.completed.dlq";
    public static final String COMPLETED_DL_ROUTING_KEY = "dictation.processing.completed.dl";

    @Bean
    DirectExchange dictationExchange() {
        return new DirectExchange(EXCHANGE);
    }

    @Bean
    Queue inputQueue() {
        return QueueBuilder.durable(INPUT_QUEUE)
                .withArgument("x-dead-letter-exchange", DLX)
                .withArgument("x-dead-letter-routing-key", DL_ROUTING_KEY)
                .build();
    }

    @Bean
    Binding inputBinding(Queue inputQueue, DirectExchange dictationExchange) {
        return BindingBuilder.bind(inputQueue)
                .to(dictationExchange)
                .with(INPUT_ROUTING_KEY);
    }

    // ===== Completion queue: service TỰ publish (worker) → TỰ consume (web) trong cùng JVM =====

    @Bean
    Queue completedQueue() {
        return QueueBuilder.durable(COMPLETED_QUEUE)
                .withArgument("x-dead-letter-exchange", DLX)
                .withArgument("x-dead-letter-routing-key", COMPLETED_DL_ROUTING_KEY)
                .build();
    }

    @Bean
    Binding completedBinding(Queue completedQueue, DirectExchange dictationExchange) {
        return BindingBuilder.bind(completedQueue)
                .to(dictationExchange)
                .with(COMPLETED_ROUTING_KEY);
    }

    @Bean
    DirectExchange deadLetterExchange() {
        return new DirectExchange(DLX);
    }

    @Bean
    Queue completedDeadLetterQueue() {
        return QueueBuilder.durable(COMPLETED_DLQ).build();
    }

    @Bean
    Binding completedDeadLetterBinding(Queue completedDeadLetterQueue, DirectExchange deadLetterExchange) {
        return BindingBuilder.bind(completedDeadLetterQueue)
                .to(deadLetterExchange)
                .with(COMPLETED_DL_ROUTING_KEY);
    }

    @Bean
    Queue videoDownloadDeadLetterQueue() {
        return QueueBuilder.durable("dictation.video-download.dlq").build();
    }

    @Bean
    Binding videoDownloadDeadLetterBinding(Queue videoDownloadDeadLetterQueue, DirectExchange deadLetterExchange) {
        return BindingBuilder.bind(videoDownloadDeadLetterQueue)
                .to(deadLetterExchange)
                .with(DL_ROUTING_KEY);
    }

    @Bean
    MessageConverter rabbitJsonMessageConverter() {
        var converter = new Jackson2JsonMessageConverter();
        var types = new DefaultJackson2JavaTypeMapper();
        // Giữ type-id trên wire và nhận job đã xếp hàng trước khi dời package Java.
        // Không cần để lại class/package cũ hoặc tin cậy tên class tùy ý từ message.
        types.setIdClassMapping(java.util.Map.of(
                "com.example.tnenglish.dictationworker.rabbitmq.message.DictationVideoDownloadMessage", DictationVideoDownloadMessage.class,
                "com.example.tnenglish.dictationworker.rabbitmq.message.DictationProcessingCompletedMessage", DictationProcessingCompletedMessage.class,
                "com.example.tnenglish.dictationworker.rabbitmq.message.DictationSentencePayload", DictationSentencePayload.class,
                "com.example.tnenglish.dictationworker.rabbitmq.message.DictationWordTiming", DictationWordTiming.class,
                "com.example.tnenglish.shadowingservice.catalog.ShadowingImportMessage", ShadowingImportMessage.class,
                "com.example.tnenglish.shadowingservice.rabbitmq.ShadowingScoringMessage", ShadowingScoringMessage.class));
        converter.setJavaTypeMapper(types);
        return converter;
    }

    @Bean
    RabbitTemplate rabbitTemplate(
            ConnectionFactory connectionFactory,
            MessageConverter rabbitJsonMessageConverter) {
        RabbitTemplate template = new RabbitTemplate(connectionFactory);
        template.setMessageConverter(rabbitJsonMessageConverter);
        return template;
    }
}
