#!/usr/bin/env bash
set -euo pipefail

# Lets container root write to host directories that are bind-mounted into containers.
#
# With Docker's user-namespace remapping, which the server baseline turns on, root inside a
# container is an unprivileged UID and GID on the host (100000, for example). A directory the
# operator created is then "other" to it and cannot be written. CAP_DAC_OVERRIDE does not help: a
# capability only applies to files whose owner is mapped into the container's user namespace.
#
# This gives each directory to the group container root maps to, and applies the given mode. The
# operator stays the owner. Without remapping container root is host root, which can write
# already, so only the mode is applied.
#
# The work is done by a container in the host's user namespace, so it needs no more than the
# Docker access `make` already has, and it works whoever owns the directory.
#
# Usage: DOCKER="sudo docker" grant-container-write.sh <mode> <dir>...
#   <mode> is a chmod mode, for example g+rwx or g+rwx,o-rwx

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <mode> <dir>..." >&2
  exit 1
fi

MODE="$1"
shift

read -r -a DOCKER_CMD <<<"${DOCKER:-docker}"
IMAGE="busybox:1.37.0"

# The first line of gid_map reads "<id inside> <id on the host> <length>".
# shellcheck disable=SC2016 # $2 is for awk, not for this shell
CONTAINER_ROOT_GID=$("${DOCKER_CMD[@]}" run --rm --network none "$IMAGE" awk 'NR == 1 { print $2 }' /proc/self/gid_map)

case "$CONTAINER_ROOT_GID" in
  '' | *[!0-9]*)
    echo "Error: could not read the group container root maps to (got '$CONTAINER_ROOT_GID')." >&2
    exit 1
    ;;
esac

COMMAND="chmod $MODE /target"
if [ "$CONTAINER_ROOT_GID" != "0" ]; then
  COMMAND="chgrp $CONTAINER_ROOT_GID /target && $COMMAND"
fi

for dir in "$@"; do
  if [ ! -d "$dir" ]; then
    echo "Error: '$dir' is not a directory." >&2
    exit 1
  fi

  "${DOCKER_CMD[@]}" run --rm \
    --userns host \
    --network none \
    --cap-drop ALL \
    --cap-add CHOWN \
    --cap-add FOWNER \
    --security-opt no-new-privileges:true \
    --volume "$(cd "$dir" && pwd):/target" \
    "$IMAGE" sh -c "$COMMAND"
done
