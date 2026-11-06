package com.example.tnenglish.vocabularyservice.learning.domain;

import com.example.tnenglish.vocabularyservice.learning.domain.SessionEngine.EligibleWord;

import java.util.ArrayList;
import java.util.List;
import java.util.Random;

/** Thứ tự chọn từ trước khi cắt limit. Không quét corpus không giới hạn. */
public final class EligibilityOrder {
    public static final int MAX_ID_SCAN = 500;

    private EligibilityOrder() {
    }

    public static List<EligibleWord> mergeSrs(List<EligibleWord> dueFirst, List<EligibleWord> newAfter, int limit) {
        List<EligibleWord> merged = new ArrayList<>(dueFirst.size() + newAfter.size());
        merged.addAll(dueFirst);
        merged.addAll(newAfter);
        return merged.stream().limit(Math.max(limit, 0)).toList();
    }

    /** Cùng Fisher-Yates với SessionEngine sau khi sort id. Membership không phải first-N theo id. */
    public static List<Long> cram(List<Long> ids, long seed, int limit) {
        List<Long> pool = new ArrayList<>(ids);
        pool.sort(Long::compare);
        Random random = new Random(seed);
        for (int i = pool.size() - 1; i > 0; i--) {
            int swap = random.nextInt(i + 1);
            Long left = pool.get(i);
            pool.set(i, pool.get(swap));
            pool.set(swap, left);
        }
        return pool.stream().limit(Math.max(limit, 0)).toList();
    }
}
