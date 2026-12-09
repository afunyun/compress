#!/usr/bin/env bash
# Wallpaper encode pipeline.
#
# Defaults reproduce the validated "safe" outputs:
#   AV1: SVT-AV1, 10-bit, preset 0, CRF 41, tune=1, 12 fps
#   VP9: libvpx-vp9, 8-bit, 2-pass, CRF 34, cpu-used 0, 12 fps
# 
# 12 fps is achieved with a somewhat funky decimation of the original, keeps 2 of every 5 frames:
#  "eq(mod(n,5),0)+eq(mod(n,5),2)"
# 15 and 10 fps are simpler exact divisions of the 30 fps source.
#
# Both stay below the original targets on day.mp4 and night.mp4:
#   4K   < 2 MB   (day 1.88 MB, night 1.95 MB)
#   1080p < 1 MB  (day 0.91 MB, night 0.95 MB)
#
# Useful overrides:
#   AV1_CRF=42 ./run.sh          # smallest AV1 that still cleared the quality checks
#   FPS=15 ./run.sh              # smoother motion, ~4-5% larger
#   FPS=10 ./run.sh              # ~12% smaller, more temporal judder
#   SVT_PRESET=1 ./run.sh        # much faster AV1 encode, ~1-2% larger
#   CODECS=av1 ./run.sh          # skip the VP9 fallback
#   OUT_DIR=/somewhere ./run.sh  # default: ./final next to this script
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${OUT_DIR:-$SRC_DIR/final}"
FPS="${FPS:-12}"
AV1_CRF="${AV1_CRF:-41}"
VP9_CRF="${VP9_CRF:-34}"
SVT_PRESET="${SVT_PRESET:-0}"
CODECS="${CODECS:-av1 vp9}"
RESOLUTIONS="${RESOLUTIONS:-1080p 4k}"

shopt -s dotglob
inputs=()
if (( $# > 1 )); then
  echo "Usage: $0 [video-file]" >&2
  exit 2
elif (( $# == 1 )); then
  case "$1" in
    /*) inputs=("$1") ;;
    *)  inputs=("$PWD/$1") ;;
  esac
elif [[ -n ${CLIPS:-} ]]; then
  for clip in $CLIPS; do
    inputs+=("$SRC_DIR/$clip.mp4")
  done
else
  for video in "$SRC_DIR"/*.[mM][pP]4; do
    if [[ -f "$video" ]]; then inputs+=("$video"); fi
  done
  if (( ${#inputs[@]} == 0 )); then
    echo "No MP4 files found in $SRC_DIR" >&2
    exit 1
  fi
fi
for video in "${inputs[@]}"; do
  if [[ ! -f "$video" || ! -r "$video" ]]; then
    echo "Cannot read video file: $video" >&2
    exit 1
  fi
done

mkdir -p "$OUT_DIR"
PASS_DIR="$(mktemp -d "${TMPDIR:-/tmp}/vp9-pass.XXXXXX")"
trap 'rm -rf "$PASS_DIR"' EXIT

select_expr() {
  case "$FPS" in
    12) echo "eq(mod(n,5),0)+eq(mod(n,5),2)" ;;
    15) echo "not(mod(n,2))" ;;
    10) echo "not(mod(n,3))" ;;
    6)  echo "not(mod(n,5))" ;;
    *)  echo "unsupported FPS=$FPS (use 6, 10, 12, or 15)" >&2; exit 2 ;;
  esac
}

filters_for() {
  local res="$1"
  local vf
  vf="select='$(select_expr)'"
  if [[ "$res" == "1080p" ]]; then
    vf="$vf,scale=-2:1080:flags=lanczos"
  fi
  echo "$vf,setpts=N/${FPS}/TB"
}

common_out=(-map 0:v:0 -map_metadata -1
  -color_range tv -colorspace bt709 -color_trc bt709 -color_primaries bt709)

encode_av1() {
  local video="$1" clip="$2" res="$3"
  local out="$OUT_DIR/${clip}_av1_${res}.mp4"
  echo "[AV1] $clip $res -> $out"
  ffmpeg -y -hide_banner -loglevel warning -stats \
    -i "$video" "${common_out[@]}" \
    -vf "$(filters_for "$res")" -r "$FPS" \
    -c:v libsvtav1 -pix_fmt yuv420p10le \
    -preset "$SVT_PRESET" -crf "$AV1_CRF" \
    -svtav1-params "tune=1:enable-qm=1:qm-min=0:keyint=500" \
    -movflags +faststart "$out"
}

encode_vp9() {
  local video="$1" clip="$2" res="$3"
  local out="$OUT_DIR/${clip}_vp9_${res}.webm"
  local passlog="$PASS_DIR/${clip}_${res}"
  local vf; vf="$(filters_for "$res")"
  local common=(-y -hide_banner -loglevel warning -stats -i "$video"
    "${common_out[@]}" -vf "$vf" -r "$FPS"
    -c:v libvpx-vp9 -pix_fmt yuv420p -profile:v 0 \
    -b:v 0 -crf "$VP9_CRF" -g 500 -deadline good \
    -row-mt 1 -tile-columns 0 -passlogfile "$passlog")

  echo "[VP9] $clip $res pass 1 -> stats"
  ffmpeg "${common[@]}" -cpu-used 4 -pass 1 -f null /dev/null

  echo "[VP9] $clip $res pass 2 -> $out"
  ffmpeg "${common[@]}" -cpu-used 0 \
    -auto-alt-ref 1 -lag-in-frames 25 \
    -arnr-maxframes 7 -arnr-strength 4 \
    -pass 2 "$out"
}

for codec in $CODECS; do
  for video in "${inputs[@]}"; do
    filename="${video##*/}"
    clip="${filename%.*}"
    for res in $RESOLUTIONS; do
      case "$codec" in
        av1) encode_av1 "$video" "$clip" "$res" ;;
        vp9) encode_vp9 "$video" "$clip" "$res" ;;
        *) echo "unknown codec: $codec" >&2; exit 2 ;;
      esac
    done
  done
done

echo "Done. Outputs in $OUT_DIR"
stat -c '%n %s bytes' "$OUT_DIR"/*
