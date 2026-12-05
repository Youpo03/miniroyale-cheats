"""
Fortnite auto "Play" / "Play Again" clicker (Windows).

Watches the screen while Fortnite is the active window and clicks
"Play" / "Play Again", closing reward popups ("Continue", "Claim", ...) first.

Buttons are found by their TEXT (Windows built-in OCR, see textfinder.py),
so no setup is needed. Optional: images in ./templates are used as well.

Template file names decide what happens when the image is found:
  play.png, play_again.png, anything.png  -> click it
  skip_<name>.png                         -> click it (popups: Continue, Claim, X ...)
  key_<key>_<name>.png                    -> press a key, e.g. key_esc_close.png
  hold_<key>_<name>.png                   -> hold a key ~2s, e.g. hold_space_skip.png
Popups (skip_/key_/hold_) are always handled before Play buttons.

Every ~5 minutes it also moves a bit (walk forward, strafe, jump) - see MOVE_*.

Hotkeys:  F7 = movement on/off,  F8 = pause / resume,  F9 = quit.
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
import pydirectinput  # key presses via scan codes - games pick these up
import pygetwindow as gw

import textfinder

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

MOVE_ENABLED = True     # move a bit now and then (F7 toggles while running)
MOVE_EVERY = 300        # seconds between movements (~5 min) ...
MOVE_JITTER = 60        # ... plus/minus up to this many seconds
MOVE_FORWARD = (1.5, 4.0)   # hold W for this many seconds (random in range)
SCALES = [1.0, 0.9, 1.1, 0.8, 1.25, 0.75, 1.5]  # tolerate different resolutions
WINDOW_KEYWORD = "fortnite"

paused = False
running = True
move_on = MOVE_ENABLED
pydirectinput.PAUSE = 0.02


def toggle_move():
    global move_on
    move_on = not move_on
    print("[*] Movement ON" if move_on else "[*] Movement OFF")


def next_move_time():
    return time.time() + MOVE_EVERY + random.uniform(-MOVE_JITTER, MOVE_JITTER)


def hold(key, seconds):
    pydirectinput.keyDown(key)
    time.sleep(seconds)
    pydirectinput.keyUp(key)


def wiggle():
    """Walk forward for a few seconds, sometimes strafe / jump / walk back."""
    print("[~] Moving a bit")
    hold("w", random.uniform(*MOVE_FORWARD))
    if random.random() < 0.6:
        hold(random.choice("ad"), random.uniform(0.4, 1.2))
    if random.random() < 0.5:
        pydirectinput.press("space")
        time.sleep(random.uniform(0.3, 0.8))
    if random.random() < 0.4:
        hold("s", random.uniform(0.8, 2.0))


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
    """Returns (bgra, gray, offset_x, offset_y) of the primary monitor."""
    mon = sct.monitors[1]
    shot = np.array(sct.grab(mon))
    return shot, cv2.cvtColor(shot, cv2.COLOR_BGRA2GRAY), mon["left"], mon["top"]


def selftest():
    """Draws button captions on a fake screen and checks OCR reads them."""
    err = textfinder.init()
    if err:
        print(f"[!] OCR unavailable: {err}")
        sys.exit(1)
    img = np.full((1080, 1920, 4), 40, np.uint8)
    img[:, :, 3] = 255
    cv2.putText(img, "PLAY", (60, 60), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (255,) * 4, 2)
    cv2.putText(img, "PLAY", (1500, 980), cv2.FONT_HERSHEY_SIMPLEX, 2.5, (255,) * 4, 5)
    r1 = textfinder.find(img)
    cv2.putText(img, "CONTINUE", (800, 600), cv2.FONT_HERSHEY_SIMPLEX, 1.5, (255,) * 4, 3)
    r2 = textfinder.find(img)
    print("lines read:", textfinder.read_lines(img))
    print("play test:", r1)
    print("popup test:", r2)
    ok = (r1 and r1[0] == "play" and r1[2] > 1400 and r1[3] > 900
          and r2 and r2[0] == "popup" and r2[1] == "CONTINUE")
    print("SELFTEST", "OK" if ok else "FAILED")
    sys.exit(0 if ok else 1)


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
        pydirectinput.press(key)
    elif action == "hold":
        hold(key, HOLD_SECONDS + random.uniform(0, 0.3))
    else:
        click(x, y)


def main():
    popups, plays = load_templates()
    ocr_err = textfinder.init()
    if ocr_err:
        print(f"[!] Text recognition unavailable ({ocr_err}).")
        print("    Only template images from the templates folder will be used.")
    else:
        print("[*] Text recognition: ON (buttons are found by their caption)")
    if ocr_err and not popups and not plays:
        print(f"[!] And no templates found in {TEMPLATE_DIR}")
        print("    Take a screenshot of the 'Play' button, crop it tightly and save it "
              "there as play.png")
        input("Press Enter to exit...")
        sys.exit(1)
    if popups or plays:
        print(f"[*] Templates: {', '.join(t[0] for t in popups + plays)}")
    print(f"[*] Movement every ~{MOVE_EVERY // 60} min: {'ON' if move_on else 'OFF'}")
    print("[*] Running. F7 = movement on/off, F8 = pause/resume, F9 = quit.")
    keyboard.add_hotkey("f7", toggle_move)

    keyboard.add_hotkey("f8", toggle_pause)
    keyboard.add_hotkey("f9", stop)
    pyautogui.FAILSAFE = True  # slam mouse into a screen corner to abort

    wait_until = 0.0
    last_seen = time.time()
    move_at = next_move_time()
    with mss.mss() as sct:
        while running:
            time.sleep(SCAN_INTERVAL)
            if paused or not fortnite_active():
                last_seen = time.time()
                continue
            if move_on and time.time() >= move_at:
                wiggle()
                move_at = next_move_time()
            if time.time() < wait_until:
                continue
            bgra, gray, ox, oy = grab_screen(sct)

            # action = (label, kind, key, x, y); popups always before Play
            action = None
            hit = find_button(gray, popups)
            if hit:
                score, name, cx, cy, act, key = hit
                action = (f"{name} ({score:.2f})", act, key, cx, cy, SKIP_COOLDOWN)
            if not action:
                try:
                    found = textfinder.find(bgra)
                except Exception as e:
                    print(f"[!] OCR error: {e}")
                    found = None
                if found:
                    kind, text, cx, cy = found
                    if kind == "hold":
                        action = (f'text "{text}"', "hold", "space", cx, cy, SKIP_COOLDOWN)
                    elif kind == "popup":
                        action = (f'text "{text}"', "click", None, cx, cy, SKIP_COOLDOWN)
                    else:
                        action = (f'text "{text}"', "click", None, cx, cy, CLICK_COOLDOWN)
            if not action:
                hit = find_button(gray, plays)
                if hit:
                    score, name, cx, cy, act, key = hit
                    action = (f"{name} ({score:.2f})", act, key, cx, cy, CLICK_COOLDOWN)

            if action:
                label, act, key, cx, cy, cooldown = action
                print(f"[+] {label} -> {act} {key or ''}".rstrip())
                do_action(act, key, ox + cx, oy + cy)
                wait_until = time.time() + cooldown
                last_seen = time.time()
            elif STUCK_SECONDS and time.time() - last_seen > STUCK_SECONDS:
                print(f"[~] Nothing found for {STUCK_SECONDS}s -> press {STUCK_KEY}")
                pydirectinput.press(STUCK_KEY)
                last_seen = time.time()
    print("[*] Bye.")


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        selftest()
    main()
