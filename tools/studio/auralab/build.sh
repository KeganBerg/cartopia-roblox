#!/bin/sh
# Studio only (never published): builds build/auralab.rbxl, an empty place that shows every aura and
# trophy on its own, with no saves and none of the game's own scripts running. Needs rojo.
#   sh tools/studio/auralab/build.sh [path to rojo]
set -e
cd "$(dirname "$0")/../../.."
rm -rf build/auralab && mkdir -p build/auralab/client
cp -r src/client/. build/auralab/client/
rm -f build/auralab/client/init.client.luau build/auralab/client/init.meta.json
cp tools/studio/auralab/default.project.json build/auralab/
"${1:-rojo}" build build/auralab/default.project.json -o build/auralab.rbxl
