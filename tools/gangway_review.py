"""Assemble an offline review from gangway_film, measure_supports and support_trials."""

import argparse
import json
import shutil
import subprocess
from fractions import Fraction
from pathlib import Path
from tempfile import TemporaryDirectory

from PIL import Image

VIEWS = {
    "landing": "Crossing", "boots": "Boots", "contacts": "Pivots",
    "brake": "Braking", "placement": "Placement", "rail": "Rail",
    "opening": "Opening", "route": "Course", "overhead": "Overhead",
}
CAST = [f"{i:02}" for i in range(25)]


def verify(movie, frames):
    raw = subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-count_frames",
        "-show_entries", "stream=width,height,avg_frame_rate,nb_read_frames",
        "-of", "json", movie,
    ])
    stream, = json.loads(raw)["streams"]
    if ((stream["width"], stream["height"]) != (880, 570)
            or Fraction(stream["avg_frame_rate"]) != 24
            or int(stream["nb_read_frames"]) != frames):
        raise ValueError(f"Unexpected movie {movie}: {stream}")


def encode(sequence, movie, frames):
    subprocess.run([
        "ffmpeg", "-nostdin", "-loglevel", "error", "-xerror", "-threads", "1",
        "-framerate", "24", "-i", sequence, "-frames:v", str(frames),
        "-c:v", "libx264", "-threads", "2", "-preset", "veryfast",
        "-crf", "16", "-pix_fmt", "yuv420p", "-movflags", "+faststart", movie,
    ], check=True)
    verify(movie, frames)


def films(source, out):
    with TemporaryDirectory() as temp:
        sequence = Path(temp) / "clips.txt"
        with sequence.open("w") as files:
            for person in CAST:
                movie = out / f"{person}.mp4"
                encode(source / person / "%03d.png", movie, 48)
                path = str(movie.resolve()).replace("'", "'\\''")
                print(f"file '{path}'", file=files)
        subprocess.run([
            "ffmpeg", "-loglevel", "error", "-f", "concat", "-safe", "0",
            "-i", sequence, "-c", "copy", "-movflags", "+faststart", out / "crossings.mp4",
        ], check=True)
    verify(out / "crossings.mp4", 25 * 48)
    encode(source / "00/take-%03d.png", out / "handoff.mp4", 240)
    frames = len(list((source / "00").glob("route-*.png")))
    if frames:
        encode(source / "00/route-%03d.png", out / "journey.mp4", frames)


def plates(source, out):
    for view in VIEWS:
        sheet = Image.new("RGB", (3300, 2140), "#101d29")
        for i, person in enumerate(CAST):
            frame = source / person / f"{view}.png"
            with Image.open(frame) as pair:
                if pair.size != (880, 570):
                    raise ValueError(f"Unexpected size for {frame}")
                for start in (12, 444):
                    panel = pair.crop((start, 46, start + 424, 526))
                    colors = panel.getcolors(64)
                    if colors is not None and len(colors) < 10:
                        raise ValueError(f"Empty panel in {frame}")
                sheet.paste(pair.resize((660, 428), Image.Resampling.LANCZOS),
                            (660 * (i % 5), 428 * (i // 5)))
            shutil.copyfile(frame, out / f"{person}-{view}.png")
        sheet.save(out / f"{view}.jpg", quality=94, subsampling=0)


PAGE = """<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>BTHumanoids · The gangway</title>
<style>
*{box-sizing:border-box}body{background:#0b1520;color:#ecf2f4;margin:3vw auto;padding:0 3vw;
max-width:1220px;font:16px/1.55 system-ui,sans-serif}h1{font-size:clamp(34px,5vw,64px);
line-height:1;margin:15px 0}h2{font-size:24px;margin:2em 0 .5em}p{max-width:77ch;color:#bacad4}
a,b{color:#85e1ce}aside{color:#ffca83;letter-spacing:.14em;font-weight:600;font-size:13px}
section{border-top:1px solid #334758;margin:2em 0;padding-top:1em}
button,select,a.pill{cursor:pointer;font:inherit;background:#1c3244;color:#fff;
border:1px solid #355266;padding:7px 12px;margin:3px 2px;border-radius:6px;text-decoration:none;
display:inline-block}button:hover,a.pill:hover,button[aria-pressed=true]{color:#081d2a;background:#87e0cd}
video,img{display:block;width:100%;height:auto;margin:1em auto}video,#pair{max-width:880px}
#grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:7px}
#grid img{margin:0}#grid a:hover{outline:2px solid #87e0cd}table{width:100%;border-collapse:collapse;
font-variant-numeric:tabular-nums}td,th{text-align:left;border-bottom:1px solid #2c4254;padding:7px}
.scroll{overflow:auto}small{color:#bad0dd}#player{margin:0 auto;max-width:880px}
</style>
<aside>BTHUMANOIDS &nbsp; / &nbsp; ENVIRONMENTAL INTERACTION</aside>
<h1>The gangway</h1>
<p>One foot on a ramp, the other on a rolling deck. Compare 25 workers on the same assignment.
The <span style="color:#ffca83">stationary deck</span> is on the left and the
<b>moving deck</b> on the right. Both views share a clock, camera and load.</p>
<nav>@FILMS@ <a class="pill" href="#people">Inspect the cast</a>
<a class="pill" href="cast/index.html">Walk and lift</a></nav>
<div id="player"><video controls muted playsinline preload="metadata" poster="00-landing.png"
src="handoff.mp4"></video>
<button onclick="step(-1)">−1 frame</button><button onclick="step(1)">+1 frame</button>
<button onclick="video.playbackRate=0.25">¼ speed</button>
<button onclick="video.playbackRate=1">1×</button>
<a id="file" href="handoff.mp4">Open movie</a></div>
<section id="people"><aside>01 &nbsp; / &nbsp; CONTACTS</aside>
<h2>Inspect a worker</h2>
<select aria-label="Person" id="person">@PEOPLE@</select>
<button onclick="move(-1)">Previous</button><button onclick="move(1)">Next</button>
<button onclick="play(person.value+'.mp4')">Watch crossing</button>
<div>@BUTTONS@</div>
<a id="open"><img id="pair" alt="Paired views of the selected worker"></a>
<div class="scroll"><table><thead><tr><th>Moving deck</th><th>Time</th><th>Right foot</th>
<th>Left foot</th><th>Case owner</th><th>Grip error R / L</th></tr></thead><tbody></tbody></table></div>
<p>Amber marks the right pivot and teal marks the left. The stems show the support normals.
Errors in millimetres refer to locked grips. A dash means the hand is free.
The opening view removes the handrail for the return stop.</p></section>
<aside>02 &nbsp; / &nbsp; PORT 00–24</aside>
<h2 id="title"></h2><p>Choose a tile for a full-size pair. <a id="sheet">Open the 5 × 5 sheet</a></p>
<div id="grid"></div>
<section><aside>03 &nbsp; / &nbsp; EVIDENCE</aside>
<p>World 2857927792 · Godot 4.8 · GL Compatibility · 24 fps.
The baseline predates moving supports. The <a href="cast/index.html">walk and lift review</a>
compares the two builds. The deck trials isolate platform motion within the new build.</p>
<p><a href="contacts.json">120 Hz survey</a> &nbsp; <a href="variants.json">200 trials</a>
&nbsp; <a href="sole.json">Surface readback</a> @EXTRA@</p></section>
<script>
const by=id=>document.getElementById(id),video=document.querySelector('video'),person=by('person');
const records=@RECORDS@, labels=@LABELS@;
let current='landing';
function play(file){
 video.src=file;by('file').href=file;video.play();video.scrollIntoView({block:'center'});
}
function step(n){video.pause();video.currentTime=(Math.round(video.currentTime*24)+n)/24}
function move(n){person.selectedIndex=(person.selectedIndex+25+n)%25;show()}
function show(){
 const id=person.value, file=id+'-'+current+'.png';
 by('pair').src=by('open').href=file;
 const marks=records[id], row=(key,label)=>{
  const m=marks[key], feet=m.feet.map(f=>'<td>'+f.support+' · '+f.pivot+'</td>').join('');
  const errors=m.feet.map(f=>f.grip_mm===null?'—':f.grip_mm.toFixed(3)).join(' / ');
  return '<tr><td>'+label+'</td><td>'+m.time_s.toFixed(3)+' s</td>'+feet+'<td>'+m.owner+'</td><td>'+errors+'</td></tr>';
 };
 document.querySelector('tbody').innerHTML=row('seam','Landing')+row('brake','Brake')+
 row('release','Release')+row('rail','Rail')+row('opening','Opening');
}
function choose(view){
 current=view;show();by('title').textContent=labels[view];by('sheet').href=view+'.jpg';
 document.querySelectorAll('[data-view]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.view===view));
 by('grid').replaceChildren();
 for(const id of Object.keys(records).sort()){
  const a=document.createElement('a'), img=document.createElement('img');
  img.src=id+'-'+view+'.png';img.alt='port/'+id;a.href='#people';
  a.onclick=()=>{person.value=id;show()};a.appendChild(img);by('grid').appendChild(a);
 }
}
person.onchange=show;choose(current);
</script></html>"""


def index(out):
    trials = json.loads((out / "variants.json").read_text())
    selected = {}
    for person in CAST:
        variants = trials[f"port/{person}"]
        if len(variants) != 8:
            raise ValueError(f"Incomplete trials for {person}")
        stops = {v["rail"]: v["marks"] for v in variants if v["moving"] and v["loaded"]}
        selected[person] = dict(stops[True], opening=stops[False]["rail"])
    movies = {"handoff": "Key moments", "journey": "Full route", "crossings": "All 25 crossings"}
    page = PAGE.replace("@FILMS@", "".join(
        f"""<button onclick="play('{name}.mp4')">{title}</button>"""
        for name, title in movies.items() if (out / f"{name}.mp4").exists()))
    page = page.replace("@PEOPLE@", "".join(
        f'<option value="{p}">port/{p}</option>' for p in CAST))
    page = page.replace("@BUTTONS@", "".join(
        f"""<button data-view="{key}" onclick="choose('{key}')">{value}</button>"""
        for key, value in VIEWS.items()))
    page = page.replace("@LABELS@", json.dumps(VIEWS)).replace("@RECORDS@", json.dumps(selected))
    files = {"review.txt": "Findings", "performance/README.md": "Crowd trials"}
    files.update({f"workshop{i}.png": name for i, name in enumerate(
        ("Workshop", "Obstacle course", "Shelter drill", "Distant rail", "Deck loss", "Narrow turn", "Wide turn"))})
    page = page.replace("@EXTRA@", " ".join(f' · <a href="{key}">{label}</a>'
                                           for key, label in files.items() if (out / key).is_file()))
    (out / "index.html").write_text(page, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True)
    for name in ("contacts.json", "variants.json", "sole.json"):
        shutil.copyfile(args.work / name, args.output / name)
    plates(args.work / "render", args.output)
    films(args.work / "render", args.output)
    index(args.output)


if __name__ == "__main__":
    main()
