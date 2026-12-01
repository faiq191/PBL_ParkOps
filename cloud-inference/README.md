# Run ParkOps camera inference locally

This semester-project setup runs the YOLO worker on your computer. It reads
frames from three public parking cameras, runs `best.pt` locally, then
writes counts and detections to one Firestore document per camera in project
`pblparkopsfaiq`. The Flutter app listens to the selected camera's document.

No Cloud Run service, Cloud Scheduler job, model bucket, or Google Cloud
billing setup is needed. Your computer must remain on, connected to the
internet, and running the Python worker for new results to appear. The worker
processes all three cameras immediately, then starts another pass every 30
seconds.

The laptop operator starts the worker when the team asks for ML results and
stops it with **Ctrl+C** when they are done. The app reads the shared results
from Firestore, so teammates do not need the model, Python, or a connection to
the laptop's local network. Each camera result is stored in
`camera_inference/opentopia-<camera id>`. When a result is more than two
minutes old, the Camera tab marks it as stale and tells users to ask the laptop
operator to start the worker.

## 1. Put the model files on your computer

Keep model weights out of Git. Put the `.pt` files in:

```text
cloud-inference/models/
```

The worker will show a numbered menu at startup. The current model files are
`parkops_gray.pt`, `parkops_normal.pt`, and `parkops_polinema_merged.pt`. The
menu is sorted by filename and lists the actual files found in this folder.
Choose one by entering its number. To skip the menu, pass a model path with
`--model`.

## 2. Install local dependencies (Windows PowerShell)

Use Python 3.11-3.13 (3.14 also installs with the pinned CUDA 12.6 wheels).
From the repository root:

```powershell
python -m venv .\cloud-inference\.venv
.\cloud-inference\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install -r .\cloud-inference\requirements.txt
```

This requirements file installs the CUDA 12.6 build of PyTorch and its matching
TorchVision. For an NVIDIA GPU, the included PyTorch runtime is enough; you do
not need to install the full CUDA Toolkit separately. The Windows NVIDIA driver
must support CUDA 12.6 or newer. The configured GTX 1650 and driver 555.97 were
verified with this setup.

The pinned pair (`torch==2.9.1+cu126`, `torchvision==0.24.1+cu126`) has wheels
for Python 3.10 up to 3.14, so it also installs on a newer interpreter. If pip
still reports `No matching distribution found for torch`, check
`python --version`: the older CUDA 12.4 wheels stopped at torch 2.6.0 and have
no Python 3.14 build at all. Install into the virtual environment from the
steps above rather than an Anaconda base environment, where pip falls back to a
user install and mixes with conda packages.

If PowerShell prevents environment activation, run the venv interpreter
directly instead:

```powershell
.\cloud-inference\.venv\Scripts\python.exe -m pip install -r .\cloud-inference\requirements.txt
```

PyTorch and Ultralytics may take a while and use several GB of disk space.
The worker selects CUDA GPU 0 by default and fails rather than silently using
the CPU if CUDA is unavailable. Use `--device cpu` only if you intentionally
want CPU inference.

## 3. Allow your local worker to write to Firestore

The worker uses Application Default Credentials (ADC); it does not use a
service-account key file. Install the Google Cloud CLI if it is not already
installed, then authenticate with the Google account that has access to the
Firebase project:

```powershell
gcloud auth application-default login
```

The account needs the **Cloud Datastore User** IAM role
(`roles/datastore.user`) on project `pblparkopsfaiq` to write the result
document. Ask the Firebase/Google Cloud project owner to grant this role if
your account does not already have it. This login does not require enabling
billing by itself.

The Flutter client's Firestore rule still allows signed-in app users to read
`camera_inference` and denies client writes. The local worker uses ADC and
Firestore IAM, so its writes are not controlled by client security rules.

## 4. Check the model's actual class labels

From the repository root, run:

```powershell
.\cloud-inference\.venv\Scripts\python.exe .\cloud-inference\run_local.py --model "D:\path\to\best.pt" --show-classes
```

The output should show the model's two labels: `busy` and `empty`. The worker
counts only the exact, case-sensitive label `busy` as vehicles and `empty` as
empty spaces.

## 5. Run one inference, then keep it running

First try one frame/result:

```powershell
.\cloud-inference\.venv\Scripts\python.exe .\cloud-inference\run_local.py `
  --project pblparkopsfaiq `
  --once
```

Select a model when prompted. To keep the worker available for your teammates,
run the same command without `--once`. It starts immediately, then processes
all three camera feeds every 30 seconds. Press **Ctrl+C** to stop. To run
without a prompt, pass `--model "D:\path\to\model.pt"`. The `--camera-url`
option overrides only the 17916 feed.

The worker logs the inference device after each successful camera frame. It
should say `cuda:0` when using the first NVIDIA GPU.

Once inference succeeds, the worker logs the counts and updates that camera's
Firestore document. Open the app's Camera tab while signed in and choose a
camera to see its frame, detections, and counts. A camera that cannot provide
a frame is reported in the terminal while the worker continues to the other
cameras; model or Firestore errors are reported and stop the worker.

The configured feeds are:

| Firestore document | Camera | Frame URL |
|---|---|---|
| `opentopia-17916` | Parking with Apartment View - Osaka | `http://118.243.55.168:84/VIDEO.CGI` |
| `opentopia-17921` | Parking Lot - Tokyo | `http://119.242.68.125:84/VIDEO.CGI` |
| `insecam-945438` | Insecam Camera 945438 | `http://124.155.121.218:3000/webcapture.jpg?command=snap&channel=1` |
| `youtube-1vhtYFrjxBw` | Zao Ropeway Parking No.1 - Yamagata | `https://www.youtube.com/watch?v=1vhtYFrjxBw` |
| `youtube-_1PfF1v9GJc` | Kusatsu Onsen Free Parking - Gunma | `https://www.youtube.com/watch?v=_1PfF1v9GJc` |
| `youtube-gQUoJ6inXK4` | Kromeriz Square Parking - Czechia | `https://www.youtube.com/watch?v=gQUoJ6inXK4` |
| `youtube-1bVPiIOim4I` | Katsuura Coast Sunset Cam - Chiba | `https://www.youtube.com/watch?v=1bVPiIOim4I` |
| `youtube-VnRb8aFDK2M` | Tenguyama Parking No.1 - Kusatsu | `https://www.youtube.com/watch?v=VnRb8aFDK2M` |
| `youtube-ppSuO4c8tQM` | Utsunomiya Cultural Hall Parking - Tochigi | `https://www.youtube.com/watch?v=ppSuO4c8tQM` |
| `youtube-lZrhGLwG0CA` | Aso Roadside Station Parking - Kumamoto | `https://www.youtube.com/watch?v=lZrhGLwG0CA` |
| `youtube-lczVpbHY-JI` | Marunuma Kogen Central Parking - Gunma | `https://www.youtube.com/watch?v=lczVpbHY-JI` |

`--interval` controls the seconds between complete passes over all cameras.
`--camera-url` only overrides the 17916 feed; the rest use their configured
URLs.

## YouTube camera feeds

YouTube cameras are not direct JPEG streams, so the worker resolves the live
stream with `yt-dlp` and decodes one frame through OpenCV instead. That requires
the `yt-dlp` package from `requirements.txt`; without it, only the YouTube
cameras fail and the direct JPEG feeds keep working. Resolved stream URLs are
cached for ten minutes so each pass does not re-extract every video.

A YouTube live stream can end, go private, or block embedding, and a pass over
eleven cameras is slower than one over three. Raise `--interval` to 60 or more
if a pass does not finish within the current interval. If yt-dlp cannot resolve
a format, the worker tries looser format selectors and then reports that camera
as failed while the other feeds keep updating.

## Frame sharpening

Public CCTV feeds are small and heavily compressed, so the worker preprocesses
every frame before YOLO sees it: frames narrower than `--target-width` are
upscaled, then an unsharp mask restores edge contrast. The same sharpened frame
is encoded as the preview, so the image in the app is exactly what the model
analysed and detection boxes stay aligned.

Defaults are conservative, `--sharpen-amount 1.0` and `--sharpen-sigma 3.0`.
For a dark or washed-out feed add `--clahe`, which equalises local contrast on
the lightness channel only. Set `--sharpen-amount 0`, or pass `--no-enhance`, to
send the raw frame instead. Sharpening too aggressively can create halos and
extra false positives, so tune it per feed and compare results:

```powershell
# Raw frames, for comparison
.\cloud-inference\venv\Scripts\python.exe .\cloud-inference\run_local.py --once --no-enhance

# Stronger sharpening for a soft feed
.\cloud-inference\venv\Scripts\python.exe .\cloud-inference\run_local.py --once `
  --sharpen-amount 1.5 --sharpen-sigma 4 --target-width 960
```

Each Firestore result also stores a `frameEnhancement` map (`enabled`,
`sharpenAmount`, `sharpenSigma`, `targetWidth`, `clahe`, `upscaled`) so you can
confirm which settings produced a document.

## Add another camera feed

Adding a camera only to `lib/features/parking/data/camera_feeds.dart` adds it
to the app's camera selector and lets users open its provider page. It does
not start inference for that feed. The app looks for a Firestore document
whose ID matches the selected feed ID, so until the worker publishes that
document the app shows that it is waiting for the laptop worker.

To enable inference for a new camera, add the same camera ID, title, and
direct JPEG/MJPEG frame URL to `CAMERA_SOURCES` in
`cloud-inference/main.py`, as well as an app entry with its provider page URL in
`lib/features/parking/data/camera_feeds.dart`. The worker writes results to
`camera_inference/<camera id>`, so both entries must use exactly the same ID.
Confirm the direct frame URL returns a JPEG frame, then stop and restart the
worker; it reads `CAMERA_SOURCES` when it starts.

## Limits

The worker counts model detections per sampled frame. It does not yet map
detections to specific parking bays or confirm bay availability. The camera is
a public third-party feed and may be unavailable or change format. Use it only
if its terms allow automated processing.

## Tests

From the repository root:

```powershell
python -m unittest discover -s cloud-inference/tests -v
```
