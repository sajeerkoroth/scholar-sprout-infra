# scholar-sprout-infra (PUBLIC repo)

What runs ScholarSprout on the VPS, and the Keycloak realm definition. Shared rules: `../scholar-sprout-docs/CLAUDE.md`.

## Layout
- `compose.prod.yml` — PostgreSQL 16, API, web (ports on 127.0.0.1 only); `.env.example` — template, real `.env` only on the VPS
- `nginx/scholarsprout.conf` — host Nginx site; `scripts/deploy.sh` — runs ON the VPS: pull, restart, health check, rollback
- `.github/workflows/deploy.yml` — manual deploy, needs approval (`production` environment)
- `keycloak/realm-template.json` + `scripts/make-realm.sh` — realm source; `keycloak/out/` — generated import files
- `docs/vps-setup.md` — one-time VPS setup

## Rules
- This repo is public: never commit secrets, hostnames of private services, IPs, keys or real user data.
- Never run `deploy.sh`, ssh/scp, or start the prod stack from a Claude session. Deploys go only through the
  approved Deploy workflow.
- Realm changes: edit `realm-template.json` first, regenerate with `make-realm.sh`, then apply to both realms.
- The VPS is shared with Moodle and Keycloak: never change ports, networks or volumes they use.
- Check: `docker compose -f compose.prod.yml config -q` (syntax only) and `bash -n scripts/*.sh`.
