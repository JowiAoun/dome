# Runs Opensky's GNOME helper (gnome-portal.orig.py, given as the first
# argument) with one step replaced: the check that the pointer landed before a
# click. Started by the stand-in that opensky-update writes; see
# openskyPortalPython in modules/ai.nix.
#
# The helper moves the pointer, then waits up to 0.35 s for GNOME to report the
# new position in the screen video. GNOME 46 sends at most 30 updates a
# second, and when one went out just before the move, it drops the pointer
# update instead of sending it a moment later. Logged on 2026-12-20: after a
# move to (509, 70) the only update in 0.35 s had no pointer position, and none
# came after. Every click then paused with "GNOME could not confirm the pointer
# position".
#
# This version nudges the pointer 1 px off the target and back when no report
# comes within 0.12 s, which makes GNOME send a fresh one, and allows 1 s in
# total. The helper treats any pointer report within 2 px of its target as its
# own move, so a nudge is never mistaken for you taking back control.
import importlib.util
import sys
import time

spec = importlib.util.spec_from_file_location("opensky_portal", sys.argv[1])
portal = importlib.util.module_from_spec(spec)
spec.loader.exec_module(portal)

GLib = portal.GLib
PROBLEM = "Paused. GNOME could not confirm the pointer position."
TOTAL = 1.0
QUIET = 0.12
SETTLE = 0.045
NUDGES = 6


def place(desktop, x, y):
    desktop.notify(
        "NotifyPointerMotionAbsolute",
        "(oa{sv}udd)",
        desktop.node,
        float(x - desktop.origin[0]),
        float(y - desktop.origin[1]),
    )


def after_move(self, message, done, fail):
    self.move(message)
    target = self.target
    start = self.requested
    state = {"last": start, "nudges": 0, "busy": False}
    # Nudge sideways, staying on the shared monitor.
    right_edge = self.origin[0] + self.size[0] - 1
    side = (target[0] - 1 if target[0] >= right_edge else target[0] + 1, target[1])

    def back():
        if not self.stopping and self.target == target:
            place(self, *target)
        state["last"] = time.monotonic()
        state["busy"] = False
        return False

    def check():
        if self.stopping or self.target != target:
            return False
        if self.confirmed(target):
            done()
            return False
        now = time.monotonic()
        if now - start >= TOTAL:
            fail(PROBLEM)
            return False
        if not state["busy"] and state["nudges"] < NUDGES and now - state["last"] >= QUIET:
            state["nudges"] += 1
            state["busy"] = True
            place(self, *side)
            GLib.timeout_add(int(SETTLE * 1000), back)
        return True

    # Keep the GLib loop free for Stop and incoming cursor metadata.
    GLib.timeout_add(8, check)


portal.Desktop.after_move = after_move
portal.main()
