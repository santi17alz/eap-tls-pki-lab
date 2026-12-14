#!/bin/bash
# Startup script for the client container: renews every device certificate
# issued by our CA when it gets close to expiry. No restart needed afterwards:
# the supplicant (eapol_test) reads the certificate fresh on every login.

ROOT="$STEPPATH/certs/root_ca.crt"

while true; do
  for crt in /pki/*.crt; do
    [ "$crt" = /pki/ca.crt ] && continue          # the root itself: never renewed here

    # Only certificates from OUR CA that are still valid can be renewed
    # (the rogue self-signed cert, or expired ones, are skipped)
    step certificate verify "$crt" --roots "$ROOT" >/dev/null 2>&1 || continue

    key="${crt%.crt}.key"
    # Renew only if less than 1/3 of the 14 days (112h) remains
    step ca renew --force --expires-in 112h "$crt" "$key" \
      && echo "[renew] checked $crt" \
      || echo "[renew] FAILED for $crt"
  done
  sleep 3600                                      # check again in one hour
done
