# Image pipeline and deployment promotion (M6-04)

One server image is built once by CI, pushed to a registry, and promoted by
**digest** through staging to production. Tags are human handles; the digest is
the deploy contract. Nothing deploys `latest`.

| Shipped in the repo | Founder / ops action |
|---|---|
| `.github/workflows/image.yml`, `deploy/promote.ps1`, `deploy/promote.sh`, this runbook, `tools/gate_image_pipeline.js` | Create the registry/repository, set the variables and secrets (section 2), run the workflow, approve production promotions |

Docker is not available in the repo's Windows dev environment: the workflow
runs on GitHub runners and the promotion scripts run on the deploy hosts. The
gate enforces the file shapes here.

## 1. Artifacts and identity

- An image is `REGISTRY/IMAGE_NAME@sha256:<manifest digest>`.
- CI tags it `sha-<40-char commit>` and, on `v*` tags, the semver
  (`v1.2.3` -> `1.2.3`). Those tags are convenience handles.
- Every deployment reference (staging or production) is written as
  `@sha256:...`; `:latest` is refused by both promotion scripts.
- OCI labels carry the git revision (`org.opencontainers.image.revision`) and
  source URL, and the push has a provenance attestation.

## 2. Registry configuration

Values live in GitHub repository settings, never in the workflow file. The
left column is the only thing the repo knows.

| Name | Kind | Meaning |
|---|---|---|
| `REGISTRY` | repository variable | Registry host, e.g. `ghcr.io` or a private registry hostname |
| `IMAGE_NAME` | repository variable | Repository path inside the registry, e.g. `<owner>/truereport-api` |
| `REGISTRY_USERNAME` | secret | Registry user/robot name |
| `REGISTRY_PASSWORD` | secret | Registry password/token with push rights |

GHCR example: `REGISTRY=ghcr.io`, `IMAGE_NAME=<owner>/truereport-api`,
username = the GitHub owner, password = a PAT with `write:packages` (or
`GITHUB_TOKEN`, which the workflow's `packages: write` permission allows).
Any other registry works the same way with its own host and robot account.

The registry and repository themselves are ops: create them before the first
push. Until then the workflow is code-complete but cannot publish.

## 3. Build

`.github/workflows/image.yml`:

- Triggers: pushes to `main`, tags matching `v*`, pull requests, manual
  dispatch.
- Pull requests and manual runs are **build-only** - no registry login, no
  push - so a PR validates `server/Dockerfile` without credentials.
- Pushes build and push `linux/amd64` from `./server` with
  `./server/Dockerfile`, layer caching, `sha-*`/semver tags and the OCI
  labels above.
- Actions are pinned to major versions (`actions/checkout@v4`,
  `docker/build-push-action@v6`, ...). Add a platform (and QEMU) here only
  when an arm64 host exists.

## 4. Staging promotion

1. Take the digest from the workflow run (`docker/buildx` output) or resolve
   the pushed tag:
   `docker buildx imagetools inspect <registry>/<image>:sha-<commit>`.
2. On the staging host, from `deploy/`:

   ```powershell
   ./promote.ps1 -EnvFile staging.env -Image <registry>/<image>@sha256:<digest>
   ```

   ```bash
   ./promote.sh --env-file staging.env --image <registry>/<image>@sha256:<digest>
   ```

The script prints **current vs new** reference, asks for confirmation (skip
with `-Yes` / `--yes`), records the previous reference in
`deploy/.promotion/staging.env.previous`, writes `TRUEREPORT_API_IMAGE`,
pulls the image, recreates only the `api` service and waits for its Docker
healthcheck. `-EnvOnly` / `--env-only` writes the env file without touching
Docker.

A tag is accepted as input but resolved to its digest before anything is
written - the env file always ends up digest-pinned.

## 5. Verify

- Health: `curl http://127.0.0.1:18080/actuator/health` (loopback staging API).
- Full smoke from [`STAGING.md`](STAGING.md) section 7: proxy hosts, Mailpit
  capture, seeded sign-in.
- Confirm what is running:
  `docker inspect --format '{{.Config.Image}}' $(docker compose --env-file staging.env -f docker-compose.yml -f docker-compose.staging.yml ps -q api)`
  must print the promoted digest reference.
- Any failure: roll back (section 7) before investigating.

## 6. Production promotion

Approval: **the founder (or the ops delegate the founder names) approves
every production promotion.** Staging must be green on the same digest first:
production promotes the artifact staging verified, never a rebuild.

On the production host, from `deploy/`:

```powershell
./promote.ps1 -EnvFile .env -Image <registry>/<image>@sha256:<digest>
```

```bash
./promote.sh --env-file .env --image <registry>/<image>@sha256:<digest>
```

`deploy/.env` is the production env file (gitignored, host-only). The
confirmation prompt shows the current and new digests; the promotion is
healthcheck-gated exactly like staging. Verify with the production smoke
checks and record the promoted digest in the release notes.

## 7. Rollback

The previous reference is recorded per env file under
`deploy/.promotion/<env name>.previous`:

```powershell
./promote.ps1 -EnvFile .env -Rollback
```

```bash
./promote.sh --env-file .env --rollback
```

The rollback prints current vs previous, asks for confirmation and re-promotes
the recorded digest with the same healthcheck wait. Manual equivalent: set
`TRUEREPORT_API_IMAGE` to the previous digest and
`docker compose --env-file .env up -d --no-build api`.

**Database caveat:** Flyway migrations are forward-only and run on API start.
An image rollback does not roll back the schema. If the new release migrated
the database, only roll back to an image that is backward compatible with the
new schema; otherwise fix forward. Take a backup first when a release has a
migration (see [`BACKUP-RESTORE.md`](BACKUP-RESTORE.md)).

## 8. Approvals and responsibilities

| Step | Who |
|---|---|
| Registry creation, variables and secrets | Founder / ops |
| Staging promotion and smoke | Ops (self-serve) |
| Production promotion | Founder or named ops delegate - explicit approval, one step, same digest as staging |
| Rollback | Ops; notify the founder |

## 9. Known limits

- Multi-arch is not built (`linux/amd64` only) until an arm64 host exists.
- Images are not signed (no cosign key); provenance attestation is on.
- Registry credentials are ops-owned: rotating `REGISTRY_PASSWORD` is a
  GitHub secret update, no code change.
- The pipeline does not auto-deploy staging; promotion is the scripts above
  (manual, auditable). Staging auto-deploy can be added once the host exists.
