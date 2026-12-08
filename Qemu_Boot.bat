@echo off
chcp 65001 >nul
title QEMU Linux VM Auto Boot V1.0

REM =============================================
REM 可配置变量 - 根据需要修改这些值
REM =============================================

REM QEMU可执行文件路径
set QEMU_EXE=D:\BIOS\Uefi_Edk2\Qemu\qemu-system-x86_64.exe

REM 机器类型和固件
set MACHINE_TYPE=q35
set OVMF_PATH=D:\BIOS\Uefi_Edk2\Qemu\path\to\OVMF.fd
set HDA_PATH=fat:rw:E:\OvmfTemp

REM 内存和CPU配置
set MEMORY=8192
set CPU_TOPOLOGY=8,cores=8,sockets=1,threads=1

REM 主磁盘镜像
set DISK_IMAGE=D:\BIOS\Uefi_Edk2\Qemu\path\to\ubuntu-disk.qcow2
set DISK_FORMAT=qcow2

REM 显示配置
set VGA_TYPE=virtio
set GPU_DEVICE=virtio-gpu-pci

REM 网络配置
set NET_TYPE=user,id=net0
set NET_DEVICE=e1000,netdev=net0

REM USB和音频配置
set USB_CONTROLLER=qemu-xhci,id=xhci
set AUDIO_DEVICE=AC97
set USB_TABLET=usb-tablet

REM 串口日志 - 每次运行生成独立文件, 不覆盖上一次的 log
REM 文件名格式: serial_<yyyyMMdd_HHmmss>.log
set "LOG_DIR=D:\BIOS\Uefi_Edk2\Qemu\path\Log"
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%"
REM 时间戳用 PowerShell 取, 避免 %date%/%time% 受区域格式影响(小时<10时是空格)
set "STAMP="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"`) do set "STAMP=%%i"
if not defined STAMP set "STAMP=%RANDOM%"
set "SERIAL_LOG=%LOG_DIR%\serial_%STAMP%.log"
echo Serial log: "%SERIAL_LOG%"

REM NVMe存储配置
set NVME_IMAGE=D:\BIOS\Uefi_Edk2\Qemu\path\to\nvme.raw
set NVME_ID=nvm
set NVME_SERIAL=deadbeef

echo Starting QEMU Virtual Machine...
echo.

REM =============================================
REM 检查BIOS是否存在
REM =============================================
if not exist "%OVMF_PATH%" (
    echo !!!WARNING: OVMF.fd _BIOS not exist
    pause
)
REM =============================================
REM 检查OS是否存在
REM =============================================
if not exist "%DISK_IMAGE%" (
    echo !!!WARNING: OS Image not exist
    pause
)

REM =============================================
REM 启动虚拟机
REM =============================================

REM 切换到QEMU目录 - 修正路径问题
cd /d "F:\Program Files\qemu"
echo Current directory: %CD%
echo.

echo Starting QEMU...
echo.

REM 执行QEMU命令
"%QEMU_EXE%" ^
 -machine %MACHINE_TYPE% ^
 -pflash "%OVMF_PATH%" ^
 -hda %HDA_PATH% ^
 -m %MEMORY% ^
 -smp %CPU_TOPOLOGY% ^
 -drive "file=%DISK_IMAGE%,format=%DISK_FORMAT%" ^
 -vga %VGA_TYPE% ^
 -netdev %NET_TYPE%  ^
 -device %NET_DEVICE% ^
 -device %AUDIO_DEVICE% ^
 -usb ^
 -device %USB_TABLET% ^
 -chardev "stdio,id=char0,logfile=%SERIAL_LOG%,signal=off" ^
 -serial chardev:char0 ^
 -drive "file=%NVME_IMAGE%,if=none,id=%NVME_ID%" ^
 -device "nvme,serial=%NVME_SERIAL%,drive=%NVME_ID%"

REM ===== 保留一份固定名字的副本, 方便写死 serial.log 的工具直接读最新一次 =====
if exist "%SERIAL_LOG%" copy /y "%SERIAL_LOG%" "%LOG_DIR%\serial_latest.log" >nul
if exist "%LOG_DIR%\serial_latest.log" echo Latest copy: "%LOG_DIR%\serial_latest.log"

REM ==================Stop=======================
pause