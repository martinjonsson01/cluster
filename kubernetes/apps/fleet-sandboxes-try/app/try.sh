#!/bin/bash
# Tries a job and a pull request of a sandbox in the cluster, without Pi Roam. Each result is a line with PASS or FAIL, and one failure doesn't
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

say "2. a sandbox starts, which fetches the system if its node lacks it"
printf -v main 'pi-%04x%04x' $RANDOM $RANDOM
sessions+=("$main")
began=$SECONDS
code=1
while [ $((SECONDS - began)) -lt 900 ]; do
  out=$(fleet 240 start <<< "{\"id\": \"$main\", \"outside\": true}") && out=$(inside 600 "$main" true) && { code=0; break; }
  say "     not yet: ${out:0:300}"
  sleep 5
done
result $code "$main is ready on $(node_of "$main") after $((SECONDS - began)) s"
[ $code = 0 ] || exit 1

say "3. a job runs elsewhere, and its report, files and message come back"
try "it submits a job" 300 "$main" 'mkdir -p ~/job && cat > ~/job/flake.nix << "END"
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/90465a9eff07498f9617c2a97f2a048a421ea0e7";
  outputs = { nixpkgs, ... }: let pkgs = nixpkgs.legacyPackages.x86_64-linux; in {
    checks.x86_64-linux.smoke = pkgs.runCommand "try-smoke" { } "echo ok > $out";
    apps.x86_64-linux.job = {
      type = "app";
      program = toString (pkgs.writeShellScript "try-job" "echo the job ran; echo result > $FLEET_OUT/result");
    };
  };
}
END
fleet-job submit --title "Try a job from the cluster" --cores 1 --memory 2 ~/job 2>&1 | tee ~/submitted && grep -q "submitted" ~/submitted'
job=$(inside 60 "$main" 'sed -n "s/.*job \([0-9]*\) submitted.*/\1/p" ~/submitted')
began=$SECONDS
code=1
while [ $((SECONDS - began)) -lt 1200 ]; do
  inside 60 "$main" "test -s /jobs/${job:-none}/report" > /dev/null && { code=0; break; }
  sleep 10
done
result $code "the report of job ${job:-?} is there after $((SECONDS - began)) s"
try "the job ran, with its log and its file" 60 "$main" "cat /jobs/${job:-none}/report; grep 'the job ran' /jobs/${job:-none}/log && grep result /jobs/${job:-none}/out/result"
# It ends when its input does.
messages() { fleet 30 messages < <(sleep 5); }
out=$(messages)
say "     ${out:0:400}"
waits=1
[[ $out == *"$main"* && $out == *"job-$job"* ]] && waits=0
result $waits "its message waits for the session"
out=$(fleet 30 taken "$main" "job-$job" < /dev/null)
waits=0
[[ $(messages) != *"job-$job"* ]] || waits=1
result $waits "the message is gone once it was taken $out"
try "a small command runs with fleet-run" 180 "$main" 'fleet-run --cores 1 --memory 1 echo ran 2>&1 | grep -x ran'

say "4. a pull request on Forgejo, which nobody merges"
branch=try-sandbox-${main#pi-}
try "it opens a pull request" 300 "$main" "rm -rf ~/forge && git clone -q $FORGEJO ~/forge 2>&1 && cd ~/forge && git switch -q -c $branch &&
  echo trial > trial-of-the-cluster && git add trial-of-the-cluster &&
  git commit -q -m 'Try a pull request from the cluster [skip ci]' && echo 'A trial. Its session closes it at once.' > ~/body &&
  fleet-pr open --title 'Try a pull request from the cluster' --body-file ~/body 2>&1 | tee ~/opened && grep -q '/pulls/[0-9]' ~/opened"
try "it lists the pull request as its own" 60 "$main" 'cd ~/forge && fleet-pr show 2>&1 | tee ~/listed && grep -q "/pulls/[0-9]" ~/listed'
try "it closes the pull request and deletes the branch" 120 "$main" "cd ~/forge && url=\$(grep -o 'https://[^ ]*/pulls/[0-9]*' ~/opened | tail -n 1) &&
  fleet-pr close --by \"This was only a trial, so \$(git rev-parse --short=7 HEAD) is not wanted.\" \"\$url\" 2>&1 &&
  git push -q origin --delete $branch 2>&1"
