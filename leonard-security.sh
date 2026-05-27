#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${LEONARD_SECURITY_CONFIG:-${SCRIPT_DIR}/leonard-security.conf}"

if [[ -f "${CONFIG_FILE}" ]]; then
  # shellcheck source=/dev/null
  source "${CONFIG_FILE}"
fi

: "${PICTURES_DIR:=${HOME}/Pictures/LeonardSecurity}"
: "${CAMERA_DEVICE:=/dev/video0}"
: "${MAX_AGE_DAYS:=7}"

usage() {
  cat <<USAGE
Usage:
  bash ./leonard-security.sh [capture]

Take one timestamped camera snapshot.

Current settings:
  CONFIG_FILE=${CONFIG_FILE}
  PICTURES_DIR=${PICTURES_DIR}
  CAMERA_DEVICE=${CAMERA_DEVICE}
  MAX_AGE_DAYS=${MAX_AGE_DAYS}
USAGE
}

require_command() {
  local command_name="$1"

  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "Missing required command: ${command_name}" >&2
    exit 1
  fi
}

validate_max_age_days() {
  if [[ ! "${MAX_AGE_DAYS}" =~ ^[0-9]+$ ]]; then
    echo "MAX_AGE_DAYS must be a whole number of days." >&2
    exit 1
  fi
}

delete_old_snapshots() {
  require_command find

  local max_age_minutes
  max_age_minutes="$((MAX_AGE_DAYS * 24 * 60))"

  find "${PICTURES_DIR}" -maxdepth 1 -type f -name '*.jpg' -mmin "+${max_age_minutes}" -delete
}

capture_snapshot() {
  require_command ffmpeg
  validate_max_age_days

  mkdir -p "${PICTURES_DIR}"

  local snapshot_time filename overlay_text raw_snapshot
  snapshot_time="$(date '+%y%m%d-%H%M%S|%Y-%m-%d %H-%M-%S')"
  filename="${snapshot_time%%|*}.jpg"
  overlay_text="${snapshot_time#*|}"
  raw_snapshot="${PICTURES_DIR}/.${filename}.raw.jpg"

  ffmpeg -hide_banner -loglevel error -nostdin -f v4l2 -i "${CAMERA_DEVICE}" \
    -frames:v 1 -update 1 "${raw_snapshot}"

  ffmpeg -hide_banner -loglevel error -nostdin -i "${raw_snapshot}" \
    -frames:v 1 \
    -vf "drawtext=text='${overlay_text}':x=w-tw-12:y=h-th-12:fontcolor=white:fontsize=24:box=1:boxcolor=black@0.55:boxborderw=6" \
    -update 1 "${PICTURES_DIR}/${filename}"

  rm -f "${raw_snapshot}"
  delete_old_snapshots
}

case "${1:-capture}" in
  capture)
    capture_snapshot
    ;;
  help|--help|-h)
    usage
    ;;
  *)
    usage
    exit 1
    ;;
esac
