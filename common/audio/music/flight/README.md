# The flight's tune

The tune for the copter's flight goes here: one `.ogg` or `.mp3`. The pause menu doesn't list it. If there are several, the first by name plays. Without one, the board's own track carries on through the flight.

It starts from its beginning as "Take off!" is pressed, and is cut off as the copter hits the ground: about 25 s in, a little sooner or later by the landing. It loops if it is shorter than that. It plays at the pause menu's Music volume, and not at all with the music off.

Then add it to `TRACKS` in `common/audio/music.gd`, with its volume and credit, as for the other music. The pause menu always shows this one's credit, under the chosen track's, as it can't be opened in the flight.

List its source and licence below: this repo is public, so only add music whose licence allows sharing the file.

| File | Source | Licence |
|---|---|---|
| `jumping_jamboree.ogg` | ["Jumping Jamboree" by tcarisland](https://opengameart.org/content/jumping-jamboree) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/): credit "tcarisland". Changed: starts 5 s in, cut to 47 s, converted to OGG |
