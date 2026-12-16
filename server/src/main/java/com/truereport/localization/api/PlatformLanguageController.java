package com.truereport.localization.api;

import com.truereport.localization.LocalizationService;
import com.truereport.localization.TranslationBacklogService;
import com.truereport.localization.api.LanguageDtos.LanguageBacklogDto;
import com.truereport.localization.api.LanguageDtos.LanguageCoverageDto;
import com.truereport.localization.api.LanguageDtos.TranslationCoverageDto;
import com.truereport.localization.api.LanguageDtos.TranslationItemDto;
import com.truereport.localization.api.LanguageDtos.UpsertTranslationRequest;
import com.truereport.shared.security.CurrentUser;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Platform Admin content-translation workspace.
 *
 * <p>L5-01 removed the UI-message registry lifecycle endpoints (languages
 * list/catalog/create/retire/go-live/apps/readiness): static UI text is now
 * bundled in the Flutter clients and {@code platform_languages} is only the
 * content-language registry. The content coverage, backlog and manual
 * translation endpoints below are unchanged.</p>
 */
@RestController
@RequestMapping("/api/v1/platform/i18n")
@PreAuthorize("hasAnyRole('PLATFORM_OWNER','PLATFORM_BILLING','PLATFORM_SUPPORT_RO')")
public class PlatformLanguageController {

    private final LocalizationService localization;
    private final TranslationBacklogService backlog;
    private final CurrentUserService currentUserService;

    public PlatformLanguageController(LocalizationService localization,
                                      TranslationBacklogService backlog,
                                      CurrentUserService currentUserService) {
        this.localization = localization;
        this.backlog = backlog;
        this.currentUserService = currentUserService;
    }

    @GetMapping("/coverage")
    public TranslationCoverageDto coverage() {
        return localization.coverage();
    }

    @GetMapping(value = "/coverage", params = "language")
    public LanguageCoverageDto coverageForLanguage(@RequestParam("language") String language) {
        return backlog.coverage(language);
    }

    @PutMapping("/translations")
    public TranslationItemDto upsertTranslation(JwtAuthenticationToken authentication,
                                                @RequestBody UpsertTranslationRequest request,
                                                HttpServletRequest http) {
        CurrentUser actor = currentUserService.require(authentication);
        return backlog.upsert(actor, request, http);
    }

    @GetMapping("/languages/{code}/backlog")
    public LanguageBacklogDto backlog(@PathVariable String code) {
        return backlog.backlog(code);
    }
}
