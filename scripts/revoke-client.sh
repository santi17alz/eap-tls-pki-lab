#!/usr/bin/env bash
# Revoke a device's CURRENT certificate (admin action).
# Usage:  ./scripts/revoke-client.sh laptop2 "laptop reported stolen" [--now]
set -euo pipefail

DEVICE="${1:?usage: $0 <device> [reason] [--now]}"
REASON="${2:-revoked by admin}"
NOW="${3:-}"

# 1. Serial of the device's current certificate
#    (lab shortcut: read from the client volume; a real admin uses the CA's records)
SERIAL=$(docker compose exec -T client step certificate inspect "/pki/$DEVICE.crt" --format json \
         | grep '"serial_number"' | grep -o '[0-9]\+')
echo "Revoking $DEVICE.ibertex.lab (serial $SERIAL): $REASON"

# 2. A one-time REVOKE token, created inside the CA (the password never leaves it)
TOKEN=$(docker compose exec -T ca step ca token "$SERIAL" --revoke --provisioner devices --password-file /run/secrets/ca_password)

# 3. Revoke. step-ca rebuilds the CRL immediately (generateOnRevoke).
docker compose exec -T ca step ca revoke "$SERIAL" --token "$TOKEN" --reason "$REASON"

# 4. Normal path: radius picks it up within ~10 min (CRL fetch + reload).
#    Emergency path (--now): restart radius so it fetches and loads the CRL right away.
if [ "$NOW" = "--now" ]; then
  docker compose restart radius
  echo "radius restarted: revocation effective now"
else
  echo "revocation effective within ~10 minutes"
fi
