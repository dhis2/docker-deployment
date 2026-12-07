#!/bin/sh

set -o errexit
set -o nounset

# Deletes backups in /backups that are older than BACKUP_KEEP_DAYS days.
#
# Age is read from the name, not from the file's modification time: rclone gives a file storage
# copy the modification time of the directory it copied, so a backup made today can look years old.
#
# Only names carrying a generated timestamp (YYYY-MM-DD_HH-MM-SS_UTC) are considered. A backup made
# with your own BACKUP_TIMESTAMP, such as before-44-upgrade, is a checkpoint you chose to keep and
# is never deleted here.

case "$BACKUP_KEEP_DAYS" in
  '' | *[!0-9]*)
    echo "Error: BACKUP_KEEP_DAYS must be a whole number of days, got '$BACKUP_KEEP_DAYS'"
    exit 1
    ;;
esac

CUTOFF=$(date -u -d "@$(($(date +%s) - BACKUP_KEEP_DAYS * 86400))" +%Y-%m-%d_%H-%M-%S)
echo "Deleting backups older than $BACKUP_KEEP_DAYS days (made before $CUTOFF UTC)"

for path in /backups/*; do
  [ -e "$path" ] || continue

  name=${path##*/}
  stamp=${name#file-storage-}
  stamp=${stamp%%_UTC*}

  case "$stamp" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]_[0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
    *)
      echo "Keeping $name (no generated timestamp in its name)"
      continue
      ;;
  esac

  # Timestamps in this form sort in date order, so the older of the two is the one sort puts first.
  oldest=$(printf '%s\n%s\n' "$stamp" "$CUTOFF" | sort | head -n 1)
  if [ "$stamp" != "$CUTOFF" ] && [ "$oldest" = "$stamp" ]; then
    echo "Deleting $name"
    rm -rf "$path"
  fi
done

echo 'Backup pruning completed successfully'
