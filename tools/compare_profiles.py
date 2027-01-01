"""Compare two BTHumanoids surface surveys and write an offline review.

python3 tools/compare_profiles.py BEFORE.json AFTER.json OUTPUT_DIRECTORY
"""

import argparse
import json
import math
from html import escape
from itertools import combinations
from pathlib import Path
from statistics import mean, median, pstdev

REGIONS = {
    "Shoulders": ("shoulder_breadth",),
    "Trunk": ("rib_breadth", "rib_depth", "waist_breadth", "waist_girth", "hip_breadth"),
    "Arms": ("upper_arm_girth", "forearm_girth"),
    "Legs": ("thigh_girth", "calf_girth"),
    "Hands": ("hand_span", "hand_length"),
    "Feet": ("foot_breadth", "foot_length"),
}
GAIT = ("step_width", "stride_length", "cadence_steps_min")
METRICS = [metric for group in REGIONS.values() for metric in group] + list(GAIT)
BUILDS = ("GENERATED", "BALANCED", "LONG_LEGS", "LONG_TORSO", "BROAD", "COMPACT", "TALL")
IDS = {f"port/{i:02}" for i in range(25)}


def read(path):
    survey = json.loads(path.read_text(encoding="utf-8"))
    cohorts = {build: {} for build in BUILDS}
    for row in survey["samples"]:
        group = cohorts[row["selection"]]
        if row["id"] in group:
            raise ValueError(f"Duplicate {row['selection']} {row['id']} in {path}")
        if row["build"] not in BUILDS[1:]:
            raise ValueError(f"Unknown resolved build for {row['id']} in {path}")
        if row["selection"] != "GENERATED" and row["selection"] != row["build"]:
            raise ValueError(f"Forced build mismatch for {row['id']} in {path}")
        for metric in METRICS:
            value = reading(row, metric)
            if not math.isfinite(value) or value <= 0:
                raise ValueError(f"Invalid {metric} for {row['id']} in {path}")
            if metric != "cadence_steps_min" and not math.isclose(
                row["mm"][metric] / row["stature_mm"], value / 100, rel_tol=1e-9
            ):
                raise ValueError(f"Stature ratio mismatch for {row['id']} {metric} in {path}")
        group[row["id"]] = row
    for build, group in cohorts.items():
        if set(group) != IDS:
            raise ValueError(f"{path} must include port/00 through port/24 for {build}")
    return survey, cohorts


def reading(row, metric):
    if metric == "cadence_steps_min":
        return row[metric]
    return 100 * row["ratio"][metric]


def distribution(group, metric):
    values = sorted((reading(row, metric), id_) for id_, row in group.items())
    numbers = [value for value, _ in values]
    return {
        "min": values[0][0], "min_id": values[0][1],
        "median": median(numbers), "mean": mean(numbers), "sd": pstdev(numbers),
        "max": values[-1][0], "max_id": values[-1][1],
    }


def pair_statistics(group, regions, reference):
    """Equal-weight regions. Every feature uses the same reference scale across cohorts."""
    pairs = []
    for a, b in combinations(sorted(group), 2):
        squares = []
        for keys in regions:
            squares.append(mean(
                ((reading(group[a], key) - reading(group[b], key)) / reference[key]) ** 2
                for key in keys
            ))
        pairs.append((100 * math.sqrt(mean(squares)), a, b))
    pairs.sort()
    return {
        "closest": {"distance": pairs[0][0], "ids": list(pairs[0][1:])},
        "farthest": {"distance": pairs[-1][0], "ids": list(pairs[-1][1:])},
        "median": median(p[0] for p in pairs),
        "median_nearest": median(min(p[0] for p in pairs if id_ in p[1:]) for id_ in group),
    }


def summarize(cohorts, reference):
    return {
        build: {
            "measurements": {key: distribution(group, key) for key in METRICS},
            "shape": pair_statistics(group, REGIONS.values(), reference),
            "gait": pair_statistics(group, [GAIT], reference),
        } for build, group in cohorts.items()
    }


def table(columns, rows):
    def cells(tag, values):
        return "".join(f"<{tag}>{escape(str(value))}</{tag}>" for value in values)
    body = "".join(f"<tr>{cells('td', row)}</tr>" for row in rows)
    return f"<table><thead><tr>{cells('th', columns)}</tr></thead><tbody>{body}</tbody></table>"


def title(key):
    return key.replace("_", " ").capitalize()


def html_page(report):
    before, after = report["before"], report["after"]
    nearest_rows = []
    sections = []
    for build in BUILDS:
        left, right = before[build], after[build]
        for label in ("shape", "gait"):
            numbers = [title(build), label.capitalize()]
            for group in (left, right):
                nearest = group[label]["closest"]
                numbers.extend([" + ".join(nearest["ids"]), f"{nearest['distance']:.3f}",
                                f"{group[label]['median_nearest']:.3f}"])
            nearest_rows.append(numbers)
        rows = []
        for metric in METRICS:
            key = "Cadence (steps/min)" if metric == "cadence_steps_min" else title(metric)
            values = [key]
            for readings in (left["measurements"], right["measurements"]):
                item = readings[metric]
                values.extend([f"{item['min']:.3f} · {item['min_id']}",
                               f"{item['median']:.3f}", f"{item['sd']:.3f}",
                               f"{item['max']:.3f} · {item['max_id']}"])
            rows.append(values)
        header = ["Measurement"] + [
            f"{stage} {stat}" for stage in ("Before", "After") for stat in ("min", "median", "SD", "max")
        ]
        sections.append(f"<h3>{title(build)}</h3>{table(header, rows)}")
    nearest_table = table(
        ["Selection", "Features", "Before closest", "Distance", "Median nearest",
         "After closest", "Distance", "Median nearest"], nearest_rows)
    return f"""<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>BTHumanoids · Proportion measurements</title>
<style>
:root{{color-scheme:dark}}body{{background:#101c29;color:#eaf0f3;font:16px/1.5 system-ui,sans-serif;margin:0 auto;padding:2rem;max-width:1320px}}
h1,h2,h3,a{{color:#86e6d2}}p{{max-width:90ch}}article{{overflow-x:auto}}
table{{border-collapse:collapse;font-size:.86rem;font-variant-numeric:tabular-nums;width:100%;white-space:nowrap}}
td,th{{padding:.42rem .62rem;text-align:right;border-bottom:1px solid #486074}}
td:first-child,th:first-child{{text-align:left}}h2{{margin-top:2em}}h3{{margin-top:2.2em}}
@media print{{:root{{color-scheme:light}}body,h1,h2,h3,a{{background:white;color:black;padding:.1in}}td,th{{font-size:8pt;padding:2pt}}tr{{break-inside:avoid}}}}
</style>
<h1>Proportion measurements</h1>
<p>World {report["world"]}. The same 25 identities use their generated builds and each of six fixed builds.
The earlier revision is <code>{escape(report["before_revision"])}</code>. The later revision is
<code>{escape(report["after_revision"])}</code>.</p>
<nav><a href="profiles-before.json">Earlier measurements</a> · <a href="profiles-after.json">Later measurements</a>
 · <a href="comparison.json">Numerical comparison</a></nav>
<h2>Nearest pairs</h2>
<p>Shape distance gives equal weight to shoulders, trunk, arms, legs, hands and feet.
Within each region, squared differences in height-normalized measurements are averaged.
Each measurement uses the median of the earlier generated cast as its scale. Distance is
100 times the square root of the mean of the region scores. Gait uses the same calculation
with step width, stride length and cadence as one group. A smaller distance means more
similar measurements. Median nearest is the median distance from each of the 25 people
to their nearest neighbor. Ties use identity order.</p>
<article>{nearest_table}</article>
<h2>Measurements by build</h2>
<p>All lengths and girths are percentages of standing height. Cadence is steps per minute.
SD is the population standard deviation across the 25 people in each row. The ID next
to an extreme reproduces that person using the indicated build selection and generated pelvis.</p>
<p>The survey samples the corrected body at quarter stride with the left foot planted and
the fingers open and spread. Shoulder breadth spans both deltoids in the chest frame.
The rib ring meets the lower armhole. Waist and hip breadth follow the pelvis axis.
The hip measurement includes the upper thigh. Limb girths follow surface rings. Hand
span connects the little finger and thumb tips, and length runs from wrist to middle fingertip.
Foot length and breadth use the heel-to-ball axis and its transverse direction. Step width
compares left and right heel placement at the same point on successive steps. Stride
length and cadence come from the motion solver.</p>
<article>{"".join(sections)}</article></html>"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    baseline, before = read(args.before)
    candidate, after = read(args.after)
    for key in ("world", "phase", "curl", "spread", "pelvis"):
        if baseline[key] != candidate[key]:
            parser.error(f"Mismatched survey setting {key}")
    for build in BUILDS:
        if any(before[build][id_]["seed"] != after[build][id_]["seed"] for id_ in IDS):
            parser.error(f"Mismatched identities for {build}")
    scales = {k: median(reading(row, k) for row in before["GENERATED"].values()) for k in METRICS}
    report = {
        "world": baseline["world"], "before_revision": baseline["revision"],
        "after_revision": candidate["revision"], "length_unit": "percent of standing height",
        "cadence_unit": "steps per minute", "distance_scales": scales,
        "before": summarize(before, scales), "after": summarize(after, scales),
    }
    args.output.mkdir(parents=True, exist_ok=True)
    for name, data in [("profiles-before", baseline), ("profiles-after", candidate), ("comparison", report)]:
        (args.output / f"{name}.json").write_text(json.dumps(data, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    (args.output / "index.html").write_text(html_page(report), encoding="utf-8")
    closest = report["after"]["GENERATED"]["shape"]["closest"]
    print(f"Closest generated silhouettes by measurement: {' and '.join(closest['ids'])} ({closest['distance']:.3f})")
    print(args.output / "index.html")


if __name__ == "__main__":
    main()
