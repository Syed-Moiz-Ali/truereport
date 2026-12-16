package com.truereport.masterdata;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface PlatformEquipmentRepository extends JpaRepository<PlatformEquipment, UUID> {
    List<PlatformEquipment> findAllByOrderBySortOrderAsc();
}
