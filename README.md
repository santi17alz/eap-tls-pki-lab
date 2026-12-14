# EAP-TLS PKI Lab: certificate-based network access with FreeRADIUS and step-ca

A containerized lab that replaces password-based 802.1X authentication with
certificates from a private PKI: and then tries to break it.

> **Status:** in progress. Phase 1 (password baseline) and most of Phase 2
> (PKI + EAP-TLS) are done and tested. Automatic certificate renewal,
> revocation, LDAP and the Wireshark comparison are next. See [Roadmap](#roadmap).

## Origin

This started as a team project for the Network Security module of my
M.S. in Cybersecurity (Universidad de Sevilla). This repository is my
independent rebuild of it, done step by step to understand every piece.
The scenario (a fictional company, *Ibertex Logística*) comes from the course.

## The problem

An attacker plugged a laptop into a free network jack and was on the network.
The company's existing defense was 802.1X with **EAP-TTLS/PAP**: a username and
password checked by a RADIUS server. Passwords can be guessed, phished, shared,
and typed into any device: and, as this lab shows, that setup also leaked
usernames in clear text and never verified the server.

**Goal:** only company devices holding a certificate issued by the company's own
CA get on the network, each placed in the right VLAN.

## Architecture

```
            labnet 10.10.0.0/24
 ┌──────────────┐   RADIUS (UDP 1812)   ┌──────────────┐
 │ client       │ ────────────────────► │ radius       │──► Accept + VLAN 20/30
 │ 10.10.0.10   │      EAP-TLS / TTLS   │ 10.10.0.2    │    or Reject
 │ eapol_test   │                       │ FreeRADIUS   │
 │ (laptop +    │                       │ 3.2          │
 │  switch)     │                       └──────┬───────┘
 └──────┬───────┘                              │ enrollment (HTTPS 9000)
        │        enrollment (HTTPS 9000)  ┌────▼─────────┐
        └────────────────────────────────►│ ca           │
                                          │ 10.10.0.3    │
                                          │ step-ca      │
                                          └──────────────┘
```

- **ca**: step-ca: root + intermediate CA. Private keys stay in a Docker volume.
- **radius**: FreeRADIUS with its own certificate from the CA.
- **client**: `eapol_test` plays both the device (supplicant) and the switch
  (authenticator), so the lab runs on one machine with no network hardware.

## What is tested

| Test | Expected | Result |
|---|---|---|
| EAP-TTLS/PAP user1 / user2 (Phase 1 baseline) | Accept, VLAN 20 / 30 | ✅ |
| EAP-TLS laptop1 / laptop2 | Accept, VLAN 20 / 30 | ✅ |
| Self-signed "rogue" device certificate | Rejected by server (chain) | ✅ |
| Client expects a different server name | Refused by client (`domain_match`) | ✅ |
| laptop2's certificate claiming to be laptop1 | Rejected (`check_cert_cn`) | ✅ |
| Valid certificate, device not authorized | Rejected (default deny) | ✅ |
| Expired server certificate | Refused by client | ✅ [evidence](evidence/expired-server-cert.txt) |

## Key design decisions

- **Mutual authentication.** The client verifies the server (our root CA +
  exact server name); the server verifies the client (chain to our root).
- **Keys never leave their owner.** Each device generates its own key pair and
  sends a CSR; only the certificate comes back.
- **One-time tokens for enrollment.** The CA password never leaves the CA
  container; devices get a single-use, single-name, short-lived token.
- **VLAN from the verified certificate**, never from the identity the client
  types: and the typed identity must match the certificate.
- **Authentication ≠ authorization.** A valid certificate alone grants nothing;
  the device must also be listed in `radius/device-vlans`.
- **Least privilege.** FreeRADIUS runs as `freerad`; its private key is
  readable only by that user (mode 600).
- **Minimal configuration.** Only the EAP methods and server sections this lab
  uses: less configuration, less attack surface.

## Findings so far

1. **The original password setup sent the username in clear text** in every
   RADIUS packet (see `captures/ttls-pap-user1.pcap`).
2. **The original client never verified the server certificate**: the
   supplicant logged `err=20 … ca_cert_verify=0` and continued anyway, so a fake
   RADIUS server could have collected passwords.
3. **The original lab made the server's private key world-readable**
   (`chmod 644`); this rebuild uses dedicated ownership and mode 600.
4. **step-ca's default certificates allow both server and client use (EKU)**,
   so the server-name check is the defense that actually stops a stolen device
   certificate from impersonating the RADIUS server.
5. **Short-lived certificates fail closed.** Without renewal, every certificate
   expired after 24 hours and all EAP-TLS access stopped.

## How to run

Requirements: Docker with Compose.

```bash
cp ca/password.txt.example ca/password.txt     # then set your own value
docker compose up -d --build
./scripts/enroll-radius.sh
./scripts/enroll-client.sh laptop1
./scripts/enroll-client.sh laptop2
docker compose restart radius
docker compose exec client eapol_test -c tls-laptop1.conf -a 10.10.0.2 -s secret7 -r0
```

> **Known limitation (being fixed next):** on a fresh clone FreeRADIUS cannot
> start until it has a certificate, but the enrollment script needs its
> container running. Certificates also last 24 hours and are not renewed
> automatically yet: re-run the enrollment scripts after they expire.

## ⚠️ Lab-only credentials

`expertoseg1`, `expertoseg2`, `secret7` and `testing123` in `radius/` are
**deliberate test values** for the Phase 1 baseline. Never reuse them.

## Repository layout

```
docker-compose.yml   three containers, network, volumes
ca/                  CA password (example only; the real file is git-ignored)
radius/              FreeRADIUS config: EAP, outer server, VLAN-by-certificate
client/              supplicant configs: valid devices and attack tests
scripts/             admin enrollment scripts (one-time token flow)
captures/, evidence/ packet captures and test output used as evidence
```

## Roadmap

- [ ] Automatic certificate renewal + FreeRADIUS reload
- [ ] Bootstrap on a fresh clone without manual steps
- [ ] Revoked-certificate test
- [ ] Wireshark comparison: EAP-TTLS/PAP vs EAP-TLS (TLS 1.2 vs 1.3)
- [ ] LDAP groups → VLAN, and MAB for devices without certificates
- [ ] Hardening: network segmentation, client-only EKU, CA root offline
- [ ] Automated tests in GitHub Actions

## Tools

FreeRADIUS 3.2 · step-ca 0.30.2 · wpa_supplicant `eapol_test` · Docker Compose ·
Wireshark/tshark
