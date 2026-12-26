# The opening film

The 3D scene behind the film in `web/film`. You only need this to change the film.

It takes Python 3.13 with `bpy` (Blender as a library), `scikit-image`, `numpy` and
`Pillow`, and `ffmpeg` for the last step. From this folder:

```bash
python untangle.py 1280 720 10 out/wide 0-249
```

```bash
python untangle.py 640 1280 10 out/tall 0-249
```

```bash
python encode.py out/wide wide
```

```bash
python encode.py out/tall tall
```

The first two draw 250 pictures each, 60 for every second. That takes most of an hour
on four cores. `STEP=2 PART=0` and `STEP=2 PART=1` in front of the same command share
the work between two of them, and a time in seconds instead of `0-249` draws a single
picture, for example `untangle.py 1280 720 10 look 1.2`. The last two end the film on
the flat logo, pack it, and put it into the website under a new name.

- `untangle.py` is the story: when everything happens is in one list near the top.
- `folk.py` makes the wooden friends, the same ones as in the app.
- `base.py` has light, camera and materials.

The woollen texture is Curly Teddy Natural from Poly Haven, free for any use (CC0).
