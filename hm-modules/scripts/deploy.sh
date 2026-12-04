#!/usr/bin/env dash
set -eu

# Deploy nix-config to remote host and rebuild

usage() {
	echo "Usage: $(basename "$0") LOCAL_PATH USER HOST REMOTE_PATH HOSTNAME [PORT] [FOLDER_NAME]"
	echo ""
	echo "Sync nix-config to remote host and rebuild NixOS"
	echo ""
	echo "Arguments:"
	echo "  LOCAL_PATH  Local path to nix-config directory"
	echo "  USER        SSH username"
	echo "  HOST        Remote host address"
	echo "  REMOTE_PATH Remote path for nix-config"
	echo "  HOSTNAME    NixOS configuration name from flake"
	echo "  PORT        SSH port (default: 22)"
	echo "  FOLDER_NAME Remote folder name (default: nix-config)"
	exit 1
}

if [ $# -lt 5 ] || [ $# -gt 7 ]; then
	usage
fi

LOCAL_PATH="$1"
USER="$2"
HOST="$3"
RPATH="$4"
HOSTNAME="$5"
PORT="${6:-22}"
FOLDER_NAME="${7:-nix-config}"

case "$PORT" in
'' | *[!0-9]*)
	echo "Error: PORT must be numeric: $PORT" >&2
	exit 1
	;;
esac

case "$USER" in
'' | *[!A-Za-z0-9._-]*)
	echo "Error: Invalid SSH username: $USER" >&2
	exit 1
	;;
esac

case "$HOSTNAME" in
'' | *[!A-Za-z0-9._-]*)
	echo "Error: Invalid flake hostname: $HOSTNAME" >&2
	exit 1
	;;
esac

sh_quote() {
	printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

REMOTE_DIR="$RPATH/$FOLDER_NAME"

echo "Syncing $FOLDER_NAME to $USER@$HOST:$REMOTE_DIR (port $PORT)..."
rsync -av --filter=':- .gitignore' -e "ssh -l $USER -p $PORT" "$LOCAL_PATH/" "$USER@$HOST:$REMOTE_DIR"

echo "Rebuilding NixOS on $HOST with configuration $HOSTNAME..."
ssh -l "$USER" -p "$PORT" "$HOST" "cd $(sh_quote "$REMOTE_DIR") && sudo nixos-rebuild switch --flake $(sh_quote ".#$HOSTNAME")"

echo "Deploy complete!"
