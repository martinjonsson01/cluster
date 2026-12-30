#!/usr/bin/env bash
# Has the class roam-restore-check make volumes from the newest backup of Roam's volume. A class can't be changed, so it is
# made anew. It has no volumes itself, and deleting it deletes none.
set -euo pipefail
url=$(kubectl get backups.longhorn.io -n storage -o json |
  jq -er '[.items[].status | select(.volumeName == "roam" and .state == "Completed")] | max_by(.snapshotCreatedAt | fromdate) | .url')
kubectl delete storageclass roam-restore-check --ignore-not-found
jq -n --arg url "$url" '{
  apiVersion: "storage.k8s.io/v1", kind: "StorageClass", metadata: {name: "roam-restore-check"},
  provisioner: "driver.longhorn.io", reclaimPolicy: "Delete", volumeBindingMode: "Immediate",
  parameters: {fromBackup: $url, dataEngine: "v1", numberOfReplicas: "1", staleReplicaTimeout: "30", fsType: "ext4",
    # The tag of the Longhorn node guts, set by hand. A restore kept the slower disk of griffith so busy that copies of
    # other volumes there timed out.
    nodeSelector: "restore-check",
    # A group without jobs, so that the daily backup leaves these volumes out.
    recurringJobSelector: "[{\"name\":\"no-backup\",\"isGroup\":true}]"}
}' | kubectl create -f -
