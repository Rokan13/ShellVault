#!/usr/bin/env bash

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAIN="$DIR/shellvault.sh"

while true; do
  echo ""
  echo "1. Lock Folder"
  echo "2. Unlock Folder"
  echo "3. View Log"
  echo "4. Exit"
  read -p "Choice [1-4]: " c

  case "$c" in
    1) read -p "Folder path: " f; "$MAIN" lock "$f" ;;
    2) read -p "Folder path: " f; read -p "Minutes [5]: " m; "$MAIN" unlock "$f" "${m:-5}" ;;
    3) "$MAIN" log ;;
    4) break ;;
    *) echo "Enter 1-4" ;;
  esac
done
