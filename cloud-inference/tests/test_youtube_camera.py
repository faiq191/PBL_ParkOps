import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import main


class YouTubeCameraTests(unittest.TestCase):
    def setUp(self):
        main._stream_cache.clear()

    def tearDown(self):
        main._stream_cache.clear()

    def test_recognises_youtube_links(self):
        for url in (
            "https://www.youtube.com/watch?v=1vhtYFrjxBw",
            "https://youtu.be/1vhtYFrjxBw",
            "https://www.youtube-nocookie.com/embed/1vhtYFrjxBw",
            "http://m.youtube.com/watch?v=1vhtYFrjxBw",
        ):
            self.assertTrue(main._is_youtube_url(url), url)

    def test_direct_camera_urls_are_not_treated_as_youtube(self):
        for url in (
            "http://118.243.55.168:84/VIDEO.CGI",
            "http://124.155.121.218:3000/webcapture.jpg?command=snap&channel=1",
            "http://notyoutube.com/feed",
        ):
            self.assertFalse(main._is_youtube_url(url), url)

    def test_read_frame_uses_the_youtube_reader_for_youtube_links(self):
        video_url = "https://www.youtube.com/watch?v=1vhtYFrjxBw"

        with (
            patch.object(main, "_read_youtube_frame", return_value="frame") as youtube,
            patch.object(main, "_read_jpeg_frame") as jpeg,
        ):
            self.assertEqual(main._read_frame(video_url), "frame")

        youtube.assert_called_once_with(video_url)
        jpeg.assert_not_called()

    def test_read_frame_uses_the_jpeg_reader_for_direct_cameras(self):
        camera_url = "http://118.243.55.168:84/VIDEO.CGI"

        with (
            patch.object(main, "_read_jpeg_frame", return_value="frame") as jpeg,
            patch.object(main, "_read_youtube_frame") as youtube,
        ):
            self.assertEqual(main._read_frame(camera_url), "frame")

        jpeg.assert_called_once_with(camera_url)
        youtube.assert_not_called()

    def test_stream_url_is_cached_between_calls(self):
        video_url = "https://www.youtube.com/watch?v=1vhtYFrjxBw"

        with patch.object(
            main,
            "_extract_youtube_stream_url",
            return_value="http://example.test/live.m3u8",
        ) as extract:
            first = main._youtube_stream_url(video_url)
            second = main._youtube_stream_url(video_url)

        self.assertEqual(first, second)
        extract.assert_called_once_with(video_url)

    def test_failed_extraction_is_not_cached(self):
        video_url = "https://www.youtube.com/watch?v=1vhtYFrjxBw"

        with patch.object(
            main,
            "_extract_youtube_stream_url",
            side_effect=RuntimeError("stream offline"),
        ):
            with self.assertRaises(RuntimeError):
                main._youtube_stream_url(video_url)

        self.assertNotIn(video_url, main._stream_cache)

    def test_extraction_falls_back_to_the_next_format_selector(self):
        with (
            patch.object(main, "_load_youtube_downloader", return_value=object),
            patch.object(
                main,
                "_fetch_youtube_info",
                side_effect=[Exception("Requested format is not available"), {"url": "http://x/live.m3u8"}],
            ) as fetch,
        ):
            stream_url = main._extract_youtube_stream_url(
                "https://www.youtube.com/watch?v=1vhtYFrjxBw"
            )

        self.assertEqual(stream_url, "http://x/live.m3u8")
        self.assertEqual(fetch.call_count, 2)

    def test_extraction_converts_ytdlp_errors_to_runtime_error(self):
        # yt-dlp raises DownloadError, which is not a RuntimeError. The worker
        # only treats RuntimeError as "skip this camera", so it must be wrapped.
        with (
            patch.object(main, "_load_youtube_downloader", return_value=object),
            patch.object(main, "_fetch_youtube_info", side_effect=Exception("boom")),
        ):
            with self.assertRaises(RuntimeError):
                main._extract_youtube_stream_url(
                    "https://www.youtube.com/watch?v=1vhtYFrjxBw"
                )

    def test_pick_stream_url_reads_playlist_entries_and_formats(self):
        self.assertEqual(
            main._pick_stream_url({"entries": [{"url": "http://x/entry"}]}),
            "http://x/entry",
        )
        self.assertEqual(
            main._pick_stream_url({"formats": [{"url": "http://x/format"}]}),
            "http://x/format",
        )
        self.assertIsNone(main._pick_stream_url({}))


if __name__ == "__main__":
    unittest.main()