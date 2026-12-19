#!/usr/bin/env python3
"""Self-test for 06-doc-tools: run typst/pandoc/gs from BINDIR."""
import os, subprocess, sys, tempfile
bindir = os.environ.get("BINDIR", "/usr/local/bin")
def run(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    assert r.returncode == 0, (cmd, r.stdout, r.stderr)
    return r.stdout
assert "0.15.1" in run([f"{bindir}/typst", "--version"])
assert "3.15" in run([f"{bindir}/pandoc", "--version"])
assert "10.08.1" in run([f"{bindir}/gs", "--version"])
with tempfile.TemporaryDirectory() as d:
    open(f"{d}/a.typ", "w").write("= Hi\n\nHello.\n")
    run([f"{bindir}/typst", "compile", f"{d}/a.typ", f"{d}/a.pdf"])
    assert os.path.getsize(f"{d}/a.pdf") > 1000
    out = run([f"{bindir}/pandoc", "-f", "markdown", "-t", "plain"], input="# Hi\n")
    assert "Hi" in out
print("06-doc-tools self-test: PASS (typst/pandoc/gs)")
