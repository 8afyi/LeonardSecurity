#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${LEONARD_SECURITY_CONFIG:-${SCRIPT_DIR}/leonard-security.conf}"
CAPTURE_SCRIPT="${SCRIPT_DIR}/leonard-security.sh"
MOVIE_SCRIPT="${SCRIPT_DIR}/leonard-security-combine-to-movie.sh"

if [[ -f "${CONFIG_FILE}" ]]; then
  # shellcheck source=/dev/null
  source "${CONFIG_FILE}"
fi

: "${PICTURES_DIR:=${HOME}/Pictures/LeonardSecurity}"
: "${CAMERA_DEVICE:=/dev/video0}"
: "${LOG_FILE:=${HOME}/.leonard-security.log}"
: "${SNAPSHOT_FREQUENCY:=* * * * *}"
: "${MAX_AGE_DAYS:=7}"
: "${MOVIE_FREQUENCY:=0 */12 * * *}"
: "${MOVIE_OUTPUT_DIR:=${PICTURES_DIR}}"
: "${MOVIE_OUTPUT_PREFIX:=leonard-security}"
: "${MOVIE_FRAMERATE:=24}"

CAPTURE_CRON_MARKER="# Leonard Security camera snapshot"
MOVIE_CRON_MARKER="# Leonard Security movie export"
CAPTURE_CRON_JOB="${SNAPSHOT_FREQUENCY} LEONARD_SECURITY_CONFIG=\"${CONFIG_FILE}\" bash \"${CAPTURE_SCRIPT}\" capture >> \"${LOG_FILE}\" 2>&1"
MOVIE_CRON_JOB="${MOVIE_FREQUENCY} LEONARD_SECURITY_CONFIG=\"${CONFIG_FILE}\" bash \"${MOVIE_SCRIPT}\" combine >> \"${LOG_FILE}\" 2>&1"

usage() {
  cat <<USAGE
Usage:
  bash ./leonard-security-install.sh install    Add the snapshot and movie cron jobs
  bash ./leonard-security-install.sh uninstall  Remove the snapshot and movie cron jobs

Current settings:
  CONFIG_FILE=${CONFIG_FILE}
  PICTURES_DIR=${PICTURES_DIR}
  CAMERA_DEVICE=${CAMERA_DEVICE}
  LOG_FILE=${LOG_FILE}
  SNAPSHOT_FREQUENCY=${SNAPSHOT_FREQUENCY}
  MAX_AGE_DAYS=${MAX_AGE_DAYS}
  MOVIE_FREQUENCY=${MOVIE_FREQUENCY}
  MOVIE_OUTPUT_DIR=${MOVIE_OUTPUT_DIR}
  MOVIE_OUTPUT_PREFIX=${MOVIE_OUTPUT_PREFIX}
  MOVIE_FRAMERATE=${MOVIE_FRAMERATE}
  CAPTURE_SCRIPT=${CAPTURE_SCRIPT}
  MOVIE_SCRIPT=${MOVIE_SCRIPT}
  CAPTURE_CRON_MARKER=${CAPTURE_CRON_MARKER}
  CAPTURE_CRON_JOB=${CAPTURE_CRON_JOB}
  MOVIE_CRON_MARKER=${MOVIE_CRON_MARKER}
  MOVIE_CRON_JOB=${MOVIE_CRON_JOB}
USAGE
}

require_command() {
  local command_name="$1"

  if ! command -v "${command_name}" >/dev/null 2>&1; then
    echo "Missing required command: ${command_name}" >&2
    exit 1
  fi
}

write_config_value() {
  local name="$1"
  local value="$2"

  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"

  printf '%s="%s"\n' "${name}" "${value}"
}

write_config_file_if_missing() {
  if [[ -f "${CONFIG_FILE}" ]]; then
    return
  fi

  mkdir -p "$(dirname "${CONFIG_FILE}")"

  {
    printf '# Leonard Security settings\n'
    printf '# This file is not tracked by Git, so local settings survive script updates.\n\n'
    write_config_value PICTURES_DIR "${PICTURES_DIR}"
    write_config_value CAMERA_DEVICE "${CAMERA_DEVICE}"
    write_config_value LOG_FILE "${LOG_FILE}"
    write_config_value SNAPSHOT_FREQUENCY "${SNAPSHOT_FREQUENCY}"
    write_config_value MAX_AGE_DAYS "${MAX_AGE_DAYS}"
    write_config_value MOVIE_FREQUENCY "${MOVIE_FREQUENCY}"
    write_config_value MOVIE_OUTPUT_DIR "${MOVIE_OUTPUT_DIR}"
    write_config_value MOVIE_OUTPUT_PREFIX "${MOVIE_OUTPUT_PREFIX}"
    write_config_value MOVIE_FRAMERATE "${MOVIE_FRAMERATE}"
  } > "${CONFIG_FILE}"

  echo "Created config file: ${CONFIG_FILE}"
}

validate_whole_number() {
  local name="$1"
  local value="$2"

  if [[ ! "${value}" =~ ^[0-9]+$ ]]; then
    echo "${name} must be a whole number." >&2
    exit 1
  fi
}

validate_positive_whole_number() {
  local name="$1"
  local value="$2"

  validate_whole_number "${name}" "${value}"

  if [[ "${value}" -eq 0 ]]; then
    echo "${name} must be greater than zero." >&2
    exit 1
  fi
}

validate_settings() {
  validate_whole_number MAX_AGE_DAYS "${MAX_AGE_DAYS}"
  validate_positive_whole_number MOVIE_FRAMERATE "${MOVIE_FRAMERATE}"
}

remove_existing_cron_jobs() {
  local skip_next_line=0
  local line

  while IFS= read -r line; do
    if [[ "${skip_next_line}" -eq 1 ]]; then
      skip_next_line=0
      continue
    fi

    if [[ "${line}" == "${CAPTURE_CRON_MARKER}" || "${line}" == "${MOVIE_CRON_MARKER}" ]]; then
      skip_next_line=1
      continue
    fi

    printf '%s\n' "${line}"
  done
}

install_cron_jobs() {
  require_command crontab
  require_command bash
  require_command ffmpeg
  require_command find
  require_command sort
  validate_settings
  write_config_file_if_missing

  if [[ ! -f "${CAPTURE_SCRIPT}" ]]; then
    echo "Missing capture script: ${CAPTURE_SCRIPT}" >&2
    exit 1
  fi

  if [[ ! -f "${MOVIE_SCRIPT}" ]]; then
    echo "Missing movie script: ${MOVIE_SCRIPT}" >&2
    exit 1
  fi

  mkdir -p "${PICTURES_DIR}" "${MOVIE_OUTPUT_DIR}"

  local current_cron
  current_cron="$(crontab -l 2>/dev/null || true)"

  {
    if [[ -n "${current_cron}" ]]; then
      printf '%s\n' "${current_cron}" | remove_existing_cron_jobs
    fi

    printf '%s\n%s\n' "${CAPTURE_CRON_MARKER}" "${CAPTURE_CRON_JOB}"
    printf '%s\n%s\n' "${MOVIE_CRON_MARKER}" "${MOVIE_CRON_JOB}"
  } | crontab -

  echo "Installed Leonard Security cron jobs:"
  echo "${CAPTURE_CRON_JOB}"
  echo "${MOVIE_CRON_JOB}"
}

uninstall_cron_jobs() {
  require_command crontab

  local current_cron
  current_cron="$(crontab -l 2>/dev/null || true)"

  if [[ -z "${current_cron}" ]]; then
    echo "No crontab exists."
    return
  fi

  printf '%s\n' "${current_cron}" | remove_existing_cron_jobs | crontab -

  echo "Removed Leonard Security cron jobs."
}

case "${1:-}" in
  install)
    install_cron_jobs
    ;;
  uninstall)
    uninstall_cron_jobs
    ;;
  help|--help|-h)
    usage
    ;;
  *)
    usage
    exit 1
    ;;
esac
