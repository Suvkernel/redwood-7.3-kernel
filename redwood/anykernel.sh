### AnyKernel3 Ramdisk Mod Script
## Suvkernel @SUVVER@ (@KVER@) for redwood, for ROMs on the 6.18 or 7.3 kernel
## build.sh fills in @SUVVER@, @BUILD@, @KREL@, @KVER@ and @DATE@

### AnyKernel setup
properties() { '
kernel.string=Suvkernel @SUVVER@ (@KREL@ #@BUILD@) for redwood (6.18/7.3 ROMs) @DATE@
do.devicecheck=1
do.modules=0
do.systemless=0
do.cleanup=1
do.cleanuponabort=0
device.name1=redwood
device.name2=redwoodin
supported.versions=
supported.patchlevels=
'; }

BLOCK=boot;
IS_SLOT_DEVICE=1;
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;
NO_BLOCK_DISPLAY=1;

. tools/ak3-core.sh;

REL=@KREL@;

ui_print " " "Suvkernel @SUVVER@ (@KREL@, build #@BUILD@)" "for redwood, @DATE@" " ";
ui_print "- Reading the current boot image";
dump_boot;

# The 7.3 kernel uses the same vendor_boot (dtb, vendor ramdisk) as 6.18
if ! grep -aqE "Linux version (6\.18|7\.3)\." $SPLITIMG/kernel 2>/dev/null; then
  abort "! This ROM is not on the 6.18 or 7.3 kernel. Flash a 6.18 ROM first.";
fi;

# KernelSU in LKM mode puts its ksuinit in the ramdisk as /init, which loads
# /kernelsu.ko and then runs /init.real. That module is built for the
# android17-6.18 KMI: its task_struct offsets are wrong on 7.3 and loading it
# bootloops. Put the real init back and drop the module. This kernel has
# KowSU built in, so root stays (use the KowSU manager).
KSU_REMOVED=0;
if [ -f $RAMDISK/kernelsu.ko ] && [ -f $RAMDISK/init.real ]; then
  ui_print "- Removing KernelSU (LKM, built for 6.18) from the boot ramdisk";
  mv -f $RAMDISK/init.real $RAMDISK/init;
  rm -f $RAMDISK/kernelsu.ko $RAMDISK/ksu_config;
  KSU_REMOVED=1;
fi;

# magiskboot takes an FDT-looking blob inside the Image for an appended dtb
# and would append it again after the new kernel; the dtb is in vendor_boot.
rm -f $SPLITIMG/kernel_dtb;

# HyperOS needs mi_disp, millet, metis/migt and low_lat_mem on top. Only add
# them when the ROM is HyperOS: its boot ramdisk already loads mi_disp, or its
# system says so. AOSP ROMs get the same ramdisk as without them.
HYPEROS=;
for f in $RAMDISK/lib/modules/*/modules.load; do
  grep -qx 'mi_disp.ko' "$f" 2>/dev/null && HYPEROS=1;
done;
for f in /system/build.prop /system_root/system/build.prop /system/system/build.prop /product/etc/build.prop /system_ext/etc/build.prop; do
  grep -q '^ro.mi.os.version.name=' "$f" 2>/dev/null && HYPEROS=1;
done;

if [ "$HYPEROS" ]; then
  ui_print "- ROM: HyperOS";
else
  ui_print "- ROM: AOSP";
fi;

# Every Suvkernel version used to leave its module folder behind, about 70 MB
# each in the ramdisk, until the boot partition would run out of space. Only
# the running kernel's folder is used, so drop the older Suvkernel ones. The
# ROM's own folders are left alone. This runs after the HyperOS check, which
# reads them.
for d in $RAMDISK/lib/modules/*-Suvkernel; do
  [ -d "$d" ] || continue;
  [ "${d##*/}" = "$REL" ] && continue;
  ui_print "- Removing old modules: ${d##*/}";
  rm -rf "$d";
done;

ui_print "- Installing $REL modules into the boot ramdisk";
rm -rf $RAMDISK/lib/modules/$REL;
mkdir -p $RAMDISK/lib/modules/$REL;
cp -f $AKHOME/modules73/* $RAMDISK/lib/modules/$REL/;
if [ "$HYPEROS" ]; then
  ui_print "- HyperOS: adding its modules";
  for m in $(cat $AKHOME/modules73-hyperos/modules.load); do
    cp -f $AKHOME/modules73-hyperos/$m $RAMDISK/lib/modules/$REL/;
    echo $m >> $RAMDISK/lib/modules/$REL/modules.load;
  done;
  for f in modules.dep modules.alias modules.softdep; do
    cp -f $AKHOME/modules73-hyperos/$f $RAMDISK/lib/modules/$REL/;
  done;
fi;
chmod 755 $RAMDISK/lib $RAMDISK/lib/modules $RAMDISK/lib/modules/$REL;
chmod 644 $RAMDISK/lib/modules/$REL/*;

ui_print "- Writing the kernel to boot";
repack_ramdisk;
flash_boot;

ui_print "- Writing dtbo";
flash_generic dtbo;

# Earlier ksu builds installed a SUSFS loader in /data/adb. This kernel has
# no SUSFS: remove the loader so it does not load the old module.
if [ -f /data/adb/post-fs-data.d/suvkernel-susfs.sh ] || [ -d /data/adb/suvkernel ]; then
  ui_print "- Removing the SUSFS loader of earlier builds";
  rm -f /data/adb/post-fs-data.d/suvkernel-susfs.sh;
  rm -rf /data/adb/suvkernel;
fi;

if [ $KSU_REMOVED = 1 ] && [ @ROOT@ = 1 ]; then
  ui_print " " "Done. The 6.18 KernelSU module was removed: KowSU is built in.";
elif [ $KSU_REMOVED = 1 ]; then
  ui_print " " "Done. The 6.18 KernelSU module was removed. This build has no root.";
else
  ui_print " " "Done.";
fi;
