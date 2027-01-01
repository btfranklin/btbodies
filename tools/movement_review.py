"""Assemble the offline movement review from Godot captures."""
import argparse
import json
from html import escape
from pathlib import Path
import shutil
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFont


SIZE = (145, 185)
INK = "#142332"
PANEL = "#213347"
WHITE = "#ecf4fa"
SUBTLE = "#a6bfce"
MINT = "#84e1d3"


def font(size):
    try:
        return ImageFont.truetype("DejaVuSans.ttf", size)
    except OSError:
        return ImageFont.load_default(size=size)


def read(path):
    with Image.open(path) as image:
        return image.convert("RGB")


def pair_sheet(root, action):
    sources = (root / "before/stills", root / "after/stills")
    files = [[folder / f"{index:02d}-{action}.jpg" for folder in sources] for index in range(25)]
    if not all(path.is_file() for paths in files for path in paths):
        return
    margin, gutter, heading = 22, 9, 80
    tile_width, tile_height = SIZE[0] * 2 + 2, SIZE[1] + 32
    board = Image.new("RGB", (2 * margin + 5 * tile_width + 4 * gutter,
                              heading + 5 * tile_height + 4 * gutter + margin), INK)
    draw = ImageDraw.Draw(board)
    draw.text((margin, 17), f"BTHumanoids  /  {action.capitalize()} · All 25 identities",
              fill=WHITE, font=font(24))
    draw.text((margin, 51), "Left in each pair: accepted baseline   •   Right: movement profile",
              fill=SUBTLE, font=font(15))
    pairs = root / "pairs"
    pairs.mkdir(exist_ok=True)
    for index, paths in enumerate(files):
        x = margin + index % 5 * (tile_width + gutter)
        y = heading + index // 5 * (tile_height + gutter)
        draw.rectangle((x, y, x + tile_width, y + tile_height), fill=PANEL)
        draw.text((x + 9, y + SIZE[1] + 7), f"port/{index:02d}", fill=MINT, font=font(13))
        images = [read(path) for path in paths]
        width, height = images[0].size
        pair = Image.new("RGB", (2 * width + 4, height + 36), PANEL)
        for side, image in enumerate(images):
            board.paste(image.resize(SIZE, Image.Resampling.LANCZOS), (x + side * (SIZE[0] + 2), y))
            pair.paste(image, (side * (width + 4), 0))
        labels = ImageDraw.Draw(pair)
        labels.text((10, height + 8), "Accepted baseline", fill=SUBTLE, font=font(15))
        labels.text((width + 14, height + 8), "Movement profile", fill=MINT, font=font(15))
        pair.save(pairs / f"{index:02d}-{action}.jpg", quality=94)
    board.save(root / f"{action}.jpg", quality=93)


def write_movie(target, input_options, pixels=None):
    with tempfile.TemporaryDirectory(prefix="bthumanoids-review-") as folder:
        working = Path(folder) / target.name
        subprocess.run([
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *input_options,
            "-c:v", "libx264", "-threads", "2", "-preset", "veryfast", "-crf", "18",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(working),
        ], input=pixels, check=True)
        shutil.move(working, target)


def encode_frames(root, frame_root):
    for manifest in sorted(frame_root.glob("*/*/capture.json")):
        mode = manifest.parent.name
        revision = manifest.parent.parent.name
        start = manifest.with_name("0000.jpg")
        if not start.exists():
            continue
        target = root / f"{revision}-{mode}.mp4"
        if not target.exists() or target.stat().st_mtime < manifest.stat().st_mtime:
            write_movie(target, [
                "-framerate", "24", "-start_number", "0", "-i", str(start.with_name("%04d.jpg")),
            ])
        mode_root = root / revision / mode
        mode_root.mkdir(parents=True, exist_ok=True)
        descriptor = mode_root / "capture.json"
        if descriptor.resolve() != manifest.resolve():
            descriptor.write_bytes(manifest.read_bytes())
        poster = manifest.with_name("0200.jpg")
        (mode_root / "poster.jpg").write_bytes((poster if poster.is_file() else start).read_bytes())


def pair_movies(root):
    for mode in ("walk-phase", "walk-elapsed"):
        sources = [root / f"{phase}-{mode}.mp4" for phase in ("before", "after")]
        target = root / f"paired-{mode}.mp4"
        if not all(path.is_file() for path in sources):
            continue
        if target.is_file() and target.stat().st_mtime >= max(path.stat().st_mtime for path in sources):
            continue
        write_movie(target, [
            "-i", str(sources[0]), "-i", str(sources[1]),
            "-filter_complex", "[0:v][1:v]hstack=shortest=1", "-an",
        ])


def nearest_pairs(root, frame_root):
    report = root / "movement-metrics.json"
    if not report.is_file():
        return
    pairs = json.loads(report.read_text())["closest_pairs"]
    indices = [[int(pair[key].rsplit("/", 1)[-1]) for key in ("first", "second")] for pair in pairs]
    # Preserve the original scale and camera. Screens are framed on the
    # actor root, so the visible rise and fall is part of the comparison.
    for mode, start, end in (("walk-phase", 0, 72), ("blind", 180, 252)):
        source = frame_root / "after" / mode
        target = root / f"closest-{mode}.mp4"
        last = source / f"{end - 1:04d}.jpg"
        if not last.is_file():
            continue
        if target.is_file() and target.stat().st_mtime >= max(last.stat().st_mtime, report.stat().st_mtime):
            continue
        width, height = (200, 258)
        columns = 2
        rows = (len(pairs) + columns - 1) // columns
        blind = mode == "blind"
        heading = 0 if blind else 26
        cell_height = height + heading
        labels = Image.new("RGB", (columns * 2 * width, rows * cell_height), PANEL)
        draw = ImageDraw.Draw(labels)
        if not blind:
            for i, pair in enumerate(pairs):
                col, row = i % columns, i // columns
                draw.text((col * 2 * width + 10, row * cell_height + 4),
                          f"{pair['first']} and {pair['second']}    ·    {pair['rms_mm']:.1f} mm",
                          font=font(14), fill=MINT)
        strip = labels.copy()
        strips = []
        for f in range(start, end):
            image = read(source / f"{f:04d}.jpg")
            for pair_index, pair in enumerate(indices):
                col, row = pair_index % columns, pair_index // columns
                for side, index in enumerate(pair):
                    x0 = index % 5 * image.width // 5
                    y0 = index // 5 * image.height // 5
                    tile = image.crop((x0, y0, x0 + width, y0 + height))
                    strip.paste(tile, ((col * 2 + side) * width, row * cell_height + heading))
            strips.append(strip.tobytes())
        write_movie(target, [
            "-f", "rawvideo", "-pixel_format", "rgb24", "-video_size", f"{strip.width}x{strip.height}",
            "-framerate", "24", "-i", "-",
        ], b"".join(strips))



VIDEOS = [
    ("after-directed.mp4", "Directed poses",
     "Neutral, Military, Practiced and Relaxed on the same body, in that order."),
    ("after-blind.mp4", "Identify movement by silhouette",
     "The same body and clothes in all 25 positions. Watch idle shifts, trunk turn, arm swing and the first step."),
    ("after-fixed.mp4", "One body, 25 movement profiles",
     "All 25 profiles start on the same route. Timing differences emerge during the walk and turn."),
    ("after-cast.mp4", "25 people in motion",
     "The route with each person's own anatomy, outfit and movement profile."),
    ("closest-walk-phase.mp4", "Closest pairs at equal phase",
     "The five closest pairs from the measured walk. Each pair uses the same anatomy and the same phase."),
    ("closest-blind.mp4", "Closest pairs in motion",
     "The same pairs without labels, during the first walk and change of speed."),

    ("after-side.mp4", "Side view", "Watch foot placement, arm timing and body carriage."),
    ("after-rear.mp4", "Rear view", "Watch left-to-right timing, counterrotation and weight transfer."),
    ("paired-walk-phase.mp4", "Paired walk at equal cycle phase",
     "Baseline is on the left. The same body uses a different profile in each of the 25 cells on the right."),
    ("paired-walk-elapsed.mp4", "Paired walk at equal elapsed time",
     "Baseline is on the left. The 25 movement rates on the right stay synchronized to the same clock."),
    ("after-walk-phase.mp4", "Equal cycle phase",
     "One walking cycle per second for every profile, so differences come from the pose."),
    ("after-walk-elapsed.mp4", "Equal elapsed time",
     "Everyone walks at their own cycle rate, sampled against the same clock."),
    ("before-cast.mp4", "Baseline timing excerpt",
     "A sample of the original cast before movement profiles were added."),
]

STYLE = """
:root { color-scheme:dark; font-family:system-ui,sans-serif; background:#142332; color:#ecf4fa }
body { margin:0 auto; max-width:82rem; padding:3rem 2rem }
h1 { font-size:clamp(2.5rem,5vw,4.7rem); line-height:1; margin:.5rem 0 1rem }
h2 { margin-top:3rem }
h3 { margin:.12rem 0 .5rem }
p { color:#bad0dc; max-width:66ch; margin:.25rem 0 1rem; line-height:1.55 }
a { color:#84e1d3; text-underline-offset:.2em }
.eyebrow { color:#84e1d3; font-weight:700; letter-spacing:.14em; text-transform:uppercase; font-size:.82rem }
.grid { display:grid; gap:1.25rem; grid-template-columns:repeat(auto-fit,minmax(min(100%,24rem),1fr)) }
article { background:#1e3143; padding:1rem; border-radius:.7rem }
.films article:first-child { grid-column:1/-1 }
video, img { display:block; width:100%; border-radius:.35rem; background:#192939 }
video { max-height:68vh }
ol { display:grid; grid-template-columns:repeat(auto-fit,minmax(11rem,1fr)); gap:.8rem;
     padding:0; list-style:none }
li span { display:block; color:#bad0dc; font:.84rem ui-monospace,monospace }
.files { display:flex; gap:.8rem 1.2rem; flex-wrap:wrap }
"""


def index_page(root):
    def link(path, name):
        return f'<a href="{escape(path.relative_to(root).as_posix())}">{escape(name)}</a>'

    films = []
    for filename, title, note in VIDEOS:
        if (root / filename).is_file():
            phase, mode = filename.removesuffix(".mp4").split("-", 1)
            image = root / phase / mode / "poster.jpg"
            poster = f' poster="{phase}/{mode}/poster.jpg"' if image.is_file() else ""
            films.append(f'<article><h3>{title}</h3><p>{note}</p>'
                         f'<video controls playsinline preload="metadata"{poster} src="{filename}"></video></article>')
    sheets = []
    for action in ("walk", "lift"):
        if (root / f"{action}.jpg").is_file():
            sheets.append(f'<article><h3>{action.capitalize()}</h3><a href="{action}.jpg">'
                          f'<img src="{action}.jpg" alt="Paired {action} stills for all 25 identities"></a></article>')
    pairs = []
    for i in range(25):
        actions = ["walk", "lift"]
        paths = [root / f"pairs/{i:02d}-{action}.jpg" for action in actions]
        if all(path.exists() for path in paths):
            anchors = " · ".join(link(path, action) for path, action in zip(paths, actions))
            pairs.append(f"<li><span>port/{i:02d}</span>{anchors}</li>")
    details = []
    for phase in ("before", "after"):
        for index in (0, 11, 24):
            for focus in ("hands", "feet"):
                path = root / f"{phase}/stills/{index:02d}-{focus}.jpg"
                if path.exists():
                    details.append(link(path, f"{phase} · port/{index:02d} · {focus}"))
    records = []
    for name, title in (("movement-metrics.json", "Timing and contact measurements"),
                        ("performance.html", "Performance measurements"),
                        ("observations.html", "Visual review notes"),
                        ("render-provenance.json", "Render provenance"),
                        ("../evolution.html", "All five evolution tranches")):
        if (root / name).is_file():
            records.append(link(root / name, title))
    for path in sorted(root.glob("*/*/capture.json")):
        records.append(link(path, f"{path.parent.parent.name} · {path.parent.name}"))
    (root / "index.html").write_text(f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>BTHumanoids movement personalities</title>
<style>{STYLE}</style></head><body>
<div class="eyebrow">BTHumanoids movement review</div>
<h1>Movement personalities</h1>
<p>Compare how the same person idles, starts, walks, turns and handles a case with different movement traits.
The silhouette pass hides surface detail. The camera follows each actor to keep the rig in its cell.
The characters were generated and captured in Godot.</p>
<section><h2>Watch the motion</h2><div class="grid films">{''.join(films)}</div></section>
<section><h2>Compare the accepted baseline</h2>
<p>In each pair, the left image is the baseline and the right image uses that person's movement profile.
The identity, anatomy, outfit, camera and pose phase stay fixed.</p>
<div class="grid">{''.join(sheets)}</div>
<ol>{''.join(pairs)}</ol></section>
<section><h2>Contact close-ups</h2><div class="files">{' '.join(details)}</div></section>
<section><h2>Capture records</h2><div class="files">{' '.join(records)}</div></section>
</body></html>""", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--frames", type=Path)
    args = parser.parse_args()
    root = args.output.resolve()
    root.mkdir(parents=True, exist_ok=True)
    if args.frames:
        encode_frames(root, args.frames.resolve())
        pair_movies(root)
        nearest_pairs(root, args.frames.resolve())
    for action in ("walk", "lift"):
        pair_sheet(root, action)
    index_page(root)


if __name__ == "__main__":
    main()
