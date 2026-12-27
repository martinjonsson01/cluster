#!/usr/bin/env bash
# Dumps all databases of each cluster in LOGINS into a folder of DUMPS, and restores every dump into an empty server in
# SCRATCH to see that it works. The log names databases, but holds none of their contents.
#
# To restore one, with the pg_restore of the image in cronjob.yaml:
#   psql -d postgres -f FOLDER/CLUSTER/roles.sql
#   pg_restore -d postgres --create FOLDER/CLUSTER/DATABASE.dump
# A PostgreSQL before 17 reports one unknown setting, transaction_timeout, which does no harm.
set -euo pipefail

: "${LOGINS:?}" "${DUMPS:?}" "${SCRATCH:?}"
keep=${KEEP:-3}
PATH=$PATH:$(printf '%s:' /usr/lib/postgresql/*/bin)
export PGCONNECT_TIMEOUT=30 PSQLRC=/dev/null

server=$SCRATCH/server
stop_server() {
  [ ! -e "$server/postmaster.pid" ] || pg_ctl -D "$server" -m immediate -w stop > /dev/null
}
trap stop_server EXIT

# An unfinished folder is worth keeping only until the next run.
rm -rf "$DUMPS"/*.incomplete
folder=$DUMPS/$(date -u +%Y-%m-%dT%H-%M-%S)
mkdir "$folder.incomplete"

databases="select datname from pg_database where not datistemplate and datname <> 'postgres' order by 1"

dump() (
  set -e
  export PGHOST=$1-rw PGUSER PGPASSWORD
  PGUSER=$(< "$LOGINS/$1/username")
  PGPASSWORD=$(< "$LOGINS/$1/password")
  mkdir "$2"
  pg_dumpall --database=postgres --roles-only --no-role-passwords > "$2/roles.sql"
  psql -XAt -v ON_ERROR_STOP=1 -d postgres -c "$databases" > "$2/databases"
  [ -s "$2/databases" ]
  while read -r name; do
    pg_dump --format=custom --file="$2/$name.dump" --dbname="$name" < /dev/null
  done < "$2/databases"
)

restore() (
  set -e
  unset PGPASSWORD
  export PGHOST=$SCRATCH PGUSER=postgres
  stop_server
  rm -rf "$server"
  initdb -D "$server" -U postgres -A trust -E UTF8 --locale=C > /dev/null
  pg_ctl -D "$server" -l "$SCRATCH/log" -w start > /dev/null \
    -o "-c listen_addresses='' -c unix_socket_directories='$SCRATCH' -c fsync=off -c max_wal_size=512MB -c max_parallel_maintenance_workers=0 ${SERVER_OPTIONS-}"
  # The new server has the role postgres already.
  grep -v ' ROLE postgres[ ;]' "$1/roles.sql" | psql -Xq -v ON_ERROR_STOP=1 -d postgres > /dev/null
  while read -r name; do
    pg_restore --exit-on-error --create -d postgres "$1/$name.dump" < /dev/null
    counts=$(psql -XAt -v ON_ERROR_STOP=1 -d "$name" < /dev/null \
      -c "select count(*) || ' tables, ' || pg_size_pretty(pg_database_size(current_database())) from pg_class where relkind = 'r' and relnamespace not in ('pg_catalog'::regnamespace, 'information_schema'::regnamespace)")
    echo "$2: $name: $counts, dump $(du -h "$1/$name.dump" | cut -f1)"
  done < "$1/databases"
  stop_server
)

failed=()
for login in "$LOGINS"/*/; do
  cluster=$(basename "$login")
  # In a condition, set -e has no effect, not even in a subshell that sets it.
  set +e
  dump "$cluster" "$folder.incomplete/$cluster"
  status=$?
  if [ $status = 0 ]; then
    restore "$folder.incomplete/$cluster" "$cluster"
    status=$?
  fi
  set -e
  if [ $status != 0 ]; then
    echo "$cluster: FAILED"
    failed+=("$cluster")
  fi
done

if [ ${#failed[@]} != 0 ]; then
  echo "FAILED: ${failed[*]}. The dumps of the others are in $folder.incomplete"
  exit 1
fi
mv "$folder.incomplete" "$folder"
find "$DUMPS" -mindepth 1 -maxdepth 1 -type d -name '20*' ! -name '*.incomplete' | sort | head -n "-$keep" | xargs -r rm -rf
sync
echo "OK: $folder"
df -h "$DUMPS" | tail -1
