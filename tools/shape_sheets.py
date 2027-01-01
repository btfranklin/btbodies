"""Build offline silhouette sheets and a gallery from tools/shape_views.gd captures.

    python3 tools/shape_sheets.py candidate/ review/ --before baseline/

Each image link opens the native Godot frame. Output includes the camera and seed
manifests and PNG sheets for each view and revision.
"""

import argparse
from html import escape
import json
from math import ceil
from pathlib import Path
import shutil

from PIL import Image, ImageDraw, ImageFont


STYLES = ("neutral", "complete")
ANGLES = ("front", "side", "back")
BACKGROUND = "#111c28"
TEXT = "#e9eef3"
MUTED = "#aecccf"


def read_capture(folder):
    manifest = json.loads((folder / "manifest.json").read_text())
    if not manifest["people"]:
        raise ValueError(f"Empty capture at {folder}")
    return manifest


def check_pair(before, after):
    for key in ("world", "pose", "pixel_size", "ortho_height_m", "focus_m", "yaw_radians"):
        if before[key] != after[key]:
            raise ValueError(f"The captures differ in {key}")
    def selection(manifest):
        return [
            (p["slot"], p["id"], p["label"], p["build"], p["pelvis"], p["overrides"])
            for p in manifest["people"]
        ]
    if selection(before) != selection(after):
        raise ValueError("The people in the two captures must match in order and selection.")


def font(size):
    try:
        return ImageFont.truetype("DejaVuSans.ttf", size)
    except OSError:
        return ImageFont.load_default()


def details(person):
    return f"{person['build']}  ·  {person['height_m'] * 100:.0f} cm"


def filename(person, style, angle):
    return f"{person['slot']}-{style}-{angle}.png"


def sheet(target, manifest, style, angle):
    people = manifest["people"]
    width = 280
    native_w, native_h = manifest["pixel_size"]
    height = round(width * native_h / native_w)
    cols = min(5, len(people))
    margin, gap, top, caption = 20, 8, 86, 66
    canvas = Image.new(
        "RGB",
        (2 * margin + cols * width + (cols - 1) * gap,
         top + ceil(len(people) / cols) * (height + caption) + margin),
        BACKGROUND,
    )
    draw = ImageDraw.Draw(canvas)
    title_font, id_font, small_font = font(28), font(19), font(16)
    draw.text((margin, 12), manifest["title"], fill=TEXT, font=title_font)
    heading = f"{manifest['revision']}   /   {style.capitalize()}   /   {angle.capitalize()}"
    draw.text((margin, 50), heading, fill=MUTED, font=id_font)
    for i, person in enumerate(people):
        x = margin + (i % cols) * (width + gap)
        y = top + (i // cols) * (height + caption)
        with Image.open(target / filename(person, style, angle)) as image:
            if image.size != tuple(manifest["pixel_size"]):
                raise ValueError(f"Unexpected size for {person['id']} in {target}")
            canvas.paste(image.convert("RGB").resize((width, height), Image.Resampling.LANCZOS), (x, y))
        draw.text((x + 3, y + height + 4), person["label"], fill=TEXT, font=id_font)
        label = details(person)
        if person["id"] != person["label"]:
            label = f"{person['id']}   {label}"
        draw.text((x + 3, y + height + 31), label, fill=MUTED, font=small_font)
    canvas.save(target / f"sheet-{style}-{angle}.png")


def add_stage(source, dest, manifest):
    dest.mkdir()
    shutil.copyfile(source / "manifest.json", dest / "manifest.json")
    for style in STYLES:
        for angle in ANGLES:
            for person in manifest["people"]:
                name = filename(person, style, angle)
                shutil.copyfile(source / name, dest / name)
            sheet(dest, manifest, style, angle)


CSS = """
:root {color-scheme:dark; background:#111c28; color:#e9eef3; font:16px/1.5 system-ui,sans-serif}
body {max-width:1480px; margin:auto; padding:1rem 2vw}
h1 {font-size:clamp(1.6rem,3vw,2.4rem); font-weight:600; margin:.25rem 0}
h2 {font-size:1rem; margin:0 0 .35rem} a {color:#99dfd7}
nav {display:flex; flex-wrap:wrap; gap:.5rem 1.5rem; padding:.5rem 0}
label {display:inline-flex; align-items:center; gap:.5rem}
select {font:inherit; padding:.3rem .55rem; background:#203345; border:1px solid #537387; border-radius:.25rem}
#gallery {display:grid; gap:1.2rem .55rem; grid-template-columns:repeat(auto-fit,minmax(min(195px,100%),1fr))}
#gallery.paired {grid-template-columns:repeat(auto-fit,minmax(min(355px,100%),1fr))}
.pair {display:flex; gap:3px} figure {margin:0; flex:1; min-width:0}
img {width:100%; display:block} figcaption, #sheets {color:#b9cdd8; font-size:.9rem}
#sheets a {margin-right:1rem} #sheets {margin:.35rem 0 1rem}
"""


JS = """
const data = JSON.parse(document.querySelector('#data').textContent);
const stages = Object.keys(data), latest = stages.at(-1);
const gallery = document.querySelector('#gallery'), sheets = document.querySelector('#sheets');
const select = id => document.querySelector('#' + id);
function element(tag, text) {
    const item = document.createElement(tag);
    if (text !== undefined) item.textContent = text;
    return item;
}
function refresh() {
    const view = select('angle').value, style = select('style').value;
    const chosen = select('stage').value === 'paired' ? stages : [select('stage').value];
    const ext = style + '-' + view + '.png';
    sheets.replaceChildren();
    chosen.forEach(stage => {
        const link = element('a', data[stage].revision + ' sheet');
        link.href = stage + '/sheet-' + ext;
        const manifest = element('a', 'Measurements and camera');
        manifest.href = stage + '/manifest.json';
        sheets.append(link, manifest);
    });
    gallery.classList.toggle('paired', chosen.length === 2);
    gallery.replaceChildren();
    data[latest].people.forEach((person, index) => {
        const card = element('article'), row = element('div');
        row.className = 'pair';
        card.append(element('h2', person.label === person.id ? person.id : person.label + ' · ' + person.id), row);
        chosen.forEach(stage => {
            const p = data[stage].people[index], fig = element('figure');
            const a = element('a'), img = element('img');
            a.href = stage + '/' + p.slot + '-' + ext;
            img.src = a.href;
            img.alt = p.id + ' ' + view + ', ' + style + ', ' + data[stage].revision;
            img.loading = 'lazy';
            [img.width, img.height] = data[stage].pixel_size;
            img.style.height = 'auto';
            a.append(img);
            const caption = p.build + ' · ' + (p.height_m * 100).toFixed(0) + ' cm';
            fig.append(a, element('figcaption', data[stage].revision + ' · ' + caption));
            row.append(fig);
        });
        gallery.append(card);
    });
}
document.querySelectorAll('select').forEach(control => control.addEventListener('change', refresh));
refresh();
"""


def option(value, label):
    return f'<option value="{escape(value, quote=True)}">{escape(label)}</option>'


def select(key, name, options):
    return f'<label>{name}<select id="{key}">' + "".join(option(k, v) for k, v in options) + "</select></label>"


def build(candidate, output, baseline):
    stages = {"before": baseline, "after": candidate} if baseline else {"cast": candidate}
    manifests = {name: read_capture(path) for name, path in stages.items()}
    if baseline:
        check_pair(manifests["before"], manifests["after"])
    output.mkdir(parents=True, exist_ok=False)
    for stage, source in stages.items():
        add_stage(source, output / stage, manifests[stage])
    cast = manifests["after"] if baseline else manifests["cast"]
    label = escape(cast["title"])
    choices = [(stage, m["revision"]) for stage, m in manifests.items()]
    if baseline:
        choices.insert(0, ("paired", "Side by side"))
    controls = [
        select("stage", "Revision", choices),
        select("style", "Appearance", ((s, s.capitalize()) for s in STYLES)),
        select("angle", "View", ((v, v.capitalize()) for v in ANGLES)),
    ]
    pose = "Matched standing pose" if cast["pose"] == "matched" else "Individual resting stance"
    payload = json.dumps(manifests, ensure_ascii=False).replace("<", "\\u003c")
    (output / "index.html").write_text(
        f'<!doctype html><html lang="en"><meta charset="utf-8">'
        f'<meta name="viewport" content="width=device-width,initial-scale=1"><title>{label} · BTHumanoids</title>'
        f'<style>{CSS}</style><h1>{label}</h1><p>{pose} · {cast["ortho_height_m"]:.2f} m vertical field</p>'
        f'<nav aria-label="Gallery controls">{"".join(controls)}</nav><p id="sheets"></p>'
        f'<main id="gallery"></main><script id="data" type="application/json">{payload}</script>'
        f'<script>{JS}</script></html>', encoding="utf-8",
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("output", type=Path, help="New directory for the offline review")
    parser.add_argument("--before", type=Path, help="Matching capture at the previous revision")
    args = parser.parse_args()
    build(args.candidate, args.output, args.before)
    print(args.output / "index.html")
