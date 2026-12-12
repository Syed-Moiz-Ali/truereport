package com.truereport.seed;

import com.truereport.masterdata.config.PlatformMasterDtos.EvidenceRuleDto;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/**
 * FIX S2: structured issue fields carry the finding — free-text notes stay
 * disabled ({@code allow_free_text_note = FALSE}), so no seeded rule may
 * demand note characters. The old 15-char minimum made ATTENTION/DEFECT
 * unsubmittable (NOTES_NOT_ALLOWED vs NOTES_MIN_LENGTH).
 */
class DefaultChecklistSeederRulesTest {

    @Test
    void standardItemsRequireNoNotes() {
        List<EvidenceRuleDto> rules = DefaultChecklistSeeder.evidenceRulesFor("ENG-OIL-01");
        assertEquals(3, rules.size());
        assertTrue(rules.stream().allMatch(r -> r.minNotesChars() == 0),
                "no rule may require free-text notes");
    }

    @Test
    void obdVariantRequiresNoNotes() {
        List<EvidenceRuleDto> rules = DefaultChecklistSeeder.evidenceRulesFor("OBD-SCN-01");
        assertEquals(3, rules.size());
        assertTrue(rules.stream().allMatch(r -> r.minNotesChars() == 0),
                "OBD variant must not require notes either");
    }

    @Test
    void mediaMinimumsUnchanged() {
        List<EvidenceRuleDto> rules = DefaultChecklistSeeder.evidenceRulesFor("BRK-PAD-01");
        EvidenceRuleDto attention = rules.stream()
                .filter(r -> r.resultCode().equals("ATTENTION_RECOMMENDED")).findFirst().orElseThrow();
        EvidenceRuleDto defect = rules.stream()
                .filter(r -> r.resultCode().equals("DEFECT_FOUND")).findFirst().orElseThrow();
        assertEquals(1, attention.minPhotos());
        assertEquals(1, attention.minVideos());
        assertEquals("PHOTO", attention.requiredEvidenceType());
        assertEquals(2, defect.minPhotos());
        assertEquals(1, defect.minVideos());
        assertEquals("PHOTO", defect.requiredEvidenceType());

        List<EvidenceRuleDto> obd = DefaultChecklistSeeder.evidenceRulesFor("OBD-SCN-01");
        EvidenceRuleDto obdDefect = obd.stream()
                .filter(r -> r.resultCode().equals("DEFECT_FOUND")).findFirst().orElseThrow();
        assertEquals(2, obdDefect.minPhotos());
        assertEquals("DOCUMENT", obdDefect.requiredEvidenceType());
    }

    @Test
    void starterEquipmentCatalogHas14UniqueCodes() {
        var equipment = DefaultChecklistSeeder.starterEquipment();
        assertEquals(14, equipment.size());
        assertEquals(14, equipment.stream().map(DefaultChecklistSeeder.EquipmentSeed::code).distinct().count());
    }
}
