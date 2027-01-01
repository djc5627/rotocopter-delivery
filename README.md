# Rotocopter Delivery

> Working title. Leading candidate: *The Hollow Post*.

A couch co-op delivery game for 1–4 players on one shared screen, inspired by *PlateUp!* and *Paperboy*. A small team of postal elves runs the deliveries for one cosy, slightly eerie forest neighbourhood for **The Hollow Post**: gathering what customers order, packing it at the post office, getting it to the customers waiting at their homes, and bonking the thieves and troublemakers who get in the way. Every run saves toward the hero's real dream: building a rotocopter and becoming a pilot. Underneath the cheery surface, a corrupted ancient machine called **the Old Clock** controls elf society, and only flight can reach it.

- **Engine:** Godot 4.7 (3D, Forward+, Jolt Physics)
- **Players:** 1–4 on one screen, on a TV or a Steam Deck
- **Runs:** many short days in one neighbourhood, ending with a Sunday finale and boss
- **Tone:** goofy with an eerie edge
- **Art:** a bright, handmade toy diorama, with drawn 2D faces on 3D bodies
- **Scope:** solo hobby project

## Core gameplay

The design; [Status](#status) says what's built so far.

- **One neighbourhood on one screen:** a small diorama of homes around a post office, with a fixed camera that shows it all.
- **Same verbs for everyone:** walk, carry, deliver and throw with a stick and two buttons, Grab for hands and Use for work, throwing and whacking troublemakers over. No fixed roles: players split the jobs (gathering, packing, delivering, defending) as they go.
- **Delivery tiers:** hand a package over (slower, pays the most), or throw it to them and move on. Each customer orders an item; a packed box of that item goes to anyone who ordered it.
- **Troublemakers** go after the packages: a thief sneaks in to steal one from the counter, and beetles or a big moth guard the wild corner where the week's special item is found.
- **Gentle losing:** customers who lose patience only go home, and no single mistake ends a run. Each day has a minimum to serve, and only a day short of it ends the run.
- **Progression:** money from deliveries will buy things to build between days. Vehicles, copter parts, new neighbourhoods and rescued Drifters carry over between runs, and building the copter leads to the true ending.

## Design pillars

1. **Anyone on the couch can play:** one screen, simple controls, nothing that needs fine aiming or sharp eyes.
2. **Every throw is a choice, every hit is a punchline:** the challenge is where to go and what to risk; every bonk gets a funny ragdoll reaction.
3. **Together, without fixed roles:** jobs spread around the board pull players apart.
4. **Forgiving moments, gentle losing.**
5. **Dream, progression and mystery are the same thing:** building the copter moves the players, the story and the gameplay forward at once.

## Status

In development. The game starts on a greybox board: two elves (on the keyboard or controllers) walk a neighbourhood in a handmade toy look on one fixed screen (the one layout, Wild: a town of cottages, a woods to chop, a corner behind a creek with two bridges, and a pond, with an open post office stand at the back against the forest). Each elf has two buttons: **Grab** is for hands (pick up, put down, pile items on a shelf slot or the table, stack packages, hand over) and **Use** is for work and for what the elf holds (whack, chop, harvest, throw the net in and haul it, catch fireflies, box up a pile, throw, ring the bell, honk the copter's horn). An elf holds one kind of thing at a time: a stack of up to three items, or up to three packages. There are no open boxes. Grab puts an item on a shelf slot or the packing table, where it makes a pile of up to three different items, with a speech bubble that ticks when the pile makes something an order wants. Hold Use at a pile on the packing table that makes something to box it up into a package, where it stands. Only the packing stump boxes things up; packed boxes are cream, with a band in the item's colour. Grab puts everything in the arms down at once, and takes every loose item in reach that fits (or every loose package), with empty or full hands. Items carried into the post office bank in their bins by walking in. Customers order a fishbowl, firewood or the week's item (a lamp or a spore jar), or a recipe made of two or three of them: a Glowing Tank, a Mushroom Log or a Fish Stump (paying $8 more), or a three-part Mushroom Pond or Moonlit Pond (paying $20 more). A "Surprise me!" customer takes any package, and fragile boxes break if a throw lands on the ground. Elves gather onto the ground: hold Use at the spore rocks for spores, catch a firefly in the glade for a lamp, fish at the pond's bank with a net (throw it in with Use, then hold Use to haul it in) for a fishbowl, or chop one of three trees for logs (holding Use chops slowly, and a press on the beat chops faster). Then a package goes to a customer who ordered that item: press Grab near them to hand it over, post it in their mailbox (not on Wild, where the cottages are open), or throw it with Use or set it down with Grab within a couple of metres of them. A box for the wrong item is refused, and its customer shakes its head. The post office has four bins behind its packing table (lamp, spore jar, fishbowl and wood), with a bin the week doesn't have shut under a lid, and the packing stump stands between two shelves of two slots each, where packages stand and items can be piled up. Carrying slows an elf right down. Customers come out of their homes in households of one to three, sharing one timer and one speech bubble, hop out of their own doors and nag until they're served. A customer whose patience runs out goes home. A raider (a thief) sneaks in through the town to steal a sealed package from the shelf (an empty-handed elf whacks him, or a thrown item or package hits him). Dark beetles (pests) patrol the corner behind the creek on beetle rocks days and go for any elf they see, carrying or not, and see all round them, within a short distance. On beetle rocks days there are two small ones beside a big guard. Spore rocks are cover: beetles walk round them, and a lunge into one stops there. Elves have three hearts for the day, shown over them when they matter. A beetle's telegraphed lunge takes one, and a knocked-out elf drops what it carries and is back at the post office with all its hearts after 8 s. A beetle takes three whacks or throws, and a beaten one bursts into smoke without dropping anything. A big guard beetle keeps to its post, or a big moth on the firefly glade. The post office, the town and the pond's side are safe from them. Elves earn team money ($12 a hand-over and $10 for a doorstep, mailbox or lawn delivery, with the bonuses for recipes, fragile boxes and surprises). Nothing is kept overnight. An elf carries up to three items or sealed packages at once, one on another (six with the Carry six version). The board plays a run of five days, Monday to Friday: each a countdown, then a 5-minute clock on which 8 to 17 customers come out in four or five waves. A round clock at the top shows the time left. Each day has a minimum to serve: one short ends the run, and passing Friday wins the week. A day that can't reach its minimum any more ends at once, when too many customers go home. Each evening from Monday to Thursday you pick one of two cards, which changes the days after it: a place, a new kind of order, or Friday's trouble. Each day has one or two side jobs, each worth a star that pays a bonus. The day ends when the bell is rung once everyone is served, or when the clock runs out. With nobody waiting, ringing the bell calls the next wave early, for $5 a customer. A run starts with a junk copter. Each day from Monday to Thursday two crates beside the copter offer both versions of one part, and Friday offers a part you missed, if any: filling one with boxes wins that version for every elf, and the other crate leaves. The eight versions change how you play: Carry six, Travel light, Hold to lob (aim a throw over the homes), Wind up, Pack anywhere (box up the loose items in your arms), Finds roll home (loose items roll to their bins), Freeze the town (a honk stops the clock and the customers for 10 s) and Everything's ready (a honk fills the places you gather from) The copter stands on the map, and the results show it every evening. A won week then flies it: a short takeoff, a watched flight over the woods where each part has its moment, and a landing that is soft, bouncy or a crash, then a clock-face map where the miles add up over won weeks towards a marsh 80 miles away. A shop sells upgrades between days, for the run's money, at prices that climb through the week (Monday's pair costs $80). The sun rises and sets at either end of each day with bright daylight between, and a results screen (which fits any window) shows the day's and the run's money and leads to the evening. The best copter on this device is kept, with its stars and then the run's money as the tiebreaks. A net on the jetty fills with fish while someone holds Use at it. Monday's shop sells the two upgrades that let each run by itself: the patient net, which fills by itself, and the busy saw, which cuts trees by itself and is off the board until it's bought. There's no Sunday finale yet. On a phone, a joystick on the left half and two buttons on the right (Grab on the outer part, Use on the inner) drive player 1's elf, with a pause button beside the skip button. Start (or Escape) pauses the board, and its screen has rows for the sound volume, the background music and the music's own volume, and Start over. The copter's parts show there too. Customers hop out of their own doors and call out until they're served or go home when their patience runs out, with a cartoon voice or a finger whistle. Key moments have feedback sounds (47 of them), and the flight and the map have tunes. The web build has a Graphics button in its corner, with High, Medium and Low presets and an FPS counter. The first milestone is **Version 1: "One good day"**; see the [roadmap](docs/project/roadmap.md). The solo cart game that came before has been removed from the project; its design is in the [archive](docs/archive/cart-gameplay.md).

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
3. Play in landscape: the joystick on the left walks, and the right half is two buttons: Use on the inside, Grab on the outside. Holding the phone upright pauses the game.
4. Controllers work too (for example a PS4 controller paired over Bluetooth). Press a button once after the game loads. The on-screen controls hide while you use the controller and come back when you touch the screen.

The installed app updates itself: when you come back to it after a deploy, it reloads into the new build. The corner stamp shows which build you're on. If it ever seems stuck, swipe it away and reopen it, or remove it and add it to the home screen again.

On a computer, add `?touch` to the page address to show the on-screen controls and drive them with the mouse.
