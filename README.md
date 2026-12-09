# FFMPEG AV1 & VP9 compression testing for an animated wallpaper

Original `day.mp4`

- `Size: 80.1 MiB (83,984,409 bytes)`
- `MD5: 1403b9e1c6f7fe904f9702bbf1c4cb46`

Original `night.mp4`

- `Size: 92.7 MiB (97,221,457 bytes)`
- `MD5: 1b000d4d5fe30d6c75ca61cc37800ce2`

## TL;DR

Disclaimer: An AI Agent was tasked with overseeing the sweeps over the possible flag space. The run.sh script was extensively modified from my original by the model. Model: `Amazon Ergo 1.0`. Additionally, `Gemini Neon` was tasked with a second look to ensure no sensitive/secret leakage.

The model did not directly ingest any media; it was only able to interact with ffmpeg via the runner script and run metrics.

Results verified and reproduced by myself and the .md documentation in this repo is a combination of Ergo's notes (the tables, encoder, flag notes are largely based on these) and my own. Conclusions are my own and quality judgement is metric-driven with subjective viewing as a spot check.

## Recommended AV1 (SVT-AV1)

### Best overall quality + size

`libsvtav1`, 10-bit, `-preset 0`, `-crf 41`, `tune=1`, `enable-qm=1:qm-min=0:keyint=500`, 12 fps.

| Clip  | Resolution |     Bytes |  VMAF | PSNR-Y | SSIM-Y |   NEG |
|-------|------------|----------:|------:|-------:|-------:|------:|
| day   | 1080p      |   910,256 | 92.60 |  46.51 | 0.9885 | 90.58 |
| night | 1080p      |   949,201 | 92.19 |  46.72 | 0.9900 | 90.19 |
| day   | 4K         | 1,880,352 | 97.01 |  47.86 | 0.9885 | 95.54 |
| night | 4K         | 1,946,987 | 96.58 |  48.17 | 0.9904 | 95.18 |

## VP9

### Best hardware/decoder compatibility

8-bit VP9 Profile 0, 2-pass, `-cpu-used 0`, `-row-mt 1`, `-tile-columns 0`, `-crf 34`, `-g 500`, `-auto-alt-ref 1`, `-lag-in-frames 25`, `-arnr-maxframes 7`, `-arnr-strength 4`.

| Clip  | Resolution |     Bytes |  VMAF | PSNR-Y | SSIM-Y |   NEG |
|-------|------------|----------:|------:|-------:|-------:|------:|
| day   | 1080p      | 1,743,534 | 92.36 |  46.45 | 0.9887 | 90.60 |
| night | 1080p      | 1,789,060 | 92.18 |  46.74 | 0.9903 | 90.41 |
| day   | 4K         | 3,473,180 | 96.84 |  47.86 | 0.9889 | 95.43 |
| night | 4K         | 3,913,920 | 96.68 |  48.55 | 0.9914 | 95.37 |

Run `./run.sh` to encode every MP4 beside the script, or `./run.sh "/path/to/my video.mov"` to encode a single video. Relative input paths are resolved from your current directory. Outputs default to `final/` beside the script.

AV1 Default:

- SVT-AV1 (`libsvtav1`), 10-bit, `-preset 0`, `-crf 41`, `tune=1`, `enable-qm=1:qm-min=0:keyint=500`, 12 fps.

VP9 Default:

- VPX-VP9 (`libvpx-vp9`), Profile 0, 2-pass, `-cpu-used 0`, `-row-mt 1`, `-tile-columns 0`, `-crf 34`, `-g 500`, `-auto-alt-ref 1`, `-lag-in-frames 25`, `-arnr-maxframes 7`, `-arnr-strength 4`.

See [RESULTS.md](RESULTS.md) for alternatives.

## Method

- Every encode was decoded and compared against a lossless FFV1 reference made with the same frame selection and scaling.
- Encoding speed was not a constraint. NVENC was by far the fastest but was not competitive on compression for the quality.
- Both inputs were forced to identical timestamps before comparison.
  - WebM's millisecond timestamps otherwise cause frame slips that badly understate VP9 quality.
- Metrics: VMAF, PSNR-Y, SSIM-Y, plus the NEG model (`vmaf_4k_v0.6.1neg` for 4K and `vmaf_v0.6.1neg` for 1080p).
- Had to match or beat the corresponding original re-encode (day-vp9-1080p.mp4, day-vp9-4k.mp4, night-av1-1080p.mp4, night-av1-4k.mp4) on **all four** metrics for both clips.
  - The videos referenced as day.mp4 and night.mp4 and their re-encodes were used for testing but are not hosted in this repo as they are not mine to host.

## Encoder comparison notes

- **SVT-AV1** was the best overall size/quality/complexity trade-off. `tune=1` beat `tune=0` at the same CRF; preset 0 was slightly better than 1; 8-bit and 10-bit were close, but 10-bit was more consistent across both clips and both resolutions.
- **libaom-AV1** was competitive but did not show a clear win over SVT-AV1. The exhaustive slow/single-tile run was not worth the time after the coarse curves showed rough parity.
- **VP9** remained a viable fallback, but needed roughly 1.8-2x the AV1 bitrate at matched quality.
- **x265** was consistently larger than AV1 at matched quality.
- **rav1e** was not competitive in the targeted speed/QP tests.
- **RTX 5090 NVENC AV1/HEVC** was extremely fast (seconds per clip) but needed roughly 1.5-2x the AV1 size at comparable quality. It is a speed option, not a maximum-compression option.

## Notes on flags

- `-tile-columns 2` means four tile columns. Fewer tiles helped compression slightly; `tile-columns 0` was used for the final VP9 fallback.
- VP9 `-deadline good` was kept; FFmpeg warns that `best` can be slower and worse.
- VP9 2-pass helped modestly. Aligning every pass-1 option did not change the result.
- `-movflags +faststart` does not affect compression; it is kept for playback/startup friendliness.
- `-an` was redundant with `-map 0:v:0` and was removed from the cleaned script. (Original re-encodes used both.)
