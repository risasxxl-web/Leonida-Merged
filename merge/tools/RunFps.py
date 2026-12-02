# Frame rate of a session, from the runtime's own log. Every five seconds leonida.exe writes a line
# "NN.N fps, NN.N ms/frame (NN.N preparing: ...; NN.N on the GPU; ...)"; this reads them between two moments.
# Get a log by starting Play.cmd with LM_LOG=1 set (it writes %LOCALAPPDATA%\leonida-merged\last-run.log).
#   python RunFps.py <log file> [first second] [last second]      seconds count from the first line of the log
# The numbers in merge/MEASUREMENTS.md are the "median" this prints: 1000 / (median ms per frame of the lines).
import datetime
import io
import re
import statistics
import sys

log = sys.argv[1]
first = float(sys.argv[2]) if len(sys.argv) > 2 else 0.0
last = float(sys.argv[3]) if len(sys.argv) > 3 else 1e9
ansi = re.compile(r"\x1b\[[0-9;]*m")
stamp = re.compile(r"(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?)Z")
line_re = re.compile(r"([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?([\d.]+) on the GPU")
start = None
rows = []
for raw in io.open(log, encoding="utf-8", errors="replace"):
    text = ansi.sub("", raw)
    t = stamp.search(text)
    if not t:
        continue
    when = datetime.datetime.fromisoformat(t.group(1)[:26])
    if start is None:
        start = when
    m = line_re.search(text)
    if m:
        rows.append(((when - start).total_seconds(), float(m.group(1)), float(m.group(2)), float(m.group(3)), float(m.group(4))))
print("five-second lines:", len(rows))
for sec, fps, ms, prep, gpu in rows:
    mark = "*" if first <= sec <= last else " "
    print(f" {mark} {sec:6.0f} s  {fps:5.1f} fps  {ms:6.1f} ms/frame  preparing {prep:5.1f}  on the GPU {gpu:5.1f}")
use = [r for r in rows if first <= r[0] <= last]
if use:
    median_ms = statistics.median(r[2] for r in use)
    print(f"between {first:.0f} and {min(last, rows[-1][0]):.0f} s: {len(use)} lines, median {median_ms:.1f} ms/frame = {1000 / median_ms:.1f} fps "
          f"(lowest {min(r[1] for r in use):.1f}, highest {max(r[1] for r in use):.1f}); preparing median {statistics.median(r[3] for r in use):.1f} ms")
