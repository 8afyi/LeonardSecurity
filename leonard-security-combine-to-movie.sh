#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${LEONARD_SECURITY_CONFIG:-${SCRIPT_DIR}/leonard-security.conf}"

if [[ -f "${CONFIG_FILE}" ]]; then
  # shellcheck source=/dev/null
  source "${CONFIG_FILE}"
fi

: "${PICTURES_DIR:=${HOME}/Pictures/LeonardSecurity}"
: "${MOVIE_OUTPUT_DIR:=${PICTURES_DIR}}"
: "${MOVIE_OUTPUT_PREFIX:=leonard-security}"
: "${MOVIE_FRAMERATE:=24}"

usage() {
  cat <<USAGE
Usage:
  bash ./leonard-security-combine-to-movie.sh [combine]

Combine all non-hidden JPG snapshots into one MP4, then delete the JPGs
that were selected for that movie after ffmpeg succeeds.

Current settings:
  CONFIG_FILE=${CONFIG_FILE}
  PICTURES_DIR=${PICTURES_DIR}
  MOVIE_OUTPUT_DIR=${MOVIE_OUTPUT_DIR}
  MOVIE_OUTPUT_PREFIX=${MOVIE_OUTPUT_PREFIX}
  MOVIE_FRAMERATE=${MOVIE_FRAMERATE}
USAGE
}

require_command() {
  local command_name="$1"

  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "Missing required command: ${command_name}" >&2
    exit 1
  fi
}

validate_movie_framerate() {
  if [[ ! "${MOVIE_FRAMERATE}" =~ ^[0-9]+$ ]] || [[ "${MOVIE_FRAMERATE}" -eq 0 ]]; then
    echo "MOVIE_FRAMERATE must be a positive whole number." >&2
    exit 1
  fi
}

combine_jpgs_to_movie() {
  require_command ffmpeg
  require_command find
  require_command sort
  validate_movie_framerate

  mkdir -p "${PICTURES_DIR}" "${MOVIE_OUTPUT_DIR}"

  local -a snapshots
  local movie_time output_file snapshot

  mapfile -d '' -t snapshots < <(
    find "${PICTURES_DIR}" -maxdepth 1 -type f -name '*.jpg' ! -name '.*' -print0 | sort -z
  )

  if [[ "${#snapshots[@]}" -eq 0 ]]; then
    echo "No JPG snapshots found in ${PICTURES_DIR}."
    return
  fi

  movie_time="$(date '+%y%m%d-%H%M%S')"
  output_file="${MOVIE_OUTPUT_DIR}/${MOVIE_OUTPUT_PREFIX}-${movie_time}.mp4"

  (
    cd "${PICTURES_DIR}"
    ffmpeg -hide_banner -loglevel error -nostdin \
      -framerate "${MOVIE_FRAMERATE}" -pattern_type glob -i '*.jpg' \
      -c:v libx264 -pix_fmt yuv420p "${output_file}"
  )

  for snapshot in "${snapshots[@]}"; do
    rm -f -- "${snapshot}"
  done

  echo "Created movie: ${output_file}"
  echo "Deleted ${#snapshots[@]} JPG snapshots from ${PICTURES_DIR}."
}

case "${1:-combine}" in
  combine)
    combine_jpgs_to_movie
    ;;
  help|--help|-h)
    usage
    ;;
  *)
    usage
    exit 1
    ;;
esac
