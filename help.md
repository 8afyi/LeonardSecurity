# Useful commands

## Combine JPGs Into an MP4

```bash
ffmpeg -framerate 24 -pattern_type glob -i '*.jpg' -c:v libx264 -pix_fmt yuv420p output.mp4
```

This uses the JPG files in filename order and writes a 24fps movie to `output.mp4`.

## Delete JPGs Older Than X Hours

```bash
find . -maxdepth 1 -type f -name '*.jpg' -mmin +$((X * 60)) -delete
```

Replace `X` with the number of hours.
