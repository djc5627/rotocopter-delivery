# Playtest Notes

What playing the game has shown, and what to do about it. Add notes as they come up; move them to "Acted on" once they're dealt with (say how).

## To act on

- **Packing playtest** (December 2026, the packing build): three things are built on `feature/packing` and still to test in play, and the fourth is still open.
  - The post office room was cramped. Built: a wider room, about 9 × 5.3 m, since replaced by the open stand (see [mechanics](../built/mechanics.md#the-post-office)).
  - Picking up from the bin behind while trying to pack. Built: a press takes what's in front first, with a marker over what it would take (see [mechanics](../built/mechanics.md#deliveries-on-the-board)).
  - Rarely able to pack ahead. Built: the next customer's order shows on the board as a grey NEXT ticket (see [mechanics](../built/mechanics.md#the-post-office)).
  - The walk from the post office to the customer is the least interesting part. A big box was the worst: too slow, and too heavy to throw ahead. Stopgap built: carrying is faster (0.75 of walk speed, half with a big box). The real fix is to be specced separately: customer waves with carried stacks next, then customers who move about (see [ideas](ideas.md)).

- **"Not mine!" isn't really tested yet** (addressed-packages playtest): the board isn't hectic enough to bring a package to the wrong house by accident, and homes are close enough that a customer never gave up mid-carry. Check whether either feels unfair once the game is busier.
- **Addressed packages, known gap:** a customer who catches throws would catch a package that isn't theirs (off for the board's customers, so only for customers set up to catch).

- **Trees hide things ahead.** Keep trees back from where characters stand, and check the camera height.
- **Faces are hidden under the big hats.** From the high three-quarter camera, the mushroom folk's caps from the old version cover their faces. Characters need a redesign that keeps faces visible, with lots of expression, clear emotions and dramatic movement: that's where the charm comes from. (Customers have worn no cap since 2026-12-21; bystanders still do, so this stays open.)

## Acted on

- **New map, order board** (`feature/new-map`, 2026-12-21): the order board stood in the middle of the map and covered what was behind it. Acted on: the orders are tickets in the top-right corner of the screen (see [decisions](decisions.md) and [mechanics](../built/mechanics.md#the-post-office)). Not yet re-checked in play.

- **Packing playtest, item icons** (the packing build, moved from "To act on"): the ordered-item icons over customers and the order board tickets were unreadable from the couch. Acted on for the icon over customers, 2026-12-21: it's now a flat 2D speech bubble over the head, in place of the 3D icon (see [mechanics](../built/mechanics.md#the-post-office)). The order board tickets are unchanged, at 2.4 times the item.

- **Day flow build, follow-up** (`feature/day-flow-and-money`, 2026-12-21): the first wave moved from 30 s to 5 s, and the day's beetles are out at "Go!" (see [decisions](decisions.md) and [mechanics](../built/mechanics.md#the-day-on-the-board)).

- **First playtest of the day flow and money build** (December 2026, `feature/day-flow-and-money`, 2026-12-20): customers waiting from the start felt odd before any resources were gathered; the item icon over each customer's head was unneeded, since the order board is the main source of who wants what; the customers' caps all looked like the red-roofed house's; the HUD felt cramped, with the top elements over the order board; throwing without the aim assist felt better. Acted on: the first wave comes 30 s in, with waves at 30, 90, 150 and 210 s; the item icon over customers is removed; caps take the home's roof colour; the "Bell" label is removed and the camera is pulled back (`zoom` 1.08) so the HUD sits over the tree line; straight throws stay (see [mechanics](../built/mechanics.md#the-day-on-the-board) and [decisions](decisions.md)). Not yet re-checked in play.

- **Addressed packages, aim assist gap** (addressed-packages playtest): the aim assist could target a house the package wasn't for. Acted on: the aim assist is removed entirely, so throws go straight ahead (`feature/day-flow-and-money`; see [mechanics](../built/mechanics.md#deliveries-on-the-board)).

- **Pests and packages, thinking out loud** (December 2026, the pests build): the beetles are a good extra layer, and a box as a weapon against them is liked. Four thoughts for later. (1) Walking a box up to the customer gives little over throwing it onto the lawn, so the hand-over could go. (2) The houses take a lot of the small screen for what they are, so fences and yards could be smaller or other shapes. (3) Packages are unlimited, so they're not interesting to keep: limited stock, or gathering. (4) Stock should never run out, since running out would be a dumb way to lose. Acted on: (3) the post office's bins on Wild hold only what elves gather (spore patch, beetle drops, fishing) and start each day empty (`feature/bag-and-stored-bins`, v0.16.0; see [mechanics](../built/mechanics.md#stored-bins)). (2) Wild's cottages are open, with no fences, gates or mailboxes, and the user liked it in play (`feature/open-cottages`, v0.17.0; see [mechanics](../built/mechanics.md#cottages)). (1) The hand-over stays, worth more than a throw (+100 against +60), by the user's choice in the open cottages spec. (4) Every source refills (the patch regrows, beetles keep coming, fishing never runs dry), so stock can run low but not out for good; how a day is won or lost is the day flow and money spec's to settle (see [roadmap](roadmap.md)).

- **Gather prototype, first playtest** (December 2026, the Wild layout on `feature/gather-prototype`, 2026-12-19): the user liked beetles dropping things and elves gathering spores, which "makes it more interesting". Two things were awkward. Acted on: the post office's bins only hold what was deposited, and start each day at 0 (stored bins), and gathered items go into a 3-slot bag per elf that walking into the post office empties (`feature/bag-and-stored-bins`; see [mechanics](../built/mechanics.md#the-bag)).

- **Bag and stored bins, readability** (December 2026, playtest of the `feature/bag-and-stored-bins` web build, 2026-12-19): the user really liked the gathering changes. Two things were hard to read. The count numbers on the bins were a good size but covered the item on the bin, and the item on the bin and the dropped items were far too small, when they should be nearly package-sized to read. Acted on: items on the bins and unpacked or dropped items show at 1.5 times their size (`ItemBin.model_scale`, `Package.unpacked_scale`), and the count sits on the front of the bin's crate instead of over the item. Not yet re-checked in play (see [mechanics](../built/mechanics.md#stored-bins)).

- **Cart playtest notes** (the solo cart game, earlier playtests): the cart felt too fast, and ramming a bird or a character barely hurt. Acted on: the street prototype (the cart, its birds and their rams) is deleted, so neither note applies to the game now (see [decisions](decisions.md)).
- **Pests playtest** (December 2026, `feature/pests`): a thrown box had no effect on a beetle, a box that landed inside one didn't bonk it, lobs sailed over its head, and a face-on lunge still knocked the pest over. Acted on: the bonk zone is a 20 m column that sits on the pest (a cached shape had left it floating, see the scene fix), so throws hit it, and an elf can't knock anything over for 1 s after its box is knocked loose (see [mechanics](../built/mechanics.md#pests)). The 1 s grace went with the walk-into knock-over on 2026-12-19 (see the whack in [mechanics](../built/mechanics.md#whacking)). Fine after a reload in the user's test, still to confirm on the TV.

- **More walking isn't more fun** (board layouts playtest): Far side and Winding mainly added walking, and the game needed more to do than carry a package to its home. Acted on: the packing loop (order, bin, table, counter, delivery) is built on Split and Open, and Far side and Winding are retired (see [mechanics](../built/mechanics.md#the-post-office) and [decisions](decisions.md)).

- **The package shelf is fine for now** (addressed-packages playtest): one long shelf holding every package shouldn't be the long-term answer. Acted on: the shelf is replaced on the board by a four-slot counter that packed boxes go onto, and boxes carry no address, so the counter doesn't hold a package for each customer (see [mechanics](../built/mechanics.md#the-post-office)).

- **Handcart playtest** (December 2026): the handcart was bulky and clunky, got stuck on things, had a bigger hitbox, and no longer fit through fence gaps. With the shelf this close and customers arriving constantly, there was no reason to stock up. What was liked was preparing and planning a route, which is still wanted (see [ideas](ideas.md)). The HUD had a second problem: the strikes covered the shelf packages. Acted on: the handcart is shelved (off the board, code kept, see [decisions](decisions.md)), and the score moved to the left under the day with the strikes smaller and centred under the bar, so the middle of the screen stays clear (see [mechanics](../built/mechanics.md#scoring)).

- **Run playtest** (December 2026, the web build on a phone, on `feature/run-days`): liked the progression between days, it feels a natural part of the game. Three things, all still to test in play.
  - Follow-up, after trying the three changes below: the skip button works well, the pacing feels good, and packages rarely get behind the shelf now (other stuck spots wait for the map revamp). The sunrise should be over as soon as the 3, 2, 1 ends, with sunset as it is. The sun now goes to plain daylight when the countdown ends, easing over a few seconds (see [mechanics](../built/mechanics.md#the-day-on-the-board)).
  - Skipping days to playtest was hard on a phone. A phone now has a hold button in the top-right corner that skips the day, as the keyboard skip does (see [mechanics](../built/mechanics.md#phone-controls-on-the-board)).
  - The move from sunrise to midday was jarring. The sun follows customers served, so on Monday one delivery (an eleventh of the day) carried the whole 10% sunrise to midday in under a second. Sunrise and sunset are now 16% of the day each, and the sun eases over 3 s instead of 0.8 s (see [mechanics](../built/mechanics.md#the-day-on-the-board)).
  - A package thrown behind the shelf was lost at once: the post office, the shelf and Home3's fence wall off that corner, so no elf can reach it. An invisible wall now fills the corner, so a package stops above it instead of out of reach (see [mechanics](../built/mechanics.md#the-greybox-board-main-scene)).

- **Second web playtest** (December 2026, the web build on a phone in landscape, on `feature/day-loop`): liked the results fit on a phone, the thief lurking at the shelf, and the tint. Three things were off, and the changes are still to test in play.
  - Sunrise and sunset were too dark and lasted too long. The time-of-day tint is now a light overlay blended over the picture, not a multiply, so the ends of the day lift rather than darken. Sunrise and sunset now take only the first and last 10% of the day, and the rest is bright daylight with the sun high (see [mechanics](../built/mechanics.md#the-day-on-the-board)).
  - There were no touch controls on the board. A phone now gets a floating joystick on the left half and the whole right half as a hold-to-act button for player 1 (see [mechanics](../built/mechanics.md#phone-controls-on-the-board)).

- **Web and phone playtest** (December 2026, the web build on a phone in landscape, on `feature/day-loop`): four things, all still to test in play.
  - The results screen was still cut off on the phone in landscape. It's now centred on the screen by hand, not in a container that could push it off, and it still scales to fit (see [mechanics](../built/mechanics.md#the-day-on-the-board)).
  - The sun didn't show on the web build, which has no shadows. The time of day is now also a warm colour grade over the whole picture, from sunrise to sunset.
  - The thief gave up too easily when its package was taken. With nothing to steal it now lurks by the post office shelf for up to 15 s, and goes for anything that becomes stealable, before it leaves ("Drat!").
  - Bonking a thief should be worth more. A thrown package that knocks a thief over is now "Nice shot!", +60, against +20 for a shove.

- **The day loop** (first playtest, December 2026, one player): liked. The day bar reads well and gives a sense of progress, the customers' pace feels natural, and the peak is a good challenge for one player. Not yet tried with two players. Three follow-ups were built on `feature/day-loop` (see [specs/day_follow_ups.md](specs/day_follow_ups.md)):
  - The results screen was cut off at the bottom in a short window. It now scales down to fit.
  - A thief sometimes came out of the trees right next to an elf and was knocked down at once. It now comes in by a way with no elf nearby, after a short "!" warning where it will come out.
  - The day had no sense of time passing apart from the bar. The sun now moves from sunrise to sunset over the day.
  All three are still to test in play.

- **Only one role on the board** (v0.6.0 playtest; addressed packages didn't change it): everyone did the same job. Built a board thief on `feature/board-thief` that sneaks in to steal a package, so one player has a reason to stay near the post office and fight it off while the other delivers. Still to test in play, and whether the work is divided now is open.

- **Packages addressed to specific customers** (same playtest): built on `feature/addressed-packages`. Each package is for one customer, tinted that home's roof colour, and waits on a shelf at the post office. Handing it to the wrong house gets "Not mine!" and costs time, not points. Playtested and liked: it gives guidance and makes you think on your feet.
- **Packages were hard to read and keep track of** (addressed-packages playtest): they're now 1.5 times bigger, which made it clearer which house one is for and whether you're holding one.
- **Patience meter** (same playtest): it stays. Without it there isn't enough pressure to deliver.

- **Handing over should score more** (soft-lock playtest): hand-over now scores 100, tied with the doorstep as the top delivery, and the hand-over is a 2.5 s hold.
- **The soft lock takes away control** (same playtest): aim assist is off by default (L / L3 turns it on), so throws go straight ahead.
- **The mailbox is too close to the door, and the tiers need a time cost:** handing over is now a 2.5 s hold, and mailbox posting a 1 s walk-up hold at the gate. Still to test in play.
- **Mailbox, lawn and hand-over too close together** (aim-assist-off playtest): board yards are 4 m deep, and the scores separate the three (mailbox 60, lawn 30, hand-over 100). Still to test in play.
- **The mailbox throw was too easy, so nobody threw on the lawn** (deeper-yards playtest): posting is a 1 s hold at the gate, and throws into the mailbox count as lawn. A perk to throw into the mailbox is in [ideas](ideas.md). Still to test in play.
- **Cleanups from the same playtest:** fixed earlier. Caps stay on, a throw at a customer drops at their feet as lawn, and walking over a loose package picks it up.
- **Text was too big** (same playtest): the settings label is small and faint in the top-left, popups and shouts are smaller, and the points sit under the word, bigger and gold (red when lost).
- **The package icon over customers covered the patience ring** (same playtest): board customers show no icon.
- **Aiming at houses wasn't interesting;** nailing characters and dodging obstacles is the fun part. This drove the redesign to ride, dodge, bonk (see [decisions.md](decisions.md)).
- **On foot already covers the board quickly** (Steam Deck playtest, December 2026): elves walk 25% slower (3 m/s, half that while carrying). The Steam Deck playtest said the move speed "feels way better". Vehicles are about carrying more, tricky terrain and perks rather than raw speed (see [gameplay.md](../design/gameplay.md#on-foot-and-vehicles)), which is still to test in play.
- **Board thief** (Steam Deck playtest, December 2026): positive, kept as is.
- **Greybox board camera (December 2026 TV playtest):** the fixed whole-board view is now the default, with zoom-to-fit kept only as an unused toggle (see [decisions.md](decisions.md)). The rest of that playtest's notes were positive and needed no change.
