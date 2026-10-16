package com.example.tnenglish.dictationworker.config;

import com.example.tnenglish.dictationworker.message.DictationProcessingCompletedMessage;
import com.example.tnenglish.dictationworker.message.DictationVideoDownloadMessage;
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

@Configuration
public class RabbitMqConfig {

    public static final String EXCHANGE = "dictation.exchange";
    public static final String INPUT_QUEUE = "dictation.video-download.external.queue";
    public static final String INPUT_ROUTING_KEY = "dictation.video-download.external";
    public static final String COMPLETED_ROUTING_KEY = "dictation.processing.completed";
    public static final String DLX = "dictation.dlx";
    public static final String DL_ROUTING_KEY = "dictation.video-download.dl";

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

    @Bean
    MessageConverter rabbitJsonMessageConverter() {
        return new Jackson2JsonMessageConverter();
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
