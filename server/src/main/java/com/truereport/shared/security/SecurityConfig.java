package com.truereport.shared.security;

import com.nimbusds.jose.jwk.source.ImmutableSecret;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.argon2.Argon2PasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.authentication.JwtGrantedAuthoritiesConverter;
import org.springframework.security.oauth2.server.resource.web.authentication.BearerTokenAuthenticationFilter;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import javax.crypto.spec.SecretKeySpec;
import java.util.Arrays;
import java.util.Base64;
import java.util.List;

@Configuration
@EnableMethodSecurity(jsr250Enabled = true)
public class SecurityConfig {

    @Bean
    SecretKeySpec jwtSecretKey(JwtProperties properties) {
        byte[] key = Base64.getDecoder().decode(properties.secret());
        if (key.length < 32) {
            throw new IllegalArgumentException("JWT_SECRET must be at least 32 bytes, base64-encoded");
        }
        return new SecretKeySpec(key, "HmacSHA256");
    }

    @Bean
    JwtEncoder jwtEncoder(SecretKeySpec key) {
        return new NimbusJwtEncoder(new ImmutableSecret<>(key));
    }

    @Bean
    JwtDecoder jwtDecoder(SecretKeySpec key, JwtProperties properties) {
        NimbusJwtDecoder decoder = NimbusJwtDecoder.withSecretKey(key)
                .macAlgorithm(MacAlgorithm.HS256).build();
        decoder.setJwtValidator(JwtValidators.createDefaultWithIssuer(properties.issuer()));
        return decoder;
    }

    @Bean
    PasswordEncoder passwordEncoder() {
        return Argon2PasswordEncoder.defaultsForSpringSecurity_v5_8();
    }

    @Bean
    JwtAuthenticationConverter jwtAuthenticationConverter() {
        JwtGrantedAuthoritiesConverter authorities = new JwtGrantedAuthoritiesConverter();
        authorities.setAuthoritiesClaimName("role");
        authorities.setAuthorityPrefix("ROLE_");
        JwtAuthenticationConverter converter = new JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(jwt -> {
            var granted = new java.util.ArrayList<>(authorities.convert(jwt));
            // M2-01 legacy grace: pre-sub-role tokens carry PLATFORM_ADMIN and
            // must satisfy the new PLATFORM_OWNER matchers until they expire.
            if (granted.stream().anyMatch(a -> "ROLE_PLATFORM_ADMIN".equals(a.getAuthority()))) {
                granted.add(new org.springframework.security.core.authority.SimpleGrantedAuthority(
                        "ROLE_PLATFORM_OWNER"));
            }
            return granted;
        });
        return converter;
    }

    @Bean
    java.time.Clock clock() {
        return java.time.Clock.systemUTC();
    }

    @Bean
    SecurityFilterChain securityFilterChain(HttpSecurity http,
                                            SecurityProblemWriter problemWriter,
                                            JwtAuthenticationConverter converter,
                                            AuthRateLimitFilter authRateLimitFilter,
                                            ApiKeyAuthenticationFilter apiKeyAuthenticationFilter)
            throws Exception {
        http
                .addFilterBefore(apiKeyAuthenticationFilter, BearerTokenAuthenticationFilter.class)
                .addFilterBefore(authRateLimitFilter, BearerTokenAuthenticationFilter.class)
                .csrf(csrf -> csrf.disable())
                .cors(Customizer.withDefaults())
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .exceptionHandling(ex -> ex
                        .authenticationEntryPoint(problemWriter)
                        .accessDeniedHandler(problemWriter))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                        .requestMatchers(
                                "/api/v1/auth/login",
                                "/api/v1/auth/refresh",
                                "/api/v1/auth/2fa/verify",
                                "/api/v1/auth/password/**", "/api/v1/delivery/webhooks/**",
                                // M3-08: gateway webhook intake is public - the provider
                                // signature authenticates it - so it must match BEFORE the
                                // OWNER+BILLING billing rule below (first match wins).
                                "/api/v1/platform/billing/webhooks/**").permitAll()
                        // M5-09: OIDC SSO start + callback are public; the callback is
                        // authenticated by its single-use state.
                        .requestMatchers(HttpMethod.GET, "/api/v1/auth/sso/**").permitAll()
                        .requestMatchers("/actuator/health/**", "/v3/api-docs/**", "/swagger-ui/**", "/swagger-ui.html").permitAll()
                        // M0-04: metrics are platform-only; health stays public above.
                        // /actuator/info intentionally unchanged (any authenticated role).
                        // M6-08: OWNER was added for the Prometheus scrape (M2-01
                        // consequence: login emits PLATFORM_OWNER). BILLING and
                        // SUPPORT_RO stay denied, and the legacy PLATFORM_ADMIN
                        // token keeps working through the M2-01 grace mapping.
                        .requestMatchers("/actuator/prometheus")
                                .hasAnyRole("PLATFORM_ADMIN", "PLATFORM_OWNER")
                        .requestMatchers(HttpMethod.GET, "/r/**", "/report/**", "/reset-password").permitAll()
                        // M7-01: public self-signup (POST) - throttled by the
                        // auth filter's signup bucket, neutral responses.
                        .requestMatchers(HttpMethod.POST, "/api/v1/public/signup/**").permitAll()
                        // M4-05: public branding by slug (platform defaults for unknown slugs).
                        .requestMatchers(HttpMethod.GET, "/api/v1/public/**").permitAll()
                        .requestMatchers(HttpMethod.GET, "/api/v1/i18n/languages").permitAll()
                        // M5-02: API-key read group (jobs:read) reuses the workshop
                        // job reads; the key principal is branch-bound. Must match
                        // before the workshop/** rule below.
                        .requestMatchers(HttpMethod.GET, "/api/v1/workshop/jobs", "/api/v1/workshop/jobs/*")
                                .hasAnyAuthority("ROLE_WORKSHOP_ADMIN", "APIKEY_JOBS_READ")
                        // M2-01 matcher split (first-match wins; billing sub-path FIRST):
                        // writes are OWNER-only, reads open to all sub-roles,
                        // /platform/billing/** reserved for OWNER+BILLING (M3 endpoints).
                        // NOTE: /actuator/prometheus above is ADMIN+OWNER (M6-08).
                        .requestMatchers("/api/v1/platform/billing/**")
                                .hasAnyRole("PLATFORM_OWNER", "PLATFORM_BILLING")
                        .requestMatchers(HttpMethod.GET, "/api/v1/platform/**")
                                .hasAnyRole("PLATFORM_OWNER", "PLATFORM_BILLING", "PLATFORM_SUPPORT_RO")
                        .requestMatchers("/api/v1/platform/**").hasRole("PLATFORM_OWNER")
                        .requestMatchers("/api/v1/workshop/**").hasRole("WORKSHOP_ADMIN")
                        .requestMatchers("/api/v1/technician/**").hasRole("TECHNICIAN")
                        .anyRequest().authenticated())
                .oauth2ResourceServer(oauth -> oauth
                        .jwt(jwt -> jwt.jwtAuthenticationConverter(converter))
                        .authenticationEntryPoint(problemWriter));
        return http.build();
    }

    @Bean
    CorsConfigurationSource corsConfigurationSource(
            @Value("${truereport.security.cors-allowed-origins:http://localhost:*,http://127.0.0.1:*}")
            String allowedOrigins) {
        CorsConfiguration configuration = new CorsConfiguration();
        List<String> origins = Arrays.stream(allowedOrigins.split(","))
                .map(String::trim).filter(value -> !value.isBlank()).toList();
        configuration.setAllowedOriginPatterns(origins);
        configuration.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        configuration.setAllowedHeaders(List.of("Authorization", "Content-Type", "Accept-Language", "X-Request-Id", "X-Client", "X-API-Key", "Idempotency-Key", "If-Match"));
        configuration.setExposedHeaders(List.of("X-Request-Id", "ETag", "Location"));
        configuration.setAllowCredentials(false);
        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", configuration);
        return source;
    }
}
