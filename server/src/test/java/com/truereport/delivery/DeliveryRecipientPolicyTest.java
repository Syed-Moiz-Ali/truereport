package com.truereport.delivery;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * FULLTEST F2 (delivery+allowlist): DeliveryRecipientPolicy parsing,
 * allowlist matching (case/digit normalization), masking, and hashing.
 */
class DeliveryRecipientPolicyTest {

    @Test
    void allowlistMatchingNormalizesCaseAndPhoneDigits() {
        DeliveryRecipientPolicy policy = new DeliveryRecipientPolicy(
                " +971 50-000-0001 , +971500000002 ", " Allowed@Example.Test , second@example.test ", false);
        assertTrue(policy.allowed("EMAIL", "allowed@example.test"));
        assertTrue(policy.allowed("EMAIL", "  ALLOWED@EXAMPLE.TEST "));
        assertFalse(policy.allowed("EMAIL", "other@example.test"));
        assertTrue(policy.allowed("SMS", "+971500000001"));
        assertTrue(policy.allowed("SMS", "971500000002"));
        assertFalse(policy.allowed("SMS", "+971500000003"));
        assertTrue(policy.allowed("WHATSAPP", "+971 50 000 0001"),
                "non-email channels share the phone allowlist");
        assertEquals(2, policy.emailAllowlistSize());
        assertEquals(2, policy.phoneAllowlistSize());
        assertTrue(policy.isAllowlistEnforced());
    }

    @Test
    void blankRecipientsNeverAllowedEvenWhenRealRecipientsEnabled() {
        DeliveryRecipientPolicy open = new DeliveryRecipientPolicy("", "", true);
        assertFalse(open.allowed("EMAIL", null));
        assertFalse(open.allowed("EMAIL", "  "));
        assertTrue(open.allowed("EMAIL", "anyone@example.test"));
        assertFalse(open.isAllowlistEnforced());
        assertEquals(0, open.emailAllowlistSize());
        assertEquals(0, open.phoneAllowlistSize());
    }

    @Test
    void emptyAllowlistBlocksEveryRecipientWhenEnforced() {
        DeliveryRecipientPolicy policy = new DeliveryRecipientPolicy("", "", false);
        assertFalse(policy.allowed("EMAIL", "a@b.test"));
        assertFalse(policy.allowed("SMS", "+971500000001"));
    }

    @Test
    void maskingHidesLocalPartAndPhoneBody() {
        DeliveryRecipientPolicy policy = new DeliveryRecipientPolicy("", "", false);
        assertEquals("a***@example.test", policy.masked("EMAIL", "alice@example.test"));
        assertEquals("***@example.test", policy.masked("EMAIL", "@example.test"));
        assertEquals("***", policy.masked("EMAIL", "no-at-sign"));
        assertEquals("***0001", policy.masked("SMS", "+971 50 000 0001"));
        assertEquals("***", policy.masked("SMS", "123"));
        assertEquals("***", policy.masked("WHATSAPP", "1234"));
        assertEquals("***2345", policy.masked("WHATSAPP", "12345"));
    }

    @Test
    void hashNormalizesEmailCaseAndPhonePunctuation() {
        DeliveryRecipientPolicy policy = new DeliveryRecipientPolicy("", "", false);
        assertArrayEquals(policy.hash("Alice@Example.Test"), policy.hash("alice@example.test"));
        assertArrayEquals(policy.hash("+971 50-000-0001"), policy.hash("971500000001"));
        assertFalse(java.util.Arrays.equals(
                policy.hash("alice@example.test"), policy.hash("bob@example.test")));
    }
}
