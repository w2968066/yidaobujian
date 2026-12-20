# Yidaobujian · 一刀不剪

[简体中文](README.md) · **English**

Yidaobujian is a local batch video processing app. It can produce multiple versions of a clip, adjust aspect ratio, crop, pacing, color and audio, and show transcoding progress for each file.

## Screenshots

![Yidaobujian dark theme with a VX contact in the title bar and three demo files in the queue](docs/screenshots/desktop-dark.png)

<details>
<summary>Show the light theme</summary>

![Yidaobujian light theme with three demo files in the queue](docs/screenshots/desktop-light.png)

</details>

Click the eye icon in the title bar to hide or show the VX contact.

## Download and install

Choose the installer for your system from [GitHub Releases](../../releases/latest).

| System | Installer |
| --- | --- |
| Windows 10/11 x64 | `Yidaobujian-<version>-windows-x64-setup.exe` |
| macOS 15 or later, Apple Silicon | `Yidaobujian-<version>-macos-arm64.dmg` |
| macOS 15 or later, Intel | `Yidaobujian-<version>-macos-x86_64.dmg` |

Run the setup program on Windows. On macOS, mount the DMG and drag **Yidaobujian** into Applications. The Windows installer is unsigned, and the macOS app is ad-hoc signed without Apple notarization. Each release includes `SHA256SUMS.txt` for download verification.

Starting in v4.0.4, the installers include Python, FFmpeg, and FFprobe. Windows Setup checks for WebView2 and uses the included Microsoft offline installer when needed. Hardware H.264 is available with a compatible NVIDIA GPU and driver. Software H.264 uses `libx264`. macOS uses the system WebKit.

## Use the app

1. Add videos and choose an output folder. On Windows, the default is `output_v4` next to the app. On macOS, it is `Yidaobujian` under Movies.
2. Set the number of outputs per input, concurrency, and encoder. Adjust the processing settings as needed.
3. Start the batch. Watch live progress, cancel the batch, or retry failed files individually.

## Privacy

If a batch fails to start, a video cannot be read, or encoding fails, use the diagnostic log export button in the upper-right corner and share the saved text file with the maintainer. Logs stay on your computer and rotate automatically. File paths and media names from processing tasks are redacted. You can review the text before sharing it.

Video and audio stay on your computer. The app uses system fonts and does not upload your files or send telemetry.

## Run from source

Use Python 3.11 and install FFmpeg and FFprobe first.

```bash
python -m pip install -r requirements.txt
python desktop_app.py
```

On Windows, place FFmpeg and FFprobe in `bin` before running `./build_exe.ps1` to build a portable EXE. On macOS, run `bash packaging/build_ffmpeg.sh macos-$(uname -m)` to prepare the runtime, then run `bash packaging/build_macos.sh`. The GitHub Actions Release workflow publishes all installers, corresponding third-party source archives, and checksums.

This project is [MIT licensed](LICENSE). The bundled [FFmpeg](https://ffmpeg.org/) and x264 have their own license terms. Their corresponding source is available in the same release.
