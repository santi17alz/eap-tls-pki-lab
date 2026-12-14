#!/usr/bin/env bash
# Enroll the RADIUS server with our CA
# Run ONCE by the admin, from the project root ./scripts/enroll-radius.sh
set -euo pipefail

NAME="radius.ibertex.lab"
# 1. Read the root fingerprint directily from the CA container
#	This is our trusted channel: docker exec not the network.

FP=$(docker compose exec -T ca step certificate fingerprint /home/step/certs/root_ca.crt)
echo "Root fingerprint: $FP"

# 2. Radius trusts the CA, but only one whose root matches that fingerprint
docker compose exec -T radius step ca bootstrap --ca-url https://ca:9000 --fingerprint "$FP" --force

# 3. The admin creates a ONE-TIME TOKEN for this one name.
#	The password is used inside the CA container and never reaches radius

TOKEN=$(docker compose exec -T ca step ca token "$NAME" --password-file /run/secrets/ca_password)

# 4. radius generates it's own key locally and redeems the token for a certificate.
docker compose exec -T radius step ca certificate "$NAME" /pki/radius.crt /pki/radius.key --token "$TOKEN" --force

#4b. Permissions for FreeRADIUS (which runs as the 'freerad' user):
#	- private key: readable only by freerad (600)
#	- certificates: public, readable by everyone (644)
#	- copy of the root cert out of step/ (that folder is root-only) so FreeRADIUS can check client certs
docker compose exec -T radius sh -c '
  cp /pki/step/certs/root_ca.crt /pki/ca.crt &&
  chown freerad:freerad /pki/radius.key /pki/radius.crt /pki/ca.crt &&
  chmod 600 /pki/radius.key &&
  chmod 644 /pki/radius.crt /pki/ca.crt
'

#5. Show what we got.
docker compose exec -T radius step certificate inspect /pki/radius.crt --short
