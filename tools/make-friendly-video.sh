#!/usr/bin/env bash
# Convert videos to R36S-friendly 480p H.264 + AAC (smooth software decoding)
# usage: tools/make-friendly-video.sh file1.mp4 file2.mkv ...
set -euo pipefail
[ $# -gt 0 ] || { echo "usage: $0 <videos...>"; exit 1; }
command -v ffmpeg >/dev/null || { echo "ffmpeg not found"; exit 1; }
for f in "$@"; do
  base="${f%.*}"; out="${base}_r36s.mp4"
  echo "== $f -> $out"
  ffmpeg -hide_banner -loglevel warning -stats -i "$f" \
    -vf "scale=-2:480:flags=lanczos" \
    -c:v libx264 -profile:v main -preset veryfast -crf 23 -maxrate 1200k -bufsize 2400k \
    -c:a aac -b:a 96k -ac 2 \
    -movflags +faststart -y "$out"
done
echo "done. Copy the *_r36s.mp4 files to /roms/movies on the R36S."
