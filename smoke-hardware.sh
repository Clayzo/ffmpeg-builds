#!/usr/bin/env bash
set -euo pipefail

binary=${1:?path to ffmpeg.exe or ffmpeg-vaapi}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
global=()
case $binary in
  *.exe)
    codec=h264_mf
    output=(-c:v h264_mf -hw_encoding 1 -b:v 500000 -pix_fmt nv12)
    ;;
  */ffmpeg-vaapi)
    codec=h264_vaapi
    global=(-vaapi_device "${CLAYZO_VAAPI_DEVICE:-/dev/dri/renderD128}")
    output=(-vf 'format=nv12,hwupload' -c:v h264_vaapi -rc_mode CQP -qp 23 -profile:v high)
    filters=$("$binary" -hide_banner -filters)
    grep -qw hwupload <<< "$filters"
    head -c 38400 /dev/zero | "$binary" -v error -f f32le -ar 48000 -ac 2 -i pipe:0 -c:a aac "$work/audio.mp4"
    ;;
  *) exit 2 ;;
esac
encoders=$("$binary" -hide_banner -encoders)
grep -qw "$codec" <<< "$encoders"
head -c $((256 * 144 * 3 / 2)) /dev/zero > "$work/frame"
input=(-f rawvideo -pixel_format yuv420p -video_size 256x144 -framerate 30 -i pipe:0)
if "$binary" -v error "${global[@]}" "${input[@]}" "${output[@]}" -frames:v 1 -f rawvideo pipe:1 \
    < "$work/frame" > "$work/probe.h264" 2> "$work/probe.log"; then
  test -s "$work/probe.h264"
  "$binary" -v error "${global[@]}" "${input[@]}" "${output[@]}" -movflags +faststart "$work/test.mp4" < "$work/frame"
  test -s "$work/test.mp4"
  echo "$codec encoded an MP4"
elif [ "${REQUIRE_HARDWARE:-0}" = 1 ] || grep -Ei 'unrecognized option|option .* not found|unknown encoder|unknown input format' "$work/probe.log"; then
  cat "$work/probe.log" >&2
  exit 1
else
  cat "$work/probe.log" >&2
  echo "$codec compiled in; hardware probe unavailable"
fi
