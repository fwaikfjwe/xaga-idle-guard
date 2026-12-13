#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Build a KernelSU / SukiSU installable zip.
# Output goes to dist/; keep only the newest KEEP builds.
set -eu

ROOT=$(cd "$(dirname "$0")" && pwd)
cd "$ROOT"

NAME=xaga-idle-guard
OUTDIR="$ROOT/dist"
KEEP=2
mkdir -p "$OUTDIR"
out="$OUTDIR/$NAME-$(date +%Y%m%d-%H%M).zip"
rm -f "$out"

chmod 0755 module/customize.sh module/service.sh module/uninstall.sh \
    module/bin/apply.sh module/bin/apply_powerhal.sh module/bin/apply_wlan.sh
chmod 0644 module/module.prop module/config.sh module/initrc/xaga-idle-guard.rc \
    module/system/vendor/lib64/libpowerhal.so module/files/wlan_drv_gen4m_6895.ko

cd module
zip -qr "$out" . -x '*.DS_Store' 'apply.log'
cd "$ROOT"

# Keep only the newest KEEP builds (newest first).
count=0
for f in $(ls -1t "$OUTDIR"/"$NAME"-*.zip 2>/dev/null); do
    count=$((count + 1))
    if [ "$count" -gt "$KEEP" ]; then
        rm -f "$f"
    fi
done

echo "built: $out"
echo "kept (max $KEEP):"
ls -1t "$OUTDIR"/"$NAME"-*.zip
shasum -a 256 "$out"
