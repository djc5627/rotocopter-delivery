#!/usr/bin/env bash
# Rotocopter Delivery launcher for the Steam Deck (or any x86_64 Linux).
#
# On every launch it checks the repo's `deck-latest` pre-release, which CI
# replaces with each Linux build (every push to main, and manual runs on any
# branch). If that build differs from the installed one, it downloads and
# installs it, then starts the game. Offline, or if anything goes wrong, it
# starts the build already installed. Setup: README.md next to this file.
#
# The build you're running is shown in-game (the version stamp in the corner).
# Saves live in Godot's user data folder, so updates never touch them.
#
# Optional settings (environment variables, e.g. in Steam's launch options as
# `ROTOCOPTER_NO_UPDATE=1 %command%`):
#   ROTOCOPTER_DIR        install folder (default ~/Games/rotocopter-delivery)
#   ROTOCOPTER_NO_UPDATE  set to 1 to skip the update check
set -uo pipefail

REPO="djc5627/rotocopter-delivery"
TAG="deck-latest"
GAME_NAME="RotocopterDelivery"

INSTALL_DIR="${ROTOCOPTER_DIR:-$HOME/Games/rotocopter-delivery}"
GAME_DIR="$INSTALL_DIR/game"
BINARY="$GAME_DIR/$GAME_NAME.x86_64"
INSTALLED_FILE="$INSTALL_DIR/installed.txt"  # asset name of the installed build
LOG="$INSTALL_DIR/launcher.log"

mkdir -p "$INSTALL_DIR"

log() {
	echo "[$(date '+%F %T')] $*" >> "$LOG"
}

have() {
	command -v "$1" > /dev/null 2>&1
}

has_display() {
	[[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] && have zenity
}

# Shows an error, as a dialog when there's a screen to show it on.
error() {
	log "ERROR: $*"
	if has_display; then
		zenity --error --title="Rotocopter Delivery" --text="$*" --width=400 2> /dev/null
	else
		echo "Rotocopter Delivery: $*" >&2
	fi
}

# Runs a command while showing a "please wait" bar, when there's a screen.
with_progress() {
	local text="$1"
	shift
	if ! has_display; then
		echo "$text"
		"$@"
		return
	fi
	"$@" &
	local pid=$!
	(
		while kill -0 "$pid" 2> /dev/null; do
			echo "# $text"
			sleep 0.5
		done
	) | zenity --progress --pulsate --auto-close --no-cancel \
		--title="Rotocopter Delivery" --text="$text" --width=400 2> /dev/null
	wait "$pid"
}

# Unpacks a zip with whatever the system has (SteamOS has bsdtar and python3,
# not always unzip).
extract() {
	local zip="$1" dest="$2"
	if have unzip; then
		unzip -q -o "$zip" -d "$dest"
	elif have bsdtar; then
		bsdtar -xf "$zip" -C "$dest"
	elif have python3; then
		python3 -m zipfile -e "$zip" "$dest"
	else
		log "No unzip, bsdtar or python3 to unpack the build"
		return 1
	fi
}

# Checks for a newer build and installs it. Returns non-zero if it couldn't;
# the caller then falls back to the installed build.
update() {
	local json url asset title installed=""
	json="$(curl -fsSL --max-time 10 \
		-H "Accept: application/vnd.github+json" \
		"https://api.github.com/repos/$REPO/releases/tags/$TAG")" || {
		log "Couldn't reach GitHub (offline, or no $TAG release yet)"
		return 1
	}

	url="$(grep -o '"browser_download_url": *"[^"]*-linux-[^"]*\.zip"' <<< "$json" \
		| head -n 1 | sed 's/.*"\(https[^"]*\)"$/\1/')"
	if [[ -z "$url" ]]; then
		log "The $TAG release has no Linux zip"
		return 1
	fi
	asset="${url##*/}"
	# The release's own name comes before its assets' names in the JSON.
	title="$(grep -o '"name": *"[^"]*"' <<< "$json" | head -n 1 \
		| sed 's/.*"\([^"]*\)"$/\1/')"

	[[ -f "$INSTALLED_FILE" ]] && installed="$(head -n 1 "$INSTALLED_FILE")"
	if [[ "$asset" == "$installed" && -x "$BINARY" ]]; then
		log "Up to date: $asset ($title)"
		return 0
	fi

	log "Updating: ${installed:-nothing installed} -> $asset ($title)"
	local zip="$INSTALL_DIR/download.zip" staging="$INSTALL_DIR/game.new"
	rm -rf "$zip" "$staging"

	if ! with_progress "Downloading $title..." \
		curl -fsSL --retry 2 --connect-timeout 10 --max-time 900 -o "$zip" "$url"; then
		rm -f "$zip"
		log "Download failed"
		return 1
	fi

	mkdir -p "$staging"
	if ! extract "$zip" "$staging" || [[ ! -f "$staging/$GAME_NAME.x86_64" ]]; then
		rm -rf "$zip" "$staging"
		log "Unpacking failed, or the zip has no $GAME_NAME.x86_64"
		return 1
	fi
	chmod +x "$staging/$GAME_NAME.x86_64"

	# Swap the new build in only once it's fully unpacked.
	rm -rf "$INSTALL_DIR/game.old"
	[[ -d "$GAME_DIR" ]] && mv "$GAME_DIR" "$INSTALL_DIR/game.old"
	mv "$staging" "$GAME_DIR"
	rm -rf "$INSTALL_DIR/game.old" "$zip"
	printf '%s\n%s\n' "$asset" "$title" > "$INSTALLED_FILE"
	log "Installed $asset"
}

if [[ "${ROTOCOPTER_NO_UPDATE:-0}" != "1" ]]; then
	update || log "Update skipped; starting the installed build"
fi

if [[ ! -x "$BINARY" ]]; then
	error "No build installed yet, and downloading one failed. Check the Deck is online, then launch again. Details: $LOG"
	exit 1
fi

cd "$GAME_DIR" || exit 1
exec "$BINARY" "$@"
