package com.example.tnenglish.common.ai;

import org.aspectj.lang.ProceedingJoinPoint;
import org.aspectj.lang.annotation.Around;
import org.aspectj.lang.annotation.Aspect;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;

/** Each invocation owns its snapshot, including scheduler and Rabbit worker threads. */
@Aspect
@Order(Ordered.HIGHEST_PRECEDENCE + 20)
public class AiOperationScopeAspect {
    @Around("@annotation(org.springframework.web.bind.annotation.GetMapping) || "
            + "@annotation(org.springframework.web.bind.annotation.PostMapping) || "
            + "@annotation(org.springframework.web.bind.annotation.PutMapping) || "
            + "@annotation(org.springframework.web.bind.annotation.PatchMapping) || "
            + "@annotation(org.springframework.web.bind.annotation.DeleteMapping) || "
            + "@annotation(org.springframework.scheduling.annotation.Scheduled) || "
            + "@annotation(org.springframework.amqp.rabbit.annotation.RabbitListener)")
    public Object operation(ProceedingJoinPoint invocation) throws Throwable {
        try(var ignored=AiConnectionRegistry.openScope()) { return invocation.proceed(); }
    }
}
