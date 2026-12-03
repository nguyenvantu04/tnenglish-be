package com.example.tnenglish.dto.response;

import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import lombok.experimental.FieldDefaults;

@Getter
@Setter
@Builder
@NoArgsConstructor
@AllArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class PremiumRevenueReportItemDTO {
    String userName;
    String userEmail;
    String packageType;
    String packageLabel;
    Long amountVnd;
    String status;
    String statusLabel;
    String txnRef;
    String paidAt;
}
