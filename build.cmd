@echo off
rem Build on VS 18 BuildTools (MSVC 14.5x) with its bundled vcpkg; release-only overlay triplet
rem (fmt's debug variant fails on 14.5x). Usage: build.cmd [deploy mod folder]
call "C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\Auxiliary\Build\vcvars64.bat" >nul
set VCPKG_ROOT=C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools\VC\vcpkg
set SRC=%~dp0
if "%SRC:~-1%"=="\" set SRC=%SRC:~0,-1%
set OUT=%SRC%\build\release
set DEPLOY=
if not "%~1"=="" set DEPLOY="-DDEPLOY_FOLDER=%~1"
cmake -S "%SRC%" -B "%OUT%" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER=cl.exe ^
 "-DCMAKE_CXX_FLAGS=/permissive- /Zc:preprocessor /EHsc /MP /W4 -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE" ^
 "-DCMAKE_TOOLCHAIN_FILE=%VCPKG_ROOT%\scripts\buildsystems\vcpkg.cmake" ^
 -DVCPKG_TARGET_TRIPLET=x64-windows-static-md "-DVCPKG_OVERLAY_TRIPLETS=%SRC%\triplets" ^
 "-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreadedDLL" %DEPLOY%
if errorlevel 1 exit /b 1
cmake --build "%OUT%" --config Release
