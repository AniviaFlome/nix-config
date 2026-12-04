#!/usr/bin/env dash
# Set a secret in sops file
# Usage: set-secret [sops_file]

set -eu

SOPS_FILE="${1:-}"

if [ -z "$SOPS_FILE" ]; then
	if [ -f "secrets/secrets.yaml" ]; then
		SOPS_FILE="secrets/secrets.yaml"
	elif [ -f "secrets.yaml" ]; then
		SOPS_FILE="secrets.yaml"
	else
		echo "Error: Could not find secrets.yaml. Please specify the path or run from the nix-config directory."
		exit 1
	fi
fi

if [ ! -f "$SOPS_FILE" ]; then
	echo "Error: $SOPS_FILE not found."
	exit 1
fi

echo "Enter Secret Name:"
KEY_NAME=$(gum input --placeholder "Secret Name")

if [ -z "$KEY_NAME" ]; then
	echo "Secret Name is required."
	exit 1
fi

echo "Enter Secret Value:"
VALUE=$(gum write --placeholder "Secret Value")

if [ -z "$VALUE" ]; then
	echo "Secret Value is required."
	exit 1
fi

umask 077
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM
VAL_FILE="$TMP_DIR/val"
printf '%s' "$VALUE" >"$VAL_FILE"

echo "Setting secret '$KEY_NAME'..."
export TARGET_KEY="$KEY_NAME"
export VAL_FILE
export EDITOR='yq --inplace "(.[strenv(TARGET_KEY)] = load_str(strenv(VAL_FILE))) | sort_keys(..)"'
sops edit "$SOPS_FILE"

echo "Secret '$KEY_NAME' saved successfully."
