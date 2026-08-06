@echo off
REM Chrome with software WebGL, for Flutter web development on a machine
REM without GPU passthrough.
REM
REM CanvasKit requires a WebGL context. Without a real GPU the hardware
REM context is lost repeatedly, which surfaces as
REM   LateInitializationError: Field '_handledContextLostEvent'
REM thrown from Flutter's own engine (canvaskit/surface.dart) — not app code.
REM SwiftShader renders WebGL on the CPU instead: slower, but it does not
REM drop the context.
REM
REM Chrome is invoked directly rather than via `start` so the process stays
REM attached — Flutter manages it and reads its debugging port.
REM
REM Usage (from the app directory):
REM   set CHROME_EXECUTABLE=%CD%\tool\chrome-software-gl.bat
REM   flutter run -d chrome
"C:\Program Files\Google\Chrome\Application\chrome.exe" --use-angle=swiftshader --use-gl=angle --enable-unsafe-swiftshader --disable-gpu-watchdog %*
