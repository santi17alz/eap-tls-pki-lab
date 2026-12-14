# The "laptop + switch": eapol_test speaks EAP like wpa_supplicant (laptop)
# and wraps it in RADIUS like the switch would. radclient/radtest are here too.
FROM ubuntu:24.04

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      eapoltest freeradius-utils iputils-ping ca-certificates \
 && rm -rf /var/lib/apt/lists/*

COPY --from=smallstep/step-ca:0.30.2 /usr/local/bin/step /usr/local/bin/step

WORKDIR /lab
# Keep the container alive so we can "docker compose exec" into it
CMD ["sleep", "infinity"]

