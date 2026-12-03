package com.example.tnenglish.repository;

import com.example.tnenglish.entity.UserDailyActivity;
import com.example.tnenglish.repository.projection.WeeklyStudyMinutesLeaderboardRow;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Repository
public interface UserDailyActivityRepository extends JpaRepository<UserDailyActivity, Long> {

    Optional<UserDailyActivity> findByUserIdAndActivityDate(String userId, LocalDate date);

    List<UserDailyActivity> findByUserIdAndActivityDateBetweenOrderByActivityDateAsc(
            String userId, LocalDate from, LocalDate to);

    @Query("SELECT COUNT(DISTINCT a.userId) FROM UserDailyActivity a WHERE a.activityDate = :date")
    long countDistinctUsersByActivityDate(@Param("date") LocalDate date);

    /**
     * Sau tách auth-service, api không còn join users — JPQL chỉ nhóm theo userId;
     * userName/avatarUrl lấy enrich qua AuthApiClient (đồng thời lọc user deactivated).
     */
    @Query("SELECT a.userId AS userId, SUM(a.studyMinutes) AS totalStudyMinutes " +
            "FROM UserDailyActivity a " +
            "WHERE a.activityDate BETWEEN :from AND :to " +
            "GROUP BY a.userId " +
            "HAVING SUM(a.studyMinutes) > 0 " +
            "ORDER BY SUM(a.studyMinutes) DESC, a.userId ASC")
    List<WeeklyStudyMinutesLeaderboardRow> findWeeklyStudyMinutesLeaderboardRows(
            @Param("from") LocalDate from,
            @Param("to") LocalDate to
    );
}
