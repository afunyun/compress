# Wallpaper compression time waster

See RESULTS.md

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
