package com.truereport.billing.api;

import com.truereport.billing.PublicPlansService;
import com.truereport.billing.PublicPlansService.PublicPlanDto;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * M7-05 public pricing surface (M7-go-to-market §F): {@code GET /public/plans}
 * for the marketing site. permitAll through the existing
 * {@code GET /api/v1/public/**} matcher in SecurityConfig (M4-05) - read-only,
 * no tenant context, nothing client-supplied. The plans come from the database
 * (M3-01 catalogue), never from constants in this class or in the site.
 */
@RestController
@RequestMapping("/api/v1/public/plans")
public class PublicPlansController {

    private final PublicPlansService plans;

    public PublicPlansController(PublicPlansService plans) {
        this.plans = plans;
    }

    @GetMapping
    public List<PublicPlanDto> plans() {
        return plans.activePlans();
    }
}
