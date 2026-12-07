#!/bin/sh

set -eu

# Issues the TLS certificate Traefik serves for the *.internal hostnames, and the certificate
# authority (CA) that VPN clients install to trust it.
#
# Clients are asked to trust this CA, so it is built to be worth as little as possible to anyone
# else:
#
# - It can only sign names under .internal (a critical name constraint). A client that trusts it
#   will still reject a certificate it signed for any other name.
# - Its private key is created in /work, which is memory (tmpfs), and exists only while this script
#   runs. Nobody can use the CA to sign anything else afterwards, not even with root on the server.
#
# The price is that the server certificate cannot be renewed under the same CA. When it nears its
# end date, `make rotate-vpn-ca` issues a new CA and certificate, and every client installs the new
# rootCA.pem.
#
# Runs on every `make start-vpn` and does nothing when the certificates are already there.

CERT_DIR=/certs
WORK_DIR=/work
DAYS="${INTERNAL_CERT_DAYS:-825}"
ROTATE="${ROTATE:-no}"

case "$DAYS" in
  '' | *[!0-9]*)
    echo "Error: INTERNAL_CERT_DAYS must be a whole number of days, got '$DAYS'"
    exit 1
    ;;
esac

end_date() {
  openssl x509 -in "$1" -noout -enddate | cut -d= -f2
}

if [ "$ROTATE" != "yes" ] && [ -f "$CERT_DIR/internal.crt" ] && [ -f "$CERT_DIR/internal.key" ] && [ -f "$CERT_DIR/rootCA.pem" ]; then
  echo "Internal certificate already issued, valid until $(end_date "$CERT_DIR/internal.crt")."

  if ! openssl x509 -in "$CERT_DIR/rootCA.pem" -noout -ext nameConstraints 2>/dev/null | grep -q 'DNS:internal'; then
    echo "WARNING: this CA was issued by an earlier version of this stack. It is not limited to"
    echo "  .internal names, and its private key may have been left on this server. Run"
    echo "  'make rotate-vpn-ca', install the new rootCA.pem on every client, and remove the old"
    echo "  CA from their trust stores."
  fi

  if ! openssl x509 -in "$CERT_DIR/internal.crt" -noout -checkend 2592000 >/dev/null; then
    echo "WARNING: the internal certificate expires within 30 days. Run 'make rotate-vpn-ca' and"
    echo "  install the new rootCA.pem on every client."
  fi

  exit 0
fi

# Private keys are written with no access for group or others.
umask 077

cat >"$WORK_DIR/ca.cnf" <<'EOF'
[req]
distinguished_name = dn
x509_extensions = ca_ext
prompt = no

[dn]
O = DHIS2 Docker deployment
CN = DHIS2 internal CA

[ca_ext]
basicConstraints = critical, CA:TRUE, pathlen:0
keyUsage = critical, keyCertSign, cRLSign
nameConstraints = critical, permitted;DNS:internal
subjectKeyIdentifier = hash
EOF

cat >"$WORK_DIR/server.cnf" <<'EOF'
[req]
distinguished_name = dn
prompt = no

[dn]
O = DHIS2 Docker deployment
CN = grafana.internal

[server_ext]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature
extendedKeyUsage = serverAuth
subjectAltName = DNS:grafana.internal, DNS:*.glowroot.internal
authorityKeyIdentifier = keyid
EOF

# The CA outlives the server certificate by a day, so the certificate never outlasts its issuer.
openssl ecparam -name prime256v1 -genkey -noout -out "$WORK_DIR/ca.key"
openssl req -x509 -new -sha256 -key "$WORK_DIR/ca.key" -days "$((DAYS + 1))" \
  -config "$WORK_DIR/ca.cnf" -out "$WORK_DIR/rootCA.pem"

openssl ecparam -name prime256v1 -genkey -noout -out "$WORK_DIR/internal.key"
openssl req -new -key "$WORK_DIR/internal.key" -config "$WORK_DIR/server.cnf" -out "$WORK_DIR/internal.csr"
openssl x509 -req -sha256 -in "$WORK_DIR/internal.csr" -days "$DAYS" \
  -CA "$WORK_DIR/rootCA.pem" -CAkey "$WORK_DIR/ca.key" -set_serial "0x$(openssl rand -hex 16)" \
  -extfile "$WORK_DIR/server.cnf" -extensions server_ext -out "$WORK_DIR/internal.crt"

# The CA key has done its only job.
rm -f "$WORK_DIR/ca.key"

openssl verify -CAfile "$WORK_DIR/rootCA.pem" "$WORK_DIR/internal.crt" >/dev/null

# Traefik runs as nobody and reads the key through its group; nobody else can.
cp "$WORK_DIR/internal.key" "$CERT_DIR/internal.key"
chmod 640 "$CERT_DIR/internal.key"
chown nobody:nobody "$CERT_DIR/internal.key"

cp "$WORK_DIR/internal.crt" "$CERT_DIR/internal.crt"
cp "$WORK_DIR/rootCA.pem" "$CERT_DIR/rootCA.pem"
chmod 644 "$CERT_DIR/internal.crt" "$CERT_DIR/rootCA.pem"

echo "Issued a new internal CA and certificate, valid until $(end_date "$CERT_DIR/internal.crt")."
echo "Run 'make get-vpn-ca' and install rootCA.pem on every VPN client."
