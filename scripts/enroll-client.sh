#!/usr/bin/env bash
# Enroll a client DEVICE with our CA.
# Usage (from the project root):  ./scripts/enroll-client.sh laptop1
set -euo pipefail

DEVICE="${1:?usage: $0 <device-name>   e.g. $0 laptop1}"
NAME="$DEVICE.ibertex.lab"

# 1. Root fingerprint, read directly from the CA (trusted channel: docker exec)
FP=$(docker compose exec -T ca step certificate fingerprint /home/step/certs/root_ca.crt)

# 2. The client trusts our CA, but only one whose root matches the fingerprint
docker compose exec -T client step ca bootstrap --ca-url https://ca:9000 --fingerprint "$FP" --force

# 3. Admin creates a one-time token for this ONE device name
TOKEN=$(docker compose exec -T ca step ca token "$NAME" --provisioner devices --password-file /run/secrets/ca_password)

# 4. The client generates its own key and redeems the token
docker compose exec -T client step ca certificate "$NAME" "/pki/$DEVICE.crt" "/pki/$DEVICE.key" --token "$TOKEN" --force

# 5. Copy the root cert where the supplicant config will look for it
docker compose exec -T client cp /pki/step/certs/root_ca.crt /pki/ca.crt

# 6. Show what we got
docker compose exec -T client step certificate inspect "/pki/$DEVICE.crt" --short
