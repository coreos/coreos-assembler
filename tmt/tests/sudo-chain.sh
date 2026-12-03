#!/bin/bash
# Regression test for passwordless sudo under --userns=keep-id.
#
# Podman 6.2+ no longer applies the image user's supplementary groups when
# --userns=keep-id overrides the image user, so the builder user does not
# get the wheel group and sudo would prompt for a password. Passwordless
# sudo must therefore not depend on supplementary groups.
#
# The image's sudoers drop-in now targets the builder user directly, and keep-id
# maps the invoking user to container uid 1000, which resolves to the builder
# user in the image's /etc/passwd.
#
# See: https://github.com/coreos/coreos-assembler/pull/4666
#      https://github.com/podman-container-tools/podman/issues/29600
#      https://github.com/podman-container-tools/podman/pull/29634
set -eEuo pipefail
set -x

source "utils.sh"

echo "cosa container: ${COREOS_ASSEMBLER_CONTAINER}"
podman --version

# --userns=keep-id requires a non-root invoking user, so create one
# for this test if one does not already exist (covers retries etc.)
id cosatest > /dev/null 2>&1 || useradd -m cosatest
# Rootless podman needs a runtime directory, and there is no user session
# for a user created here, so point it at a temp dir instead.
runtime_dir=$(mktemp -d /tmp/cosatest-runtime.XXXXXX)
chown cosatest:cosatest "${runtime_dir}"

# The invoking user is mapped to container uid 1000 (builder user) and
# no groups are added. This only passes if passwordless sudo works for the
# builder user itself. The `id` output is logged to show which groups the
# container process actually ended up with.
# This mirrors the invocation from the alias suggested in docs/building-fcos.md.
runuser -u cosatest -- env XDG_RUNTIME_DIR="${runtime_dir}" \
    podman run --rm \
    --userns=keep-id:uid=1000,gid=1000 \
    --entrypoint /usr/bin/bash \
    "${COREOS_ASSEMBLER_CONTAINER}" \
    -c 'id && sudo -n true'
