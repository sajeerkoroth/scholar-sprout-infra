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

## 5. Nginx and HTTPS

Copy `nginx/scholarsprout.conf` to `/etc/nginx/sites-available/`, set `server_name` and the ports, enable it, then `sudo nginx -t && sudo systemctl reload nginx` and `sudo certbot --nginx -d <host>`.

## 6. Production realm

`scripts/make-realm.sh prod https://<web-host>` → import `keycloak/out/scholarsprout-realm.json` in the Keycloak admin console (Create realm → Resource file). Then: Clients → `scholarsprout-api-admin` → Credentials → copy the secret into `.env` when the API starts using it (M1).

## 7. First deploy

Actions → **Deploy to VPS** → Run workflow with the API and web tags → approve. The job copies the stack files, pulls, starts, checks `/actuator/health` and rolls back if it fails.
