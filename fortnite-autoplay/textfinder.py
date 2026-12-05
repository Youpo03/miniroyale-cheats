"""
Find Fortnite buttons by their text using the OCR built into Windows 10/11
(Windows.Media.Ocr) - no screenshots of buttons needed.
"""
import asyncio
import re

import cv2
import numpy as np

# Button captions (upper case). A line on screen must be exactly one of these.
POPUP_WORDS = {
    "ПРОДОЛЖИТЬ", "CONTINUE", "ЗАБРАТЬ", "ПОЛУЧИТЬ", "CLAIM", "COLLECT",
    "ПРИНЯТЬ", "ACCEPT", "ЗАКРЫТЬ", "CLOSE", "ПРОПУСТИТЬ", "SKIP",
    "ДАЛЕЕ", "NEXT", "OK", "ОК", "ГОТОВО", "DONE",
}
PLAY_WORDS = {
    "ИГРАТЬ СНОВА", "PLAY AGAIN", "ИГРАТЬ", "PLAY",
}
# "Hold SPACE to skip" style hints -> hold space instead of clicking
HOLD_PATTERNS = [re.compile(p) for p in (r"УДЕРЖ\w*.*ПРОБЕЛ", r"HOLD.*SPACE")]

_engine = None
_error = None


def _norm(text):
    t = text.upper().replace("Ё", "Е")
    t = re.sub(r"[^\w ]", " ", t)          # drop punctuation, icons like ">"
    return re.sub(r"\s+", " ", t).strip()


def init():
    """Returns None if OCR works, otherwise an error string."""
    global _engine, _error
    try:
        from winsdk.windows.media.ocr import OcrEngine
        _engine = OcrEngine.try_create_from_user_profile_languages()
        if _engine is None:
            _error = "no OCR language installed in Windows"
    except Exception as e:  # not Windows / winsdk missing
        _error = f"{type(e).__name__}: {e}"
    return _error


async def _recognize(bgra):
    from winsdk.windows.graphics.imaging import (
        BitmapAlphaMode, BitmapPixelFormat, SoftwareBitmap)
    from winsdk.windows.security.cryptography import CryptographicBuffer
    bgra = bgra.copy()
    bgra[:, :, 3] = 255                     # fully opaque, otherwise OCR sees nothing
    h, w = bgra.shape[:2]
    buf = CryptographicBuffer.create_from_byte_array(np.ascontiguousarray(bgra).tobytes())
    bmp = SoftwareBitmap.create_copy_from_buffer(
        buf, BitmapPixelFormat.BGRA8, w, h, BitmapAlphaMode.PREMULTIPLIED)
    return await _engine.recognize_async(bmp)


def read_lines(bgra):
    """[(normalized_text, x, y, w, h)] in screen pixels of the given image."""
    h, w = bgra.shape[:2]
    scale = 1.0
    if max(h, w) > 2000:                    # OCR is faster on smaller images
        scale = 1920 / max(h, w)
        bgra = cv2.resize(bgra, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)
    result = asyncio.run(_recognize(bgra))
    lines = []
    for line in result.lines:
        words = list(line.words)
        if not words:
            continue
        rects = [wd.bounding_rect for wd in words]
        x0 = min(r.x for r in rects); y0 = min(r.y for r in rects)
        x1 = max(r.x + r.width for r in rects); y1 = max(r.y + r.height for r in rects)
        lines.append((_norm(line.text), x0 / scale, y0 / scale,
                      (x1 - x0) / scale, (y1 - y0) / scale))
    return lines


def find(bgra):
    """Returns (kind, text, cx, cy) with kind in 'popup'|'hold'|'play', or None.
    Popups win over Play. Among several matches the biggest text wins
    (the real Play button is bigger than the PLAY tab at the top)."""
    if _engine is None:
        return None
    lines = read_lines(bgra)
    best = {}
    for text, x, y, w, h in lines:
        if any(p.search(text) for p in HOLD_PATTERNS):
            kind = "hold"
        elif text in POPUP_WORDS:
            kind = "popup"
        elif text in PLAY_WORDS:
            kind = "play"
        else:
            continue
        if kind not in best or h > best[kind][4]:
            best[kind] = (text, x, y, w, h)
    for kind in ("hold", "popup", "play"):
        if kind in best:
            text, x, y, w, h = best[kind]
            return kind, text, int(x + w / 2), int(y + h / 2)
    return None
