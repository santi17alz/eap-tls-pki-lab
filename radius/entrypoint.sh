#!/bin/bash
# Startup script for the radius container.
# Runs every time the container starts (including after each renewal).
set -euo pipefail

CRT=/pki/radius.crt
KEY=/pki/radius.key
CA=/pki/ca.crt
ROOT="$STEPPATH/certs/root_ca.crt"

# 1. Wait for a VALID certificate (present, signed by our root, not expired).
#    On a fresh clone or after expiry, an admin must run ./scripts/enroll-radius.sh
until step certificate verify "$CRT" --roots "$ROOT" >/dev/null 2>&1; do
  echo "[entrypoint] no valid certificate yet: run ./scripts/enroll-radius.sh"
  sleep 5
done
echo "[entrypoint] valid certificate found"

# 2. Permissions for FreeRADIUS, which runs as 'freerad' (least privilege)
cp "$ROOT" "$CA"
chown freerad:freerad "$KEY" "$CRT" "$CA"
chmod 600 "$KEY"
chmod 644 "$CRT" "$CA"

# 2b. Revocation list (CRL) from our CA.
#     FreeRADIUS rejects EVERY login if the CRL is missing or expired (fail closed),
#     so fetch it before starting, then refresh it every 5 minutes.
CRL_DIR=/pki/crl

fetch_crl() {
  mkdir -p "$CRL_DIR"
  curl -sSf --cacert "$CA" https://ca:9000/crl -o "$CRL_DIR/crl.der.tmp" &&
  openssl crl -inform DER -in "$CRL_DIR/crl.der.tmp" -out "$CRL_DIR/crl.pem.tmp" &&
  mv "$CRL_DIR/crl.pem.tmp" "$CRL_DIR/crl.pem" &&
  cp "$CA" "$CRL_DIR/root.pem" &&
  openssl rehash "$CRL_DIR" >/dev/null 2>&1 &&
  chown -R freerad:freerad "$CRL_DIR"
}

until fetch_crl || [ -s "$CRL_DIR/crl.pem" ]; do
  echo "[entrypoint] cannot fetch CRL from the CA and none cached yet: retrying"
  sleep 5
done
echo "[entrypoint] CRL ready"

# Refresh in the background every 5 minutes
( while true; do
    sleep 300
    fetch_crl && echo "[crl] refreshed" || echo "[crl] FETCH FAILED (using cached CRL)"
  done ) &

# 3. Renew automatically in the background (at ~2/3 of the lifetime).
#    After a renewal, stop FreeRADIUS (PID 1): the container exits, Docker
#    restarts it, and this script loads the new certificate from step 1.
step ca renew --daemon --exec "kill 1" "$CRT" "$KEY" &

# 4. Start FreeRADIUS in the foreground. 'exec' makes it PID 1.
exec freeradius -X
