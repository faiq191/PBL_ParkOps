"""Preprocessing that makes blurry CCTV frames easier for YOLO to read.

Public parking cameras often stream small, heavily compressed JPEG frames, so
edges around cars and parking lines are soft. Upscaling small frames and then
applying an unsharp mask restores some of that local contrast before the model
sees it. Every step can be disabled from the environment so the worker can be
tuned without editing code.
"""

import os

import cv2
import numpy as np

DEFAULT_SHARPEN_AMOUNT = 1.0
DEFAULT_SHARPEN_SIGMA = 3.0
DEFAULT_TARGET_WIDTH = 640
CLAHE_CLIP_LIMIT = 2.0
CLAHE_TILE_GRID = (8, 8)


def enhance_frame(
    frame: np.ndarray,
    *,
    sharpen_amount: float = DEFAULT_SHARPEN_AMOUNT,
    sharpen_sigma: float = DEFAULT_SHARPEN_SIGMA,
    target_width: int = DEFAULT_TARGET_WIDTH,
    use_clahe: bool = False,
) -> np.ndarray:
    """Return a sharpened copy of ``frame`` for detection and preview."""
    enhanced = _upscale(frame, target_width)
    if use_clahe:
        enhanced = _apply_clahe(enhanced)
    return _unsharp_mask(enhanced, sharpen_amount, sharpen_sigma)


def enhancement_enabled_from_env() -> bool:
    return _env_flag("ENHANCE_ENABLED", True)


def enhancement_config_from_env() -> dict:
    return {
        "sharpen_amount": _env_float("SHARPEN_AMOUNT", DEFAULT_SHARPEN_AMOUNT),
        "sharpen_sigma": _env_float("SHARPEN_SIGMA", DEFAULT_SHARPEN_SIGMA),
        "target_width": _env_int("ENHANCE_TARGET_WIDTH", DEFAULT_TARGET_WIDTH),
        "use_clahe": _env_flag("ENHANCE_CLAHE", False),
    }


def _upscale(frame: np.ndarray, target_width: int) -> np.ndarray:
    if target_width <= 0:
        return frame
    height, width = frame.shape[:2]
    if width >= target_width:
        return frame
    scale = target_width / width
    return cv2.resize(
        frame,
        (int(target_width), max(1, round(height * scale))),
        interpolation=cv2.INTER_CUBIC,
    )


def _apply_clahe(frame: np.ndarray) -> np.ndarray:
    clahe = cv2.createCLAHE(
        clipLimit=CLAHE_CLIP_LIMIT,
        tileGridSize=CLAHE_TILE_GRID,
    )
    lightness, channel_a, channel_b = cv2.split(
        cv2.cvtColor(frame, cv2.COLOR_BGR2LAB)
    )
    return cv2.cvtColor(
        cv2.merge((clahe.apply(lightness), channel_a, channel_b)),
        cv2.COLOR_LAB2BGR,
    )


def _unsharp_mask(frame: np.ndarray, amount: float, sigma: float) -> np.ndarray:
    if amount <= 0 or sigma <= 0:
        return frame
    source = frame.astype(np.float32)
    blurred = cv2.GaussianBlur(source, (0, 0), sigmaX=sigma, sigmaY=sigma)
    sharpened = cv2.addWeighted(source, 1.0 + amount, blurred, -amount, 0.0)
    return np.clip(sharpened, 0, 255).astype(np.uint8)


def _env_flag(name: str, default: bool) -> bool:
    value = os.getenv(name)
    if value is None or not value.strip():
        return default
    return value.strip().lower() not in {"0", "false", "no", "off"}


def _env_float(name: str, default: float) -> float:
    try:
        return float(os.getenv(name, default))
    except (TypeError, ValueError):
        return default


def _env_int(name: str, default: int) -> int:
    try:
        return int(os.getenv(name, default))
    except (TypeError, ValueError):
        return default