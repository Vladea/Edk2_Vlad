@echo off
title QEMU Linux VM Auto Boot V1.1
REM ============================================================
REM Path strategy (portable across machines, safe to git-sync)
REM   priority: environment variable > local.cfg.bat > script default
REM   1) REPO_ROOT = folder of this script; every default derives from it,
REM      so no absolute drive letter shows up in this file.
REM   2) local.cfg.bat in the same folder (machine-local, git-ignored,
REM      template: local.cfg.example.bat) is called first if present.
REM   3) defaults use "if not defined", so a real env var still wins.
REM
REM NOTE: keep this file ASCII-only. Chinese text together with
REM       "chcp 65001" makes cmd.exe mis-seek the file after goto/call
REM       and run halves of comment lines as commands.
REM ============================================================
setlocal EnableExtensions

set "REPO_ROOT=%~dp0"
if "%REPO_ROOT:~-1%"=="\" set "REPO_ROOT=%REPO_ROOT:~0,-1%"

REM ------------------------------------------------------------
REM Args: /dryrun  print resolved settings only
REM       /np      do not pause on error / after QEMU exits
REM       /h       help
REM       /initcfg generate this machine's local.cfg.bat, then exit
REM ------------------------------------------------------------
if not defined DO_PAUSE   set "DO_PAUSE=1"
if not defined DO_RUN     set "DO_RUN=1"
if not defined DO_INITCFG set "DO_INITCFG=0"
set "HELP_RC=0"

:parse_args
if "%~1"=="" goto :args_done
set "ARG=%~1"
shift
if /I "%ARG%"=="/np"      ( set "DO_PAUSE=0"   & goto :parse_args )
if /I "%ARG%"=="/dryrun"  ( set "DO_RUN=0"     & goto :parse_args )
if /I "%ARG%"=="/initcfg" ( set "DO_INITCFG=1" & goto :parse_args )
if /I "%ARG%"=="/h"       goto :show_help
if /I "%ARG%"=="-h"       goto :show_help
if /I "%ARG%"=="--help"   goto :show_help
if /I "%ARG%"=="/?"       goto :show_help
if /I "%ARG%"=="/help"    goto :show_help

echo ERROR: unknown argument "%ARG%".
echo.
set "HELP_RC=1"
goto :show_help

:args_done

REM /initcfg refuses to overwrite an existing hand-edited local.cfg.bat
if "%DO_INITCFG%"=="1" if exist "%REPO_ROOT%\local.cfg.bat" (
    echo ERROR: "%REPO_ROOT%\local.cfg.bat" already exists.
    echo        Rename or delete it first, then run /initcfg again.
    exit /b 1
)

if "%DO_INITCFG%"=="0" if exist "%REPO_ROOT%\local.cfg.bat" (
    echo Loading local config: "%REPO_ROOT%\local.cfg.bat"
    call "%REPO_ROOT%\local.cfg.bat"
)

REM =============================================
REM Paths - defaults derived from REPO_ROOT
REM repo is <root>\Edk2_Vlad, QEMU sits in <root>\Qemu
REM =============================================
for %%I in ("%REPO_ROOT%\..") do set "REPO_PARENT=%%~fI"
if not defined QEMU_ROOT set "QEMU_ROOT=%REPO_PARENT%\Qemu"
if not defined QEMU_EXE  set "QEMU_EXE=%QEMU_ROOT%\qemu-system-x86_64.exe"

if not defined VM_DIR     set "VM_DIR=%QEMU_ROOT%\path\to"
if not defined OVMF_PATH  set "OVMF_PATH=%VM_DIR%\OVMF.fd"
if not defined DISK_IMAGE set "DISK_IMAGE=%VM_DIR%\ubuntu-disk.qcow2"
if not defined NVME_IMAGE set "NVME_IMAGE=%VM_DIR%\nvme.raw"

if not defined HDA_DIR set "HDA_DIR=%QEMU_ROOT%\path\OvmfTemp"
if not defined LOG_DIR set "LOG_DIR=%QEMU_ROOT%\path\Log"

REM fall back to PATH when QEMU is not in the default place
if not exist "%QEMU_EXE%" (
    for /f "delims=" %%i in ('where qemu-system-x86_64.exe 2^>nul') do if not defined QEMU_EXE_ALT set "QEMU_EXE_ALT=%%i"
)
if defined QEMU_EXE_ALT set "QEMU_EXE=%QEMU_EXE_ALT%"

REM =============================================
REM Machine settings - overridable from local.cfg.bat / env
REM =============================================
if not defined MACHINE_TYPE set "MACHINE_TYPE=q35"
if not defined MEMORY       set "MEMORY=8192"
if not defined CPU_TOPOLOGY set "CPU_TOPOLOGY=8,cores=8,sockets=1,threads=1"
if not defined DISK_FORMAT  set "DISK_FORMAT=qcow2"
if not defined ACCEL        set "ACCEL=whpx,kernel-irqchip=off"
REM CPU_MODEL: tested on this host under whpx (headless boot + screendump)
REM   host    -> KVM only, QEMU errors out
REM   max     -> #GP in PlatformPei FeatureControl (writes MSR 0x3A)
REM   Haswell -> firmware ok, Linux never paints (black screen)
REM   qemu64  -> boots, but SSE2 only => llvmpipe software GL is slow
REM   default -> qemu64 + SSE4.2/AVX2: GNOME paints, llvmpipe fast path
REM   hv_* enlightenments are optional; whpx already exposes Hyper-V CPUID.
if not defined CPU_MODEL    set "CPU_MODEL=qemu64,+ssse3,+sse4.1,+sse4.2,+popcnt,+avx,+avx2"

REM GPU_DEVICE: stdvga + EDID hint. OVMF reads the EDID preferred timing and
REM writes all four video PCDs, so Setup and the OS both get that mode.
REM virtio-gpu-pci is NOT usable here: OVMF queries GET_DISPLAY_INFO (the
REM real console surface, 640x480 under gtk) instead of EDID, and its GOP
REM is BltOnly (no linear framebuffer) -> black screen once Linux starts.
if not defined GPU_DEVICE   set "GPU_DEVICE=VGA,edid=on,xres=1600,yres=900"

REM A non-VGA device such as virtio-gpu-pci does NOT stop QEMU from
REM adding the machine's default std VGA, and then GraphicsConsoleDxe
REM picks the std VGA GOP (1280x800 default EDID) instead of virtio.
REM So when the GPU_DEVICE is a virtio one, add "-vga none".
set "VGA_EXTRA="
if /I "%GPU_DEVICE:~0,6%"=="virtio" set "VGA_EXTRA=-vga none"
if not defined NET_TYPE     set "NET_TYPE=user,id=net0"
if not defined NET_DEVICE   set "NET_DEVICE=e1000,netdev=net0"
if not defined AUDIO_DEVICE set "AUDIO_DEVICE=AC97"
if not defined USB_TABLET   set "USB_TABLET=usb-tablet"
REM usb-tablet is the only pointer device OVMF has a driver for
REM (no VirtioInput driver in OvmfPkgX64.dsc), so keep -usb.
if not defined NVME_ID      set "NVME_ID=nvm"
if not defined NVME_SERIAL  set "NVME_SERIAL=deadbeef"

REM Firmware exposure mode:
REM   pflash = OVMF.fd as flash (NVRAM persists), works on tcg
REM   bios   = OVMF.fd as rom  (NVRAM volatile), required on whpx here:
REM            with whpx, fetching instructions out of the pflash mmio
REM            region fails ("Failed to emulate MMIO access")
set "FW_OPT1="
set "FW_OPT2="
if not defined BOOT_MODE (
    set "BOOT_MODE=flash"
    if /I "%ACCEL:~0,4%"=="whpx" set "BOOT_MODE=bios"
)

set "HDA_PATH=fat:rw:%HDA_DIR%"

REM /initcfg: write this machine's local.cfg.bat and exit
if "%DO_INITCFG%"=="1" goto :write_initcfg

REM =============================================
REM Print resolved settings, [OK] = exists, [MISSING] = needs fixing
REM =============================================
echo ============================================================
echo  Qemu_Boot.bat - resolved settings
echo ============================================================
echo   REPO_ROOT  : %REPO_ROOT%
call :show_path QEMU_ROOT  "%QEMU_ROOT%"
call :show_path QEMU_EXE   "%QEMU_EXE%"
call :show_path OVMF_PATH  "%OVMF_PATH%"
call :show_path DISK_IMAGE "%DISK_IMAGE%"
call :show_path NVME_IMAGE "%NVME_IMAGE%"
call :show_path HDA_DIR    "%HDA_DIR%"
call :show_path LOG_DIR    "%LOG_DIR%"
echo   GPU_DEVICE : %GPU_DEVICE%
if defined VGA_EXTRA echo   GPU_EXTRA  : %VGA_EXTRA%  (stops QEMU adding a default std VGA)
echo   ACCEL      : %ACCEL%
echo   CPU_MODEL  : %CPU_MODEL%
echo   BOOT_MODE  : %BOOT_MODE%
if /I "%BOOT_MODE%"=="bios" echo   NOTE: -bios mode - OVMF NVRAM variables are NOT kept between runs.
echo ============================================================
echo.

if "%DO_RUN%"=="0" (
    echo /dryrun: settings printed, QEMU not started.
    exit /b 0
)

REM =============================================
REM Dependency checks
REM =============================================
if not exist "%QEMU_EXE%" (
    set "ERR_MSG=qemu-system-x86_64.exe not found: %QEMU_EXE%"
    goto fail
)
if not exist "%OVMF_PATH%" (
    set "ERR_MSG=OVMF.fd not found: %OVMF_PATH%"
    goto fail
)
if not exist "%DISK_IMAGE%" (
    set "ERR_MSG=OS image not found: %DISK_IMAGE%"
    goto fail
)
if not exist "%NVME_IMAGE%" (
    set "ERR_MSG=NVMe image not found: %NVME_IMAGE%"
    goto fail
)

REM shared folder / log dir must exist (fat:rw: will not create them)
if not exist "%HDA_DIR%" mkdir "%HDA_DIR%" 2>nul
if not exist "%HDA_DIR%" (
    set "ERR_MSG=cannot create HDA_DIR: %HDA_DIR%"
    goto fail
)
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%" 2>nul
if not exist "%LOG_DIR%" (
    set "ERR_MSG=cannot create LOG_DIR: %LOG_DIR%"
    goto fail
)

REM per-run serial log: serial_<yyyyMMdd_HHmmss>.log
REM timestamp from PowerShell so %date%/%time% locale quirks cannot bite
set "STAMP="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"`) do set "STAMP=%%i"
if not defined STAMP set "STAMP=%RANDOM%"
set "SERIAL_LOG=%LOG_DIR%\serial_%STAMP%.log"
echo Serial log: "%SERIAL_LOG%"

if /I "%BOOT_MODE%"=="bios" (
    set "FW_OPT1=-bios"
    set "FW_OPT2=%OVMF_PATH%"
) else (
    set "FW_OPT1=-drive"
    set "FW_OPT2=if=pflash,format=raw,file=%OVMF_PATH%"
)

echo Starting QEMU Virtual Machine...
echo.

REM =============================================
REM Launch
REM =============================================
"%QEMU_EXE%" ^
 -machine %MACHINE_TYPE% ^
 %FW_OPT1% "%FW_OPT2%" ^
 -hda "%HDA_PATH%" ^
 -accel %ACCEL% ^
 -cpu %CPU_MODEL% ^
 -m %MEMORY% ^
 -smp %CPU_TOPOLOGY% ^
 -drive "file=%DISK_IMAGE%,format=%DISK_FORMAT%" ^
 -device "%GPU_DEVICE%" ^
 %VGA_EXTRA% ^
 -netdev %NET_TYPE% ^
 -device %NET_DEVICE% ^
 -device %AUDIO_DEVICE% ^
 -usb ^
 -device %USB_TABLET% ^
 -chardev "stdio,id=char0,logfile=%SERIAL_LOG%,signal=off" ^
 -serial chardev:char0 ^
 -drive "file=%NVME_IMAGE%,format=raw,if=none,id=%NVME_ID%" ^
 -device "nvme,serial=%NVME_SERIAL%,drive=%NVME_ID%"
set "QEMU_RC=%ERRORLEVEL%"

REM keep a fixed-name copy so tools that hardcode serial.log see the newest run
if exist "%SERIAL_LOG%" copy /y "%SERIAL_LOG%" "%LOG_DIR%\serial_latest.log" >nul
if exist "%LOG_DIR%\serial_latest.log" echo Latest copy: "%LOG_DIR%\serial_latest.log"

echo.
echo QEMU exited with code %QEMU_RC%.
if "%DO_PAUSE%"=="1" pause
exit /b %QEMU_RC%

REM ------------------------------------------------------------
:fail
echo.
echo !!! ERROR: %ERR_MSG%
echo !!! Override paths in: %REPO_ROOT%\local.cfg.bat
echo !!! (template: local.cfg.example.bat, or run /initcfg)
echo.
if "%DO_PAUSE%"=="1" pause
exit /b 1

REM ------------------------------------------------------------
:show_path
set "MARK=[OK]"
if not exist "%~2" set "MARK=[MISSING]"
echo   %~1 : %~2  %MARK%
exit /b 0

REM ------------------------------------------------------------
REM /initcfg : write a machine-local local.cfg.bat
REM   only QEMU_ROOT is a live line, everything else derives from it
REM ------------------------------------------------------------
:write_initcfg
set "CFG_FILE=%REPO_ROOT%\local.cfg.bat"
set "TAG=[OK]"
if not exist "%QEMU_ROOT%" set "TAG=[MISSING] -- fix the line below"

>"%CFG_FILE%" echo @echo off
>>"%CFG_FILE%" echo :: ============================================================
>>"%CFG_FILE%" echo :: local.cfg.bat -- generated by Qemu_Boot.bat /initcfg
>>"%CFG_FILE%" echo ::
>>"%CFG_FILE%" echo :: Belongs to THIS machine, git-ignored, never synced.
>>"%CFG_FILE%" echo :: Verify after editing with:  Qemu_Boot.bat /dryrun
>>"%CFG_FILE%" echo :: Every line uses "if not defined", so an environment
>>"%CFG_FILE%" echo :: variable still wins over this file.
>>"%CFG_FILE%" echo :: ============================================================
>>"%CFG_FILE%" echo.
>>"%CFG_FILE%" echo :: ---- 1. QEMU location: the only line you normally edit ----
>>"%CFG_FILE%" echo ::      resolved default : %QEMU_ROOT%  %TAG%
>>"%CFG_FILE%" echo if not defined QEMU_ROOT set "QEMU_ROOT=%QEMU_ROOT%"
>>"%CFG_FILE%" echo.
>>"%CFG_FILE%" echo :: ---- 2. Everything else derives from QEMU_ROOT ----
>>"%CFG_FILE%" echo ::      Uncomment only if this machine has another layout.
>>"%CFG_FILE%" echo :: if not defined QEMU_EXE   set "QEMU_EXE=%%QEMU_ROOT%%\qemu-system-x86_64.exe"
>>"%CFG_FILE%" echo :: if not defined VM_DIR     set "VM_DIR=%%QEMU_ROOT%%\path\to"
>>"%CFG_FILE%" echo :: if not defined OVMF_PATH  set "OVMF_PATH=%%VM_DIR%%\OVMF.fd"
>>"%CFG_FILE%" echo :: if not defined DISK_IMAGE set "DISK_IMAGE=%%VM_DIR%%\ubuntu-disk.qcow2"
>>"%CFG_FILE%" echo :: if not defined NVME_IMAGE set "NVME_IMAGE=%%VM_DIR%%\nvme.raw"
>>"%CFG_FILE%" echo :: if not defined HDA_DIR    set "HDA_DIR=%%QEMU_ROOT%%\path\OvmfTemp"
>>"%CFG_FILE%" echo :: if not defined LOG_DIR    set "LOG_DIR=%%QEMU_ROOT%%\path\Log"
>>"%CFG_FILE%" echo.
>>"%CFG_FILE%" echo :: ---- 3. Optional QEMU machine settings ----
>>"%CFG_FILE%" echo :: if not defined ACCEL        set "ACCEL=whpx,kernel-irqchip=off"
>>"%CFG_FILE%" echo :: if not defined CPU_MODEL    set "CPU_MODEL=qemu64,+ssse3,+sse4.1,+sse4.2,+popcnt,+avx,+avx2"
>>"%CFG_FILE%" echo :: if not defined GPU_DEVICE   set "GPU_DEVICE=VGA,edid=on,xres=1600,yres=900"
>>"%CFG_FILE%" echo :: if not defined BOOT_MODE    set "BOOT_MODE=flash"
>>"%CFG_FILE%" echo ::      BOOT_MODE: flash (pflash, NVRAM persists) or
>>"%CFG_FILE%" echo ::                 bios  (-bios, NVRAM volatile, needed on whpx)
>>"%CFG_FILE%" echo :: if not defined MEMORY       set "MEMORY=8192"
>>"%CFG_FILE%" echo :: if not defined CPU_TOPOLOGY set "CPU_TOPOLOGY=8,cores=8,sockets=1,threads=1"
>>"%CFG_FILE%" echo.
>>"%CFG_FILE%" echo :: ---- 4. Build toolchain (Edk_build.bat) ----
>>"%CFG_FILE%" echo ::      Unset = auto-detect by vswhere (VS2017, VS2019, VS2022)
>>"%CFG_FILE%" echo :: if not defined BUILD_TOOLCHAIN set "BUILD_TOOLCHAIN=VS2017"

echo.
echo Generated: "%CFG_FILE%"
echo Edit QEMU_ROOT if it is marked [MISSING], then check: Qemu_Boot.bat /dryrun
exit /b 0

REM ------------------------------------------------------------
:show_help
echo.
echo ============================================================
echo  Qemu_Boot.bat - start the OVMF test VM
echo ============================================================
echo  Usage:
echo    Qemu_Boot.bat [option]
echo.
echo  Options:
echo    /initcfg  Generate this machine's local.cfg.bat, then exit
echo              (new machine: run this, edit, then /dryrun)
echo    /dryrun   Print resolved settings and exit (do not start QEMU)
echo    /np       Do not pause on error / after QEMU exits
echo    /h  -h  --help  /help        Show this help
echo.
echo  Settings come from (highest priority first):
echo    1. environment variables (e.g. set QEMU_ROOT=D:\Tools\Qemu)
echo    2. local.cfg.bat in this folder (git-ignored, per machine)
echo    3. defaults derived from this script's own location
echo.
echo  Common overrides:
echo    ACCEL       whpx,kernel-irqchip=off (default) or tcg
echo    CPU_MODEL   qemu64,+ssse3,+sse4.1,+sse4.2,+popcnt,+avx,+avx2 (default)
echo                "host" is KVM-only, "max" trips a #GP in OVMF on whpx,
echo                "Haswell" hangs Linux (black screen) under whpx,
echo                plain "qemu64" is SSE2 only, so llvmpipe software GL is slow.
echo    BOOT_MODE   flash (pflash, NVRAM persists) or bios (volatile).
echo                Default: bios when ACCEL is whpx, else flash.
echo    GPU_DEVICE  VGA,edid=on,xres=1600,yres=900 (default: stdvga + EDID
echo                hint, linear framebuffer). virtio-gpu-pci is NOT usable:
echo                OVMF takes GET_DISPLAY_INFO (640x480 under gtk) not EDID,
echo                and its GOP is BltOnly (no linear framebuffer): black after GRUB.
echo ============================================================
echo.
exit /b %HELP_RC%
