package com.example.tnenglish.vocabularyservice.wordlist.infrastructure.jpa;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface SavedWordJpaRepository extends JpaRepository<SavedWordEntity, Long> {

    @Query("""
            select s from SavedWordEntity s
            where s.userId = :userId
              and (:mastered is null or s.mastered = :mastered)
              and (:source is null or s.source = :source)
              and (:keyword is null
                   or lower(s.word) like lower(concat('%', :keyword, '%'))
                   or lower(s.meaning) like lower(concat('%', :keyword, '%'))
                   or lower(s.note) like lower(concat('%', :keyword, '%')))
            """)
    Page<SavedWordEntity> search(
            @Param("userId") String userId,
            @Param("keyword") String keyword,
            @Param("mastered") Boolean mastered,
            @Param("source") String source,
            Pageable pageable);

    Optional<SavedWordEntity> findByIdAndUserId(Long id, String userId);

    Optional<SavedWordEntity> findByUserIdAndWordNormalized(String userId, String wordNormalized);

    long countByUserId(String userId);

    long countByUserIdAndMastered(String userId, boolean mastered);

    @Modifying
    @Query("delete from SavedWordEntity s where s.id = :id and s.userId = :userId")
    int deleteOwned(@Param("userId") String userId, @Param("id") Long id);

    /** Chưa thuộc trước; chưa từng ôn (null) trước, rồi lâu chưa ôn nhất. */
    @Query("""
            select s from SavedWordEntity s
            where s.userId = :userId and s.mastered = false
            order by case when s.lastReviewedAt is null then 0 else 1 end, s.lastReviewedAt asc, s.createdAt asc
            """)
    List<SavedWordEntity> practiceCandidates(@Param("userId") String userId, Pageable pageable);

    /** Tất cả từ của người dùng, ưu tiên chưa từng ôn (null) trước, rồi lâu chưa ôn nhất. */
    @Query("""
            select s from SavedWordEntity s
            where s.userId = :userId
            order by case when s.lastReviewedAt is null then 0 else 1 end, s.lastReviewedAt asc, s.createdAt asc
            """)
    List<SavedWordEntity> allPracticeCandidates(@Param("userId") String userId, Pageable pageable);
}
