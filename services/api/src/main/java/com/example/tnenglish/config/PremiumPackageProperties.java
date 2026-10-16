package com.example.tnenglish.config;

import com.example.tnenglish.enums.PremiumPackage;
import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

@Getter
@Setter
@Component
@ConfigurationProperties(prefix = "premium.packages")
public class PremiumPackageProperties {
    private long oneMonthAmountVnd = 50_000L;
    private long threeMonthsAmountVnd = 120_000L;
    private long oneYearAmountVnd = 365_000L;

    public long amountFor(PremiumPackage packageType) {
        if (packageType == PremiumPackage.ONE_MONTH) {
            return oneMonthAmountVnd;
        }
        if (packageType == PremiumPackage.THREE_MONTHS) {
            return threeMonthsAmountVnd;
        }
        if (packageType == PremiumPackage.ONE_YEAR) {
            return oneYearAmountVnd;
        }
        throw new IllegalArgumentException("Unsupported premium package: " + packageType);
    }
}
