# Rotocopter Delivery

> **The game has pivoted to couch co-op.** The pitch, core gameplay and pillars below describe the earlier solo cart game. For the current direction, see the [couch co-op redesign](docs/project/couch-coop-redesign.md) and [Status](#status).

> Working title. Leading candidate: *The Hollow Post*.

A 3D roguelike delivery game inspired by *Paperboy 64*. You play an elf who was assigned to be a courier against his wishes. He rides a rickety wheel cart through a goofy, slightly eerie forest, delivering packages for **The Hollow Post**. Every run he saves toward his real dream: building a rotocopter and becoming a pilot. Underneath the cheery surface, a corrupted ancient machine called **the Old Clock** controls elf society, and only flight can reach it.

- **Engine:** Godot 4.7 (3D, Forward+, Jolt Physics)
- **Run length:** about 20 minutes: about 4 routes of ~5 minutes, ending with a Sunday finale and boss
- **Tone:** goofy with an eerie edge
- **Art:** bright, flat-shaded low-poly, with drawn 2D faces on 3D bodies
- **Scope:** solo hobby project

## Core gameplay

- **Hybrid corridor riding:** the cart always moves forward. You can speed up, brake and steer freely within the path, and choose a branch at each fork.
- **Ride, dodge, bonk:** deliver packages by bonking customers with them, dodge obstacles, and stop troublemakers. Bystanders are fair game for a little mischief. Every hit gets a cheeky ragdoll tumble.
- **Forgiving throws** to either side. The challenge is choosing who to hit and what to save packages for, not precise aim.
- **Three pressures:** time (the morning bell), a limited package supply, and customers. Too many missed deliveries and you're fired.
- **Forgiving crashes:** there's no health bar, just short comic tumbles. One crash costs a little; only repeated sloppiness ends a run.
- **Procedural routes** stitched together from hand-made chunks. Each run is generated from a seed, and the neighborhood changes a little each day.
- **Progression:** tips buy perks during a run. A separate long-term currency, rescued Drifters and copter parts carry over between runs, and building the copter leads to the true ending.

## Design pillars

1. **Speed with control:** riding is fast and a little wild, but every mistake is the player's fault.
2. **Every throw is a choice, every hit is a punchline:** aiming is forgiving; the challenge is who to bonk and when.
3. **Forgiving moments, punishing patterns.**
4. **Dream, progression and mystery are the same thing:** building the copter moves the player, the story and the gameplay forward at once.

## Status

In development. The game now starts on a greybox board, the first test of the couch co-op redesign: two elves (on the keyboard or controllers) walk a placeholder neighbourhood on one fixed whole-board screen, taking packages from a shelf at the post office, each addressed to the customer whose roof colour matches, to hand over to that customer (or post in their mailbox) or throw onto their lawn. A package taken to the wrong house is refused and costs time. Customers have patience (which can be switched off) and give up, a thief sneaks in to steal a package (an elf can shove it over or throw a package at it, and if it gets away that customer is lost), and the elves share a team score, with an optional aim assist. The cart route described here still runs as the test ride, but it's no longer the main scene. The first milestone (**Version 1: "One good route"**) is a single playable route to find out whether riding, dodging and bonking characters is fun. Cart movement, drifting and throwing, customers, bystanders and mischief, mushroom birds that wander across the road, stare at the cart, and can be bonked out of the air or rammed, a package thief that ambushes the cart, steals a package and knocks the elf off (bonk it to get the package back), a limited package supply (with pickups and bundles), and a timed shift on a looping route that ends in a results screen (miss too many customers and you are fired) are in. See the [roadmap](docs/project/roadmap.md).

## Docs

The docs live in [docs/](docs/README.md):

| Folder | What's in it |
|---|---|
| [design/](docs/README.md#design-what-the-game-is-meant-to-be) | What the game is meant to be: vision, gameplay, cast, world and story, progression, routes, newspaper, hub |
| [project/](docs/README.md#project-living-documents-that-track-the-work) | The [roadmap](docs/project/roadmap.md), decision log, playtest notes and ideas for later |
| [built/](docs/built/mechanics.md) | How the game works today, with the current numbers |

## Running the project

Open `project.godot` in Godot 4.7 or later.

## Tests

Headless gameplay tests live in `tests/`, grouped by feature (`tests/player/`, `tests/characters/`, ...). Each `*_test.gd` loads the test ride, drives it with simulated input and checks what happens. Run them all, or only those whose path matches a word:

```sh
GODOT=/path/to/godot tests/run_tests.sh
GODOT=/path/to/godot tests/run_tests.sh drift
```

Each test runs in its own Godot process with a fixed 60 fps frame step and a fixed random seed, so results are the same every run and take about half a minute in total. On Windows, run it from Git Bash. On a fresh checkout, run `godot --headless --import` once first.

To add one, extend `GameTest` (`tests/test_base.gd`) and override `run()`; see the notes at the top of that file. Wait with `wait_seconds()` / `wait_frames()`, never the wall clock.

Every push and pull request runs the tests on GitHub. On `main`, the builds and the web deploy below only happen if they pass.

## Builds

Every push to `main` builds Windows, Linux, macOS and web versions ([Actions](https://github.com/djc5627/rotocopter-delivery/actions/workflows/build.yml)). The desktop builds are attached to each run for 14 days. The version shows faintly in the bottom-right corner of the game, for example `main · ceb8ea9`.

To play on a Steam Deck, use the self-updating launcher in [export/steam_deck/](export/steam_deck/README.md). It always installs the most recent Linux build, from `main` or a branch built for Linux by hand, which CI keeps on the `deck-latest` pre-release.

## Releases

Releases are on the [Releases page](https://github.com/djc5627/rotocopter-delivery/releases), with the Windows, Linux, macOS and web builds attached for good. Versions are `0.MINOR.PATCH`: each released feature bumps the minor version, each released fix the patch.

A release is an annotated `v*` tag on `main` whose message is the release notes, pushed together with `main`:

```sh
git tag -a v0.2.0 -F notes.md main
git push --atomic origin main v0.2.0
```

That main build stamps the version into the game (`v0.2.0 · <sha>`) and publishes the release with its zips. Pushing a tag on its own doesn't build anything. To release a commit that's already on `main`, push the tag and run the workflow on it with `-f web_to_pages=false`. In Claude Code, `/release` walks through it.

The web version is deployed to **https://djc5627.github.io/rotocopter-delivery/**. It always shows the most recent deploy.

To build or deploy a branch, run the workflow by hand (Actions → Build → Run workflow, or the command below). It asks which desktop versions to build (Windows, Linux, macOS) and whether to deploy that branch's web version to Pages. Only `main`, `feature/*` and `bugfix/*` branches can deploy.

```sh
gh workflow run build.yml --ref feature/my-branch -f windows=true -f linux=false -f macos=false -f web_to_pages=true
```

In Claude Code, `/build web`, `/build windows mac` or `/build all` does this for the current branch and reports when it's done (`.claude/skills/build/`).

## Playtesting on a phone

1. Open https://djc5627.github.io/rotocopter-delivery/ in Safari (iPhone) or Chrome (Android).
2. Install it: on iPhone, tap **Share → Add to Home Screen**. Opening it from the home screen runs it full screen.
3. Play in landscape: the joystick on the left steers (up speeds up, down brakes), and the two buttons on the right throw left and right (hold to charge, let go to throw). Holding the phone upright pauses the game.
4. Controllers work too (for example a PS4 controller paired over Bluetooth). Press a button once after the game loads. The on-screen controls hide while you use the controller and come back when you touch the screen.

The installed app updates itself: when you come back to it after a deploy, it reloads into the new build. The corner stamp shows which build you're on. If it ever seems stuck, swipe it away and reopen it, or remove it and add it to the home screen again.

On a computer, add `?touch` to the page address to show the on-screen controls and drive them with the mouse.
