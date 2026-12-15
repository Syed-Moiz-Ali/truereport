package com.truereport.shared.security;

import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * M0-07 / E-03: IP resolution defaults to remoteAddr and honours
 * X-Forwarded-For only to the configured trusted-proxy hop count.
 */
class ClientIpResolverTest {

    private HttpServletRequest request(String remoteAddr, String xff) {
        MockHttpServletRequest request = new MockHttpServletRequest();
        request.setRemoteAddr(remoteAddr);
        if (xff != null) {
            request.addHeader("X-Forwarded-For", xff);
        }
        return request;
    }

    @Test
    void defaultIgnoresXForwardedForEntirely() {
        ClientIpResolver resolver = new ClientIpResolver(0);
        assertEquals("203.0.113.9", resolver.resolve(request("203.0.113.9", "198.51.100.1")));
        assertEquals("203.0.113.9", resolver.resolve(request("203.0.113.9", null)));
    }

    @Test
    void trustedHopsSelectsTheClientEntry() {
        // One trusted proxy appended the client entry; the first (spoofable)
        // entry must not be used.
        ClientIpResolver oneHop = new ClientIpResolver(1);
        assertEquals("198.51.100.7",
                oneHop.resolve(request("10.0.0.2", "1.2.3.4, 198.51.100.7")));

        ClientIpResolver twoHops = new ClientIpResolver(2);
        assertEquals("198.51.100.7",
                twoHops.resolve(request("10.0.0.3", "1.2.3.4, 198.51.100.7, 10.0.0.2")));
    }

    @Test
    void insufficientOrBlankEntriesFallBackToRemoteAddr() {
        ClientIpResolver twoHops = new ClientIpResolver(2);
        assertEquals("10.0.0.3", twoHops.resolve(request("10.0.0.3", "198.51.100.7")));
        assertEquals("10.0.0.3", twoHops.resolve(request("10.0.0.3", "  ,  ")));
        assertEquals("10.0.0.3", twoHops.resolve(request("10.0.0.3", null)));
    }
}
