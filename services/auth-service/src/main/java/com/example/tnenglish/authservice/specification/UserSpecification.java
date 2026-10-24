package com.example.tnenglish.authservice.specification;

import com.example.tnenglish.authservice.dto.request.AdminUserFilterRequest;
import com.example.tnenglish.authservice.entity.User;
import jakarta.persistence.criteria.Predicate;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.util.StringUtils;

import java.util.ArrayList;
import java.util.List;

/** Bộ lọc admin users — chuyển nguyên từ api. */
public final class UserSpecification {

    private UserSpecification() {
    }

    public static Specification<User> withFilters(AdminUserFilterRequest filter) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();

            if (StringUtils.hasText(filter.keyword())) {
                String kw = "%" + filter.keyword().trim().toLowerCase() + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(root.get("userName")), kw),
                        cb.like(cb.lower(root.get("email")), kw)
                ));
            }
            if (filter.role() != null) {
                predicates.add(cb.equal(root.get("role"), filter.role()));
            }
            if (filter.plan() != null) {
                predicates.add(cb.equal(root.get("plan"), filter.plan()));
            }
            if (filter.level() != null) {
                predicates.add(cb.equal(root.get("level"), filter.level()));
            }
            if (filter.authProvider() != null) {
                predicates.add(cb.equal(root.get("oauthProvider"), filter.authProvider()));
            }
            if (StringUtils.hasText(filter.status())) {
                if ("active".equalsIgnoreCase(filter.status())) {
                    predicates.add(cb.isNull(root.get("deactivatedAt")));
                } else if ("inactive".equalsIgnoreCase(filter.status())) {
                    predicates.add(cb.isNotNull(root.get("deactivatedAt")));
                }
            }
            if (filter.fromDate() != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("createdAt"), filter.fromDate()));
            }
            if (filter.toDate() != null) {
                predicates.add(cb.lessThanOrEqualTo(root.get("createdAt"), filter.toDate()));
            }

            return cb.and(predicates.toArray(new Predicate[0]));
        };
    }
}
