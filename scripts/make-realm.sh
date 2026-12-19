#!/usr/bin/env bash
# Builds a Keycloak realm import file from keycloak/realm-template.json.
#   scripts/make-realm.sh dev                          -> keycloak/out/scholarsprout-dev-realm.json
#   scripts/make-realm.sh prod https://app.example.org -> keycloak/out/scholarsprout-realm.json
# The web app is served under /scholarsprout/ on the shared app host (docs#49): redirects use that path,
# web origins stay the bare origin.
# Import it in the Keycloak admin console: Create realm -> Resource file.
# The file has no users except the API's service account: test users are added by hand in the dev realm.
set -euo pipefail
cd "$(dirname "$0")/.."
env="${1:?usage: make-realm.sh dev|prod [web-origin]}"
mkdir -p keycloak/out

case "$env" in
  dev)
    realm="scholarsprout-dev"
    # localhost for ng serve; add your Mac's https://<ip>:4200 here for tablet testing.
    # The pilot web app also signs in here (docs#45), at /scholarsprout/ (docs#49).
    redirects='["http://localhost:4200/*", "https://app.scholarstride.org/scholarsprout/*"]'
    origins='["http://localhost:4200", "https://app.scholarstride.org"]'
    logout='http://localhost:4200/*##https://app.scholarstride.org/scholarsprout/*'
    ;;
  prod)
    realm="scholarsprout"
    origin="${2:?prod needs the web app origin, e.g. https://app.scholarstride.org}"
    redirects="[\"${origin}/scholarsprout/*\"]"
    origins="[\"${origin}\"]"
    logout="${origin}/scholarsprout/*"
    ;;
  *) echo "unknown environment: $env" >&2; exit 1 ;;
esac

out="keycloak/out/${realm}-realm.json"
sed -e "s|__REALM__|${realm}|" \
    -e "s|__REDIRECT_URIS__|${redirects}|" \
    -e "s|__WEB_ORIGINS__|${origins}|" \
    -e "s|__POST_LOGOUT__|${logout}|" \
    keycloak/realm-template.json > "$out"
python3 -m json.tool "$out" > /dev/null
echo "wrote $out"
