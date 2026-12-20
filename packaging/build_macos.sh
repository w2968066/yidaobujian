#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
python_bin="${PYTHON:-python3}"
version="$(cat VERSION)"
arch="$(uname -m)"
iconset="build/Yidaobujian.iconset"
mkdir -p "$iconset" release-assets

for size in 16 32 128 256 512; do
  sips -z "$size" "$size" assets/app-icon.png --out "$iconset/icon_${size}x${size}.png" >/dev/null
  pixels=$((size * 2))
  sips -z "$pixels" "$pixels" assets/app-icon.png --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o build/Yidaobujian.icns

"$python_bin" -m pip install -r requirements-build.txt
"$python_bin" -m py_compile desktop_app.py video_uniquifier.py
"$python_bin" packaging/collect_notices.py

set --
contact_file=build/contact.bundled.json
if [[ -f "$contact_file" ]]; then
  set -- --add-data "$contact_file:."
fi

"$python_bin" -m PyInstaller --noconfirm --clean --onedir --windowed \
  --name Yidaobujian --target-arch "$arch" --osx-bundle-identifier org.yidaobujian.desktop \
  --icon build/Yidaobujian.icns --add-data 'yidaobujian_v4_ui_final.html:.' \
  --add-data 'VERSION:.' --add-data 'assets:assets' --add-data 'LICENSE:.' \
  --add-binary 'bin/ffmpeg:bin' --add-binary 'bin/ffprobe:bin' \
  --add-data 'build/FFMPEG-LICENSE.txt:.' \
  --add-data 'build/THIRD_PARTY_NOTICES.txt:.' "$@" desktop_app.py

app="dist/Yidaobujian.app"
cmp -s VERSION "$app/Contents/Resources/VERSION"
if [[ -f "$contact_file" ]]; then
  cmp -s "$contact_file" "$app/Contents/Resources/contact.bundled.json"
  echo 'Verified the bundled VX contact.'
fi
plist="$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" "$plist"
if ! /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $version" "$plist" 2>/dev/null; then
  /usr/libexec/PlistBuddy -c "Add :CFBundleVersion string $version" "$plist"
fi
lipo "$app/Contents/MacOS/Yidaobujian" -verify_arch "$arch"
for tool in ffmpeg ffprobe; do
  lipo "$app/Contents/Frameworks/bin/$tool" -verify_arch "$arch"
done
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"

stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT
ditto "$app" "$stage/Yidaobujian.app"
ln -s /Applications "$stage/Applications"
dmg="release-assets/Yidaobujian-${version}-macos-${arch}.dmg"
hdiutil create -ov -volname Yidaobujian -srcfolder "$stage" -format UDZO "$dmg"
hdiutil verify "$dmg"
mount="$stage/mounted"
mkdir "$mount"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$dmg"
trap 'hdiutil detach "$mount" && rm -rf -- "$stage"' EXIT
"$python_bin" packaging/check_runtime.py "$mount/Yidaobujian.app/Contents/Frameworks/bin"
