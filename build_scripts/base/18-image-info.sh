#!/usr/bin/env bash

set -ouex pipefail

OS_RELEASE="/usr/lib/os-release"

trap 'cat ${OS_RELEASE}' EXIT

IMAGE_INFO="/usr/share/ublue-os/image-info.json"
IMAGE_REF="ostree-image-signed:docker://ghcr.io/$IMAGE_VENDOR/$IMAGE_NAME"

image_flavor="main"
if [[ ${IMAGE_NAME} =~ nvidia-open ]]; then
  image_flavor="nvidia-open"
fi

mkdir -p "$(dirname $IMAGE_INFO)"
cat > $IMAGE_INFO << EOF
{
  "image-name": "$IMAGE_NAME",
  "image-flavor": "$image_flavor",
  "image-vendor": "$IMAGE_VENDOR",
  "image-ref": "$IMAGE_REF",
  "image-tag":"$UBLUE_IMAGE_TAG",
  "base-image-name": "$BASE_IMAGE_NAME",
  "fedora-version": "$FEDORA_MAJOR_VERSION"
}
EOF

# carry over some values from the base image
# do not source /usr/lib/os-release from the base image, it will overwrite variables set from build-arg's
# we probably don't want to overwrite this ecause it contains the compose date/run of day of the base image
OSTREE_VERSION=$(grep -E ^OSTREE_VERSION ${OS_RELEASE})
SUPPORT_END=$(grep -E ^SUPPORT_END ${OS_RELEASE})
# FIXME; we probably want our own colors?
ANSI_COLOR=$(grep -E ^ANSI_COLOR ${OS_RELEASE})
LOGO=$(grep -E ^LOGO ${OS_RELEASE})

IMAGE_PRETTY_NAME="Aurora"

# we want to inherit from base image generally and our :testing should always be set to development despite being based on stable versions of fedora
if [[ ${UBLUE_IMAGE_TAG} =~ "testing" ]]; then
  RELEASE_TYPE="development"
fi

# TODO; github ci run URL?
cat > ${OS_RELEASE} << EOF
NAME="${IMAGE_PRETTY_NAME}"
VERSION="${VERSION:-00.00000000}"
RELEASE_TYPE="${RELEASE_TYPE:-stable}"
ID=${IMAGE_PRETTY_NAME,,}
ID_LIKE="fedora"
VERSION_ID=${FEDORA_MAJOR_VERSION}
VERSION_CODENAME="Stargazer"
PRETTY_NAME="${IMAGE_PRETTY_NAME} (Version: ${VERSION})"
${ANSI_COLOR}
${LOGO}
CPE_NAME="cpe:/o:universal-blue:${IMAGE_PRETTY_NAME,,}:${FEDORA_MAJOR_VERSION}"
DEFAULT_HOSTNAME="${IMAGE_PRETTY_NAME,,}-????-????"
HOME_URL="https://getaurora.dev"
DOCUMENTATION_URL="https://docs.getaurora.dev"
SUPPORT_URL="https://github.com/ublue-os/aurora/issues"
BUG_SUPPORT_URL="https://github.com/ublue-os/aurora/issues"
${SUPPORT_END}
VARIANT="${UBLUE_IMAGE_TAG^} Stream"
VARIANT_ID=${IMAGE_NAME}
BUILD_ID="${SHA_HEAD_SHORT}"
IMAGE_ID="${IMAGE_NAME}"
IMAGE_VERSION="${VERSION}"
${OSTREE_VERSION}
EOF

# Fix issues caused by ID no longer being fedora
sed -i 's|^EFIDIR=.*|EFIDIR="fedora"|' /usr/sbin/grub2-switch-to-blscfg

echo "::endgroup::"
