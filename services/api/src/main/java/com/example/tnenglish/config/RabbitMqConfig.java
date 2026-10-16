package com.example.tnenglish.config;

import com.example.tnenglish.rabbitmq.constant.RabbitMqConstants;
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

@Configuration
public class RabbitMqConfig {

    @Bean
    DirectExchange dictationExchange() {
        return new DirectExchange(RabbitMqConstants.DICTATION_EXCHANGE);
    }

    @Bean
    Queue dictationVideoDownloadQueue() {
        return QueueBuilder
                .durable(RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_QUEUE)
                // Route message bị reject (vd. hết retry) sang DLX — tránh mất message.
                .withArgument("x-dead-letter-exchange", RabbitMqConstants.DICTATION_DLX)
                .withArgument("x-dead-letter-routing-key", RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_DL_ROUTING_KEY)
                .build();
    }

    @Bean
    Binding dictationVideoDownloadBinding(Queue dictationVideoDownloadQueue, DirectExchange dictationExchange) {
        return BindingBuilder
                .bind(dictationVideoDownloadQueue)
                .to(dictationExchange)
                .with(RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_ROUTING_KEY);
    }

    @Bean
    Queue dictationExternalVideoDownloadQueue() {
        return QueueBuilder
                .durable(RabbitMqConstants.DICTATION_EXTERNAL_VIDEO_DOWNLOAD_QUEUE)
                .withArgument("x-dead-letter-exchange", RabbitMqConstants.DICTATION_DLX)
                .withArgument("x-dead-letter-routing-key", RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_DL_ROUTING_KEY)
                .build();
    }

    @Bean
    Binding dictationExternalVideoDownloadBinding(
            Queue dictationExternalVideoDownloadQueue,
            DirectExchange dictationExchange) {
        return BindingBuilder
                .bind(dictationExternalVideoDownloadQueue)
                .to(dictationExchange)
                .with(RabbitMqConstants.DICTATION_EXTERNAL_VIDEO_DOWNLOAD_ROUTING_KEY);
    }

    @Bean
    Queue dictationProcessingCompletedQueue() {
        return QueueBuilder
                .durable(RabbitMqConstants.DICTATION_PROCESSING_COMPLETED_QUEUE)
                .withArgument("x-dead-letter-exchange", RabbitMqConstants.DICTATION_DLX)
                .withArgument("x-dead-letter-routing-key",
                        RabbitMqConstants.DICTATION_PROCESSING_COMPLETED_DL_ROUTING_KEY)
                .build();
    }

    @Bean
    Binding dictationProcessingCompletedBinding(
            Queue dictationProcessingCompletedQueue,
            DirectExchange dictationExchange) {
        return BindingBuilder
                .bind(dictationProcessingCompletedQueue)
                .to(dictationExchange)
                .with(RabbitMqConstants.DICTATION_PROCESSING_COMPLETED_ROUTING_KEY);
    }

    @Bean
    DirectExchange dictationDeadLetterExchange() {
        return new DirectExchange(RabbitMqConstants.DICTATION_DLX);
    }

    @Bean
    Queue dictationProcessingCompletedDeadLetterQueue() {
        return QueueBuilder
                .durable(RabbitMqConstants.DICTATION_PROCESSING_COMPLETED_DLQ)
                .build();
    }

    @Bean
    Binding dictationProcessingCompletedDeadLetterBinding(
            Queue dictationProcessingCompletedDeadLetterQueue,
            DirectExchange dictationDeadLetterExchange) {
        return BindingBuilder
                .bind(dictationProcessingCompletedDeadLetterQueue)
                .to(dictationDeadLetterExchange)
                .with(RabbitMqConstants.DICTATION_PROCESSING_COMPLETED_DL_ROUTING_KEY);
    }

    @Bean
    Queue dictationVideoDownloadDeadLetterQueue() {
        return QueueBuilder
                .durable(RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_DLQ)
                .build();
    }

    @Bean
    Binding dictationVideoDownloadDeadLetterBinding(
            Queue dictationVideoDownloadDeadLetterQueue,
            DirectExchange dictationDeadLetterExchange) {
        return BindingBuilder
                .bind(dictationVideoDownloadDeadLetterQueue)
                .to(dictationDeadLetterExchange)
                .with(RabbitMqConstants.DICTATION_VIDEO_DOWNLOAD_DL_ROUTING_KEY);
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
