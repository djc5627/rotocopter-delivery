# Rotocopter Delivery

> Working title. Leading candidate: *The Hollow Post*.

A couch co-op delivery game for 1–4 players on one shared screen, inspired by *PlateUp!* and *Paperboy*. A small team of postal elves runs the deliveries for one cosy, slightly eerie forest neighbourhood for **The Hollow Post**: gathering what customers order, packing it at the post office, getting it to the customers waiting at their homes, and bonking the thieves and troublemakers who get in the way. Every run saves toward the hero's real dream: building a rotocopter and becoming a pilot. Underneath the cheery surface, a corrupted ancient machine called **the Old Clock** controls elf society, and only flight can reach it.

- **Engine:** Godot 4.7 (3D, Forward+, Jolt Physics)
- **Players:** 1–4 on one screen, on a TV or a Steam Deck
- **Runs:** many short days in one neighbourhood, ending with a Sunday finale and boss
- **Tone:** goofy with an eerie edge
- **Art:** bright, flat-shaded low-poly, with drawn 2D faces on 3D bodies
- **Scope:** solo hobby project

## Core gameplay

The design; [Status](#status) says what's built so far.

- **One neighbourhood on one screen:** a small diorama of homes around a post office, with a fixed camera that shows it all.
- **Same verbs for everyone:** walk, carry, deliver and throw with a stick and one action button, which also whacks troublemakers over. No fixed roles: players split the jobs (gathering, packing, delivering, defending) as they go.
- **Delivery tiers:** hand a package over (slower, pays the most), or throw it to them and move on. Each customer orders an item; a packed box of that item goes to anyone who ordered it.
- **Troublemakers** go after the packages: a thief sneaks in to steal one from the counter, and beetles guard the danger zone where the spores grow.
- **Gentle losing:** customers wait until they're served, and a run only ends if the day's clock runs out first.
- **Progression:** money from deliveries will buy things to build between days. Vehicles, copter parts, new neighbourhoods and rescued Drifters carry over between runs, and building the copter leads to the true ending.

## Design pillars

1. **Anyone on the couch can play:** one screen, simple controls, nothing that needs fine aiming or sharp eyes.
2. **Every throw is a choice, every hit is a punchline:** the challenge is where to go and what to risk; every bonk gets a funny ragdoll reaction.
3. **Together, without fixed roles:** jobs spread around the board pull players apart.
4. **Forgiving moments, gentle losing.**
5. **Dream, progression and mystery are the same thing:** building the copter moves the players, the story and the gameplay forward at once.

## Status

In development. The game starts on a greybox board: two elves (on the keyboard or controllers) walk a placeholder neighbourhood on one fixed, close screen (the one layout, Wild: a town of cottages, a woods to chop, a danger zone behind a creek with two bridges, and a pond, with an open post office stand in the middle), running a packing loop at the post office: customers order a lamp, a spore jar or a fishbowl, shown over their heads and on order tickets in the corner of the screen, where the next wave's orders show ahead so elves can pack them early; elves fetch the item from its bin, pack it at the table by holding the button, and take the box from the counter to hand over to a customer who ordered that item, post in their mailbox (not on Wild, where the cottages are open, with no fences, gates or mailboxes, and customers wait a step out from the door) or throw onto their lawn. A box for the wrong item is refused. Elves gather into a small bag of three items, not their hands: hold at the spore patch in the danger zone for spores (three at a time, one back every 10 s), walk over a beetle's dropped lamp, fish at the pond's bank with a one-button timing press for a fishbowl, or whack a tree in the woods for logs (three whacks a log, two logs a tree, carried by hand and not packed yet). Walking onto the post office stand empties the bag into the bins, which are stored: they hold only what was deposited, show a count, and start each day empty. The fishbowl packs into a big box that's slow to carry and short to throw. Carrying a package slows an elf right down. Customers wait until they're served, a raider (a thief) sneaks in through the town, after a short warning and by the gate farthest from the elves, to steal a box from the counter (an empty-handed elf whacks it to knock it over, or throw a package at it; a box it gets away with is lost, and costs only the work of packing it again; with nothing to steal it lurks by the counter for a while), dark beetles (pests) patrol the danger zone after packages, never elves, and only spot what's in front of them: a loose box they reach is eaten under a draining health bar unless an empty-handed elf whacks the pest or a thrown package hits it (a beetle knocked over on Wild drops a lamp and flees the board), and a pest's touch or telegraphed lunge knocks a carried box loose, and the post office, the town and the pond's side are safe from them, and the elves earn team money ($12 a hand-over, $10 for a doorstep, mailbox or lawn delivery), with no aim help for throws. The board plays a run of five days, Monday to Friday: each day a 3-2-1 countdown with the day's name, then a 5-minute clock on which 10 to 14 customers come out in four waves: the bell rings early once they're all served, and if the clock runs out first the run is lost. The sun rises and sets at either end of each day with bright daylight between, and a results screen (which fits any window) shows the day's and the run's money and leads to the next day, until Friday's bell ends the week. The furthest day reached on this device is kept, with the money as the tiebreak. There's no Sunday finale yet. On a phone, a joystick on the left half and a hold-to-act button on the right drive player 1's elf. Start (or Escape) pauses the board. The first milestone is **Version 1: "One good day"**; see the [roadmap](docs/project/roadmap.md). The solo cart game that came before has been removed from the project; its design is in the [archive](docs/archive/cart-gameplay.md).

## Docs

The docs live in [docs/](docs/README.md):

| Folder | What's in it |
|---|---|
| [design/](docs/README.md#design-what-the-game-is-meant-to-be) | What the game is meant to be: vision, gameplay, cast, world and story, progression, newspaper, hub |
| [project/](docs/README.md#project-living-documents-that-track-the-work) | The [roadmap](docs/project/roadmap.md), decision log, playtest notes and ideas for later |
| [built/](docs/built/mechanics.md) | How the game works today, with the current numbers |
| [archive/](docs/archive/README.md) | Replaced plans kept as history: the solo cart game and the co-op redesign plan |

## Running the project

Open `project.godot` in Godot 4.7 or later.

## Tests

Headless gameplay tests live in `tests/`, grouped by feature (`tests/board/`, `tests/characters/`, ...). Each `*_test.gd` loads the board (or its own small world), drives it with simulated input and checks what happens. Run them all, or only those whose path matches a word:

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
