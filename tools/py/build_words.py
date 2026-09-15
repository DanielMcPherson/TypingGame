#!/usr/bin/env python3
"""Rebuild words/words.json from a SCOWL release tarball (wordlist.aspell.net).

    python3 tools/py/build_words.py /path/to/scowl-2020.12.07.tar.gz

Takes size tiers 10 and 20 of english-words and american-words (lowercase letters only,
two letters or more: no proper names, abbreviations or possessives), shuffles each tier
with a fixed seed, and writes tier 10, then our sci-fi extras, then tier 20, so the list
is ordered by commonness for WordList's rank-weighted picks. Ship words/SCOWL_COPYRIGHT.txt
(the tarball's Copyright file) with the game; its licence requires the notice.
"""
import json, random, sys, tarfile, io, collections

SCIFI = ['airlock', 'cryostasis', 'homeworld', 'terraform', 'xenophobe', 'xenomorph', 'xenophobic',
         'stratosphere', 'radioactivity', 'exterminate', 'indeterminate', 'nanotechnology', 'zoological']
TIERS = (10, 20)


def main(path):
    tar = tarfile.open(path)
    members = {m.name.split('/', 1)[1]: m for m in tar.getmembers() if '/' in m.name}
    seen, tiers = set(), {}
    for n in TIERS:
        words = []
        for pre in ('english', 'american'):
            data = tar.extractfile(members[f'final/{pre}-words.{n}']).read().decode('latin-1')
            for w in data.split('\n'):
                w = w.strip()
                if w.isalpha() and w.islower() and len(w) >= 2 and w not in seen:
                    seen.add(w)
                    words.append(w)
        tiers[n] = words
    rng = random.Random(20260914)
    for n in TIERS:
        rng.shuffle(tiers[n])
    final = tiers[10] + [w for w in SCIFI if w not in seen] + tiers[20]
    json.dump(final, open('words/words.json', 'w'), indent=0)
    open('words/SCOWL_COPYRIGHT.txt', 'wb').write(tar.extractfile(members['Copyright']).read())
    b = (sum(len(w) < 5 for w in final), sum(5 <= len(w) < 10 for w in final), sum(len(w) >= 10 for w in final))
    print(f'{len(final)} words: short/medium/long {b}, long starters {len(collections.Counter(w[0] for w in final if len(w) >= 10))}')


if __name__ == '__main__':
    main(sys.argv[1])
