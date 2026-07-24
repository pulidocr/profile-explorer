@echo off
setlocal

rem Ensure batch scripts in the current directory can be invoked with a plain
rem "call name.cmd". Modern Visual Studio developer command prompts set
rem NoDefaultCurrentDirectoryInExePath=1, which stops cmd from searching the
rem current directory and breaks the relative "call build-external.cmd" and the
rem nested script calls below.
set "NoDefaultCurrentDirectoryInExePath="

set _BUILD_TARGET="src\ProfileExplorerUI\ProfileExplorerUI.csproj"
set _FRAMEWORK_PATH=net8.0-windows
set _PROFILER_PATH="src\ManagedProfiler"
set _EXTERNALS_PATH="src\external"
set _RESOURCES_PATH="resources"

if "%1"=="" (
    echo "Usage: build.bat [debug|release]"
	echo "Defaulting to Release mode..."
)

set _CONFIG=%1

if /I "%_CONFIG%"=="debug" (
	set _BUILD_CONFIG=Debug
    echo Building in Debug mode...
) else if /I "%_CONFIG%"=="release" (
	set _BUILD_CONFIG=Release
    echo Building in Release mode...
) else (
    set _BUILD_CONFIG=Release
    echo Building in Release mode...
)

set _OUT_PATH="src\ProfileExplorerUI\bin\%_BUILD_CONFIG%\%_FRAMEWORK_PATH%"
echo %_OUT_PATH%

rem Update git submodules for external projects
git submodule update --init --recursive

rem Build main project
dotnet restore %_BUILD_TARGET%
dotnet build -c %_BUILD_CONFIG% %_BUILD_TARGET% /p:Platform=AnyCPU

rem Locate the latest Visual Studio install that has the C++ (MSVC) build tools.
rem Using -latest ensures we pick the newest MSVC toolset instead of an older one
rem that may also be installed side-by-side.
set _VSWHERE="C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist %_VSWHERE% (
    echo ERROR: vswhere.exe not found. Install Visual Studio 2022 or later with the "Desktop development with C++" workload.
    exit /b 1
)

set _VS=
for /f "usebackq delims=" %%i in (`%_VSWHERE% -latest -prerelease -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set _VS=%%i

if "%_VS%"=="" (
    echo ERROR: No Visual Studio install with the C++ MSVC build tools was found.
    echo Install Visual Studio 2022 or later with the "Desktop development with C++" workload.
    exit /b 1
)

set _VS_ENV=%_VS%\VC\Auxiliary\Build\vcvars64.bat
if not exist "%_VS_ENV%" (
    echo ERROR: vcvars64.bat not found at "%_VS_ENV%".
    exit /b 1
)
call "%_VS_ENV%"

rem Build external projects
pushd %_EXTERNALS_PATH%
call build-external.cmd
popd

rem Build managed profiler
msbuild %_PROFILER_PATH%\ManagedProfiler.vcxproj /t:Rebuild /p:Configuration=Release /p:Platform=x64

rem Copy over native DLLs and other resources
xcopy %_RESOURCES_PATH% %_OUT_PATH% /i /c /e /y
xcopy %_EXTERNALS_PATH%\config6 %_OUT_PATH% /i /c /y
xcopy %_EXTERNALS_PATH%\*.dll %_OUT_PATH% /i /c /y
xcopy %_EXTERNALS_PATH%\tree-sitter\build\*.dll %_OUT_PATH% /i /c /y
copy %_EXTERNALS_PATH%\capstone\build\Release\capstone.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\build\cmd\dot\Release\dot.exe %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\build\lib\cdt\Release\cdt.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\build\lib\cgraph\Release\cgraph.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\build\lib\gvc\Release\gvc.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\build\lib\pathplan\Release\pathplan.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\build\lib\xdot\Release\xdot.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\build\plugin\core\Release\gvplugin_core.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\build\plugin\dot_layout\Release\gvplugin_dot_layout.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\windows\dependencies\libraries\vcpkg\installed\x64-windows\bin\zlib1.dll %_OUT_PATH%
copy %_EXTERNALS_PATH%\graphviz\windows\dependencies\libraries\vcpkg\installed\x64-windows\bin\libexpat.dll %_OUT_PATH%

rem Register msdia140.dll (used for PDB/DIA symbol handling).
rem Registration writes to the registry and may require an elevated prompt;
rem a failure here does not affect the produced build output.
set "_MSDIA=%_OUT_PATH:"=%\msdia140.dll"
regsvr32 /s "%_MSDIA%"
if errorlevel 1 echo NOTE: Could not register msdia140.dll - re-run from an Administrator prompt if DIA/symbol features are needed. The build itself completed.

echo Build completed.
exit /b 0