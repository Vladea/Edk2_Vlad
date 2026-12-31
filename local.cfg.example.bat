@echo off
:: ============================================================
:: local.cfg.example.bat -- TEMPLATE, safe to commit
::
:: On a new machine do NOT copy this by hand. Run:
::     Qemu_Boot.bat /initcfg
:: It writes a local.cfg.bat already filled with the paths
:: resolved on that machine, and marks anything missing.
::
:: Why it is confusing otherwise: the only line that normally
:: needs a value is QEMU_ROOT. Everything else is derived
:: from it, so the other lines below are just documented
:: defaults, kept commented out on purpose.
::
:: Priority: environment variable > local.cfg.bat > default.
:: Every line uses "if not defined" so a real env var wins.
:: Verify with:  Qemu_Boot.bat /dryrun
:: ============================================================

:: ---- 1. QEMU location: the only line you normally edit ----
:: if not defined QEMU_ROOT set "QEMU_ROOT=C:\Tools\Qemu"

:: ---- 2. All other paths are derived from QEMU_ROOT ----
::      Uncomment only if this machine has a different layout.
:: if not defined QEMU_EXE   set "QEMU_EXE=%QEMU_ROOT%\qemu-system-x86_64.exe"
:: if not defined VM_DIR     set "VM_DIR=%QEMU_ROOT%\path\to"
:: if not defined OVMF_PATH  set "OVMF_PATH=%VM_DIR%\OVMF.fd"
:: if not defined DISK_IMAGE set "DISK_IMAGE=%VM_DIR%\ubuntu-disk.qcow2"
:: if not defined NVME_IMAGE set "NVME_IMAGE=%VM_DIR%\nvme.raw"
:: if not defined HDA_DIR    set "HDA_DIR=%QEMU_ROOT%\path\OvmfTemp"
:: if not defined LOG_DIR    set "LOG_DIR=%QEMU_ROOT%\path\Log"

:: ---- 3. Optional QEMU machine settings ----
:: if not defined ACCEL        set "ACCEL=whpx,kernel-irqchip=off"
:: if not defined CPU_MODEL    set "CPU_MODEL=qemu64,+ssse3,+sse4.1,+sse4.2,+popcnt,+avx,+avx2"
::      Under WHPX: max faults in PlatformPei, Haswell hangs Linux,
::      plain qemu64 boots but llvmpipe is slow (SSE2 only).
:: if not defined GPU_DEVICE   set "GPU_DEVICE=VGA,edid=on,xres=1600,yres=900"
::      Keep std VGA. virtio-gpu-pci has a BltOnly GOP (no linear fb).
:: if not defined BOOT_MODE    set "BOOT_MODE=bios"
::      BOOT_MODE: flash (pflash, NVRAM persists) or bios (-bios, volatile;
::                 default when ACCEL is whpx)
:: if not defined MEMORY       set "MEMORY=8192"
:: if not defined CPU_TOPOLOGY set "CPU_TOPOLOGY=8,cores=8,sockets=1,threads=1"

:: ---- 4. Build toolchain (Edk_build.bat) ----
::      Unset => auto-detected by vswhere (VS2017 then VS2019 then VS2022)
:: if not defined BUILD_TOOLCHAIN set "BUILD_TOOLCHAIN=VS2017"
