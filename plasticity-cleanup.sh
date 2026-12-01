#!/bin/bash
# Plasticity patcher cleanup for macOS (Apple Silicon or Intel).
#
# Run straight from GitHub (nothing is saved to disk):
#   curl -fsSL https://raw.githubusercontent.com/wdesign-hub/plasticity-cleaner/main/plasticity-cleanup.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/wdesign-hub/plasticity-cleaner/main/plasticity-cleanup.sh | bash -s -- --apply
# Or from a downloaded copy:
#   bash plasticity-cleanup.sh            # REPORT ONLY - changes nothing
#   bash plasticity-cleanup.sh --apply    # actually clean up (asks you to confirm)
#
# What --apply does:
#   1. Moves Plasticity.app to the Trash (it is re-signed ad-hoc and can't be trusted).
#   2. Copies any .plasticity model files found inside ~/.plasticity to your Desktop,
#      then PERMANENTLY deletes ~/.plasticity (settings + generated license files).
#   3. Moves Plasticity caches / preferences / saved state in ~/Library to the Trash.
#   4. Moves the downloaded patcher folder(s) to the Trash.
# It never deletes launch agents, login items or cron jobs; it only lists them so you can review them.
# Run it as your normal user, NOT with sudo.

set -u

URL="https://raw.githubusercontent.com/wdesign-hub/plasticity-cleaner/main/plasticity-cleanup.sh"
if [ -f "$0" ]; then RUN="bash \"$0\""; else RUN="curl -fsSL $URL | bash -s --"; fi

APPLY=0
APP="/Applications/Plasticity.app"
while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1 ;;
    --app)   shift; APP="${1:-}" ;;
    -h|--help) echo "Usage: $RUN [--apply] [--app /path/to/Plasticity.app]"; echo "No options = report only (changes nothing). --apply = clean up after you type YES."; exit 0 ;;
    *) echo "Unknown option: $1  (use --apply, --app PATH, --help)" >&2; exit 2 ;;
  esac
  shift
done

say()  { printf '%s\n' "$*"; }
hdr()  { printf '\n== %s ==\n' "$*"; }
warn() { printf '[!] %s\n' "$*"; }
ok()   { printf '[ok] %s\n' "$*"; }

[ "$(id -u)" -eq 0 ] && { echo "Do not run this with sudo - it must clean YOUR home folder. Run: $RUN" >&2; exit 1; }
[ -n "${HOME:-}" ] && [ -d "$HOME" ] && [ "$HOME" != "/" ] || { echo "HOME is not set correctly; aborting." >&2; exit 1; }

TRASH="$HOME/.Trash"
STAMP="$(date +%Y%m%d-%H%M%S)"
PLDIR="$HOME/.plasticity"
TMPLIST="$(mktemp "${TMPDIR:-/tmp}/plas-clean.XXXXXX")" || exit 1
trap 'rm -f "$TMPLIST" "$TMPLIST.ref"' EXIT

# move something to the Trash without overwriting an existing item there
to_trash() {
  local src="$1" base; base="$(basename "$src")"
  mkdir -p "$TRASH"
  if mv "$src" "$TRASH/${base}.cleanup-$STAMP" 2>/dev/null; then ok "moved to Trash: $src"
  else warn "could not move $src to Trash (permission?). Drag it to the Trash in Finder."; fi
}

# hashes of the PATCHED pk.node from patch.command, used to confirm what's installed
PK_PATCHED_ARM="ef4bdfc60ca827d348ea57a476151fa21775826524fafa93a655dbdeecb733bc"
PK_PATCHED_X64="93e7420d81f240ca17c36b6bdc105e306a9674545c9aea524481dee3d96181d1"

say "Plasticity cleanup - $( [ $APPLY -eq 1 ] && echo 'APPLY mode' || echo 'REPORT-ONLY mode (nothing will be changed)' )"
if [ $APPLY -eq 1 ]; then
  say "This will move Plasticity.app and the patcher to the Trash and PERMANENTLY delete ~/.plasticity."
  printf 'Type YES to continue: '
  # read from the keyboard, not stdin (stdin is the script itself when piped from curl)
  if ! read -r ans < /dev/tty; then ans=""; fi
  [ "$ans" = "YES" ] || { say "Cancelled - nothing changed."; exit 0; }
fi

# ---------------------------------------------------------------- 0. is it running?
if pgrep -x Plasticity >/dev/null 2>&1; then
  warn "Plasticity is running. Quit it (Cmd+Q) and run this again."
  exit 1
fi

# ---------------------------------------------------------------- 1. the app
hdr "1. Plasticity.app"
REF=""   # file whose timestamp marks when the patch was applied
if [ -d "$APP" ]; then
  say "Found: $APP"
  RND="$APP/Contents/Resources/app/.webpack/renderer"
  if [ -f "$RND/pk.node" ]; then
    h="$(shasum -a 256 "$RND/pk.node" | cut -d' ' -f1)"
    case "$h" in
      "$PK_PATCHED_ARM"|"$PK_PATCHED_X64") warn "pk.node is the PATCHED version."; REF="$RND/pk.node" ;;
      *) say "pk.node does not match the patched hash (stock or another version)." ;;
    esac
  fi
  [ -f "$RND/pk.node.stock" ] && { say "Patcher backups (*.stock) present."; REF="${REF:-$RND/pk.node.stock}"; }
  if command -v codesign >/dev/null 2>&1; then
    sig="$(codesign -dv "$APP" 2>&1)"
    if printf '%s' "$sig" | grep -q 'TeamIdentifier=G3GUW83N5R'; then
      say "Signature: original developer signature present."
    else
      warn "Signature: NOT the developer's (ad-hoc / modified). This copy should be replaced."
    fi
  fi
  # keep the patch timestamp for section 5 before the app is moved away
  if [ -n "$REF" ]; then REFCOPY="$TMPLIST.ref"; touch -r "$REF" "$REFCOPY" && REF="$REFCOPY"; fi
  [ $APPLY -eq 1 ] && to_trash "$APP"
else
  say "Not found at $APP (already removed, or installed elsewhere - use --app PATH)."
fi

# ---------------------------------------------------------------- 2. ~/.plasticity
hdr "2. ~/.plasticity (settings + keygen license files)"
if [ -d "$PLDIR" ]; then
  say "Contents:"
  find "$PLDIR" -maxdepth 3 -print 2>/dev/null | sed "s|^$HOME|~|" | head -50
  find "$PLDIR" -type f -iname '*.plasticity' > "$TMPLIST" 2>/dev/null
  if [ -s "$TMPLIST" ]; then
    warn "Model files found inside ~/.plasticity - these will be COPIED to your Desktop first:"
    sed "s|^$HOME|~|" "$TMPLIST"
  fi
  if [ $APPLY -eq 1 ]; then
    if [ -s "$TMPLIST" ]; then
      SAVE="$HOME/Desktop/plasticity-models-$STAMP"; mkdir -p "$SAVE"
      while IFS= read -r f; do cp -p "$f" "$SAVE/" && ok "saved $(basename "$f")"; done < "$TMPLIST"
      [ "$(ls -A "$SAVE" | wc -l)" -eq "$(wc -l < "$TMPLIST")" ] \
        || { warn "Not every model file was copied - NOT deleting ~/.plasticity. Copy them manually, then re-run."; exit 1; }
    fi
    rm -rf -- "$PLDIR" && ok "permanently deleted ~/.plasticity" || warn "could not delete ~/.plasticity"
  fi
else
  say "Not present."
fi

# ---------------------------------------------------------------- 3. ~/Library leftovers
hdr "3. Plasticity data in ~/Library"
: > "$TMPLIST"
for d in "$HOME/Library/Application Support" "$HOME/Library/Caches" "$HOME/Library/Preferences" \
         "$HOME/Library/Saved Application State" "$HOME/Library/Logs" "$HOME/Library/HTTPStorages" \
         "$HOME/Library/WebKit"; do
  [ -d "$d" ] && find "$d" -maxdepth 1 -iname '*plasticity*' >> "$TMPLIST" 2>/dev/null
done
if [ -s "$TMPLIST" ]; then
  sed "s|^$HOME|~|" "$TMPLIST"
  if [ $APPLY -eq 1 ]; then while IFS= read -r f; do to_trash "$f"; done < "$TMPLIST"; fi
else
  say "None found."
fi

# ---------------------------------------------------------------- 4. patcher folder(s)
hdr "4. Downloaded patcher files"
: > "$TMPLIST"
for base in "$HOME/Downloads" "$HOME/Desktop" "$HOME/Documents"; do
  [ -d "$base" ] || continue
  find "$base" -maxdepth 4 -type f -name 'patch.command' 2>/dev/null | while IFS= read -r p; do
    dir="$(dirname "$p")"
    # only folders that really are this patcher (have the payload or keygen next to it)
    if [ -d "$dir/patchfiles" ] || [ -f "$dir/keygen" ]; then echo "$dir"; fi
  done >> "$TMPLIST"
  find "$base" -maxdepth 2 -type f -iname '*Plasticity*Patcher*.zip' >> "$TMPLIST" 2>/dev/null
done
if [ -s "$TMPLIST" ]; then
  sort -u "$TMPLIST" | sed "s|^$HOME|~|"
  if [ $APPLY -eq 1 ]; then sort -u "$TMPLIST" | while IFS= read -r f; do [ -e "$f" ] && to_trash "$f"; done; fi
else
  say "None found in Downloads / Desktop / Documents. If you kept it elsewhere, drag it to the Trash."
fi

# ---------------------------------------------------------------- 5. persistence review (report only)
hdr "5. Things that start automatically (review only - nothing is removed)"
for d in "$HOME/Library/LaunchAgents" /Library/LaunchAgents /Library/LaunchDaemons; do
  [ -d "$d" ] || continue
  say "-- $d"
  if [ -n "$REF" ]; then
    n="$(find "$d" -maxdepth 1 -type f -newer "$REF" 2>/dev/null)"
    if [ -n "$n" ]; then warn "created/changed AFTER the patch was applied:"; printf '%s\n' "$n"
    else say "   nothing new since the patch was applied."; fi
    say "   all items:"
  fi
  ls -1 "$d" 2>/dev/null | sed 's/^/   /'
done
c="$(crontab -l 2>/dev/null)"; [ -n "$c" ] && { warn "Your crontab has entries:"; printf '%s\n' "$c"; } || say "-- crontab: empty"
say "Also check: System Settings > General > Login Items & Extensions for anything you don't recognise."

# ---------------------------------------------------------------- done
hdr "Next steps"
if [ $APPLY -eq 1 ]; then
  say "1. Empty the Trash once you're happy nothing you need went there."
  say "2. Download Plasticity from https://www.plasticity.xyz and install it fresh (trial or license)."
  say "3. If anything in section 5 looks unfamiliar, or you're unsure what keygen did, change important"
  say "   passwords, and replace SSH keys and other credentials stored on this Mac."
else
  say "Nothing was changed. Review the report above, then run:"
  say "   $RUN --apply"
fi
