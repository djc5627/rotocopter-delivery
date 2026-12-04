# Mechanics as Built

How the game works today, with the current numbers. The [design docs](../design/gameplay.md) say what the game is meant to be; this says what's actually in it. Update it whenever a mechanic or a default changes.

Numbers are the defaults in the inspector (the scene's values where it overrides them), so check there before relying on one.

## The cart

- Rides along the road's centre line and steers freely within its width, at up to 3.5 m/s sideways. Cruise speed is 4.2 m/s, braking down to 2.8 and accelerating up to 6.3. With no input it eases back to cruise.
- Holding a throw drifts the cart, and the drift is the aim: the throw fires out of the cart's side, turned by the body's swing (1.5 times as far as the body turns). While drifting the cart eases down to 3 m/s. See [gameplay.md](../design/gameplay.md#current-aiming-being-tested-against-moving-targets) for how the drift builds and switches sides.

## Throwing

- Holding a throw button charges the throw. It lands out to the side of the cart at 3 m for a tap, growing to 13 m at full charge (0.9 s).
- The throw leaves at 15 degrees above horizontal. A landing ring on the road shows where it will land.
- Pressing the other throw button while charging switches sides and keeps the charge. Letting go throws.
- After a throw there's a 0.25 s pause before the next charge can start.

## Deliveries

- A direct hit on a waiting customer is caught, and a balloon carries them off (Bonk, combo continues).
- A package landing within 2 m of a waiting customer, on open ground, is claimed: they walk over and pick it up, grumbling (Close enough, combo broken). A landing on a lawn or porch counts for that home instead.
- A package into a waiting customer's mailbox is a mailbox delivery, and raises the combo.
- A package landing on a waiting customer's porch is a delivery that keeps the combo. One landing on their lawn is a delivery that breaks it.
- A package landing on a home that isn't waiting, or anywhere else, is a miss and breaks the combo.
- Customers wear the red spotted mushroom cap and wave with a package icon over their head; mailboxes of customer homes have their flag up.

## Mischief

- Bonking a standing bystander with a package: 10 points. Knocking one over with the cart: 5, and the cart loses 35% of its speed. Hitting someone already down: nothing. The cart can knock over a waiting customer too, for the same 5 points; the customer isn't delivered.
- Bystanders wear other hats (gnome, beret, top hat, acorn) in other colours, on normal, tall or round bodies, picked by name so they look the same every run.

## Packages

The cart starts with 8 (shown at the top of the screen). Each throw uses one. With none left you can still hold a throw to drift, but letting go throws nothing. A package that lands loose lies on the ground for 4 seconds, shrinking away at the end, and can be picked back up by riding over it in that time (after its first 0.25 s on the ground). One a customer or mailbox took can't be picked up. Bundles of 3 sit on the road, placed so getting them means a detour or a dodge. They come back each lap.

## The shift

A shift lasts 60 seconds, counted down on a clock at the top of the screen that turns red and pulses in the last 10. There's no finish line: the road loops, fading to dark just before its end and back in on the start with a "Lap 2" banner, so a customer you rode past gets another chance next lap. Served customers stay served. When the bell rings ("DING!") the cart rolls to a stop and throwing stops.

## Customers and getting fired

At the bell, every customer still waiting (people and mailboxes with the flag up) counts as missed; the people stop waving and complain. Deliveries to people (caught or close enough) and to customers' homes (mailbox, porch or lawn) count towards the shift's minimum, 4 on the test route. Fall short and the results say "Fired!"; otherwise "Shift over!".

## Results screen

The results screen shows delivered (and how many direct), mailboxes, mischief, best combo, packages left, missed, the minimum needed and laps ridden, with a big "Ride again" button (or either throw button).
