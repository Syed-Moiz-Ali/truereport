package com.truereport.templates;

import com.truereport.shared.error.ApiException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import java.util.List;

/**
 * TPL4-01 / Q141: stage configuration is optional and post-pilot by default.
 * The flag only gates NEW stage writes - a version that already has stages
 * keeps serving and publishing them (data integrity must not depend on a
 * config flag), and the technician checklist serves stages whenever the
 * pinned data has them.
 */
@Component
public class TemplateStageSettings {

    private final boolean enabled;

    public TemplateStageSettings(
            @Value("${truereport.templates.stages.enabled:false}") boolean enabled) {
        this.enabled = enabled;
    }

    public boolean enabled() {
        return enabled;
    }

    /** Rejects a stage write while the feature is off (the read paths stay open). */
    public void requireEnabled() {
        if (!enabled) {
            throw new ApiException(HttpStatus.CONFLICT, "TEMPLATE_STAGES_DISABLED",
                    "error.template.stagesDisabled",
                    "Stage configuration is not enabled for this deployment");
        }
    }

    /**
     * A write that would create or change stages needs the flag; clearing the
     * configuration (empty list) stays possible so a deployment that turns the
     * feature off can still remove staged data.
     */
    public void requireEnabledFor(List<?> stages) {
        if (stages != null && !stages.isEmpty()) {
            requireEnabled();
        }
    }
}
