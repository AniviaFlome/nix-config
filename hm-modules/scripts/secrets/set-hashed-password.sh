#!/usr/bin/env dash
# Set user or root password (hashed)
# Usage: set-hashed-password [user|root]

set -eu

SOPS_FILE=""

if [ -f "secrets/secrets.yaml" ]; then
	SOPS_FILE="secrets/secrets.yaml"
elif [ -f "secrets.yaml" ]; then
	SOPS_FILE="secrets.yaml"
else
	echo "Error: Could not find secrets.yaml. Please run from the nix-config directory."
	exit 1
fi

TARGET="${1:-}"
if [ -z "$TARGET" ]; then
	TARGET=$(gum choose "user" "root")
fi

if [ "$TARGET" = "root" ]; then
	SECRET_KEY="unixRootPassword"
else
	SECRET_KEY="unixPassword"
fi

while true; do
	PASSWORD=$(gum input --password --placeholder "Enter new password for $TARGET")
	if [ -z "$PASSWORD" ]; then
		echo "Password cannot be empty."
		continue
	fi
	CONFIRM=$(gum input --password --placeholder "Confirm password")
	if [ "$PASSWORD" = "$CONFIRM" ]; then
		break
	fi
	echo "Passwords do not match. Try again."
done

echo "Hashing password..."
umask 077
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM
VAL_FILE="$TMP_DIR/hash"
printf '%s\n' "$PASSWORD" | mkpasswd --method=yescrypt --stdin | tr -d '\n' >"$VAL_FILE"

echo "Setting $SECRET_KEY..."
export TARGET_KEY="$SECRET_KEY"
export VAL_FILE
export EDITOR='yq --inplace "(.[strenv(TARGET_KEY)] = load_str(strenv(VAL_FILE))) | sort_keys(..)"'
sops edit "$SOPS_FILE"

echo "Password for $TARGET updated."
