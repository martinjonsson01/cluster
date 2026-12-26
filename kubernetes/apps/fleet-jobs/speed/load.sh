# Copies Nix store paths and runs a virtual machine that writes to its disk,
# both over and over, with the limit for the node's disk that probe.sh asks for.
# Before that, it checks that a directory on the node's disk can have a quota.
set -u

apk add -q coreutils xfsprogs xfsprogs-extra || exit 1
group=/sys/fs/cgroup$(cut -d: -f3 /proc/self/cgroup)
[ -e "$group/memory.stat" ] || group=/sys/fs/cgroup
# The limit counts for a whole disk, and /work is on one of its partitions.
device=/sys/dev/block/$(stat -c %Hd:%Ld /work)
[ -e "$device/partition" ] && device=$device/..
disk=$(cat "$device/dev")
# Until probe.sh asks for another limit.
echo "$disk wbps=50000000" > "$group/io.max" || exit 1

# Prints the size that the directory has with a quota of 1 GB, and tries to write
# more than that.
quota() {
  directory=/store/quota-check
  mkdir -p $directory /limited || return 1
  # As Kubernetes mounts a directory of the node.
  mount --bind $directory /limited
  xfs_quota -x -c "project -s -p /limited 7708" -c "limit -p bhard=1000000000 7708" /limited > /dev/null
  size=$(($(stat -f -c '%b * %S' /limited)))
  error=$(dd if=/dev/zero of=/limited/file bs=1M count=1500 2>&1 > /dev/null | head -n 1)
  written=$(stat -c %s /limited/file)
  xfs_quota -x -c "limit -p bhard=0 7708" /limited
  umount /limited
  rm -r $directory
  echo "a quota of 1000000000 bytes gives a size of $size, and writing 1572864000 stopped at $written: $error"
  [ $((size / 1000000000)) = 1 ] && [ "$written" -le 1000000000 ]
}

nixpkgs=github:NixOS/nixpkgs/nixos-26.05
export NIX_CONFIG="experimental-features = nix-command flakes
sandbox = true
sandbox-fallback = false"

nix=nix-2.34.9-x86_64-linux
sha256=e8912e087582b3799e0e5a6b06f9d63386c54821f77ad4de3b9b748736ad364e
addgroup nixbld
for i in $(seq 1 16); do
  adduser -S -D -H -h /var/empty -G nixbld "nixbld$i"
  # Nix takes the build users from the members that the group lists.
  addgroup "nixbld$i" nixbld 2> /dev/null
done
mkdir -p /nix/store /work/load
cd /work/load || exit 1
wget -q "https://releases.nixos.org/nix/nix-2.34.9/$nix.tar.xz" || exit 1
echo "$sha256  $nix.tar.xz" | sha256sum -c || exit 1
tar -xJf "$nix.tar.xz" || exit 1
cp -a "$nix"/store/* /nix/store/ || exit 1
PATH=$(ls -d /nix/store/*-nix-2.34.9/bin | head -n 1):$PATH
nix-store --load-db < "$nix/.reginfo" || exit 1
export NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt

if said=$(quota 2>&1); then echo "CHECK quota for a directory: ok. $said"; else echo "CHECK quota for a directory: FAILED. $said"; fi

# Nix wants a place where nobody else can write, but Kubernetes lets everybody
# write to an emptyDir.
chmod 755 /work /work/load
mkdir store
machine() {
  nix build --no-link --impure --store /work/load/store "$@" --expr "let p = (builtins.getFlake \"$nixpkgs\").legacyPackages.x86_64-linux; in p.vmTools.runInLinuxVM (p.runCommand \"machine\" {
    preVM = \"truncate -s 4G disk.img\";
    QEMU_OPTS = \"-drive file=disk.img,if=virtio,format=raw,cache=writeback -m 2048\";
  } ''
    for i in 1 2 3 4 5; do dd if=/dev/zero of=/dev/vda bs=1M count=1500 conv=fsync 2> /dev/null; done
    echo done > \$out
  '')"
}
machine > first.log 2>&1 || { tail -n 30 first.log; exit 1; }

machines() { while :; do machine --rebuild > machine.log 2>&1 || true; done; }
copies() {
  while :; do
    nix copy --no-check-sigs --from /work/load/store --to "/work/load/copy" --all > copy.log 2>&1
    chmod -R u+w copy
    rm -rf copy
  done
}
stop() {
  [ -n "${pids:-}" ] || return 0
  kill $pids
  pids=
  pkill nix
  pkill qemu
  sleep 2
}
while :; do
  awk -v disk="$disk" '$1 == disk { for (i = 2; i <= NF; i++) if (sub("wbytes=", "", $i)) print $i }' "$group/io.stat" > written.new
  [ -s written.new ] || echo 0 > written.new
  mv written.new /work/written
  sleep 1
done &

pids=
touch /work/ready
while [ ! -e /work/end ]; do
  if [ -e /work/limit ]; then
    limit=$(cat /work/limit)
    rm /work/limit
    case $limit in
      idle)
        stop
        sync -f /work
        ;;
      *) echo "$disk $limit" > "$group/io.max" ;;
    esac
    if [ "$limit" != idle ] && [ -z "$pids" ]; then
      machines &
      pids=$!
      copies &
      pids="$pids $!"
    fi
    touch /work/set
  fi
  sleep 1
done
tail -n 3 machine.log copy.log
kill $(jobs -p) 2> /dev/null
pkill qemu
exit 0
