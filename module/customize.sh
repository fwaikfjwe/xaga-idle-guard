#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Sourced by the ksud installer (not executed), so use $MODPATH instead of $0.
# Only supports the current xaga / MT6895 vendor: PowerHAL and WLAN ko hashes are pinned.

STOCK_POWERHAL_SHA=f1daeb31c81cd56d32e9c70c940c9232bba23929ccbcd5cf18d9c16cdffde209
PATCHED_POWERHAL_SHA=c8b95090d514859a22e02110e2c1b26053ed0fd21db78ff8304d6d474ffa8b29
STOCK_WLAN_SHA=a9d06cd4df60f0cb940229a755c449baaf65268278128f27bf191b5b4fd0a53b
PATCHED_WLAN_SHA=d7d0373a9cebf5befbc086290fbbf3ba176cc0e7b8a0519d2e767d4b8f2f7404
LEGACY_WLAN_SHA="aa0f637afd83c313cbc5bdf3466d053bc01b4351fba20a2c88f4174bd58c0c41 9091e08e4b2bd38e4306c89abd15b3ea182e5131696e18cd71d13071b2eb96b6"
POWERHAL=/vendor/lib64/libpowerhal.so
WLAN=/vendor_dlkm/lib/modules/wlan_drv_gen4m_6895.ko

ui_print "- Xaga Idle Guard v1.0.0"
ui_print "- Target: PowerHAL + RRM Beacon capability removal"

[ "$(getprop ro.product.device)" = "xaga" ] || abort "! unsupported device; xaga only"

# Another copy of this module, or the standalone PowerHAL module, binds the same files on boot.
for f in /data/adb/modules/*/module.prop; do
    [ -f "$f" ] || continue
    dir=${f%/module.prop}
    id=${dir##*/}
    if [ "$id" = "xaga-idle-guard" ]; then
        continue
    fi
    grep -qE '^name=Xaga Idle Guard' "$f" || continue
    if [ -f "$dir/remove" ]; then
        ui_print "- $id marked for removal; it disappears after reboot"
    else
        abort "! $id is installed and touches the same files; uninstall it and reboot first"
    fi
done

check_target() {
    target=$1
    stock=$2
    patched=$3
    label=$4
    legacy=$5
    [ -f "$target" ] || abort "! missing $label: $target"
    cur=$(sha256sum "$target" 2>/dev/null | awk '{print $1}')
    ok=0
    [ "$cur" = "$stock" ] && ok=1
    [ "$cur" = "$patched" ] && ok=1
    for h in $legacy; do [ "$cur" = "$h" ] && ok=1; done
    if [ "$ok" = "1" ]; then
        ui_print "- $label: $cur"
    else
        abort "! unknown $label (sha256=$cur); this module only supports the current xaga vendor"
    fi
}

check_file() {
    file=$1
    want=$2
    label=$3
    got=$(sha256sum "$file" 2>/dev/null | awk '{print $1}')
    [ "$got" = "$want" ] || abort "! packaged $label checksum mismatch ($got); rebuild the zip"
}

check_target "$POWERHAL" "$STOCK_POWERHAL_SHA" "$PATCHED_POWERHAL_SHA" "libpowerhal.so"
check_target "$WLAN" "$STOCK_WLAN_SHA" "$PATCHED_WLAN_SHA" "wlan_drv_gen4m_6895.ko" "$LEGACY_WLAN_SHA"
check_file "$MODPATH/system/vendor/lib64/libpowerhal.so" "$PATCHED_POWERHAL_SHA" "libpowerhal.so"
check_file "$MODPATH/files/wlan_drv_gen4m_6895.ko" "$PATCHED_WLAN_SHA" "wlan_drv_gen4m_6895.ko"

set_perm "$MODPATH/bin/apply.sh" 0 0 0755
set_perm "$MODPATH/bin/apply_powerhal.sh" 0 0 0755
set_perm "$MODPATH/bin/apply_wlan.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/config.sh" 0 0 0644
set_perm "$MODPATH/module.prop" 0 0 0644
set_perm "$MODPATH/initrc/xaga-idle-guard.rc" 0 0 0644
set_perm "$MODPATH/system/vendor/lib64/libpowerhal.so" 0 0 0644
set_perm "$MODPATH/files/wlan_drv_gen4m_6895.ko" 0 0 0644

# initrc injection takes effect only on the next init parse; refresh once for hot install.
KSUD=/data/adb/ksu/bin/ksud
[ -x "$KSUD" ] || KSUD=/data/adb/ksud
[ -x "$KSUD" ] && "$KSUD" initrc refresh >/dev/null 2>&1

ui_print "- installed; reboot to activate"
ui_print "- log: /data/adb/modules/xaga-idle-guard/apply.log (key lines; DEBUG_LOG=1 for verbose)"
ui_print "- rollback: disable/uninstall this module in SukiSU and reboot"
