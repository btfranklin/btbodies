"""Build an offline garment review from paired Godot renders.

Copy garment_film.gd into the previous checkout's tools folder. In each
checkout (before, then after) run the following with an absolute FRAMES path.

    godot --audio-driver Dummy --disable-vsync --script tools/garment_film.gd -- FRAMES before 0 25
    godot --audio-driver Dummy --disable-vsync --script tools/garment_film.gd -- FRAMES after 0 25
    python3 tools/garment_review.py FRAMES REVIEW --before BASE --after CANDIDATE

Optional --metrics and --notes copy a measurement report and plain text
findings into the review. Use a fresh directory for REVIEW.
"""

import argparse
from fractions import Fraction
from html import escape
import json
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory

from PIL import Image

from setup import REVISION as FACES_REVISION

VIEWS = {
    "rest": "Rest", "walk": "Walk", "run": "Run", "squat": "Squat",
    "lift": "Lift", "seated": "Seated", "turn": "Turn", "climb": "Climb",
    "wrist0": "Right grip", "wrist1": "Left grip", "armhole0": "Right armhole",
    "armhole1": "Left armhole", "belt": "Belt", "knees": "Knees", "seat": "Seat",
}
CONTROL = {
    "pattern": "Pattern", "seams": "Seams", "clearance": "Clearance",
    "cutaway": "Cutaway", "repair": "Repaired", "roll": "Rolled cuff",
}
PANEL = (352, 512)
PAIR = (704, 512)
FPS = 24
EXCERPTS = [*range(12), *range(36, 48), *range(89, 101)]


def pair(paths):
    result = Image.new("RGB", PAIR)
    for side, path in enumerate(paths):
        with Image.open(path) as panel:
            if panel.size != PANEL:
                raise ValueError(f"Unexpected capture size at {path}")
            result.paste(panel, (side * PANEL[0], 0))
    return result


def movie(paths, target):
    """Use complete Godot frames. No resampling between excerpt boundaries."""
    with TemporaryDirectory() as tmp:
        for i, frames in enumerate(paths):
            for side, path in enumerate(frames):
                (Path(tmp) / f"{side}-{i:03d}.png").symlink_to(path.resolve(strict=True))
        command = ["ffmpeg", "-nostdin", "-loglevel", "error", "-xerror"]
        for side in range(2):
            command.extend(["-threads", "1", "-framerate", str(FPS), "-i", f"{tmp}/{side}-%03d.png"])
        subprocess.run(command + [
            "-filter_complex_threads", "1", "-filter_complex", "hstack", "-frames:v", str(len(paths)),
            "-c:v", "libx264", "-threads", "2", "-preset", "veryfast", "-crf", "16", "-pix_fmt",
            "yuv420p", "-movflags", "+faststart", str(target),
        ], check=True)
    probe = subprocess.check_output([
        "ffprobe", "-v", "error", "-count_frames", "-select_streams", "v:0", "-show_entries",
        "stream=nb_read_frames,avg_frame_rate,width,height", "-of", "json", str(target),
    ])
    stream, = json.loads(probe)["streams"]
    if (int(stream["nb_read_frames"]) != len(paths) or Fraction(stream["avg_frame_rate"]) != FPS
            or (stream["width"], stream["height"]) != PAIR):
        raise ValueError(f"Unexpected movie format or frame count in {target}")


def validate(paths, number):
    person = f"{number:02d}"
    a, b = [json.loads((folder / "manifest.json").read_text()) for folder in paths]
    for field in ("person", "build", "period", "height_m", "engine", "renderer", "device"):
        if a[field] != b[field]:
            raise ValueError(f"Mismatched {field} for port/{person}")
    expected = {
        "pattern": 11, "fabric": "canvas", "ease": .5, "roll": 0, "fastening": "buttons",
        "wear": 0, "view": "normal",
    }
    if a["person"] != f"port/{person}" or b["controls"] != expected:
        raise ValueError(f"Unexpected identity or pattern for port/{person}")
    if a["outfit"]["outer"] != "coat" or b["outfit"] != {**a["outfit"], "scarf": True}:
        raise ValueError(f"Unexpected equipment difference for port/{person}")
    clips = [f"{i:03d}" for i in (range(169) if number == 11 else EXCERPTS)]
    for key in [*VIEWS, *clips]:
        if a["frames"][key] != b["frames"][key]:
            raise ValueError(f"Camera or clock mismatch at port/{person} {key}")
    for key in clips:
        frame = int(key)
        start = 36 * min(frame // 36, 2)
        if abs(b["frames"][key][0] - (frame - start) / FPS) > .00001:
            raise ValueError(f"Unexpected time at port/{person} {key}")
    return {**b, "baseline_outfit": a["outfit"], "movie_keys": clips}


def capture(frames, review, number):
    person = f"{number:02d}"
    paths = [frames / side / person for side in ("before", "after")]
    report = validate(paths, number)
    for view in VIEWS:
        still = pair([folder / f"{view}.png" for folder in paths])
        still.save(review / f"{person}-{view}.png", compress_level=1)
    sequence = [[folder / f"{key}.png" for folder in paths] for key in report["movie_keys"]]
    movie(sequence, review / f"{person}.mp4")
    return report


def surveys(review):
    for view in VIEWS:
        sheet = Image.new("RGB", (5 * PAIR[0] + 32, 5 * PAIR[1] + 32), "#0e1825")
        for i in range(25):
            with Image.open(review / f"{i:02d}-{view}.png") as still:
                sheet.paste(still, (i % 5 * (PAIR[0] + 8), i // 5 * (PAIR[1] + 8)))
        sheet.save(review / f"{view}.png", compress_level=1)


def studies(folder, review):
    data = json.loads((folder / "manifest.json").read_text())
    samples = data["frames"]
    for i in range(96):
        cameras = [samples[f"{kind}-{wear}-{i:03d}"] for kind in ("light", "leather") for wear in (0, 1)]
        if any(view != cameras[0] for view in cameras):
            raise ValueError(f"Clock or framing changed during fabric comparison at frame {i}")
    for key in CONTROL:
        if samples[key] != samples["normal"]:
            raise ValueError(f"Clock or framing changed in {key} view")
        still = pair([folder / "normal.png", folder / f"{key}.png"])
        still.save(review / f"{key}.png")
    for wear in (0, 1):
        paths = [[folder / f"{kind}-{wear}-{i:03d}.png" for kind in ("light", "leather")] for i in range(96)]
        movie(paths, review / f"fabric-{wear}.mp4")
        pair(paths[18]).save(review / f"fabric-{wear}.png")
        pair(paths[72]).save(review / f"deck-{wear}.png")


def gallery(views, prefix=""):
    return " ".join(f'<a href="{prefix}{key}.png">{label}</a>' for key, label in views.items())


def player(src, poster):
    return f"""<section><video controls muted playsinline preload="none" src="{src}.mp4" poster="{poster}.png"></video>
<div><button data-step="-1">−1 frame</button> <button data-step="1">+1 frame</button>
<button data-speed=".25">¼ speed</button> <button data-speed="1">Real time</button>
<a href="{src}.mp4">MP4</a></div></section>"""


def page(review, before, after, reports, notes=None, metrics=None):
    links = '<a href="manifest.json">Capture details</a>'
    if metrics:
        file = "metrics" + metrics.suffix
        shutil.copyfile(metrics, review / file)
        links += f' · <a href="{escape(file)}">Measurements</a>'
    if notes:
        shutil.copyfile(notes, review / "notes.txt")
        links += ' · <a href="notes.txt">Findings and limits</a>'
    cast_html = ""
    for i, report in reports.items():
        cut = "Full take" if i == "11" else "Excerpts"
        cast_html += f"""
<article id="p{i}"><h3>port/{i} · {escape(report["build"])}</h3>
<small>{cut} · {report['height_m']:.2f} m · stride {report['period']:.3f} s</small>
{player(i, i + "-walk")}<nav>{gallery(VIEWS, i + '-')}</nav></article>"""
    content = f"""<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>BTHumanoids · Garments</title>
<style>
body{{margin:auto;padding:3vw;max-width:1420px;font:17px/1.5 system-ui;background:#0e1825;color:#ebf3fc}}
h1,h2,h3{{line-height:1.15;margin:.45em 0}} h1{{font-size:clamp(2em,5vw,4em)}} h2{{margin-top:1.6em}}
a,small{{color:#81ead6}} nav,section div{{display:flex;gap:.35em .9em;flex-wrap:wrap;align-items:center;margin:.6em 0}}
p{{max-width:80ch}} video,img{{display:block;width:100%}} section{{margin:1em 0}} article{{min-width:0}}
button{{font:inherit;background:#20394d;color:white;border:1px solid #548296;padding:.25em .5em;border-radius:.25em;cursor:pointer}}
.grid{{display:grid;gap:1.7em;grid-template-columns:repeat(auto-fit,minmax(min(510px,100%),1fr))}}
</style><small>BTHUMANOIDS · PORT / 00–24</small><h1>One coat across 25 bodies</h1>
<p>Each pair shows {escape(before)} on the left and {escape(after)} on the right.
The earlier coat uses its original fit. The new coat uses canvas, pattern 11, half ease,
buttons, full sleeves, a scarf and no wear. Each person keeps their generated dye, build and pelvis.</p>
<p>{links} · <a href="#cast">All 25 clips</a> · <a href="#fabric">Fabric trials</a></p>
<h2>Paired sheets</h2><p>Read each row from left to right, starting at port/00.
The squat is the low point of the standard lift. Open any sheet at full size.</p>
<nav>{gallery(VIEWS)}</nav><a href="run.png"><img src="run.png" alt="All 25 before and after pairs running"></a>
<h2 id="fabric">Light cloth and heavy leather</h2>
<p>Both sides use the new build on port/11. Light cloth is on the left and leather on the right.
Watch the runner brake and settle. At 2 seconds the view cuts to a loaded stop on the moving deck.
The deck brakes at 3 seconds. Both films use the same cut, pose and clock.</p>
<div class="grid"><article><h3>Fresh</h3>{player('fabric-0', 'fabric-0')}<a href="deck-0.png">Deck stop</a></article>
<article><h3>Repaired</h3>{player('fabric-1', 'fabric-1')}<a href="deck-1.png">Deck stop</a></article></div>
<h2>Canvas details</h2><p>Each view pairs the unmarked coat with one change on port/11.</p>
<nav>{gallery(CONTROL)}</nav>
<h2 id="cast">Walk and lift</h2><p>Each film pairs both builds at 24 fps.
The excerpts show half a second each of matched stride, natural cadence and lift.
<a href="#p11">port/11</a> includes both 1.5 second walks and the complete four-second lift.
The links beneath each film open full-size stills.</p>
<div class="grid">{cast_html}</div>
<script>
for (const section of document.querySelectorAll("section")) {{
  const video = section.querySelector("video");
  for (const button of section.querySelectorAll("button")) {{
    button.onclick = () => {{
      if (button.dataset.speed) {{
        video.playbackRate = Number(button.dataset.speed);
        video.play();
      }} else {{
        video.pause();
        const step = () => {{
          const frame = Math.floor(video.currentTime * {FPS}) + Number(button.dataset.step);
          video.currentTime = Math.max(0, Math.min(video.duration - .5 / {FPS}, (frame + .5) / {FPS}));
        }};
        if (video.readyState) step();
        else {{ video.addEventListener("loadedmetadata", step, {{once:true}}); video.load(); }}
      }}
    }};
  }}
}}
</script></html>"""
    (review / "index.html").write_text(content, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("frames", type=Path)
    parser.add_argument("review", type=Path)
    parser.add_argument("--before", required=True)
    parser.add_argument("--after", required=True)
    parser.add_argument("--notes", type=Path)
    parser.add_argument("--metrics", type=Path)
    args = parser.parse_args()
    args.review.mkdir(parents=True)
    reports = {}
    for number in range(25):
        reports[f"{number:02d}"] = capture(args.frames, args.review, number)
        print(f"Verified port/{number:02d}", flush=True)
    surveys(args.review)
    studies(args.frames / "after" / "11", args.review)
    write_manifest(args.review, args.before, args.after, reports)
    page(args.review, args.before, args.after, reports, args.notes, args.metrics)
    print(args.review / "index.html")


def write_manifest(review, before, after, reports):
    manifest = {
        "before": before, "after": after, "world": 2857927792, "fps": FPS,
        "setup_dependencies": {"Seedpath": "0.1.0", "BTFaces": FACES_REVISION},
        "capture_changes": "Copy only the capture driver to the earlier checkout.",
        "panel": PANEL, "recipe": "coat", "detail": "close", "head_scale": .91,
        "frame_fields": ["seconds", "phase", "target_x", "target_y", "target_z", "height", "yaw", "pitch", "world_axes"],
        "camera": "Orthographic. Targets and height scale by rig height / 1.74. Angles in radians.",
        "light": "route_film.gd camera lights and ambient, workshop stage marks and route supports.",
        "film": "Standard walk and lift frame numbers follow cast.gd. Fabric keys give material, wear and frame.",
        "fabric_trial": {
            "person": "port/11", "fabric": ["light", "leather"], "wear": [0, 1],
            "stop": "Frames 0–47. Running stop at frame 27.",
            "deck": "Frames 48–95. Loaded brake mark at frame 72.",
        },
        "inspections": {
            "person": "port/11", "pattern": {"view": "pattern"}, "seams": {"view": "seams"},
            "clearance": {"view": "clearance"}, "cutaway": {"cutaway": True},
            "roll": {"roll": 1}, "repair": {"wear": 1},
        },
        "procedure": __doc__, "cast": reports,
    }
    (review / "manifest.json").write_text(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
