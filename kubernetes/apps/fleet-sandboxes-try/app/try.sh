#!/bin/bash
# Tries the sandboxes in the cluster, without Pi Roam. Each result is a line with PASS or FAIL, and one failure doesn't
# stop the rest. It makes sessions of its own and deletes them at the end.
# shellcheck disable=SC2016 # The sandbox expands the scripts in single quotes.
set -u

programs=(/nix/store/*-fleet-*/bin/fleet-host)
api=https://kubernetes.default.svc/api/v1/namespaces/fleet-sandboxes/pods
account=/var/run/secrets/kubernetes.io/serviceaccount
sessions=()
failed=0

say() { printf '%(%H:%M:%S)T %s\n' -1 "$*"; }
result() { # result CODE WHAT
  if [ "$1" = 0 ]; then say "PASS $2"; else say "FAIL $2"; failed=1; fi
}
# fleet SECONDS VERB...: as Pi Roam calls it.
fleet() { timeout "$1" "${programs[0]}" call "$FLEET" fleet-pi "${@:2}" 2>&1; }
inside() { fleet "$1" run "$2" bash -c "$3" < /dev/null; }
kubernetes() { curl -sS --max-time 20 --cacert "$account/ca.crt" -H "Authorization: Bearer $(< $account/token)" "$@"; }
node_of() {
  local pod
  pod=$(kubernetes "$api/sandbox-$1")
  [[ $pod =~ \"nodeName\":\ *\"([^\"]+)\" ]] && echo "${BASH_REMATCH[1]}"
}
gone() { [ "$(kubernetes -o /dev/null -w "%{http_code}" "$api/sandbox-$1")" = 404 ]; }
# Runs a script in a sandbox, shows what it printed, and gives the result.
try() { # try WHAT SECONDS SESSION SCRIPT
  local out code began=$SECONDS
  out=$(inside "$2" "$3" "$4")
  code=$?
  tail -n 15 <<< "$out" | while IFS= read -r line; do say "     $line"; done
  result $code "$1, after $((SECONDS - began)) s"
  return $code
}

clean() {
  trap - EXIT TERM INT
  say "deleting the test sessions"
  for s in "${sessions[@]}"; do
    fleet 60 archive "$s" < /dev/null > /dev/null
    out=$(fleet 60 remove "$s" < /dev/null)
    result $? "$s is removed $out"
  done
  if [ $failed = 0 ]; then say "ALL PASSED"; else say "SOMETHING FAILED, see the lines with FAIL"; fi
  exit $failed
}
trap clean EXIT
trap 'failed=1; clean' TERM INT

say "1. fleet-host answers"
for _ in {1..60}; do
  out=$(fleet 20 outside < /dev/null) && break
  sleep 5
done
fleet 20 outside < /dev/null > /dev/null
result $? "fleet-host answers: $out"

# New sessions until each node has had one. Two on one node are the most, so the third has to go to the other.
begin() {
  local s=$1 began=$SECONDS out code=1
  sessions+=("$s")
  say "2. starting $s, which fetches the system if its node lacks it"
  while [ $((SECONDS - began)) -lt 900 ]; do
    out=$(fleet 240 start <<< "{\"id\": \"$s\", \"outside\": true}") && out=$(inside 600 "$s" true) && { code=0; break; }
    say "     not yet: ${out:0:300}"
    sleep 5
  done
  node=$(node_of "$s")
  result $code "$s is ready on ${node:-no node} after $((SECONDS - began)) s"
  return $code
}
seen=
for _ in 1 2 3; do
  printf -v s 'pi-%04x%04x' $RANDOM $RANDOM
  begin "$s" || continue
  try "$s runs commands as the agent, with 8 cores" 60 "$s" 'id; nproc; df -h ~ | tail -n 1; [ "$(id -un)" = agent ] && [ "$(nproc)" = 8 ]'
  [ -n "${main:-}" ] || main=$s
  [[ " $seen " == *" $node "* ]] || seen="$seen $node"
  read -ra nodes <<< "$seen"
  [ ${#nodes[@]} -lt 2 ] || break
done
read -ra nodes <<< "$seen"
[ ${#nodes[@]} -ge 2 ]
result $? "a sandbox started on each node:$seen"
if [ -z "${main:-}" ]; then
  say "no sandbox started, so the rest can't be tried"
  exit 1
fi

say "3. $main sleeps and wakes"
inside 60 "$main" 'echo kept > ~/kept; sync' > /dev/null
boot='systemctl show -P UserspaceTimestamp'
out=$(fleet 120 stop "$main" < /dev/null)
result $? "$main is told to stop $out"
for _ in {1..60}; do
  gone "$main" && break
  sleep 2
done
gone "$main"
result $? "its pod is gone"
try "it wakes with its files" 960 "$main" '[ "$(cat ~/kept)" = kept ]'

say "4. the web, Nix, GitLab and Forgejo"
try "it builds with Nix from the cache" 300 "$main" 'nix run nixpkgs#hello 2>&1'
try "it reaches nothing past the proxy" 60 "$main" '! timeout 10 bash -c "exec 3<> /dev/tcp/1.1.1.1/443" 2> /dev/null'
try "it fetches from GitLab, which needs one of the hosts to be awake" 300 "$main" "rm -rf ~/lab && git clone -q --depth 1 $GITLAB ~/lab 2>&1 && git -C ~/lab log -1 --format=%h"
branch=try-sandbox-${main#pi-}
try "it pushes a branch to Forgejo and deletes it" 300 "$main" "rm -rf ~/forge && git clone -q --depth 1 $FORGEJO ~/forge 2>&1 && cd ~/forge &&
  git commit -q --allow-empty -m 'Try a push from a sandbox in the cluster [skip ci]' &&
  git push -q origin HEAD:refs/heads/$branch 2>&1 &&
  git ls-remote --exit-code origin refs/heads/$branch &&
  git push -q origin --delete $branch 2>&1"

say "5. fleet-host restarts while $main runs"
for s in "${sessions[@]}"; do
  # The quota has room for few pods.
  [ "$s" = "$main" ] || fleet 120 stop "$s" < /dev/null > /dev/null
done
sleep 45
before=$(inside 60 "$main" "$boot")
kubernetes --fail -X DELETE "$api?labelSelector=app.kubernetes.io/controller=fleet-host" > /dev/null
result $? "the pod of fleet-host is deleted"
sleep 10
began=$SECONDS
code=1
while [ $((SECONDS - began)) -lt 300 ]; do
  out=$(fleet 20 outside < /dev/null) && { code=0; break; }
  sleep 2
done
result $code "fleet-host is back after $((SECONDS - began + 10)) s: $out"
case $out in *"$main"*) result 0 "it still knows $main" ;; *) result 1 "it still knows $main" ;; esac
after=$(inside 120 "$main" "$boot")
[ -n "$before" ] && [ "$before" = "$after" ]
result $? "the sandbox ran on meanwhile"
try "its files are there" 60 "$main" '[ "$(cat ~/kept)" = kept ]'
