package com.truereport.identity;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserRepository extends JpaRepository<User, UUID> {
    Optional<User> findByEmailNormalized(String emailNormalized);

    long countByPlatformAdminTrueAndStatus(UserStatus status);

    /**
     * M2-01 last-owner guard input: ACTIVE users whose EFFECTIVE sub-role is
     * OWNER (explicit OWNER, plus defensive legacy rows with NULL role and
     * the boolean set).
     */
    @Query("""
            select count(u) from User u
            where u.status = :status
              and (u.platformRole = 'OWNER'
                   or (u.platformRole is null and u.platformAdmin = true))
            """)
    long countActiveEffectiveOwners(@Param("status") UserStatus status);

    List<User> findByPlatformAdminTrueOrderByDisplayNameAscEmailAsc();
}
