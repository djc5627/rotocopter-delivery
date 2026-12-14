# Vision

> **Written before the couch co-op pivot.** This describes the earlier solo cart game. For the current direction, see the [couch co-op redesign](../project/couch-coop-redesign.md); for how the game works today, see [mechanics](../built/mechanics.md). To be rewritten once the redesign settles.

## In one sentence

*Paperboy 64* meets a short, punchy roguelike: ride, dodge obstacles and bonk the locals with packages, set in a goofy forest with something quietly wrong at its heart.

## Inspirations

- **Paperboy 64:** nailing characters with the papers and dodging obstacles (the parts that were most fun), plus the near-rails riding, both sides of the road, goofy tone and 3D camera angle. Aiming at houses was the least interesting part, so it's dropped.
- **Hades / Slay the Spire:** in-run choices that snowball, plus meta-progression that keeps runs meaningful.
- **The Binding of Isaac / Enter the Gungeon:** a "surface" final boss first, with a true ending unlocked through cross-run progression.
- **The developer's earlier endless runner:** same world, art style, and a similar behind-the-character forest corridor.

## Tone: goofy with an eerie edge

- On the surface: bright colors, silly characters, comic crashes, cheerful courier company.
- **Cheeky, not cruel:** bonking the locals is Paperboy-style mischief. Ragdolls tumble, everyone gets up and shakes a fist.
- Underneath: grinning creatures that stare too long, packages nobody can explain, elves who get "reassigned" and never come back.
- The eerie side grows gradually as the player progresses, rather than appearing all at once.

## Art direction

- Flat-shaded, low-poly, bright and saturated (green faceted pines with red trunks, soft green ground, pastel sky).
- **Signature look:** drawn 2D faces on smooth 3D bodies. The contrast is funny and a little unsettling, so it should be used across the cast.
- Distance fog fades the end of the path, which also hides where route chunks load in.
- Keep materials simple so a solo developer can produce content quickly.

## Design pillars (detail)

1. **Speed with control.** Constant forward momentum, but steering is responsive and collisions are fair: the player's hitbox is slightly smaller than the model, pickups slightly larger.
2. **Every throw is a choice, every hit is a punchline.** Aiming is precise enough to allow choices but forgiving enough that it's never where the challenge comes from. The fun is deciding where the next package goes: which customer, which troublemaker, which bystander just for laughs. Packages are limited, so every bonk competes with a delivery. Every hit gets a funny ragdoll reaction.
3. **Forgiving moments, punishing patterns.** Crashes are short and funny. Losing a run should feel like "I got sloppy Thursday and Friday," never "a log ruined Monday."
4. **Dream, progression and mystery are one thing.** The copter is the elf's dream, the meta-progression goal, and the only way to reach the story's answer.
