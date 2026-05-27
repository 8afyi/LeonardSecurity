This is a tiny set of bash scripts for taking timestamped webcam snapshots and periodically combining them into movies.

## Scripts

- `leonard-security.sh` captures one JPG snapshot.
- `leonard-security-combine-to-movie.sh` combines the current JPG snapshots into one MP4 and then deletes the JPGs that were used.
- `leonard-security-install.sh` installs or uninstalls the two cron jobs.

## Usage

```bash
bash ./leonard-security-install.sh install
bash ./leonard-security-install.sh uninstall
```

The installer creates `leonard-security.conf` if it does not exist. By default, snapshots run every minute and movie creation runs every 12 hours with `MOVIE_FREQUENCY="0 */12 * * *"`.
