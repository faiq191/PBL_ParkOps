import os
import threading
import time
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlsplit
from urllib.request import Request, urlopen

import cv2
import firebase_admin
from firebase_admin import firestore as admin_firestore
import numpy as np
from ultralytics import YOLO

from detection_logic import summarize_detections
from frame_enhancement import (
    enhance_frame,
    enhancement_config_from_env,
    enhancement_enabled_from_env,
)


@dataclass(frozen=True)
class CameraSource:
    camera_id: str
    title: str
    stream_url: str


CAMERA_SOURCES = (
    CameraSource(
        camera_id="opentopia-17916",
        title="Parking with Apartment View - Osaka",
        stream_url="http://118.243.55.168:84/VIDEO.CGI",
    ),
    CameraSource(
        camera_id="opentopia-17921",
        title="Parking Lot - Tokyo",
        stream_url="http://119.242.68.125:84/VIDEO.CGI",
    ),
    CameraSource(
        camera_id="insecam-945438",
        title="Insecam Camera 945438",
        stream_url="http://124.155.121.218:3000/webcapture.jpg?command=snap&channel=1",
    ),
    CameraSource(
        camera_id="youtube-1vhtYFrjxBw",
        title="Zao Ropeway Parking No.1 - Yamagata",
        stream_url="https://www.youtube.com/watch?v=1vhtYFrjxBw",
    ),
    CameraSource(
        camera_id="youtube-_1PfF1v9GJc",
        title="Kusatsu Onsen Free Parking - Gunma",
        stream_url="https://www.youtube.com/watch?v=_1PfF1v9GJc",
    ),
    CameraSource(
        camera_id="youtube-gQUoJ6inXK4",
        title="Kromeriz Square Parking - Czechia",
        stream_url="https://www.youtube.com/watch?v=gQUoJ6inXK4",
    ),
    CameraSource(
        camera_id="youtube-1bVPiIOim4I",
        title="Katsuura Coast Sunset Cam - Chiba",
        stream_url="https://www.youtube.com/watch?v=1bVPiIOim4I",
    ),
    CameraSource(
        camera_id="youtube-VnRb8aFDK2M",
        title="Tenguyama Parking No.1 - Kusatsu",
        stream_url="https://www.youtube.com/watch?v=VnRb8aFDK2M",
    ),
    CameraSource(
        camera_id="youtube-ppSuO4c8tQM",
        title="Utsunomiya Cultural Hall Parking - Tochigi",
        stream_url="https://www.youtube.com/watch?v=ppSuO4c8tQM",
    ),
    CameraSource(
        camera_id="youtube-lZrhGLwG0CA",
        title="Aso Roadside Station Parking - Kumamoto",
        stream_url="https://www.youtube.com/watch?v=lZrhGLwG0CA",
    ),
    CameraSource(
        camera_id="youtube-lczVpbHY-JI",
        title="Marunuma Kogen Central Parking - Gunma",
        stream_url="https://www.youtube.com/watch?v=lczVpbHY-JI",
    ),
)
CAMERA_ID = CAMERA_SOURCES[0].camera_id
CAMERA_TITLE = CAMERA_SOURCES[0].title
DEFAULT_CAMERA_URL = CAMERA_SOURCES[0].stream_url
DEFAULT_PROJECT_ID = "pblparkopsfaiq"
DEFAULT_MODEL_PATH = Path(__file__).parent / "models" / "best_gray.pt"
MAX_FRAME_BYTES = 8 * 1024 * 1024
MAX_PREVIEW_BYTES = 512 * 1024
MAX_PREVIEW_WIDTH = 640
MAX_VIDEO_READ_ATTEMPTS = 5
YOUTUBE_STREAM_CACHE_SECONDS = 600
# yt-dlp format selectors tried in order. Live streams rarely expose a single
# muxed "best" format, so prefer video-only streams for frame grabbing and fall
# back to progressively looser selectors.
YOUTUBE_FORMAT_SELECTORS = (
    "bv*[height<=720]/b[height<=720]",
    "bv*/b",
    "best",
)

_model = None
_model_lock = threading.Lock()
_firestore_client = None
_stream_cache: dict[str, tuple[str, float]] = {}
_stream_cache_lock = threading.Lock()


class CameraFrameError(RuntimeError):
    pass


def _get_model() -> YOLO:
    global _model
    if _model is None:
        with _model_lock:
            if _model is None:
                model_path = Path(
                    os.getenv("MODEL_PATH", str(DEFAULT_MODEL_PATH))
                ).expanduser()
                if not model_path.is_file():
                    raise FileNotFoundError(
                        f"Model weights not found: {model_path}. "
                        "Pass --model with the path to best.pt."
                    )
                _model = YOLO(str(model_path))
    return _model


def get_model_classes() -> dict[int, str]:
    names = _get_model().names
    if isinstance(names, dict):
        return {int(class_id): str(name) for class_id, name in names.items()}
    return {class_id: str(name) for class_id, name in enumerate(names)}


def _read_jpeg_frame(camera_url: str) -> np.ndarray:
    request = Request(camera_url, headers={"User-Agent": "ParkOps/1.0"})
    buffer = bytearray()
    total_bytes = 0

    with urlopen(request, timeout=15) as response:
        while total_bytes < MAX_FRAME_BYTES:
            chunk = response.read(64 * 1024)
            if not chunk:
                break
            total_bytes += len(chunk)
            buffer.extend(chunk)
            start = buffer.find(b"\xff\xd8")
            if start >= 0:
                end = buffer.find(b"\xff\xd9", start + 2)
                if end >= 0:
                    encoded = np.frombuffer(buffer[start : end + 2], dtype=np.uint8)
                    frame = cv2.imdecode(encoded, cv2.IMREAD_COLOR)
                    if frame is not None:
                        return frame
                    raise RuntimeError("The camera returned an unreadable JPEG frame")
                if start:
                    del buffer[:start]

    raise RuntimeError("No complete JPEG frame received from the camera")


def _is_youtube_url(camera_url: str) -> bool:
    host = urlsplit(camera_url).netloc.lower().split(":")[0]
    return (
        host == "youtu.be"
        or host == "youtube.com"
        or host.endswith(".youtube.com")
        or host == "youtube-nocookie.com"
        or host.endswith(".youtube-nocookie.com")
    )


def _extract_youtube_stream_url(video_url: str) -> str:
    downloader_class = _load_youtube_downloader()

    last_error: Exception | None = None
    for selector in YOUTUBE_FORMAT_SELECTORS:
        try:
            info = _fetch_youtube_info(downloader_class, video_url, selector)
        except Exception as error:
            # yt-dlp raises its own DownloadError/ExtractorError types, which
            # are not RuntimeError, so they must not escape this function.
            last_error = error
            continue

        stream_url = _pick_stream_url(info)
        if stream_url:
            return stream_url

    raise RuntimeError(
        f"Could not resolve a playable YouTube stream for {video_url}: {last_error}"
    )


def _load_youtube_downloader():
    try:
        from yt_dlp import YoutubeDL
    except ImportError as error:
        raise RuntimeError(
            "yt-dlp is required for YouTube cameras; install it with "
            "pip install -r cloud-inference/requirements.txt"
        ) from error
    return YoutubeDL


def _fetch_youtube_info(downloader_class, video_url: str, selector: str) -> dict:
    options = {
        "quiet": True,
        "no_warnings": True,
        "noplaylist": True,
        "logger": _QuietDownloaderLogger(),
        "format": selector,
    }
    with downloader_class(options) as downloader:
        return downloader.extract_info(video_url, download=False)


class _QuietDownloaderLogger:
    """Silences yt-dlp's own error/warning output; we log the failure instead."""

    def debug(self, message: str) -> None:
        pass

    def info(self, message: str) -> None:
        pass

    def warning(self, message: str) -> None:
        pass

    def error(self, message: str) -> None:
        pass


def _pick_stream_url(info: dict | None) -> str | None:
    if not info:
        return None
    if info.get("entries"):
        return _pick_stream_url(next(iter(info["entries"]), None))

    stream_url = info.get("url")
    if stream_url:
        return str(stream_url)

    for candidate in info.get("formats") or []:
        if candidate.get("url"):
            return str(candidate["url"])
    return None


def _youtube_stream_url(video_url: str) -> str:
    now = time.monotonic()
    with _stream_cache_lock:
        cached = _stream_cache.get(video_url)
        if cached is not None and now - cached[1] < YOUTUBE_STREAM_CACHE_SECONDS:
            return cached[0]

    stream_url = _extract_youtube_stream_url(video_url)
    with _stream_cache_lock:
        _stream_cache[video_url] = (stream_url, now)
    return stream_url


def _read_youtube_frame(video_url: str) -> np.ndarray:
    stream_url = _youtube_stream_url(video_url)
    capture = cv2.VideoCapture(stream_url)
    if not capture.isOpened():
        raise RuntimeError("Could not open the YouTube live stream")

    frame = None
    try:
        for _ in range(MAX_VIDEO_READ_ATTEMPTS):
            received, candidate = capture.read()
            if received and candidate is not None:
                frame = candidate
                break
    finally:
        capture.release()

    if frame is None:
        raise RuntimeError("No decodable frame received from the YouTube live stream")
    return frame


def _read_frame(camera_url: str) -> np.ndarray:
    if _is_youtube_url(camera_url):
        return _read_youtube_frame(camera_url)
    return _read_jpeg_frame(camera_url)


def _encode_frame_preview(frame: np.ndarray) -> bytes:
    height, width = frame.shape[:2]
    scale = min(1.0, MAX_PREVIEW_WIDTH / width)
    preview = (
        cv2.resize(
            frame,
            (round(width * scale), round(height * scale)),
            interpolation=cv2.INTER_AREA,
        )
        if scale < 1
        else frame
    )

    while True:
        for quality in (65, 50, 35):
            encoded_ok, encoded = cv2.imencode(
                ".jpg",
                preview,
                [cv2.IMWRITE_JPEG_QUALITY, quality],
            )
            if not encoded_ok:
                raise RuntimeError("Could not encode the camera frame preview")
            if encoded.nbytes <= MAX_PREVIEW_BYTES:
                return encoded.tobytes()

        preview_height, preview_width = preview.shape[:2]
        if preview_width <= 160 or preview_height <= 120:
            break
        preview = cv2.resize(
            preview,
            (max(1, round(preview_width * 0.75)), max(1, round(preview_height * 0.75))),
            interpolation=cv2.INTER_AREA,
        )

    raise RuntimeError("Camera frame preview exceeds the Firestore size limit")


def _preprocess_frame(frame: np.ndarray) -> tuple[np.ndarray, dict]:
    config = enhancement_config_from_env()
    if not enhancement_enabled_from_env():
        return frame, {"enabled": False}

    enhanced = enhance_frame(frame, **config)
    return enhanced, {
        "enabled": True,
        "sharpenAmount": config["sharpen_amount"],
        "sharpenSigma": config["sharpen_sigma"],
        "targetWidth": config["target_width"],
        "clahe": config["use_clahe"],
        "upscaled": int(enhanced.shape[1]) != int(frame.shape[1]),
    }


def _detect(frame: np.ndarray) -> tuple[dict, list[dict]]:
    prediction = _get_model().predict(
        source=frame,
        device=os.getenv("YOLO_DEVICE", "0"),
        conf=float(os.getenv("CONFIDENCE_THRESHOLD", "0.25")),
        verbose=False,
    )[0]
    detections = []
    names = prediction.names

    if prediction.boxes is not None:
        for box in prediction.boxes:
            class_id = int(box.cls.item())
            coordinates = [round(float(value), 2) for value in box.xyxy[0].tolist()]
            detections.append(
                {
                    "className": str(names[class_id]),
                    "classId": class_id,
                    "confidence": round(float(box.conf.item()), 4),
                    "box": coordinates,
                }
            )

    counts = summarize_detections(detections)
    return counts, detections[:100]


def run_inference(
    camera_id: str = CAMERA_ID,
    camera_title: str = CAMERA_TITLE,
    camera_url: str = DEFAULT_CAMERA_URL,
) -> dict:
    global _firestore_client
    try:
        frame = _read_frame(camera_url)
    except (OSError, RuntimeError, TimeoutError) as error:
        raise CameraFrameError(
            f"Could not read a frame from {camera_id}: {error}"
        ) from error
    frame, frame_enhancement = _preprocess_frame(frame)
    counts, detections = _detect(frame)
    frame_preview = _encode_frame_preview(frame)
    processed_at = datetime.now(timezone.utc)
    result = {
        "cameraId": camera_id,
        "cameraTitle": camera_title,
        "vehicleCount": counts["vehicleCount"],
        "emptySpaceCount": counts["emptySpaceCount"],
        "detections": detections,
        "frameWidth": int(frame.shape[1]),
        "frameHeight": int(frame.shape[0]),
        "framePreview": frame_preview,
        "frameEnhancement": frame_enhancement,
        "processedAt": processed_at,
        "inferenceDevice": str(_get_model().predictor.device),
        "modelName": Path(
            os.getenv("MODEL_PATH", str(DEFAULT_MODEL_PATH))
        ).expanduser().name,
    }

    if _firestore_client is None:
        try:
            firebase_app = firebase_admin.get_app()
        except ValueError:
            firebase_app = firebase_admin.initialize_app(
                options={
                    "projectId": os.getenv(
                        "GOOGLE_CLOUD_PROJECT", DEFAULT_PROJECT_ID
                    )
                }
            )
        _firestore_client = admin_firestore.client(app=firebase_app)
    _firestore_client.collection("camera_inference").document(camera_id).set(result)
    return {**result, "processedAt": processed_at.isoformat()}
