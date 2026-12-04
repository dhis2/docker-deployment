#!/bin/sh

set -o errexit

# File storage holds uploaded documents and images, so keep the copy private to its owner.
umask 077

rclone copy "$BACKUP_SOURCE_PATH" "/backups/file-storage-${BACKUP_TIMESTAMP}" --verbose --create-empty-src-dirs

echo 'File storage backup completed successfully'
