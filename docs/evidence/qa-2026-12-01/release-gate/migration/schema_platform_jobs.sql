-- MySQL dump 10.13  Distrib 8.0.46, for Win64 (x86_64)
--
-- Host: 127.0.0.1    Database: truereport
-- ------------------------------------------------------
-- Server version	8.0.46

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Table structure for table `platform_jobs`
--

DROP TABLE IF EXISTS `platform_jobs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `platform_jobs` (
  `id` varchar(36) NOT NULL,
  `workshop_id` varchar(36) NOT NULL,
  `reference` varchar(40) NOT NULL,
  `status` varchar(32) NOT NULL,
  `review_status` varchar(32) NOT NULL,
  `publication_status` varchar(20) NOT NULL,
  `template_version_id` varchar(36) NOT NULL,
  `assigned_technician_id` varchar(36) DEFAULT NULL,
  `customer_name` varchar(512) NOT NULL,
  `customer_phone` varchar(512) NOT NULL,
  `customer_email` varchar(512) DEFAULT NULL,
  `vehicle_vin` varchar(512) NOT NULL,
  `vehicle_make` varchar(100) NOT NULL,
  `vehicle_model` varchar(100) NOT NULL,
  `vehicle_year` int NOT NULL,
  `vehicle_plate` varchar(512) NOT NULL,
  `odometer_value` int NOT NULL,
  `odometer_unit` varchar(8) NOT NULL,
  `transmission` varchar(40) NOT NULL,
  `fuel_type` varchar(40) NOT NULL,
  `preferred_language` varchar(16) NOT NULL DEFAULT 'en',
  `scheduled_at` datetime(6) DEFAULT NULL,
  `started_at` datetime(6) DEFAULT NULL,
  `completed_at` datetime(6) DEFAULT NULL,
  `approved_at` datetime(6) DEFAULT NULL,
  `published_at` datetime(6) DEFAULT NULL,
  `cancelled_at` datetime(6) DEFAULT NULL,
  `approved_by` varchar(36) DEFAULT NULL,
  `cancelled_by` varchar(36) DEFAULT NULL,
  `cancel_reason` varchar(255) DEFAULT NULL,
  `score` int DEFAULT NULL,
  `grade_code` varchar(5) DEFAULT NULL,
  `safety_cap_applied` tinyint(1) NOT NULL DEFAULT '0',
  `safety_cap_reason` varchar(255) DEFAULT NULL,
  `consent_granted` tinyint(1) NOT NULL DEFAULT '0',
  `signature_present` tinyint(1) NOT NULL DEFAULT '0',
  `created_by` varchar(36) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `version` int NOT NULL DEFAULT '0',
  `vehicle_type` varchar(40) DEFAULT NULL,
  `service_type` varchar(40) DEFAULT NULL,
  `scope` varchar(40) DEFAULT NULL,
  `assessment_state` varchar(20) NOT NULL DEFAULT 'NOT_STARTED',
  `last_client_revision` bigint DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_platform_job_reference` (`workshop_id`,`reference`),
  KEY `fk_platform_job_template_version` (`template_version_id`),
  KEY `ix_platform_jobs_workshop_status` (`workshop_id`,`status`,`created_at`),
  KEY `ix_platform_jobs_workshop_updated` (`workshop_id`,`updated_at`),
  KEY `ix_platform_jobs_technician` (`assigned_technician_id`,`status`),
  CONSTRAINT `ck_platform_job_publication_status` CHECK ((`publication_status` in (_utf8mb4'UNPUBLISHED',_utf8mb4'PUBLISHED',_utf8mb4'REVOKED'))),
  CONSTRAINT `ck_platform_job_review_status` CHECK ((`review_status` in (_utf8mb4'NOT_SUBMITTED',_utf8mb4'PENDING_REVIEW',_utf8mb4'APPROVED',_utf8mb4'REJECTED'))),
  CONSTRAINT `ck_platform_job_status` CHECK ((`status` in (_utf8mb4'DRAFT',_utf8mb4'SCHEDULED',_utf8mb4'ASSIGNED',_utf8mb4'IN_PROGRESS',_utf8mb4'PENDING_REVIEW',_utf8mb4'APPROVED',_utf8mb4'PUBLISHED',_utf8mb4'REJECTED',_utf8mb4'CANCELLED'))),
  CONSTRAINT `ck_technician_job_assessment_state` CHECK ((`assessment_state` in (_utf8mb4'NOT_STARTED',_utf8mb4'IN_PROGRESS',_utf8mb4'COMPLETED')))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `flyway_schema_history`
--

DROP TABLE IF EXISTS `flyway_schema_history`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `flyway_schema_history` (
  `installed_rank` int NOT NULL,
  `version` varchar(50) DEFAULT NULL,
  `description` varchar(200) NOT NULL,
  `type` varchar(20) NOT NULL,
  `script` varchar(1000) NOT NULL,
  `checksum` int DEFAULT NULL,
  `installed_by` varchar(100) NOT NULL,
  `installed_on` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `execution_time` int NOT NULL,
  `success` tinyint(1) NOT NULL,
  PRIMARY KEY (`installed_rank`),
  KEY `flyway_schema_history_s_idx` (`success`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-01 13:06:45
