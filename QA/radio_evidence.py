#!/usr/bin/env python3
"""Collect original simulator attachments and build one review sheet."""
from pathlib import Path
import json
import shutil
import sys

from PIL import Image, ImageDraw, ImageFont

APP = Path(__file__).resolve().parents[1]
OUT = APP / "Evidence" / "Radio-review"
DARK = "#142f28"
PAPER = "#f4ead1"
SCREENS = {
    "home-en-US-live": "home",
    "radio-01-entry": "entry",
    "radio-02-question": "question",
    "radio-03-handoff": "handoff",
    "radio-04-second-player": "second-player",
    "radio-05-result": "result",
    "radio-06-newspaper": "newspaper",
    "radio-07-timed-dial": "timed-dial",
    "tier-entry-de-DE": "entry-de-DE",
    "tier-entry-ja-JP": "entry-ja-JP",
    "tier-question-de-DE": "question-de-DE",
    "tier-question-ja-JP": "question-ja-JP",
    "onboarding-00-after-skip": "home-after-skip",
    "winquiz-name-settings": "settings-name",
    "11-widget-small": "widget-name",
    "onboarding-01-ticket": "intro-ticket",
    "onboarding-02-sides": "intro-two-tickets",
    "onboarding-03-question": "intro-question",
    "onboarding-04-real-duel": "intro-first-playable-question",
}

def collect(label, device):
    run = APP / "Evidence" / label
    root = run / "Attachments"
    tests = json.loads((root / "manifest.json").read_text())
    target = OUT / device
    target.mkdir(parents=True, exist_ok=True)
    for test in tests:
        for record in test.get("attachments", []):
            human = record.get("suggestedHumanReadableName", "")
            for prefix, filename in SCREENS.items():
                if human.startswith(prefix + "_") and human.endswith(".png"):
                    shutil.copyfile(root / record["exportedFileName"], target / f"{filename}.png")
    for name in ("launch-screen.png", "onboarding-reverse-intermediate.png"):
        if (run / name).exists():
            shutil.copyfile(run / name, target / name)
    for video_name in ("onboarding-morph.mov", "onboarding-raw.mov"):
        video = run / video_name
        if video.exists():
            shutil.copyfile(video, target / video.name)
            break

def font(size, bold=False):
    name = "Arial Bold.ttf" if bold else "Arial.ttf"
    return ImageFont.truetype(f"/System/Library/Fonts/Supplemental/{name}", size=size)

def board(devices=("iPhone", "iPad")):
    screens = [
        ("home", "Play and daily progress"),
        ("entry", "Duel entry"),
        ("question", "Question ticket"),
        ("handoff", "Pass the device"),
        ("result", "Scoreboard and review"),
        ("newspaper", "Sports desk note"),
    ]
    stages = [
        ("intro-ticket", "One ticket"),
        ("intro-two-tickets", "Two competitors"),
        ("intro-question", "The ticket becomes a question"),
    ]
    if (OUT / "iPhone" / "onboarding-reverse-intermediate.png").exists():
        stages.insert(2, ("onboarding-reverse-intermediate", "Midway through a reverse swipe"))
    width = 1980
    margin = 47
    gutter = 18
    tile_width = (width - 2 * margin - (len(screens) - 1) * gutter) // len(screens)
    tile_height = 575
    labels = (*devices, "Onboarding · iPhone")
    rows = [(label, 141 + index * 640) for index, label in enumerate(labels)]
    canvas = Image.new("RGB", (width, 790 + len(devices) * 640), PAPER)
    draw = ImageDraw.Draw(canvas)
    draw.rectangle((0, 0, width, 107), fill=DARK)
    draw.text((margin, 20), "WinQuiz 1  /  Derby Radio", font=font(43, True), fill=PAPER)
    draw.text((margin, 73), "Live simulator captures · en-US", font=font(19), fill="#efd081")

    def place(device, name, title, x, y, w):
        source = OUT / device / f"{name}.png"
        if not source.exists():
            raise FileNotFoundError(source)
        picture = Image.open(source).convert("RGB")
        picture.thumbnail((w - 4, tile_height - 34), Image.Resampling.LANCZOS)
        at = (x + (w - picture.width) // 2, y + 36)
        draw.rectangle((at[0] - 1, at[1] - 1, at[0] + picture.width, at[1] + picture.height), outline="#b2a581")
        canvas.paste(picture, at)
        draw.text((x, y), title, font=font(19, True), fill=DARK)

    for index, (category, top) in enumerate(rows):
        draw.text((margin, top), category, font=font(28, True), fill=DARK)
        draw.line((margin, top + 39, width - margin, top + 39), fill="#a88a53", width=1)
        if index < len(devices):
            for column, (key, title) in enumerate(screens):
                place(category, key, title, margin + column * (tile_width + gutter), top + 48, tile_width)
        else:
            stage_width = (width - 2 * margin - (len(stages) - 1) * gutter) // len(stages)
            for column, (key, title) in enumerate(stages):
                place("iPhone", key, title, margin + column * (stage_width + gutter), top + 50, stage_width)
    canvas.save(OUT / "overview.png", optimize=True)

if __name__ == "__main__":
    labels = sys.argv[1:] or ["Quality-iPhone", "Quality-iPad"]
    if len(labels) != 2:
        raise SystemExit("Pass the evidence labels for iPhone and iPad")
    for label, device in zip(labels, ["iPhone", "iPad"]):
        collect(label, device)
    board()
