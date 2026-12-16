package com.truereport.masterdata;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface PlatformDropdownValueRepository extends JpaRepository<PlatformDropdownValue, UUID> {
    List<PlatformDropdownValue> findByDropdownIdOrderBySortOrderAsc(UUID dropdownId);
}
