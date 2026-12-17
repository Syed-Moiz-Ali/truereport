package com.truereport.tenancy;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M4-02: WCAG contrast math (M4-white-label §E/§L). Known pairs pin the
 * formula against the CI-side gate's numbers; the current brand colour
 * {@code #006C49} must pass both minimums.
 */
class BrandContrastTest {

    @Test
    void blackOnWhiteIsTwentyOne() {
        assertEquals(21.0, BrandContrast.ratio("#000000", "#FFFFFF"), 1e-9);
    }

    @Test
    void ratioIsSymmetricAndAtLeastOne() {
        assertEquals(BrandContrast.ratio("#006C49", "#FFFFFF"),
                BrandContrast.ratio("#FFFFFF", "#006C49"), 1e-9);
        assertEquals(BrandContrast.ratio("#123456", "#123456"), 1.0, 1e-9);
        assertTrue(BrandContrast.ratio("#006C49", "#FFFFFF") >= 1.0);
    }

    @Test
    void currentBrandColorPassesBothMinimums() {
        // §L: the current #006C49 passes text (4.5) and UI (3.0) minimums.
        double onWhite = BrandContrast.ratio("#006C49", "#FFFFFF");
        double onBlack = BrandContrast.ratio("#006C49", "#000000");
        assertEquals(6.479, onWhite, 1e-3);
        assertEquals(3.241, onBlack, 1e-3);
        assertTrue(onWhite >= 4.5);
        assertTrue(onBlack >= 3.0);
    }

    @Test
    void aaTextBoundaryPair() {
        // 4.54 passes AA, 4.48 is just below - the classic #767676 boundary.
        assertTrue(BrandContrast.ratio("#767676", "#FFFFFF") >= 4.5);
        assertTrue(BrandContrast.ratio("#777777", "#FFFFFF") < 4.5);
    }

    @Test
    void lightColorFailsWhiteButPassesBlack() {
        assertEquals(2.5367, BrandContrast.ratio("#10B981", "#FFFFFF"), 1e-3);
        assertEquals(1.4026, BrandContrast.ratio("#FFD700", "#FFFFFF"), 1e-3);
        assertEquals(14.9722, BrandContrast.ratio("#FFD700", "#000000"), 1e-3);
    }

    @Test
    void normaliseAcceptsLowercaseAndHashlessAndRejectsGarbage() {
        assertEquals("#006C49", BrandContrast.normalise("#006c49"));
        assertEquals("#006C49", BrandContrast.normalise("006C49"));
        assertThrows(IllegalArgumentException.class, () -> BrandContrast.normalise("#12345"));
        assertThrows(IllegalArgumentException.class, () -> BrandContrast.normalise("red"));
        assertThrows(IllegalArgumentException.class, () -> BrandContrast.normalise(null));
    }
}
