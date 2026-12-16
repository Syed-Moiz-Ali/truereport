package com.truereport.masterdata;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PlatformReasonRepository extends JpaRepository<PlatformReason, UUID> {
    List<PlatformReason> findAllByOrderBySortOrderAsc();

    Optional<PlatformReason> findByCode(String code);
}
