"""Bundle 25-person renders into an offline comparison using Pillow and FFmpeg.

    python3 tools/compare_cast.py before/ after/ review/ --before 4c163ec --after abc1234

Input directories each contain rows 0 through 4 from tools/cast.gd. The
output directory must be new. Open index.html in an H.264-capable browser.
Keep the assets beside it when sharing the review. Use --notes for a plain
text review and repeat --supplement LABEL PATH for clips, metrics or a
folder of review pages with an index.html.
"""

import argparse
import json
import shutil
import subprocess
from fractions import Fraction
from html import escape as html
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import quote

from PIL import Image

ROWS = 5
COLUMNS = 5
NATIVE = (1408, 544)
FPS = 24
WALK_FRAMES = 36
FRAMES = 169
POSES = {"stride": 0, "lift": 120}
POSE_NAMES = {"stride": "Matched stride", "lift": "Loaded lift"}


def validate(root):
    for row in range(ROWS):
        for frame in range(FRAMES):
            path = root / str(row) / f"{frame:04d}.png"
            with Image.open(path) as image:
                if image.format != "PNG" or image.size != NATIVE:
                    raise ValueError(f"Expected a {NATIVE[0]}×{NATIVE[1]} PNG at {path}")


def save_stills(source, bundle, side):
    for pose, frame in POSES.items():
        sheet = Image.new("RGB", (NATIVE[0], ROWS * NATIVE[1]))
        for row in range(ROWS):
            with Image.open(source / str(row) / f"{frame:04d}.png") as image:
                sheet.paste(image, (0, row * NATIVE[1]))
                for column in range(COLUMNS):
                    index = row * COLUMNS + column
                    x = 8 + 280 * column
                    image.crop((x, 44, x + 272, 536)).save(
                        bundle / "people" / f"{index:02d}-{pose}-{side}.png"
                    )
        sheet.save(bundle / "sheets" / f"{pose}-{side}.png")


def save_motion(before, after, bundle, row):
    movie = bundle / "motion" / f"row-{row + 1}.mp4"
    start = f"{POSES['stride']:04d}.png"
    poster = Image.new("RGB", (NATIVE[0], NATIVE[1] * 2))
    for side, source in enumerate((before, after)):
        with Image.open(source / str(row) / start) as image:
            poster.paste(image, (0, NATIVE[1] * side))
    poster.save(movie.with_suffix(".png"))
    subprocess.run(
        [
            "ffmpeg", "-nostdin", "-loglevel", "error", "-xerror",
            "-threads", "2", "-framerate", str(FPS),
            "-i", str(before / str(row) / "%04d.png"),
            "-threads", "2", "-framerate", str(FPS),
            "-i", str(after / str(row) / "%04d.png"),
            "-filter_complex_threads", "1", "-filter_complex", "vstack=inputs=2",
            "-frames:v", str(FRAMES), "-c:v", "libx264", "-threads", "2",
            "-preset", "veryfast", "-crf", "16", "-pix_fmt", "yuv420p",
            "-movflags", "+faststart", str(movie),
        ],
        check=True,
    )
    probe = subprocess.check_output(
        [
            "ffprobe", "-v", "error", "-select_streams", "v:0", "-count_frames",
            "-show_entries",
            "stream=codec_name,avg_frame_rate,width,height,nb_read_frames",
            "-of", "json", str(movie),
        ],
        text=True,
    )
    streams = json.loads(probe)["streams"]
    if len(streams) != 1:
        raise ValueError(f"Expected one video stream in {movie}")
    stream = streams[0]
    if (
        stream.get("codec_name") != "h264"
        or Fraction(stream.get("avg_frame_rate", "0")) != FPS
        or int(stream.get("nb_read_frames", 0)) != FRAMES
        or (stream.get("width"), stream.get("height")) != (NATIVE[0], NATIVE[1] * 2)
    ):
        raise ValueError(f"Unexpected encoding in {movie}\n{probe}")


def copy_supplements(bundle, attachments):
    links = []
    if attachments:
        (bundle / "supplements").mkdir()
    for index, (label, name) in enumerate(attachments, 1):
        source = Path(name)
        if source.is_dir():
            target = bundle / "supplements" / str(index)
            if not (source / "index.html").is_file():
                raise ValueError(f"Supplement directory needs an index.html at {source}")
            shutil.copytree(source, target)
            target /= "index.html"
        else:
            target = bundle / "supplements" / f"{index}-{source.name}"
            shutil.copy2(source, target)
        links.append((label, target.relative_to(bundle).as_posix()))
    return links


def pair(args, pose, crop=False):
    figures = []
    for side, revision in [("before", args.before), ("after", args.after)]:
        if crop:
            path = f"people/00-{pose}-{side}.png"
            dimensions = 'width="272" height="492"'
            ids = f'id="{side}-link"'
            image_id = f'id="{side}-image"'
            description = "port/00"
        else:
            path = f"sheets/{pose}-{side}.png"
            dimensions = f'width="{NATIVE[0]}" height="{ROWS * NATIVE[1]}" loading="lazy"'
            ids = image_id = ""
            description = f"{POSE_NAMES[pose]} sheet"
        figures.append(
            f'<figure><figcaption><strong>{side.title()}</strong> <code>{html(revision)}</code></figcaption>'
            f'<a href="{path}" {ids}><img src="{path}" {image_id} {dimensions} '
            f'alt="{side.title()} {description}. Open full size."></a></figure>'
        )
    return "".join(figures)


def write_page(bundle, args, notes, links):
    sheets = "".join(
        f'<details{" open" if pose == "stride" else ""}><summary>{label} · 25 people</summary>'
        f'<div class="pair">{pair(args, pose)}</div></details>'
        for pose, label in POSE_NAMES.items()
    )
    row_options = "".join(
        f'<option value="{row + 1}">port/{row * COLUMNS:02d} – '
        f'port/{row * COLUMNS + COLUMNS - 1:02d}</option>'
        for row in range(ROWS)
    )
    person_options = "".join(
        f'<option value="{i:02d}">port/{i:02d}</option>' for i in range(ROWS * COLUMNS)
    )
    evidence = "".join(
        f'<li><a href="{quote(path)}">{html(label)}</a></li>' for label, path in links
    )
    remarks = "".join(
        f"<p>{html(paragraph)}</p>" for paragraph in notes.split("\n\n") if paragraph.strip()
    )
    (bundle / "index.html").write_text(
        f"""<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html(args.title)} · BTHumanoids</title>
<style>{STYLE}</style>
<main>
<header>
  <p class="brand">BTHumanoids</p>
  <h1>{html(args.title)}</h1>
  <p>25 seeded people in the same light, at the same scale.</p>
  <div class="revisions"><span>Before <code>{html(args.before)}</code></span>
    <span>After <code>{html(args.after)}</code></span></div>
</header>
<nav aria-label="Review sections">
  <a href="#motion">Motion</a><a href="#person">By person</a>
  <a href="#sheets">Full cast</a><a href="#evidence">Evidence</a>
</nav>
<section id="motion">
  <h2>Synchronized motion</h2>
  <div class="fields">
    <label>People <select id="group">{row_options}</select></label>
    <label>Speed <select id="speed">
      <option value="0.25">¼×</option><option value="0.5">½×</option>
      <option value="1" selected>1×</option>
    </select></label>
  </div>
  <p>Before plays above after. Both panels use the same frame clock.</p>
  <video id="movie" controls playsinline preload="metadata" width="1408" height="1088"
         poster="motion/row-1.png" src="motion/row-1.mp4" data-fps="{FPS}"></video>
  <div class="fields">
    <button type="button" id="back" aria-label="Previous frame">−1 frame</button>
    <button type="button" id="forward" aria-label="Next frame">+1 frame</button>
    <label>Frame <input type="range" id="frame" min="0" max="{FRAMES - 1}" value="0"></label>
    <output id="sample" for="frame">0 / {FRAMES - 1}</output>
  </div>
  <div class="fields" aria-label="Jump to action">
    <button type="button" data-frame="0">Matched stride</button>
    <button type="button" data-frame="{WALK_FRAMES}">Natural cadence</button>
    <button type="button" data-frame="{2 * WALK_FRAMES}">Case lift</button>
    <a id="download" href="motion/row-1.mp4" download>Download MP4</a>
  </div>
</section>
<section id="person">
  <h2>Inspect one person</h2>
  <div class="fields">
    <label>Identity <select id="identity">{person_options}</select></label>
    <label>Pose <select id="pose">
      <option value="stride">Matched stride</option><option value="lift">Loaded lift</option>
    </select></label>
  </div>
  <div class="pair crops">{pair(args, "stride", crop=True)}</div>
</section>
<section id="sheets">
  <h2>Full cast</h2>
  <p>Open either sheet to see all five rows at the original pixel size.</p>
  {sheets}
</section>
<section id="evidence">
  <h2>Evidence</h2>
  {remarks}
  <ul>{evidence}<li><a href="manifest.json">Capture manifest</a></li></ul>
</section>
</main>
<script>{SCRIPT}</script>
</html>
""",
        encoding="utf-8",
    )


STYLE = """
:root {color-scheme:dark; --page:#0b131e; --card:#111c2a; --edge:#2c4053;
       --text:#e9f1f9; --muted:#b3c4d6; --accent:#82e7d0}
* {box-sizing:border-box}
html {scroll-padding-top:1rem}
body {margin:0; background:var(--page); color:var(--text); font:16px/1.55 system-ui,sans-serif}
main {max-width:1040px; margin:auto; padding:clamp(14px,3vw,30px)}
header {padding:1.6rem 0; border-bottom:1px solid var(--edge)}
.brand {margin:0; color:var(--accent); font-weight:700; letter-spacing:.1em}
h1 {font-size:clamp(2rem,5vw,3.65rem); line-height:1.05; letter-spacing:-.04em; margin:.5rem 0}
h2 {font-size:1.55rem; letter-spacing:-.02em; line-height:1.35; margin:.1rem 0 .8rem}
p {color:var(--muted); margin:.6rem 0 1rem}
.revisions,nav,.fields {display:flex; flex-wrap:wrap; gap:.8rem; align-items:center}
.revisions span {background:var(--card); padding:.35rem .7rem; border:1px solid var(--edge)}
nav {padding:1rem 0}
nav a {padding:.2rem .55rem}
a {color:var(--accent); text-underline-offset:.2em}
section {margin:1rem 0 1.6rem; border:1px solid var(--edge); border-radius:12px; padding:clamp(12px,2vw,24px); background:var(--card)}
.fields {margin:.55rem 0}
.fields label {display:inline-flex; align-items:center; gap:.5rem}
button,select {font:inherit; color:var(--text); background:var(--page); border:1px solid #52708a;
               border-radius:6px; padding:.3rem .55rem; cursor:pointer}
:focus-visible {outline:2px solid var(--accent); outline-offset:3px}
video,img {max-width:100%; height:auto; display:block; background:var(--page); border-radius:4px}
video {width:100%; aspect-ratio:22/17}
input {accent-color:var(--accent)}
.pair {display:grid; grid-template-columns:repeat(2,minmax(0,1fr)); gap:10px}
.crops {max-width:554px}
figure {margin:.4rem 0}
figcaption {overflow-wrap:anywhere; margin-bottom:.4rem}
code {color:var(--muted); overflow-wrap:anywhere}
output {font-variant-numeric:tabular-nums}
details {border-top:1px solid var(--edge); padding:.55rem 0}
summary {cursor:pointer}
"""

SCRIPT = """
const movie = document.querySelector("#movie");
const frame = document.querySelector("#frame");
const sample = document.querySelector("#sample");
const speed = document.querySelector("#speed");
const maxFrame = Number(frame.max);
const fps = Number(movie.dataset.fps);
const numberAt = () => Math.min(maxFrame, Math.floor(movie.currentTime * fps + 0.0001));
function sync() {
  frame.value = numberAt();
  sample.value = frame.value + " / " + maxFrame;
}
function seek(index) {
  movie.pause();
  // Aim inside a frame instead of exactly on a decoder timestamp.
  movie.currentTime = (Math.max(0, Math.min(maxFrame, index)) + 0.1) / fps;
  sync();
}
frame.addEventListener("input", () => seek(Number(frame.value)));
document.querySelector("#back").addEventListener("click", () => seek(Number(frame.value) - 1));
document.querySelector("#forward").addEventListener("click", () => seek(Number(frame.value) + 1));
for (const button of document.querySelectorAll("[data-frame]")) {
  button.addEventListener("click", () => seek(Number(button.dataset.frame)));
}
for (const event of ["timeupdate", "seeked", "loadedmetadata"]) {
  movie.addEventListener(event, sync);
}
speed.addEventListener("change", () => movie.playbackRate = Number(speed.value));
document.querySelector("#group").addEventListener("change", (event) => {
  const at = movie.currentTime;
  const wasPlaying = !movie.paused;
  const source = "motion/row-" + event.target.value + ".mp4";
  movie.onloadedmetadata = () => {
    movie.playbackRate = Number(speed.value);
    movie.currentTime = at;
    if (wasPlaying) movie.play().catch(() => {});
  };
  movie.poster = source.replace(".mp4", ".png");
  movie.src = source;
  document.querySelector("#download").href = source;
});
const person = document.querySelector("#identity");
const pose = document.querySelector("#pose");
function updatePerson() {
  for (const side of ["before", "after"]) {
    const path = "people/" + person.value + "-" + pose.value + "-" + side + ".png";
    const image = document.querySelector("#" + side + "-image");
    image.src = path;
    image.alt = side + " render for port/" + person.value + ". Open full size.";
    document.querySelector("#" + side + "-link").href = path;
  }
}
person.addEventListener("change", updatePerson);
pose.addEventListener("change", updatePerson);
"""


def build(args):
    notes = args.notes.read_text(encoding="utf-8") if args.notes else ""
    if args.output.exists():
        raise ValueError(f"Choose a new output directory. {args.output} already exists")
    validate(args.baseline)
    validate(args.candidate)
    with TemporaryDirectory(prefix="bthumanoids-compare-") as temporary:
        bundle = Path(temporary) / "review"
        for folder in ("sheets", "people", "motion"):
            (bundle / folder).mkdir(parents=True, exist_ok=True)
        links = copy_supplements(bundle, args.supplement)
        save_stills(args.baseline, bundle, "before")
        save_stills(args.candidate, bundle, "after")
        for row in range(ROWS):
            save_motion(args.baseline, args.candidate, bundle, row)
            print(f"Verified motion row {row + 1} of {ROWS}", flush=True)
        manifest = {
            "before": args.before,
            "after": args.after,
            "world": 2857927792,
            "identities": [f"port/{i:02d}" for i in range(ROWS * COLUMNS)],
            "build": "generated",
            "pelvis": "generated",
            "resolution": list(NATIVE),
            "fps": FPS,
            "frames": FRAMES,
            "segment_starts": {"matched_stride": 0, "natural_cadence": WALK_FRAMES, "lift": WALK_FRAMES * 2},
            "still_frames": POSES,
            "assets": {
                "sheets": "sheets/{stride|lift}-{before|after}.png",
                "crops": "people/{00..24}-{stride|lift}-{before|after}.png",
                "motion": [f"motion/row-{row + 1}.mp4" for row in range(ROWS)],
            },
            "supplements": [{"label": label, "path": path} for label, path in links],
        }
        (bundle / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        write_page(bundle, args, notes, links)
        shutil.copytree(bundle, args.output)
    print(args.output / "index.html")


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--before", required=True, help="Earlier revision label")
    parser.add_argument("--after", required=True, help="Candidate revision label")
    parser.add_argument("--title", default="Body comparison")
    parser.add_argument("--notes", type=Path)
    parser.add_argument("--supplement", nargs=2, action="append", default=[], metavar=("LABEL", "PATH"))
    try:
        build(parser.parse_args())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
