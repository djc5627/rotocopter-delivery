# Decisions and Open Questions

## Decision log

| Decision | Why |
|---|---|
| Godot 4, 3D, low-poly | Solo-friendly; matches the existing art and the N64 inspiration |
| ~20-minute runs of about 4 routes of ~5 minutes, ending on a Sunday finale | Short and punchy; 5-minute routes leave room for action clusters and breathers. Replaces 7 routes of 2.5 minutes |
| Hybrid corridor movement | Full rails feel restrictive; free roam makes deliveries trivial and breaks pacing |
| Time pressure is the main limiter | Keeps free steering fun while making backtracking a gamble |
| Ride, dodge, bonk: customers are characters you deliver to by hitting them with the package; homes are backdrop | Playtesting showed aiming at houses and mailboxes was dull; nailing characters and dodging obstacles was the best part of *Paperboy 64* |
| Forgiving aim; the challenge is choosing | Precise aiming made throwing frustrating and complicated. "Where should the next package go?" is more fun than "how do I land it exactly there?" |
| Keep charge-and-release aiming for now; target locking is the fallback | It's already built; test it against moving targets before replacing it |
| Cheeky tone with ragdoll physics | Unpredictable tumbles are funnier than canned reactions, and mischief stays playful |
| Mailboxes stay as a low-value fallback | A customer who isn't outside can still get a package; reuses the mailbox targets already built |
| Mischief on the side (bystanders score points) | A dash of Paperboy-style naughtiness without turning it into a pure score attack |
| Ramming a waiting customer with the cart scores mischief like a bystander, and they stay undelivered | Knocking anyone over is mischief; the cost is a customer still waiting, who may be missed at the bell |
| Hit tiers + limited packages | Rewards clean hits, and makes every bonk a choice between delivery, defence and mischief |
| Three pressures: time, packages, customers | Simple, readable, and gives perks clear jobs (ease one, trade one for another) |
| Start with basic pressure rules only | Win-backs, warnings etc. wait until playtesting shows a need |
| The route loops until the bell; customers are only missed if still waiting when it rings | A timer is the pressure, not reaching an end. Each lap is another chance at a customer you rode past, so a miss isn't final |
| No health bar; short comic crashes | One mistake should cost a little; only repeated mistakes end a run |
| Reactive troublemakers; fight back with packages | Static "trip on a log" hazards aren't fun; using packages as ammo ties combat to supply. Bonks can set off chain reactions that change the road |
| Two currencies (tips / long-term) | Keeps in-run and permanent power clearly separate |
| Long-term upgrades mostly unlocks and sidegrades | Prevents runs from becoming trivial over time |
| Elf courier instead of a paperboy | Funkier, weirder; reuses an existing character and world |
| Copter built part by part | Makes the dream the backbone of long-term progression |
| The Hollow Post; nobody knows where packages come from | Cheery surface, unsettling undertone |
| The Old Clock: a corrupted guardian, to be cured | The story heals something good rather than destroying a villain |
| Finale is a delivery, not a fight | Uses the skills practiced all game |
| Postmaster as the first-ending boss | Puts a face on the Hollow Post to unmask |
| First ending + true ending (all Drifters + all parts) | Cross-run goal, like Binding of Isaac / Enter the Gungeon |
| Generate the neighborhood once per run, change it each route | Customers persist all run; the newspaper can forecast honestly |
| Hub in version 2 as bare basics | Tests the full loop early without spending time on art |
| Docs as Markdown in `docs/` with Mermaid: `design/` for intent, `project/` for the living roadmap, decisions, playtests and ideas, `built/` for how the game works today | Lives with the project, version-controlled, easy to update; intent and current numbers don't get mixed up |
| Customers aren't knocked back; a balloon carries them off | A delivery reads differently from a bonk at a glance, and the balloon ties every delivery to the "reassigned" mystery |
| Steam Deck testing uses a self-updating launcher script and a rolling GitHub pre-release, not Steamworks, itch.io/butler or the web build | Steamworks costs the $100 Steam Direct fee and paperwork (revisit when shipping on Steam). The itch app is awkward on the Deck. The web build uses a different renderer, so it isn't representative of feel |
| `deck-latest` holds the most recent Linux build from any branch (main pushes and manual Linux builds), not only main | Lets feature branches be tried on the Deck before merging. Trade-off: a branch build replaces main's until the next main push. The in-game version stamp shows which build is running |
| Mushroom birds' first version only wanders across the road and stops to stare at the cart; flying alongside and dive-bombing come later | Smallest version that is a moving obstacle and throw blocker; the spec puts the other bird behaviours out of scope |
| Bonking a mushroom bird with a package scores a little mischief (5), like other knock-overs, and it's gone for the lap | Knock-overs are mischief; birds come back each lap, as bundles do |
| Ramming a mushroom bird with the cart costs more speed than ramming a character, and scores no mischief | A bird is something to dodge, not something to farm for points |
| Ramming a mushroom bird gets a camera kick and a spore puff, with no freeze-frame | It's a setback, not a score, so it reads as a stumble rather than a hit |
| The mushroom bird is redesigned bigger and chubbier, its cap about as wide as a character's mushroom hat | Redesigned after playtesting |
| The camera is centred, closer and narrower (6 m back, 4 m up, 50-58 degree FOV), with the over-the-shoulder prototype set aside | Retuned from playtesting the over-the-shoulder prototype; a shoulder_offset setting is kept, at 0 |
| Getting knocked off the cart is a general cart feature (`CartController.knock_off(from)`), not thief-specific: the elf tumbles onto the road, the cart brakes to a stop, the elf hops back on after `knock_off_time` and the cart resumes at min speed; steering and throwing are blocked meanwhile | Lets other troublemakers use it later; answers the playtest question of whether a hit should knock the elf off, without a stun |
| The thief, after grabbing a package, flees diagonally forward (`flee_angle` 25 degrees off the road's forward, left or right) at `flee_speed` 3.0 for `flee_time` 5 s, so the player can catch up and bonk it | The cart steers faster than the thief runs, so after being knocked off the player can catch up and bonk it beside and ahead of the cart |
| When a bonked thief drops the stolen package, it lands in the cart's lane (projected onto the road's right axis) so it can be picked back up | A thief bonked out past the verge still drops it where the cart can reach it |
| Bonking a thief refunds a package and gives mischief (`mischief_per_thief` 5); the package that hit it is marked spent so it isn't picked up twice | Stealing costs a package, so bonking the thief gets it back |
| Bumps (rams etc.) never raise the cart's speed (`_slow_by`) | A bump on a stopped cart, such as one knocked off, shouldn't speed it up |
| The thief was scaled up after playtest to about mushroom-folk height (~1.8 m), with a grab reach of 1.3 m | Set after playtesting; the thief should be about as tall as a mushroom folk |
| The fixed whole-board camera is the default; zoom-to-fit stays as an unused toggle on the same keys for now, and may be disabled or removed later | Playtested on the TV: the whole board reads well, and zoom-to-fit felt odd and hid the rest of the board, especially with more than 2 players |
| One screen per level, always: no panning, scrolling or split screen | Keeps the game simple and constrained; players are free to split up. Redesign doc, "Decisions so far" |
| Vehicles are about carrying more, tricky terrain and perks, with only a little extra speed; better vehicles unlock new neighbourhoods, not a bigger map | Walking already crosses a board quickly, and the board can't grow without shrinking everything on the TV |
| The greybox board is the main scene on `main`; the test ride stays in the project but isn't the main scene | The board is the first test of the couch co-op redesign |
| The soft lock (aim assist) is built but off by default; L or L3 turns it on, and with it off every throw goes straight ahead. No plan to bring it back; only the toggle stays for now | Playtest: the lock was hard to read, took control away and locked onto customers rather than the yard; straight-ahead throws felt much better |
| Deliveries score one shared team score by tier: hand-over 100, doorstep 100, mailbox 60, lawn 30, window −20, bonk 0; the score never goes below 0 | Playtest: handing over should be the highest-scoring delivery (tied with doorstep); mailbox is a longer hold and lawn the quick throw |
| Each board result pops up its word with its points underneath, bigger and gold (red when lost) | Playtest: the points say how you did, so they should stand out more than the word |
| Customers have a 40 s patience ring (yellow under half, red under a quarter); it pauses during a hand-over, and at zero they give up and count as missed | Gives the board a pressure without a shift timer; a hand-over in progress shouldn't run the customer out of time |
| Hand-over is a 2.5 s hold, and the customer turns to face and bobs to greet the elf | Playtest: the hand-over moment was liked; the slower hold and the greeting make it read as a hand-over |
| Board customers show no package icon over their head (the patience ring already says they're waiting) | Playtest: the icon covered the ring |
| Mailbox delivery is a 1 s walk-up hold at the gate, and throws into a mailbox count as lawn | Playtest: mailbox throws were so easy nobody threw on the lawn. A perk to throw into the mailbox is parked in ideas |
| Board yards are 4 m deep, and the board is re-laid out around them | Playtest: lawn and hand-over were too close to be different choices; a bigger yard separates them |
| 4x MSAA is on | Playtest: the game looked low-res and jagged |
| The camera label in the top-left is small and faint | Playtest: the label covered the score |
| Board packages are addressed to one customer's home and tinted its roof colour; a delivery at the wrong house scores nothing ("Not mine!", the package stays loose), so a mistake costs time, not points | Adds planning (which package goes to whom) without making a wrong guess cost points. Spec: addressed packages |
| A package shelf by the post office replaces the pile: one package per spawned customer, queued when the shelf is full; taken with the action button only, not by walking past | Gives the post office its own job, and makes every package someone's. Spec: addressed packages *Superseded by the packing rows below: the counter replaces the shelf on the board.* |
| A customer who gives up makes their package vanish wherever it is (shelf, hands or ground) | A package shouldn't stay in play once the customer it was for has gone. Spec: addressed packages *Superseded for boxes by the packing rows below: a box stays for the next customer who wants that item.* |
| Five bold roof colours (red, yellow, green, purple, teal), none an elf colour; the post office roof is slate grey | The roof colour is the address, so the colours must read apart from each other and from the elves. Home4's orange roof changed. Spec: addressed packages |
| Patience stays on for now, with its toggle (P / D-pad up) kept | Playtest: even with addressed packages, there isn't enough pressure to deliver without it |
| Packages are 1.5 times bigger (0.6 x 0.42 x 0.48 m) | Playtest: the small ones were hard to keep track of; bigger ones show which house they're for and whether you're holding one |
| The board thief comes one at a time, from one of four points at the board's edge: first after 20 s, then 20 s after the last one is gone. It waits if there's nothing to steal | Spec: board thief. *Superseded by the raider row below: two ways in, on the post office's side.* |
| The board thief targets the nearest shelf package, or one lying loose on the ground for at least 1 s, inside the steal area; never one in an elf's arms, in the air, or claimed by a customer | Spec: board thief *Superseded by the packing rows below: the thief steals from the counter, and an unaddressed box costs no customer.* |
| The board thief is stopped by an empty-handed shove (action button within 1.5 m, before taking from the shelf) or a thrown package (also point blank); guarding doesn't scare it | Spec: board thief |
| If the board thief gets away, that customer gives up at once and counts as missed, even with patience off. Chosen over a replacement package after about 12 s, so defending matters | Spec: board thief. Open: check it's not too harsh for a casual player |
| Knocking the board thief over scores "Gotcha!" +20; getting away with a package scores "Stolen!" 0, in red | Spec: board thief. The price of getting away is the lost customer, not points |
| The board thief gives one player a reason to stay near the post office while the other delivers | Playtest: only one role on the board, the work wasn't divided up. Still to test in play |
| Elves walk 25% slower (3 m/s, from 4), and at half speed while carrying (from 85%) | Makes the board feel bigger. A chase after the board thief is a choice: the carrier drops the package to run after it. Leaves room for carrying upgrades and the handcart. Steam Deck playtest (December 2026): the move speed "feels way better" |
| Pivot to couch co-op: a compact one-screen neighbourhood with free movement, not a road; 1–4 players on one shared screen, *PlateUp!*-style | Playing showed the forced lane, pace and aiming were restrictive and hard; the goal is a game to play on the TV with a casual player. Was the couch co-op redesign doc, now in `docs/design/` |
| Everyone has the same verbs; no classes or fixed roles | Players choose what to work on and switch freely; a casual player settles into whatever feels comfortable |
| One shared package supply at the post office | Fits the same verbs for everyone and makes loading and passing matter |
| Players are on foot by default; vehicles are shared world objects. Meta unlocks a vehicle as an option, and the run decides whether to buy it | Upgrades have more impact, walking is a fallback, and both layers of progression get a say |
| Losing: 3 strikes per day (a customer lost), reset each morning; the third in a day ends the run | Gentler for casual players than one failure ending the run |
| Many short days per run, each starting with an untimed morning prep | Easy to start and stop on the couch, and a calm moment to set up |
| Controls: a stick and one action button that does what fits where you are (take, hand over, post, shove, throw); a second button only if a job needs one | The board works with one button, and fewer buttons suit casual players. Replaces the plan of separate grab and throw buttons |
| Build the co-op game alongside the old one, reusing characters, packages and scoring, and retire the road, chunks and cart once replaced | The old game keeps working until the new one proves itself |
| The design docs in `docs/design/` describe the co-op game; the redesign doc and the old routes doc are archived in `docs/archive/` | The redesign settled enough after the thief and slower-movement playtests |
| The morning prep is a 3-2-1 countdown until there's something to prepare (the handcart) | Nothing to load up yet, so an untimed prep would just be waiting. Spec: day loop. Superseded in part: the handcart it named is shelved, so what there is to prepare is open (see [ideas](ideas.md), "A reason to prep and plan") |
| A day is a fixed 14 customers in phases: 3 one at a time, 8 up to 3 at once, 3 up to 2 at once | A trickle, a busy peak, then the last few. Spec: day loop |
| A day ends on the bell once the last customer is served or gone, or at once on the third strike | Spec: day loop |
| A day bar, not a timer or "N to go" text, shows how much of the day is left | Spec: day loop |
| Results show a best score, saved on the device | Spec: day loop |
| Play again keeps each elf's controller | No one has to press A to join again. Spec: day loop |
| Customers still waiting at the third strike stay on their doorsteps | Spec: day loop |
| The sun follows the day's progress, not a clock, eased so it never jumps, and stops short of night | Shows the day passing without a clock; never dark, so the board stays readable on a TV. Spec: day follow-ups |
| A thief picks at random among the ways in with no elf within 4 m of the gate, else the farthest one, rather than always the farthest | Always the farthest would be a safe spot players could learn. Spec: day follow-ups. *Superseded by the raider row below: it always takes the gate farthest from its nearest elf.* |
| A short "!" warning at the gate before a thief comes out | A thief appearing next to an elf is a fair reaction moment, not a surprise knockdown. Spec: day follow-ups |
| The time of day is carried by a colour grade over the whole picture, not only the light | The web build has no shadows, so the light alone didn't show the sun moving. Spec: day follow-ups |
| A thief with nothing to steal lurks by the shelf for up to 15 s before it leaves, instead of leaving at once | Keeps the guard role alive: an elf can wait by the shelf and catch it. Spec: day follow-ups *Superseded by the packing rows below: it lurks by the counter.* |
| A thrown package that knocks a thief over scores 3 times a shove (60 against 20) | Rewards the harder skill of throwing at a moving thief. Spec: day follow-ups |
| The time-of-day tint is a light overlay blended over the picture, not a multiply, so the ends of the day don't get darker | Dark sunrise and sunset were too dark to read on a phone, and the picture shouldn't darken overall. Spec: day follow-ups (round 3) |
| Sunrise and sunset take only the first and last 10% of the day, so most of the day is daylight | The second web playtest found them too dark and too long. Spec: day follow-ups (round 3) |
| Phone controls on the board: a floating joystick on the left half and the whole right half as the action button (held, for hand-overs), driving player 1 only | Holding the action half covers hand-overs and mailbox posts, which need the button held down. Spec: day follow-ups (round 3) |
| A run is five days, Monday to Friday, with no Sunday finale for now | User's call, 2026-12-15. Spec: run days |
| Between days there's only the results screen and "Start <next day>"; no perk or equipment choices yet | Spec: run days |
| The best kept is the best run total, saved to `user://board_best.cfg` (key `best_run`) only when a run ends | Spec: run days |
| Each day's numbers come from its DayPlan in `data/run/greybox_week.tres`, as starting values to tune in play | Spec: run days |
| The debug skip (F2, or L3 + R3 on a controller; `?day=N` on the web) is on in every build during playtesting, and is turned off before a public release | Spec: run days |
| Losing on a late day throws the run away; long-term progression is meant to soften that later | Spec: run days. Open: whether it's too harsh for a casual player |
| Packages are kept out of unreachable spots by invisible walls for now; a general safety net waits for the level revamp | User's call, 2026-12-15. Superseded by the kiosk and lost-packages rows below |
| The sunrise is shown in the countdown and is over as the day starts; the sun stays in daylight until progress catches up, and sunset is unchanged | Run playtest follow-up: the warm morning lasting through the first deliveries felt slow. User's call, 2026-12-15 |
| The handcart is grabbed empty-handed, pushed by one elf (slower walk and turn while pushing) and parked; while pushing, a press only parks | Spec: handcart. *Superseded by the shelving row below.* |
| Packages sit in the cart's four corner slots. They go in by a press near a free slot or by a throw into the cart (a throw landing within 1 m of the bed centre is aimed at it), and come out like the shelf: the elf takes the nearest package | Spec: handcart. Each package has its own spot, so taking one out works like the shelf. *Superseded by the shelving row below.* |
| The thief steals from a parked cart, not a pushed one | Spec: handcart. *Superseded by the shelving row below.* |
| The cart's catch zone is on its own physics layer 9, "cart_catch", added to the package and landing-marker masks | Lobs clear the mailbox "targets" layer, so the zone couldn't share it, and unassisted throws passed through the cart. *Superseded by the shelving row below.* |
| The post office becomes a small kiosk on the board's back edge, with the shelf as its counter; the invisible wall behind the shelf is removed, and the thief's steal area on the board widens to z -7.5 so the counter and cart stay stealable | Spec: handcart (kiosk board). The kiosk stays; the cart part is superseded by the shelving row below. Replaces the invisible-wall row above. Walls are no longer the fix for stuck spots *Superseded by the post office room row below: the kiosk is gone.* |
| The kiosk's mailbox post moves beside it, so it doesn't block the counter | Spec: handcart (kiosk board) |
| A loose package above 1 m or off the board for 3 s vanishes, and its order goes back on the shelf if its customer still waits | Safety net instead of walls. Spec: handcart (lost packages). Replaces the invisible-wall row above *Superseded by the packing rows below: a box goes back on the counter, and an unpacked item vanishes.* |
| The handcart is shelved: off the board, with its code, scene and tests kept so it can come back as one node | Playtest (December 2026): bulky and clunky, gets stuck on things, a bigger hitbox, no longer fits through fence gaps. With the shelf this close and customers arriving constantly, there's no reason to stock up. What was liked, preparing and planning a route, is still wanted, but it needs a reason to prep first (see [ideas](ideas.md)). Supersedes the handcart rows above |
| The score sits under the day on the board, right-aligned to the bar's left end, and the strikes are 36 px (from 48) centred right under the bar, so the middle of the screen stays clear | Playtest (December 2026): the strikes covered the shelf packages in the middle of the screen. Spec: none, HUD change |
| Layouts are separate scenes (BoardLayout) loaded into a shared board by a LayoutLoader; hold N or D-pad right for 1 s to switch, which starts a new run | Each layout is cheap to build and swap by dragging kit pieces in the editor. N and D-pad right because L and D-pad up were taken; the hold stops couch accidents. Spec: board layouts |
| The board stays 24 × 18 m, on one screen, with the camera fixed; longer trips come from layouts and obstacles, not a bigger board | Busier, not bigger (see [gameplay](../design/gameplay.md#the-neighbourhood)), so the camera never has to zoom out. Spec: board layouts |
| Each layout starts with a calmer week (peak waiting −1, patience +10 s, thief +5 s), as a starting value to playtest; patience is the same for every home | The open board made a day busy only by adding customers fast. Patience by distance is parked in [ideas](ideas.md). Spec: board layouts *Its patience (+10 s) is superseded by the patience row below.* |
| Hedges and fence runs are on the fences layer only: elves are blocked, the thief hops them, and packages fly over them | Hedges are for throw-over shortcuts. Packages don't collide with the fences layer, so none get stuck on top. Spec: board layouts |
| The creek pushes elves and the thief at its push speed (the strongest piece only, never summed), carries loose packages, and a drain piece returns packages leaving the board; a bridge stops the push for walkers | Water that moves things makes routes matter. Spec: board layouts (creek) |
| Each layout keeps its own best run; Open keeps the old `best_run` key | Layouts differ in length, so one best would mix them up, and today's best carries over. Spec: board layouts |
| Split is the default layout, first in the list; Far side and Winding stay in the switching cycle for testing | Playtest: Split (the creek) was the one liked most. Far side and Winding mostly added walking, which made the core loop's thinness obvious and felt frustrating rather than adding choices *Superseded by the packing rows below: Far side and Winding are retired.* |
| Walk distances on F3 use Dijkstra on a 0.25 m grid, with diagonal steps | Diagonals cost √2, so diagonal walks aren't undercounted, and paths don't squeeze between two walls that meet at a corner. Spec: board layouts (walk distances) |
| A packing loop at the post office: each customer orders one of three items (lamp, spore jar, fishbowl), shown over their head. Elves take the item from its bin, pack it at a table by holding action (1.5 s, and each extra elf holding adds the same rate), and the box goes to a four-slot counter at the post office's open front. Boxes carry no address: any customer who ordered that item takes it | The board-layouts playtest showed more walking isn't more fun. This adds an order, prep and serve loop (*PlateUp!* style). Spec: packing |
| Big boxes (the fishbowl): carried at 0.3 of walk speed, soft lock only within 4 m, lobbed 1 m (also with the soft lock off), and no mailbox | Part of the packing loop: the one item that's slow to move and short to throw. Spec: packing |
| A stolen box loses no customer, only the work of packing it again. An unpacked item that's lost or drained just vanishes | Bins are infinite, so losing an unpacked item costs nothing; a stolen box's cost is repacking it. Spec: packing |
| The post office is one reusable room (`entities/post_office/post_office.tscn`): roofless and three-walled, 7 m wide by 4 m deep with 0.8 m walls, open at the front. It's 7 m wide, not 6, so the 4.2 m counter leaves about 1.25 m of walk gap at each side. *Superseded by the wider room row below.* | One scene gives every layout the same room. Spec: packing |
| Homes on Split and Open are cottages (1.6 × 1.5 m, with a tall roof) | Frees board space for the post office room. Spec: packing |
| Far side and Winding are retired. Split (the default) and Open remain. `PackageShelf` stays in the code for the shelved handcart and its tests, but no map uses it | Playtest: more walking isn't more fun (see the layouts row above). Spec: packing |
| Patience is 15 s longer each day on Split and Open, as a starting value: 70, 65, 63, 61 and 59 s | Starting value to tune in play. Spec: packing |
| Each layout sets what its customers order (`BoardLayout.items`), and the LayoutLoader applies it to the spawners | Each layout has its own items list. Spec: packing |
| Ordered-item icons are about 3 times bigger: 4.8 times the item over each customer (from 1.6), standing on a wider patience ring, and order tickets 2.4 times the item on 1.2 × 1.4 m panels | Couch readability. Playtest (packing build): the icons were unreadable. User's call, 2026-12-16 |
| The post office room is wider: 9 × 5.3 m (from 7 × 4), with about 1.5 m between bins, table and counter, and about 2.25 m of walk gap at each side of the counter | Playtest (packing build): the room was cramped. User's call, 2026-12-16 |
| A press picks what's in front first: anything in a 120-degree cone ahead (`facing_cone_degrees`) beats anything behind or to the side, nearest first within each. A marker in the elf's colour shows what a press would take | Playtest (packing build): picking up from the bin behind while trying to pack. User's call, 2026-12-16 |
| The next customer's order is picked ahead (`order_preview`, 1) and shown on the order board as a grey NEXT ticket after the waiting ones, so elves can pack ahead | Playtest (packing build): rarely able to pack ahead. User's call, 2026-12-16 |
| Start on a controller (and Escape on the keyboard) pauses the board, with a big "Paused" screen | Couch play needs a pause. User's call, 2026-12-16 |
| Carrying walks at 0.75 of walk speed (from half), and a big box at half (from 0.3) | Playtest (packing build): the walk to the customer was tedious, and a big box couldn't even be thrown ahead to go faster. A stopgap until the walk gets a real fix (waves and stacks are next). User tested it, 2026-12-17 |
| The item over a customer's head is 3 times its size and the patience ring 0.6 m in radius | User's own tuning in play, from the first try's 4.8 and 0.9, 2026-12-17 |
| Pests (dark beetles) go after packages, never elves: no health and no dying. A pest eats a loose box on the spot under a health bar that drains over 6 s, instead of carrying it off. A shove, a thrown box or an auto-bump knocks it off, and the box's health resets to full (for now). An eaten box is gone; an addressed one costs its customer | Spec: pests and the raider. Troublemakers go for the packages, not the players (cast.md) |
| Pests always come back after being knocked over, and stay out all day (no respawn) | Spec: pests and the raider |
| Carrier defence is auto-bump by facing: an elf facing a pest with its bump ready (2 s cooldown) always wins. Only a pest's telegraphed lunge (0.6 s wind-up: shake and eye flash) can knock a box loose, and the box lands about 1.5 m from the elf along the lunge, not from the pest | Spec: pests and the raider. The elf doesn't walk straight back over its own box |
| Safe zones are the post office room and every fenced yard. Pests never step into one (0.3 m margin), lose track of a target that goes in, and slide along its edge rather than stalling | Spec: pests and the raider |
| Loose boxes are bait: they score 2 m closer than carriers, so dropping a box draws pests | Spec: pests and the raider |
| Dark colours are reserved for enemies from now on | Spec: pests and the raider. The colour says "enemy" |
| The thief is now the raider. It only steals from the post office counter, and only comes in on the post office's side: at x ±12, z -7, through gates at x ±6.5, z -7, on both layouts (the spec's z -4.5 ran through Home1 and Home3 on Split). It always takes the gate farthest from its nearest elf, and the 4 m safe rule is gone. Old tests opt back into loose stealing with `BoardThief.takes_loose` and `ThiefSpawner.steals_loose` | Spec: pests and the raider. Loose boxes are the pests' job now |
| Pests: up to 2, 2, 3, 3 and 4 at once, Monday to Friday; the first 5 s after the day's first customer, then one every 6 s; three patrol routes per layout; sent off at the bell | Spec: pests and the raider |
| Pest score: a shove +10 ("Shoo!"), a thrown package +30 ("Bonk!"), a box eaten 0 ("Eaten!", red). Bumps score nothing | Spec: pests and the raider |

## Open questions

- **Game title.** Leading candidate: *The Hollow Post*. Others: *Propeller Post*, *Parcel Pilot*, *Reassigned*, *Return to Sender*, *Clockwork Courier*, *Dead Letter Forest*, *Special Elfivery*. Check Steam / itch.io before deciding.
- **The elf's name.**
- **What are the wooden boxes with gold tips** on the contraption: package launchers, satchels?
- **Newspaper format** in this world: town crier scroll, gossip sheet, or Hollow Post bulletin?
- **Long-term currency name.**
- **The Sunday finale.** A run is five days, Monday to Friday, for now (see the log). Whether a run ends on a Sunday with the Postmaster is still open.
- **Story beats for mushroom folk:** customers and bowling pins for now; also mounts or troublemakers?
- **Exact numbers** (day length, customers per day, patience, how often thieves come): set by playtesting.
