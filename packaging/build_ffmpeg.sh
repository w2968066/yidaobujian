#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
platform="$1"
ffmpeg_version=8.1.1
x264_ref=31e19f92f00c7003fa115047ce50978bc98c3a0d
nv_ref=n12.2.72.0
workspace="$(pwd)/build/ffmpeg-runtime"
prefix="$workspace/prefix"
mkdir -p "$workspace" bin release-assets

download() {
  if [[ ! -s "$workspace/$2" ]]; then
    curl --fail --location --retry 3 --silent --show-error "$1" --output "$workspace/$2.part"
    mv "$workspace/$2.part" "$workspace/$2"
  fi
}

download "https://ffmpeg.org/releases/ffmpeg-$ffmpeg_version.tar.xz" ffmpeg.tar.xz
download "https://codeload.github.com/mirror/x264/tar.gz/$x264_ref" x264.tar.gz
archives=(ffmpeg.tar.xz x264.tar.gz)
tar -xf "$workspace/ffmpeg.tar.xz" -C "$workspace"
tar -xf "$workspace/x264.tar.gz" -C "$workspace"
flags=(--enable-static --disable-shared)
if [[ "$platform" == windows-x64 ]]; then
  download "https://codeload.github.com/FFmpeg/nv-codec-headers/tar.gz/refs/tags/$nv_ref" nv-codec-headers.tar.gz
  archives+=(nv-codec-headers.tar.gz)
  tar -xf "$workspace/nv-codec-headers.tar.gz" -C "$workspace"
  make -C "$workspace/nv-codec-headers-$nv_ref" PREFIX="$prefix" install
  flags+=(--enable-ffnvcodec --enable-nvenc --extra-ldflags=-static)
  suffix=.exe
else
  export MACOSX_DEPLOYMENT_TARGET=15.0
  suffix=''
fi

jobs="$(getconf _NPROCESSORS_ONLN || echo 3)"
(
  cd "$workspace/x264-$x264_ref"
  ./configure --prefix="$prefix" --enable-static --disable-cli --disable-opencl
  make -j "$jobs"
  make install
)
(
  cd "$workspace/ffmpeg-$ffmpeg_version"
  export PKG_CONFIG_PATH="$prefix/lib/pkgconfig"
  ./configure --prefix="$prefix" --disable-autodetect --disable-doc --disable-debug \
    --disable-ffplay --enable-gpl --enable-libx264 --pkg-config-flags=--static "${flags[@]}"
  make -j "$jobs" "ffmpeg$suffix" "ffprobe$suffix"
)
for tool in ffmpeg ffprobe; do
  cp "$workspace/ffmpeg-$ffmpeg_version/$tool$suffix" "bin/$tool$suffix"
done

version="$(tr -d '\r\n' < VERSION)"
source_name="Yidaobujian-$version-ffmpeg-source-$platform.tar.gz"
{
  printf 'FFmpeg and FFprobe %s with x264, GPL version 2 or later.\n' "$ffmpeg_version"
  printf 'Corresponding source and build script: https://github.com/w2968066/yidaobujian/releases/download/v%s/%s\n\n' "$version" "$source_name"
  cat "$workspace/ffmpeg-$ffmpeg_version/COPYING.GPLv2"
} > build/FFMPEG-LICENSE.txt
for index in "${!archives[@]}"; do
  archives[$index]="build/ffmpeg-runtime/${archives[$index]}"
done
tar -czf "release-assets/$source_name" VERSION packaging/build_ffmpeg.sh "${archives[@]}"
