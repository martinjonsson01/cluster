# Checks that a node can run Nix builds and virtual machines in a pod. Then
# measures how fast the node's disk writes many small files, as in a Nix store,
# and one large file. A failed check doesn't stop the others.
set -u

nixpkgs=github:NixOS/nixpkgs/nixos-26.05
export NIX_CONFIG="experimental-features = nix-command flakes
sandbox = true
sandbox-fallback = false
max-jobs = 2
cores = 2"

check() {
  name=$1
  shift
  if said=$("$@" 2>&1); then
    echo "CHECK $name: ok. $(echo "$said" | tail -n 1)"
  else
    echo "CHECK $name: FAILED. $(echo "$said" | tail -n 15)"
  fi
}

nix=nix-2.34.9-x86_64-linux
sha256=e8912e087582b3799e0e5a6b06f9d63386c54821f77ad4de3b9b748736ad364e
addgroup nixbld
for i in $(seq 1 16); do
  adduser -S -D -H -h /var/empty -G nixbld "nixbld$i"
  # Nix takes the build users from the members that the group lists.
  addgroup "nixbld$i" nixbld 2> /dev/null
done
mkdir -p /nix/store
cd /work || exit 1
wget -q "https://releases.nixos.org/nix/nix-2.34.9/$nix.tar.xz" || exit 1
echo "$sha256  $nix.tar.xz" | sha256sum -c || exit 1
tar -xJf "$nix.tar.xz" || exit 1
cp -a "$nix"/store/* /nix/store/ || exit 1
PATH=$(ls -d /nix/store/*-nix-2.34.9/bin | head -n 1):$PATH
nix-store --load-db < "$nix/.reginfo" || exit 1
export NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
for tool in coreutils findutils gawk gnugrep util-linux; do
  PATH=$(nix build --no-link --print-out-paths "$nixpkgs#legacyPackages.x86_64-linux.$tool.bin" 2> /dev/null || nix build --no-link --print-out-paths "$nixpkgs#$tool.out")/bin:$PATH || exit 1
done
group=/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)
[ -e "$group/memory.stat" ] || group=/sys/fs/cgroup

echo "$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2), $(nproc) threads, load $(cut -d' ' -f1 /proc/loadavg), Linux $(uname -r)"
check "/dev/kvm" test -c /dev/kvm -a -r /dev/kvm -a -w /dev/kvm
check "nested virtualization" sh -c 'grep -H . /sys/module/kvm_*/parameters/nested'
check "cgroup v2 with its limits" sh -c "cat $group/cgroup.controllers $group/memory.max $group/cpu.max $group/cpu.weight | tr '\n' ' '"
check "user namespaces" unshare --user --map-root-user sh -c 'echo "at most $(cat /proc/sys/user/max_user_namespaces)"'
check "mounts in a namespace of their own" unshare --mount --pid --fork sh -c 'mkdir -p /work/m && mount -t tmpfs none /work/m && mount --bind /script /work/m && mount -t proc none /proc'
check "overlay mounts" unshare --mount sh -c 'mkdir -p /work/o/a /work/o/b /work/o/c /work/o/d && mount -t overlay none -o lowerdir=/work/o/a,upperdir=/work/o/b,workdir=/work/o/c /work/o/d'
check "file locks" sh -c 'flock --shared /work/lock true && flock --exclusive --nonblock /work/lock true'
check "I/O schedulers of the disks" sh -c 'grep -H . /sys/block/*/queue/scheduler | grep -v "/\(loop\|dm-\)" | tr "\n" " "'
check "I/O weight that the pod may set" sh -c "echo 10 > $group/io.weight && cat $group/io.weight"
# The limit counts for a whole disk, and /work is on one of its partitions.
limited() {
  device=/sys/dev/block/$(stat -c %Hd:%Ld /work)
  [ -e "$device/partition" ] && device=$device/..
  disk=$(cat "$device/dev")
  echo "$disk wbps=50000000" > "$group/io.max" || return 1
  begin=$(date +%s%N)
  dd if=/dev/zero of=/work/limited bs=1M count=200 conv=fsync 2> /dev/null
  took=$((($(date +%s%N) - begin) / 1000000))
  echo "$disk wbps=max" > "$group/io.max"
  rm /work/limited
  echo "with at most 50 MB/s, 200 MiB took $took ms"
  [ $took -gt 3000 ]
}
check "I/O limit that the pod may set" limited
check "space on the node's disk" df -h /work

# With its store on the node's disk. Nix wants a place where nobody else can
# write, but Kubernetes lets everybody write to an emptyDir.
chmod 755 /work
mkdir /work/store
build() { nix build -L --no-link --impure --store /work/store --expr "let p = (builtins.getFlake \"$nixpkgs\").legacyPackages.x86_64-linux; in $1"; }
check "disk quotas for directories" grep -m 1 " /work .*prjquota" /proc/mounts
check "a build in Nix's sandbox" build 'p.runCommand "sandboxed" {} "test ! -e /work; echo built | tee $out"'
check "a virtual machine in a build" build 'p.vmTools.runInLinuxVM (p.runCommand "machine" {} "uname -a > $out; echo ran")'

source=$(nix eval --raw --impure --expr "(builtins.getFlake \"$nixpkgs\").outPath")
# Fills the page cache, so that every copy reads from memory.
tar -cf - "$source" 2> /dev/null | wc -c > /dev/null
echo "The store of the test builds has $(du -sm /work/store | cut -f1) MB."
now() { date +%s%N; }
copy() {
  begin=$(now)
  cp -r "$source" "$1"
  sync -f "$1"
  copied=$(now)
  files=$(find "$1" | wc -l)
  size=$(du -sm "$1" | cut -f1)
  begin2=$(now)
  rm -rf "$1"
  sync -f "$(dirname "$1")"
  echo "RESULT copied $files files, $size MB, in $(((copied - begin) / 1000000)) ms, deleted them in $((($(now) - begin2) / 1000000)) ms"
}
write() {
  begin=$(now)
  dd if=/dev/zero of="$1" bs=1M count=2000 conv=fsync 2> /dev/null
  echo "RESULT wrote one file of 2000 MiB in $((($(now) - begin) / 1000000)) ms"
  rm "$1"
}
for _ in 1 2 3; do
  copy /work/copy
  write /work/file
done
echo END
