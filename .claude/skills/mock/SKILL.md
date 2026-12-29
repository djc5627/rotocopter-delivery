---
name: mock
description: Build a page of mocks the user can look at and play with before anything is built in the game - options side by side as pictures from the game's camera, a playable version of a mechanic with sliders to tune it, and a button that copies their choices back. Use when a choice depends on how something looks (a layout, a bubble, a HUD) or how a timing feels, in a spec's design questions or for a change with no spec.
argument-hint: "[what to decide]"
---

# Mock it before building it

The user decides much better from something they can see or try than from a
description. A mock costs far less than building the wrong thing.

**Mock:** where things stand on the map, how a bubble, ticket or HUD looks,
how a timing or a press feels, numbers worth trying by hand.

**Don't mock:** plain yes or no rules, anything with one sensible answer, and
what only the real game can show (fights, physics, how a whole day flows).
For numbers like day flow, write a small simulation and give the result.

## 1. Agree what it decides

List each choice the page has to settle, with two to four real options. If one
of them is "as it is today", show that too.

## 2. Take the pictures

- Use the real game and its own camera. Run the board in a separate Godot
  window with a script and temporary scenes in the scratchpad. Change nothing
  in the project: `git status` should be the same afterwards.
- Draw what doesn't exist yet over those pictures, with the game's own
  colours and sizes, read from the code.
- Show a busy moment, the worst case for room, and the real size on screen
  (the game's base size is 1152 x 648), not only a close-up.

## 3. Make the page

Work in `review/mocks/<feature>/` (gitignored: the pictures make it several
MB). Copy [page.html](page.html), change the parts marked EDIT, and remove
what you don't need. Put the pictures in `pictures/`, then:

    uv run .claude/skills/mock/mock.py <folder>/page.html <folder>/pictures <folder>/<name>.html

- One page for everything to decide now. The recommended option comes first
  and is marked, with one line on what each option is good at and costs.
- A mechanic is played with the game's own controls (Space and a controller),
  has a slider for each number worth tuning, starts at your suggested values,
  and shows live what they mean in play ("logs in a minute").
- Keep the copy button and the notes box: the pasted text is how the choices
  come back.

## 4. Check it before the user sees it

- **Play it by script.** The rules live in `Sim`, apart from the drawing, so
  `check()` can play every way someone might, including the ways that cheat
  (mashing, pressing early and then again). The first axe mock let mashing be
  as fast as good timing, which would have made the numbers worthless.
- **Colours and shapes:** does anything new look like something that already
  has a meaning? A gold ring for a special customer looked like the yellow
  patience timer.
- Can everyone and everything be told apart from the camera? People standing
  in a line away from it hid each other.
- Open it in the built-in browser, try each button and slider, and look at
  the console for errors.

## 5. Use the answer

- Send the page, and say what to decide on it. Ask the choices with
  AskUserQuestion too, so they can be answered from a phone.
- If an answer changes the options, change the page and send it again.
- The chosen values go in the spec as the defaults, marked as the user's. Save
  a still of each chosen look (JPEG, under about 200 KB) in
  `docs/project/specs/<feature>/`, so whoever builds it can see it, and the
  pictures of the real thing can be compared with it.
- With no spec, put the choice in `docs/project/decisions.md`.
