#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Module uninstall: bind mounts exist only for the current boot.
# Remove the module directory and reboot; /vendor and /vendor_dlkm return to stock.

MODDIR=${0%/*}
[ -f "$MODDIR/config.sh" ] && . "$MODDIR/config.sh"
if [ "$DEBUG_LOG" = "1" ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] module removed, reboot to restore stock libpowerhal.so and wlan_drv_gen4m_6895.ko" >> "$MODDIR/apply.log" 2>/dev/null
fi
exit 0
