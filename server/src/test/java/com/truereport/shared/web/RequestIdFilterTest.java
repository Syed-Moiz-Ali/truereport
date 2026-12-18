package com.truereport.shared.web;

import org.junit.jupiter.api.Test;
import org.slf4j.MDC;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * M6-08: the correlation id is honoured from X-Request-Id only when it is an
 * opaque safe id, echoed on the response, put in the MDC for the whole chain
 * and cleaned afterwards. Anything else (missing, too long, an email) is
 * replaced by a generated UUID so logs can never be injected or carry PII.
 */
class RequestIdFilterTest {

    private final RequestIdFilter filter = new RequestIdFilter();

    private String run(MockHttpServletRequest request, MockHttpServletResponse response,
                       AtomicReference<String> mdcDuring) throws Exception {
        filter.doFilter(request, response,
                (req, res) -> mdcDuring.set(MDC.get(RequestIdFilter.MDC_KEY)));
        return response.getHeader(RequestIdFilter.HEADER);
    }

    @Test
    void honoursSafeHeaderForChainAndResponseThenCleansMdc() throws Exception {
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.addHeader(RequestIdFilter.HEADER, "0192f0c4-abc_def:42");
        MockHttpServletResponse response = new MockHttpServletResponse();
        AtomicReference<String> mdcDuring = new AtomicReference<>();

        String echoed = run(request, response, mdcDuring);

        assertEquals("0192f0c4-abc_def:42", echoed);
        assertEquals("0192f0c4-abc_def:42", mdcDuring.get());
        assertNull(MDC.get(RequestIdFilter.MDC_KEY), "MDC must be cleaned after the chain");
    }

    @Test
    void generatesIdWhenHeaderIsMissing() throws Exception {
        AtomicReference<String> mdcDuring = new AtomicReference<>();
        String echoed = run(new MockHttpServletRequest(), new MockHttpServletResponse(), mdcDuring);

        assertEquals(mdcDuring.get(), echoed);
        assertEquals(36, echoed.length(), "generated id is a UUID");
    }

    @Test
    void replacesUnsafeHeaderInsteadOfEchoingIt() throws Exception {
        for (String unsafe : new String[]{"user@example.com", "line\nbreak", "x".repeat(65), " "}) {
            MockHttpServletRequest request = new MockHttpServletRequest();
            request.addHeader(RequestIdFilter.HEADER, unsafe);
            MockHttpServletResponse response = new MockHttpServletResponse();
            AtomicReference<String> mdcDuring = new AtomicReference<>();

            String echoed = run(request, response, mdcDuring);

            assertNotEquals(unsafe, echoed, "unsafe id must not be echoed: " + unsafe);
            assertTrue(echoed.matches("[A-Za-z0-9._:-]{1,64}"), "generated id is opaque");
            assertEquals(echoed, mdcDuring.get());
        }
    }
}
