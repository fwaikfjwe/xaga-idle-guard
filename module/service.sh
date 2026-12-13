#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# late_start: read-only verification and logging; do not restart services or rmmod.
MODDIR=${0%/*}
. "$MODDIR/config.sh"
LOG="$MODDIR/apply.log"
POWERHAL_PATCHED=c8b95090d514859a22e02110e2c1b26053ed0fd21db78ff8304d6d474ffa8b29
WLAN_PATCHED=d7d0373a9cebf5befbc086290fbbf3ba176cc0e7b8a0519d2e767d4b8f2f7404

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [service] $*" >> "$LOG"
}

dbg() {
    [ "$DEBUG_LOG" = "1" ] || return 0
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [service] $*" >> "$LOG"
}

powerhal_pid() {
    p=$(getprop init.svc_debug_pid.power-hal-1-0 2>/dev/null)
    [ -n "$p" ] || p=$(pidof vendor.mediatek.hardware.mtkpower@1.0-service 2>/dev/null | awk '{print $1}')
    echo "$p"
}

wlan_loaded() {
    lsmod 2>/dev/null | grep -q '^wlan_drv_gen4m_6895 '
}

# late_start may run before power-hal / WLAN are ready; wait up to 20s, read-only.
i=0
while [ "$i" -lt 20 ]; do
    pid=$(powerhal_pid)
    if [ -n "$pid" ] && wlan_loaded; then
        break
    fi
    sleep 1
    i=$((i + 1))
done

if [ "$ENABLE_POWERHAL" = "1" ]; then
    pid=$(powerhal_pid)
    if [ -z "$pid" ]; then
        log "powerhal: power-hal-1-0 not running after wait"
    else
        seen=$(sha256sum "/proc/$pid/root/vendor/lib64/libpowerhal.so" 2>/dev/null | awk '{print $1}')
        if [ "$seen" = "$POWERHAL_PATCHED" ]; then
            dbg "powerhal: HAL sees patched lib (pid $pid)"
        else
            log "powerhal: HAL still sees ${seen:-unknown} (pid $pid)"
        fi
    fi
fi

if [ "$ENABLE_WLAN" = "1" ]; then
    seen=$(sha256sum /vendor_dlkm/lib/modules/wlan_drv_gen4m_6895.ko 2>/dev/null | awk '{print $1}')
    if [ "$seen" = "$WLAN_PATCHED" ]; then
        dbg "wlan: target file sees patched ko"
    else
        log "wlan: target file sees ${seen:-unknown}"
    fi

    if wlan_loaded; then
        dbg "wlan: module loaded"
    else
        log "wlan: module not loaded after wait"
    fi

    first=$(dmesg -T 2>/dev/null | grep -m1 -i 'wlan_drv_gen4m_6895')
    [ -n "$first" ] && dbg "wlan dmesg: $first"
fi

exit 0
