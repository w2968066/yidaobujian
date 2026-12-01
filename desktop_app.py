import json
import logging
import os
import secrets
import subprocess
import sys
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed
from dataclasses import dataclass, field
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Event, Lock, Thread

import webview
from webview.dom import DOMEventHandler

from video_uniquifier import (
    APP_DIR, NO_WINDOW, VIDEO_EXTENSIONS, build_ffmpeg_command, get_binary,
    probe_video, run_ffmpeg_with_progress, sample_params,
)


VIDEO_FILTER = f"视频文件 ({';'.join('*' + ext for ext in sorted(VIDEO_EXTENSIONS))})"
DEFAULT_OUTPUT = Path.home() / "Movies" / "Yidaobujian" if sys.platform == "darwin" else APP_DIR / "output_v4"


def read_wechat():
    config_dir = (
        Path.home() / "Library" / "Application Support" / "Yidaobujian"
        if sys.platform == "darwin" else APP_DIR
    )
    sources = (
        config_dir / "contact.local.json",
        Path(__file__).with_name("contact.bundled.json"),
    )
    for source in sources:
        try:
            data = json.loads(source.read_text(encoding="utf-8-sig"))
        except (OSError, ValueError):
            continue
        if isinstance(data, dict) and isinstance(data.get("wechat"), str):
            return data["wechat"].strip()
    return ""


def video_display_info(meta):
    minutes, seconds = divmod(max(0, int(meta["duration"])), 60)
    return {"dur": f"{minutes:02d}:{seconds:02d}", "res": f"{meta['width']}×{meta['height']}"}


def describe_videos(paths):
    videos = []
    for raw_path in paths:
        path = Path(raw_path).resolve()
        if path.suffix.lower() not in VIDEO_EXTENSIONS:
            continue
        try:
            display_info = video_display_info(probe_video(path))
        except (OSError, subprocess.CalledProcessError, ValueError):
            display_info = {"dur": "--:--", "res": "读取失败"}
        videos.append({"path": str(path), "name": path.name, **display_info})
    return videos


@dataclass
class FileRun:
    file_id: int
    source: Path
    progress: list[float]
    remaining: int
    started: float | None = None
    meta: dict | None = None
    probe_error: str = ""
    error: str = ""
    cancelled: bool = False
    lock: Lock = field(default_factory=Lock)


def error_text(exc):
    if isinstance(exc, subprocess.CalledProcessError) and exc.stderr:
        return exc.stderr.strip() or str(exc)
    return str(exc)


class Api:
    def __init__(self):
        self._window = None
        self._closed = Event()
        self._lock = Lock()
        self._stop_event = None
        self._futures = ()

    def get_env_info(self) -> dict:
        info = {
            "ffmpeg_ok": False, "nvenc_ok": False, "libx264_ok": False,
            "default_output": str(DEFAULT_OUTPUT), "wechat": read_wechat(),
        }
        try:
            ffmpeg = get_binary("ffmpeg")
            for binary in (ffmpeg, get_binary("ffprobe")):
                subprocess.run(
                    [binary, "-version"], capture_output=True, check=True, timeout=5, **NO_WINDOW
                )
        except (OSError, subprocess.SubprocessError):
            return info

        info["ffmpeg_ok"] = True
        encoders = [("libx264", "libx264_ok")]
        if sys.platform == "win32":
            encoders.append(("h264_nvenc", "nvenc_ok"))
        for encoder, flag in encoders:
            try:
                result = subprocess.run(
                    [ffmpeg, "-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i",
                     "color=size=1080x1920", "-frames:v", "1", "-c:v", encoder,
                     "-pix_fmt", "yuv420p", "-f", "null", "-"],
                    capture_output=True, timeout=5, **NO_WINDOW,
                )
                info[flag] = result.returncode == 0
            except (OSError, subprocess.SubprocessError):
                continue
        return info

    def pick_videos(self) -> list[dict]:
        paths = self._window.create_file_dialog(
            webview.FileDialog.OPEN, allow_multiple=True, file_types=(VIDEO_FILTER,)
        )
        return describe_videos(paths or ())

    def pick_output_dir(self) -> str:
        paths = self._window.create_file_dialog(webview.FileDialog.FOLDER)
        return str(Path(paths[0]).resolve()) if paths else ""

    def open_output_dir(self, path: str) -> None:
        if not path or not Path(path).is_dir():
            return
        directory = str(Path(path).resolve())
        if sys.platform == "darwin":
            subprocess.run(["/usr/bin/open", directory], check=True)
        else:
            os.startfile(directory)

    def start_batch(self, payload: dict) -> dict:
        try:
            files = [(file["id"], Path(file["path"]).resolve()) for file in payload["files"]]
            variants, workers = int(payload["variants"]), int(payload["workers"])
            encoder = payload["encoder"]
            if not files or not 1 <= variants <= 50 or not 1 <= workers <= 16:
                raise ValueError("请检查素材、裂变数量和并发数")
            if encoder not in {"libx264", "h264_nvenc"}:
                raise ValueError("未知编码器")

            output_dir = Path(payload["outputDir"].strip() or DEFAULT_OUTPUT).resolve()
            source_paths = {path for _, path in files}
            if len({path.stem.casefold() for _, path in files}) != len(files):
                raise ValueError("队列中有同名素材，请分批处理以避免输出互相覆盖")
            for _, source in files:
                for variant in range(1, variants + 1):
                    if self._output_path(output_dir, source, variant).resolve() in source_paths:
                        raise ValueError("输出文件会覆盖源视频，请选择其他输出目录")

            options = dict(payload["options"])
            options.update(force_9_16=bool(payload["force916"]), allow_hflip=bool(payload["allowHflip"]))
            for binary in ("ffmpeg", "ffprobe"):
                get_binary(binary)
        except (KeyError, OSError, TypeError, ValueError) as exc:
            return {"ok": False, "error": str(exc)}

        with self._lock:
            if self._stop_event is not None or self._closed.is_set():
                return {"ok": False, "error": "当前无法启动新任务"}
            self._stop_event = Event()
            Thread(
                target=self._run_batch,
                args=(files, output_dir, variants, workers, encoder, options, self._stop_event),
                daemon=True,
            ).start()
        return {"ok": True}

    def stop_batch(self) -> None:
        with self._lock:
            if self._stop_event is not None:
                self._stop_event.set()
                for future in self._futures:
                    future.cancel()

    @staticmethod
    def _output_path(output_dir, source, variant):
        return output_dir / f"{source.stem}_u{variant:02d}.mp4"

    def _emit(self, method, *args):
        if not self._closed.is_set():
            try:
                arguments = ", ".join(json.dumps(arg) for arg in args)
                self._window.evaluate_js(f"window.YidaobujianUI.{method}({arguments})")
            except Exception:
                logging.exception("界面回调失败 (%s)", method)

    def _run_variant(self, run, index, output_dir, encoder, options, stop_event):
        if stop_event.is_set():
            return "cancelled", ""
        with run.lock:
            if stop_event.is_set():
                return "cancelled", ""
            if run.started is None:
                run.started = time.monotonic()
                self._emit("onFileProgress", run.file_id, 0)
                try:
                    run.meta = probe_video(run.source)
                except (OSError, subprocess.CalledProcessError, ValueError) as exc:
                    run.probe_error = error_text(exc)
                else:
                    self._emit("onFileProgress", run.file_id, 0, video_display_info(run.meta))
            if run.probe_error:
                return "failed", run.probe_error

        if stop_event.is_set():
            return "cancelled", ""
        output = self._output_path(output_dir, run.source, index + 1)
        params = sample_params(run.meta, secrets.randbits(64), options)

        def report(pct):
            with run.lock:
                run.progress[index] = pct
                average = sum(run.progress) / len(run.progress)
                self._emit("onFileProgress", run.file_id, average)

        # Publish only a completed MP4, including when overwriting a prior variant.
        with TemporaryDirectory(prefix=".yidaobujian-", dir=output_dir) as scratch:
            temporary = Path(scratch) / output.name
            command = build_ffmpeg_command(run.source, temporary, run.meta, params, encoder)
            result = run_ffmpeg_with_progress(command, params["out_dur"], report, stop_event)
            if result["status"] == "cancelled" or stop_event.is_set():
                return "cancelled", ""
            if result["status"] == "failed":
                return "failed", result["error"]
            temporary.replace(output)

        return "done", ""

    def _run_batch(self, files, output_dir, variants, workers, encoder, options, stop_event):
        results = Counter()
        remaining = {
            file_id: FileRun(file_id, path, [0.0] * variants, variants) for file_id, path in files
        }

        def finish(file_id, status, elapsed="", error=""):
            results[status] += 1
            remaining.pop(file_id)
            self._emit("onFileDone", file_id, status, elapsed, error)

        try:
            output_dir.mkdir(parents=True, exist_ok=True)
            with ThreadPoolExecutor(max_workers=workers) as executor:
                with self._lock:
                    futures = {}
                    if not stop_event.is_set():
                        futures = {
                            executor.submit(
                                self._run_variant, run, index, output_dir, encoder, options, stop_event,
                            ): run for run in remaining.values() for index in range(variants)
                        }
                    self._futures = tuple(futures)
                for future in as_completed(futures):
                    run = futures[future]
                    if future.cancelled():
                        status, error = "cancelled", ""
                    else:
                        try:
                            status, error = future.result()
                        except Exception as exc:
                            status, error = "failed", error_text(exc)

                    run.remaining -= 1
                    if status == "failed" and not run.error:
                        run.error = error
                    run.cancelled |= status == "cancelled"
                    if run.remaining == 0:
                        if run.error:
                            finish(run.file_id, "failed", error=run.error)
                        elif run.cancelled:
                            finish(run.file_id, "cancelled")
                        else:
                            elapsed = time.monotonic() - run.started
                            finish(run.file_id, "done", f"{elapsed:.1f}s")
        except Exception as exc:
            for file_id in list(remaining):
                finish(file_id, "failed", error=str(exc))
        finally:
            for file_id in list(remaining):
                finish(file_id, "cancelled")
            with self._lock:
                self._futures = ()
                self._stop_event = None
            self._emit("onBatchDone", {
                "done": results["done"], "failed": results["failed"],
                "cancelled": results["cancelled"], "variants": variants,
            })

    def _register_drop(self):
        def on_drop(event):
            files = event.get("dataTransfer", {}).get("files", ())
            paths = [file["pywebviewFullPath"] for file in files if file.get("pywebviewFullPath")]
            self._emit("onVideosPicked", describe_videos(paths))

        self._window.dom.get_element("#queueList").events.drop += DOMEventHandler(
            on_drop, prevent_default=True
        )

    def _on_close(self):
        self._closed.set()
        self.stop_batch()


def main():
    api = Api()
    html_path = Path(__file__).with_name("yidaobujian_v4_ui_final.html")
    api._window = webview.create_window(
        "一刀不剪 v4.0", url=str(html_path), js_api=api, width=1080, height=740,
        min_size=(920, 660), background_color="#0E0E10",
    )
    api._window.events.loaded += api._register_drop
    api._window.events.closing += api._on_close
    icon_path = html_path.parent / "assets" / "app-icon.ico"
    if sys.platform == "win32":
        webview.start(gui="edgechromium", debug=False, icon=str(icon_path))
    else:
        webview.start(debug=False)


if __name__ == "__main__":
    main()
