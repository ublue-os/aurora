#!/usr/bin/bash

set -ouex pipefail

# these are probably a bad idea to upgrade outside of the base image because of
# mismatches or overwriting changes made on base images
VERSIONLOCK_GLOBAL=(
  'selinux-policy*' # broken contexts
  # /boot/bootupd-state.json uses values from the rpm-ostree base image compose, probably very bad idea to upgrade these
  bootupd
  'grub2-*'
  'shim-*'
)

EXCLUDE_UPGRADE=(
  'kernel*' # gets replaced anyway
)

dnf versionlock add "${VERSIONLOCK_GLOBAL[@]}"

dnf upgrade -y --exclude "${EXCLUDE_UPGRADE[@]}"

PLASMA_VERS=$(rpm -q --qf "%{VERSION}" plasma-desktop)
COPR_PREFIX="copr:copr.fedorainfracloud.org"

OVERRIDES=(
  intel-gmmlib
  intel-mediasdk
  libheif
  libva{-intel-media-driver,}
  mesa-{dri-drivers,filesystem,libEGL,libGL,libgbm,libOpenCL,vulkan-drivers}
  openh264
)

dnf5 distro-sync --skip-unavailable -y --repo='fedora-multimedia' "${OVERRIDES[@]}"
dnf5 versionlock add "${OVERRIDES[@]}"

FEDORA_PACKAGES=(
  adcli
  alsa-firmware
  apr{,-util}
  autofs
  borgbackup
  davfs2
  distribution-gpg-keys # we need them for terra during our build
  distrobox
  evtest
  fastfetch
  fish
  flatpak-spawn
  foo2zjs
  fzf # for just
  gcc{,-c++}
  git-credential-libsecret
  glow
  google-noto-sans-balinese-fonts
  google-noto-sans-cham-fonts
  google-noto-sans-cjk-fonts
  google-noto-sans-javanese-fonts
  google-noto-sans-linear-a-fonts
  google-noto-sans-linear-b-fonts
  google-noto-sans-sundanese-fonts
  grub2-tools-extra
  gum
  gvfs{,-fuse}
  htop
  icoutils
  ifuse
  igt-gpu-tools
  input-remapper
  intel-compute-runtime
  iwd
  just
  krb5-workstation
  libcamera-gstreamer
  libcamera-tools
  libimobiledevice-utils
  libratbag-ratbagd
  libxcrypt-compat
  lm_sensors
  lshw
  nvtop
  oddjob-mkhomedir
  openrgb-udev-rules
  openssl3-libs
  pam-u2f
  pam_yubico
  pamu2fcfg
  # TODO: look into removing this, plasma supports the transition feature of this natively
  plasma-wallpapers-dynamic-builder
  plasma-wallpapers-dynamic-builder{-bash,-fish,-zsh}-completion
  pocl
  powertop
  rclone
  restic
  samba-winbind{,-clients,-modules}
  sbsigntools
  speech-dispatcher-utils # now needed because not here on new base images
  setools-console
  setroubleshoot-plugins
  solaar-udev
  squashfs-tools
  symlinks
  tcpdump
  tesseract-devel
  tesseract-langpack-{deu,fra,spa,por,ita,pol,fin,nld,jpn,jpn_vert,hin,chi_sim,chi_sim_vert,chi_tra,chi_tra_vert}
  tmux
  toolbox # konsole relies on this to show the bar at the bottom when using distrobox this probably needs to be fixed upstream
  traceroute
  vim
  xdg-native-messaging-proxy
  yubikey-manager
  zsh
)

# these should be fetched from solopasha copr on nightly images
PLASMA_PACKAGES=(
  plasma-browser-integration # also gone from new images
  plasma-firewall
  plasma-oxygen
)

# on kde-nightly our specific version install breaks due to differing suffixes from commit hashes/versions
if [[ ${UBLUE_IMAGE_TAG} != "testing-kde-nightly" ]]; then
  PLASMA_PACKAGES=("${PLASMA_PACKAGES[@]/%/-${PLASMA_VERS}}")
fi

KDE_GEAR_PACKAGES=(
  kate
  kate{-krunner-plugin,-plugins}
  ksystemlog
)

FEDORA_PACKAGES_AMD64=(
  powerstat
)

NEGATIVO_PACKAGES=(
  ffmpeg{,-libs}
  libavcodec
  libfdk-aac
  libva-utils
  pipewire-libs-extra
  uld
)

NEGATIVO_PACKAGES_AMD64=(
  intel-vaapi-driver
)

PACKAGES=("${FEDORA_PACKAGES[@]}" "${NEGATIVO_PACKAGES[@]}")

KDE_PACKAGES=("${PLASMA_PACKAGES[@]}" "${KDE_GEAR_PACKAGES[@]}")

if [[ ${UBLUE_IMAGE_TAG} != "testing-kde-nightly" ]]; then
  PACKAGES+=("${FEDORA_PACKAGES[@]}" "${KDE_PACKAGES[@]}")
fi

if [[ $(arch) == x86_64 ]]; then
  PACKAGES+=("${FEDORA_PACKAGES_AMD64[@]}" "${NEGATIVO_PACKAGES_AMD64[@]}")
fi

dnf -y install \
  --setopt=install_weak_deps=False \
  --enablerepo='fedora-multimedia' "${PACKAGES[@]}"

if [[ ${UBLUE_IMAGE_TAG} == "testing-kde-nightly" ]]; then
  dnf-retry -y install \
    --enablerepo="${COPR_PREFIX}:solopasha:plasma-unstable" \
    --enablerepo="${COPR_PREFIX}:solopasha:kde-gear-unstable" \
    "${KDE_PACKAGES[@]}"
fi

COPR_UBLUE_OS_PACKAGES=(
  krunner-bazaar
  oversteer-udev
  # https://github.com/ublue-os/akmods/issues/537
  ublue-os-selinux-workarounds
)

TERRA_PACKAGES=(
  # our auto-updater
  uupd
  # graphical updater
  bazzite-updater
  # used in motd, in general useful to have
  nerdfontssymbolsonly-nerd-fonts
  game-devices-udev
)

if [[ ${UBLUE_IMAGE_TAG} =~ "testing" ]]; then
  TERRA_PACKAGES=("${TERRA_PACKAGES[@]}" cardwire-gui)
  dnf-retry -y 'do' \
    --from-repo="terra" \
    --action install "${TERRA_PACKAGES[@]}" \
    --action remove switcheroo-control
else
  dnf-retry -y 'do' \
    --from-repo="terra" \
    --action install "${TERRA_PACKAGES[@]}"
fi

# Fedora Tailscale is usually behind
TAILSCALE=(tailscale)

dnf -y install --from-repo="${COPR_PREFIX}:ublue-os:packages" "${COPR_UBLUE_OS_PACKAGES[@]}"

# TODO: figure something out that works well across DX, nvidia with the ublue-os coprs
# so we can have less transactions, while still not being vulnerable to copr injections
# shellcheck disable=SC1010
dnf do -y \
  --action install --from-repo="${COPR_PREFIX}:ledif:kairpods" kairpods \
  --action install --from-repo="${COPR_PREFIX}:lizardbyte:stable" Sunshine \
  --action install --from-repo='tailscale-stable' "${TAILSCALE[@]}"

# Packages to exclude - common to all versions
EXCLUDED_PACKAGES=(
  akonadi-server{,-mysql}
  firewall-config
  kaccounts-fedora
  kcharselect
  khelpcenter
  krfb{,-libs}
  plasma-discover{,-libs}
  # https://github.com/ublue-os/aurora/issues/3066
  xwaylandvideobridge
)

dnf -y remove "${EXCLUDED_PACKAGES[@]}"

## Pins and Overrides
## Use this section to pin packages in order to avoid regressions
# Remember to leave a note with rationale/link to issue for each pin!
#
# Example:
#if [ "$FEDORA_MAJOR_VERSION" -eq "42" ]; then
#    Workaround pkcs11-provider regression, see issue #1943
#    dnf5 upgrade --refresh --advisory=FEDORA-2024-dd2e9fb225
#fi

# Pull the latest bootc release from updates-testing on testing images to get
# fixes early.
if [[ ${UBLUE_IMAGE_TAG} =~ "testing" ]]; then
  dnf -y upgrade --enablerepo=updates-testing --refresh bootc
fi

# we won't be building plasma-setup for nightly versions of KDE
if [[ ${UBLUE_IMAGE_TAG} != "testing-kde-nightly" ]]; then
  # https://invent.kde.org/plasma/plasma-setup/-/issues/72
  dnf -y swap --from-repo=copr:copr.fedorainfracloud.org:ublue-os:staging \
    plasma-setup plasma-setup-"${PLASMA_VERS}"-*.aurora
  dnf versionlock add plasma-setup
fi

# https://bugzilla.redhat.com/show_bug.cgi?id=2609989
if [[ $(rpm -q --qf "%{VERSION}" atheros-firmware) == "20261224" ]]; then
  dnf install -y --repo=updates-archive --setopt=install_weak_deps=False atheros-firmware-20261124
  dnf versionlock add atheros-firmware
fi

# Install DX specific packages
if [[ ${IMAGE_FLAVOR} == "dx" ]]; then
  /ctx/build_scripts/dx/00-dx.sh
fi

# Keep *-logos in RPM DB for downstream package installations
rpm --erase --nodeps --nodb generic-logos
