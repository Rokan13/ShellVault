#!/usr/bin/env bash

VAULT="$HOME/.vault_files"
LOG="$VAULT/log.txt"
mkdir -p "$VAULT"
touch "$LOG"

log_it() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG"
}

start_watch() {
  local dir="$1"
  local pidfile="$VAULT/$(basename "$dir").pid"
  [[ -f "$pidfile" ]] && kill "$(cat "$pidfile")" 2>/dev/null
  (
    while true; do
      if [[ -d "$dir" ]] && command -v fuser >/dev/null 2>&1; then
        for pid in $(fuser "$dir" 2>/dev/null); do
          if [[ "$pid" != "$$" && "$pid" != "$PPID" ]]; then
            kill -9 "$pid" 2>/dev/null
            log_it "KILLED PID $pid on $dir"
          fi
        done
      fi
      sleep 1
    done
  ) >/dev/null 2>&1 &

  echo $! > "$pidfile"
}

stop_watch() {
  local dir="$1"
  local pidfile="$VAULT/$(basename "$dir").pid"
  [[ -f "$pidfile" ]] && kill "$(cat "$pidfile")" 2>/dev/null && rm -f "$pidfile"
}

auto_lock() {
  local dir="$1"
  local pass="$2"
  local mins="${3:-5}"
  local keyfile="$VAULT/$(basename "$dir").key"

  printf "%s" "$pass" > "$keyfile"
  chmod 600 "$keyfile"

  (
    sleep "$((mins * 60))"
    if [[ -f "$keyfile" ]]; then
      p=$(cat "$keyfile")
      rm -f "$keyfile"
      "$0" lock "$dir" "$p" >/dev/null 2>&1
      log_it "AUTO-LOCKED $dir after ${mins}m"
    fi
  ) >/dev/null 2>&1 &
}

lock_dir() {
  local dir="$1"
  local pass="${2:-}"
  [[ ! -d "$dir" ]] && echo "Folder not found!" && exit 1

  dir=$(realpath "$dir")
  local name=$(basename "$dir")
  local enc="$VAULT/${name}.enc"

  [[ -z "$pass" ]] && read -s -p "Enter password: " pass && echo ""

  tar -czf - -C "$(dirname "$dir")" "$name" | openssl enc -aes-256-cbc -salt -pbkdf2 -pass pass:"$pass" -out "$enc"
  chmod 000 "$enc"

  rm -rf "$dir"
  mkdir -p "$dir"
  echo "Decoy folder! Monitored." > "$dir/DECOY.txt"

  start_watch "$dir"
  log_it "LOCKED $dir"
  echo "Locked: $dir"
}

unlock_dir() {
  local dir="$1"
  local mins="${2:-5}"
  dir=$(realpath -m "$dir")
  local name=$(basename "$dir")
  local enc="$VAULT/${name}.enc"
  local tmp="$VAULT/${name}.tar.gz"

  [[ ! -f "$enc" ]] && echo "No locked file found!" && exit 1

  read -s -p "Enter password: " pass && echo ""
  chmod 600 "$enc"

  if ! openssl enc -d -aes-256-cbc -pbkdf2 -pass pass:"$pass" -in "$enc" -out "$tmp" 2>/dev/null; then
    chmod 000 "$enc"
    rm -f "$tmp"
    log_it "WRONG PASS on $dir"
    echo "Wrong password!"
    exit 1
  fi

  stop_watch "$dir"
  rm -rf "$dir"
  tar -xzf "$tmp" -C "$(dirname "$dir")"
  rm -f "$tmp" "$enc"

  auto_lock "$dir" "$pass" "$mins"
  log_it "UNLOCKED $dir (${mins}m auto-lock)"
  echo "Unlocked! Auto-lock in ${mins} minute(s)."
}

case "${1:-}" in
  lock)   lock_dir "${2:-}" "${3:-}" ;;
  unlock) unlock_dir "${2:-}" "${3:-5}" ;;
  log)    cat "$LOG" ;;
  *)      echo "Usage: $0 {lock|unlock|log} <folder>" ;;
esac
