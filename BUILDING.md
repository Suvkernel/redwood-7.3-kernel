# Building the redwood 7.3 kernel

`build.sh` builds everything that makes up this kernel on any x86_64 Linux
machine, from a clean clone:

- the kernel `Image` and the in-tree modules,
- the vendor modules from
  [redwood-7.3-modules](https://github.com/Suvkernel/redwood-7.3-modules),
- `dtbo.img` from
  [redwood-7.3-devicetrees](https://github.com/Suvkernel/redwood-7.3-devicetrees),
- the SUSFS module,
- a flashable AnyKernel3 zip with all of the above.

It downloads its own toolchain, pinned to the exact versions the published
kernel is built with, so nothing has to be installed system-wide apart from a
few common build packages.

## What you need

- x86_64 Linux (any distribution).
- About 25 GB of free disk: 4 GB toolchain, 15 GB build output.
- 8 GB of RAM or more. With less, lower `JOBS` (see below).
- These packages:

  ```sh
  # Debian / Ubuntu
  sudo apt install git make bc bison flex python3 perl rsync cpio curl zip unzip \
      build-essential kmod libssl-dev libelf-dev zlib1g-dev

  # Arch
  sudo pacman -S --needed git make bc bison flex python perl rsync cpio curl zip unzip \
      base-devel kmod openssl libelf zlib

  # Fedora
  sudo dnf install git make bc bison flex python3 perl rsync cpio curl zip unzip \
      gcc kmod openssl-devel elfutils-libelf-devel zlib-devel
  ```

`build.sh` checks for all of them first and tells you what is missing.

## Quick start

```sh
git clone --depth=1 https://github.com/Suvkernel/redwood-7.3-kernel
cd redwood-7.3-kernel
./build.sh
```

The first run downloads the toolchain and takes the longest. When it's done,
the output is in `../redwood-73-build/dist`:

| File | What it is |
|---|---|
| `Suvkernel-<version>-redwood-b<N>-<noroot\|ksu>-<date>.zip` | Flashable zip: kernel, all modules, dtbo, and with `ROOT=1` SUSFS |
| `Image` | The kernel |
| `dtbo.img` | redwood's board overlay |
| `modules/` | All 282 modules, stripped, with `modules.load` and the `depmod` files |
| `hyperos/` | The HyperOS-only modules |
| `susfs_guard_lkm.ko` | With `ROOT=1`: SUSFS v2.4.0, loaded by ksud at boot |

## Steps

`./build.sh` with no arguments runs every step in order. Each step can also
run on its own, for example to rebuild only the vendor modules after
changing one:

| Step | What it does |
|---|---|
| `tools` | Downloads the toolchain into `toolchain/`. Skips what is already there |
| `kernel` | Configures with `gki_defconfig` + `vendor/redwood.config` (+ `vendor/redwood-ksu.config` with `ROOT=1`), builds `Image` and the in-tree modules |
| `susfs` | With `ROOT=1`, builds the SUSFS module from `drivers/kernelsu/susfs` into `dist/susfs_guard_lkm.ko`. Skipped otherwise |
| `modules` | Clones redwood-7.3-modules (once), builds the vendor modules, collects all 282 into `dist/modules` |
| `dtbo` | Clones redwood-7.3-devicetrees (once), builds `dist/dtbo.img` |
| `zip` | Packs `Image`, `dtbo.img`, the modules and, with `ROOT=1`, SUSFS into the AnyKernel3 zip |
| `clean` | Deletes the build output. The toolchain and the cloned sources stay |

```sh
./build.sh kernel modules zip   # several steps, in this order
./build.sh clean                # start over without downloading again
```

`make` only rebuilds what changed, so running `./build.sh` again after an
edit is quick.

## Options

Set these as environment variables, for example
`JOBS=4 ./build.sh kernel`.

| Variable | Default | What it sets |
|---|---|---|
| `WORK` | `../redwood-73-build` | Where everything goes: toolchain, sources, build output |
| `TC` | `$WORK/toolchain` | Toolchain directory. Point several work directories at one to share it |
| `JOBS` | number of CPUs | Parallel build jobs. Use 4 on 8 GB of RAM |
| `BUILD_NUMBER` | `1` | The `#N` in `uname -v` |
| `BUILD_USER`, `BUILD_HOST` | `build-user`, `build-host` | The `user@host` in `/proc/version` |
| `MODULES_REF`, `DT_REF` | `main` | Branch of the modules and devicetrees repositories to clone |
| `CLANG_DIR` | downloaded | Use an existing `clang-r596125` directory instead of downloading one |
| `PAHOLE` | downloaded | Use an existing pahole instead of downloading one |
| `ROOT` | `0` | `1` builds KernelSU-Next in and ships SUSFS. The default kernel has no root. The `kernel` and `zip` steps have to use the same value |
| `WALT` | `0` | `1` builds `sched-walt.ko`. It needs the android17 dynamic task_struct size, which 7.3 lacks, so it stays off |
| `SIGN_KEY` | `~/.suvkernel-keys/suvkernel` | Key pair (`.pk8`, `.x509.pem`) the zip is signed with. Without it the zip is unsigned |

The vendor modules and devicetrees are cloned into
`$WORK/redwood-7.3-modules` and `$WORK/redwood-7.3-devicetrees`. If those
directories already exist, `build.sh` uses them as they are and never pulls
or resets them, so you can work on them there.

## Layout of the work directory

```
redwood-73-build/
  toolchain/                 clang, rust, bindgen, pahole, mkdtboimg, AnyKernel3
  out/                       kernel build (O=)
  redwood-7.3-kernel  ->     symlink to this kernel tree
  redwood-7.3-modules/       vendor module sources
  redwood-7.3-devicetrees/   devicetree sources
  vb/                        vendor module builds, one directory and log per tree
  susfs-lkm/                 SUSFS module build
  out-dt/                    devicetree build
  logs/                      kernel.log, susfs.log, dt.log, depmod.log
  dist/                      the results
```

## Toolchain

All pinned, all downloaded by `./build.sh tools`:

| Tool | Version | From |
|---|---|---|
| Clang | r596125 (22.0.2) | AOSP `platform/prebuilts/clang/host/linux-x86` |
| Rust | 1.88.0 with `rust-src` and `rustfmt` | rustup, installed inside `toolchain/` |
| bindgen | 0.72.1 | `cargo install bindgen-cli` |
| pahole | v1.25 | AOSP `kernel/prebuilts/build-tools` |
| mkdtboimg | latest | AOSP `platform/system/libufdt` |
| AnyKernel3 | latest | osm0sis/AnyKernel3 |

Why these exact versions:

- **Rust** must be available when the kernel is configured. Without it,
  Kconfig silently drops `CONFIG_RUST`, and ashmem and the Rust Binder go
  with it, which leaves Android without `/dev/ashmem`. `build.sh` stops with
  an error if that happens.
- **pahole 1.25 from Android's build-tools**. Upstream pahole 1.25 fails to
  generate this kernel's BTF ("per-CPU variables limit").
- **Clang r596125** is the version the published 7.3 kernel is built with.

Your own rustup or `~/.cargo` aren't touched: Rust lives in
`toolchain/rustup` and `toolchain/cargo`.

## Flashing the zip

The zip is for a ROM that runs the 6.18 or 7.3 kernel. It refuses to
install on any other ROM.

1. Copy the zip to the phone.
2. Flash it from a rooted system (KernelSU or Magisk).
3. Reboot.

It replaces the kernel in `boot`, puts the matching modules in the boot
ramdisk, writes `dtbo` and, in a `ROOT=1` build, installs the SUSFS loader to
`/data/adb/suvkernel`. It also removes the 6.18 KernelSU LKM, which cannot
load on 7.3. A `ROOT=1` build has KernelSU-Next built in; the default build
has no root. Keep a backup of your `boot` and `dtbo` before
you flash a kernel you built yourself.

## Building by hand

What `build.sh kernel` runs, if you want to do it yourself:

```sh
export PATH=<clang-r596125>/bin:$HOME/.cargo/bin:$PATH
export LIBCLANG_PATH=<clang-r596125>/lib
M="make O=out ARCH=arm64 LLVM=1 LLVM_IAS=1 LOCALVERSION= PAHOLE=<pahole>"

$M gki_defconfig vendor/redwood.config
$M -j$(nproc) Image modules
```

The vendor module scripts are in `redwood-7.3-modules/bringup`, see its
README.

## Things to know

- **Rebuild every module with the kernel.** The vermagic includes the exact
  kernel version, and every sublevel update (7.3.x) changes it. A new
  `Image` with old modules doesn't boot.
- **Build `Image` and the in-tree modules together.** pahole's BTF isn't
  the same from one link to the next, and the in-tree modules carry BTF split
  against that exact `vmlinux`. `build.sh kernel` always builds both in one
  go. The vendor modules use distilled BTF and don't care.
- **The modules aren't signed.**
- **SUSFS stays out of the boot ramdisk.** It uses symbols the kernel
  doesn't export, so only ksud's loader can load it. modpost warns about
  them, which is expected.
- **`sync_fence` and `hw_fence` fail to build.** They're in mm-drivers but
  yupik doesn't use them, so that's expected.
- `modules.list` and `modules.load` in [`redwood/`](redwood) say which
  modules ship and in which order they load. If you add a module, add it to
  both.

## Troubleshooting

| Problem | Fix |
|---|---|
| `Kconfig turned CONFIG_RUST off` | Run `./build.sh tools` again. Check with `make O=<work>/out LLVM=1 rustavailable` |
| `N modules were not built: …` | Open the logs in `<work>/vb/*.log` and `<work>/vb/rw/*.log` and look for `error:` |
| `modules with unresolved symbols` | A vendor module needs something the kernel doesn't export. Usually the modules repo is on another branch than the kernel |
| Killed while linking, or the machine freezes | Not enough RAM: `JOBS=2 ./build.sh` |
| Clang download stalls | Delete `toolchain/clang` and run `./build.sh tools` again |
| Phone doesn't boot | Flash your backed up `boot` and `dtbo` from recovery or fastboot |
