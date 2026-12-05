#!/usr/bin/env dash
# Non-interactive secrets initialization
# Usage: init-secrets --passphrase <passphrase> --password <password> --ssh-comment <comment>
#                     [--key-output <path>] [--no-install-key] [--dir <secrets-repo-dir>]

set -eu

PASSPHRASE=""
PASSWORD=""
SSH_COMMENT=""
KEY_OUTPUT=""
INSTALL_KEY=true
DIR=""

while [ $# -gt 0 ]; do
	case "$1" in
	--passphrase)
		[ $# -ge 2 ] || {
			echo "Missing value for $1" >&2
			exit 1
		}
		PASSPHRASE="$2"
		shift 2
		;;
	--password)
		[ $# -ge 2 ] || {
			echo "Missing value for $1" >&2
			exit 1
		}
		PASSWORD="$2"
		shift 2
		;;
	--ssh-comment)
		[ $# -ge 2 ] || {
			echo "Missing value for $1" >&2
			exit 1
		}
		SSH_COMMENT="$2"
		shift 2
		;;
	--key-output)
		[ $# -ge 2 ] || {
			echo "Missing value for $1" >&2
			exit 1
		}
		KEY_OUTPUT="$2"
		shift 2
		;;
	--no-install-key)
		INSTALL_KEY=false
		shift
		;;
	--dir)
		[ $# -ge 2 ] || {
			echo "Missing value for $1" >&2
			exit 1
		}
		DIR="$2"
		shift 2
		;;
	*)
		echo "Unknown option: $1"
		exit 1
		;;
	esac
done

if [ -z "$PASSPHRASE" ] || [ -z "$PASSWORD" ] || [ -z "$SSH_COMMENT" ]; then
	echo "Usage: init-secrets --passphrase <passphrase> --password <password> --ssh-comment <comment>"
	echo "  [--key-output <path>]    Write decrypted age key to this path"
	echo "  [--no-install-key]       Skip installing system key via sudo"
	echo "  [--dir <path>]           Secrets repo directory (default: cwd)"
	exit 1
fi

if [ -n "$DIR" ]; then
	cd "$DIR"
fi

SYSTEM_KEY_FILE="${SOPS_AGE_KEY_FILE:-/var/lib/sops-nix/keys.txt}"

umask 077
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT INT TERM
TMP_KEY="$TMP_DIR/age-key.txt"

echo "Generating new system age key..."
age-keygen --output "$TMP_KEY"

AGE_PUB_KEY=$(age-keygen -y "$TMP_KEY")

echo "Encrypting key to keys.txt.age..."
printf '%s\n%s\n' "$PASSPHRASE" "$PASSPHRASE" | script -qc "age --passphrase --armor --output keys.txt.age '$TMP_KEY'" /dev/null >/dev/null

if [ "$INSTALL_KEY" = true ]; then
	echo "Installing system key..."
	sudo install -D -o root -g wheel -m 0440 "$TMP_KEY" "$SYSTEM_KEY_FILE"
fi

if [ -n "$KEY_OUTPUT" ]; then
	echo "Writing decrypted key to $KEY_OUTPUT..."
	install -D -m 0600 "$TMP_KEY" "$KEY_OUTPUT"
fi

export SOPS_AGE_KEY_FILE="$TMP_KEY"

echo "Initializing .sops.yaml and secrets.yaml..."
rm -f .sops.yaml secrets.yaml
cat >.sops.yaml <<EOF
keys:
  - &primary $AGE_PUB_KEY
creation_rules:
  - path_regex: secrets\.yaml$
    key_groups:
      - age:
          - *primary
EOF
echo "{}" | sops --encrypt --age "$AGE_PUB_KEY" --filename-override secrets.yaml --input-type json --output-type yaml --output secrets.yaml /dev/stdin

echo "Setting user and root passwords..."
HASH_FILE="$TMP_DIR/hash.txt"
printf '%s\n' "$PASSWORD" | mkpasswd --method=yescrypt --stdin | tr -d '\n' >"$HASH_FILE"
export VAL_FILE="$HASH_FILE"
export EDITOR='yq --inplace ".[strenv(TARGET_KEY)] = load_str(strenv(VAL_FILE))"'
export TARGET_KEY="unixPassword"
sops edit secrets.yaml
export TARGET_KEY="unixRootPassword"
sops edit secrets.yaml

echo "Generating SSH key..."
KEY_FILE="$TMP_DIR/id_ed25519"
ssh-keygen -t ed25519 -f "$KEY_FILE" -N "" -C "$SSH_COMMENT"

export VAL_FILE="$KEY_FILE"
export TARGET_KEY="sshPrivKey"
sops edit secrets.yaml

echo "Sorting secrets.yaml..."
export EDITOR="yq --inplace 'sort_keys(..)'"
sops edit secrets.yaml

echo "Public SSH key:"
ssh-keygen -y -f "$KEY_FILE"

echo "Secrets initialization complete."
