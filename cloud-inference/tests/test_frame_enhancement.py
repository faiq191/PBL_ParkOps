import sys
import unittest
from pathlib import Path

import cv2
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from frame_enhancement import enhance_frame

# A tiny parking-lot stand-in: bright bays on dark asphalt, then blurred to
# imitate a soft, low-quality camera feed.
BAYS = ((40, 40, 120, 160), (140, 40, 220, 160), (240, 40, 320, 160))


def _parking_frame(width: int = 320, height: int = 240) -> np.ndarray:
    frame = np.full((height, width, 3), 60, dtype=np.uint8)
    for x1, y1, x2, y2 in BAYS:
        cv2.rectangle(frame, (x1, y1), (x2, y2), (200, 200, 200), -1)
    return cv2.GaussianBlur(frame, (7, 7), 0)


def _edge_energy(image: np.ndarray) -> float:
    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    return float(cv2.Laplacian(gray, cv2.CV_32F).var())


class EnhanceFrameTests(unittest.TestCase):
    def test_sharpening_increases_edge_energy(self):
        frame = _parking_frame()

        enhanced = enhance_frame(frame, target_width=0)

        self.assertEqual(enhanced.shape, frame.shape)
        self.assertEqual(enhanced.dtype, np.uint8)
        self.assertGreater(_edge_energy(enhanced), _edge_energy(frame))

    def test_zero_amount_keeps_pixels_untouched(self):
        frame = _parking_frame()

        enhanced = enhance_frame(frame, sharpen_amount=0, target_width=0)

        np.testing.assert_array_equal(enhanced, frame)

    def test_small_frames_are_upscaled_to_target_width(self):
        frame = _parking_frame(width=320, height=240)

        enhanced = enhance_frame(frame, target_width=640)

        self.assertEqual(enhanced.shape[1], 640)
        self.assertEqual(enhanced.shape[0], 480)

    def test_frames_at_or_above_target_width_are_not_resized(self):
        frame = _parking_frame(width=800, height=600)

        enhanced = enhance_frame(frame, target_width=640, sharpen_amount=0)

        self.assertEqual(enhanced.shape, frame.shape)

    def test_clahe_is_off_by_default(self):
        flat = np.full((120, 160, 3), 128, dtype=np.uint8)

        enhanced = enhance_frame(flat, sharpen_amount=0, target_width=0)

        np.testing.assert_array_equal(enhanced, flat)


if __name__ == "__main__":
    unittest.main()