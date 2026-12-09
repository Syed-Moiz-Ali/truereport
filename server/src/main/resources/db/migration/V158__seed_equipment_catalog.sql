-- W4c.1: Seed starter equipment catalog for checklist item tool/sensor selection.
-- Idempotent by equipment.code and localized_content unique key.

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000001', 'OPTICAL_REFRACTOMETER_DIPSTICK', 'ACTIVE', 1, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'OPTICAL_REFRACTOMETER_DIPSTICK');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000001', 'EQUIPMENT', e.id, 'en', 'label', 'Optical Refractometer / Dipstick', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'OPTICAL_REFRACTOMETER_DIPSTICK'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000002', 'VISUAL_AIRFLOW_GAUGE', 'ACTIVE', 2, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'VISUAL_AIRFLOW_GAUGE');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000002', 'EQUIPMENT', e.id, 'en', 'label', 'Visual / Airflow Gauge', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'VISUAL_AIRFLOW_GAUGE'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000003', 'DIPSTICK_SIGHT_TUBE', 'ACTIVE', 3, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'DIPSTICK_SIGHT_TUBE');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000003', 'EQUIPMENT', e.id, 'en', 'label', 'Dipstick / Sight Tube', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'DIPSTICK_SIGHT_TUBE'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000004', 'PRESSURE_TESTER', 'ACTIVE', 4, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'PRESSURE_TESTER');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000004', 'EQUIPMENT', e.id, 'en', 'label', 'Pressure Tester', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'PRESSURE_TESTER'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000005', 'BELT_WEAR_GAUGE_STETHOSCOPE', 'ACTIVE', 5, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'BELT_WEAR_GAUGE_STETHOSCOPE');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000005', 'EQUIPMENT', e.id, 'en', 'label', 'Belt Wear Gauge & Stethoscope', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'BELT_WEAR_GAUGE_STETHOSCOPE'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000006', 'THERMAL_GUN', 'ACTIVE', 6, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'THERMAL_GUN');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000006', 'EQUIPMENT', e.id, 'en', 'label', 'Thermal Gun', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'THERMAL_GUN'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000007', 'PRY_BAR_BOUNCE_TESTER', 'ACTIVE', 7, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'PRY_BAR_BOUNCE_TESTER');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000007', 'EQUIPMENT', e.id, 'en', 'label', 'Pry Bar & Bounce Tester', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'PRY_BAR_BOUNCE_TESTER'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000008', 'PRY_BAR', 'ACTIVE', 8, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'PRY_BAR');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000008', 'EQUIPMENT', e.id, 'en', 'label', 'Pry Bar', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'PRY_BAR'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000009', 'DIAL_INDICATOR', 'ACTIVE', 9, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'DIAL_INDICATOR');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000009', 'EQUIPMENT', e.id, 'en', 'label', 'Dial Indicator', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'DIAL_INDICATOR'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000010', 'BALL_JOINT_GAUGE', 'ACTIVE', 10, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'BALL_JOINT_GAUGE');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000010', 'EQUIPMENT', e.id, 'en', 'label', 'Ball Joint Gauge', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'BALL_JOINT_GAUGE'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000011', 'CALIPER', 'ACTIVE', 11, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'CALIPER');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000011', 'EQUIPMENT', e.id, 'en', 'label', 'Caliper', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'CALIPER'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000012', 'TYRE_TREAD_GAUGE', 'ACTIVE', 12, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'TYRE_TREAD_GAUGE');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000012', 'EQUIPMENT', e.id, 'en', 'label', 'Tyre Tread Gauge', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'TYRE_TREAD_GAUGE'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000013', 'OBD_SCANNER', 'ACTIVE', 13, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'OBD_SCANNER');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000013', 'EQUIPMENT', e.id, 'en', 'label', 'OBD Scanner', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'OBD_SCANNER'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');

INSERT INTO equipment (id, code, status, sort_order, created_at, updated_at, version)
SELECT X'01950000000070008000000000000014', 'MULTIMETER', 'ACTIVE', 14, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
WHERE NOT EXISTS (SELECT 1 FROM equipment WHERE code = 'MULTIMETER');
INSERT INTO localized_content (id, entity_type, entity_id, locale, field_key, text_value, created_at, updated_at, version)
SELECT X'01950000000170008000000000000014', 'EQUIPMENT', e.id, 'en', 'label', 'Multimeter', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP, 0
FROM equipment e WHERE e.code = 'MULTIMETER'
AND NOT EXISTS (SELECT 1 FROM localized_content lc WHERE lc.entity_type = 'EQUIPMENT' AND lc.entity_id = e.id AND lc.locale = 'en' AND lc.field_key = 'label');
