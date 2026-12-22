# YeetMouse package builds

These files are intended to live **inside the root of the YeetMouse source repository**. Copy/merge `debian/` and `scripts/build_deb.sh`, `scripts/build_arch.sh` into the corresponding locations in your fork. Do not replace the rest of upstream's `scripts/` directory; it contains unrelated helper scripts.

Both scripts derive `YEETMOUSE_VERSION` and `DKMS_NAME` from the repository's `version.mk`. No source clone or separate packaging checkout is needed.

## Debian / Ubuntu (including Ubuntu 24.04 in WSL2)

Install build dependencies:

```bash
sudo apt update
sudo apt install -y build-essential debhelper dpkg-dev pkg-config \
  libglfw3-dev libgl1-mesa-dev
```

Run from anywhere inside the checkout:

```bash
./scripts/build_deb.sh
```

Packages are written to `dist/deb/`. To use another output directory:

```bash
./scripts/build_deb.sh /path/to/output
```

The script creates a temporary clean-ish copy of the current checkout (including uncommitted changes), generates `debian/changelog` from `version.mk`, and invokes `dpkg-buildpackage`. It does not need the running kernel headers because the kernel module is packaged as DKMS source and built on the target machine.

## Arch Linux

Docker or Podman is required on the host. The build runs inside the official `archlinux:base-devel` image; it updates the container, installs the GUI build dependency `glfw`, creates an unprivileged `builder` account, and runs upstream `make pkgarch` as that account.

```bash
./scripts/build_arch.sh
```

Packages are written to `dist/arch/`. To choose an engine or image:

```bash
CONTAINER_ENGINE=docker ./scripts/build_arch.sh
ARCH_BUILD_IMAGE=archlinux:base-devel ./scripts/build_arch.sh
```

The build script patches the generated package template in the container to set the package maintainer to `dsys1100 <d@310804.xyz>` and removes the optional `yeetmouse-debug` split package if present. The regular four packages remain: `yeetmouse`, `yeetmouse-driver-dkms`, `yeetmouse-tools`, and `yeetmouse-gui`.

## Maintainer

`dsys1100 <d@310804.xyz>`
