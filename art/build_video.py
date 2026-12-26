"""Schneidet das Gameplay-Video (Full HD, 60 Bilder) aus den Szenen von dev/video.tscn.
Aufruf: python art/build_video.py ORDNER_MIT_AVIS ZIEL.mp4   (braucht ffmpeg im Pfad)
"""
import pathlib, shutil, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
src, out = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve()
# Szene, Start, Dauer, Text
CUTS = [
    ("titel", 0.4, 2.4, ""),
    ("fuss", 0.4, 3.8, "Du fängst klein an: Schrott sammeln"),
    ("fuss", 10.8, 8.5, "Verkaufen und das erste Fahrzeug holen"),
    ("stapler", 8.6, 8.8, "Ganze Autos in die Presse"),
    ("magnet", 2.4, 6.6, "Mit dem Magneten geht es richtig los"),
    ("magnet", 18.0, 7.0, "Upgrades kaufen, noch mehr verdienen"),
    ("spaet", 1.5, 7.5, "Vom Schrottplatz bis ins Geheimlabor"),
    ("titel", 2.8, 2.8, "Und jetzt zu zweit!"),
    ("koop_fuss", 0.4, 5.0, "Zwei Spieler, eine Firma"),
    ("koop", 1.6, 6.6, "Lauft ihr auseinander, teilt sich das Bild"),
    ("koop", 15.0, 8.5, "Gemeinsames Geld, eigene Ladung"),
    ("koop_spaet", 1.5, 9.0, "Einer im Labor, einer am Raumhafen"),
    ("koop_rakete", 1.0, 7.7, "Das große Ziel: die Mondrakete"),
]
END = 3.0
shutil.copy(r"C:\Windows\Fonts\segoeuib.ttf", src / "font.ttf")
args, graph, joined = [], [], ""
for i, (name, start, length, text) in enumerate(CUTS):
    args += ["-ss", str(start), "-t", str(length), "-i", f"{name}.avi"]
    v = f"[{i}:v]setpts=PTS-STARTPTS,fps=60,format=yuv420p,setsar=1"
    if text:
        (src / f"t{i}.txt").write_text(text, encoding="utf-8")
        v += (f",drawtext=fontfile=font.ttf:textfile=t{i}.txt:fontsize=46:fontcolor=white:box=1:boxcolor=0x10131f@0.82"
              ":boxborderw=19:x=(w-text_w)/2:y=31")
    graph.append(v + f"[v{i}]")
    graph.append(f"[{i}:a]asetpts=PTS-STARTPTS,aresample=48000,aformat=channel_layouts=stereo,afade=t=in:d=0.08,"
                 f"afade=t=out:st={length - 0.15}:d=0.15,apad,atrim=0:{length}[a{i}]")
    joined += f"[v{i}][a{i}]"
n = len(CUTS)
args += ["-loop", "1", "-t", str(END), "-i", str(ROOT / "ui/titel.jpg"), "-loop", "1", "-t", str(END), "-i", str(ROOT / "ui/logo.png"),
         "-f", "lavfi", "-t", str(END), "-i", "anullsrc=r=48000:cl=stereo"]
graph += [f"[{n}:v]scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080,eq=brightness=-0.12[bg]", f"[{n + 1}:v]scale=-1:516[lo]",
          f"[bg][lo]overlay=84:240,fps=60,format=yuv420p,setsar=1,fade=t=in:d=0.4,fade=t=out:st={END - 0.5}:d=0.5[v{n}]"]
joined += f"[v{n}][{n + 2}:a]"
graph.append(f"{joined}concat=n={n + 1}:v=1:a=1[v][ac]")
graph.append("[ac]loudnorm=I=-18:TP=-2,aresample=48000[a]")
subprocess.run(["ffmpeg", "-v", "error", "-y", *args, "-filter_complex", ";".join(graph), "-map", "[v]", "-map", "[a]",
                "-c:v", "libx264", "-preset", "slow", "-crf", "19", "-maxrate", "24M", "-bufsize", "48M", "-profile:v", "high", "-level", "4.2",
                "-pix_fmt", "yuv420p", "-color_range", "tv", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", str(out)], cwd=src, check=True)
