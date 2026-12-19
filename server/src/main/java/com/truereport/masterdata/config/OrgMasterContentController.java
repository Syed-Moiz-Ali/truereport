package com.truereport.masterdata.config;

import com.truereport.masterdata.MasterContentService;
import com.truereport.masterdata.api.CategoryDto;
import com.truereport.masterdata.api.CategoryRequest;
import com.truereport.masterdata.api.ItemCreateRequest;
import com.truereport.masterdata.api.ItemDetailDto;
import com.truereport.masterdata.api.ItemSummaryDto;
import com.truereport.shared.security.CurrentUserService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.UUID;

/**
 * C6-01 tenant-facing master-content API ({@code /api/v1/org/master}).
 *
 * <p>Same services as the platform controllers, different caller context: the
 * organisation always comes from the session (never the body), a tenant sees
 * platform-global content plus its own organisation's, and it can only write
 * its own content. Duplicate-to-customize is the item duplicate endpoint: the
 * copy lands in the caller's organisation. The path sits under the
 * authenticated-only matcher, so the service ownership rules are the real
 * authorisation (mirroring {@link OrgOptionSetController}).</p>
 */
@RestController
@RequestMapping("/api/v1/org/master")
public class OrgMasterContentController {

    private final MasterContentService masterContent;
    private final PlatformItemService itemService;
    private final CurrentUserService currentUserService;

    public OrgMasterContentController(MasterContentService masterContent,
                                      PlatformItemService itemService,
                                      CurrentUserService currentUserService) {
        this.masterContent = masterContent;
        this.itemService = itemService;
        this.currentUserService = currentUserService;
    }

    @GetMapping("/categories")
    public List<CategoryDto> categories(JwtAuthenticationToken authentication,
                                       @RequestParam(required = false) String lang) {
        return masterContent.listCategories(currentUserService.require(authentication), lang);
    }

    @GetMapping("/categories/{id}")
    public CategoryDto category(JwtAuthenticationToken authentication, @PathVariable UUID id) {
        return masterContent.category(currentUserService.require(authentication), id);
    }

    /** Creates a category owned by the caller's organisation. */
    @PostMapping("/categories")
    public ResponseEntity<CategoryDto> createCategory(JwtAuthenticationToken authentication,
                                                      @Valid @RequestBody CategoryRequest request) {
        return ResponseEntity.status(201).body(
                masterContent.createCategory(currentUserService.require(authentication), request));
    }

    /** Own categories only: global content answers 403, another tenant's is a 404. */
    @PutMapping("/categories/{id}")
    public CategoryDto updateCategory(JwtAuthenticationToken authentication, @PathVariable UUID id,
                                      @Valid @RequestBody CategoryRequest request) {
        return masterContent.updateCategory(currentUserService.require(authentication), id,
                request);
    }

    @GetMapping("/items")
    public List<ItemSummaryDto> items(JwtAuthenticationToken authentication,
                                     @RequestParam(required = false) String search,
                                     @RequestParam(required = false) UUID categoryId,
                                     @RequestParam(required = false) String status,
                                     @RequestParam(required = false) String lang) {
        return masterContent.listItems(currentUserService.require(authentication), search,
                categoryId, status, lang);
    }

    @GetMapping("/items/{id}")
    public ItemDetailDto item(JwtAuthenticationToken authentication, @PathVariable UUID id,
                              @RequestParam(required = false) String lang) {
        return masterContent.itemDetail(currentUserService.require(authentication), id, lang);
    }

    /** Creates an item owned by the caller's organisation in a visible category. */
    @PostMapping("/items")
    public ResponseEntity<ItemDetailDto> createItem(JwtAuthenticationToken authentication,
                                                    @Valid @RequestBody ItemCreateRequest request) {
        return ResponseEntity.status(201).body(
                masterContent.createItem(currentUserService.require(authentication), request));
    }

    /**
     * Duplicate-to-customize: the copy is owned by the caller's organisation
     * even when the source is platform-global.
     */
    @PostMapping("/items/{id}/duplicate")
    public ItemDetailDto duplicateItem(JwtAuthenticationToken authentication, @PathVariable UUID id,
                                       HttpServletRequest http) {
        return itemService.duplicateItem(currentUserService.require(authentication), id, http);
    }
}
