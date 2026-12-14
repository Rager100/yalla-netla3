"""One-off helper: drop `const` where tr()/trf() made an expression non-constant.
Run from app/:  dart analyze --format=machine lib | python3 tool/unconst.py
Prints how many `const` it removed; run again until 0."""
import re, sys, collections

hits = collections.defaultdict(set)
for line in sys.stdin:
    p = line.rstrip('\n').split('|')
    if len(p) < 8 or p[0] != 'ERROR': continue
    code = p[2].lower()
    if 'const' not in code: continue
    hits[p[3]].add((int(p[4]), int(p[5])))

removed = 0
for path, spots in hits.items():
    src = open(path, encoding='utf-8').read()
    starts = [0]
    for l in src.split('\n'): starts.append(starts[-1] + len(l) + 1)
    targets = set()
    for ln, col in spots:
        off = starts[ln - 1] + col - 1
        cands = [m for m in re.finditer(r'\bconst\b', src[:off])]
        if cands: targets.add(cands[-1].start())
    for t in sorted(targets, reverse=True):
        after = src[t + 5:t + 120]
        decl = re.match(r'\s+(?:[A-Za-z_][\w<>?, ]*\s+)?[A-Za-z_]\w*\s*=(?!=)', after)
        if decl:
            src = src[:t] + 'final' + src[t + 5:]
        else:
            src = src[:t] + src[t + 5:].lstrip(' ')
        removed += 1
    open(path, 'w', encoding='utf-8').write(src)
print(removed)
