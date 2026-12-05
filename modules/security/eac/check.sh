# shellcheck shell=bash
# Checks the running boot against the EAC Linux v2 requirements
# (https://onlineservices.epicgames.com/news/introducing-easy-anti-cheat-linux-v2).
fail=0
ok() { printf '  \033[32mPASS\033[0m %s\n' "$*"; }
bad() {
	printf '  \033[31mFAIL\033[0m %s\n' "$*"
	fail=1
}
warn() { printf '  \033[33mWARN\033[0m %s\n' "$*"; }
efivar() {
	local p="/sys/firmware/efi/efivars/$1"
	[ -r "$p" ] || return 0
	tail -c +5 "$p" 2>/dev/null | tr -d '\0' || true
}
LOADER_GUID=4a67b082-0a4c-41cf-b6c7-440b29bb8c4f

echo "EAC Linux v2 readiness"

if [ "$(od -An -t u1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c 2>/dev/null | tr -d ' ')" = 1 ]; then
	ok "Secure Boot enabled"
else bad "Secure Boot disabled"; fi

mok_out=$(mokutil --list-enrolled 2>/dev/null || true)
if grep -q 'Subject:' <<<"$mok_out"; then
	bad "MOKs enrolled (EAC requires every MOK to be well-known; use db instead)"
else ok "no MOKs enrolled"; fi

loader=$(efivar "LoaderInfo-$LOADER_GUID")
image=$(efivar "LoaderImageIdentifier-$LOADER_GUID")
case "$image" in
*nixos-eac*) ok "booted via CachyOS-signed systemd-boot ($loader)" ;;
"") bad "no systemd-boot loader variables (not booted via systemd-boot?)" ;;
*) bad "booted via $image ($loader), not \\EFI\\nixos-eac\\systemd-bootx64.efi" ;;
esac

case "$(uname -r)" in
*-cachyos-eac) ok "running CachyOS EAC kernel $(uname -r)" ;;
*) bad "running kernel $(uname -r) is not the CachyOS EAC signed one" ;;
esac

if [ -e /sys/class/tpm/tpm0 ]; then
	if [ "$(cat /sys/class/tpm/tpm0/tpm_version_major 2>/dev/null)" = 2 ]; then ok "TPM 2.0 present"; else bad "TPM present but not 2.0"; fi
else bad "no TPM (enable fTPM / PSP in firmware)"; fi

# securityfs files always report size 0 (and this one is root-only), so test existence.
if [ -e /sys/kernel/security/tpm0/binary_bios_measurements ]; then ok "measured boot event log present"; else bad "no TPM event log"; fi

if grep -q '\[integrity\]' /sys/kernel/security/lockdown 2>/dev/null; then ok "lockdown: integrity"; else bad "lockdown: $(cat /sys/kernel/security/lockdown 2>/dev/null || echo unavailable)"; fi

if [ "$(cat /proc/sys/kernel/kexec_load_disabled 2>/dev/null)" = 1 ]; then ok "kexec disabled"; else bad "kexec not disabled"; fi

if grep -qw bpf <(tr ',' '\n' </sys/kernel/security/lsm 2>/dev/null); then ok "BPF LSM active ($(cat /sys/kernel/security/lsm))"; else bad "BPF LSM not active"; fi

if [ -n "$(ls -A /sys/kernel/iommu_groups 2>/dev/null)" ]; then ok "IOMMU groups present"; else bad "no IOMMU groups (enable IOMMU in firmware)"; fi
if grep -qw 'iommu.passthrough=0' /proc/cmdline; then ok "iommu.passthrough=0"; else bad "iommu.passthrough=0 missing from cmdline"; fi

if [ "$(cat /sys/module/module/parameters/sig_enforce 2>/dev/null)" = Y ]; then ok "module signature enforcement"; else bad "module.sig_enforce not active"; fi

t=$(cat /proc/sys/kernel/tainted)
if [ $((t & 8192)) -ne 0 ]; then bad "kernel tainted by an unsigned module"; else ok "no unsigned modules loaded"; fi

if systemctl is-enabled --quiet easyanticheat_eos.socket 2>/dev/null; then ok "easyanticheat_eos.socket enabled"; else warn "easyanticheat_eos.socket not enabled"; fi
if [ -x /usr/local/bin/easyanticheat_eos ]; then ok "EAC service binary installed"; else warn "/usr/local/bin/easyanticheat_eos missing (launch the game once, or run the setup)"; fi

echo
if [ $fail = 0 ]; then echo "All checks passed"; else
	echo "Some checks failed"
	exit 1
fi
