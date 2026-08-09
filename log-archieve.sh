#!/bin/bash
# log-archive – compress a given log directory and store the archive with a timestamp.
# Usage: log-archive <log-directory>

set -euo pipefail

ARCHIVE_ROOT=${LOG_ARCHIVE_ROOT:-$HOME/log-archives}
LOG_FILE=$ARCHIVE_ROOT/archive_history.log

# ----- Helpers -----
die(){
	echo "ERROR: $*" >&2
	exit 1
}

# ----- Argument Validation -----
if [[ $# -ne 1 ]]; then
	echo "Usage: $0 <log-directory>"
    exit 1
fi

LOG_DIR="$1"

# Determine if target is a file or directory
if [[ ! -e "$LOG_DIR" ]]; then
    die "'$LOG_DIR' does not exist."
elif [[ ! -r "$LOG_DIR" ]]; then
    die "'$LOG_DIR' is not readable."
fi

# ----- Create Archive Destination -----
mkdir -p "$ARCHIVE_ROOT" || die "Could not create archive root '$ARCHIVE_ROOT'."


# ----- Generate Timestamp and Archive Name -----
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
ARCHIVE_NAME="log_archive_${TIMESTAMP}.tar.gz"
ARCHIVE_PATH="$ARCHIVE_ROOT/$ARCHIVE_NAME"

# ----- Compress the Logs -----
# Move to the parent of the log directory to preserve the directory structure
# while avoiding absolute paths in the tarball.
PARENT_DIR=$(dirname "$LOG_DIR")
ITEM_NAME=$(basename "$LOG_DIR")

echo "Archiving '$LOG_DIR' → '$ARCHIVE_PATH' ..."
tar -czf "$ARCHIVE_PATH" -C "$PARENT_DIR" "$ITEM_NAME" || die "Compression failed."

# ----- Log the Archive Operation -----
echo "[$(date '+%Y-%m-%d %H:%M:%S')] Archived $LOG_DIR → $ARCHIVE_PATH" >> "$LOG_FILE"

echo "Done. Archive: $ARCHIVE_PATH"
echo "History: $LOG_FILE"