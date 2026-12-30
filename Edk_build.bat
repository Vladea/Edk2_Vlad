@echo off
:: ============================================================
:: EDK II Smart Build Script
:: ------------------------------------------------------------
::   Edk_build.bat              -> Build default (OvmfPkgX64)
::   Edk_build.bat 1            -> OvmfPkg\OvmfPkgX64.dsc
::   Edk_build.bat 2            -> EmulatorPkg\EmulatorPkg.dsc
::   Edk_build.bat 3            -> VladPkg\VladPkg.dsc
::   Edk_build.bat <xxx.dsc>    -> Build the given DSC
::   Edk_build.bat /h           -> Show help, no build
::   Edk_build.bat /dryrun      -> Print resolved settings, no build
::   ... [/np]                  -> Do not pause when build fails
::
::  Machine-local settings: put them in local.cfg.bat next to
::  this script (git-ignored; template = local.cfg.example.bat)
::  instead of editing this file.
:: ============================================================

chcp 65001 >nul
setlocal EnableExtensions

:: ------------------------------------------------------------
:: REPO_ROOT = directory of this script (not %CD%),
:: so it works from any cwd (VSCode terminal, explorer, ...)
:: ------------------------------------------------------------
set "REPO_ROOT=%~dp0"
if "%REPO_ROOT:~-1%"=="\" set "REPO_ROOT=%REPO_ROOT:~0,-1%"
set "SCRIPT_DIR=%REPO_ROOT%"

:: Machine-local overrides (not in git), loaded before defaults
if exist "%REPO_ROOT%\local.cfg.bat" call "%REPO_ROOT%\local.cfg.bat"

set "DSC_FILE="
set "DO_PAUSE=1"
set "DO_BUILD=1"
set "ERR_MSG="
set "SETUP_LOG=%TEMP%\edk2_edksetup_last.log"

:: ------------------------------------------------------------
:: Argument parsing
:: ------------------------------------------------------------
:parse_args
if "%~1"=="" goto args_done
set "ARG=%~1"
shift

if /I "%ARG%"=="1" ( set "DSC_FILE=OvmfPkg\OvmfPkgX64.dsc" & goto parse_args )
if /I "%ARG%"=="2" ( set "DSC_FILE=EmulatorPkg\EmulatorPkg.dsc" & goto parse_args )
if /I "%ARG%"=="3" ( set "DSC_FILE=VladPkg\VladPkg.dsc" & goto parse_args )
if /I "%ARG%"=="/np" ( set "DO_PAUSE=0" & goto parse_args )
if /I "%ARG%"=="-np" ( set "DO_PAUSE=0" & goto parse_args )
if /I "%ARG%"=="/dryrun" ( set "DO_BUILD=0" & goto parse_args )
if /I "%ARG%"=="-dryrun" ( set "DO_BUILD=0" & goto parse_args )

if /I "%ARG%"=="/h"     goto show_help
if /I "%ARG%"=="-h"     goto show_help
if /I "%ARG%"=="--help" goto show_help
if /I "%ARG%"=="/?"     goto show_help
if /I "%ARG%"=="/help"  goto show_help
if /I "%ARG%"=="-help"  goto show_help

:: Unknown target number (/[0-9]+/) ?
echo(%ARG%|findstr /r "^[0-9][0-9]*$" >nul
if not errorlevel 1 (
    echo ERROR: unknown target number "%ARG%".
    echo.
    goto show_help
)

:: Unknown option (starts with / or -) ?
echo(%ARG%|findstr /b /r "[/-]" >nul
if not errorlevel 1 (
    echo ERROR: unknown option "%ARG%".
    echo.
    goto show_help
)

:: Otherwise: treat as a custom DSC path
set "DSC_FILE=%ARG%"
goto parse_args

:args_done
if not defined DSC_FILE set "DSC_FILE=OvmfPkg\OvmfPkgX64.dsc"

echo [1/6] Setting workspace...
set "WORKSPACE=%SCRIPT_DIR%"
set "PACKAGES_PATH=%WORKSPACE%\edk2"
echo   WORKSPACE: %WORKSPACE%
echo   PACKAGES_PATH: %PACKAGES_PATH%

:: Allow DSC path relative to WORKSPACE (e.g. edk2\OvmfPkg\OvmfPkgX64.dsc)
if exist "%WORKSPACE%\%DSC_FILE%" set "DSC_FILE=%WORKSPACE%\%DSC_FILE%"

echo [2/6] Entering edk2 directory...
pushd "%WORKSPACE%\edk2" 2>nul
if errorlevel 1 (
    set "ERR_MSG=edk2 directory not found: %WORKSPACE%\edk2"
    goto fail
)

:: Verify DSC file exists (relative to edk2 now)
if not exist "%DSC_FILE%" (
    set "ERR_MSG=DSC file not found: %DSC_FILE%"
    goto fail
)

:: ------------------------------------------------------------
:: Build configuration
:: ------------------------------------------------------------
set "BUILD_ARCH=X64"
set "BUILD_FLAGS=-D DEBUG_ON_SERIAL_PORT"

:: Toolchain: may be preset by env or local.cfg.bat. Otherwise
:: auto-detect with vswhere: VS2017 > VS2019 > VS2022 (keeping
:: VS2017 first so Build/<Pkg>/DEBUG_VS2017 and the OVMF.fd path
:: used by Qemu_Boot.bat stay unchanged).
if not defined BUILD_TOOLCHAIN call :detect_toolchain

if "%DO_BUILD%"=="0" (
    echo.
    echo ============================================================
    echo  /dryrun: resolved settings ^(no build performed^)
    echo ============================================================
    echo   REPO_ROOT       : %REPO_ROOT%
    echo   WORKSPACE       : %WORKSPACE%
    echo   PACKAGES_PATH   : %PACKAGES_PATH%
    echo   DSC_FILE        : %DSC_FILE%
    echo   BUILD_ARCH      : %BUILD_ARCH%
    echo   BUILD_TOOLCHAIN : %BUILD_TOOLCHAIN%
    echo   BUILD_FLAGS     : %BUILD_FLAGS%
    echo ============================================================
    popd
    exit /b 0
)

echo [3/6] Initializing build environment...
call edksetup.bat >"%SETUP_LOG%" 2>&1
if errorlevel 1 (
    echo   ---- edksetup.bat output ----
    type "%SETUP_LOG%"
    echo   -----------------------------
    set "ERR_MSG=edksetup.bat failed"
    goto fail
)

echo [4/6] Rebuilding base tools...
call edksetup.bat rebuild >"%SETUP_LOG%" 2>&1
if errorlevel 1 (
    echo   ---- edksetup.bat rebuild output ----
    type "%SETUP_LOG%"
    echo   ------------------------------------
    set "ERR_MSG=BaseTools rebuild failed (edksetup.bat rebuild)"
    goto fail
)

echo [5/6] Build target: %DSC_FILE%

:: ------------------------------------------------------------
:: Build execution
:: ------------------------------------------------------------
echo [6/6] Starting build...
echo   Architecture: %BUILD_ARCH%
echo   Toolchain: %BUILD_TOOLCHAIN%
echo   Flags: %BUILD_FLAGS%
echo.

build -a %BUILD_ARCH% -t %BUILD_TOOLCHAIN% -p "%DSC_FILE%" %BUILD_FLAGS%
if errorlevel 1 (
    set "ERR_MSG=Build failed: %DSC_FILE%"
    goto fail
)

echo.
echo ============================================================
echo  Build SUCCEEDED: %DSC_FILE%
echo ============================================================
popd
exit /b 0

:: ------------------------------------------------------------
:: Failure handler: keep the window open so errors stay visible
:: ------------------------------------------------------------
:fail
echo.
echo ============================================================
echo  ERROR: %ERR_MSG%
echo  Compiler errors (if any) are printed above this line.
echo ============================================================
echo.
if "%DO_PAUSE%"=="1" (
    echo Press any key to close this window . . .
    pause >nul
)
popd 2>nul
exit /b 1

:: ------------------------------------------------------------
:: Help
:: ------------------------------------------------------------
:show_help
echo.
echo ============================================================
echo  Edk_build.bat - EDK II build helper
echo ============================================================
echo  Usage:
echo    Edk_build.bat [number ^| dsc_path] [/np] [/dryrun]
echo.
echo  Target numbers:
echo    1    OvmfPkg\OvmfPkgX64.dsc     (default when no argument)
echo    2    EmulatorPkg\EmulatorPkg.dsc
echo    3    VladPkg\VladPkg.dsc
echo.
echo  Options:
echo    /h  -h  --help  /?  /help    Show this help and exit (no build)
echo    /np  -np                     Do not pause when the build fails
echo    /dryrun                      Print resolved settings, no build
echo.
echo  Machine-local settings:
echo    local.cfg.bat   (git-ignored, template local.cfg.example.bat)
echo    e.g. BUILD_TOOLCHAIN=VS2022, NASM_PREFIX, IASL_PREFIX
echo.
echo  Custom DSC:
echo    Edk_build.bat OvmfPkg\OvmfPkgX64.dsc
echo    Edk_build.bat D:\BIOS\Uefi_Edk2\Edk2_Vlad\edk2\VladPkg\VladPkg.dsc
echo.
echo  Examples:
echo    Edk_build.bat          Build OVMF X64 (default)
echo    Edk_build.bat 2        Build EmulatorPkg
echo    Edk_build.bat 3        Build VladPkg
echo    Edk_build.bat /h       Show help
echo.
echo  Note:
echo    OVMF builds (DSC under OvmfPkg) also copy
echo    Build\OvmfX64\^<TARGET^>_^<TOOLCHAIN^>\FV\OVMF.fd
echo    to the repo root as OVMF.fd.
echo ============================================================
echo.
exit /b 0

:: ------------------------------------------------------------
:: Subroutines
:: ------------------------------------------------------------
:detect_toolchain
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" set "VSWHERE=%ProgramFiles%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" goto :dt_default
for /f "usebackq tokens=1 delims=." %%v in (`"%VSWHERE%" -all -products * -property installationVersion`) do call :note_vs_major %%v
if defined VS_MAJOR_15 set "BUILD_TOOLCHAIN=VS2017"
if not defined BUILD_TOOLCHAIN if defined VS_MAJOR_16 set "BUILD_TOOLCHAIN=VS2019"
if not defined BUILD_TOOLCHAIN if defined VS_MAJOR_17 set "BUILD_TOOLCHAIN=VS2022"
if defined BUILD_TOOLCHAIN exit /b 0
:dt_default
set "BUILD_TOOLCHAIN=VS2017"
exit /b 0

:note_vs_major
set "VS_MAJOR_%1=1"
exit /b 0

:: ------------------------------------------------------------
:: Copy the OVMF firmware image produced by the build to the
:: repo root:  Build\OvmfX64\<TARGET>_<TOOLCHAIN>\FV\OVMF.fd
::            -> <REPO_ROOT>\OVMF.fd
:: <TARGET> is taken from edk2\Conf\target.txt (the build
:: command does not pass -b, so target.txt wins).
:: ------------------------------------------------------------
:copy_ovmf
set "OVMF_TARGET=DEBUG"
for /f "tokens=2 delims==" %%b in ('findstr /b /c:"TARGET " "%WORKSPACE%\edk2\Conf\target.txt" 2^>nul') do set "OVMF_TARGET=%%b"
set "OVMF_TARGET=%OVMF_TARGET: =%"
set "OVMF_FD=%WORKSPACE%\Build\OvmfX64\%OVMF_TARGET%_%BUILD_TOOLCHAIN%\FV\OVMF.fd"
if not exist "%OVMF_FD%" (
    echo   OVMF.fd not found: %OVMF_FD%
    echo   Skipping copy to repo root.
    exit /b 0
)
copy /y "%OVMF_FD%" "%REPO_ROOT%\OVMF.fd" >nul
if errorlevel 1 (
    echo   WARNING: failed to copy OVMF.fd to "%REPO_ROOT%\OVMF.fd"
    exit /b 0
)
echo   OVMF.fd copied to: %REPO_ROOT%\OVMF.fd
exit /b 0
