# Mechanics as Built

How the game works today, with the current numbers. The [design docs](../design/gameplay.md) say what the game is meant to be; this says what's actually in it. Update it whenever a mechanic or a default changes.

Numbers are the defaults in the inspector (the scene's values where it overrides them), so check there before relying on one.

## The cart

- Rides along the road's centre line and steers freely within its width. Cruise speed is 4.2 m/s, braking down to 2.8 and accelerating up to 6.3.
- Holding a throw drifts the cart, and the drift is the aim: the throw fires straight out of the cart's side. See [gameplay.md](../design/gameplay.md#current-aiming-being-tested-against-moving-targets) for how the drift builds and switches sides.

## Deliveries

- A direct hit on a waiting customer is caught, and a balloon carries them off (Bonk, combo continues).
- A package landing within 2 m of a waiting customer is claimed: they walk over and pick it up, grumbling (Close enough, combo broken).
- A package into a waiting customer's mailbox counts as a mailbox delivery.
- Customers wear the red spotted mushroom cap and wave with a package icon over their head; mailboxes of customer homes have their flag up.

## Mischief

- Bonking a standing bystander with a package: 10 points. Knocking one over with the cart: 5. Hitting someone already down: nothing.
- Bystanders wear other hats (gnome, beret, top hat, acorn) in other colours, on normal, tall or round bodies, picked by name so they look the same every run.

## Packages

The cart starts with 8 (shown at the top of the screen). Each throw uses one. With none left you can still hold a throw to drift, but letting go throws nothing. A package that lands loose can be picked back up by riding over it before it vanishes; one a customer or mailbox took can't. Bundles of 3 sit on the road, placed so getting them means a detour or a dodge. They come back each lap.

## The shift

A shift lasts 60 seconds, counted down on a clock at the top of the screen that turns red and pulses in the last 10. There's no finish line: the road loops, fading to dark just before its end and back in on the start with a "Lap 2" banner, so a customer you rode past gets another chance next lap. Served customers stay served. When the bell rings ("DING!") the cart rolls to a stop and throwing stops.

## Customers and getting fired

At the bell, every customer still waiting (people and mailboxes with the flag up) counts as missed; the people stop waving and complain. Deliveries to people (caught or close enough) and into mailboxes count towards the shift's minimum, 4 on the test route. Fall short and the results say "Fired!"; otherwise "Shift over!".

## Results screen

The results screen shows delivered (and how many direct), mailboxes, mischief, best combo, packages left, missed, the minimum needed and laps ridden, with a big "Ride again" button (or either throw button).
