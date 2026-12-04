#!/usr/bin/env dash
# Generate a new SSH key and store it in sops
# Usage: generate-ssh-key [--yes]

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

FORCE=false
if [ "${1:-}" = "--yes" ]; then
	FORCE=true
fi

if [ "$FORCE" = false ]; then
	gum confirm "This will overwrite the existing 'sshPrivKey' in secrets.yaml. Continue?" || exit 0
fi

METHOD=$(gum choose "Generate New Key" "Paste Existing Key")

umask 077
TMP_DIR=$(mktemp -d)
KEY_FILE="$TMP_DIR/id_ed25519"

trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

if [ "$METHOD" = "Generate New Key" ]; then
	while true; do
		PASSPHRASE=$(gum input --password --header "Enter passphrase (leave empty for none)" --placeholder "Passphrase")
		if [ -z "$PASSPHRASE" ]; then
			break
		fi
		VERIFY=$(gum input --password --header "Verify passphrase" --placeholder "Passphrase")
		if [ "$PASSPHRASE" = "$VERIFY" ]; then
			break
		fi
		echo "Passphrases do not match. Please try again."
	done

	DEFAULT_COMMENT="$USER@$(hostname)"
	COMMENT=$(gum input --header "Key Description (Comment)" --placeholder "$DEFAULT_COMMENT")
	[ -z "$COMMENT" ] && COMMENT="$DEFAULT_COMMENT"

	echo "Generating new Ed25519 key..."
	ssh-keygen -t ed25519 -f "$KEY_FILE" -N "$PASSPHRASE" -C "$COMMENT"
else
	echo "Paste your private key below:"
	gum write --placeholder "Paste Private Key Here" >"$KEY_FILE"

	chmod 600 "$KEY_FILE"

	if [ -n "$(tail -c1 "$KEY_FILE")" ]; then
		echo >>"$KEY_FILE"
	fi

	echo "Validating key..."
	if ! ssh-keygen -y -f "$KEY_FILE" >/dev/null; then
		echo "Error: Invalid SSH private key."
		exit 1
	fi
fi

echo "Storing private key in secrets.yaml..."
export TARGET_KEY="sshPrivKey"
export VAL_FILE="$KEY_FILE"
export EDITOR='yq --inplace "(.[strenv(TARGET_KEY)] = load_str(strenv(VAL_FILE))) | sort_keys(..)"'
sops edit "$SOPS_FILE"

echo "SSH Key generated and stored successfully."
echo
echo "Extracting public key..."
extract-pub-key "$SOPS_FILE" "sshPrivKey"
