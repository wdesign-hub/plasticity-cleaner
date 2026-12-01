# Plasticity Cleaner

A macOS script that removes a patched (cracked) Plasticity install and everything the patcher left behind, so you can reinstall a clean, legitimate copy from [plasticity.xyz](https://www.plasticity.xyz).

Works on Apple Silicon (M1/M2/M3/M4) and Intel Macs.

## Run it

Open **Terminal** and quit Plasticity first. Don't use `sudo`.

**1. Report only. This changes nothing:**

```bash
curl -fsSL https://raw.githubusercontent.com/wdesign-hub/plasticity-cleaner/main/plasticity-cleanup.sh | bash
```

**2. Clean up. It asks you to type `YES` first:**

```bash
curl -fsSL https://raw.githubusercontent.com/wdesign-hub/plasticity-cleaner/main/plasticity-cleanup.sh | bash -s -- --apply
```

If Plasticity isn't in `/Applications`, add `--app "/path/to/Plasticity.app"` after `--`.

## What it does

| Step | Report mode | `--apply` |
|---|---|---|
| Plasticity.app | Shows whether it's patched and whether it has the developer's real signature | Moves it to the Trash |
| `~/.plasticity` | Lists its contents (settings + generated license files) | Copies any `.plasticity` model files to your Desktop, then **permanently deletes** the folder |
| `~/Library` leftovers | Lists Plasticity caches, preferences and saved state | Moves them to the Trash |
| Patcher folder / zip | Finds it in Downloads, Desktop or Documents | Moves it to the Trash |
| Launch agents, daemons, cron | Lists them and flags anything created after the patch | **Never removed.** Review them yourself |

Everything except `~/.plasticity` goes to the Trash, so you can put it back until you empty the Trash.

## Afterwards

1. Check section 5 of the output. If something new was set to start automatically, investigate it before you do anything else.
2. Empty the Trash.
3. Install Plasticity fresh from [plasticity.xyz](https://www.plasticity.xyz) (free trial or license).
4. If anything looked suspicious, change important passwords and replace SSH keys and other credentials stored on that Mac. The patcher ran an unverified `keygen` program with access to your home folder.

## Prefer to read it first?

Piping a script from the internet into `bash` runs it without showing it to you. To read it first:

```bash
curl -fsSL https://raw.githubusercontent.com/wdesign-hub/plasticity-cleaner/main/plasticity-cleanup.sh | less
```
