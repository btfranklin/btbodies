"""Build a portable wardrobe review from fixed-time Godot captures.

    for shot in walk lift contacts tails seat ladder layers; do
        godot --audio-driver Dummy --disable-vsync --script tools/wardrobe_film.gd -- FRAMES "$shot"
    done
    python3 tools/wardrobe_review.py FRAMES REVIEW --revision LABEL

Append preview to a Godot command to inspect framing. Use complete captures
and a new REVIEW directory to assemble the films.
"""

import argparse
from html import escape
import json
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory

from route_review import FPS, capture, encode


STUDIES = {
    "walk": ("Walking", "Follow four strides from the front to the rear. Compare the sleeves as the arms swing and the space between the coat tails and knees."),
    "lift": ("Lifting", "Trace the shoulder seam and waist through the squat, loaded hold and return. The case and handles follow the same path in all four panels."),
    "contacts": ("Gloves and soles", "Watch the glove close around the bar. The lower camera follows the boots as the wearer walks under load."),
    "tails": ("Coat motion", "The same coat follows the joints on the left and uses constrained panels on the right. Watch the hem on the turn and as the runner stops."),
    "seat": ("Sitting", "The second camera looks across the back of the seat during the descent, pause and rise."),
    "ladder": ("Climbing", "The side views follow a raised arm and the back of the coat during the ascent."),
    "layers": ("Layer inspection", "The middle view cuts away a section of the outer layer for inspection. The last camera shows the same wearer at a smaller projected height."),
}


def key_frame(shot, data):
    samples = data["samples"]
    if shot == "contacts":
        return round(next(e["time"] for e in data["events"] if e["kind"] == "grasp") * FPS)
    if shot == "tails":
        run = [s["frame"] for s in samples if s["action"] == "Run"]
        if not run:
            raise ValueError("The outerwear trial needs a running phase")
        return run[len(run) // 2]
    return len(samples) // 2


def feature(frames, review, reports):
    """Keep all samples for the main reel, including the lift's closing frame."""
    cuts = []
    with TemporaryDirectory() as tmp:
        timeline = Path(tmp)
        count = 0
        for shot in ("walk", "lift"):
            samples = reports[shot]["samples"]
            cuts.append({"shot": shot, "start_frame": count, "frames": len(samples)})
            for sample in samples:
                source = frames / shot / f"{sample['frame']:04d}.png"
                shutil.copyfile(source, timeline / f"{count:04d}.png")
                count += 1
        encode(timeline, review / "walk-lift.mp4", count)
    return cuts


def card(shot, data):
    title, intro = STUDIES[shot]
    info = f"{data['person']}  /  {data['build']}  /  {data['duration']:.2f} s"
    return f"""
<section id="{shot}">
<small>{escape(info)}</small>
<h2>{escape(title)}</h2>
<p>{escape(intro)}</p>
<video controls muted playsinline preload="none" poster="{shot}.png" src="{shot}.mp4"
       data-count="{len(data['samples'])}"></video>
<div class="controls">
<button data-step="-1">−1 frame</button>
<button data-step="1">+1 frame</button>
<button data-speed="0.25">¼ speed</button>
<button data-speed="1">Real time</button>
<a href="{shot}.png">Still · frame {data['still_frame']}</a>
<a href="{shot}.mp4">MP4</a>
</div></section>"""


def write_page(review, reports, revision):
    links = " ".join(f'<a href="#{key}">{escape(title)}</a>' for key, (title, _) in STUDIES.items())
    content = "".join(card(key, data) for key, data in reports.items())
    page = f"""<!doctype html>
<html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>BTHumanoids · Clothing in motion</title>
<style>
body{{margin:auto;padding:4vw;max-width:1152px;font:17px/1.5 system-ui,sans-serif;background:#0e1825;color:#ebf3fc}}
h1,h2{{line-height:1.12;margin:.3em 0}}h1{{font-size:clamp(2.2rem,6vw,4.5rem)}}
a,small{{color:#81ead6}}nav,.controls{{display:flex;align-items:center;gap:.65em 1em;flex-wrap:wrap;margin:1em 0}}
p{{max-width:75ch}}section{{margin-top:3em;padding-top:1em;border-top:1px solid #39526b}}
video{{display:block;width:100%;aspect-ratio:1152/656;background:#1b2c3f}}
button{{background:#1b3349;color:white;border:1px solid #4e6e83;border-radius:.3em;padding:.5em .75em;cursor:pointer;font:inherit}}
button:focus-visible,button:hover{{border-color:#81ead6}}small{{letter-spacing:.05em}}
</style>
<small>BTHUMANOIDS &nbsp; / &nbsp; {escape(revision)}</small>
<h1>Clothing in motion</h1>
<p>Each comparison uses one build of BTHumanoids and the same wearer in all panels.
Godot sampled each pose at 24 frames per second.</p>
<p><a href="walk-lift.mp4">Watch the walk and lift together</a> · <a href="manifest.json">Camera, wardrobe and timing data</a></p>
<nav>{links}</nav>{content}
<script>
for (const section of document.querySelectorAll("section")) {{
  const player = section.querySelector("video");
  for (const button of section.querySelectorAll("button")) {{
    button.onclick = () => {{
      if (button.dataset.speed) {{
        player.playbackRate = Number(button.dataset.speed);
        player.play();
        return;
      }}
      player.pause();
      const step = () => {{
        const last = Number(player.dataset.count) - 1;
        const current = Math.min(last, Math.floor(player.currentTime * {FPS}));
        const next = Math.max(0, Math.min(last, current + Number(button.dataset.step)));
        player.currentTime = (next + 0.5) / {FPS};
      }};
      if (player.readyState) step();
      else {{ player.addEventListener("loadedmetadata", step, {{once:true}}); player.load(); }}
    }};
  }}
}}
</script></html>"""
    (review / "index.html").write_text(page, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("frames", type=Path)
    parser.add_argument("review", type=Path)
    parser.add_argument("--revision", required=True)
    args = parser.parse_args()
    reports = {shot: capture(args.frames / shot) for shot in STUDIES}
    args.review.mkdir(parents=True)
    for shot, data in reports.items():
        source = args.frames / shot
        data["still_frame"] = key_frame(shot, data)
        data["movie"] = f"{shot}.mp4"
        shutil.copyfile(source / f"{data['still_frame']:04d}.png", args.review / f"{shot}.png")
        encode(source, args.review / data["movie"], len(data["samples"]))
        print("Verified", data["movie"], flush=True)
    manifest = {
        "revision": args.revision, "shots": reports,
        "feature": {"movie": "walk-lift.mp4", "cuts": feature(args.frames, args.review, reports)},
    }
    (args.review / "manifest.json").write_text(json.dumps(manifest, indent=2))
    write_page(args.review, reports, args.revision)
    print(args.review / "index.html")


if __name__ == "__main__":
    main()
