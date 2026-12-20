import json
import os
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import video_uniquifier


def main():
    bin_dir = Path(sys.argv[1]).resolve()
    os.environ["PATH"] = ""
    video_uniquifier.APP_DIR = bin_dir.parent
    ffmpeg = video_uniquifier.get_binary("ffmpeg")
    ffprobe = video_uniquifier.get_binary("ffprobe")
    for tool in (ffmpeg, ffprobe):
        if Path(tool).parent != bin_dir:
            raise RuntimeError(f"Unexpected tool location: {tool}")
    if sys.platform == "win32":
        encoders = subprocess.check_output([ffmpeg, "-hide_banner", "-encoders"], text=True)
        if "h264_nvenc" not in encoders:
            raise RuntimeError("Bundled FFmpeg is missing the NVENC encoder")
    with TemporaryDirectory() as temp:
        sample = str(Path(temp) / "smoke.mp4")
        subprocess.run(
            [ffmpeg, "-v", "error", "-f", "lavfi", "-i", "color=size=64x96",
             "-frames:v", "2", "-c:v", "libx264", sample],
            check=True, timeout=30,
        )
        data = subprocess.check_output(
            [ffprobe, "-v", "error", "-show_streams", "-of", "json", sample], timeout=30,
        )
        stream = json.loads(data)["streams"][0]
        if stream["codec_name"] != "h264" or (stream["width"], stream["height"]) != (64, 96):
            raise RuntimeError("Bundled FFprobe did not read the encoded test video")
    print("Bundled FFmpeg and FFprobe passed encoding and probing with empty PATH.")


if __name__ == "__main__":
    main()
