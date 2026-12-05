"""
Fortnite auto "Play" / "Play Again" clicker (Windows).

Watches the screen while Fortnite is the active window, looks for the button
images saved in ./templates (any *.png), and clicks the button when it shows up.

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
CLICK_COOLDOWN = 8.0    # seconds to wait after a click before clicking again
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


def load_templates():
    paths = sorted(glob.glob(os.path.join(TEMPLATE_DIR, "*.png")))
    templates = []
    for p in paths:
        img = cv2.imread(p, cv2.IMREAD_GRAYSCALE)
        if img is not None:
            templates.append((os.path.basename(p), img))
    return templates


def fortnite_active():
    win = gw.getActiveWindow()
    return win is not None and WINDOW_KEYWORD in (win.title or "").lower()


def grab_screen(sct):
    mon = sct.monitors[1]  # primary monitor
    shot = np.array(sct.grab(mon))
    return cv2.cvtColor(shot, cv2.COLOR_BGRA2GRAY), mon["left"], mon["top"]


def find_button(screen, templates):
    best = None  # (score, name, cx, cy)
    for name, tpl in templates:
        for s in SCALES:
            t = tpl if s == 1.0 else cv2.resize(tpl, None, fx=s, fy=s)
            th, tw = t.shape[:2]
            if th > screen.shape[0] or tw > screen.shape[1]:
                continue
            res = cv2.matchTemplate(screen, t, cv2.TM_CCOEFF_NORMED)
            _, score, _, loc = cv2.minMaxLoc(res)
            if score >= THRESHOLD and (best is None or score > best[0]):
                best = (score, name, loc[0] + tw // 2, loc[1] + th // 2)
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


def main():
    templates = load_templates()
    if not templates:
        print(f"[!] No templates found in {TEMPLATE_DIR}")
        print("    Take a screenshot of the 'Play' / 'Play Again' button, crop it "
              "tightly and save it there as a .png (e.g. play.png, play_again.png).")
        input("Press Enter to exit...")
        sys.exit(1)
    print(f"[*] Loaded templates: {', '.join(n for n, _ in templates)}")
    print("[*] Running. F8 = pause/resume, F9 = quit.")

    keyboard.add_hotkey("f8", toggle_pause)
    keyboard.add_hotkey("f9", stop)
    pyautogui.FAILSAFE = True  # slam mouse into a screen corner to abort

    last_click = 0.0
    with mss.mss() as sct:
        while running:
            time.sleep(SCAN_INTERVAL)
            if paused or not fortnite_active():
                continue
            if time.time() - last_click < CLICK_COOLDOWN:
                continue
            screen, ox, oy = grab_screen(sct)
            hit = find_button(screen, templates)
            if hit:
                score, name, cx, cy = hit
                print(f"[+] {name} found ({score:.2f}) at {cx},{cy} -> click")
                click(ox + cx, oy + cy)
                last_click = time.time()
    print("[*] Bye.")


if __name__ == "__main__":
    main()
