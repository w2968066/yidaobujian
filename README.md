# 一刀不剪 · Yidaobujian

**简体中文** · [English](README.en.md)

一刀不剪是一个本地批量视频处理工具。它可以为同一素材生成多个版本，调整画幅、裁剪、节奏、色彩和音频，并显示每条任务的转码进度。

## 软件截图

![一刀不剪暗黑主题，标题栏显示 VX，队列中显示三个演示文件](docs/screenshots/desktop-dark.png)

<details>
<summary>查看白瓷主题</summary>

![一刀不剪白瓷主题，队列中显示三个演示文件](docs/screenshots/desktop-light.png)

</details>

点标题栏的小眼睛可隐藏或恢复 VX。

## 下载和安装

从 [GitHub Releases](../../releases/latest) 下载对应的安装包。

| 系统 | 安装包 |
| --- | --- |
| Windows 10/11 x64 | `Yidaobujian-<版本>-windows-x64-setup.exe` |
| macOS 15 或更新版本，Apple 芯片 | `Yidaobujian-<版本>-macos-arm64.dmg` |
| macOS 15 或更新版本，Intel 芯片 | `Yidaobujian-<版本>-macos-x86_64.dmg` |

Windows 上运行安装程序。macOS 上打开 DMG，把 **Yidaobujian** 拖到「应用程序」。Windows 安装包未使用 Authenticode 签名，macOS 应用包采用临时签名，未经过 Apple 公证。Release 提供 `SHA256SUMS.txt`，用于核验下载文件。

安装包需要独立安装 FFmpeg 和 FFprobe。推荐使用下列方式，安装后重新打开一刀不剪。

```powershell
# Windows
winget install --id Gyan.FFmpeg --exact
```

```bash
# macOS，先安装 Homebrew
brew install ffmpeg
```

Windows 界面使用微软 Edge WebView2。配备兼容 NVIDIA 显卡和驱动时可选硬件 H.264。macOS 使用系统 WebKit，提供 `libx264` 软件 H.264 编码。

## 使用

1. 添加视频并选择输出文件夹。Windows 默认输出到程序同目录的 `output_v4`，macOS 默认输出到「影片」下的 `Yidaobujian`。
2. 设置每个素材的输出数量、并发数和编码器，按需调整处理参数。
3. 开始处理。可实时查看进度、取消当前批次，或重试失败的素材。

## 隐私

遇到无法启动任务、无法读取素材或编码失败时，可点击窗口右上角的「导出诊断日志」，将保存的文本文件发给维护者。软件在本地记录失败操作和错误原因，自动轮换日志，并对日志中的文件路径和处理任务的素材名做遮盖。发送前可以打开文本检查内容。

视频和音频处理都在本机完成。界面使用系统字体，应用不会上传素材或发送遥测。安装 FFmpeg 时，所选包管理器会连接它的软件源。

## 从源码运行

使用 Python 3.11，并先配置 FFmpeg 和 FFprobe。

```bash
python -m pip install -r requirements.txt
python desktop_app.py
```

Windows 可运行 `./build_exe.ps1` 构建便携 EXE。macOS 可运行 `bash packaging/build_macos.sh` 构建当前架构的 DMG。GitHub Actions 中的 Release 工作流会构建三个平台安装包并发布校验和。

本项目采用 [MIT 许可证](LICENSE)。[FFmpeg](https://ffmpeg.org/) 是独立安装的第三方依赖，适用它自己的许可条款。
