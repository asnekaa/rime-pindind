import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRCS = [
    os.path.join(ROOT, "dicts", "cn", name)
    for name in (
        "jichu.dict.yaml",
        "duoyin.dict.yaml",
        "cuoyin.dict.yaml",
        "diming.dict.yaml",
        "yiren.dict.yaml",
        "mingren.dict.yaml",
    )
]
DST = os.path.join(ROOT, "dicts", "cn", "tone_sandhi.dict.yaml")

TONE1 = "āēīōūǖ"
TONE2 = "áéíóúǘń"
TONE3 = "ǎěǐǒǔǚň"
TONE4 = "àèìòùǜǹ"

TO_TONE2 = str.maketrans("ǎěǐǒǔǚň", "áéíóúǘń")


def tone_of(syllable):
    for ch in syllable:
        if ch in TONE3:
            return 3
        if ch in TONE1:
            return 1
        if ch in TONE2:
            return 2
        if ch in TONE4:
            return 4
    return 0


def to_tone2(syllable):
    return syllable.translate(TO_TONE2)


def sandhi_variants(syllables):
    tones = [tone_of(s) for s in syllables]

    runs = []
    i = 0
    while i < len(tones):
        if tones[i] == 3:
            j = i
            while j + 1 < len(tones) and tones[j + 1] == 3:
                j += 1
            if j - i + 1 >= 2:
                runs.append((i, j))
            i = j + 1
        else:
            i += 1

    if not runs:
        return []

    original = " ".join(syllables)
    variants = []
    seen = set()

    for scheme in ("all_but_last", "alternating"):
        new_syllables = list(syllables)

        for start, end in runs:
            if scheme == "all_but_last":
                for k in range(start, end):
                    new_syllables[k] = to_tone2(new_syllables[k])
            else:
                for k in range(end - 1, start - 1, -2):
                    new_syllables[k] = to_tone2(new_syllables[k])

        code = " ".join(new_syllables)
        if code != original and code not in seen:
            seen.add(code)
            variants.append(code)

    return variants


def main():
    for src in SRCS:
        if not os.path.isfile(src):
            sys.exit("找不到源词库: %s" % src)

    lines = []
    count_words = 0
    count_variants = 0
    seen = set()

    for src in SRCS:
        source_header_added = False
        with open(src, encoding="utf-8") as f:
            for raw in f:
                line = raw.rstrip("\n")
                if not line or line.startswith("#"):
                    continue
                parts = line.split("\t")
                if len(parts) < 2:
                    continue

                word = parts[0]
                syllables = parts[1].split(" ")
                weight = parts[2] if len(parts) > 2 else ""

                variants = sandhi_variants(syllables)
                if not variants:
                    continue

                count_words += 1
                for code in variants:
                    key = (word, code)
                    if key in seen:
                        continue
                    seen.add(key)
                    if not source_header_added:
                        if lines:
                            lines.append("")
                        lines.append("# %s" % os.path.basename(src))
                        source_header_added = True
                    if weight:
                        entry = "%s\t%s\t%s" % (word, code, weight)
                    else:
                        entry = "%s\t%s" % (word, code)
                    lines.append(entry)
                    count_variants += 1

    header = [
        "---",
        "name: tone_sandhi",
        'version: "LTS"',
        "sort: by_weight",
        "...",
        "",
    ]

    os.makedirs(os.path.dirname(DST), exist_ok=True)
    with open(DST, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(header + lines) + "\n")

    print("源词库: %s" % ", ".join(SRCS))
    print("输出:   %s" % DST)
    print("涉及词条: %d，生成变调条目: %d" % (count_words, count_variants))


if __name__ == "__main__":
    main()
