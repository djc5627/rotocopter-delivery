# Visual style

How everything players see should look, and how much detail it needs. The idea behind it is in [vision](vision.md#art-direction); how today's models are built is in [mechanics](../built/mechanics.md#the-toy-look). Match these pictures, taken in the game:

![The whole board from the game's camera](visual_style/board.jpg)

![The post office up close: stump table, shelf, packages, bins and elves](visual_style/post_office.jpg)

![Customers and mushroom homes up close](visual_style/customers.jpg)

## The look

- **A handmade toy diorama.** Things look moulded or carved by hand: chunky, rounded, soft at the edges, a little lumpy or crooked. Planks don't quite line up and signs tilt.
- **Shape first.** Each thing has its own outline and is recognisable from above without its colour. If two things could be mistaken for each other, change a shape, not only a colour.
- **Flat colours with a soft gradient.** Each part is one colour, darker and cooler at the bottom, lighter and warmer at the top. Bright and saturated, with dark wood behind anything that has to stand out.
- **Colour means something.** Roof colours are addresses, hat colours are players, an item's colour is on its box, bin, bubble and ticket. Don't use those colours for decoration beside them.
- **Drawn 2D faces on 3D bodies.** Big, tilted up toward the camera, and readable from it.
- **Bright on the surface, eerie underneath.** The world is cheerful; the unease comes from the characters: staring eyes, too many teeth, arms a bit too long. Odd, never gory or frightening.
- **Crude rather than pretty** for things the elves built: rough planks, nails, stumps. Build rough wood with `RoughWood` (`common/utils/rough_wood.gd`), as the bridges and the jetty do, so it looks the same everywhere.

## How much detail

- **The post office props are the level to match**, neither plainer nor fussier. A prop is about 4 to 7 parts: a main shape, a contrasting rim or top, and one or two touches that say what it is (nails, tree rings, a saw).
- **Characters get more:** a big head, a face, hands, feet and something on the head that sets them apart.
- **If it can't be seen from the game's camera, leave it out.** Make the important part bigger instead.
- **Same thing, same picture.** An item shown flat is always its sticker (`ItemPicture.sticker_for`), never a new icon.

## Avoid

- Plain boxes, cylinders and capsules with hard edges.
- Detailed or photographic textures, shine, metal and glossy materials.
- Dark outlines on objects. (The highlight round what an elf can pick up, and the edges on UI, bubbles and text, are fine.)
- Thin or small parts that vanish from the camera.
- Models that only work for one item, when any item could go there. Take the colour and picture from the item.

## Making something new

1. Build it from `ToyPart`s with a `ToyModel` root, so it gets the shared material and draws as one mesh (see [making a model](../built/mechanics.md#making-a-model)). For a new look with real choices in it, show the user a mock first.
2. Take a picture of it in the game from the board's own camera, beside what's already there, on both the desktop renderer (Forward+) and the web one (`--rendering-method gl_compatibility`). They light things differently.
3. Look at the picture. Can you tell what it is at normal size? Does it stand out from what it sits on? Does it look like it came from the same toy box?

## Placeholders

A rough stand-in is fine while testing whether an idea is fun. Say it's a placeholder when reporting the work, and list it under "Still planned" in the [roadmap](../project/roadmap.md), so it gets replaced once the idea stays.