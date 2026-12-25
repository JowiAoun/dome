# Read text aloud with Kokoro, the voice tool's on-computer engine.
#
# Runs with the voice tool's own Python (uv tool install from ~/p/tools), so
# Kokoro and its cached model are already there. It loads the engine directly
# instead of calling `voice`, because the CLI saves every line it says, here
# and on the home server. Reading your own notes should leave no copy.
#
# Text comes in on stdin, Markdown or plain. Sound goes out on stdout as mono
# 32-bit float at 24 kHz, one sentence at a time, so playback starts after the
# first sentence instead of after the whole file.
import os
import re
import sys

VOICE = os.environ.get("READ_ALOUD_VOICE", "af_heart")
SPEED = float(os.environ.get("READ_ALOUD_SPEED", "1.0"))


def plain(md: str) -> str:
    """Markdown turned into what a person would say."""
    md = md.replace("\r\n", "\n")
    # Front matter at the very top.
    md = re.sub(r"\A---\n.*?\n---\n", "", md, flags=re.S)
    # Code blocks are skipped: read aloud they are noise.
    md = re.sub(r"^(```|~~~).*?^\1[^\n]*$", "", md, flags=re.S | re.M)
    md = re.sub(r"<!--.*?-->", "", md, flags=re.S)
    md = re.sub(r"<[^>\n]+>", "", md)
    lines = []
    for line in md.split("\n"):
        s = line.strip()
        # Table separator rows, and rules.
        if re.fullmatch(r"\|?[\s:|-]+\|?", s) and "-" in s:
            continue
        if re.fullmatch(r"([-*_])(\s*\1){2,}", s):
            lines.append("")
            continue
        # Table rows read cell by cell.
        if s.startswith("|") and s.endswith("|"):
            s = ", ".join(c.strip() for c in s.strip("|").split("|") if c.strip())
            lines.extend(["", s + ".", ""])
            continue
        s = re.sub(r"^>\s?", "", s)
        heading = re.match(r"^#{1,6}\s+(.*)", s)
        item = re.match(r"^(?:[-*+]|\d+[.)])\s+(?:\[[ xX]\]\s+)?(.*)", s)
        if heading or item:
            s = (heading or item).group(1)
            # Its own sentence, so it gets a pause and is not run into the next.
            if s and s[-1] not in ".!?:;":
                s += "."
            lines.extend(["", s, ""] if heading else [s, ""])
            continue
        lines.append(s)
    text = "\n".join(lines)
    text = re.sub(r"!\[[^\]]*\]\([^)]*\)", "", text)
    text = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"\[([^\]]+)\]\[[^\]]*\]", r"\1", text)
    text = re.sub(r"https?://\S+", "", text)
    text = re.sub(r"`([^`]*)`", r"\1", text)
    text = re.sub(r"(\*\*|__|~~)(.+?)\1", r"\2", text)
    text = re.sub(r"(?<![\w*])[*_](?!\s)(.+?)(?<!\s)[*_](?![\w*])", r"\1", text)
    return text


def main() -> int:
    raw = sys.stdin.read()
    text = plain(raw)
    from voice import engines, text as vtext
    import numpy as np

    pieces = vtext.split(text)
    if not pieces:
        print("read-aloud: nothing to read", file=sys.stderr)
        return 1
    kokoro = engines.Kokoro()
    kokoro.load(say=None)
    voice = engines.Voice("kokoro", VOICE, VOICE)
    out = sys.stdout.buffer
    rate = 24_000
    for piece in pieces:
        sound = kokoro.speak(piece.text, voice, SPEED)
        pause = np.zeros(int(rate * piece.pause_after), dtype=np.float32)
        try:
            out.write(np.concatenate([sound, pause]).astype("<f4").tobytes())
            out.flush()
        except BrokenPipeError:
            # The player was stopped.
            return 0
    return 0


if __name__ == "__main__":
    sys.exit(main())
