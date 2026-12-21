package com.truereport.shared.measurement;

import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** REC-05: the point-label list is configuration with a legacy default. */
class MultiPointLabelsTest {

    @Test
    void absentConfigurationKeepsTheHistoricalDefault() {
        assertEquals(List.of("FL", "FR", "RL", "RR"), MultiPointLabels.resolve(null));
        assertEquals(List.of("FL", "FR", "RL", "RR"), MultiPointLabels.resolve(List.of()));
        assertEquals(List.of("LEFT", "RIGHT"),
                MultiPointLabels.resolve(List.of("LEFT", "RIGHT")));
    }

    @Test
    void normalizeTrimsAndKeepsOrder() {
        assertEquals(List.of("LEFT", "Right", "Inner"),
                MultiPointLabels.normalize(List.of(" LEFT ", "Right", "Inner ")));
    }

    @Test
    void normalizeRejectsInvalidLists() {
        assertEquals("MULTI_POINT_LABELS_COUNT", assertThrows(IllegalArgumentException.class,
                () -> MultiPointLabels.normalize(List.of("ONLY_ONE"))).getMessage());
        assertEquals("MULTI_POINT_LABELS_COUNT", assertThrows(IllegalArgumentException.class,
                () -> MultiPointLabels.normalize(null)).getMessage());
        assertEquals("MULTI_POINT_LABELS_COUNT", assertThrows(IllegalArgumentException.class,
                () -> MultiPointLabels.normalize(List.of("1", "2", "3", "4", "5", "6", "7", "8",
                        "9", "10", "11", "12", "13"))).getMessage());
        assertEquals("MULTI_POINT_LABELS_BLANK", assertThrows(IllegalArgumentException.class,
                () -> MultiPointLabels.normalize(List.of("LEFT", " "))).getMessage());
        assertEquals("MULTI_POINT_LABELS_DUPLICATE", assertThrows(IllegalArgumentException.class,
                () -> MultiPointLabels.normalize(List.of("LEFT", "left"))).getMessage());
        assertEquals("MULTI_POINT_LABELS_LENGTH", assertThrows(IllegalArgumentException.class,
                () -> MultiPointLabels.normalize(List.of("LEFT", "x".repeat(
                        MultiPointLabels.MAX_LENGTH + 1)))).getMessage());
    }

    @Test
    void validBoundaryCountsPass() {
        assertTrue(MultiPointLabels.isValid(List.of("A", "B")));
        assertTrue(MultiPointLabels.isValid(List.of("1", "2", "3", "4", "5", "6", "7", "8",
                "9", "10", "11", "12")));
        assertFalse(MultiPointLabels.isValid(List.of("A", "a")));
    }

    @Test
    void jsonRoundTripsAndToleratesLegacyPayloads() {
        List<String> labels = List.of("LEFT", "RIGHT", "A \"quoted\" point");
        assertEquals(labels, MultiPointLabels.fromJson(MultiPointLabels.toJson(labels)));
        assertEquals(List.of(), MultiPointLabels.fromJson(null));
        assertEquals(List.of(), MultiPointLabels.fromJson(" "));
        assertEquals(List.of(), MultiPointLabels.fromJson("not-json"));
        assertEquals("[]", MultiPointLabels.toJson(null));
    }
}
