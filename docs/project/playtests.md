# Playtest Notes

What playing the game has shown, and what to do about it. Add notes as they come up; move them to "Acted on" once they're dealt with (say how).

## To act on

- **Movement feels too fast.** Maybe the cart shouldn't accelerate at all: keep brake, drop accelerate, lower the cruise speed. The cruise speed has since come down (4.2 m/s, between 2.8 and 6.3); whether to drop accelerate is still open.
- **Getting slowed down barely hurts.** Ramming a bird (or a character) only cuts speed, and the cart's minimum speed hides most of that, so hits have almost no downside. Revisit whether a hit should knock the elf off the cart or stun them for a moment. Bird slowdown stays as it is until then. Partly dealt with: the thief now knocks the elf off the cart (a general cart feature, see [mechanics](../built/mechanics.md#knocked-off-the-cart)); whether rams and bird hits should do it too is still open.
- **Trees hide things ahead.** Keep trees back from where characters stand, and check the camera height.
- **On foot already covers the board quickly.** The post office to a home is a short walk, so there's little room for vehicles to be useful on a board this size. The board can't get any more zoomed out without hurting readability. Decided: one screen per level, and vehicles are about carrying more, tricky terrain and perks rather than raw speed (see the [redesign](couch-coop-redesign.md#on-foot-and-vehicles)). Still to test in play.
- **Faces are hidden under the big hats.** From the high three-quarter camera, the mushroom folk's caps from the old version cover their faces. Characters need a redesign that keeps faces visible, with lots of expression, clear emotions and dramatic movement: that's where the charm comes from.
- **The mailbox is too close to the door, and there's little reason to throw.** Walking up to the customer is so quick that the mailbox (meant to be the quick, lower-reward option) and throwing barely save anything. The delivery tiers need a time cost for handing over that doesn't depend on a big map.
- **Handing over feels good, and should score more** (soft-lock playtest, December 2026). Picking up at the pile and holding to hand over works; the moment it takes is liked. It should be the highest-scoring way to deliver.
- **The soft lock takes away control** (same playtest). It's hard to read who is aimed at what, and with 4 players it would be worse. Targets sit close together, so it often isn't locked onto what you meant and toggling between them is annoying. You end up locking onto the customer rather than throwing into the yard. The plain forward throw (when nothing is targeted) feels good. Tried aim assist off, every throw straight ahead in the walking direction: much better and more straightforward. It's now the default (L3 / L still turns the soft lock back on).
- **Mailbox, lawn and hand-over are too close together to be different choices** (aim-assist-off playtest). The yard is one step from handing it over, so throwing over the fence doesn't feel faster. The options need to be more distinct: maybe a bigger yard, or something that makes the quick way worth it.
- **Cleanups from the same playtest:** customers' caps fell off on the balloon and piled up on the ground; a throw that hit a customer counted as a doorstep delivery (it should be lawn: only walking up and holding is the doorstep); dropped and thrown packages couldn't be picked up again. All three fixed: caps stay on, a throw at a customer drops at their feet as lawn, and walking over a loose package picks it up (board packages no longer vanish).

## Acted on

- **Aiming at houses wasn't interesting;** nailing characters and dodging obstacles is the fun part. This drove the redesign to ride, dodge, bonk (see [decisions.md](decisions.md)).
- **Greybox board camera (December 2026 TV playtest):** the fixed whole-board view is now the default, with zoom-to-fit kept only as an unused toggle (see [decisions.md](decisions.md)). The rest of that playtest's notes were positive and needed no change.
