#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Run by init in the ksu domain during post-fs-data (see initrc/xaga-idle-guard.rc).
# Purpose: bind the patched libpowerhal.so to /vendor; no partition writes, reboot restores stock.

MODDIR=$(cd "${0%/*}/.." && pwd)
SRC="$MODDIR/system/vendor/lib64/libpowerhal.so"
DST=/vendor/lib64/libpowerhal.so
PATCHED_SHA=c8b95090d514859a22e02110e2c1b26053ed0fd21db78ff8304d6d474ffa8b29
DEBUG_LOG=${DEBUG_LOG:-0}
LOG="$MODDIR/apply.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [powerhal] $*" >> "$LOG"
}

dbg() {
    [ "$DEBUG_LOG" = "1" ] || return 0
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [powerhal] $*" >> "$LOG"
}

current_sha() {
    sha256sum "$1" 2>/dev/null | awk '{print $1}'
}

cur=$(current_sha "$DST")

if [ "$1" = "--check" ]; then
    if [ "$cur" = "$PATCHED_SHA" ]; then
        echo "patched"
        exit 0
    fi
    echo "not patched: ${cur:-missing}"
    exit 1
fi

if [ "$cur" = "$PATCHED_SHA" ]; then
    dbg "already patched, skip"
    exit 0
fi

[ -f "$SRC" ] || { log "missing source: $SRC"; exit 1; }

got=$(current_sha "$SRC")
[ "$got" = "$PATCHED_SHA" ] || { log "source checksum mismatch: $got"; exit 1; }

# The target SELinux label is vendor_file; the source must match or the HAL cannot open it.
chcon u:object_r:vendor_file:s0 "$SRC" 2>/dev/null || { log "chcon failed"; exit 1; }

mount --bind "$SRC" "$DST"
rc=$?

if [ "$rc" -ne 0 ]; then
    log "bind failed, rc=$rc"
    exit 1
fi

now=$(current_sha "$DST")
if [ "$now" = "$PATCHED_SHA" ]; then
    dbg "bind ok"
    exit 0
fi

log "bind ok but checksum unexpected: $now"
exit 1
