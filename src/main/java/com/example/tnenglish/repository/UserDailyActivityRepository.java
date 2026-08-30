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

    @Query("SELECT COUNT(DISTINCT a.user.id) FROM UserDailyActivity a WHERE a.activityDate = :date")
    long countDistinctUsersByActivityDate(@Param("date") LocalDate date);

    @Query("SELECT a.user.id AS userId, a.user.userName AS userName, a.user.avatarUrl AS avatarUrl, " +
            "SUM(a.studyMinutes) AS totalStudyMinutes " +
            "FROM UserDailyActivity a " +
            "WHERE a.activityDate BETWEEN :from AND :to " +
            "AND a.user.deactivatedAt IS NULL " +
            "GROUP BY a.user.id, a.user.userName, a.user.avatarUrl " +
            "HAVING SUM(a.studyMinutes) > 0 " +
            "ORDER BY SUM(a.studyMinutes) DESC, a.user.userName ASC, a.user.id ASC")
    List<WeeklyStudyMinutesLeaderboardRow> findWeeklyStudyMinutesLeaderboardRows(
            @Param("from") LocalDate from,
            @Param("to") LocalDate to
    );
}
