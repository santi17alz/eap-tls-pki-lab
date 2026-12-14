# T1 · Network authentication with certificates (EAP-TLS)

Ibertex Logística case, Network Security module.

## Deploy (one command)

```bash
docker compose up -d --build
```

Stop: `docker compose down`

## Containers

| Container | IP | Role |
|---|---|---|
| `radius` | 10.10.0.2 | FreeRADIUS 3.2 (authentication server) |
| `client` | 10.10.0.10 | `eapol_test` (supplicant + simulated switch), `radtest`, `radclient` |

## Quick test

```bash
docker compose exec client eapol_test -c ttls-pap-user1.conf -a 10.10.0.2 -s secret7 -r0
```

## Labs

- [Lab 1: P6 baseline (EAP-TTLS/PAP) in Docker](LAB1.md)
