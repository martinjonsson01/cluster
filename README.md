# Home kubernetes cluster
The software I run in my home cluster.

## Repo Index
<!-- Begin apps section -->
<h3>Clusters</h3>
<ul>
  <li><a href="#apps">apps</a></li>
  <li><a href="#flux">flux</a></li>
</ul>

<h3>Apps</h2>

<h4>apps</h2>
<table>
  <tr>
    <th>Namespace</th>
    <th>Kind</th>
    <th>Name</th>
    <th>Supporting Services</th>
  </tr>
  <tr>
    <td rowspan="111"></td>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/actual/app/helmrelease.yaml">actual</a></td>
    <td rowspan="111"></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/actual/sync/helmrelease.yaml">actual-sync</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/audiobookshelf/app/helmrelease.yaml">audiobookshelf</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/network/avahi-daemon/app/helmrelease.yaml">avahi-daemon</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/bazarr/app/helmrelease.yaml">bazarr</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/bazarr/exporter/helmrelease.yaml">bazarr-exporter</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/blackbox-exporter/app/helmrelease.yaml">blackbox-exporter</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/calibre/app/helmrelease.yaml">calibre</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/cert-manager/cert-manager/app/helmrelease.yaml">cert-manager</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/changedetection/app/helmrelease.yaml">changedetection</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/cilium/app/helmrelease.yaml">cilium</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/network/cloudflared/app/helmrelease.yaml">cloudflared</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/cnpg/app/helmrelease.yaml">cnpg</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/coredns/app/helmrelease.yaml">coredns</a></td>
  </tr>
  <tr>
    <td><code>CronJob</code></td>
    <td><a href="kubernetes/apps/default/db-dumps/app/cronjob.yaml">db-dumps</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/network/echo-server/app/helmrelease.yaml">echo-server</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/matrix/app/call/helmrelease-element-call.yaml">element-call</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/matrix/app/element/helmrelease.yaml">element-web</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/database/emqx/app/helmrelease.yaml">emqx</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/network/envoy-gateway/app/helmrelease.yaml">envoy-gateway</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/network/external-dns/cloudflare/helmrelease.yaml">external-dns-cloudflare</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/network/external-dns/unifi/helmrelease.yaml">external-dns-unifi</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/feed-monitor/app/helmrelease.yaml">feed-monitor</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/filebrowser/app/helmrelease.yaml">filebrowser</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/fleet-memory/app/helmrelease.yaml">fleet-memory</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/fleetd/app/helmrelease.yaml">fleetd</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/forgejo/app/helmrelease.yaml">forgejo</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/forgejo-runner/app/helmrelease.yaml">forgejo-runner</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/generic-device-plugin/app/helmrelease.yaml">generic-device-plugin</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/grafana/app/helmrelease.yaml">grafana</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/grist/app/helmrelease.yaml">grist</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/happier/app/helmrelease.yaml">happier</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/home-assistant/app/helmrelease.yaml">home-assistant</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/homepage/app/helmrelease.yaml">homepage</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/immich/app/server/helmrelease.yaml">immich</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/immich/app/postgresql.yaml">immich-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/immich/app/proxy/helmrelease.yaml">immich-proxy</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/intel-device-plugin/gpu/helmrelease.yaml">intel-device-plugin-gpu</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/intel-device-plugin/app/helmrelease.yaml">intel-device-plugin-operator</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/isponsorblocktv/app/helmrelease.yaml">isponsorblocktv</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/kavita/app/helmrelease.yaml">kavita</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/keda/app/helmrelease.yaml">keda</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/kube-prometheus-stack/app/helmrelease.yaml">kube-prometheus-stack</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/kubelet-csr-approver/app/helmrelease.yaml">kubelet-csr-approver</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/lidarr/app/helmrelease.yaml">lidarr</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/lidarr/app/postgresql.yaml">lidarr-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/linkwarden/app/helmrelease.yaml">linkwarden</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/linkwarden/app/postgresql.yaml">linkwarden-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/linkwarden-media-downloader/app/helmrelease.yaml">linkwarden-media-downloader</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/matrix/app/rtc/helmrelease-livekit.yaml">livekit</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/matrix/app/rtc/helmrelease-lk-jwt.yaml">lk-jwt-service</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/loki/app/helmrelease.yaml">loki</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/storage/longhorn/app/helmrelease.yaml">longhorn</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/maintainerr/app/helmrelease.yaml">maintainerr</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/maloja/app/helmrelease.yaml">maloja</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/home-assistant/app/matter-server/helmrelease.yaml">matter-server</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/mealie/app/helmrelease.yaml">mealie</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/mealie/app/postgresql.yaml">mealie-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/metrics-server/app/helmrelease.yaml">metrics-server</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/multiscrobbler/app/helmrelease.yaml">multi-scrobbler</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/newtarr/app/helmrelease.yaml">newtarr</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/nix-cache/app/helmrelease.yaml">nix-cache</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/nix-cache/app/postgresql.yaml">nix-cache-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/node-feature-discovery/app/helmrelease.yaml">node-feature-discovery</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/nut/app/helmrelease.yaml">nut</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/nvidia-device-plugin/app/helmrelease.yaml">nvidia-device-plugin</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/ollama/app/helmrelease.yaml">ollama</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/open-webui/app/helmrelease.yaml">open-webui</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/open-webui/app/postgresql.yaml">open-webui-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/storage/openebs/app/helmrelease.yaml">openebs</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/paperless/app/helmrelease.yaml">paperless</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/paperless/app/postgresql.yaml">paperless-db</a></td>
  </tr>
  <tr>
    <td><code>CronJob</code></td>
    <td><a href="kubernetes/apps/default/paperless/app/sanity-check.yaml">paperless-sanity-check</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/plex/app/helmrelease.yaml">plex</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/prometheus-operator-crds/app/helmrelease.yaml">prometheus-operator-crds</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/prometheus-pushgateway/app/helmrelease.yaml">prometheus-pushgateway</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/promtail/app/helmrelease.yaml">promtail</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/prowlarr/app/helmrelease.yaml">prowlarr</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/prowlarr/app/postgresql.yaml">prowlarr-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/prowlarr/exporter/helmrelease.yaml">prowlarr-exporter</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/qbittorrent/app/helmrelease.yaml">qbittorrent</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/qui/app/helmrelease.yaml">qui</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/radarr/app/helmrelease.yaml">radarr</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/radarr/app/postgresql.yaml">radarr-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/radarr/exporter/helmrelease.yaml">radarr-exporter</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/recyclarr/app/helmrelease.yaml">recyclarr</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/reloader/app/helmrelease.yaml">reloader</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/seerr/app/helmrelease.yaml">seerr</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/shinkro/app/helmrelease.yaml">shinkro</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/smartctl-exporter/app/helmrelease.yaml">smartctl-exporter</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/sonarr/app/helmrelease.yaml">sonarr</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/sonarr/app/postgresql.yaml">sonarr-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/sonarr/exporter/helmrelease.yaml">sonarr-exporter</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/kube-system/spegel/app/helmrelease.yaml">spegel</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/matrix/app/synapse/helmrelease.yaml">synapse</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/matrix/app/postgresql.yaml">synapse-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/matrix/app/call/helmrelease-synapse-guest.yaml">synapse-guest</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/tailing-sidecar-operator/app/helmrelease.yaml">tailing-sidecar-operator</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/network/tailscale/app/helmrelease.yaml">tailscale</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/tautulli/app/helmrelease.yaml">tautulli</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/tdarr/app/helmrelease.yaml">tdarr</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/tdarr/app/helmrelease-node.yaml">tdarr-node</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/trilium/app/helmrelease.yaml">trilium</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/observability/unpoller/app/helmrelease.yaml">unpoller</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/vaultwarden/app/helmrelease.yaml">vaultwarden</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/vaultwarden/app/postgresql.yaml">vaultwarden-db</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/ytdl-sub/app/helmrelease.yaml">ytdl-sub</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/zigbee2mqtt/app/helmrelease.yaml">zigbee2mqtt</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/zigbee2mqtt/exporter/helmrelease.yaml">zigbee2mqtt-exporter</a></td>
  </tr>
  <tr>
    <td><code>HelmRelease</code></td>
    <td><a href="kubernetes/apps/default/zulip/app/helmrelease.yaml">zulip</a></td>
  </tr>
  <tr>
    <td><code>Cluster</code></td>
    <td><a href="kubernetes/apps/default/zulip/app/postgresql.yaml">zulip-db</a></td>
  </tr>
</table>

<h4>flux</h2>
<table>
  <tr>
    <th>Namespace</th>
    <th>Kind</th>
    <th>Name</th>
    <th>Supporting Services</th>
  </tr>
  <tr>
    <td rowspan="2">flux-system</td>
    <td><code>GitRepository</code></td>
    <td><a href="https://github.com/cloudnative-pg/cloudnative-pg">cloudnative-pg-crds</a></td>
    <td rowspan="2"></td>
  </tr>
  <tr>
    <td><code>GitRepository</code></td>
    <td><a href="https://github.com/martinjonsson01/cluster">home-kubernetes</a></td>
  </tr>
</table>
<!-- End apps section -->
