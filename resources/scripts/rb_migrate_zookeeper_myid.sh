#!/bin/bash
#######################################################################
# Copyright (c) 2026 ENEO Tecnología S.L.
# This file is part of redBorder.
# redBorder is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
# redBorder is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU Affero General Public License License for more details.
# You should have received a copy of the GNU Affero General Public License License
# along with redBorder. If not, see <http://www.gnu.org/licenses/>.
#######################################################################
#
# Reserves the current zookeeper myid of this manager in the 'zookeeper_myids' data bag
# (item myid_<id> => {"node": "<node name>"}), so the cookbook keeps it from now on instead of
# computing a new one. Run by the cookbook-zookeeper rpm on upgrade, on every manager; it can
# run again at any time.
#
# Nothing to do when this node has no knife admin configuration (not a manager), no myid yet
# (zookeeper not configured), or a standalone zookeeper (a single host: it keeps id 1 and
# reserves nothing).
# If myid_<id> already belongs to another node (two nodes with the same id, left by the old
# position based ids), it is left as it is: the cookbook gives this node a free id.

DATADIR="${DATADIR:-/tmp/zookeeper}"
BAG="zookeeper_myids"
KNIFE_RB="${KNIFE_RB:-/root/.chef/knife.rb}"
CLIENT_RB="${CLIENT_RB:-/etc/chef/client.rb}"
ZK_LIST="${ZK_LIST:-/etc/zookeeper.list}"
UPLOAD="${UPLOAD:-/usr/lib/redborder/bin/rb_upload_chef_data.sh}"
BAGDIR="${BAGDIR:-/var/chef/data/data_bag/$BAG}"

log() { echo "rb_migrate_zookeeper_myid: $*"; }

[ -f "$KNIFE_RB" ] || exit 0
[ -f "$DATADIR/myid" ] || exit 0
[ "$(grep -c . "$ZK_LIST" 2>/dev/null)" -gt 1 ] || exit 0

id=$(head -n 1 "$DATADIR/myid" | tr -dc '0-9')
if [ -z "$id" ] || [ "$id" -lt 1 ] || [ "$id" -gt 253 ]; then
  log "myid '$(head -n 1 "$DATADIR/myid")' is not a zookeeper server id, nothing to reserve"
  exit 0
fi

node=$(sed -n 's/^node_name[[:space:]]*["'\'']\([^"'\'']*\)["'\''].*/\1/p' "$CLIENT_RB" 2>/dev/null | head -n 1)
[ -n "$node" ] || node=$(hostname -s)

owner=$(knife data bag show "$BAG" "myid_$id" -c "$KNIFE_RB" -F json 2>/dev/null \
        | sed -n 's/.*"node"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
if [ "$owner" == "$node" ]; then
  log "myid $id already reserved for $node"
  exit 0
elif [ -n "$owner" ]; then
  log "WARNING: myid $id is reserved for $owner, not for $node: chef-client will give $node a free id"
  exit 0
fi

knife data bag create "$BAG" -c "$KNIFE_RB" &>/dev/null # already exists: fine
mkdir -p "$BAGDIR"
echo "{\"id\": \"myid_$id\", \"node\": \"$node\"}" > "$BAGDIR/myid_$id.json"
if [ -x "$UPLOAD" ]; then
  "$UPLOAD" -y -f "$BAGDIR/myid_$id.json"
else
  knife data bag from file "$BAG" "$BAGDIR/myid_$id.json" -c "$KNIFE_RB"
fi
rm -f "$BAGDIR/myid_$id.json"
log "myid $id reserved for $node"
