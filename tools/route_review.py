"""Assemble Godot motion studies into a portable video review.

    for shot in full steps turn case seat stairs ladder look forms; do
        godot --audio-driver Dummy --disable-vsync --script tools/route_film.gd -- FRAMES "$shot"
    done
    python3 tools/route_review.py FRAMES REVIEW --revision LABEL

Choose a new directory for REVIEW. Keep the index with its media files.
"""

import argparse
from html import escape
import json
from math import ceil
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory


SHOTS = {
    "full": ("Full route", "One continuous take. The camera follows the body. Each exercise brings its own supports into view."),
    "steps": ("Walk to run", "Heel trails cover the last 1.25 seconds. The overhead grid stays fixed in world space as the camera moves. Watch for both feet leaving the floor."),
    "turn": ("Change direction", "The side camera and overhead grid keep their original orientation while the body turns."),
    "case": ("Pick up, carry and place", "The platform retracts before the first loaded step. Both detail cameras follow the handle centers. Watch the fingers through the approach and release."),
    "seat": ("Sit and stand", "Watch the hips settle as the feet remain on the ground."),
    "stairs": ("Stair edges", "Follow the leading toe on the way up and the heel on the way down."),
    "ladder": ("Ladder rungs", "Check the hand and foot supports during entry, the change of direction and the return to the floor."),
    "look": ("Head tracking", "Compare the head and the shoulder line as the head turns toward the target and returns to neutral."),
    "forms": ("One task, three bodies", "All three figures share the same identity, timing and case dimensions."),
}
FPS = 24


def capture(folder):
    data = json.loads((folder / "manifest.json").read_text())
    samples = data["samples"]
    total = ceil(data["duration"] * FPS) + 1
    if data["preview"] or data["fps"] != FPS or len(samples) != total:
        raise ValueError(f"Expected {total} full-rate samples in {folder}")
    for i, sample in enumerate(samples):
        time = min(i / FPS, data["duration"])
        if sample["frame"] != i or abs(sample["seconds"] - time) > .00001:
            raise ValueError(f"Unexpected time at {folder} frame {i}")
    return data


def highlight(shot, data):
    samples = data["samples"]
    if shot == "steps":
        flight = [s["frame"] for s in samples if s["both_airborne"]]
        if not flight:
            raise ValueError("No flight in the running study")
        return flight[len(flight) // 2]
    if shot == "case":
        return min(samples, key=lambda s: abs(s["left_curl"] - .5))["frame"]
    if shot == "seat":
        return min(samples, key=lambda s: s["pelvis_height"])["frame"]
    if shot in {"ladder", "stairs"}:
        return max(samples, key=lambda s: s["pelvis_height"])["frame"]
    return len(samples) // 2


def encode(source, target, total, rate=FPS):
    subprocess.run([
        "ffmpeg", "-nostdin", "-loglevel", "error", "-xerror", "-threads", "2",
        "-framerate", str(rate), "-i", str(source / "%04d.png"),
        "-vf", f"fps={FPS}", "-frames:v", str(total), "-threads", "2",
        "-c:v", "libx264", "-crf", "16", "-preset", "veryfast",
        "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(target),
    ], check=True)
    count = subprocess.check_output([
        "ffprobe", "-v", "error", "-count_frames", "-select_streams", "v:0",
        "-show_entries", "stream=nb_read_frames", "-of", "csv=p=0", str(target),
    ], text=True)
    if int(count) != total:
        raise ValueError(f"Expected {total} frames in {target}, decoded {count}")


def slow_motion(frames, review, reports):
    """Assemble a short quarter-speed reel from the actual captured PNGs."""
    cuts = []
    with TemporaryDirectory() as tmp:
        sequence = Path(tmp)
        count = 0
        for shot in ("steps", "turn", "case", "seat", "ladder"):
            data = reports[shot]
            centers = [data["still_frame"]]
            if shot == "case":
                centers = [round(e["time"] * FPS) for e in data["events"] if e["kind"] in ("grasp", "release")]
                if len(centers) != 2:
                    raise ValueError("The case study needs a grasp and a release")
            for center in centers:
                start = max(0, center - 10)
                end = min(center + 10, len(data["samples"]))
                cuts.append({"shot": shot, "first": start, "last": end - 1})
                for frame in range(start, end):
                    shutil.copyfile(frames / shot / f"{frame:04d}.png", sequence / f"{count:04d}.png")
                    count += 1
        encode(sequence, review / "slow.mp4", count * 4, FPS // 4)
    return cuts


def article(shot, data):
    title, text = SHOTS[shot]
    note = f'{data["person"]} · {data["build"]} · {data["duration"]:.2f} s'
    return f"""
<section id="{shot}">
<h2>{escape(title)}</h2>
<small>{escape(note)}</small>
<p>{escape(text)}</p>
<video controls playsinline muted preload="none" src="{shot}.mp4" poster="{shot}.png"
       data-frames="{len(data['samples'])}"></video>
<div class="controls">
<button data-step="-1">−1 frame</button>
<button data-step="1">+1 frame</button>
<button data-rate="0.25">¼ speed</button>
<button data-rate="1">Real time</button>
<a href="{shot}.png">Still · frame {data["still_frame"]}</a>
<a href="{shot}.mp4">MP4</a>
</div></section>"""


def write_index(review, reports, revision):
    links = " ".join(f'<a href="#{shot}">{escape(title)}</a>' for shot, (title, _) in SHOTS.items())
    content = "".join(article(key, data) for key, data in reports.items())
    page = f"""<!doctype html>
<html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>BTHumanoids · Movement studies</title>
<style>
body{{font:17px/1.5 system-ui,sans-serif;background:#0e1825;color:#ebf3fc;max-width:960px;margin:auto;padding:4vw}}
small{{color:#b8cada}}h1,h2,a{{color:#81ead6}}h1,h2{{line-height:1.2;margin-bottom:.3em}}
section{{margin:3em 0}}video{{display:block;width:100%;aspect-ratio:20/13;background:#1b2c3f}}
nav,.controls{{display:flex;align-items:center;gap:.6em 1em;flex-wrap:wrap;margin:1em 0}}
button{{color:#f7faff;background:#1b3349;border:1px solid #416385;border-radius:.32em;padding:.45em .75em;font:inherit;cursor:pointer}}
button:focus-visible,button:hover{{border-color:#81ead6}}p{{max-width:78ch}}
</style>
<small>BTHUMANOIDS &nbsp; / &nbsp; {escape(revision)}</small>
<h1>Movement studies</h1>
<p>Each film shows Godot poses at 24 frames per second. Play at normal speed, slow down or step one frame at a time.</p>
<nav>{links}</nav>
<p><a href="slow.mp4">Quarter-speed highlights</a> · <a href="manifest.json">Capture settings, timing and contacts</a></p>
{content}
<script>
for (const section of document.querySelectorAll('section')) {{
  const video = section.querySelector('video');
  for (const button of section.querySelectorAll('button')) {{
    button.onclick = () => {{
      if (button.dataset.rate) {{
        video.playbackRate = Number(button.dataset.rate);
        video.play();
      }} else {{
        video.pause();
        const step = () => {{
          const last = Number(video.dataset.frames) - 1;
          const frame = Math.min(last, Math.floor(video.currentTime * {FPS}));
          const next = Math.max(0, Math.min(last, frame + Number(button.dataset.step)));
          video.currentTime = (next + 0.5) / {FPS};
        }};
        if (video.readyState) step();
        else {{ video.addEventListener('loadedmetadata', step, {{once:true}}); video.load(); }}
      }}
    }};
  }}
}}
</script></html>"""
    (review / "index.html").write_text(page)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("frames", type=Path)
    parser.add_argument("review", type=Path)
    parser.add_argument("--revision", required=True)
    args = parser.parse_args()
    reviews = args.review
    reports = {shot: capture(args.frames / shot) for shot in SHOTS}
    reviews.mkdir(parents=True)
    for shot, data in reports.items():
        source = args.frames / shot
        data["still_frame"] = highlight(shot, data)
        data["movie"] = f"{shot}.mp4"
        shutil.copyfile(source / f'{data["still_frame"]:04d}.png', reviews / f"{shot}.png")
        encode(source, reviews / data["movie"], len(data["samples"]))
        print("Verified", data["movie"], flush=True)
    manifest = {
        "revision": args.revision, "shots": reports,
        "slow": {"movie": "slow.mp4", "speed": .25, "cuts": slow_motion(args.frames, reviews, reports)},
    }
    (reviews / "manifest.json").write_text(json.dumps(manifest, indent=2))
    write_index(reviews, reports, args.revision)
    print(reviews / "index.html")


if __name__ == "__main__":
    main()
