from pathlib import Path
from collections import Counter
import random
import csv

rng = random.Random(7353)
cases = []

nonzero = list(range(-128, 0)) + list(range(1, 128))

def matrix(value):
    return [value] * 16

def random_matrix(sparsity):
    return [
        0 if rng.random() < sparsity else rng.choice(nonzero)
        for _ in range(16)
    ]

def golden(a, b):
    raw = [
        sum(a[i*4+k] * b[k*4+j] for k in range(4))
        for i in range(4)
        for j in range(4)
    ]

    sat = [max(-128, min(127, x)) for x in raw]
    relu = [max(0, min(127, x)) for x in raw]

    skips = sum(
        a[i*4+k] == 0 or b[k*4+j] == 0
        for i in range(4)
        for j in range(4)
        for k in range(4)
    )

    assert all(-131072 <= x <= 131071 for x in raw)
    assert 0 <= skips <= 64

    return raw, sat, relu, skips

identity = [
    int(i == j)
    for i in range(4)
    for j in range(4)
]

mixed = [
    -128, 127, -1, 1,
    0, 64, -64, 32,
    15, -15, 100, -100,
    2, -2, 3, -3
]

cases.extend([
    ("all_zero", matrix(0), matrix(0)),
    ("positive_max", matrix(127), matrix(127)),
    ("negative_max", matrix(-128), matrix(-128)),
    ("negative_product", matrix(-128), matrix(127)),
    ("identity_left", identity, mixed),
    ("identity_right", mixed, identity),
    ("zero_left", matrix(0), mixed),
    ("zero_right", mixed, matrix(0))
])

for sparsity in [0, 25, 50, 75]:
    for trial in range(250):
        cases.append((
            f"random_{sparsity}",
            random_matrix(sparsity/100),
            random_matrix(sparsity/100)
        ))

out = Path("results/python")
out.mkdir(parents=True, exist_ok=True)

vectors = [str(len(cases))]
stats = []
counts = Counter()

for case_id, (name, a, b) in enumerate(cases):
    raw, sat, relu, skips = golden(a, b)

    vectors.append(str(case_id))

    for values in [a, b, raw, sat, relu]:
        vectors.append(" ".join(map(str, values)))

    vectors.append(str(skips))

    counts[name] += 1

    stats.append([
        case_id, name,
        a.count(0), b.count(0),
        skips, 64-skips,
        min(raw), max(raw)
    ])

(out / "hw_golden_vectors.txt").write_text(
    "\n".join(vectors) + "\n"
)

with (out / "regression_manifest.csv").open("w") as f:
    writer = csv.writer(f)
    writer.writerow([
        "case_id", "category",
        "zeros_A", "zeros_B",
        "skipped_macs", "executed_macs",
        "raw_min", "raw_max"
    ])
    writer.writerows(stats)

assert len(cases) == 1008
assert len(vectors) == 7057

print("===== FINAL REGRESSION =====")
for name, count in counts.items():
    print(name, count)

print("RANDOM_CASES: 1000")
print("DIRECTED_CASES: 8")
print("TOTAL_CASES:", len(cases))
print("EXPECTED_COMPARISONS:", len(cases)*49)
print("RANDOM_SEED: 7353")
print("VECTOR_GENERATION: PASS")
