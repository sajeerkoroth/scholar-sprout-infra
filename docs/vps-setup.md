# One-time VPS setup for ScholarSprout

The VPS only pulls and runs images: no Java, Node or Maven is installed for ScholarSprout. It needs Docker (with the Compose v2 plugin), the host Nginx and certbot, which are shared with Moodle and Keycloak.

## 0. Checks (read-only)

```bash
docker --version && docker compose version
nginx -v 2>&1; systemctl is-active nginx apache2 2>/dev/null
certbot --version 2>/dev/null
docker ps --format '{{.Names}}\t{{.Image}}\t{{.Ports}}'
free -h && df -h / && nproc
sudo ufw status 2>/dev/null
```

Pick `API_PORT`/`WEB_PORT` values that no existing container uses.

## 1. Deploy user and folder

```bash
sudo adduser --disabled-password --gecos "" deploy
sudo usermod -aG docker deploy
sudo mkdir -p /opt/scholarsprout && sudo chown deploy:deploy /opt/scholarsprout
```

## 2. SSH key for GitHub Actions

On your Mac:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/scholarsprout_deploy -C "github-actions scholarsprout" -N ""
ssh-copy-id -i ~/.ssh/scholarsprout_deploy.pub deploy@<vps-host>
ssh-keyscan -p 22 <vps-host>     # output goes into the VPS_KNOWN_HOSTS secret
```

In the `scholarsprout-infra` repo → Settings → Environments → `production` (required reviewer: you) → secrets:

| Secret | Value |
|---|---|
| `VPS_HOST` | VPS hostname or IP |
| `VPS_USER` | `deploy` |
| `VPS_PORT` | SSH port, if not 22 |
| `VPS_SSH_KEY` | contents of `~/.ssh/scholarsprout_deploy` (private key) |
| `VPS_KNOWN_HOSTS` | output of `ssh-keyscan` |

## 3. Let the VPS pull private images

Create a GitHub personal access token (classic) with only `read:packages`. As `deploy`:

```bash
echo <token> | docker login ghcr.io -u sajeerkoroth --password-stdin
```

## 4. Environment file

```bash
cp .env.example /opt/scholarsprout/.env     # then edit: strong DB_PASSWORD, WEB_ORIGIN, ports
chmod 600 /opt/scholarsprout/.env
```

## 5. DNS, Nginx and HTTPS

DNS for scholarstride.org is on **Cloudflare** (not the registrar). HTTPS on this host uses a shared **Cloudflare Origin Certificate** for `*.scholarstride.org` (`/etc/ssl/certs/cloudflare.crt`), like the Moodle and Keycloak sites: no certbot.

1. Cloudflare → DNS → add `A` record `app` → the VPS IP, **Proxied** (orange cloud). Browsers trust the origin certificate only through Cloudflare. SSL/TLS mode: Full (strict).
2. Copy `nginx/scholarsprout.conf` to `/etc/nginx/sites-available/` (set `server_name` and the ports if they differ), then
   `ln -s ../sites-available/scholarsprout.conf /etc/nginx/sites-enabled/ && nginx -t && systemctl reload nginx`.
   Never reload without a passing `nginx -t`: a broken file stops every site on the host.
3. Check: `curl -sI https://<host>` returns `502` from Cloudflare until the first deploy.
4. The site file is not deployed by the workflow: after changing `nginx/scholarsprout.conf`, copy it again and run `nginx -t && systemctl reload nginx` by hand.

ScholarSprout lives under `/scholarsprout/` on the shared app host (docs#49): `/scholarsprout/` is the PWA, `/scholarsprout/api/` and `/scholarsprout/actuator/health` go to the API, and Nginx strips the prefix. The root sends a `302` to `/scholarsprout/` until another app uses it, and returns `404` for `/ngsw.json` so a device that installed the old root app drops its service worker.

## 6. Realm

**Pilot (docs#45):** the web app and API use the existing `scholarsprout-dev` realm. In the Keycloak admin console → `scholarsprout-dev` → Clients → `scholarsprout-web`, add `https://<web-host>/scholarsprout/*` to Valid redirect URIs and Valid post logout redirect URIs, and `https://<web-host>` to Web origins (keep the localhost entries). Moving from the root (docs#49): add the `/scholarsprout/*` entries before the move and remove the root `https://<web-host>/*` entries after it. `scripts/make-realm.sh dev` already contains them for a fresh import.

**Later, a production realm:** `scripts/make-realm.sh prod https://<web-host>` → import `keycloak/out/scholarsprout-realm.json` (Create realm → Resource file), set `SCHOLARSPROUT_ISSUER_URI` in `.env`, and change the web app's production authority. Users are identified by token `sub`, which differs per realm, so learner data needs a `sub` remap first. Then: Clients → `scholarsprout-api-admin` → Credentials → copy the secret into `.env` when the API starts using it (M1).

## 7. First deploy

Actions → **Deploy to VPS** → Run workflow with the API and web tags → approve. The job copies the stack files, pulls, starts, checks `/actuator/health` and rolls back if it fails.
