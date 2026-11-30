#!/usr/bin/env bash
# Patches the service worker Godot exports with the web build, so a new build
# always ends up with fresh copies of the game files in its offline cache.
#
# Godot's worker fills its cache with plain fetches, which the browser can
# answer from its own HTTP cache (GitHub Pages lets browsers reuse files for
# 10 minutes). A new build installed inside that window could then cache the
# previous build's files and stay stuck on them. Two fetches are changed:
#  - the small files cached when a new build installs: { cache: 'reload' }
#    always downloads them again;
#  - the game data and engine (index.pck, index.wasm), cached the first time
#    the game asks for them: { cache: 'no-cache' } checks with the server
#    first (cheap when they haven't changed).
#
# Usage: export/web/patch_service_worker.sh build/web/index.service.worker.js
set -euo pipefail
sw="$1"

replace() {
	local from="$1" to="$2"
	if ! grep -qF "$from" "$sw"; then
		echo "patch_service_worker: expected \"$from\" in $sw;" \
			"Godot's service worker has changed, so update this patch." >&2
		exit 1
	fi
	FROM="$from" TO="$to" perl -0pi -e 's/\Q$ENV{FROM}\E/$ENV{TO}/' "$sw"
}

replace "cache.addAll(CACHED_FILES)" \
	"cache.addAll(CACHED_FILES.map((f) => new Request(f, { cache: 'reload' })))"
replace "response = await self.fetch(event.request);" \
	"response = await self.fetch(event.request.mode === 'navigate' ? event.request : new Request(event.request, { cache: 'no-cache' }));"
echo "patch_service_worker: $sw now fetches fresh game files"
