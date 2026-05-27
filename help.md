# Useful commands

## Combine JPGs Into an MP4

```bash
ffmpeg -framerate 24 -pattern_type glob -i '*.jpg' -c:v libx264 -pix_fmt yuv420p output.mp4
```

This uses the JPG files in filename order and writes a 24fps movie to `output.mp4`.

The scheduled movie script runs the same pattern from inside the snapshots directory, writes a timestamped MP4, and deletes the JPGs only after ffmpeg succeeds:

```bash
bash ./leonard-security-combine-to-movie.sh combine
```

Install both cron jobs with:

```bash
bash ./leonard-security-install.sh install
```

## Delete JPGs Older Than X Hours

```bash
find . -maxdepth 1 -type f -name '*.jpg' -mmin +$((X * 60)) -delete
```

Replace `X` with the number of hours.
