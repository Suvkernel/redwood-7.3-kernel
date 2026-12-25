# Linux 7.3 for redwood (SM7325)

Kernel source for the Redmi Note 12 Pro 5G / POCO X5 Pro 5G (`redwood`,
Snapdragon 778G, SM7325 "yupik"). It moves the Qualcomm lahaina/yupik
platform of the redwood 6.18 kernel onto Android Common Kernel 7.3.

| | |
|---|---|
| Version | Suvkernel 5.0 Stable, Linux 7.3.6 (`7.3.6-android18-Suvkernel`), build #93 |
| Base | ACK `android18-7.3`, with `android18-7.3-lts` (Linux 7.3.6, up to eeb97cbfb69f) merged in, plus selected fixes from Linux 7.3.7 to 7.3.11 |
| Platform | Qualcomm common kernel delta and soc-repo drivers, from 6.18 |
| Layout | GKI: generic code built in, SoC and board drivers as modules |
| Config | `gki_defconfig` + `vendor/redwood.config`, + `vendor/redwood-ksu.config` for root |
| Root | Two builds: `noroot`, and `ksu` with KowSU (KOWX712/KernelSU df4de3f2) built in and SUSFS v2.4.0 as a module |
| Toolchain | Android Clang 22.0.2 (r596125), Rust 1.88.0, bindgen 0.72.1 |
| Tested on | PixelOS 17.2 (QPR2) |

Build #93 is the current stable release of the 7.3 kernel. The 6.18 kernel
has been in use for longer and is still maintained:
[redwood-6.18-kernel](https://github.com/Suvkernel/redwood-6.18-kernel).

## Repositories

| Repository | Contents |
|---|---|
| **redwood-7.3-kernel** (this one) | The kernel |
| [redwood-7.3-modules](https://github.com/Suvkernel/redwood-7.3-modules) | Vendor and out-of-tree modules and their build scripts |
| [redwood-7.3-devicetrees](https://github.com/Suvkernel/redwood-7.3-devicetrees) | The SoC and redwood devicetrees (dtb and dtbo) and the port status |
| [device_xiaomi_redwood-kernel-7.3](https://github.com/Suvkernel/device_xiaomi_redwood-kernel-7.3) | Prebuilt Image, modules, dtb and dtbo for ROM builds: `main` is the `ksu` build, `noroot` the build without root |

## Changes on top of ACK

Platform
- The redwood 6.18 platform: Qualcomm's common kernel changes, the soc-repo drivers and `vendor/redwood.config`
- Core Qualcomm drivers (remoteproc, glink, smp2p, qmi, rpmh, clocks, SMMU, cpufreq) merged against their 7.3 versions
- 7.3 boot fixes for yupik: 32-bit EL0 kept for the boringssl self test, and the shared GPIO scan disabled for the panel reset line
- IOVA allocation in the fast SMMU and PCIe code fixed for the 7.x `bitmap_find_next_zero_area()`
- qrtr: the 7.3 `af_qrtr.c` with the `vendor_qrtr` port check, so the modem receives the HELLO and both SIMs register
- The Qualcomm USB audio offload service, adapted to 7.3, so calls work through USB-C headsets

Root
- Optional: the default build has none, `ROOT=1` builds the `ksu` variant
- KowSU (KOWX712/KernelSU df4de3f2), built in
- The su redirect reads the first syscall argument from `orig_x0`, as arm64 7.3 passes it (tiann/KernelSU#3983)
- SUSFS v2.4.0 (`susfs_guard_lkm.ko`), loaded by ksud at post-fs-data, using the kernel's kallsyms tables

Android
- NetBpfLoad is given a 7.2 release from `newuname()`, so the QPR2 Tethering APEX loads its netd programs. To be removed once the ROM supports 7.3
- Rust enabled for ashmem and the Rust Binder driver
- BTF included
- No callers left on the system workqueues 7.x deprecates

Scheduling
- WALT disabled: EAS with schedutil, the CASS module and the TEO cpuidle governor
- PELT with a 16 ms half-life, separate schedutil up and down rate limits, and the iowait boost off by default
- BORE 7.0.4 by Masahito Suzuki, from build 70: short interactive tasks run ahead of long running ones. `kernel.sched_bore` controls it at runtime

Memory and network
- zram from the 7.4 development tree, by Sergey Senozhatsky: reads no longer wait for a compression stream
- MGLRU, swap and EEVDF changes picked from 7.4
- BBRv3 as the default TCP congestion control, with BBR still built in

HyperOS
- `mi_disp`, `millet`, `metis`, `migt` and `low_lat_mem` are shipped separately and installed only on HyperOS

`git log --author=suvojeet` lists the redwood commits.

## Building

`build.sh` builds the kernel, the vendor modules, `dtbo.img` and a
flashable zip on any x86_64 Linux machine, with a pinned
toolchain it downloads itself.

```sh
git clone --depth=1 https://github.com/Suvkernel/redwood-7.3-kernel
cd redwood-7.3-kernel
./build.sh            # noroot
ROOT=1 ./build.sh     # ksu: KowSU and SUSFS
```

Output goes to `../redwood-73-build/dist`. See [BUILDING.md](BUILDING.md)
for requirements, steps and options.

## Installing

Flash the zip from a rooted system on a ROM that uses the 6.18 or 7.3
kernel, then reboot. It installs the kernel, `dtbo`, the modules and, in
the `ksu` build, the SUSFS loader, and removes the 6.18 KernelSU LKM. The
`noroot` build has no root, so flash the next kernel from recovery. User data is not
modified. To return to 6.18, flash a 6.18 Suvkernel zip the same way.

## Updating

`main` follows `android18-7.3` and `android18-7.3-lts` from
`https://android.googlesource.com/kernel/common`. Each new sublevel changes
the module vermagic, so the in-tree and vendor modules must be rebuilt
with the Image.

## Status

Tracked in
[redwood-7.3-devicetrees](https://github.com/Suvkernel/redwood-7.3-devicetrees#status).

- Working: boot, display, GPU, touch with double tap to wake, Wi-Fi, both SIMs with 5G, calls, speaker, earpiece, 3.5 mm and USB-C headphones (including calls through USB audio offload), camera, Bluetooth, fingerprint, sensors, charging, root
- Not yet verified on 7.3: deep sleep over long idle periods

## Credits

- Google, for the Android Common Kernel
- Qualcomm (CodeLinaro), for the lahaina/yupik platform
- KowSU and SUSFS
- The Linux kernel community

The ACK contribution guide is in [README.ACK.md](README.ACK.md).

## License

GPL-2.0, like the Linux kernel. See [COPYING](COPYING).

Ported and maintained by Suvojeet Sengupta.
