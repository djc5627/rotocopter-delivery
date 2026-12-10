# Playing on the Steam Deck

`rotocopter_delivery.sh` is a launcher you add to Steam as a non-Steam game.
Each time you start it, it checks for a newer build, installs it if there is
one, and starts the game. Offline, it starts the build you already have.

## Which build you get

CI keeps one rolling pre-release, `deck-latest`, holding the most recent Linux
build. It's replaced by:

- every push to `main`, and
- every manual run of the Build workflow that builds Linux, on any branch (the
  `build` skill with Linux, or "Run workflow" in the Actions tab).

So the Deck plays whatever was built last. To try a feature branch on the
Deck, build it for Linux; the next push to `main` puts `main` back. The build
you're playing is shown in-game by the version stamp (branch or version, and
commit).

## One-time setup

1. Switch to Desktop Mode: Steam button > Power > Switch to Desktop.
2. Open **Konsole** (from the app launcher, under System) and run:

   ```sh
   mkdir -p ~/Games && curl -fsSL -o ~/Games/rotocopter_delivery.sh https://raw.githubusercontent.com/djc5627/rotocopter-delivery/main/export/steam_deck/rotocopter_delivery.sh && chmod +x ~/Games/rotocopter_delivery.sh
   ```

3. Run it once to download the game and check it works:

   ```sh
   ~/Games/rotocopter_delivery.sh
   ```

4. Open Steam (in Desktop Mode) and choose **Games > Add a Non-Steam Game to
   My Library > Browse**. Set the file type to **All Files**, pick
   `~/Games/rotocopter_delivery.sh`, then **Add Selected Programs**.
5. In Steam, right-click the new entry > **Properties** and rename it to
   *Rotocopter Delivery*. Leave **Compatibility** off: it's a native Linux
   build, so it must not run through Proton.
6. Go back to Game Mode (the **Return to Gaming Mode** icon on the desktop).
   The game is in your library under **Non-Steam**.

## Where things are

- The game: `~/Games/rotocopter-delivery/game/`
- What's installed (build file and stamp): `~/Games/rotocopter-delivery/installed.txt`
- The launcher's log (update checks, downloads, errors): `~/Games/rotocopter-delivery/launcher.log`
- Saves and settings are in Godot's user data folder
  (`~/.local/share/godot/app_userdata/RotocopterDelivery/`), so updates never touch them.

## Options

Set these in the game's Steam **Properties > Launch Options**, followed by
`%command%`:

- `ROTOCOPTER_NO_UPDATE=1 %command%`: skip the update check and play the
  installed build.
- `ROTOCOPTER_DIR=/path/to/folder %command%`: install somewhere else (for
  example the SD card).

## Troubleshooting

- **It didn't update.** Check the build finished in the Actions tab and that
  the `deck-latest` release on GitHub shows the build you expect, then read
  `launcher.log`.
- **Start from scratch.** Delete `~/Games/rotocopter-delivery/`; the next launch
  downloads the build again.
- **Update the launcher itself.** Run the `curl` line from step 2 again.
