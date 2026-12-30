@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "REPO_ROOT=%~dp0"
set "REPO_ROOT=%REPO_ROOT:~0,-1%"
set "DSC_FILE="
set "DO_PAUSE=1"
set "DO_BUILD=1"
set "REBUILD=1"

:parse_args
if "%~1"=="" goto :main
set "ARG=%~1"
shift
for %%A in (/h -h --help /? /help -help) do if /i "%ARG%"=="%%A" goto :help
for %%A in (/np -np) do if /i "%ARG%"=="%%A" (set "DO_PAUSE=0" & goto :parse_args)
for %%A in (/dryrun -dryrun) do if /i "%ARG%"=="%%A" (set "DO_BUILD=0" & goto :parse_args)
if /i "%ARG%"=="/skiprebuild" (set "REBUILD=0" & goto :parse_args)

if defined DSC_FILE (
    echo ERROR: Specify only one build target.
    exit /b 1
)
if "%ARG%"=="1" set "DSC_FILE=OvmfPkg\OvmfPkgX64.dsc"
if "%ARG%"=="2" set "DSC_FILE=EmulatorPkg\EmulatorPkg.dsc"
if "%ARG%"=="3" set "DSC_FILE=VladPkg\VladPkg.dsc"
if /i "%ARG:~-4%"==".dsc" set "DSC_FILE=%ARG%"
if defined DSC_FILE goto :parse_args
echo ERROR: Invalid option or target "%ARG%". See Edk_build.bat /h.
exit /b 1

:main
if exist "%REPO_ROOT%\local.cfg.bat" call "%REPO_ROOT%\local.cfg.bat"
set "WORKSPACE=%REPO_ROOT%"
set "PACKAGES_PATH=%WORKSPACE%\edk2"
set "BUILD_ARCH=X64"
set "BUILD_FLAGS=-D DEBUG_ON_SERIAL_PORT"
set "SETUP_LOG=%TEMP%\edk2_edksetup_%RANDOM%_%RANDOM%.log"
if not defined DSC_FILE set "DSC_FILE=OvmfPkg\OvmfPkgX64.dsc"

rem Accept paths relative to the repository or edk2, and absolute paths.
if exist "%WORKSPACE%\%DSC_FILE%" set "DSC_FILE=%WORKSPACE%\%DSC_FILE%"
pushd "%PACKAGES_PATH%" 2>nul
if errorlevel 1 (
    echo ERROR: Cannot enter "%PACKAGES_PATH%".
    goto :fail
)
call :run_build
set "BUILD_RC=%ERRORLEVEL%"
popd
if "%BUILD_RC%"=="0" exit /b 0
if "%DO_PAUSE%"=="1" pause
exit /b %BUILD_RC%

:fail
if "%DO_PAUSE%"=="1" pause
exit /b 1

:run_build
if not exist "%DSC_FILE%" (
    echo ERROR: DSC file not found: "%DSC_FILE%".
    exit /b 1
)
if exist "%DSC_FILE%\*" (
    echo ERROR: Expected a DSC file, got a directory: "%DSC_FILE%".
    exit /b 1
)
if not defined BUILD_TOOLCHAIN call :detect_toolchain
echo ==== EDK II build settings ====
echo   WORKSPACE       = "%WORKSPACE%"
echo   PACKAGES_PATH   = "%PACKAGES_PATH%"
echo   DSC_FILE        = "%DSC_FILE%"
echo   BUILD_ARCH      = %BUILD_ARCH%
echo   BUILD_TOOLCHAIN = "%BUILD_TOOLCHAIN%"
echo   BUILD_FLAGS     = %BUILD_FLAGS%
echo   BaseTools rebuild = %REBUILD%
if "%DO_BUILD%"=="0" exit /b 0

echo Setup log: "%SETUP_LOG%"
call :setup
if errorlevel 1 exit /b 1
if "%REBUILD%"=="1" (
    call :setup rebuild
    if errorlevel 1 exit /b 1
)

rem The EDK II Windows wrapper is itself a batch file. CALL returns here.
call build -a %BUILD_ARCH% -t "%BUILD_TOOLCHAIN%" -p "%DSC_FILE%" %BUILD_FLAGS%
set "BUILD_RC=%ERRORLEVEL%"
if not "%BUILD_RC%"=="0" (
    echo ERROR: Build failed for "%DSC_FILE%" with code %BUILD_RC%.
    exit /b %BUILD_RC%
)
echo Build succeeded: "%DSC_FILE%"
call :copy_ovmf
exit /b %ERRORLEVEL%

:copy_ovmf
rem Only platforms declaring an OVMF flash device produce OVMF.fd.
set "OUTPUT_DIR="
set "FDF_FILE="
for /f "usebackq tokens=1,2 delims== " %%A in (`findstr /i "OUTPUT_DIRECTORY FLASH_DEFINITION" "%DSC_FILE:/=\%"`) do (
    if /i "%%A"=="OUTPUT_DIRECTORY" set "OUTPUT_DIR=%%B"
    if /i "%%A"=="FLASH_DEFINITION" set "FDF_FILE=%%B"
)
if not defined FDF_FILE exit /b 0
if not exist "%FDF_FILE%" exit /b 0
findstr /i /l /c:"[FD.OVMF]" "%FDF_FILE:/=\%" >nul
if errorlevel 1 exit /b 0

rem Use the active target, never a stale image from another configuration.
if not defined CONF_PATH set "CONF_PATH=%PACKAGES_PATH%\Conf"
set "OVMF_TARGET="
for /f "usebackq tokens=1,2 delims== " %%A in (`findstr /i "TARGET" "%CONF_PATH%\target.txt"`) do (
    if /i "%%A"=="TARGET" set "OVMF_TARGET=%%B"
)
if not defined OVMF_TARGET (
    echo ERROR: Cannot determine TARGET from "%CONF_PATH%\target.txt".
    exit /b 1
)
set "OVMF_FD=%WORKSPACE%\%OUTPUT_DIR:/=\%\%OVMF_TARGET%_%BUILD_TOOLCHAIN%\FV\OVMF.fd"
if not exist "%OVMF_FD%" (
    echo ERROR: Firmware not found: "%OVMF_FD%".
    exit /b 1
)
copy /b /y "%OVMF_FD%" "%REPO_ROOT%\OVMF.fd" >nul
if errorlevel 1 (
    echo ERROR: Cannot copy "%OVMF_FD%" to "%REPO_ROOT%\OVMF.fd".
    exit /b 1
)
echo Firmware copied to "%REPO_ROOT%\OVMF.fd".
exit /b 0

:setup
echo Running edksetup.bat %1 ...
>>"%SETUP_LOG%" echo ==== edksetup.bat %1 ====
call edksetup.bat %1 >>"%SETUP_LOG%" 2>&1
if not errorlevel 1 exit /b 0
if exist "%SETUP_LOG%" type "%SETUP_LOG%"
echo ERROR: edksetup.bat %1 failed. See "%SETUP_LOG%".
exit /b 1

:detect_toolchain
rem Preserve VS2017, VS2019, VS2022 preference and legacy fallback.
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" set "VSWHERE=%ProgramFiles%\Microsoft Visual Studio\Installer\vswhere.exe"
set "VS_MAJOR_15="
set "VS_MAJOR_16="
set "VS_MAJOR_17="
if exist "%VSWHERE%" for /f "usebackq tokens=1 delims=." %%V in (`"%VSWHERE%" -all -products * -property installationVersion`) do set "VS_MAJOR_%%V=1"
set "BUILD_TOOLCHAIN=VS2017"
if defined VS_MAJOR_17 set "BUILD_TOOLCHAIN=VS2022"
if defined VS_MAJOR_16 set "BUILD_TOOLCHAIN=VS2019"
if defined VS_MAJOR_15 set "BUILD_TOOLCHAIN=VS2017"
exit /b 0

:help
echo Usage: Edk_build.bat [1 ^| 2 ^| 3 ^| path.dsc] [/dryrun] [/skiprebuild] [/np]
echo   1  OvmfPkg\OvmfPkgX64.dsc (default)
echo   2  EmulatorPkg\EmulatorPkg.dsc
echo   3  VladPkg\VladPkg.dsc
echo   /dryrun       Check the DSC and show settings without building.
echo   /skiprebuild  Skip BaseTools rebuild if tools are already built.
echo   /np           Do not pause on build failure.
echo   /h            Show help.
echo Set BUILD_TOOLCHAIN in the environment or local.cfg.bat to override detection.
echo Successful OVMF builds also copy OVMF.fd to the repository root.
exit /b 0
