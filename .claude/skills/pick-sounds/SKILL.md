---
name: pick-sounds
description: Find sounds for game events in the user's sound library and build a local HTML page where they listen to several options per event, pick or keep, and paste the result back, in rounds until every sound is chosen. Use when the user wants to choose, prototype, try out or replace sound effects or music.
argument-hint: "[events or sounds to pick]"
---

# Pick sounds by ear

You can't hear sounds, and the user can't search thousands of files. So you
shortlist by name and shape, and they choose by ear on a page.

`S` below is `uv run .claude/skills/pick-sounds/sounds.py`. It needs ffmpeg.
Library folder: the `sound-library` memory. Ask if it's missing.

## 1. Agree the events

List the events first and get a yes. Leave out any sound that doesn't tell a
player something they'd act on or want to know. Look in the code for how long
each moment lasts and how often it happens: that sets the longest useful clip
and how tiring it can be.

## 2. Shortlist

    S find "<library>" "insect|bug screech|chirp" "bell (hand|desk)" --not "loop|ambien" --max 40
    S find "<library>" "insect creature" --measure

- Each quoted query is separate. A file's path must match every word in it.
- `--measure` gives the length, brightness and where each separate sound in
  the file starts and ends. Use those times for `start` and `length`.
- Aim for 10 options per event, kept ones included, that are clearly
  different ideas, not ten versions of one. Put your best guess first.

## 3. Write round.json and build

Work in `review/sounds/<topic>/round1/`. Check `git check-ignore review` first:
the repo is public, so options must never be committed. Never reuse or change
an earlier round's folder.

```json
{"title": "Beetle sounds, round 1",
 "intro": "One line about this round.",
 "events": [
  {"id": "beetle_windup", "name": "Beetle winding up", "note": "You have 0.6 s to dodge.", "max": 0.6,
   "options": [
    {"letter": "A", "label": "Screech and thud", "layers": [
      {"path": "<path from find>", "start": 0, "length": 0.4, "swell": 1},
      {"path": "<path from find>", "start": 0.1, "length": 0.2, "at": 0.35, "db": -3}]}]}]}
```

- Layer: `at` delays it (s), `db` changes its level, `pitch` 0.7 is lower and
  slower, `tempo` 2 is faster at the same pitch, `lowpass`
  1500 (Hz) takes the brightness off, `swell` builds up.
- Option, optional: `db` -8 plays it quieter on the page, for sounds that should
  sit under the others. The wav stays at the common level, so set the same
  volume where the game plays it. Add locked sounds to compare it with.
- Event, optional: `max` warns about longer clips; `repeat` and `every` play
  it several times, like a countdown; `preset` starts with a letter picked;
  `locked` (one option, no letter) is decided and only there to hear the set.
- Labels say what it sounds like ("Counter bell"), not the file name.

      S build "<library>" <round folder>

It makes `pick_sounds.html` with the sounds inside, and `wav/`. Every clip is
cut, faded and set to the same loudness. Fix anything it warns about. Open the
page once in the built-in browser to see that it loads, and clear any test
picks. Send the page to the user, and say you chose by name and shape only.

## 4. Read the picks and make the next round

Save the pasted text to a file exactly as sent, then:

    S next <round folder> <picks file> <new round folder>

| Pasted | Next round |
|---|---|
| `PICK B (...)` | locked |
| `KEEP A, C; REPLACE B, D` | A and C stay, marked "kept"; add new B, D |
| `REPLACE ALL` | all new |
| `-` | unchanged |
| `<event> NOTE: <text>` | the user's note, saved in the event's `notes` |

Every event has a notes box on the page, and the notes come back in the paste.
`next` prints them, and any other text the user added, without acting on them.
Follow each one in the new round: it says what to look for, or what to change
about a kept or picked sound. Say in `intro` how you used them. Then fill the
empty letters, add more up to 10, and `build`. Don't bring back a rejected sound.
If every idea for an event was rejected, change the kind of sound, or make
variations of one they already like. Repeat until all are locked.

## 5. Finish

- Build a last round with everything locked: its `wav/<event id>.wav` files
  (44.1 kHz mono) are the final sounds, and its round.json says where each
  came from.
- Before any go into the repo, read the licence in each source's bundle and
  tell the user about any that doesn't clearly allow files in a public repo.
  Sonniss 2016 to 2023 does. The first bundle and 2024 are less clear.
- Adding them to the game is separate work: plan it with `/spec` if it's 3 or
  more steps, and list the sources next to the sound files.
