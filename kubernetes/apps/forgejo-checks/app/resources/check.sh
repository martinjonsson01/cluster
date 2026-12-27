# Runs one waiting check. The last check to leave a node cleans its store.
set -u
# Nix names the roots of a running process after its PID, which can be the same
# in two pods. So garbage may only be collected while no check runs.
exec 9> /nix/var/checks.lock
/runner/flock --shared 9
/runner/forgejo-runner --config /config/config.yml one-job \
  --url "$FORGEJO_URL" --uuid "$RUNNER_UUID" --token-url file:/token/token --label "$LABEL:host" 9>&-
status=$?
# Another runner took the check, or somebody cancelled it.
if [ $status = 2 ]; then status=0; fi
/runner/flock --unlock 9
if /runner/flock --exclusive --nonblock 9; then
  # Builds of a pod that was killed leave their directories.
  rm -rf /nix/var/nix/builds/*
  size=0
  while read -r _ bytes; do size=$((size + bytes)); done < <(nix --extra-experimental-features nix-command path-info --all --size)
  if [ $((size >> 30)) -ge "$STORE_GIB" ]; then nix-store --gc --max-freed "$((STORE_GIB / 2))G"; fi
fi
exit $status
