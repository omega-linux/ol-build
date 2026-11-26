#!/bin/bash
# this specific mod is vibecoded slop be aware
# Installs the Liquorix kernel (https://liquorix.net) from the damentz PPA and
# makes it the only kernel in the image. The ISO stage picks it up through
# /boot/live-kernel, and the installer copies the running kernel to the target.
set -Eeuo pipefail
export LC_ALL=C
export DEBIAN_FRONTEND=noninteractive

ppa=ppa:damentz/liquorix
# 1 = also install linux-headers-liquorix-amd64 (needed to build DKMS modules,
# but pulls in gcc and makes the image bigger). Set to 0 to skip it.
install_headers=1

log()  { printf '    custom-kernel: %s\n' "$*"; }
warn() { printf '\e[1;33mWARN:\e[0m custom-kernel: %s\n' "$*" >&2; }
die()  { printf '\e[1;31mERROR:\e[0m custom-kernel: %s\n' "$*" >&2; exit 1; }

kernel_re='^linux-(image|modules|modules-extra|main-modules|headers|tools|cloud-tools|buildinfo|generic)(-|$)'

installed_pkgs() {
    dpkg-query -W -f='${db:Status-Status} ${Package}\n' | awk '$1 == "installed" {print $2}' | sort -u
}
autoremovable() {
    apt-get -s autoremove | awk '$1 == "Remv" {sub(/:.*/, "", $2); print $2}' | sort -u
}

[[ $(dpkg --print-architecture) == amd64 ]] || die "Liquorix only ships amd64 kernels"

tmp=$(mktemp -d)
trap 'rm -rf "${tmp}"' EXIT

installed_pkgs > "${tmp}/before"
apt-mark showauto | sort -u > "${tmp}/auto"
autoremovable > "${tmp}/orphans-before"

log "adding ${ppa}"
apt-get install -y --no-install-recommends ca-certificates gnupg software-properties-common
add-apt-repository -y "${ppa}"
apt-get update

candidate=$(apt-cache policy linux-image-liquorix-amd64 | awk '/Candidate:/ {print $2}')
if [[ -z ${candidate} || ${candidate} == "(none)" ]]; then
    die "the Liquorix PPA has no linux-image-liquorix-amd64 for this suite (${SUITE:-unknown}); check https://launchpad.net/~damentz/+archive/ubuntu/liquorix"
fi
log "installing Liquorix ${candidate}"

pkgs=(linux-image-liquorix-amd64)
if [[ ${install_headers} -eq 1 ]]; then
    pkgs+=(linux-headers-liquorix-amd64)
fi
apt-get install -y --no-install-recommends "${pkgs[@]}"

shopt -s nullglob
images=(/boot/vmlinuz-*-liquorix-amd64)
[[ ${#images[@]} -gt 0 ]] || die "no /boot/vmlinuz-*-liquorix-amd64 after installing ${pkgs[*]}"
kver=$(printf '%s\n' "${images[@]##*/vmlinuz-}" | sort -V | tail -n1)
[[ -d /lib/modules/${kver} ]] || die "/lib/modules/${kver} is missing after install"
log "kernel version ${kver}"

# every installed package that belongs to Liquorix (metapackages and versioned ones)
{ installed_pkgs | grep -E 'liquorix' || true; } | sort -u > "${tmp}/own"
[[ -s ${tmp}/own ]] || die "could not work out which installed packages are the Liquorix kernel"

config=/boot/config-${kver}
if [[ -f ${config} ]]; then
    needed=(SQUASHFS OVERLAY_FS ISO9660_FS BLK_DEV_LOOP)
    case ${SQUASHFS_COMP} in
        xz)   needed+=(SQUASHFS_XZ) ;;
        zstd) needed+=(SQUASHFS_ZSTD) ;;
        gzip) needed+=(SQUASHFS_ZLIB) ;;
        lz4)  needed+=(SQUASHFS_LZ4) ;;
        lzo)  needed+=(SQUASHFS_LZO) ;;
    esac
    missing=()
    for opt in "${needed[@]}"; do
        grep -Eq "^CONFIG_${opt}=(y|m)$" "${config}" || missing+=("CONFIG_${opt}")
    done
    [[ ${#missing[@]} -eq 0 ]] || die "kernel ${kver} lacks options the live system needs to boot: ${missing[*]}"
    if ! grep -q '^CONFIG_EFI_MIXED=y$' "${config}"; then
        warn "kernel ${kver} has no CONFIG_EFI_MIXED=y, it will not work properly on 32-bit UEFI machines"
    fi
else
    warn "no ${config}, cannot check that the kernel supports squashfs/overlayfs/iso9660/loop"
fi

{ grep -E "${kernel_re}" "${tmp}/before" || true; } | comm -23 - "${tmp}/own" > "${tmp}/remove"

if [[ -s ${tmp}/remove ]]; then
    mapfile -t remove < "${tmp}/remove"
    log "removing other kernel packages: ${remove[*]}"
    apt-get -y purge "${remove[@]}"

    installed_pkgs > "${tmp}/after"
    comm -23 "${tmp}/before" "${tmp}/after" | comm -23 - "${tmp}/remove" > "${tmp}/lost"
    if [[ -s ${tmp}/lost ]]; then
        mapfile -t lost < "${tmp}/lost"
        log "reinstalling packages apt removed together with the kernel: ${lost[*]}"
        apt-get install -y --no-install-recommends "${lost[@]}"
        comm -12 "${tmp}/lost" "${tmp}/auto" | xargs -r apt-mark auto >/dev/null
    fi

    installed_pkgs | comm -12 - "${tmp}/remove" > "${tmp}/back"
    if [[ -s ${tmp}/back ]]; then
        die "reinstalling $(tr '\n' ' ' < "${tmp}/lost")brought back kernel packages: $(tr '\n' ' ' < "${tmp}/back")"
    fi

    { autoremovable | comm -23 - "${tmp}/orphans-before" | grep -vE "${kernel_re}" || true; } > "${tmp}/keep"
    if [[ -s ${tmp}/keep ]]; then
        mapfile -t keep < "${tmp}/keep"
        log "keeping packages that only the removed kernels depended on: ${keep[*]}"
        apt-mark manual "${keep[@]}" >/dev/null
    fi
else
    log "no other kernel packages installed"
fi

others=()
for f in /boot/vmlinuz-*; do
    [[ ${f} == "/boot/vmlinuz-${kver}" ]] || others+=("${f}")
done
[[ ${#others[@]} -eq 0 ]] || warn "other kernels still in /boot (not owned by a removed package?): ${others[*]}"

if [[ ! -e /boot/initrd.img-${kver} ]]; then
    log "creating initramfs for ${kver}"
    update-initramfs -c -k "${kver}"
fi

echo "${kver}" > /boot/live-kernel
log "the ISO will boot kernel ${kver}"
