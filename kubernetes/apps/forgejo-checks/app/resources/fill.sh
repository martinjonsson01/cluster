# Brings this image's part of the store to the node's, also after an upgrade.
set -eu
nix --extra-experimental-features nix-command copy --all --no-check-sigs --to "local?root=/node"
# The image has it, but not in its PATH.
ln -sf /nix/store/*-util-linux-minimal-*-bin/bin/flock /runner/flock
roots=/node/nix/var/nix/gcroots/image
mkdir -p "$roots" /node/nix/var/nix/profiles
nix --extra-experimental-features nix-command path-info --all | while read -r path; do ln -sfn "$path" "$roots/${path##*/}"; done
# Pods that start together must not find the link missing.
ln -s "$(readlink -f /nix/var/nix/profiles/default)" "/node/nix/var/nix/profiles/default.$HOSTNAME"
mv -Tf "/node/nix/var/nix/profiles/default.$HOSTNAME" /node/nix/var/nix/profiles/default
