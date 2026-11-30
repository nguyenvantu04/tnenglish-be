package com.example.tnenglish.common.cache;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.aspectj.lang.ProceedingJoinPoint;
import org.aspectj.lang.annotation.Around;
import org.aspectj.lang.annotation.Aspect;
import org.aspectj.lang.reflect.MethodSignature;
import org.springframework.aop.support.AopUtils;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.expression.spel.standard.SpelExpressionParser;
import org.springframework.expression.spel.support.StandardEvaluationContext;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/** Outer to transactions: cache miss executes/commits SQL before its DTO can be cached.
 * Existing transactions bypass reads so uncommitted state never enters Redis.
 */
@Aspect
@Order(Ordered.HIGHEST_PRECEDENCE + 100)
public class CatalogCacheAspect {
    private final CatalogResponseCache cache;
    private final ObjectMapper json;
    private final SpelExpressionParser expressions = new SpelExpressionParser();
    public CatalogCacheAspect(CatalogResponseCache cache, ObjectMapper json) {
        this.cache = cache; this.json = json;
    }

    @Around(value = "@annotation(policy)", argNames = "call,policy")
    public Object read(ProceedingJoinPoint call, CatalogCached policy) throws Throwable {
        if (TransactionSynchronizationManager.isActualTransactionActive()) return call.proceed();
        CatalogResponseCache.Lookup lookup = null;
        try {
            var context = new StandardEvaluationContext();
            Object[] args = call.getArgs();
            for (int i = 0; i < args.length; i++) context.setVariable("p" + i, args[i]);
            boolean eligible = Boolean.TRUE.equals(expressions.parseExpression(policy.condition()).getValue(context, Boolean.class));
            var signature = (MethodSignature) call.getSignature();
            var method = AopUtils.getMostSpecificMethod(signature.getMethod(), call.getTarget().getClass());
            Object key = policy.key().isBlank() ? args : expressions.parseExpression(policy.key()).getValue(context);
            if (eligible && key != null) lookup = cache.lookup(method.toGenericString(), key,
                    json.getTypeFactory().constructType(method.getGenericReturnType()));
        } catch (RuntimeException ignored) {
            // Invalid expression/serialization cannot break the authoritative read.
        }
        if (lookup != null && lookup.value() != null) return lookup.value();
        Object value = call.proceed(); // Exceptions never cached; never catch/retry business failures.
        if (!(value instanceof com.example.tnenglish.common.dto.ApiResponse<?> response) || response.code() == 200)
            cache.store(lookup, value, policy.seconds());
        return value;
    }

    @Around("@annotation(com.example.tnenglish.common.cache.CatalogChanged)")
    public Object changed(ProceedingJoinPoint call) throws Throwable {
        Object value = call.proceed();
        cache.invalidateAfterCommit();
        return value;
    }
}
