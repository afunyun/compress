
# Recommended AV1 (SVT-AV1) Best overall quality + size

`libsvtav1`, 10-bit, `-preset 0`, `-crf 41`, `tune=1`, `enable-qm=1:qm-min=0:keyint=500`, 12 fps.

| Clip  | Resolution |     Bytes |  VMAF | PSNR-Y | SSIM-Y |   NEG |
|-------|------------|----------:|------:|-------:|-------:|------:|
| day   | 1080p      |   910,256 | 92.60 |  46.51 | 0.9885 | 90.58 |
| night | 1080p      |   949,201 | 92.19 |  46.72 | 0.9900 | 90.19 |
| day   | 4K         | 1,880,352 | 97.01 |  47.86 | 0.9885 | 95.54 |
| night | 4K         | 1,946,987 | 96.58 |  48.17 | 0.9904 | 95.18 |

All four clear the original-output checkss with margin and stay under the size targets.

## Smaller AV1: CRF 42

Same settings except `-crf 42`. These are the smallest encodes that still cleared quality standards check for both clips, though the night margins are tighter.

| Clip  | Resolution |     Bytes |  VMAF | PSNR-Y | SSIM-Y |   NEG |
|-------|------------|----------:|------:|-------:|-------:|------:|
| day   | 1080p      |   865,957 | 92.31 |  46.34 | 0.9883 | 90.25 |
| night | 1080p      |   900,037 | 91.83 |  46.53 | 0.9898 | 89.82 |
| day   | 4K         | 1,767,916 | 96.81 |  47.71 | 0.9883 | 95.31 |
| night | 4K         | 1,838,068 | 96.36 |  48.04 | 0.9903 | 94.93 |

## Smoother-motion: 15 fps

At CRF 42, 15 fps costs only ~4-5% more than 12 fps and improves per-frame quality. It also stays under the size targets for both clips.

| Clip  | Resolution |     Bytes |  VMAF | PSNR-Y | SSIM-Y |   NEG |
|-------|------------|----------:|------:|-------:|-------:|------:|
| day   | 1080p      |   899,291 | 92.83 |  46.74 | 0.9886 | 90.89 |
| night | 1080p      |   947,598 | 92.24 |  46.93 | 0.9901 | 90.32 |
| day   | 4K         | 1,848,305 | 97.27 |  47.98 | 0.9885 | 95.82 |
| night | 4K         | 1,954,468 | 96.80 |  48.30 | 0.9905 | 95.42 |

10 fps saves about 12% versus 12 fps at similar per-frame quality, but has more temporal judder. 6 fps is rough.

## VP9 fallback

For the best hardware/decoder compatibility, use 8-bit VP9 Profile 0, 2-pass, `-cpu-used 0`, `-row-mt 1`, `-tile-columns 0`, `-crf 34`, `-g 500`, `-auto-alt-ref 1`, `-lag-in-frames 25`, `-arnr-maxframes 7`, `-arnr-strength 4`.

| Clip  | Resolution |     Bytes |  VMAF | PSNR-Y | SSIM-Y |   NEG |
|-------|------------|----------:|------:|-------:|-------:|------:|
| day   | 1080p      | 1,743,534 | 92.36 |  46.45 | 0.9887 | 90.60 |
| night | 1080p      | 1,789,060 | 92.18 |  46.74 | 0.9903 | 90.41 |
| day   | 4K         | 3,473,180 | 96.84 |  47.86 | 0.9889 | 95.43 |
| night | 4K         | 3,913,920 | 96.68 |  48.55 | 0.9914 | 95.37 |

These are roughly twice the AV1 size, but they also clear the quality checkss and are the safer choice if the wallpaper plugin only decodes VP9 reliably.

## Reproduce

```bash
./run.sh                     # AV1 CRF 41 + VP9 CRF 34, 12 fps, into ./final
AV1_CRF=42 ./run.sh          # smaller AV1
FPS=15 ./run.sh              # smoother motion
CODECS=av1 ./run.sh          # AV1 only
SVT_PRESET=1 ./run.sh        # faster AV1 encode
OUT_DIR=/tmp/wallpapers ./run.sh
```

```log
Done. Outputs in /faststorage/Projects/dev/compress/final
/faststorage/Projects/dev/compress/final/day_av1_1080p.mp4 910256 bytes
/faststorage/Projects/dev/compress/final/day_av1_4k.mp4 1880352 bytes
/faststorage/Projects/dev/compress/final/day_vp9_1080p.webm 1743534 bytes
/faststorage/Projects/dev/compress/final/day_vp9_4k.webm 3473180 bytes
/faststorage/Projects/dev/compress/final/night_av1_1080p.mp4 949201 bytes
/faststorage/Projects/dev/compress/final/night_av1_4k.mp4 1946987 bytes
/faststorage/Projects/dev/compress/final/night_vp9_1080p.webm 1789060 bytes
/faststorage/Projects/dev/compress/final/night_vp9_4k.webm 3913920 bytes
```

See `run.log` for the full output of running with defaults.
