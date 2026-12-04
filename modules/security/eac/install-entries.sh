#!@bash@/bin/bash
# Installs the EAC boot path onto the ESP, next to Limine:
#
#   $ESP/EFI/nixos-eac/systemd-bootx64.efi     openSUSE-signed systemd-boot (byte-identical)
#   $ESP/EFI/nixos-eac/<hash>-bzImage.efi      openSUSE-signed kernel (byte-identical)
#   $ESP/EFI/nixos-eac/<hash>-initrd.efi       NixOS initrd of the EAC system ($system/eac)
#   $ESP/loader/entries/eac-generation-N.conf
#
# Usage: install-entries <esp> <system profile links...>
set -euo pipefail
export PATH=@path@

esp=$1
shift
limit=@configurationLimit@
sdboot=@sdboot@/systemd-bootx64.efi
efiLabel=@efiLabel@
touchEfiVars=@canTouchEfiVariables@
makePrimary=@makePrimary@

dir="$esp/EFI/nixos-eac"
entries="$esp/loader/entries"
mkdir -p "$dir" "$entries"

log() { echo "eac: $*" >&2; }

# Copy atomically, only when content differs. Never re-sign anything.
install_file() {
	local src=$1 dst=$2
	if [ -e "$dst" ] && cmp -s "$src" "$dst"; then return 0; fi
	cp "$src" "$dst.tmp"
	sync -f "$dst.tmp" 2>/dev/null || true
	mv -f "$dst.tmp" "$dst"
}

install_file "$sdboot" "$dir/systemd-bootx64.efi"

cat >"$esp/loader/loader.conf.tmp" <<EOF
default eac-generation-*
timeout 3
console-mode keep
editor no
EOF
mv -f "$esp/loader/loader.conf.tmp" "$esp/loader/loader.conf"

declare -A keep=()

# Newest generations first.
mapfile -t links < <(for l in "$@"; do
	n=${l##*/system-}
	n=${n%-link}
	[[ $n =~ ^[0-9]+$ ]] && printf '%s %s\n' "$n" "$l"
done | sort -rn -k1,1)

installed=0
for line in "${links[@]}"; do
	[ "$installed" -lt "$limit" ] || break
	gen=${line%% *}
	link=${line#* }
	[ -e "$link/eac/kernel" ] || continue
	spec=$(readlink -f "$link/eac")

	kernel=$(readlink -f "$spec/kernel")
	initrd=$(readlink -f "$spec/initrd")
	# Store hashes make the file names content-addressed.
	kname="$(basename "$(dirname "$kernel")" | cut -c1-32)-bzImage.efi"
	iname="$(basename "$(dirname "$initrd")" | cut -c1-32)-initrd.efi"

	install_file "$kernel" "$dir/$kname"

	if [ -x "$spec/append-initrd-secrets" ]; then
		iname="${iname%.efi}-secrets-$gen.efi"
		cp "$initrd" "$dir/$iname.tmp"
		chmod u+w "$dir/$iname.tmp"
		"$spec/append-initrd-secrets" "$dir/$iname.tmp"
		mv -f "$dir/$iname.tmp" "$dir/$iname"
	else
		install_file "$initrd" "$dir/$iname"
	fi

	# `version` must be a plain version string; the date is the profile link's own mtime
	# (following it would give the store's 1970 timestamp).
	when=$(date -d "@$(stat -c %Y "$link")" +%F)
	entry="$entries/eac-generation-$gen.conf"
	cat >"$entry.tmp" <<EOF
title NixOS (EAC) - Generation $gen ($when)
version $gen
sort-key nixos-eac
linux /EFI/nixos-eac/$kname
initrd /EFI/nixos-eac/$iname
options init=$spec/init $(cat "$spec/kernel-params")
EOF
	mv -f "$entry.tmp" "$entry"

	keep["$dir/$kname"]=1
	keep["$dir/$iname"]=1
	keep["$entry"]=1
	installed=$((installed + 1))
	log "installed generation $gen"
done

if [ "$installed" = 0 ]; then
	log "no generation has an EAC system; nothing to install"
fi

# Garbage-collect only our own files.
shopt -s nullglob
for f in "$dir"/*-bzImage.efi "$dir"/*-initrd*.efi "$entries"/eac-generation-*.conf; do
	[ -n "${keep[$f]:-}" ] || {
		rm -f "$f"
		log "removed $(basename "$f")"
	}
done

# Firmware boot entry pointing straight at the openSUSE-signed systemd-boot.
if [ "$touchEfiVars" = 1 ]; then
	findEntry() {
		efibootmgr | awk -v label="$efiLabel" '
			/^Boot[0-9A-Fa-f]{4}\*? / {
				id = substr($1, 5, 4)
				rest = substr($0, index($0, " ") + 1)
				if (rest == label || index(rest, label "\t") == 1 || index(rest, label " ") == 1) {
					print id
					found = 1
				}
			}
			found { exit }
		'
	}
	num=$(findEntry)
	if [ -z "$num" ]; then
		src=$(findmnt -no SOURCE --target "$esp")
		disk="/dev/$(lsblk -no PKNAME "$src" | head -1)"
		part=$(lsblk -no PARTN "$src" | head -1)
		# efibootmgr -c also prepends the new entry to BootOrder; undo that unless asked.
		order=$(efibootmgr | sed -n 's/^BootOrder: //p')
		efibootmgr -q -c -d "$disk" -p "$part" -L "$efiLabel" -l '\EFI\nixos-eac\systemd-bootx64.efi'
		num=$(findEntry)
		[ -n "$order" ] && [ "$makePrimary" != 1 ] && efibootmgr -q -o "$order"
		log "created firmware boot entry Boot$num ($efiLabel)"
	fi
	if [ "$makePrimary" = 1 ] && [ -n "$num" ]; then
		order=$(efibootmgr | sed -n 's/^BootOrder: //p')
		rest=$(echo "$order" | tr ',' '\n' | grep -vix "$num" | paste -sd, - || true)
		efibootmgr -q -o "$num${rest:+,$rest}"
	fi
fi
