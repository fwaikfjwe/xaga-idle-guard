#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Single entry point: started by initrc/xaga-idle-guard.rc during post-fs-data.
# Each sub-script fails independently so one failure does not block the other.

MODDIR=$(cd "${0%/*}/.." && pwd)
. "$MODDIR/config.sh"
export DEBUG_LOG
LOG="$MODDIR/apply.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [apply] $*" >> "$LOG"
}

dbg() {
    [ "$DEBUG_LOG" = "1" ] || return 0
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [apply] $*" >> "$LOG"
}

dbg "start (powerhal=$ENABLE_POWERHAL wlan=$ENABLE_WLAN)"
rc=0

if [ "$ENABLE_POWERHAL" = "1" ]; then
    "$MODDIR/bin/apply_powerhal.sh"
    r=$?
    [ "$r" -eq 0 ] || { log "powerhal failed rc=$r"; rc=1; }
fi

if [ "$ENABLE_WLAN" = "1" ]; then
    "$MODDIR/bin/apply_wlan.sh"
    r=$?
    [ "$r" -eq 0 ] || { log "wlan failed rc=$r"; rc=1; }
fi

log "done rc=$rc"
exit "$rc"
