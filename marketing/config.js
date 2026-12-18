/*
 * Runtime configuration for the TrueReport marketing site (M7-05).
 *
 * Q97 (apex domain name) is a founder decision: keep the your-domain.com
 * placeholder until the real domain lands, then update it here and in
 * deploy/.env (APEX_DOMAIN). The static hrefs in the HTML pages carry the
 * same placeholder so the CTAs still work without JavaScript; app.js
 * overrides them from this file at runtime.
 */
window.TRUEREPORT_CONFIG = Object.freeze({
  // Public apex host. The site is served here by the edge proxy (Caddy).
  apexDomain: 'your-domain.com',
  // Empty = same origin: the edge proxy serves this site on the apex and
  // forwards /api/* to the Spring Boot API, so pricing needs no CORS.
  apiBaseUrl: '',
  // Workshop app sign-up route (M7-03). Placeholder host under the apex.
  signupUrl: 'https://admin.your-domain.com/signup',
});
