# The world map's tune

The tune for the map after the copter's flight goes here, as the flight's does in `../flight/`: one `.ogg` or `.mp3`, looping. If there are several, the first by name plays. Without one the map is silent after a flight. It starts as the map appears, plays till the new board, at the pause menu's Music volume, and not at all with the music off.

Add it to `TRACKS` in `common/audio/music.gd`, with its volume and credit. The pause menu doesn't show this one's credit: a licence that asks for one (CC BY) needs a place for it there.

List its source and licence below: this repo is public, so only add music whose licence allows sharing the file.

| File | Source | Licence |
|---|---|---|
| `recorder_jam.ogg` | ["Recorder Jam" by Of Far Different Nature](https://opengameart.org/content/recorder-jam) | CC0 (public domain). Changed: made to loop at 32 s, converted to OGG |
