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

# 3. Renew automatically in the background (at ~2/3 of the lifetime).
#    After a renewal, stop FreeRADIUS (PID 1): the container exits, Docker
#    restarts it, and this script loads the new certificate from step 1.
step ca renew --daemon --exec "kill 1" "$CRT" "$KEY" &

# 4. Start FreeRADIUS in the foreground. 'exec' makes it PID 1.
exec freeradius -X
