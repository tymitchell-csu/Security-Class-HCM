
@echo off
setlocal ENABLEDELAYEDEXPANSION

REM ============================================================
REM EdgeURLSelector — One-file EXE build script (Windows)
REM - Uses system Python (no venv)
REM - Installs/updates PyInstaller
REM - Auto-generates a simple, clean icon via PowerShell
REM - Builds clean, windowed, one-file EXE
REM ============================================================

cd /d "%~dp0"

set APP_NAME=EdgeURLSelector
set APP_ENTRY=EdgeURLSelector.py
set ASSETS_DIR=assets
set ICON_PNG=%ASSETS_DIR%\icon_256.png
set ICON_ICO=%ASSETS_DIR%\EdgeURLSelector.ico

REM ---------------------------
REM Python command selection
REM ---------------------------
where python >nul 2>&1
if %errorlevel% neq 0 (
    where py >nul 2>&1
    if %errorlevel% neq 0 (
        echo [ERROR] Neither 'python' nor 'py' found on PATH.
        exit /b 1
    ) else (
        set PY_CMD=py
    )
) else (
    set PY_CMD=python
)

REM ---------------------------
REM Checks
REM ---------------------------
for /f "delims=" %%V in ('%PY_CMD% -c "import sys; print(sys.version)"') do set PY_VER=%%V
echo [INFO] Python version: %PY_VER%

if not exist "%APP_ENTRY%" (
    echo [ERROR] Entry file "%APP_ENTRY%" not found in "%cd%".
    exit /b 1
)

REM ---------------------------
REM Upgrade pip & install PyInstaller
REM ---------------------------
echo [INFO] Upgrading pip ...
%PY_CMD% -m pip install --upgrade pip || (echo [ERROR] Pip upgrade failed.& exit /b 1)

echo [INFO] Installing/Updating PyInstaller ...
%PY_CMD% -m pip install --upgrade pyinstaller || (echo [ERROR] PyInstaller install/update failed.& exit /b 1)

REM ---------------------------
REM Generate icon (PNG -> ICO) via PowerShell
REM ---------------------------
if not exist "%ASSETS_DIR%" md "%ASSETS_DIR%"

echo [INFO] Generating icon PNG and ICO ...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$ErrorActionPreference='Stop';" ^
  "Add-Type -AssemblyName System.Drawing;" ^
  "$size=256;" ^
  "$bmp=New-Object System.Drawing.Bitmap($size,$size,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb);" ^
  "$g=[System.Drawing.Graphics]::FromImage($bmp);" ^
  "$g.SmoothingMode='AntiAlias'; $g.TextRenderingHint=[System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit;" ^
  "$bg=[System.Drawing.Color]::FromArgb(0,103,192);" ^
  "$g.Clear($bg);" ^
  "$brush=[System.Drawing.SolidBrush]::new([System.Drawing.Color]::White);" ^
  "$font=New-Object System.Drawing.Font('Segoe UI Semibold', 140,[System.Drawing.FontStyle]::Bold,[System.Drawing.GraphicsUnit]::Pixel);" ^
  "$fmt=New-Object System.Drawing.StringFormat; $fmt.Alignment='Center'; $fmt.LineAlignment='Center';" ^
  "$g.DrawString('E',$font,$brush,([System.Drawing.RectangleF]::new(0,0,$size,$size)),$fmt);" ^
  "$g.Dispose();" ^
  "$bmp.Save('%ICON_PNG%',[System.Drawing.Imaging.ImageFormat]::Png);" ^
  "$png=[IO.File]::ReadAllBytes('%ICON_PNG%');" ^
  "$ms=New-Object IO.MemoryStream;" ^
  "$bw=New-Object IO.BinaryWriter($ms);" ^
  "$bw.Write([byte]0); $bw.Write([byte]0);        # reserved" ^
  "$bw.Write([byte]1); $bw.Write([byte]0);        # type=1 (icon)" ^
  "$bw.Write([byte]1); $bw.Write([byte]0);        # count=1" ^
  "$bw.Write([byte]0); $bw.Write([byte]0);        # width=0 -> 256" ^
  "$bw.Write([byte]0); $bw.Write([byte]0);        # height=0 -> 256" ^
  "$bw.Write([byte]0); $bw.Write([byte]0);        # palette/reserved" ^
  "$bw.Write([byte]0); $bw.Write([byte]0);        # planes (0)" ^
  "$bw.Write([byte]0); $bw.Write([byte]0);        # bitcount (0 for PNG)" ^
  "$sizeBytes=[BitConverter]::GetBytes([int]$png.Length);" ^
  "$offset=[BitConverter]::GetBytes([int]22);" ^
  "$bw.Write($sizeBytes); $bw.Write($offset);" ^
  "$bw.Write($png);" ^
  "$bw.Flush(); [IO.File]::WriteAllBytes('%ICON_ICO%',$ms.ToArray());" ^
  "$bw.Dispose(); $ms.Dispose();"

if %errorlevel% neq 0 (
    echo [ERROR] Icon generation failed.
    exit /b 1
)

REM ---------------------------
REM Clean previous build output
REM ---------------------------
echo [INFO] Cleaning previous build artifacts ...
if exist build rd /s /q build
if exist dist rd /s /q dist
if exist "%APP_NAME%.spec" del /q "%APP_NAME%.spec"

REM ---------------------------
REM Build EXE (onefile & windowed)
REM ---------------------------
echo [INFO] Building %APP_NAME% ...
pyinstaller --onefile --windowed --clean --noconfirm --name "%APP_NAME%" --icon "%ICON_ICO%" "%APP_ENTRY%"
if %errorlevel% neq 0 (
    echo [ERROR] Build failed. See the PyInstaller output above for details.
    exit /b 1
)

echo.
echo [SUCCESS] Build complete.
echo          Output: .\dist\%APP_NAME%.exe
echo.

endlocal
