#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Run by init in the ksu domain during post-fs-data (see initrc/xaga-idle-guard.rc).
# Purpose: bind the patched wlan_drv_gen4m_6895.ko to /vendor_dlkm.
# Precondition: the driver has not been insmod'ed yet; init.wlan_drv.rc is triggered by
# vendor.connsys.driver.ready, and conninfra_loader starts about 10s after boot.

MODDIR=$(cd "${0%/*}/.." && pwd)
SRC="$MODDIR/files/wlan_drv_gen4m_6895.ko"
DST=/vendor_dlkm/lib/modules/wlan_drv_gen4m_6895.ko
STOCK_SHA=a9d06cd4df60f0cb940229a755c449baaf65268278128f27bf191b5b4fd0a53b
PATCHED_SHA=d7d0373a9cebf5befbc086290fbbf3ba176cc0e7b8a0519d2e767d4b8f2f7404
DEBUG_LOG=${DEBUG_LOG:-0}
LOG="$MODDIR/apply.log"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [wlan] $*" >> "$LOG"
}

dbg() {
    [ "$DEBUG_LOG" = "1" ] || return 0
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [wlan] $*" >> "$LOG"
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

if [ "$cur" != "$STOCK_SHA" ]; then
    log "unexpected target sha256: ${cur:-missing}; refuse to bind"
    exit 1
fi

[ -f "$SRC" ] || { log "missing source: $SRC"; exit 1; }

got=$(current_sha "$SRC")
[ "$got" = "$PATCHED_SHA" ] || { log "source checksum mismatch: $got"; exit 1; }

# The target context is u:object_r:vendor_file:s0; the source must match,
# otherwise init's module_load is denied by SELinux.
chcon u:object_r:vendor_file:s0 "$SRC" 2>/dev/null || { log "chcon failed"; exit 1; }

# Normally this runs before insmod; if already loaded, still bind for the next load but warn.
if lsmod 2>/dev/null | grep -q '^wlan_drv_gen4m_6895 '; then
    log "WARN: wlan_drv_gen4m_6895 already loaded before bind mount; current kernel still runs old code"
fi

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
