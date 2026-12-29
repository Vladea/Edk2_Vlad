@echo off
chcp 65001 >nul
title QEMU Linux VM Auto Boot V1.1

REM ============================================================
REM 路径策略（配合 git 跨机器同步）
REM   优先级: 外部环境变量 > local.cfg.bat > 本脚本默认值
REM   1) REPO_ROOT = 本脚本所在目录，默认路径全部由它推导，
REM      脚本里不再出现 D:\ / E:\ 这类绝对路径。
REM   2) 若同目录有 local.cfg.bat（本机专属，已 gitignore，
REM      模板见 local.cfg.example.bat），先 call 它覆盖默认值。
REM   3) 默认值一律用 if not defined，外部环境变量能盖住。
REM ============================================================
setlocal EnableExtensions

set "REPO_ROOT=%~dp0"
if "%REPO_ROOT:~-1%"=="\" set "REPO_ROOT=%REPO_ROOT:~0,-1%"

REM ------------------------------------------------------------
REM 参数: /dryrun 只打印解析结果不启动, /np 出错不暂停, /h 帮助
REM       /initcfg 生成/重写本机 local.cfg.bat, 然后退出
REM ------------------------------------------------------------
if not defined DO_PAUSE   set "DO_PAUSE=1"
if not defined DO_RUN     set "DO_RUN=1"
if not defined DO_INITCFG set "DO_INITCFG=0"
set "HELP_RC=0"

:parse_args
if "%~1"=="" goto :args_done
set "ARG=%~1"
shift
if /I "%ARG%"=="/np"      ( set "DO_PAUSE=0" & goto :parse_args )
if /I "%ARG%"=="/dryrun"  ( set "DO_RUN=0" & goto :parse_args )
if /I "%ARG%"=="/initcfg" ( set "DO_INITCFG=1" & goto :parse_args )
if /I "%ARG%"=="/h"      goto :show_help
if /I "%ARG%"=="-h"      goto :show_help
if /I "%ARG%"=="--help"  goto :show_help
if /I "%ARG%"=="/?"      goto :show_help

echo ERROR: unknown argument "%ARG%".
echo.
set "HELP_RC=1"
goto :show_help

:args_done

REM /initcfg 只在没有 local.cfg.bat 时生成, 避免覆盖你手改过的内容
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
REM 路径变量 - 默认由 REPO_ROOT 推导
REM 仓库位于 <root>\Edk2_Vlad，QEMU 位于 <root>\Qemu
REM =============================================
REM 仓库的上一级目录（去掉 .. 让路径干净）
for %%I in ("%REPO_ROOT%\..") do set "REPO_PARENT=%%~fI"
if not defined QEMU_ROOT set "QEMU_ROOT=%REPO_PARENT%\Qemu"
if not defined QEMU_EXE  set "QEMU_EXE=%QEMU_ROOT%\qemu-system-x86_64.exe"

if not defined VM_DIR     set "VM_DIR=%QEMU_ROOT%\path\to"
if not defined OVMF_PATH  set "OVMF_PATH=%VM_DIR%\OVMF.fd"
if not defined DISK_IMAGE set "DISK_IMAGE=%VM_DIR%\ubuntu-disk.qcow2"
if not defined NVME_IMAGE set "NVME_IMAGE=%VM_DIR%\nvme.raw"

if not defined HDA_DIR set "HDA_DIR=%QEMU_ROOT%\path\OvmfTemp"
if not defined LOG_DIR set "LOG_DIR=%QEMU_ROOT%\path\Log"

REM QEMU 不在默认位置时，退回 PATH 里查找
if not exist "%QEMU_EXE%" (
    for /f "delims=" %%i in ('where qemu-system-x86_64.exe 2^>nul') do if not defined QEMU_EXE_ALT set "QEMU_EXE_ALT=%%i"
)
if defined QEMU_EXE_ALT set "QEMU_EXE=%QEMU_EXE_ALT%"

REM =============================================
REM 机器参数 - 默认值, 可被 local.cfg.bat / 环境变量覆盖
REM =============================================
if not defined MACHINE_TYPE set "MACHINE_TYPE=q35"
if not defined MEMORY       set "MEMORY=8192"
if not defined CPU_TOPOLOGY set "CPU_TOPOLOGY=8,cores=8,sockets=1,threads=1"
if not defined DISK_FORMAT  set "DISK_FORMAT=qcow2"
if not defined GPU_DEVICE   set "GPU_DEVICE=VGA,edid=on,xres=1600,yres=900"
if not defined NET_TYPE     set "NET_TYPE=user,id=net0"
if not defined NET_DEVICE   set "NET_DEVICE=e1000,netdev=net0"
if not defined AUDIO_DEVICE set "AUDIO_DEVICE=AC97"
if not defined USB_TABLET   set "USB_TABLET=usb-tablet"
if not defined NVME_ID      set "NVME_ID=nvm"
if not defined NVME_SERIAL  set "NVME_SERIAL=deadbeef"

set "HDA_PATH=fat:rw:%HDA_DIR%"

REM /initcfg: 生成一份本机 local.cfg.bat 然后退出
if "%DO_INITCFG%"=="1" goto :write_initcfg

REM =============================================
REM 打印解析后的路径, 方便确认每台机器用的是哪一份
REM [OK] = 路径存在, [MISSING] = 不存在, 需要在 local.cfg.bat 里改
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
echo ============================================================
echo.

if "%DO_RUN%"=="0" (
    echo /dryrun: paths printed, QEMU not started.
    exit /b 0
)

REM =============================================
REM 检查依赖是否存在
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

REM 共享盘目录 / 日志目录必须存在 (fat:rw: 不会自动建)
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

REM 串口日志 - 每次运行生成独立文件, 不覆盖上一次的 log
REM 文件名格式: serial_<yyyyMMdd_HHmmss>.log
REM 时间戳用 PowerShell 取, 避免 %date%/%time% 受区域格式影响(小时<10时是空格)
set "STAMP="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"`) do set "STAMP=%%i"
if not defined STAMP set "STAMP=%RANDOM%"
set "SERIAL_LOG=%LOG_DIR%\serial_%STAMP%.log"
echo Serial log: "%SERIAL_LOG%"

echo Starting QEMU Virtual Machine...
echo.

REM =============================================
REM 启动虚拟机
REM =============================================
"%QEMU_EXE%" ^
 -machine %MACHINE_TYPE% ^
 -pflash "%OVMF_PATH%" ^
 -hda "%HDA_PATH%" ^
 -m %MEMORY% ^
 -smp %CPU_TOPOLOGY% ^
 -drive "file=%DISK_IMAGE%,format=%DISK_FORMAT%" ^
 -device "%GPU_DEVICE%" ^
 -netdev %NET_TYPE%  ^
 -device %NET_DEVICE% ^
 -device %AUDIO_DEVICE% ^
 -usb ^
 -device %USB_TABLET% ^
 -chardev "stdio,id=char0,logfile=%SERIAL_LOG%,signal=off" ^
 -serial chardev:char0 ^
 -drive "file=%NVME_IMAGE%,if=none,id=%NVME_ID%" ^
 -device "nvme,serial=%NVME_SERIAL%,drive=%NVME_ID%"
set "QEMU_RC=%ERRORLEVEL%"

REM ===== 保留一份固定名字的副本, 方便写死 serial.log 的工具直接读最新一次 =====
if exist "%SERIAL_LOG%" copy /y "%SERIAL_LOG%" "%LOG_DIR%\serial_latest.log" >nul
if exist "%LOG_DIR%\serial_latest.log" echo Latest copy: "%LOG_DIR%\serial_latest.log"

echo.
echo QEMU exited with code %QEMU_RC%.
if "%DO_PAUSE%"=="1" pause
exit /b %QEMU_RC%

:: ------------------------------------------------------------
:: 失败处理
:: ------------------------------------------------------------
:fail
echo.
echo !!! ERROR: %ERR_MSG%
echo !!! Resolved paths are printed above. Override them in:
echo !!!   %REPO_ROOT%\local.cfg.bat  (template: local.cfg.example.bat)
echo.
if "%DO_PAUSE%"=="1" pause
exit /b 1

:: ------------------------------------------------------------
:: 打印一条路径 + 是否存在
:show_path
set "MARK=[OK]"
if not exist "%~2" set "MARK=[MISSING]"
echo   %~1 : %~2  %MARK%
exit /b 0

:: ------------------------------------------------------------
:: /initcfg : 生成一份本机 local.cfg.bat
::   只把 QEMU_ROOT 一项写成可编辑的实体行, 其余都从它推导.
:: ------------------------------------------------------------
:write_initcfg
set "CFG_FILE=%REPO_ROOT%\local.cfg.bat"
set "TAG=[OK]"
if not exist "%QEMU_ROOT%" set "TAG=[MISSING] -- fix the line below"

>"%CFG_FILE%" echo @echo off
>>"%CFG_FILE%" echo :: ============================================================
>>"%CFG_FILE%" echo :: local.cfg.bat -- generated by  Qemu_Boot.bat /initcfg
>>"%CFG_FILE%" echo ::
>>"%CFG_FILE%" echo :: Belongs to THIS machine, git-ignored, not synced.
>>"%CFG_FILE%" echo :: Verify after editing with:  Qemu_Boot.bat /dryrun
>>"%CFG_FILE%" echo :: Every line uses "if not defined", so a real environment
>>"%CFG_FILE%" echo :: variable still wins over this file.
>>"%CFG_FILE%" echo :: ============================================================
>>"%CFG_FILE%" echo.
>>"%CFG_FILE%" echo :: ---- 1. QEMU location: the only line you normally edit ----
>>"%CFG_FILE%" echo ::      resolved default : %QEMU_ROOT%  %TAG%
>>"%CFG_FILE%" echo if not defined QEMU_ROOT set "QEMU_ROOT=%QEMU_ROOT%"
>>"%CFG_FILE%" echo.
>>"%CFG_FILE%" echo :: ---- 2. All other paths are derived from QEMU_ROOT ----
>>"%CFG_FILE%" echo ::      Uncomment only if this machine has a different layout.
>>"%CFG_FILE%" echo :: if not defined QEMU_EXE   set "QEMU_EXE=%%QEMU_ROOT%%\qemu-system-x86_64.exe"
>>"%CFG_FILE%" echo :: if not defined VM_DIR     set "VM_DIR=%%QEMU_ROOT%%\path\to"
>>"%CFG_FILE%" echo :: if not defined OVMF_PATH  set "OVMF_PATH=%%VM_DIR%%\OVMF.fd"
>>"%CFG_FILE%" echo :: if not defined DISK_IMAGE set "DISK_IMAGE=%%VM_DIR%%\ubuntu-disk.qcow2"
>>"%CFG_FILE%" echo :: if not defined NVME_IMAGE set "NVME_IMAGE=%%VM_DIR%%\nvme.raw"
>>"%CFG_FILE%" echo :: if not defined HDA_DIR    set "HDA_DIR=%%QEMU_ROOT%%\path\OvmfTemp"
>>"%CFG_FILE%" echo :: if not defined LOG_DIR    set "LOG_DIR=%%QEMU_ROOT%%\path\Log"
>>"%CFG_FILE%" echo.
>>"%CFG_FILE%" echo :: ---- 3. Optional QEMU machine settings ----
>>"%CFG_FILE%" echo :: if not defined GPU_DEVICE   set "GPU_DEVICE=VGA,edid=on,xres=1600,yres=900"
>>"%CFG_FILE%" echo :: if not defined MEMORY       set "MEMORY=8192"
>>"%CFG_FILE%" echo :: if not defined CPU_TOPOLOGY set "CPU_TOPOLOGY=8,cores=8,sockets=1,threads=1"
>>"%CFG_FILE%" echo.
>>"%CFG_FILE%" echo :: ---- 4. Build toolchain (Edk_build.bat) ----
>>"%CFG_FILE%" echo ::      Unset => auto-detected by vswhere (VS2017 then VS2019 then VS2022)
>>"%CFG_FILE%" echo :: if not defined BUILD_TOOLCHAIN set "BUILD_TOOLCHAIN=VS2017"

echo.
echo Generated: "%CFG_FILE%"
echo Edit QEMU_ROOT if it is marked [MISSING], then check with: Qemu_Boot.bat /dryrun
exit /b 0

:: ------------------------------------------------------------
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
echo              (first run on a new machine: do this, edit, /dryrun)
echo    /dryrun   Print resolved paths and exit (do not start QEMU)
echo    /np       Do not pause on error / after QEMU exits
echo    /h  -h  --help  /help        Show this help
echo.
echo  Paths come from (highest priority first):
echo    1. environment variables (e.g. set QEMU_ROOT=D:\Tools\Qemu)
echo    2. local.cfg.bat in this folder (git-ignored, per machine)
echo    3. defaults derived from this script's location
echo ============================================================
echo.
exit /b %HELP_RC%
