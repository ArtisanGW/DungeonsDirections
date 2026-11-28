#!/usr/bin/env bash
# Copies the route data of Forever Dungeon Routes (MIT licence, Copyright (c) 2026 Checkov23) into
# Code/Routes/, so Dungeons Directions works without it: the dungeons, floors, routes, rooms, and the
# floors and rooms of the new dungeons (the data of Pictures.lua; its map pictures are not MIT and
# are never copied). Each file writes into addon.RouteData instead of that addon's own table. Run
# it after each Forever Dungeon Routes release, then check the diff and run the tests.
#   tools/copy_route_data.sh [path to the ForeverDungeonRoutes folder]
set -euo pipefail
cd "$(dirname "$0")/.."
source_folder="${1:-/var/mnt/data/Jeux - Installations/World of Warcraft/_forever_/Interface/AddOns/ForeverDungeonRoutes}"
version="$(sed -n 's/^## Version: *//p' "$source_folder/ForeverDungeonRoutes.toc" | tr -d '\r')"
for name in Dungeons Floors DefaultRoutes Rooms Pictures; do
    { printf -- '-- Copied from Forever Dungeon Routes %s (MIT licence, see LICENSE.txt here) by\n' "$version"
      printf -- '-- tools/copy_route_data.sh. Do not edit by hand.\n'
      tr -d '\r' < "$source_folder/Data/$name.lua" | sed 's/^local _, DR = \.\.\.$/local DR = select(2, ...).RouteData/'
    } > "Code/Routes/$name.lua"
    grep -q '^local DR = select(2, \.\.\.)\.RouteData$' "Code/Routes/$name.lua" \
        || { echo "$name.lua: no 'local _, DR = ...' line"; exit 1; }
done
tr -d '\r' < "$source_folder/LICENSE.txt" > Code/Routes/LICENSE.txt
echo "Copied the route data of Forever Dungeon Routes $version."
