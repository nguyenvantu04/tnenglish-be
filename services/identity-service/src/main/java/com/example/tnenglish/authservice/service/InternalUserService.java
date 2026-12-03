package com.example.tnenglish.authservice.service;

import com.example.tnenglish.authservice.dto.response.InternalUserStats;
import com.example.tnenglish.authservice.dto.response.InternalUserSummary;
import com.example.tnenglish.authservice.enums.PremiumPackage;

import java.util.List;

/** Internal API cho service khác (api) — bảo vệ bằng header X-Internal-Token. */
public interface InternalUserService {
    InternalUserSummary getSummary(String userId);

    List<InternalUserSummary> getBatch(List<String> userIds);

    InternalUserSummary grantPremium(String userId, PremiumPackage packageType);

    InternalUserSummary grantPremium(String userId, PremiumPackage packageType, String grantKey);

    void deactivateUser(String userId);

    InternalUserSummary reactivateUser(String userId);

    InternalUserStats getStats();
}
