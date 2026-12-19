#!/system/bin/sh
# Suvkernel: load the SUSFS v2.3.0 guard module built for this kernel.
#
# ksud only carries SUSFS modules for the GKI KMIs it knows, and
# android18-7.3 is not one of them, so its own autoload finds nothing.
# Load ours with ksud's loader instead: it resolves the module's unexported
# symbols through kallsyms, which the kernel's own insmod would refuse.
#
# The module only fits the kernel it was built with. Skip it on any other
# kernel, such as a 6.18 boot, rather than load a mismatched module.

D=/data/adb/suvkernel
KO=$D/susfs_guard_lkm.ko
LOG=$D/susfs.log

[ -f "$KO" ] || exit 0
[ "$(cat $D/susfs.krel 2>/dev/null)" = "$(uname -r)" ] || {
	echo "skip: built for $(cat $D/susfs.krel 2>/dev/null), running $(uname -r)" > "$LOG"
	exit 0
}
grep -q '^susfs_guard_lkm ' /proc/modules && exit 0

/data/adb/ksud insmod "$KO" > "$LOG" 2>&1
