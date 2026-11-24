package com.example.tnenglish.speakingservice;

import com.example.tnenglish.speakingservice.assessment.ReportService;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.QueueBuilder;
import org.springframework.amqp.rabbit.connection.ConnectionFactory;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
@EnableConfigurationProperties(SpeakingProperties.class)
public class SpeakingInfrastructure {
    @Bean
    Queue speakingReportQueue() {
        return QueueBuilder.durable(ReportService.QUEUE).deadLetterExchange("")
                .deadLetterRoutingKey(ReportService.QUEUE + ".dlq").build();
    }

    @Bean
    Queue speakingReportDeadQueue() {
        return QueueBuilder.durable(ReportService.QUEUE + ".dlq").build();
    }

    @Bean
    RabbitTemplate speakingRabbitTemplate(ConnectionFactory connectionFactory) {
        RabbitTemplate template = new RabbitTemplate(connectionFactory);
        template.setMandatory(true);
        return template;
    }
}
