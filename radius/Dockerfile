# FreeRADIUS 3.2 on Ubuntu 24.04 (same Debian-style layout as the Kali lab:
# everything lives in /etc/freeradius/3.0)

FROM ubuntu:24.04

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      freeradius freeradius-utils freeradius-ldap ssl-cert tcpdump openssl ca-certificates curl  \
 && rm -rf /var/lib/apt/lists/*

COPY --from=smallstep/step-ca:0.30.2 /usr/local/bin/step /usr/local/bin/step

# P6 step: let FreeRADIUS read the default ("snakeoil") server certificate
RUN chmod +x /etc/ssl/private && chmod 644 /etc/ssl/private/*

# P6 step: in inner-tunnel's post-auth, change "if (0)" to "if (1)" so the
# VLAN decided INSIDE the TTLS tunnel is copied to the OUTER reply.
RUN sed -i 's/^\tif (0) {/\tif (1) {/' /etc/freeradius/3.0/sites-available/inner-tunnel \
 && grep -n "if (1) {" /etc/freeradius/3.0/sites-available/inner-tunnel

EXPOSE 1812/udp 1813/udp
# -X = debug mode in the foreground (same as "freeradius -X" in P6)
CMD ["freeradius", "-X"]
