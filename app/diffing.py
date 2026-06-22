"""Word-level diff between the original and corrected text using stdlib difflib.

Returns a list of segments the frontend renders directly:
    {"op": "equal" | "insert" | "delete", "text": "..."}

Tokens are word/whitespace runs, so concatenating the "equal" + "insert"
segments reproduces the corrected text exactly (whitespace preserved).
"""
import difflib
import re

_TOKEN = re.compile(r"\S+|\s+")


def _tokenize(text: str):
    return _TOKEN.findall(text)


def diff_segments(original: str, corrected: str):
    a = _tokenize(original)
    b = _tokenize(corrected)
    matcher = difflib.SequenceMatcher(a=a, b=b, autojunk=False)
    segments = []

    def push(op: str, text: str):
        if not text:
            return
        # Merge consecutive same-op runs so rendering is clean.
        if segments and segments[-1]["op"] == op:
            segments[-1]["text"] += text
        else:
            segments.append({"op": op, "text": text})

    for tag, i1, i2, j1, j2 in matcher.get_opcodes():
        if tag == "equal":
            push("equal", "".join(b[j1:j2]))
        elif tag == "insert":
            push("insert", "".join(b[j1:j2]))
        elif tag == "delete":
            push("delete", "".join(a[i1:i2]))
        elif tag == "replace":
            push("delete", "".join(a[i1:i2]))
            push("insert", "".join(b[j1:j2]))

    return segments
