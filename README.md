# ScholarSprout Infra

Everything that runs ScholarSprout on the VPS, and the Keycloak realm definition. Pins which API and web image tags run in production.

| Path | What |
|---|---|
| `compose.prod.yml` | PostgreSQL 16, API and web containers (ports bound to 127.0.0.1 only) |
| `.env.example` | Template for `/opt/scholarsprout/.env` (secrets live only on the VPS) |
| `nginx/scholarsprout.conf` | Host Nginx site: `/` → web, `/api` → API |
| `scripts/deploy.sh` | Runs on the VPS: pull, restart, health check, automatic rollback |
| `.github/workflows/deploy.yml` | Manual deploy with your approval (`production` environment) |
| `keycloak/realm-template.json` | Realm definition: roles, clients, PKCE, audience mapper, session limits |
| `scripts/make-realm.sh` | Builds the dev or prod realm import file from the template |
| `docs/vps-setup.md` | One-time VPS setup |

## Keycloak realms

- **`scholarsprout-dev`**: all development and test users. Create it now: import `keycloak/out/scholarsprout-dev-realm.json` (Create realm → Resource file), then add test users by hand (a parent with role `PARENT`, two children with role `STUDENT`).
- **`scholarsprout`**: production, created only at the first deploy with `scripts/make-realm.sh prod <origin>`.

Session rules in the template: 10-minute idle logout, 2-hour maximum session, 5-minute access tokens, refresh-token rotation, brute-force lockout, and no self-registration yet (parent registration arrives in M1).

Change realm settings in the template first, then apply them to both realms, so dev and production never drift apart.
