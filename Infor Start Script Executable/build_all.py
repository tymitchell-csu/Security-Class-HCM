
#!/usr/bin/env python3
import os
import sys
import subprocess
import shutil
from pathlib import Path

APP_NAME = "EdgeURLSelector"
APP_ENTRY = Path("EdgeURLSelector.py")
ASSETS_DIR = Path("assets")
ICON_ICO = ASSETS_DIR / f"{APP_NAME}.ico"

# NOTE: outer string uses triple SINGLE quotes to avoid conflicts with inner triple-double quotes.
EDGE_SELECTOR_SOURCE = r'''import subprocess
import time
import os
import json
import threading
import tkinter as tk
from tkinter import ttk, messagebox
from urllib.parse import urlparse

# ----------------------------
# Configuration & Persistence
# ----------------------------
DEFAULT_EDGE_PATH = r"C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe"
URLS = [
    "https://mingle-portal.inforcloudsuite.com/v2/AF5F3Z6N66Z5JHZF_PRD/7b10ad79-6a97-44e9-802e-78ab22ee8902?favoriteContext=https://fin-af5f3z6n66z5jhzf-prd.inforcloudsuite.com/fsm/Payables/page/PayablesVendorsUX1?csk.lidkey=f08e535f959830a0683f848c390409e5%26menu=Payables.Vendors%26selectedPanel=Dashboard%26LogicalId=lid%253A%252F%252Finfor.fsm.fsm&LogicalId=lid://infor.fsm.fsm",
    "https://mingle-portal.inforcloudsuite.com/v2/AF5F3Z6N66Z5JHZF_TST/16d5e21e-b15e-4fc5-bb9d-80888a1f280f?favoriteContext=https://fin-af5f3z6n66z5jhzf-tst.inforcloudsuite.com/fsm/GlobalLedger/report/catalog?requestType=reportCatalog%26csk.lidkey=f08e535f959830a0683f848c390409e5%26selectedPanel=printfiles%26LogicalId=lid%253A%252F%252Finfor.fsm.fsm&LogicalId=lid://infor.fsm.fsm",
    "https://mingle-portal.inforcloudsuite.com/v2/AF5F3Z6N66Z5JHZF_TRN/0d6740de-c79e-4c51-b06b-1ed589930b3e?inforWorkspace=infor.fsm.controller",
    "https://mingle-stage01-portal.inforcloudsuite.com/v2/AF5F3Z6N66Z5JHZF_PP1/2c8000b7-19ec-4fa4-a873-3e716288d759?favoriteContext=https:%2F%2Fhcm-af5f3z6n66z5jhzf-pp1.inforcloudsuite.com%2Fhcm%2FAdministration%2Fpage%2FResourceSearchPage%3Fcsk.lidkey%3D6c1c5c1ea968a432ae27aa06e4c73e17%26menu%3DLRCCompAnalysis.Resources%26customhp%3Dtrue%26selectedPanel%3DResourceSearch%26LogicalId%3Dlid:%252F%252Finfor.lawson-ghr.ghr110-prod-useast1&LogicalId=lid:%2F%2Finfor.lawson-ghr.ghr110-prod-useast1"
]

APP_ID = "EdgeURLSelector"
APP_DIR = os.path.join(os.environ.get("APPDATA", os.getcwd()), APP_ID)
CONFIG_PATH = os.path.join(APP_DIR, "config.json")
os.makedirs(APP_DIR, exist_ok=True)

def load_config():
    try:
        with open(CONFIG_PATH, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {"edge_path": DEFAULT_EDGE_PATH, "selected": [False] * len(URLS)}

def save_config(edge_path, selected):
    cfg = {"edge_path": edge_path, "selected": selected}
    try:
        with open(CONFIG_PATH, "w", encoding="utf-8") as f:
            json.dump(cfg, f, indent=2)
    except Exception:
        pass  # Non-critical

# ----------------------------
# Helpers
# ----------------------------
def make_label_for_url(url: str) -> str:
    parsed = urlparse(url)
    host = parsed.hostname or "unknown-host"
    parts = (parsed.path or "").strip("/").split("/")
    env_hint = ""
    if len(parts) >= 2:
        second = parts[1]
        if "_" in second:
            env_hint = second.split("_")[-1]
    return f"{host}  •  {env_hint}" if env_hint else host

def open_in_edge_guest(edge_path, urls_to_open, delay_sec=1.75, status_cb=None):
    # Launch each URL in a separate guest-like profile using Edge's --user-data-dir,
    # and ensure each window starts maximized.
    temp_dir = os.environ.get("TEMP", os.getcwd())
    for i, url in enumerate(urls_to_open, start=1):
        if status_cb:
            status_cb(f"Opening {i}/{len(urls_to_open)}…")
        guest_profile_path = os.path.join(temp_dir, f"EdgeGuestProfile_{i}")
        os.makedirs(guest_profile_path, exist_ok=True)
        args = [
            edge_path,
            f"--user-data-dir={guest_profile_path}",
            "--new-window",
            "--start-maximized",
            url
        ]
        subprocess.Popen(args)
        time.sleep(delay_sec)
    if status_cb:
        status_cb("Done.")

class Tooltip:
    """ Minimal tooltip for ttk widgets """
    def __init__(self, widget, text):
        self.widget = widget
        self.text = text
        self.tip = None
        widget.bind("<Enter>", self.show)
        widget.bind("<Leave>", self.hide)

    def show(self, _):
        if self.tip:
            return
        x, y = self.widget.winfo_rootx() + 20, self.widget.winfo_rooty() + 20
        self.tip = tw = tk.Toplevel(self.widget)
        tw.wm_overrideredirect(True)
        tw.wm_geometry(f"+{x}+{y}")
        label = ttk.Label(tw, text=self.text, padding=6, style="Tooltip.TLabel")
        label.pack()

    def hide(self, _):
        if self.tip:
            self.tip.destroy()
            self.tip = None

# ----------------------------
# Main UI
# ----------------------------
class URLSelectorApp(tk.Tk):
    def __init__(self, urls):
        super().__init__()
        self.urls = urls
        self.cfg = load_config()
        self.title("Open In Edge — Guest Profiles")
        self.minsize(980, 640)
        self._init_theme()
        self._define_styles()

        # Start maximized automatically (Windows). Fallback for other platforms.
        try:
            self.state("zoomed")
        except tk.TclError:
            self.after(0, lambda: self.attributes("-zoomed", True))

        # Header
        header = ttk.Frame(self, padding=(18, 16, 18, 8), style="Card.TFrame")
        header.pack(fill="x")
        title = ttk.Label(header, text="Select URLs to Open", style="Title.TLabel")
        subtitle = ttk.Label(header, text="Launch in separate, guest-like Edge profiles. Window starts maximized.",
                             style="Subtitle.TLabel")
        title.pack(anchor="w")
        subtitle.pack(anchor="w", pady=(2, 0))

        # Edge path row
        edge_row = ttk.Frame(self, padding=(18, 8, 18, 8))
        edge_row.pack(fill="x")
        ttk.Label(edge_row, text="Microsoft Edge path:", style="Caption.TLabel").pack(side="left", padx=(0, 8))
        self.edge_var = tk.StringVar(value=self.cfg.get("edge_path", DEFAULT_EDGE_PATH))
        self.edge_entry = ttk.Entry(edge_row, textvariable=self.edge_var, width=80)
        self.edge_entry.pack(side="left", fill="x", expand=True)
        validate_btn = ttk.Button(edge_row, text="Validate", style="Primary.TButton", command=self._validate_edge)
        validate_btn.pack(side="left", padx=(8, 0))
        Tooltip(validate_btn, "Check if the path points to a valid Edge executable")

        ttk.Separator(self).pack(fill="x", padx=18, pady=(0, 10))

        # Two-column layout: All URLs (left, scrollable) and Selected URLs (right)
        columns = ttk.Frame(self, padding=(18, 0, 18, 12))
        columns.pack(fill="both", expand=True)

        # Left column: All URLs
        left_col = ttk.Frame(columns)
        left_col.pack(side="left", fill="both", expand=True, padx=(0, 8))

        left_title = ttk.Label(left_col, text="All URLs", style="Caption.TLabel")
        left_title.pack(anchor="w", pady=(0, 6))

        left_container = ttk.Frame(left_col)
        left_container.pack(fill="both", expand=True)

        canvas_all = tk.Canvas(left_container, highlightthickness=0, bg=self._bg())
        scroll_all = ttk.Scrollbar(left_container, orient="vertical", command=canvas_all.yview)
        self.list_frame = ttk.Frame(canvas_all)
        self.list_frame_id = canvas_all.create_window((0, 0), window=self.list_frame, anchor="nw")
        canvas_all.configure(yscrollcommand=scroll_all.set)
        canvas_all.pack(side="left", fill="both", expand=True)
        scroll_all.pack(side="right", fill="y")
        self.list_frame.bind("<Configure>", lambda e: canvas_all.configure(scrollregion=canvas_all.bbox("all")))
        self.bind("<Configure>", lambda e: canvas_all.itemconfigure(self.list_frame_id, width=canvas_all.winfo_width()))

        # Right column: Selected URLs (only shows chosen items, each with its own checkbox)
        right_col = ttk.Frame(columns, width=360)
        right_col.pack(side="right", fill="y")
        right_title = ttk.Label(right_col, text="Selected URLs", style="Caption.TLabel")
        right_title.pack(anchor="w", pady=(0, 6))
        self.selected_container = ttk.Frame(right_col, style="Card.TFrame", padding=(10, 10))
        self.selected_container.pack(fill="both", expand=True)

        # Build URL cards in left column
        self.vars = []
        for idx, url in enumerate(self.urls):
            self._add_url_card(idx, url)

        # Actions
        actions = ttk.Frame(self, padding=(18, 8, 18, 16))
        actions.pack(fill="x")
        left_actions = ttk.Frame(actions)
        right_actions = ttk.Frame(actions)
        left_actions.pack(side="left")
        right_actions.pack(side="right")

        select_all_btn = ttk.Button(left_actions, text="Select All", style="Secondary.TButton", command=self._select_all)
        clear_btn = ttk.Button(left_actions, text="Clear", style="Secondary.TButton", command=self._clear_all)
        select_all_btn.pack(side="left")
        clear_btn.pack(side="left", padx=(8, 0))

        self.open_btn = ttk.Button(right_actions, text="Open Selected", style="Primary.TButton", command=self._open_selected)
        self.open_btn.pack(side="left")
        self.progress = ttk.Progressbar(right_actions, mode="indeterminate", length=160)
        self.progress.pack(side="left", padx=(10, 0))
        Tooltip(self.open_btn, "Launch each selected URL in a maximized Edge window")

        # Status bar
        self.status = tk.StringVar(value="Ready.")
        status_bar = ttk.Frame(self, padding=(18, 6, 18, 8), style="Status.TFrame")
        status_bar.pack(fill="x")
        ttk.Label(status_bar, textvariable=self.status, style="Status.TLabel").pack(side="left")

        # Restore selection from config
        prev_sel = self.cfg.get("selected", [False] * len(self.urls))
        for v, flag in zip(self.vars, prev_sel):
            v.set(bool(flag))
        self._refresh_selected_panel()

        # Save config on exit
        self.protocol("WM_DELETE_WINDOW", self._on_close)

    # ----- UI Builders & Styles -----
    def _add_url_card(self, idx, url):
        # Card in the left list
        card = ttk.Frame(self.list_frame, padding=(14, 12), style="Card.TFrame")
        card.pack(fill="x", expand=True, pady=(0, 8))

        row_top = ttk.Frame(card)
        row_top.pack(fill="x")

        var = tk.BooleanVar(value=False)
        self.vars.append(var)

        # When this checkbox changes, refresh the Selected URLs panel
        var.trace_add("write", lambda *_: self._refresh_selected_panel())

        label = make_label_for_url(url)
        cb = ttk.Checkbutton(row_top, text=label, variable=var, style="Check.TButton")
        cb.pack(side="left")
        Tooltip(cb, "Select this URL")

        copy_btn = ttk.Button(row_top, text="Copy URL", style="Link.TButton",
                              command=lambda u=url: self._copy(u))
        copy_btn.pack(side="right")
        Tooltip(copy_btn, "Copy the full URL to clipboard")

        url_text = ttk.Label(card, text=url, style="Monospace.TLabel", wraplength=820)
        url_text.pack(anchor="w", pady=(6, 0))

        def on_enter(_): card.configure(style="CardHover.TFrame")
        def on_leave(_): card.configure(style="Card.TFrame")
        card.bind("<Enter>", on_enter)
        card.bind("<Leave>", on_leave)

    def _refresh_selected_panel(self):
        # Clear the selected panel and rebuild it from current selections
        for child in self.selected_container.winfo_children():
            child.destroy()

        selected_items = [(u, v) for u, v in zip(self.urls, self.vars) if v.get()]
        if not selected_items:
            empty = ttk.Label(self.selected_container, text="No URLs selected.", style="Subtitle.TLabel")
            empty.pack(anchor="w")
            return

        for url, var in selected_items:
            row = ttk.Frame(self.selected_container, padding=(6, 4))
            row.pack(fill="x", pady=(0, 4))
            # Note: use the SAME BooleanVar so toggling here reflects in the main list
            label = make_label_for_url(url)
            cb = ttk.Checkbutton(row, text=label, variable=var)
            cb.pack(side="left")
            copy_btn = ttk.Button(row, text="Copy", style="Link.TButton", command=lambda u=url: self._copy(u))
            copy_btn.pack(side="right")

    def _init_theme(self):
        style = ttk.Style()
        for candidate in ("vista", "xpnative", "clam"):
            try:
                style.theme_use(candidate)
                break
            except tk.TclError:
                continue

    def _define_styles(self):
        style = ttk.Style()
        base_font = ("Segoe UI", 10)
        style.configure(".", font=base_font)
        self._bg_color = style.lookup("TFrame", "background", default="#F5F6F8")

        style.configure("Card.TFrame", background="#FFFFFF", relief="flat", borderwidth=1)
        style.configure("CardHover.TFrame", background="#FAFAFF")
        style.configure("Title.TLabel", font=("Segoe UI Semibold", 14))
        style.configure("Subtitle.TLabel", foreground="#5A5A5A")
        style.configure("Caption.TLabel", foreground="#3A3A3A")
        style.configure("Monospace.TLabel", font=("Consolas", 9), foreground="#4E4E4E")

        style.configure("Primary.TButton", padding=(14, 6), font=("Segoe UI", 10))
        style.configure("Secondary.TButton", padding=(12, 6))
        style.configure("Link.TButton", foreground="#0067C0")
        style.map("Link.TButton",
                  foreground=[("active", "#004D91"), ("pressed", "#003B70")])

        style.configure("Check.TButton", padding=(2, 0))
        style.configure("Status.TFrame", background="#F3F4F6")
        style.configure("Status.TLabel", foreground="#444")
        style.configure("Tooltip.TLabel", background="#222", foreground="#FFF",
                        padding=6, font=("Segoe UI", 9))

    def _bg(self):
        return getattr(self, "_bg_color", "#F5F6F8")

    # ----- Actions -----
    def _select_all(self):
        for v in self.vars:
            v.set(True)
        self.status.set("All URLs selected.")
        self._refresh_selected_panel()

    def _clear_all(self):
        for v in self.vars:
            v.set(False)
        self.status.set("Selection cleared.")
        self._refresh_selected_panel()

    def _copy(self, text):
        try:
            self.clipboard_clear()
            self.clipboard_append(text)
            self.status.set("Copied to clipboard.")
        except Exception as e:
            self.status.set(f"Copy failed: {e}")

    def _validate_edge(self):
        path = self.edge_var.get().strip('"')
        if not path or not os.path.isfile(path):
            messagebox.showerror("Edge Not Found",
                                 "The path does not point to an existing file.\n\n"
                                 "Update the Microsoft Edge path and try again.")
            self.status.set("Invalid Edge path.")
            return
        self.status.set("Edge executable validated.")
        messagebox.showinfo("Validated", "Edge path looks good!")

    def _open_selected(self):
        selected_urls = [u for u, v in zip(self.urls, self.vars) if v.get()]
        if not selected_urls:
            self.status.set("No URLs selected.")
            messagebox.showwarning("No Selection", "Select at least one URL to open.")
            return

        edge_path = self.edge_var.get().strip('"')
        if not os.path.isfile(edge_path):
            self.status.set("Edge path invalid.")
            messagebox.showerror("Edge Not Found",
                                 "Edge path is invalid. Please validate/update it.")
            return

        self.open_btn.state(["disabled"])  # disable while opening
        self.progress.start(12)
        self.status.set(f"Opening {len(selected_urls)} URL(s)…")

        def worker():
            try:
                open_in_edge_guest(edge_path, selected_urls, delay_sec=1.75, status_cb=self.status.set)
            except Exception as e:
                self.status.set(f"Error: {e}")
                messagebox.showerror("Error", f"An error occurred:\n\n{e}")
            finally:
                self.progress.stop()
                self.open_btn.state(["!disabled"])  # re-enable

        threading.Thread(target=worker, daemon=True).start()

    def _on_close(self):
        save_config(self.edge_var.get(), [bool(v.get()) for v in self.vars])
        self.destroy()

# ----------------------------
# Run
# ----------------------------
if __name__ == "__main__":
    app = URLSelectorApp(URLS)
    app.mainloop()
'''

def run(cmd, **kwargs):
    print(f"[CMD] {' '.join(cmd)}")
    subprocess.run(cmd, check=True, **kwargs)

def ensure_packages():
    # Upgrade pip, install Pillow and PyInstaller
    run([sys.executable, "-m", "pip", "install", "--upgrade", "pip"])
    run([sys.executable, "-m", "pip", "install", "--upgrade", "pillow"])
    run([sys.executable, "-m", "pip", "install", "--upgrade", "pyinstaller"])


def generate_icon():
    from PIL import Image, ImageDraw, ImageFont
    ASSETS_DIR.mkdir(exist_ok=True)
    size = 256

    # Blue background
    img = Image.new("RGBA", (size, size), (0, 103, 192, 255))
    draw = ImageDraw.Draw(img)

    # Try Segoe UI; fallback to a default bitmap font if not present
    try:
        # If Segoe UI isn’t installed, you can point to a local .ttf file here
        font = ImageFont.truetype("segoeui.ttf", 140)
    except Exception:
        font = ImageFont.load_default()

    text = "E"

    # Measure using textbbox (Pillow ≥8.0)
    # Returns (left, top, right, bottom)
    bbox = draw.textbbox((0, 0), text, font=font)
    w = bbox[2] - bbox[0]
    h = bbox[3] - bbox[1]

    # Center the letter with a slight vertical bias for nicer optical alignment
    x = (size - w) // 2
    y = (size - h) // 2 - 6

    # White “E” on blue tile
    draw.text((x, y), text, font=font, fill=(255, 255, 255, 255))

    # Save as ICO (Pillow supports multi-size ICO, but 256px is fine)
    img.save(ICON_ICO, format="ICO")
    print(f"[INFO] Icon created: {ICON_ICO}")


def write_app_source():
    APP_ENTRY.write_text(EDGE_SELECTOR_SOURCE, encoding="utf-8")
    print(f"[INFO] Wrote {APP_ENTRY}")

def clean_artifacts():
    for d in (Path("build"), Path("dist")):
        if d.exists():
            shutil.rmtree(d)
    spec = Path(f"{APP_NAME}.spec")
    if spec.exists():
        spec.unlink()
    print("[INFO] Cleaned previous build artifacts.")

def build_exe():
    cmd = [
        sys.executable, "-m", "PyInstaller",
        "--onefile", "--windowed", "--clean", "--noconfirm",
        "--name", APP_NAME,
        "--icon", str(ICON_ICO),
        str(APP_ENTRY)
    ]
    run(cmd)
    out = Path("dist") / f"{APP_NAME}.exe"
    if out.exists():
        print(f"\n[SUCCESS] Build complete: {out}")
    else:
        print("\n[WARN] Build finished but output EXE not found in ./dist.")

def main():
    print("[INFO] Starting one-shot build (write + icon + package)...")
    write_app_source()
    ensure_packages()
    generate_icon()
    clean_artifacts()
    build_exe()

if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as e:
        print(f"\n[ERROR] Command failed: {e}")
        sys.exit(e.returncode or 1)
    except Exception as e:
        print(f"\n[ERROR] {e}")
        sys.exit(1)
