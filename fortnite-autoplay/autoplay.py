"""
Fortnite auto "Play" / "Play Again" clicker (Windows).

Watches the screen while Fortnite is the active window, looks for the button
images saved in ./templates (any *.png), and clicks the button when it shows up.

Template file names decide what happens when the image is found:
  play.png, play_again.png, anything.png  -> click it
  skip_<name>.png                         -> click it (popups: Continue, Claim, X ...)
  key_<key>_<name>.png                    -> press a key, e.g. key_esc_close.png
  hold_<key>_<name>.png                   -> hold a key ~2s, e.g. hold_space_skip.png
Popups (skip_/key_/hold_) are always handled before Play buttons.

Hotkeys:  F8 = pause / resume,  F9 = quit.
"""
import glob
import os
import random
import sys
import time

import cv2
import keyboard
import mss
import numpy as np
import pyautogui
import pygetwindow as gw

if getattr(sys, "frozen", False):  # running as .exe (PyInstaller)
    HERE = os.path.dirname(sys.executable)
else:
    HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE_DIR = os.path.join(HERE, "templates")

THRESHOLD = 0.80        # how close the match must be (0..1); lower = more lenient
SCAN_INTERVAL = 1.5     # seconds between screen checks
CLICK_COOLDOWN = 8.0    # seconds to wait after clicking Play before clicking again
SKIP_COOLDOWN = 2.0     # seconds to wait after closing a popup (popups often chain)
HOLD_SECONDS = 2.0      # how long to hold the key for hold_ templates
STUCK_SECONDS = 0       # if >0: press STUCK_KEY when nothing was found for this long
STUCK_KEY = "esc"       #   (off by default: Esc mid-match opens the game menu)
SCALES = [1.0, 0.9, 1.1, 0.8, 1.25, 0.75, 1.5]  # tolerate different resolutions
WINDOW_KEYWORD = "fortnite"

paused = False
running = True


def toggle_pause():
    global paused
    paused = not paused
    print("[*] Paused" if paused else "[*] Resumed")


def stop():
    global running
    running = False


def parse_action(filename):
    """Return (action, key, is_popup) from the template file name."""
    parts = os.path.splitext(filename)[0].lower().split("_")
    if parts[0] in ("key", "hold") and len(parts) >= 2:
        return parts[0], parts[1], True
    if parts[0] == "skip":
        return "click", None, True
    return "click", None, False


def load_templates():
    """Returns two lists (popups, play_buttons) of (name, image, action, key)."""
    popups, plays = [], []
    for p in sorted(glob.glob(os.path.join(TEMPLATE_DIR, "*.png"))):
        name = os.path.basename(p)
        img = cv2.imread(p, cv2.IMREAD_GRAYSCALE)
        if img is None:
            print(f"[!] Can't read {name}, skipped")
            continue
        action, key, is_popup = parse_action(name)
        (popups if is_popup else plays).append((name, img, action, key))
    return popups, plays


def fortnite_active():
    win = gw.getActiveWindow()
    return win is not None and WINDOW_KEYWORD in (win.title or "").lower()


def grab_screen(sct):
    mon = sct.monitors[1]  # primary monitor
    shot = np.array(sct.grab(mon))
    return cv2.cvtColor(shot, cv2.COLOR_BGRA2GRAY), mon["left"], mon["top"]


def find_button(screen, templates):
    best = None  # (score, name, cx, cy)
    for name, tpl, action, key in templates:
        for s in SCALES:
            t = tpl if s == 1.0 else cv2.resize(tpl, None, fx=s, fy=s)
            th, tw = t.shape[:2]
            if th > screen.shape[0] or tw > screen.shape[1]:
                continue
            res = cv2.matchTemplate(screen, t, cv2.TM_CCOEFF_NORMED)
            _, score, _, loc = cv2.minMaxLoc(res)
            if score >= THRESHOLD and (best is None or score > best[0]):
                best = (score, name, loc[0] + tw // 2, loc[1] + th // 2, action, key)
    return best


def click(x, y):
    # small random offset + human-ish movement
    x += random.randint(-4, 4)
    y += random.randint(-3, 3)
    pyautogui.moveTo(x, y, duration=random.uniform(0.15, 0.35))
    time.sleep(random.uniform(0.05, 0.15))
    pyautogui.mouseDown()
    time.sleep(random.uniform(0.04, 0.09))
    pyautogui.mouseUp()


def do_action(action, key, x, y):
    if action == "key":
        pyautogui.press(key)
    elif action == "hold":
        pyautogui.keyDown(key)
        time.sleep(HOLD_SECONDS + random.uniform(0, 0.3))
        pyautogui.keyUp(key)
    else:
        click(x, y)


def main():
    popups, plays = load_templates()
    if not popups and not plays:
        print(f"[!] No templates found in {TEMPLATE_DIR}")
        print("    Take a screenshot of the 'Play' / 'Play Again' button, crop it "
              "tightly and save it there as a .png (e.g. play.png, play_again.png).")
        input("Press Enter to exit...")
        sys.exit(1)
    print(f"[*] Play buttons: {', '.join(t[0] for t in plays) or '-'}")
    print(f"[*] Popups:       {', '.join(t[0] for t in popups) or '-'}")
    print("[*] Running. F8 = pause/resume, F9 = quit.")

    keyboard.add_hotkey("f8", toggle_pause)
    keyboard.add_hotkey("f9", stop)
    pyautogui.FAILSAFE = True  # slam mouse into a screen corner to abort

    wait_until = 0.0
    last_seen = time.time()
    with mss.mss() as sct:
        while running:
            time.sleep(SCAN_INTERVAL)
            if paused or not fortnite_active():
                last_seen = time.time()
                continue
            if time.time() < wait_until:
                continue
            screen, ox, oy = grab_screen(sct)

            # 1) popups first (rewards, "Continue", "Claim", close X ...)
            hit = find_button(screen, popups)
            cooldown = SKIP_COOLDOWN
            # 2) then Play / Play Again
            if not hit:
                hit = find_button(screen, plays)
                cooldown = CLICK_COOLDOWN

            if hit:
                score, name, cx, cy, action, key = hit
                what = f"{action} {key}" if key else "click"
                print(f"[+] {name} ({score:.2f}) -> {what}")
                do_action(action, key, ox + cx, oy + cy)
                wait_until = time.time() + cooldown
                last_seen = time.time()
            elif STUCK_SECONDS and time.time() - last_seen > STUCK_SECONDS:
                print(f"[~] Nothing found for {STUCK_SECONDS}s -> press {STUCK_KEY}")
                pyautogui.press(STUCK_KEY)
                last_seen = time.time()
    print("[*] Bye.")


if __name__ == "__main__":
    main()
