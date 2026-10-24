package com.example.tnenglish.common;

import com.example.tnenglish.common.rabbit.AfterCommitRabbitPublisher;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

/** Publish sau commit: chưa có tx thì publish ngay; có tx thì đợi afterCommit. */
@ExtendWith(MockitoExtension.class)
class AfterCommitRabbitPublisherTest {

    @Mock RabbitTemplate rabbitTemplate;

    private AfterCommitRabbitPublisher publisher;

    @org.junit.jupiter.api.BeforeEach
    void setUp() {
        // @Mock được MockitoExtension inject SAU khi tạo instance test —
        // khởi tạo publisher ở đây để tránh NPE do field initializer chạy sớm.
        publisher = new AfterCommitRabbitPublisher(rabbitTemplate) {
        };
    }

    @AfterEach
    void cleanUp() {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.clearSynchronization();
        }
    }

    @Test
    @DisplayName("Không có transaction → publish ngay lập tức")
    void publishesImmediatelyWithoutTransaction() {
        publisher.publish("ex", "rk", "msg");

        verify(rabbitTemplate).convertAndSend(eq("ex"), eq("rk"), eq("msg"));
    }

    @Test
    @DisplayName("Có transaction → chờ afterCommit mới publish")
    void defersPublishUntilCommit() {
        TransactionSynchronizationManager.initSynchronization();

        publisher.publishAfterCommit("ex", "rk", "msg");
        verify(rabbitTemplate, never()).convertAndSend(
                org.mockito.ArgumentMatchers.anyString(),
                org.mockito.ArgumentMatchers.anyString(),
                org.mockito.ArgumentMatchers.<Object>any());

        List<TransactionSynchronization> syncs =
                TransactionSynchronizationManager.getSynchronizations();
        assertThat(syncs).hasSize(1);
        syncs.get(0).afterCommit();

        verify(rabbitTemplate).convertAndSend(eq("ex"), eq("rk"), eq("msg"));
    }
}
