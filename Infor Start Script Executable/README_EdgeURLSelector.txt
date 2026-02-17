EdgeURLSelector — Packaging Instructions (Windows)
====================================================

This app lets you select multiple Infor CloudSuite URLs and open each in a maximized Microsoft Edge window, each with its own guest-like profile.

Files created:
- EdgeURLSelector.py — the complete single-file Python app
- build_exe.bat — helper script to package into a single EXE using PyInstaller

How to Build the Executable
---------------------------
1) Install Python 3.10+ (and ensure "python" and "pip" are on PATH).
2) Double-click or run from a terminal: build_exe.bat
   - The script installs PyInstaller and builds a single-file, windowed EXE.
3) The executable will be located at: .\\dist\\EdgeURLSelector.exe

Run-time Notes
--------------
- The app stores its configuration at: %APPDATA%\\EdgeURLSelector\\config.json
- If Edge is installed in a non-default location, update the path in the UI and click "Validate".
- Use "Select All" or pick individual URLs; click "Open Selected" to launch.

Optional: Manual Commands
-------------------------
If you prefer manual packaging, run:

    pip install pyinstaller
    pyinstaller --onefile --windowed --name EdgeURLSelector EdgeURLSelector.py

Advanced Options (Optional)
---------------------------
- Icon: add `--icon path\\to\\icon.ico`
- Clean build: add `--clean --noconfirm`
- Debugging: remove `--windowed` to show console logs

Security & Profiles
-------------------
- Each URL opens using a separate temporary profile directory under %TEMP% (EdgeGuestProfile_#).
- No credentials or cookies are reused between these temporary profiles.

