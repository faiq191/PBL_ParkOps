import argparse
import sys
import unittest
from pathlib import Path
from unittest.mock import call, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import run_local
from main import CAMERA_ID, CAMERA_SOURCES, DEFAULT_CAMERA_URL


class CameraSourceTests(unittest.TestCase):
    def test_all_parking_cameras_are_configured(self):
        self.assertEqual(
            [camera.camera_id for camera in CAMERA_SOURCES],
            [
                "opentopia-17916",
                "opentopia-17921",
                "insecam-945438",
                "youtube-1vhtYFrjxBw",
                "youtube-_1PfF1v9GJc",
                "youtube-gQUoJ6inXK4",
                "youtube-1bVPiIOim4I",
                "youtube-VnRb8aFDK2M",
                "youtube-ppSuO4c8tQM",
                "youtube-lZrhGLwG0CA",
                "youtube-lczVpbHY-JI",
            ],
        )
        self.assertEqual(
            [camera.stream_url for camera in CAMERA_SOURCES[:3]],
            [
                "http://118.243.55.168:84/VIDEO.CGI",
                "http://119.242.68.125:84/VIDEO.CGI",
                "http://124.155.121.218:3000/webcapture.jpg?command=snap&channel=1",
            ],
        )

    def test_every_camera_id_is_unique(self):
        ids = [camera.camera_id for camera in CAMERA_SOURCES]

        self.assertEqual(len(ids), len(set(ids)))

    def test_worker_passes_each_configured_camera_to_inference(self):
        args = argparse.Namespace(
            model=Path(__file__),
            camera_url=DEFAULT_CAMERA_URL,
            project="pblparkopsfaiq",
            confidence=0.25,
            device="0",
            show_classes=False,
            no_enhance=False,
            sharpen_amount=1.0,
            sharpen_sigma=3.0,
            target_width=640,
            clahe=False,
            once=True,
            interval=30,
        )
        results = [
            {
                "vehicleCount": 1,
                "emptySpaceCount": 2,
                "detections": [],
                "inferenceDevice": "cpu",
            }
            for _ in CAMERA_SOURCES
        ]

        with (
            patch.object(run_local, "_arguments", return_value=args),
            patch.object(run_local, "run_inference", side_effect=results) as infer,
        ):
            run_local.main()

        self.assertEqual(
            infer.call_args_list,
            [
                call(
                    camera_id=camera.camera_id,
                    camera_title=camera.title,
                    camera_url=(
                        DEFAULT_CAMERA_URL
                        if camera.camera_id == CAMERA_ID
                        else camera.stream_url
                    ),
                )
                for camera in CAMERA_SOURCES
            ],
        )


if __name__ == "__main__":
    unittest.main()
