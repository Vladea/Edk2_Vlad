@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Keep this file ASCII with CRLF for cmd.exe label lookup.
set "REPO_ROOT=%~dp0"
set "REPO_ROOT=%REPO_ROOT:~0,-1%"
set "CFG_FILE=%REPO_ROOT%\local.cfg.bat"
if not defined DO_PAUSE set "DO_PAUSE=1"
if not defined DO_RUN set "DO_RUN=1"
if not defined DO_INITCFG set "DO_INITCFG=0"
set "CHECK_ONLY=0"

:parse_args
if "%~1"=="" goto :main
for %%A in (/h -h --help /? /help -help) do if /i "%~1"=="%%A" goto :help
if /i "%~1"=="/np"      (set "DO_PAUSE=0" & goto :next)
if /i "%~1"=="/dryrun"  (set "DO_RUN=0" & goto :next)
if /i "%~1"=="/check"   (set "CHECK_ONLY=1" & goto :next)
if /i "%~1"=="/initcfg" (set "DO_INITCFG=1" & goto :next)
echo ERROR: Unknown option "%~1". See Qemu_Boot.bat /h.
exit /b 1
:next
shift
goto :parse_args

:main
if "%DO_INITCFG%"=="1" goto :init_config
if exist "%CFG_FILE%" call "%CFG_FILE%"
call :resolve_paths
call :machine_defaults
call :show_settings
if "%CHECK_ONLY%"=="1" exit /b %CHECK_RC%
if "%DO_RUN%"=="0" exit /b 0
if not "%CHECK_RC%"=="0" goto :fail

call :prepare_dirs
if errorlevel 1 goto :fail
call :start_log
call :launch
set "QEMU_RC=%ERRORLEVEL%"
call :save_log
echo QEMU exited with code %QEMU_RC%.
if "%DO_PAUSE%"=="1" pause
exit /b %QEMU_RC%

:fail
echo Check "%CFG_FILE%" or run Qemu_Boot.bat /check.
if "%DO_PAUSE%"=="1" pause
exit /b 1

:resolve_paths
for %%I in ("%REPO_ROOT%\..\Qemu") do if not defined QEMU_ROOT set "QEMU_ROOT=%%~fI"
if not defined QEMU_EXE set "QEMU_EXE=%QEMU_ROOT%\qemu-system-x86_64.exe"
if not exist "%QEMU_EXE%" for %%I in (qemu-system-x86_64.exe) do if not "%%~$PATH:I"=="" set "QEMU_EXE=%%~$PATH:I"

if not defined VM_DIR     set "VM_DIR=%QEMU_ROOT%\path\to"
if not defined OVMF_PATH  set "OVMF_PATH=%VM_DIR%\OVMF.fd"
if not defined DISK_IMAGE set "DISK_IMAGE=%VM_DIR%\ubuntu-disk.qcow2"
if not defined NVME_IMAGE set "NVME_IMAGE=%VM_DIR%\nvme.raw"
if not defined HDA_DIR    set "HDA_DIR=%QEMU_ROOT%\path\OvmfTemp"
if not defined LOG_DIR    set "LOG_DIR=%QEMU_ROOT%\path\Log"
exit /b 0

:machine_defaults
if not defined MACHINE_TYPE set "MACHINE_TYPE=q35"
if not defined MEMORY       set "MEMORY=8192"
if not defined CPU_TOPOLOGY set "CPU_TOPOLOGY=8,cores=8,sockets=1,threads=1"
if not defined DISK_FORMAT  set "DISK_FORMAT=qcow2"
if not defined ACCEL        set "ACCEL=whpx,kernel-irqchip=off"
rem CPU_MODEL: tested on this host under whpx (headless boot + screendump).
rem   host    -> KVM only, QEMU errors out.
rem   max     -> #GP in PlatformPei FeatureControl (writes MSR 0x3A).
rem   Haswell -> firmware ok, Linux never paints (black screen).
rem   qemu64  -> boots, but SSE2 only, so llvmpipe software GL is slow.
rem   default -> qemu64 + SSE4.2/AVX2: GNOME paints, llvmpipe fast path.
rem   hv_* enlightenments are optional; whpx already exposes Hyper-V CPUID.
if not defined CPU_MODEL set "CPU_MODEL=qemu64,+ssse3,+sse4.1,+sse4.2,+popcnt,+avx,+avx2"

rem GPU_DEVICE: std VGA + EDID hint. OVMF reads the EDID preferred timing
rem and writes all four video PCDs, so Setup and the OS both get that mode.
rem virtio-gpu-pci is NOT usable here: OVMF queries GET_DISPLAY_INFO (the
rem real console surface, 640x480 under gtk) instead of EDID, and its GOP
rem is BltOnly (no linear framebuffer) -> black screen once Linux starts.
if not defined GPU_DEVICE set "GPU_DEVICE=VGA,edid=on,xres=1600,yres=900"
rem A non-VGA device such as virtio-gpu-pci does NOT stop QEMU from adding
rem the machine default std VGA, and then GraphicsConsoleDxe picks the std
rem VGA GOP (1280x800 default EDID). So add "-vga none" for a virtio GPU.
set "VGA_EXTRA="
if /i "%GPU_DEVICE:~0,6%"=="virtio" set "VGA_EXTRA=-vga none"

if not defined NET_TYPE     set "NET_TYPE=user,id=net0"
if not defined NET_DEVICE   set "NET_DEVICE=e1000,netdev=net0"
if not defined AUDIO_DEVICE set "AUDIO_DEVICE=AC97"
if not defined USB_TABLET   set "USB_TABLET=usb-tablet"
rem usb-tablet is the only pointer device OVMF has a driver for
rem (no VirtioInput driver in OvmfPkgX64.dsc), so keep -usb.
if not defined NVME_ID      set "NVME_ID=nvm"
if not defined NVME_SERIAL  set "NVME_SERIAL=deadbeef"

rem Firmware exposure mode:
rem   flash = OVMF.fd as pflash (NVRAM persists), works on tcg.
rem   bios  = OVMF.fd as rom (NVRAM volatile), required on whpx here:
rem           fetching instructions from the pflash mmio region fails
rem           with "Failed to emulate MMIO access".
if not defined BOOT_MODE if /i "%ACCEL:~0,4%"=="whpx" set "BOOT_MODE=bios"
if not defined BOOT_MODE set "BOOT_MODE=flash"
exit /b 0

:show_settings
echo ==== QEMU settings ====
echo   QEMU_ROOT = "%QEMU_ROOT%"
echo   ACCEL = "%ACCEL%"   BOOT_MODE = "%BOOT_MODE%"
echo   CPU_MODEL = "%CPU_MODEL%"
echo   MEMORY = "%MEMORY%"   CPU_TOPOLOGY = "%CPU_TOPOLOGY%"
echo   GPU_DEVICE = "%GPU_DEVICE%" %VGA_EXTRA%
set "CHECK_RC=0"
if /i "%BOOT_MODE%"=="bios" echo   NOTE: BIOS mode does not persist NVRAM.
if /i not "%BOOT_MODE%"=="bios" if /i not "%BOOT_MODE%"=="flash" (
    echo ERROR: BOOT_MODE must be bios or flash.
    set "CHECK_RC=1"
)
call :check_path QEMU_EXE file
call :check_path OVMF_PATH file
call :check_path DISK_IMAGE file
call :check_path NVME_IMAGE file
call :check_path HDA_DIR dir
call :check_path LOG_DIR dir
exit /b %CHECK_RC%

:check_path
rem Pass variable names so CALL never expands the path a second time.
setlocal EnableDelayedExpansion
set "ITEM=!%~1!"
set "MARK=OK"
set "ATTR="
for %%I in ("!ITEM!") do set "ATTR=%%~aI"
if "%~2"=="file" (
    if not defined ATTR set "MARK=MISSING"
    if defined ATTR if /i "!ATTR:~0,1!"=="d" set "MARK=EXPECTED FILE"
) else (
    if not defined ATTR set "MARK=CREATE ON START"
    if defined ATTR if /i not "!ATTR:~0,1!"=="d" set "MARK=EXPECTED DIRECTORY"
)
echo   [!MARK!] %~1 = "!ITEM!"
if "!MARK!"=="OK" exit /b 0
if "!MARK!"=="CREATE ON START" exit /b 0
endlocal
set "CHECK_RC=1"
exit /b 1

:prepare_dirs
for %%D in ("%HDA_DIR%" "%LOG_DIR%") do call :ensure_dir "%%~D"
if errorlevel 1 exit /b 1
exit /b 0

:ensure_dir
rem %%~aI gives "d----------" for a directory, "--a--------" for a file
rem and an empty string when the path does not exist at all.
set "ATTR="
for %%I in ("%~1") do set "ATTR=%%~aI"
if defined ATTR if /i not "%ATTR:~0,1%"=="d" (
    echo ERROR: "%~1" exists but is not a directory.
    exit /b 1
)
if not defined ATTR (
    mkdir "%~1"
    if errorlevel 1 (
        echo ERROR: Cannot create directory "%~1".
        exit /b 1
    )
    set "ATTR="
    for %%I in ("%~1") do set "ATTR=%%~aI"
    if not defined ATTR (
        echo ERROR: Cannot create directory "%~1".
        exit /b 1
    )
)
exit /b 0

:start_log
set "STAMP="
for /f %%T in ('powershell.exe -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"') do set "STAMP=%%T"
if not defined STAMP set "STAMP=%RANDOM%"
set "SERIAL_LOG=%LOG_DIR%\serial_%STAMP%.log"
if exist "%SERIAL_LOG%" set "SERIAL_LOG=%LOG_DIR%\serial_%STAMP%_%RANDOM%.log"
echo Serial log: "%SERIAL_LOG%"
exit /b 0

:launch
set "FW_OPTION=-bios"
set "FW_VALUE=%OVMF_PATH%"
if /i "%BOOT_MODE%"=="flash" (
    set "FW_OPTION=-drive"
    set "FW_VALUE=if=pflash,format=raw,file=%OVMF_PATH%"
)
echo Starting QEMU...
"%QEMU_EXE%" ^
 -machine "%MACHINE_TYPE%" ^
 %FW_OPTION% "%FW_VALUE%" ^
 -hda "fat:rw:%HDA_DIR%" ^
 -accel "%ACCEL%" ^
 -cpu "%CPU_MODEL%" ^
 -m "%MEMORY%" ^
 -smp "%CPU_TOPOLOGY%" ^
 -drive "file=%DISK_IMAGE%,format=%DISK_FORMAT%" ^
 -device "%GPU_DEVICE%" %VGA_EXTRA% ^
 -netdev "%NET_TYPE%" ^
 -device "%NET_DEVICE%" ^
 -device "%AUDIO_DEVICE%" ^
 -usb -device "%USB_TABLET%" ^
 -chardev "stdio,id=char0,logfile=%SERIAL_LOG%,signal=off" ^
 -serial chardev:char0 ^
 -drive "file=%NVME_IMAGE%,format=raw,if=none,id=%NVME_ID%" ^
 -device "nvme,serial=%NVME_SERIAL%,drive=%NVME_ID%"
exit /b %ERRORLEVEL%

:save_log
if not exist "%SERIAL_LOG%" exit /b 0
copy /y "%SERIAL_LOG%" "%LOG_DIR%\serial_latest.log" >nul
if errorlevel 1 (
    echo WARNING: Cannot update serial_latest.log.
) else (
    echo Latest copy: "%LOG_DIR%\serial_latest.log"
)
exit /b 0

:init_config
if "%DO_RUN%"=="0" goto :conflict
if "%CHECK_ONLY%"=="1" goto :conflict
if exist "%CFG_FILE%" (
    echo ERROR: Refusing to overwrite "%CFG_FILE%".
    exit /b 1
)
call :resolve_paths
set "TAG=OK"
if not exist "%QEMU_ROOT%\*" set "TAG=MISSING"
call :write_config >"%CFG_FILE%"
if errorlevel 1 (
    echo ERROR: Cannot write "%CFG_FILE%".
    exit /b 1
)
echo Generated "%CFG_FILE%". Check QEMU_ROOT and run Qemu_Boot.bat /check.
exit /b 0

:conflict
echo ERROR: /initcfg cannot be combined with /dryrun or /check.
exit /b 1

:write_config
echo @echo off
echo :: Machine-local overrides. Keep "if not defined" for environment priority.
echo :: QEMU_ROOT [%TAG%] - edit this path first.
setlocal EnableDelayedExpansion
echo if not defined QEMU_ROOT set "QEMU_ROOT=!QEMU_ROOT:%%=%%%%!"
endlocal
echo(
rem Reuse the documented overrides instead of maintaining two templates.
if exist "%REPO_ROOT%\local.cfg.example.bat" findstr /b /c:":: ----" /c:":: if not defined" /c:"::      " "%REPO_ROOT%\local.cfg.example.bat" | findstr /v /c:"QEMU_ROOT set" /c:"---- 1."
exit /b 0

:help
echo Usage: Qemu_Boot.bat [/dryrun ^| /check ^| /initcfg] [/np]
echo   /dryrun   Preview settings even if files are missing.
echo   /check    Validate files and boot mode. Return 1 on error.
echo             Neither preview nor check creates VM directories.
echo   /initcfg  Generate local.cfg.bat without overwriting an existing file.
echo   /np       Skip pause on failure or after QEMU exits.
echo   /h        Show help.
echo Settings: environment, then local.cfg.bat, then script defaults.
echo BOOT_MODE: bios for WHPX, flash for other accelerators by default.
echo Use ACCEL=tcg to select software emulation.
echo CPU_MODEL: under WHPX, max faults in PlatformPei and Haswell hangs
echo            Linux; qemu64 plus SSE4.2/AVX2 is the working fast option.
echo GPU_DEVICE: keep std VGA (edid=on + xres/yres). virtio-gpu-pci has
echo            no linear framebuffer, so Linux paints black.
exit /b 0
