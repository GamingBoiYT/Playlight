@echo off
rem Builds the portable Playlight-windows-x64.zip. Run from the desktop\ folder
rem with the Qt bin folder on PATH.
setlocal enableDelayedExpansion

set ROOT=%cd%
set BUILD=%ROOT%\build\windows
set DEPLOY=%ROOT%\build\deploy
set OUT=%ROOT%\build\out
mkdir "%BUILD%" "%DEPLOY%" "%OUT%" || exit /b 1

call "%ROOT%\scripts\find-vswhere.bat" || exit /b 1
for /f "usebackq delims=" %%i in (`%VSWHERE% -latest -property installationPath`) do call "%%i\VC\Auxiliary\Build\vcvarsall.bat" AMD64
for /f "usebackq delims=" %%i in (`%VSWHERE% -latest -find VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT`) do set VC_REDIST=%%i

for /f "delims=" %%i in ('where qmake.exe') do if not defined QT_BIN set QT_BIN=%%~dpi
set JOM=nmake.exe
if exist "%QT_BIN%..\..\..\Tools\QtCreator\bin\jom\jom.exe" set JOM="%QT_BIN%..\..\..\Tools\QtCreator\bin\jom\jom.exe"

set CFLAGS=/GL
set CXXFLAGS=/GL
set LDFLAGS=/LTCG

pushd "%BUILD%"
qmake.exe "%ROOT%\moonlight-qt.pro" || exit /b 1
%JOM% release || exit /b 1
popd

copy "%ROOT%\libs\windows\lib\x64\*.dll" "%DEPLOY%" || exit /b 1
copy "%BUILD%\AntiHooking\release\AntiHooking.dll" "%DEPLOY%" || exit /b 1
copy "%ROOT%\app\SDL_GameControllerDB\gamecontrollerdb.txt" "%DEPLOY%" || exit /b 1

windeployqt.exe --dir "%DEPLOY%" --release --qmldir "%ROOT%\app\gui" --no-opengl-sw --no-compiler-runtime --no-sql --no-system-d3d-compiler --no-system-dxc-compiler --skip-plugin-types qmltooling,generic --no-ffmpeg --force-openssl "%BUILD%\app\release\Playlight.exe" || exit /b 1
if exist "%DEPLOY%\icuuc.dll" del "%DEPLOY%\icuuc.dll"

copy "%VC_REDIST%\*.dll" "%DEPLOY%" || exit /b 1
copy "%BUILD%\app\release\Playlight.exe" "%DEPLOY%" || exit /b 1

rem The files sit at the top of the zip: the updater unpacks straight over the app folder
pushd "%DEPLOY%"
7z a -tzip "%OUT%\Playlight-windows-x64.zip" * || exit /b 1
popd
