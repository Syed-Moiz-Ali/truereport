-- M5-09 expand: external IdP subject links per organisation
-- (M5-enterprise.md §D `org_sso_identities`, renumbered to V183: repo max
-- was V182, AGENT-PLAYBOOK §c).
--
-- One row binds an OIDC `sub` (provider_subject) from one organisation's IdP
-- to one global user. UNIQUE(organisation_id, provider_subject) makes the
-- subject the stable lookup key (preferred over email once linked) and
-- UNIQUE(organisation_id, user_id) allows at most one link per user per
-- organisation - a different subject for an already-linked user is an
-- identity conflict, never an overwrite (support path, §G.2).
--
-- Rollback: forward-only repo (T5). Additive table; before release it can be
-- dropped, losing only links that re-create on the next SSO login. Never
-- edit this file once applied.

CREATE TABLE org_sso_identities (
    id BINARY(16) NOT NULL,
    organisation_id BINARY(16) NOT NULL,
    user_id BINARY(16) NOT NULL,
    provider_subject VARCHAR(190) NOT NULL,
    created_at DATETIME(6) NOT NULL,
    updated_at DATETIME(6) NOT NULL,
    version INT NOT NULL DEFAULT 0,
    CONSTRAINT pk_org_sso_identities PRIMARY KEY (id),
    CONSTRAINT uq_org_sso_identities_subject UNIQUE (organisation_id, provider_subject),
    CONSTRAINT uq_org_sso_identities_user UNIQUE (organisation_id, user_id),
    CONSTRAINT fk_org_sso_identities_organisation FOREIGN KEY (organisation_id)
        REFERENCES organisations (id),
    CONSTRAINT fk_org_sso_identities_user FOREIGN KEY (user_id) REFERENCES users (id)
);
