#!/usr/bin/env bash
# Dockter Hermes - Docker helpers for Hermes Agent
#
# Installation:
#   source ~/.hermes/dockter-hermes/dockter-hermes-helpers.sh
#   # optional:
#   echo 'source ~/.hermes/dockter-hermes/dockter-hermes-helpers.sh' >> ~/.zshrc
#
# Usage:
#   dockter-hermes-help

# =============================================================================
# Colors
# =============================================================================
_HD_CLR_RESET='\033[0m'
_HD_CLR_BOLD='\033[1m'
_HD_CLR_DIM='\033[2m'
_HD_CLR_GREEN='\033[0;32m'
_HD_CLR_YELLOW='\033[1;33m'
_HD_CLR_BLUE='\033[0;34m'
_HD_CLR_MAGENTA='\033[0;35m'
_HD_CLR_CYAN='\033[0;36m'
_HD_CLR_RED='\033[0;31m'

_hd_cmd() {
  echo "${_HD_CLR_GREEN}${_HD_CLR_BOLD}$1${_HD_CLR_RESET}"
}

# =============================================================================
# Config
# =============================================================================
DOCKTER_HERMES_STATE_DIR="${HERMES_HOME:-${HOME}/.hermes}/dockter-hermes"
DOCKTER_HERMES_CONFIG="${DOCKTER_HERMES_STATE_DIR}/config"
DOCKTER_HERMES_USER_COMPOSE="${DOCKTER_HERMES_STATE_DIR}/docker-compose.override.yml"
DOCKTER_HERMES_DOCKER_BIN="${DOCKTER_HERMES_DOCKER_BIN:-}"

DOCKTER_HERMES_COMMON_PATHS=(
  "${HOME}/Source/hermes-agent"
  "${HOME}/hermes-agent"
  "${HOME}/workspace/hermes-agent"
  "${HOME}/projects/hermes-agent"
  "${HOME}/dev/hermes-agent"
  "${HOME}/code/hermes-agent"
  "${HOME}/src/hermes-agent"
)

_dockter_hermes_filter_warnings() {
  grep -v "^WARN\|^time="
}

_dockter_hermes_trim_quotes() {
  local value="$1"
  value="${value#\"}"
  value="${value%\"}"
  printf "%s" "$value"
}

_dockter_hermes_mask_value() {
  local value="$1"
  local length=${#value}
  if (( length == 0 )); then
    printf "%s" "<empty>"
    return 0
  fi
  printf "<redacted:%s chars>" "$length"
}

_dockter_hermes_read_config_dir() {
  local config_file="$DOCKTER_HERMES_CONFIG"
  if [[ ! -f "$config_file" ]]; then
    return 1
  fi
  local raw
  raw=$(sed -n 's/^DOCKTER_HERMES_DIR=//p' "$config_file" | head -n 1)
  if [[ -z "$raw" ]]; then
    return 1
  fi
  _dockter_hermes_trim_quotes "$raw"
}

_dockter_hermes_config_file() {
  if [[ -f "$DOCKTER_HERMES_CONFIG" ]]; then
    printf "%s" "$DOCKTER_HERMES_CONFIG"
    return 0
  fi
  return 1
}

_dockter_hermes_active_config_source() {
  if [[ -n "${DOCKTER_HERMES_DIR:-}" && -f "${DOCKTER_HERMES_DIR}/docker-compose.yml" ]]; then
    printf "%s" "environment"
    return 0
  fi
  local config_file
  config_file=$(_dockter_hermes_config_file) || {
    printf "%s" "<not saved>"
    return 0
  }
  local config_dir
  config_dir=$(_dockter_hermes_read_config_dir) || {
    printf "%s" "$config_file"
    return 0
  }
  if [[ -f "${config_dir}/docker-compose.yml" ]]; then
    printf "%s" "$config_file"
    return 0
  fi
  printf "%s" "${config_file} (invalid path)"
}

_dockter_hermes_save_dir() {
  if [[ ! -d "$DOCKTER_HERMES_STATE_DIR" ]]; then
    /bin/mkdir -p "$DOCKTER_HERMES_STATE_DIR"
  fi
  echo "DOCKTER_HERMES_DIR=\"$DOCKTER_HERMES_DIR\"" > "$DOCKTER_HERMES_CONFIG"
  echo "Saved Dockter Hermes config to $DOCKTER_HERMES_CONFIG"
}

_dockter_hermes_ensure_docker() {
  local candidate
  for candidate in \
    "$DOCKTER_HERMES_DOCKER_BIN" \
    "$(command -v docker 2>/dev/null)" \
    /usr/local/bin/docker \
    /opt/homebrew/bin/docker \
    /Applications/Docker.app/Contents/Resources/bin/docker
  do
    if [[ -n "$candidate" && -x "$candidate" ]]; then
      DOCKTER_HERMES_DOCKER_BIN="$candidate"
      return 0
    fi
  done

  echo "Error: docker was not found. Set DOCKTER_HERMES_DOCKER_BIN=/path/to/docker if Docker is installed elsewhere."
  return 1
}

_dockter_hermes_docker() {
  _dockter_hermes_ensure_docker || return 1
  "$DOCKTER_HERMES_DOCKER_BIN" "$@"
}

_dockter_hermes_ensure_dir() {
  if [[ -n "$DOCKTER_HERMES_DIR" && -f "${DOCKTER_HERMES_DIR}/docker-compose.yml" ]]; then
    return 0
  fi

  local config_dir
  config_dir=$(_dockter_hermes_read_config_dir)
  if [[ -n "$config_dir" && -f "${config_dir}/docker-compose.yml" ]]; then
    DOCKTER_HERMES_DIR="$config_dir"
    return 0
  fi

  local found_path=""
  for path in "${DOCKTER_HERMES_COMMON_PATHS[@]}"; do
    if [[ -f "${path}/docker-compose.yml" && -f "${path}/Dockerfile" ]]; then
      found_path="$path"
      break
    fi
  done

  if [[ -n "$found_path" ]]; then
    echo ""
    echo "Found Hermes Agent at: $found_path"
    echo -n "Use this location? [Y/n] "
    read -r response
    if [[ "$response" =~ ^[Nn] ]]; then
      echo ""
      echo "Set DOCKTER_HERMES_DIR manually:"
      echo "  export DOCKTER_HERMES_DIR=/path/to/hermes-agent"
      return 1
    fi
    DOCKTER_HERMES_DIR="$found_path"
    _dockter_hermes_save_dir
    echo ""
    return 0
  fi

  echo ""
  echo "Hermes Agent was not found in common locations."
  echo ""
  echo "Set DOCKTER_HERMES_DIR manually:"
  echo "  export DOCKTER_HERMES_DIR=/path/to/hermes-agent"
  echo ""
  return 1
}

_dockter_hermes_uid() {
  if [[ -n "${HERMES_UID:-}" ]]; then
    printf "%s" "$HERMES_UID"
    return 0
  fi
  if [[ -x /usr/bin/id ]]; then
    /usr/bin/id -u
    return $?
  fi
  if command -v id >/dev/null 2>&1; then
    command id -u
    return $?
  fi
  echo "Error: id was not found. Set HERMES_UID manually." >&2
  return 1
}

_dockter_hermes_gid() {
  if [[ -n "${HERMES_GID:-}" ]]; then
    printf "%s" "$HERMES_GID"
    return 0
  fi
  if [[ -x /usr/bin/id ]]; then
    /usr/bin/id -g
    return $?
  fi
  if command -v id >/dev/null 2>&1; then
    command id -g
    return $?
  fi
  echo "Error: id was not found. Set HERMES_GID manually." >&2
  return 1
}

_dockter_hermes_compose() {
  _dockter_hermes_ensure_docker || return 1
  _dockter_hermes_ensure_dir || return 1

  local compose_args=(-f "${DOCKTER_HERMES_DIR}/docker-compose.yml")
  if [[ -f "${DOCKTER_HERMES_DIR}/docker-compose.extra.yml" ]]; then
    compose_args+=(-f "${DOCKTER_HERMES_DIR}/docker-compose.extra.yml")
  fi
  if [[ -f "${DOCKTER_HERMES_USER_COMPOSE}" ]]; then
    compose_args+=(-f "${DOCKTER_HERMES_USER_COMPOSE}")
  fi

  local uid gid
  uid=$(_dockter_hermes_uid) || return 1
  gid=$(_dockter_hermes_gid) || return 1

  HERMES_UID="$uid" HERMES_GID="$gid" \
    "$DOCKTER_HERMES_DOCKER_BIN" compose "${compose_args[@]}" "$@"
}

# Docker Desktop's macOS file sharing rejects chmod on Unix sockets (EINVAL), so the
# gateway's control sockets land 0755 and Hermes clients refuse them, e.g. `chat`
# fails with "Gateway starting: deadline". A chmod from the host side does stick.
_dockter_hermes_fix_socket_modes() {
  local hermes_home="${HERMES_HOME:-${HOME}/.hermes}" sock
  [[ -n "${ZSH_VERSION:-}" ]] && setopt local_options null_glob
  for sock in "${hermes_home}/gateway.sock" "${hermes_home}"/profiles/*/gateway.sock; do
    [[ -S "$sock" ]] && chmod 600 "$sock" 2>/dev/null
  done
  return 0
}

# Hermes clients refuse a control socket owned by another uid, so run commands as
# the same uid the gateway runs as rather than the container's default root.
_dockter_hermes_exec_as_user() {
  local uid gid
  uid=$(_dockter_hermes_uid) || return 1
  gid=$(_dockter_hermes_gid) || return 1
  _dockter_hermes_fix_socket_modes
  _dockter_hermes_compose exec --user "${uid}:${gid}" "$@"
}

_dockter_hermes_default_service() {
  local service="${1:-gateway}"
  case "$service" in
    gateway|dashboard)
      printf "%s" "$service"
      ;;
    all)
      printf "%s" "all"
      ;;
    *)
      echo "Unknown service: $service" >&2
      echo "Expected: gateway, dashboard, or all" >&2
      return 1
      ;;
  esac
}

_dockter_hermes_container_name() {
  local service="${1:-gateway}"
  case "$service" in
    gateway)
      printf "%s" "${DOCKTER_HERMES_GATEWAY_CONTAINER:-hermes}"
      ;;
    dashboard)
      printf "%s" "${DOCKTER_HERMES_DASHBOARD_CONTAINER:-hermes-dashboard}"
      ;;
    *)
      printf "%s" "$service"
      ;;
  esac
}

_dockter_hermes_show_env_file() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    echo -e "${_HD_CLR_YELLOW}No ${file} found${_HD_CLR_RESET}"
    return 0
  fi

  echo -e "${_HD_CLR_BOLD}${file}${_HD_CLR_RESET}"
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" =~ ^[[:space:]]*# ]] || [[ -z "$line" ]]; then
      echo -e "${_HD_CLR_DIM}${line}${_HD_CLR_RESET}"
    elif [[ "$line" == *=* ]]; then
      local key="${line%%=*}"
      local val="${line#*=}"
      echo -e "${_HD_CLR_CYAN}${key}${_HD_CLR_RESET}=${_HD_CLR_DIM}$(_dockter_hermes_mask_value "$val")${_HD_CLR_RESET}"
    else
      echo -e "${_HD_CLR_DIM}${line}${_HD_CLR_RESET}"
    fi
  done < "$file"
}

# =============================================================================
# Basic operations
# =============================================================================
dockter-hermes-start() {
  local service
  service=$(_dockter_hermes_default_service "${1:-all}") || return 1
  local since=$(date +%s)
  if [[ "$service" == "all" ]]; then
    _dockter_hermes_compose up -d gateway dashboard || return 1
  else
    _dockter_hermes_compose up -d "$service" || return 1
  fi
  [[ "$service" == "dashboard" ]] || _dockter_hermes_fix_sock_perms "$since"
}

dockter-hermes-stop() {
  _dockter_hermes_compose down
}

_dockter_hermes_spinner_frame() {
  case $(( $1 % 10 )) in
    0) printf "⠋" ;; 1) printf "⠙" ;; 2) printf "⠹" ;; 3) printf "⠸" ;; 4) printf "⠼" ;;
    5) printf "⠴" ;; 6) printf "⠦" ;; 7) printf "⠧" ;; 8) printf "⠇" ;; *) printf "⠏" ;;
  esac
}

# Compose leaves its "[+] restart 0/N ... Restarting" block frozen when it exits,
# so poll until each service is running and redraw that block in place (the
# cursor sits just below it). Gives up after DOCKTER_HERMES_WAIT_TIMEOUT seconds.
# Docker Desktop's macOS bind mount creates gateway.sock as 0755 and the container can't chmod it,
# so the dashboard TUI refuses it and reconnects forever. Wait for the gateway's new socket
# (born after $1, epoch seconds) and fix its mode from the host.
_dockter_hermes_fix_sock_perms() {
  local since="$1" sock="${HERMES_HOME:-${HOME}/.hermes}/gateway.sock" i
  local tries=$(( ${DOCKTER_HERMES_SOCK_WAIT_SECS:-120} / 2 ))
  (( tries > 0 )) || return 0
  for (( i = 0; i < tries; i++ )); do
    if [[ -S "$sock" ]] && (( $(stat -f %B "$sock" 2>/dev/null || echo 0) >= since )); then
      sh "${DOCKTER_HERMES_STATE_DIR}/fix-gateway-sock-perms.sh"
      return 0
    fi
    # Newer gateways listen in a private in-container dir and publish a pointer instead.
    if [[ -f "$sock.path" ]] && (( $(stat -f %m "$sock.path" 2>/dev/null || echo 0) >= since )); then
      return 0
    fi
    sleep 2
  done
  echo -e "${_HD_CLR_YELLOW}gateway control socket not published within ${DOCKTER_HERMES_SOCK_WAIT_SECS:-120}s (no fresh gateway.sock or gateway.sock.path)."
  echo -e "Check: dockter-hermes-logs gateway  (a stale $sock from an old gateway can block startup; remove it and restart)${_HD_CLR_RESET}"
}

_dockter_hermes_wait_running() {
  local timeout="${DOCKTER_HERMES_WAIT_TIMEOUT:-60}"
  local total=$# tick=0 width=0 service name running done_count lines failed
  for service in "$@"; do
    name=$(_dockter_hermes_container_name "$service")
    (( ${#name} > width )) && width=${#name}
  done

  while :; do
    running=" $(_dockter_hermes_compose ps --status running --services "$@" 2>/dev/null | tr '\n' ' ') "
    done_count=0
    lines=""
    failed=0
    for service in "$@"; do
      name=$(_dockter_hermes_container_name "$service")
      if [[ "$running" == *" $service "* ]]; then
        done_count=$((done_count + 1))
        lines+=$(printf " ${_HD_CLR_GREEN}✔${_HD_CLR_RESET} Container %-${width}s ${_HD_CLR_GREEN}Started${_HD_CLR_RESET}" "$name")
      elif (( tick >= timeout * 2 )); then
        failed=1
        lines+=$(printf " ${_HD_CLR_RED}✘${_HD_CLR_RESET} Container %-${width}s ${_HD_CLR_RED}Not running after ${timeout}s${_HD_CLR_RESET}" "$name")
      else
        lines+=$(printf " ${_HD_CLR_YELLOW}%s${_HD_CLR_RESET} Container %-${width}s Restarting" "$(_dockter_hermes_spinner_frame "$tick")" "$name")
      fi
      lines+=$'\n'
    done

    if [[ -t 2 ]]; then
      printf "\033[%dA\r\033[K[+] restart %d/%d\n" "$((total + 1))" "$done_count" "$total" >&2
      printf "%s" "$lines" | while IFS= read -r line; do printf "\r\033[K%s\n" "$line" >&2; done
    fi

    if (( done_count == total )); then
      return 0
    elif (( failed )); then
      echo -e "Check logs: $(_hd_cmd 'dockter-hermes-logs all')" >&2
      return 1
    fi
    sleep 0.5
    tick=$((tick + 1))
  done
}

dockter-hermes-restart() {
  local service
  service=$(_dockter_hermes_default_service "${1:-gateway}") || return 1
  local services=("$service")
  [[ "$service" == "all" ]] && services=(gateway dashboard)
  local since=$(date +%s)
  _dockter_hermes_compose restart "${services[@]}" || return 1
  _dockter_hermes_wait_running "${services[@]}" || return 1
  [[ "$service" == "dashboard" ]] || _dockter_hermes_fix_sock_perms "$since"
}

dockter-hermes-logs() {
  local service
  service=$(_dockter_hermes_default_service "${1:-gateway}") || return 1
  shift 2>/dev/null || true
  if [[ "$service" == "all" ]]; then
    _dockter_hermes_compose logs -f "$@"
  else
    _dockter_hermes_compose logs -f "$service" "$@"
  fi
}

dockter-hermes-status() {
  _dockter_hermes_compose ps
  echo ""
  echo -e "${_HD_CLR_BOLD}Hermes-looking Docker containers:${_HD_CLR_RESET}"
  _dockter_hermes_docker ps -a \
    --filter "name=hermes" \
    --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || true
}

# =============================================================================
# Navigation and config
# =============================================================================
dockter-hermes-cd() {
  _dockter_hermes_ensure_dir || return 1
  cd "$DOCKTER_HERMES_DIR" || return 1
}

_dockter_hermes_gateway_running() {
  [[ -n "$(_dockter_hermes_compose ps --status running -q gateway 2>/dev/null)" ]]
}

# Runs `hermes config <args>` in the running gateway container, or in a
# temporary one when the gateway is down. Both share the ~/.hermes bind mount.
_dockter_hermes_app_config() {
  if _dockter_hermes_gateway_running; then
    # No TTY when piped/captured, so $(dockter-hermes-config get model) is clean.
    if [[ -t 0 && -t 1 ]]; then
      _dockter_hermes_exec_as_user gateway hermes config "$@"
    else
      _dockter_hermes_exec_as_user -T gateway hermes config "$@"
    fi
  else
    _dockter_hermes_compose run --rm gateway config "$@"
  fi
}

dockter-hermes-config() {
  case "${1:-}" in
    "")
      _dockter_hermes_helper_config
      ;;
    -h|--help|help)
      echo -e "Usage: $(_hd_cmd 'dockter-hermes-config')                      ${_HD_CLR_DIM}Print Dockter Hermes helper config${_HD_CLR_RESET}"
      echo -e "       $(_hd_cmd 'dockter-hermes-config get [key]')            ${_HD_CLR_DIM}Print a Hermes config value${_HD_CLR_RESET}"
      echo -e "       $(_hd_cmd 'dockter-hermes-config set <key> <value>')    ${_HD_CLR_DIM}Set a Hermes config value${_HD_CLR_RESET}"
      echo -e "       $(_hd_cmd 'dockter-hermes-config unset <key>')          ${_HD_CLR_DIM}Remove a Hermes config value${_HD_CLR_RESET}"
      echo -e "       $(_hd_cmd 'dockter-hermes-config <subcommand>')         ${_HD_CLR_DIM}Any other 'hermes config' subcommand (show, path, check, migrate, ...)${_HD_CLR_RESET}"
      ;;
    set)
      if [[ $# -lt 3 ]]; then
        echo -e "Usage: $(_hd_cmd 'dockter-hermes-config set <key> <value>')"
        return 1
      fi
      _dockter_hermes_app_config "$@" || return 1
      echo -e "${_HD_CLR_DIM}Running services may need a restart to pick this up:${_HD_CLR_RESET} $(_hd_cmd 'dockter-hermes-restart all')"
      ;;
    unset)
      if [[ $# -lt 2 ]]; then
        echo -e "Usage: $(_hd_cmd 'dockter-hermes-config unset <key>')"
        return 1
      fi
      _dockter_hermes_app_config "$@" || return 1
      echo -e "${_HD_CLR_DIM}Running services may need a restart to pick this up:${_HD_CLR_RESET} $(_hd_cmd 'dockter-hermes-restart all')"
      ;;
    *)
      _dockter_hermes_app_config "$@"
      ;;
  esac
}

_dockter_hermes_helper_config() {
  local config_source
  config_source=$(_dockter_hermes_active_config_source)
  _dockter_hermes_ensure_dir || true
  _dockter_hermes_ensure_docker >/dev/null 2>&1 || true

  local hermes_home="${HERMES_HOME:-${HOME}/.hermes}"
  if [[ "$config_source" == "<not saved>" && -n "${DOCKTER_HERMES_DIR:-}" ]]; then
    config_source="auto-detected and saved to ${DOCKTER_HERMES_CONFIG}"
  fi

  echo -e "${_HD_CLR_BOLD}${_HD_CLR_CYAN}Dockter Hermes helper config${_HD_CLR_RESET}"
  echo ""
  echo -e "${_HD_CLR_BOLD}Source:${_HD_CLR_RESET} ${_HD_CLR_CYAN}${config_source}${_HD_CLR_RESET}"
  echo -e "${_HD_CLR_BOLD}DOCKTER_HERMES_DIR:${_HD_CLR_RESET} ${_HD_CLR_CYAN}${DOCKTER_HERMES_DIR:-<not set>}${_HD_CLR_RESET}"
  echo -e "${_HD_CLR_BOLD}HERMES_HOME:${_HD_CLR_RESET} ${_HD_CLR_CYAN}${hermes_home}${_HD_CLR_RESET}"
  echo -e "${_HD_CLR_BOLD}Docker:${_HD_CLR_RESET} ${_HD_CLR_CYAN}${DOCKTER_HERMES_DOCKER_BIN:-<not found>}${_HD_CLR_RESET}"
  echo ""
  echo -e "${_HD_CLR_BOLD}Compose files:${_HD_CLR_RESET}"
  if [[ -n "${DOCKTER_HERMES_DIR:-}" ]]; then
    echo "  ${DOCKTER_HERMES_DIR}/docker-compose.yml"
    if [[ -f "${DOCKTER_HERMES_DIR}/docker-compose.extra.yml" ]]; then
      echo "  ${DOCKTER_HERMES_DIR}/docker-compose.extra.yml"
    fi
  else
    echo "  <project directory not set>"
  fi
  if [[ -f "$DOCKTER_HERMES_USER_COMPOSE" ]]; then
    echo "  ${DOCKTER_HERMES_USER_COMPOSE}"
  fi
  echo ""
  echo -e "${_HD_CLR_DIM}Temporary override:${_HD_CLR_RESET} export DOCKTER_HERMES_DIR=/path/to/hermes-agent"
  echo -e "${_HD_CLR_DIM}Re-detect:${_HD_CLR_RESET} unset DOCKTER_HERMES_DIR && rm \"${DOCKTER_HERMES_CONFIG}\""
}

dockter-hermes-home() {
  cd "${HERMES_HOME:-${HOME}/.hermes}" || return 1
}

dockter-hermes-workspace() {
  cd "${HERMES_HOME:-${HOME}/.hermes}/workspace" || return 1
}

dockter-hermes-show-config() {
  _dockter_hermes_ensure_dir >/dev/null 2>&1 || true
  local hermes_home="${HERMES_HOME:-${HOME}/.hermes}"
  echo -e "${_HD_CLR_BOLD}Hermes data directory:${_HD_CLR_RESET} ${_HD_CLR_CYAN}${hermes_home}${_HD_CLR_RESET}"
  echo -e "${_HD_CLR_BOLD}Hermes project directory:${_HD_CLR_RESET} ${_HD_CLR_CYAN}${DOCKTER_HERMES_DIR:-<not set>}${_HD_CLR_RESET}"
  echo ""

  if [[ -f "${hermes_home}/config.yaml" ]]; then
    echo -e "${_HD_CLR_BOLD}${hermes_home}/config.yaml${_HD_CLR_RESET}"
    sed -n '1,220p' "${hermes_home}/config.yaml"
  else
    echo -e "${_HD_CLR_YELLOW}No ${hermes_home}/config.yaml found${_HD_CLR_RESET}"
  fi
  echo ""

  _dockter_hermes_show_env_file "${hermes_home}/.env"
  echo ""

  if [[ -n "$DOCKTER_HERMES_DIR" && -f "${DOCKTER_HERMES_DIR}/.env" ]]; then
    _dockter_hermes_show_env_file "${DOCKTER_HERMES_DIR}/.env"
    echo ""
  fi
}

# =============================================================================
# Container access
# =============================================================================
dockter-hermes-shell() {
  local service="${1:-gateway}"
  service=$(_dockter_hermes_default_service "$service") || return 1
  if [[ "$service" == "all" ]]; then
    service="gateway"
  fi
  _dockter_hermes_compose exec "$service" bash
}

dockter-hermes-exec() {
  local service="gateway"
  if [[ "${1:-}" == "gateway" || "${1:-}" == "dashboard" ]]; then
    service="$1"
    shift
  fi
  if [[ $# -eq 0 ]]; then
    echo -e "Usage: $(_hd_cmd 'dockter-hermes-exec [gateway|dashboard] <command>')"
    echo -e "       ${_HD_CLR_DIM}Default service: gateway${_HD_CLR_RESET}"
    return 1
  fi
  _dockter_hermes_exec_as_user "$service" "$@"
}

dockter-hermes-oneoff() {
  _dockter_hermes_fix_socket_modes
  _dockter_hermes_compose run --rm gateway "$@"
}

dockter-hermes-chat() {
  _dockter_hermes_fix_socket_modes
  _dockter_hermes_compose run --rm gateway chat "$@"
}

# The interactive CLI ignores terminal.cwd on the local backend and starts in
# the launch dir, so cd to the profile's terminal.cwd before starting it.
dockter-hermes-profile() {
  if [[ $# -eq 0 || "${1:-}" == -* ]]; then
    echo -e "Usage: $(_hd_cmd 'dockter-hermes-profile <profile> [hermes args]')"
    echo -e "       ${_HD_CLR_DIM}Starts Hermes in the profile's terminal.cwd${_HD_CLR_RESET}"
    return 1
  fi
  local profile="$1"
  shift
  _dockter_hermes_exec_as_user gateway bash -c '
    profile="$1"; shift
    cwd=$(hermes -p "$profile" config get terminal.cwd) || exit 1
    if [[ -n "$cwd" && "$cwd" != "." ]]; then
      cd "$cwd" || exit 1
    else
      echo "No terminal.cwd set for profile $profile; starting in $PWD" >&2
    fi
    exec hermes -p "$profile" "$@"
  ' _ "$profile" "$@"
}

dockter-hermes-setup() {
  _dockter_hermes_compose run --rm gateway setup
}

# =============================================================================
# Dashboard and health
# =============================================================================
dockter-hermes-dashboard() {
  _dockter_hermes_compose up -d dashboard || return 1
  local url="http://127.0.0.1:${DOCKTER_HERMES_DASHBOARD_PORT:-9119}/"
  echo -e "Opening: ${_HD_CLR_CYAN}${url}${_HD_CLR_RESET}"
  open "$url" 2>/dev/null || xdg-open "$url" 2>/dev/null || \
    echo -e "Open manually: ${_HD_CLR_CYAN}${url}${_HD_CLR_RESET}"
}

dockter-hermes-health() {
  local container
  container=$(_dockter_hermes_container_name gateway)
  if _dockter_hermes_docker exec "$container" hermes gateway status --deep; then
    return 0
  fi

  echo ""
  echo "Container gateway status failed. If the API server is enabled, trying HTTP health..."
  if command -v curl >/dev/null 2>&1; then
    curl -fsS "http://127.0.0.1:${DOCKTER_HERMES_API_PORT:-8642}/health" || return 1
    echo ""
  else
    echo "curl is not available"
    return 1
  fi
}

# =============================================================================
# Maintenance
# =============================================================================
dockter-hermes-rebuild() {
  local service
  service=$(_dockter_hermes_default_service "${1:-all}") || return 1
  _dockter_hermes_compose build gateway || return 1
  local since=$(date +%s)
  if [[ "$service" == "all" ]]; then
    _dockter_hermes_compose up -d --force-recreate gateway dashboard || return 1
  else
    _dockter_hermes_compose up -d --force-recreate "$service" || return 1
  fi
  [[ "$service" == "dashboard" ]] || _dockter_hermes_fix_sock_perms "$since"
}

dockter-hermes-update() {
  _dockter_hermes_ensure_dir || return 1

  echo "Updating Hermes Agent Docker instance..."
  echo ""
  echo "Pulling latest source..."
  git -C "$DOCKTER_HERMES_DIR" pull || { echo "git pull failed"; return 1; }

  echo ""
  echo "Rebuilding Docker image..."
  _dockter_hermes_compose build gateway || { echo "Docker build failed"; return 1; }

  echo ""
  echo "Recreating gateway and dashboard containers..."
  local since=$(date +%s)
  _dockter_hermes_compose up -d gateway dashboard 2>&1 | _dockter_hermes_filter_warnings
  _dockter_hermes_fix_sock_perms "$since"

  echo ""
  echo "Update complete."
  echo -e "Verify: $(_hd_cmd dockter-hermes-status)"
}

dockter-hermes-clean() {
  echo "This removes Hermes Docker containers created by this compose file."
  echo "Your host Hermes data directory is bind-mounted and is not removed by compose volumes."
  echo -n "Continue? [y/N] "
  read -r response
  if [[ ! "$response" =~ ^[Yy] ]]; then
    echo "Cancelled."
    return 1
  fi
  _dockter_hermes_compose down -v --remove-orphans
}

# =============================================================================
# Help
# =============================================================================
dockter-hermes-help() {
  echo -e "\n${_HD_CLR_BOLD}${_HD_CLR_CYAN}Dockter Hermes - Docker Helpers for Hermes Agent${_HD_CLR_RESET}\n"

  echo -e "${_HD_CLR_BOLD}${_HD_CLR_MAGENTA}Basic Operations${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-start) ${_HD_CLR_CYAN}[gateway|dashboard|all]${_HD_CLR_RESET}     ${_HD_CLR_DIM}Start containers (default: all)${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-stop)                         ${_HD_CLR_DIM}Stop the compose stack${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-restart) ${_HD_CLR_CYAN}[gateway|dashboard|all]${_HD_CLR_RESET}   ${_HD_CLR_DIM}Restart containers${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-status)                       ${_HD_CLR_DIM}Check container status${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-logs) ${_HD_CLR_CYAN}[gateway|dashboard|all]${_HD_CLR_RESET}      ${_HD_CLR_DIM}View live logs${_HD_CLR_RESET}"
  echo ""

  echo -e "${_HD_CLR_BOLD}${_HD_CLR_MAGENTA}Container Access${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-shell) ${_HD_CLR_CYAN}[gateway|dashboard]${_HD_CLR_RESET}         ${_HD_CLR_DIM}Open a shell in a container${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-exec) ${_HD_CLR_CYAN}[gateway|dashboard] <cmd>${_HD_CLR_RESET}    ${_HD_CLR_DIM}Run a command in a running container (default: gateway)${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-oneoff) ${_HD_CLR_CYAN}<args>${_HD_CLR_RESET}                     ${_HD_CLR_DIM}Run a one-off Hermes command in a temporary gateway container${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-chat)                         ${_HD_CLR_DIM}Open interactive Hermes chat${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-profile) ${_HD_CLR_CYAN}<name> [args]${_HD_CLR_RESET}       ${_HD_CLR_DIM}Run Hermes for a profile in its terminal.cwd${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-setup)                        ${_HD_CLR_DIM}Run the setup wizard${_HD_CLR_RESET}"
  echo ""

  echo -e "${_HD_CLR_BOLD}${_HD_CLR_MAGENTA}Dashboard & Health${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-dashboard)                    ${_HD_CLR_DIM}Start/open the dashboard${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-health)                       ${_HD_CLR_DIM}Run gateway status/health checks${_HD_CLR_RESET}"
  echo ""

  echo -e "${_HD_CLR_BOLD}${_HD_CLR_MAGENTA}Config & Navigation${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-cd)                           ${_HD_CLR_DIM}Jump to the Hermes project directory${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-config)                       ${_HD_CLR_DIM}Print Dockter Hermes helper config${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-config) ${_HD_CLR_CYAN}get [key]${_HD_CLR_RESET}             ${_HD_CLR_DIM}Print a Hermes config value (hermes config get)${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-config) ${_HD_CLR_CYAN}set <key> <value>${_HD_CLR_RESET}     ${_HD_CLR_DIM}Set a Hermes config value (hermes config set)${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-config) ${_HD_CLR_CYAN}<subcommand>${_HD_CLR_RESET}          ${_HD_CLR_DIM}Other hermes config subcommands (unset, show, path, check, ...)${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-home)                         ${_HD_CLR_DIM}Jump to the Hermes data directory${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-workspace)                    ${_HD_CLR_DIM}Jump to the Hermes workspace directory${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-show-config)                  ${_HD_CLR_DIM}Print Hermes config with secrets redacted${_HD_CLR_RESET}"
  echo ""

  echo -e "${_HD_CLR_BOLD}${_HD_CLR_MAGENTA}Maintenance${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-update)                       ${_HD_CLR_DIM}Pull, rebuild, and recreate containers${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-rebuild) ${_HD_CLR_CYAN}[gateway|dashboard|all]${_HD_CLR_RESET}   ${_HD_CLR_DIM}Rebuild image and recreate containers (default: all)${_HD_CLR_RESET}"
  echo -e "  $(_hd_cmd dockter-hermes-clean)                        ${_HD_CLR_RED}Remove compose containers and volumes${_HD_CLR_RESET}"
  echo ""

  echo -e "${_HD_CLR_BOLD}${_HD_CLR_CYAN}First Time Setup${_HD_CLR_RESET}"
  echo -e "  ${_HD_CLR_CYAN}1.${_HD_CLR_RESET} $(_hd_cmd dockter-hermes-setup)       ${_HD_CLR_DIM}# Configure ~/.hermes inside Docker${_HD_CLR_RESET}"
  echo -e "  ${_HD_CLR_CYAN}2.${_HD_CLR_RESET} $(_hd_cmd dockter-hermes-start)     ${_HD_CLR_DIM}# Start gateway and dashboard${_HD_CLR_RESET}"
  echo -e "  ${_HD_CLR_CYAN}3.${_HD_CLR_RESET} $(_hd_cmd dockter-hermes-dashboard)   ${_HD_CLR_DIM}# Open http://127.0.0.1:${DOCKTER_HERMES_DASHBOARD_PORT:-9119}${_HD_CLR_RESET}"
  echo ""
}
