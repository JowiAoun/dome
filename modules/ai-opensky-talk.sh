# Talk to Opensky through OpenWhispr, with one shortcut.
#
# First press: open Opensky's bar and start OpenWhispr listening.
# Second press: stop listening. OpenWhispr turns the speech into text with its
# cloud model and pastes it into the bar, then this presses Enter to send it.
#
# Opensky's own voice needs a Whisper server on Linux. OpenWhispr already does
# speech to text, and it takes commands over D-Bus, so this drives both.
set -euo pipefail

state="${XDG_RUNTIME_DIR:-/tmp}/opensky-talk.listening"
db="$HOME/.config/open-whispr/transcriptions.db"
opensky="$HOME/Applications/opensky/opensky"

toggle_whispr() {
  gdbus call --session --dest com.openwhispr.App --object-path /com/openwhispr/App \
    --method com.openwhispr.App.Toggle >/dev/null
}

# The class of the focused window. Opensky's bar is an XWayland window, so
# xdotool can read it. It reports "opensky"; the match ignores case.
focused_is_opensky() {
  local class
  class="$(xdotool getactivewindow getwindowclassname 2>/dev/null || true)"
  [ "${class,,}" = opensky ]
}

transcripts() {
  sqlite3 "file:$db?mode=ro" "select count(*) from transcriptions" 2>/dev/null || echo 0
}

if [ -e "$state" ]; then
  rm -f "$state"
  before="$(transcripts)"
  toggle_whispr || exit 0

  # Wait up to 15 s for OpenWhispr to save the new transcript, then give the
  # paste a moment to land. Enter is only pressed while the bar has focus, so
  # it can never go to another window.
  for _ in $(seq 150); do
    sleep 0.1
    if [ "$(transcripts)" -gt "$before" ]; then
      sleep 0.6
      if focused_is_opensky; then
        xdotool key Return
      fi
      exit 0
    fi
  done
  exit 0
fi

if ! gdbus introspect --session --dest com.openwhispr.App --object-path /com/openwhispr/App >/dev/null 2>&1; then
  notify-send -i audio-input-microphone "Opensky" "OpenWhispr is not running. Open it, then try again."
  exit 0
fi

"$opensky" &

# Start listening once the bar has focus, so the text goes into it.
for _ in $(seq 30); do
  sleep 0.1
  focused_is_opensky && break
done
toggle_whispr
touch "$state"
