package com.truereport.masterdata;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PlatformDropdownRepository extends JpaRepository<PlatformDropdown, UUID> {
    List<PlatformDropdown> findAllByOrderBySortOrderAsc();

    Optional<PlatformDropdown> findByCode(String code);
}
