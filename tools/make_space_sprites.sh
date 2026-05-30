#!/usr/bin/env bash
# Turn raw astronomy photos (a bright object on a dark sky) into game-ready
# sprites: background knocked out to transparency, the main object isolated
# from background stars, fitted onto a square transparent canvas.
#
# Pipeline per image:
#   1. Build an isolation mask = luminance x a heavily-blurred "large-structure"
#      blob. The big blur erases tiny stars but keeps the large object, so the
#      object's soft halo survives while the starfield drops out.
#   2. Apply that mask as alpha, trim to content, and fit onto a SIZE x SIZE
#      transparent canvas (consistent size for easy placement in Godot).
#
# Usage:
#   tools/make_space_sprites.sh [input_dir_or_file] [output_dir] [size]
# Defaults: input=assets  output=assets/sprites  size=512
#
# Per-image tuning (override via env), e.g. for a full-frame subject like the Sun:
#   BLUR_SIGMA=12 STRUCT_LEVEL="6%,70%" tools/make_space_sprites.sh assets/Sun_Emits_Flare.jpg

IN="${1:-assets}"
OUT="${2:-assets/sprites}"
SIZE="${3:-512}"

# --- Tunables -------------------------------------------------------------
BLUR_SIGMA="${BLUR_SIGMA:-30}"          # large-structure blur; higher erases more stars
STRUCT_LEVEL="${STRUCT_LEVEL:-14%,55%}" # threshold the blurred blob into a soft mask
DETAIL_BLACK="${DETAIL_BLACK:-6%}"      # lift alpha black point (kills dim background)
FEATHER="${FEATHER:-1.2}"               # soften mask edge (sigma)
# --------------------------------------------------------------------------

# Locate ImageMagick (PATH, then a standard Windows install dir).
MAGICK="${MAGICK:-}"
[ -n "$MAGICK" ] || MAGICK="$(command -v magick 2>/dev/null || true)"
if [ -z "$MAGICK" ]; then
  for cand in "/c/Program Files/ImageMagick"*/magick.exe; do
    [ -f "$cand" ] && MAGICK="$cand" && break
  done
fi
if [ -z "$MAGICK" ]; then
  echo "ERROR: ImageMagick 'magick' not found (set MAGICK=/path/to/magick.exe)." >&2
  exit 1
fi

# Collect inputs: a single file, or all top-level images in a directory.
inputs=()
if [ -f "$IN" ]; then
  inputs+=("$IN")
elif [ -d "$IN" ]; then
  shopt -s nullglob nocaseglob
  for f in "$IN"/*.jpg "$IN"/*.jpeg "$IN"/*.png "$IN"/*.webp "$IN"/*.heic "$IN"/*.gif "$IN"/*.tif "$IN"/*.tiff; do
    inputs+=("$f")
  done
  shopt -u nullglob nocaseglob
else
  echo "ERROR: input '$IN' is neither a file nor a directory." >&2
  exit 1
fi

mkdir -p "$OUT"
count=0
for src in "${inputs[@]}"; do
  base="$(basename "$src")"; base="${base%.*}"
  out="$OUT/${base}.png"
  mask="$(mktemp -t sprite_mask.XXXXXX).png"

  # 1) isolation mask (operate on the source's luminance; "[0]" = first frame for GIFs)
  "$MAGICK" "${src}[0]" -colorspace Gray \
    \( +clone -blur "0x${BLUR_SIGMA}" -level "${STRUCT_LEVEL}" \) \
    -compose multiply -composite \
    -level "${DETAIL_BLACK},100%" -blur "0x${FEATHER}" \
    "$mask" || { echo "  ! mask failed: $src" >&2; rm -f "$mask"; continue; }

  # 2) apply mask as alpha -> intermediate RGBA. (Kept as its own magick call:
  #    doing the composite and the geometry ops in a single pipeline zeroes the
  #    RGB channel in this ImageMagick HDRI build; reloading the PNG avoids it.)
  rgba="$(mktemp -t sprite_rgba.XXXXXX).png"
  "$MAGICK" "${src}[0]" "$mask" -alpha off -compose CopyOpacity -composite \
    "$rgba" || { echo "  ! compose failed: $src" >&2; rm -f "$mask" "$rgba"; continue; }

  # 3) trim to content and fit onto a square transparent canvas
  "$MAGICK" "$rgba" -trim +repage -resize "${SIZE}x${SIZE}" \
    -background none -gravity center -extent "${SIZE}x${SIZE}" \
    "$out" || { echo "  ! fit failed: $src" >&2; rm -f "$mask" "$rgba"; continue; }

  rm -f "$mask" "$rgba"
  echo "  $src -> $out"
  count=$((count + 1))
done

echo "Done: $count sprite(s) at ${SIZE}x${SIZE} in $OUT/"
