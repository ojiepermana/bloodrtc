#!/bin/sh
# Keep browser tooling separate from the native package.
set -eu
cd "$(dirname "$0")/.."
case "${1:-}" in
  "") exec ./packages/rtc/scripts/prepare-rtc.sh ;;
  --browser)
    tools="$PWD/.blood/rtc-tools"
    mkdir -p "$tools"
    if [ ! -x "$tools/venv/bin/python" ]; then uv venv "$tools/venv"; fi
    python="$tools/venv/bin/python"
    uv pip install --python "$python" imageio-ffmpeg==0.8.2
    ln -sf "$("$python" -c 'import imageio_ffmpeg; print(imageio_ffmpeg.get_ffmpeg_exe())')" "$tools/ffmpeg"
    npm install --prefix "$tools" --no-save --no-audit --no-fund playwright@1.66.1
    PLAYWRIGHT_BROWSERS_PATH="$tools/browsers" \
      "$tools/node_modules/.bin/playwright" install chromium --no-shell
    exit 0 ;;
  *) echo "Usage: $0 [--browser]" >&2; exit 2 ;;
esac
