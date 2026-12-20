"""Encodes the SKILLS clip clips/rolls.ivf from its take, Captures/first_person_rolling/rolls.mkv.

The take is filmed by E:/tmp/demo/rec.ps1 with First Person Rolling's take, E:/tmp/fproll/film/take.cfg (its "rolls" REC: a
forward roll, back flip, side roll, a roll kick, a Dash Roll kick on E-Day EDAY01, 1920x1080, the demo loadout). The encode is Meteor
Smash's (meteor_smash/tools/make_clips.py) and pda_themes/docs/skills.md's: VP8 in IVF, 30 fps, 960 wide, no sound.

Run from E:/M.Doom: python Addons/CUSTOM/first_person_rolling/tools/make_clips.py
"""
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TAKE = os.path.join(HERE, "..", "..", "..", "Captures", "first_person_rolling", "rolls.mkv")
OUT = os.path.join(HERE, "clips", "rolls.ivf")

LOOK = "fps=30,scale=960:-2:flags=lanczos:out_color_matrix=bt601:out_range=tv,format=yuv420p"
VP8 = ["-c:v", "libvpx", "-b:v", "1500k", "-crf", "12", "-auto-alt-ref", "0", "-lag-in-frames", "0", "-f", "ivf"]


def main():
    ffmpeg = shutil.which("ffmpeg") or (sys.argv[1] if len(sys.argv) > 1 else None)
    if not ffmpeg:
        sys.exit("ffmpeg not found: put it on PATH or pass its path")
    if not os.path.exists(TAKE):
        sys.exit("no take at " + os.path.normpath(TAKE))

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    subprocess.run([ffmpeg, "-v", "error", "-y", "-i", TAKE, "-an", "-vf", LOOK] + VP8 + [OUT], check=True)
    print("wrote", os.path.normpath(OUT), os.path.getsize(OUT), "bytes")


if __name__ == "__main__":
    main()
