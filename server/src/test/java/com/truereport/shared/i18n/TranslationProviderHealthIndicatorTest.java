package com.truereport.shared.i18n;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.mockito.Mockito;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.boot.health.contributor.Health;
import org.springframework.boot.health.contributor.Status;

import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.Executors;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.when;

/**
 * FULLTEST F2 (i18n health): TranslationProviderHealthIndicator —
 * missing provider DOWN, non-network provider UP, LibreTranslate
 * unconfigured URL DOWN, live /languages probe UP/DOWN by status, and
 * connection failure DOWN.
 */
class TranslationProviderHealthIndicatorTest {

    private HttpServer server;

    @AfterEach
    void stop() {
        if (server != null) {
            server.stop(0);
        }
    }

    @SuppressWarnings("unchecked")
    private ObjectProvider<TranslationProvider> providerNamed(String id) {
        ObjectProvider<TranslationProvider> provider = Mockito.mock(ObjectProvider.class);
        if (id == null) {
            when(provider.getIfAvailable()).thenReturn(null);
        } else {
            TranslationProvider stub = Mockito.mock(TranslationProvider.class);
            when(stub.id()).thenReturn(id);
            when(provider.getIfAvailable()).thenReturn(stub);
        }
        return provider;
    }

    private String startServer(int status) throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/languages", exchange -> {
            byte[] body = "[]".getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(status, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        server.setExecutor(Executors.newCachedThreadPool());
        server.start();
        return "http://127.0.0.1:" + server.getAddress().getPort();
    }

    @Test
    void missingAndNonNetworkProviders() {
        Health missing = new TranslationProviderHealthIndicator(
                providerNamed(null), "http://127.0.0.1:9").health();
        assertEquals(Status.DOWN, missing.getStatus());
        assertEquals("none", missing.getDetails().get("provider"));

        Health fake = new TranslationProviderHealthIndicator(
                providerNamed("fake"), "").health();
        assertEquals(Status.UP, fake.getStatus());
        assertEquals("fake", fake.getDetails().get("provider"));
        assertEquals("non-network provider", fake.getDetails().get("note"));
    }

    @Test
    void libreTranslateRequiresConfiguredReachableUrl() throws Exception {
        Health unconfigured = new TranslationProviderHealthIndicator(
                providerNamed("libretranslate"), "  ").health();
        assertEquals(Status.DOWN, unconfigured.getStatus());
        assertEquals("libretranslate URL is not configured",
                unconfigured.getDetails().get("reason"));

        String healthyUrl = startServer(200) + "/";
        Health up = new TranslationProviderHealthIndicator(
                providerNamed("libretranslate"), healthyUrl).health();
        assertEquals(Status.UP, up.getStatus());
        assertEquals(healthyUrl.replaceAll("/+$", ""), up.getDetails().get("url"));

        server.stop(0);
        server = null;
        String errorUrl = startServer(503);
        Health down = new TranslationProviderHealthIndicator(
                providerNamed("libretranslate"), errorUrl).health();
        assertEquals(Status.DOWN, down.getStatus());
        assertEquals(503, down.getDetails().get("status"));
    }

    @Test
    void libreTranslateUnreachableIsDown() throws Exception {
        String url = startServer(200);
        server.stop(0);
        server = null;
        Health down = new TranslationProviderHealthIndicator(
                providerNamed("libretranslate"), url).health();
        assertEquals(Status.DOWN, down.getStatus());
        assertTrue(down.getDetails().containsKey("url"));
    }
}
