#!/usr/bin/env bash
set -euo pipefail

PICTURES_DIR="${HOME}/Pictures/LeonardSecurity"
CAMERA_DEVICE="/dev/video0"
LOG_FILE="${HOME}/.leonard-security.log"
SNAPSHOT_FREQUENCY="${SNAPSHOT_FREQUENCY:-* * * * *}"
MAX_AGE_DAYS="${MAX_AGE_DAYS:-7}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_PATH="${SCRIPT_DIR}/$(basename "${BASH_SOURCE[0]}")"

CRON_MARKER="# Leonard Security camera snapshot"
CRON_JOB="${SNAPSHOT_FREQUENCY} MAX_AGE_DAYS=${MAX_AGE_DAYS} \"${SCRIPT_PATH}\" capture >> \"${LOG_FILE}\" 2>&1"

usage() {
  cat <<USAGE
Usage:
  ./leonard-security.sh install    Add the snapshot cron job
  ./leonard-security.sh capture    Take one timestamped camera snapshot
  ./leonard-security.sh uninstall  Remove the cron job

Current settings:
  PICTURES_DIR=${PICTURES_DIR}
  CAMERA_DEVICE=${CAMERA_DEVICE}
  LOG_FILE=${LOG_FILE}
  SNAPSHOT_FREQUENCY=${SNAPSHOT_FREQUENCY}
  MAX_AGE_DAYS=${MAX_AGE_DAYS}
  SCRIPT_PATH=${SCRIPT_PATH}
  CRON_MARKER=${CRON_MARKER}
  CRON_JOB=${CRON_JOB}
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

capture_snapshot() {
  require_command ffmpeg
  validate_max_age_days

  mkdir -p "${PICTURES_DIR}"

  local filename
  filename="$(date +%y%m%d-%H%M%S).jpg"

  ffmpeg -hide_banner -loglevel error -nostdin -f v4l2 -i "${CAMERA_DEVICE}" -frames:v 1 -update 1 "${PICTURES_DIR}/${filename}"
  delete_old_snapshots
}

delete_old_snapshots() {
  require_command find

  local max_age_minutes
  max_age_minutes="$((MAX_AGE_DAYS * 24 * 60))"

  find "${PICTURES_DIR}" -maxdepth 1 -type f -name '*.jpg' -mmin "+${max_age_minutes}" -delete
}

remove_existing_cron_job() {
  local skip_next_line=0
  local line

  while IFS= read -r line; do
    if [[ "${skip_next_line}" -eq 1 ]]; then
      skip_next_line=0
      continue
    fi

    if [[ "${line}" == "${CRON_MARKER}" ]]; then
      skip_next_line=1
      continue
    fi

    printf '%s\n' "${line}"
  done
}

install_cron_job() {
  require_command crontab
  require_command ffmpeg
  validate_max_age_days

  mkdir -p "${PICTURES_DIR}"

  local current_cron
  current_cron="$(crontab -l 2>/dev/null || true)"

  {
    if [[ -n "${current_cron}" ]]; then
      printf '%s\n' "${current_cron}" | remove_existing_cron_job
    fi

    printf '%s\n%s\n' "${CRON_MARKER}" "${CRON_JOB}"
  } | crontab -

  echo "Installed Leonard Security cron job:"
  echo "${CRON_JOB}"
}

uninstall_cron_job() {
  require_command crontab

  local current_cron
  current_cron="$(crontab -l 2>/dev/null || true)"

  if [[ -z "${current_cron}" ]]; then
    echo "No crontab exists."
    return
  fi

  printf '%s\n' "${current_cron}" | remove_existing_cron_job | crontab -

  echo "Removed Leonard Security cron job."
}

case "${1:-}" in
  capture)
    capture_snapshot
    ;;
  install)
    install_cron_job
    ;;
  uninstall)
    uninstall_cron_job
    ;;
  *)
    usage
    exit 1
    ;;
esac
