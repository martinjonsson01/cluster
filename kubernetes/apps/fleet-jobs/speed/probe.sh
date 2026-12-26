# Writes 8 KiB and waits until they are on the disk, over and over, as a
# database does for each transaction. For each limit that load.sh sets, it
# prints how long that takes. It stops at the first limit with which the slowest
# hundredth of the flushes takes more than twice as long as without any load.
set -u

apk add -q fio jq || exit 1
for _ in $(seq 1200); do [ -e /work/ready ] && break; sleep 1; done
[ -e /work/ready ] || { echo "load.sh did not get ready"; exit 1; }

idle=
for limit in idle wbps=50000000 wbps=100000000 wbps=200000000 wbps=400000000; do
  rm -f /work/set
  echo "$limit" > /work/new
  mv /work/new /work/limit
  while [ ! -e /work/set ]; do sleep 1; done
  sleep 5
  before=$(cat /work/written)
  fio --name=probe --filename=/work/probe --size=64M --rw=write --bs=8k --fdatasync=1 --time_based --runtime=60 --output-format=json > /work/fio.json || cat /work/fio.json
  after=$(cat /work/written)
  jq -r --arg limit "$limit" --arg written $(((after - before) / 60000000)) \
    '.jobs[0].sync.lat_ns | "RESULT \($limit): a flush took \(.percentile["50.000000"] / 1000 | round) us in the middle, \(.percentile["99.000000"] / 1000 | round) us at the 99th percentile, \(.percentile["99.900000"] / 1000 | round) us at the 99.9th, \(.max / 1000000 | round) ms at most, \(.N) flushes, while the load wrote \($written) MB/s"' /work/fio.json
  slow=$(jq '.jobs[0].sync.lat_ns.percentile["99.000000"]' /work/fio.json)
  : "${idle:=$slow}"
  [ "$slow" -le $((idle * 2)) ] || { echo "STOP: more than twice as slow as idle"; break; }
done
echo END
touch /work/end
