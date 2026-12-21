package com.truereport.tenancy;

import com.truereport.shared.web.TenantHostFilter;
import com.truereport.tenancy.api.PublicBrandingController;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * BRND-01: the public branding surface uses the Host-derived tenant slug only
 * as a fallback when the {@code slug} query parameter is absent; an explicit
 * parameter keeps precedence and reserved hosts resolve nothing.
 */
class TenantHostBrandingTest {

    private final BrandResolver brands = mock(BrandResolver.class);
    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        when(brands.forSlug(any())).thenReturn(BrandProfile.platformDefault());
        mvc = MockMvcBuilders.standaloneSetup(
                        new PublicBrandingController(brands, new SimpleMeterRegistry()))
                .addFilters(new TenantHostFilter("example.com"))
                .build();
    }

    @Test
    void hostSlugIsUsedWhenTheQueryParameterIsAbsent() throws Exception {
        mvc.perform(get("/api/v1/public/branding").header("Host", "acme.example.com"))
                .andExpect(status().isOk());

        verify(brands).forSlug("acme");
    }

    @Test
    void explicitQueryParameterWinsOverTheHost() throws Exception {
        mvc.perform(get("/api/v1/public/branding")
                        .queryParam("slug", "explicit")
                        .header("Host", "acme.example.com"))
                .andExpect(status().isOk());

        verify(brands).forSlug("explicit");
    }

    @Test
    void noHostSlugAndNoParameterResolveThePlatformDefaults() throws Exception {
        mvc.perform(get("/api/v1/public/branding")).andExpect(status().isOk());

        verify(brands).forSlug(isNull());
    }

    @Test
    void reservedHostsDoNotLeakIntoTheBrand() throws Exception {
        mvc.perform(get("/api/v1/public/branding").header("Host", "www.example.com"))
                .andExpect(status().isOk());

        verify(brands).forSlug(isNull());
    }

    @Test
    void logoEndpointUsesTheSameHostFallback() throws Exception {
        mvc.perform(get("/api/v1/public/branding/logo").header("Host", "acme.example.com"))
                .andExpect(status().isNotFound());

        verify(brands).forSlug("acme");
    }
}
