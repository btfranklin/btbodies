"""Build a portable machine review from Godot renders.

    for shot in lineup drives heads mixed damage shared; do
        godot --audio-driver Dummy --disable-vsync --script tools/mechanism_film.gd -- FRAMES "$shot"
    done
    python3 tools/mechanism_review.py FRAMES REVIEW --revision LABEL

Append preview to a Godot command to check the framing. Use full captures
and a new REVIEW directory for the review. Requires Pillow, ffmpeg and ffprobe.
"""

import argparse
from html import escape
import json
from pathlib import Path
import shutil

from PIL import Image

from route_review import FPS, capture, encode


FAMILIES = ("generated", "hydraulic", "rotary", "linkage")
STUDIES = {
    "drives": "Follow the left elbow and knee through the reach, squat, lift, loaded steps and release. The two cameras track the joints independently.",
    "heads": "The ten BTFaces layouts track two targets while the camera moves around the shoulders. Inspect the moving parts at the base of each head.",
    "mixed": "Compare mechanical replacements on the human and skeleton with a human arm and skeletal leg on the machines. Follow the grip and the planted foot.",
    "damage": "The machines walk where their limbs allow it. The last machine stays in a supported pose. Read the available actions below each view.",
    "shared": "All three bodies have the same build, timing and case dimensions. Each has an animated BTFaces head.",
}


def lineup(source):
    data = json.loads((source / "manifest.json").read_text())
    if data["preview"] or len(data["samples"]) != 20 or data["resolution"] != [1408, 552]:
        raise ValueError("Expected five complete rows of each machine family")
    for family in FAMILIES:
        rows = [sample for sample in data["samples"] if sample["family"] == family]
        if [row["row"] for row in rows] != list(range(5)):
            raise ValueError(f"Incomplete lineup for {family}")
        for row in rows:
            people = row["people"]
            expected = [f"port/{5 * row['row'] + i:02d}" for i in range(5)]
            if [p["person"] for p in people] != expected:
                raise ValueError(f"Wrong identities in {row['file']}")
            if family != "generated" and any(p["machine"]["frame"] != family for p in people):
                raise ValueError(f"Wrong machine frame in {row['file']}")
    return data


def sheets(source, review, data):
    data["sheets"] = {}
    for family in FAMILIES:
        sheet = Image.new("RGB", (1408, 552 * 5))
        for row in data["samples"]:
            if row["family"] == family:
                with Image.open(source / row["file"]) as image:
                    if list(image.size) != data["resolution"]:
                        raise ValueError(f"Unexpected dimensions in {row['file']}")
                    sheet.paste(image, (0, 552 * row["row"]))
        name = f"{family}.png"
        sheet.save(review / name)
        data["sheets"][family] = name


def poster(shot, data):
    if shot == "drives":
        grasp = next(e for e in data["events"] if e["kind"] == "grasp")
        return round(grasp["time"] * FPS)
    return len(data["samples"]) // 2


def card(shot, data):
    slow = '<a href="slow.mp4">Quarter-speed MP4</a>' if shot == "drives" else ""
    return f"""
<section id="{shot}">
<small>{data['person']} &nbsp; / &nbsp; {data['build']} &nbsp; / &nbsp; {data['duration']:.2f} s</small>
<h2>{escape(data['task'])}</h2>
<p>{STUDIES[shot]}</p>
<video controls muted playsinline preload="none" poster="{shot}.png" src="{shot}.mp4"
       data-count="{len(data['samples'])}"></video>
<div>
<button data-step="-1">−1 frame</button>
<button data-step="1">+1 frame</button>
<button data-speed="0.25">¼ speed</button>
<button data-speed="1">Real time</button>
<a href="{shot}.png">Still · frame {data['still_frame']}</a>
<a href="{shot}.mp4">MP4</a>
{slow}
</div></section>"""


def write_page(review, reports, revision):
    links = " ".join(f'<a href="#{key}">{escape(reports[key]["task"])}</a>' for key in STUDIES)
    content = "".join(card(key, reports[key]) for key in STUDIES)
    options = "".join(f"<option>port/{n:02d}</option>" for n in range(25))
    panels = "".join(
        f'<figure><figcaption><a href="{family}.png">{family.capitalize()} · all 25</a></figcaption>'
        f'<div class="crop"><img alt="{family.capitalize()} frame" src="{family}.png"></div></figure>'
        for family in FAMILIES
    )
    page = f"""<!doctype html>
<html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>BTHumanoids · Machine studies</title>
<style>
body{{margin:auto;padding:4vw;max-width:1160px;font:17px/1.5 system-ui,sans-serif;background:#0e1825;color:#ebf3fc}}
h1,h2{{line-height:1.12;margin:.3em 0}}h1{{font-size:clamp(2.2rem,6vw,4.5rem)}}
a,small{{color:#81ead6}}nav,section>div{{display:flex;align-items:center;gap:.65em 1em;flex-wrap:wrap;margin:1em 0}}
p{{max-width:75ch}}section{{margin-top:3em;padding-top:1em;border-top:1px solid #39526b}}
video{{display:block;width:100%;aspect-ratio:1408/784;background:#1b2c3f}}
button,select{{background:#1b3349;color:white;border:1px solid #4e6e83;border-radius:.3em;padding:.5em .75em;cursor:pointer;font:inherit}}
button:focus-visible,button:hover{{border-color:#81ead6}}small{{letter-spacing:.05em}}
figure{{margin:0}}figcaption{{margin-bottom:.5em}}
.crop{{width:272px;height:498px;overflow:hidden}}img{{transform:translate(-8px,-44px)}}
</style>
<small>BTHUMANOIDS &nbsp; / &nbsp; {escape(revision)}</small>
<h1>Machine studies</h1>
<nav>{links} <a href="manifest.json">Capture data</a></nav>
<section id="lineup"><h2>One identity, three frame families</h2>
<p>The first panel uses the generated frame. The other three fix the family and let the seed choose compatible parts.
Compare the same proportions, bare head mount, finish and stride phase. Open a sheet to see all 25 identities.</p>
<div><label>Identity &nbsp; <select>{options}</select></label>
<button id="prev">Previous</button><button id="next">Next</button></div>
<div>{panels}</div></section>
{content}
<script>
const chooser = document.querySelector("select");
function show(offset) {{
  const i = (chooser.selectedIndex + offset + 25) % 25;
  chooser.selectedIndex = i;
  for (const img of document.querySelectorAll(".crop img")) {{
    img.style.transform = "translate(" + (-8 - i % 5 * 280) + "px," + (-44 - Math.floor(i / 5) * 552) + "px)";
  }}
}}
chooser.onchange = () => show(0);
document.querySelector("#prev").onclick = () => show(-1);
document.querySelector("#next").onclick = () => show(1);
show(0);
for (const player of document.querySelectorAll("video")) {{
  for (const button of player.parentElement.querySelectorAll("button")) {{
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
    reports = {"lineup": lineup(args.frames / "lineup")}
    reports.update({shot: capture(args.frames / shot) for shot in STUDIES})
    if len({actor["head"] for actor in reports["heads"]["cast"]}) != 10:
        raise ValueError("Expected ten different robot head layouts")
    args.review.mkdir(parents=True)
    sheets(args.frames / "lineup", args.review, reports["lineup"])
    for shot in STUDIES:
        data = reports[shot]
        source = args.frames / shot
        data["still_frame"] = poster(shot, data)
        data["movie"] = f"{shot}.mp4"
        shutil.copyfile(source / f"{data['still_frame']:04d}.png", args.review / f"{shot}.png")
        encode(source, args.review / data["movie"], len(data["samples"]))
        print("Verified", data["movie"], flush=True)
    total = len(reports["drives"]["samples"]) * 4
    encode(args.frames / "drives", args.review / "slow.mp4", total, FPS // 4)
    manifest = {
        "revision": args.revision, "shots": reports,
        "slow": {"movie": "slow.mp4", "source": "drives", "frames": total, "speed": 0.25},
    }
    (args.review / "manifest.json").write_text(json.dumps(manifest, indent=2))
    write_page(args.review, reports, args.revision)
    print(args.review / "index.html")


if __name__ == "__main__":
    main()
