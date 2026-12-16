package com.truereport.shared.web;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/** M1-08: registers the binary evidence upload cap on the technician job routes. */
@Configuration
public class EvidenceUploadLimitConfig implements WebMvcConfigurer {

    private final EvidenceUploadLimitInterceptor evidenceUploadLimitInterceptor;

    public EvidenceUploadLimitConfig(
            EvidenceUploadLimitInterceptor evidenceUploadLimitInterceptor) {
        this.evidenceUploadLimitInterceptor = evidenceUploadLimitInterceptor;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(evidenceUploadLimitInterceptor)
                .addPathPatterns(EvidenceUploadLimitInterceptor.EVIDENCE_PATH_PREFIX + "**");
    }
}
