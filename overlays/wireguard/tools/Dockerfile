# Tools for the VPN stack: openssl issues the *.internal certificates, socat forwards the tunnel to
# Traefik. Both come from Alpine's main repository, which Alpine supports for the life of the
# release, so nothing is downloaded from a third party.
FROM alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf

RUN apk add --no-cache openssl socat
