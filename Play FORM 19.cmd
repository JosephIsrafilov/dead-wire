@echo off
setlocal
rem Use the build with the GDScript shutdown fix; never fall back to 4.7.x.
if not defined DEAD_WIRE_GODOT_FIXED set "DEAD_WIRE_GODOT_FIXED=%USERPROFILE%\Desktop\Godot_4.8_dev7\Godot_v4.8-dev7_win64.exe"
if not exist "%DEAD_WIRE_GODOT_FIXED%" (
    echo Godot 4.8-dev7 was not found. Set DEAD_WIRE_GODOT_FIXED to the patched Godot executable. 1>&2
    exit /b 2
)
"%DEAD_WIRE_GODOT_FIXED%" --path "%~dp0." %*
exit /b %errorlevel%
