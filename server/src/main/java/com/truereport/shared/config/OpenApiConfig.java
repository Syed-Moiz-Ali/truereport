package com.truereport.shared.config;

import io.swagger.v3.oas.models.Components;
import io.swagger.v3.oas.models.OpenAPI;
import io.swagger.v3.oas.models.Operation;
import io.swagger.v3.oas.models.PathItem;
import io.swagger.v3.oas.models.examples.Example;
import io.swagger.v3.oas.models.info.Info;
import io.swagger.v3.oas.models.media.ArraySchema;
import io.swagger.v3.oas.models.media.Content;
import io.swagger.v3.oas.models.media.MediaType;
import io.swagger.v3.oas.models.media.Schema;
import io.swagger.v3.oas.models.parameters.Parameter;
import io.swagger.v3.oas.models.responses.ApiResponse;
import io.swagger.v3.oas.models.responses.ApiResponses;
import io.swagger.v3.oas.models.security.SecurityRequirement;
import io.swagger.v3.oas.models.security.SecurityScheme;
import org.springdoc.core.customizers.OpenApiCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * OpenAPI contract (FIX.2 / A-FF-02, A-FF-01).
 *
 * <p>Every JSON API operation documents the standard error responses
 * 400/401/403/404/409/422/500 with the shared {@code ProblemDetail} schema —
 * the exact envelope {@code ApiExceptionHandler} emits ({@code code},
 * {@code messageKey}, {@code traceId} properties). The
 * {@link OpenApiCustomizer} below enforces this for every present and future
 * operation; {@code OpenApiContractTest} fails if an operation ships without
 * them.
 *
 * <p>The public customer report surface under {@code /r/*} (and its
 * {@code /report/*} alias) returns HTML/binary, never the JSON envelope, and
 * is {@code permitAll} — 401/403 are provably impossible there — so it is
 * excluded from the generic injection and documented explicitly instead
 * (springdoc does not scan the plain {@code @Controller}).
 */
@Configuration
public class OpenApiConfig {

    public static final String PROBLEM_DETAIL_REF = "#/components/schemas/ProblemDetail";
    public static final String PUBLIC_REPORTS_TAG = "Public reports";

    private static final List<String> ERROR_STATUSES =
            List.of("400", "401", "403", "404", "409", "422", "500");

    private static final Map<String, String> ERROR_DESCRIPTIONS = new LinkedHashMap<>();

    static {
        ERROR_DESCRIPTIONS.put("400",
                "Bad request — validation or domain guard failed "
                        + "(e.g. BACKFILL_SCOPE_REQUIRED, REASON_REQUIRED).");
        ERROR_DESCRIPTIONS.put("401",
                "Unauthorized — missing, invalid, expired or revoked bearer token "
                        + "(or bad credentials on auth endpoints).");
        ERROR_DESCRIPTIONS.put("403",
                "Forbidden — the authenticated role may not perform this operation "
                        + "(e.g. WORKSHOP_DISABLED on sign-in).");
        ERROR_DESCRIPTIONS.put("404",
                "Not found — the resource does not exist or is not visible to the caller.");
        ERROR_DESCRIPTIONS.put("409",
                "Conflict — state conflict (e.g. MAKER_CHECKER_SELF_APPROVAL, SYNC_CONFLICT, "
                        + "VERSION_CONFLICT, EMAIL_EXISTS, LAST_PLATFORM_ADMIN).");
        ERROR_DESCRIPTIONS.put("422",
                "Unprocessable entity — validation or domain policy failed "
                        + "(e.g. PASSWORD_POLICY_VIOLATION).");
        ERROR_DESCRIPTIONS.put("500",
                "Internal server error — unexpected failure, reported in the same "
                        + "ProblemDetail envelope where the handler applies.");
    }

    @Bean
    OpenAPI trueReportOpenApi() {
        Components components = new Components()
                .addSecuritySchemes("bearerAuth",
                        new SecurityScheme()
                                .type(SecurityScheme.Type.HTTP)
                                .scheme("bearer")
                                .bearerFormat("JWT"));
        components.addSchemas("ProblemDetail", problemDetailSchema());
        components.addSchemas("ProblemFieldError", problemFieldErrorSchema());
        return new OpenAPI()
                .info(new Info()
                        .title("TrueReport API")
                        .version("v1")
                        .description("Workshop job API. No customer, payment or report-editing endpoints. "
                                + "Errors: every API operation documents 400/401/403/404/409/422/500 responses "
                                + "with the shared ProblemDetail envelope (properties code, messageKey, traceId). "
                                + "Domain codes include BACKFILL_SCOPE_REQUIRED (400), REASON_REQUIRED (400), "
                                + "WORKSHOP_DISABLED (403), MAKER_CHECKER_SELF_APPROVAL (409) and SYNC_CONFLICT (409). "
                                + "Public customer reports live under /r/* (tag 'Public reports', no authentication)."))
                .components(components)
                .addSecurityItem(new SecurityRequirement().addList("bearerAuth"));
    }

    @Bean
    OpenApiCustomizer globalErrorResponses() {
        return openApi -> {
            ensureProblemDetailSchema(openApi);
            if (openApi.getPaths() == null) {
                return;
            }
            for (Map.Entry<String, PathItem> entry : List.copyOf(openApi.getPaths().entrySet())) {
                if (isPublicReportPath(entry.getKey())) {
                    continue;
                }
                for (Operation operation : entry.getValue().readOperations()) {
                    addErrorResponses(operation);
                }
            }
            ensurePublicReportPaths(openApi);
        };
    }

    private static boolean isPublicReportPath(String path) {
        return path.startsWith("/r/") || path.startsWith("/report/");
    }

    static void addErrorResponses(Operation operation) {
        ApiResponses responses = operation.getResponses();
        if (responses == null) {
            responses = new ApiResponses();
            operation.setResponses(responses);
        }
        for (String status : ERROR_STATUSES) {
            if (!responses.containsKey(status)) {
                responses.addApiResponse(status, errorResponse(status));
            }
        }
    }

    private static ApiResponse errorResponse(String status) {
        Map<String, Object> exampleBody = new LinkedHashMap<>();
        exampleBody.put("type", "https://truereport.example/problems/"
                + statusCodeName(status).toLowerCase());
        exampleBody.put("title", statusTitle(status));
        exampleBody.put("status", Integer.parseInt(status));
        exampleBody.put("detail", statusTitle(status));
        exampleBody.put("instance", "/api/v1/…");
        exampleBody.put("code", statusCodeName(status));
        exampleBody.put("messageKey", "error." + statusCodeName(status).toLowerCase());
        exampleBody.put("messageEn", statusTitle(status));
        exampleBody.put("traceId", "…");
        MediaType mediaType = new MediaType()
                .schema(new Schema<>().$ref(PROBLEM_DETAIL_REF))
                .addExamples("example", new Example().value(exampleBody));
        ApiResponse response = new ApiResponse();
        response.setDescription(ERROR_DESCRIPTIONS.get(status));
        Content content = new Content();
        content.addMediaType("application/json", mediaType);
        response.setContent(content);
        return response;
    }

    private static String statusCodeName(String status) {
        return switch (status) {
            case "400" -> "BAD_REQUEST";
            case "401" -> "UNAUTHORIZED";
            case "403" -> "FORBIDDEN";
            case "404" -> "NOT_FOUND";
            case "409" -> "CONFLICT";
            case "422" -> "VALIDATION_FAILED";
            default -> "INTERNAL_ERROR";
        };
    }

    private static String statusTitle(String status) {
        return switch (status) {
            case "400" -> "Bad Request";
            case "401" -> "Unauthorized";
            case "403" -> "Forbidden";
            case "404" -> "Not Found";
            case "409" -> "Conflict";
            case "422" -> "Unprocessable Entity";
            default -> "Internal Server Error";
        };
    }

    private static void ensureProblemDetailSchema(OpenAPI openApi) {
        Components components = openApi.getComponents();
        if (components == null) {
            components = new Components();
            openApi.setComponents(components);
        }
        components.addSchemas("ProblemDetail", problemDetailSchema());
        components.addSchemas("ProblemFieldError", problemFieldErrorSchema());
    }

    static Schema<?> problemDetailSchema() {
        Schema<?> fieldErrors = new ArraySchema()
                .items(new Schema<>().$ref("#/components/schemas/ProblemFieldError"));
        return new Schema<>()
                .type("object")
                .description("RFC 7807 ProblemDetail emitted by ApiExceptionHandler for every API error, "
                        + "with extension properties code/messageKey/traceId.")
                .addProperties("type", new Schema<>().type("string").format("uri")
                        .example("https://truereport.example/problems/not_found"))
                .addProperties("title", new Schema<>().type("string").example("Not Found"))
                .addProperties("status", new Schema<>().type("integer").format("int32").example(404))
                .addProperties("detail", new Schema<>().type("string").example("Not found"))
                .addProperties("instance", new Schema<>().type("string").format("uri")
                        .example("/api/v1/workshop/jobs"))
                .addProperties("code", new Schema<>().type("string")
                        .description("Stable machine-readable error code, e.g. NOT_FOUND, EMAIL_EXISTS, "
                                + "BACKFILL_SCOPE_REQUIRED, REASON_REQUIRED, WORKSHOP_DISABLED, "
                                + "MAKER_CHECKER_SELF_APPROVAL, SYNC_CONFLICT.")
                        .example("NOT_FOUND"))
                .addProperties("messageKey", new Schema<>().type("string")
                        .description("i18n message key for the detail text.")
                        .example("error.notFound"))
                .addProperties("messageEn", new Schema<>().type("string")
                        .description("English detail text (omitted for platform-admin clients).")
                        .example("Not found"))
                .addProperties("traceId", new Schema<>().type("string")
                        .description("Request trace id for support correlation.")
                        .example("01J…"))
                .addProperties("errors", fieldErrors.description(
                        "Field-level issues when present (also mirrored as fieldErrors)."))
                .addProperties("fieldErrors", fieldErrors);
    }

    private static Schema<?> problemFieldErrorSchema() {
        return new Schema<>()
                .type("object")
                .addProperties("field", new Schema<>().type("string").example("email"))
                .addProperties("code", new Schema<>().type("string").example("INVALID"))
                .addProperties("messageKey", new Schema<>().type("string").example("error.field.invalid"))
                .addProperties("messageEn", new Schema<>().type("string").example("Invalid value"));
    }

    // ----------------------------------------------------------------------
    // Public report surface (/r/*): HTML/binary, permitAll. springdoc does
    // not scan PublicReportController, so the paths are added explicitly
    // with their real status semantics: the page answers 200 (active),
    // 503 (generation pending), 404 (unknown token) or 410 (known but
    // revoked/rotated/expired token, FIX.3); media/PDF answer 200 or an
    // empty 404/410.
    // ----------------------------------------------------------------------

    private static void ensurePublicReportPaths(OpenAPI openApi) {
        for (String prefix : List.of("/r", "/report")) {
            putIfAbsent(openApi, prefix + "/unavailable",
                    publicPath(publicOperation("Report unavailable page",
                            "Static unavailable page shown for unknown report links.",
                            responses("200", htmlResponse("Unavailable page (HTML).")))));
            ApiResponses pageResponses = responses("200", htmlResponse("Report page (HTML)."));
            pageResponses.addApiResponse("404",
                    htmlResponse("Unknown token — unavailable page (HTML, HTTP 404)."));
            pageResponses.addApiResponse("410",
                    htmlResponse("Known but revoked, rotated or expired token — gone page (HTML, HTTP 410)."));
            pageResponses.addApiResponse("503",
                    htmlResponse("Report still generating — temporarily unavailable page (HTML, HTTP 503)."));
            putIfAbsent(openApi, prefix + "/{token}",
                    publicPath(publicOperation("Public inspection report",
                                    "Customer-facing report page. Unknown tokens render the unavailable page "
                                            + "with HTTP 404; known-but-revoked/rotated/expired tokens render the gone "
                                            + "page with HTTP 410; a still-generating report renders HTTP 503.",
                                    pageResponses)
                            .addParametersItem(pathParameter("token", "Public link token."))));
            putIfAbsent(openApi, prefix + "/{token}/photo/{derivativeId}",
                    publicPath(publicOperation("Report photo",
                                    "Evidence photo derivative for a public report.",
                                    binaryResponses("image/*", "Photo bytes."))
                            .addParametersItem(pathParameter("token", "Public link token."))
                            .addParametersItem(pathParameter("derivativeId", "Photo derivative id (UUID)."))));
            putIfAbsent(openApi, prefix + "/{token}/video/{derivativeId}",
                    publicPath(publicOperation("Report video",
                                    "Evidence video derivative for a public report.",
                                    binaryResponses("video/*", "Video bytes."))
                            .addParametersItem(pathParameter("token", "Public link token."))
                            .addParametersItem(pathParameter("derivativeId", "Video derivative id (UUID)."))));
            putIfAbsent(openApi, prefix + "/{token}/pdf",
                    publicPath(publicOperation("Report PDF",
                                    "Downloadable inspection report PDF for a public report.",
                                    binaryResponses("application/pdf", "PDF document."))
                            .addParametersItem(pathParameter("token", "Public link token."))
                            .addParametersItem(queryParameter("lang", "Optional chrome/content language override."))));
            putIfAbsent(openApi, prefix + "/{token}/vehicle-photo",
                    publicPath(publicOperation("Vehicle photo",
                                    "Pre-inspection vehicle photo for a public report.",
                                    binaryResponses("image/*", "Photo bytes."))
                            .addParametersItem(pathParameter("token", "Public link token."))));
        }
    }

    private static ApiResponses responses(String status, ApiResponse response) {
        ApiResponses responses = new ApiResponses();
        responses.addApiResponse(status, response);
        return responses;
    }

    private static ApiResponses binaryResponses(String mediaType, String description) {
        ApiResponses responses = responses("200", binaryResponse(mediaType, description));
        responses.addApiResponse("404", new ApiResponse()
                .description("Unknown token, or derivative not found (empty body)."));
        responses.addApiResponse("410", new ApiResponse()
                .description("Token identifies a known but revoked, rotated or expired link (empty body)."));
        return responses;
    }

    private static void putIfAbsent(OpenAPI openApi, String path, PathItem pathItem) {
        openApi.getPaths().putIfAbsent(path, pathItem);
    }

    private static PathItem publicPath(Operation operation) {
        PathItem pathItem = new PathItem();
        pathItem.setGet(operation);
        return pathItem;
    }

    private static Operation publicOperation(String summary, String description, ApiResponses responses) {
        Operation operation = new Operation();
        operation.setSummary(summary);
        operation.setDescription(description);
        operation.setTags(List.of(PUBLIC_REPORTS_TAG));
        operation.setSecurity(List.of());
        operation.setResponses(responses);
        return operation;
    }

    private static ApiResponse htmlResponse(String description) {
        ApiResponse response = new ApiResponse();
        response.setDescription(description);
        Content content = new Content();
        content.addMediaType("text/html", new MediaType().schema(new Schema<>().type("string")));
        response.setContent(content);
        return response;
    }

    private static ApiResponse binaryResponse(String mediaType, String description) {
        ApiResponse response = new ApiResponse();
        response.setDescription(description);
        Content content = new Content();
        content.addMediaType(mediaType,
                new MediaType().schema(new Schema<>().type("string").format("binary")));
        response.setContent(content);
        return response;
    }

    private static Parameter pathParameter(String name, String description) {
        return new Parameter()
                .name(name)
                .in("path")
                .required(true)
                .description(description)
                .schema(new Schema<>().type("string"));
    }

    private static Parameter queryParameter(String name, String description) {
        return new Parameter()
                .name(name)
                .in("query")
                .required(false)
                .description(description)
                .schema(new Schema<>().type("string"));
    }
}
