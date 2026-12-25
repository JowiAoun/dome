# read-aloud: read files, or the selected text, out loud on this computer.
#
#   read-aloud [file...]   read these files (what Files' Scripts menu passes)
#   read-aloud             read the selected text, or else the clipboard
#
# Running it again while it reads stops it, so one shortcut starts and stops.
# The voice is Kokoro from the voice tool (~/p/tools, `tools install voice`),
# run by read-aloud.py, which saves nothing.

state="${XDG_RUNTIME_DIR:-/tmp}/read-aloud.pid"
voice_python="$HOME/.local/share/uv/tools/voice/bin/python"

tell() { notify-send --app-name="Read aloud" --icon=audio-speakers "Read aloud" "$1" || true; }

if [ "${1:-}" = "--reading" ]; then
  shift
  # The worker: its own process group, so a stop takes the player with it.
  "$voice_python" -I "$READ_ALOUD_PY" | pw-play --rate 24000 --channels 1 --format f32 -
  exit 0
fi

# Stop a reading that is already going. The pid is checked before the kill: a
# stale or empty file must never turn into a kill of some other process group.
if [ -f "$state" ]; then
  pid="$(cat "$state" 2>/dev/null || true)"
  rm -f "$state"
  case "$pid" in
    '' | *[!0-9]*) ;;
    *)
      cmdline="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)"
      case "$cmdline" in
        *--reading*)
          if [ "$pid" -gt 1 ]; then
            kill -TERM -- "-$pid" 2>/dev/null || true
            exit 0
          fi
          ;;
      esac
      ;;
  esac
fi

if [ ! -x "$voice_python" ]; then
  tell "The voice tool is not installed. Run: cd ~/p/tools && tools install voice"
  exit 1
fi

text_file="$(mktemp "${XDG_RUNTIME_DIR:-/tmp}/read-aloud.XXXXXX")"
trap 'rm -f "$text_file"' EXIT

if [ $# -gt 0 ]; then
  for f in "$@"; do
    if [ -f "$f" ]; then
      cat -- "$f"
      printf '\n\n'
    fi
  done > "$text_file"
else
  # Selected text first. An empty selection falls back to the clipboard.
  xclip -o -selection primary > "$text_file" 2>/dev/null || true
  if [ -z "$(tr -d '[:space:]' < "$text_file")" ]; then
    xclip -o -selection clipboard -t UTF8_STRING > "$text_file" 2>/dev/null || true
  fi
fi

if [ -z "$(tr -d '[:space:]' < "$text_file")" ]; then
  tell "Select some text first, or copy it."
  exit 0
fi

tell "Reading. Press Super+Alt+R again to stop."
setsid "$0" --reading < "$text_file" &
echo "$!" > "$state"
wait "$!" || true
# Clear the state only if it is still this reading's.
[ "$(cat "$state" 2>/dev/null)" = "$!" ] && rm -f "$state"
exit 0
