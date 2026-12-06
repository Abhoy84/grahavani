# Vaani's realistic look

| File | What |
|---|---|
| `idle.mp4` | 10 s loop, 640x640: calm, breathing, blinking, mouth closed. Plays all through the call |
| `mouth/` | 16 mouth shapes (8 levels, closed to wide open) cut from a talking clip, plus `mouths.json` with the calm clip's head movement per frame |
| `portrait.jpg` | First frame of `idle.mp4`, shown while it loads |

While Vaani speaks, the app shows the mouth shape that matches her voice's loudness at
that moment, moved with her head, over the calm clip. So the lips open on loud
syllables and close in pauses.

To change her: make a calm clip and a talking clip from the same picture (same woman,
same framing, the last frame matching the first), crop both to 640x640 around the face,
remove the sound, then:

    pip install numpy opencv-python-headless
    python tools/gen_vaani_mouths.py assets/vaani/idle.mp4 path/to/talk.mp4

The talking clip is only a source; it is not shipped. If her mouth is not near (320, 365)
in the new clips, adjust the boxes at the top of the script.

Only use a tool whose terms allow the result in a published, open-source app.
