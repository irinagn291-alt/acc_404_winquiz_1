#!/usr/bin/env python3
"""Audit the locale and question parity in a built app and widget."""
from pathlib import Path
import hashlib
import json
import plistlib
import re
import sys
import unicodedata

app = Path(sys.argv[1])
required = {"en-US", "en-GB", "en-CA", "fr-CA", "en-AU", "de-DE", "fr-FR",
            "it-IT", "nl-NL", "ja-JP", "ko-KR", "sv-SE", "da-DK", "nb-NO", "fi-FI",
            "ar-SA", "zh-Hant", "pt-BR", "es"}
languages_needing_translation = required - {"en-US", "en-GB", "en-CA", "en-AU"}
shared_terms = {"duels", "clubs", "points", "correct", "question", "national", "online", "radioTitle",
                "tour3", "tour4", "tour11", "tour12",
                "eraGolden", "eraExpansion", "eraModern"}
expected_answers = "95fa48f56df66be54bdb080aa871a64ac29c2ed7853012afa61259bd13c1fc71"
expected_sources = "a43d5aa7981ccdda5ddd285f41b084677a69ad2455bc64e904812dab27617925"
expected = "WinQuiz 1".encode()
years = re.compile(r"(?<!\d)\d{4}(?!\d)")
localizable_options = {"Coin toss", "Penalty shoot-out", "Extra-time goal", "Goal in regulation",
                       "Goalkeeper", "Centre-back", "Right-back", "Left-back", "Striker", "Midfielder",
                       "First", "Second", "Third", "Fourth", "Golden Ball", "Silver Ball", "Bronze Ball",
                       "Fair Play Award"}
report = {"fallback": "en-US", "bundles": {}}

def compare_form(value):
    return "".join(char for char in unicodedata.normalize("NFC", value).casefold() if char.isalnum())

for bundle in [app, *sorted(app.glob("PlugIns/*.appex"))]:
    plist = plistlib.loads((bundle/"Info.plist").read_bytes())
    display = {p.parent.stem: plistlib.loads(p.read_bytes())["CFBundleDisplayName"]
               for p in bundle.glob("*.lproj/InfoPlist.strings")}
    assert plist["CFBundleDisplayName"].encode() == expected
    assert required <= display.keys(), (bundle, required - display.keys())
    assert all(value.encode() == expected for value in display.values()), bundle
    if bundle == app:
        assert plist["CFBundleDevelopmentRegion"] == "en-US"
        assert required <= set(plist["CFBundleLocalizations"])
    words = json.loads((bundle/"Palavras.json").read_text())
    bank = json.loads((bundle/"Perguntas.json").read_text())
    packs = json.loads((bundle/"Pacotes.json").read_text())
    keys = set(words["en-US"])
    ids = {card["id"] for card in bank}
    assert len(bank) == len(ids) == 240
    assert len({card["tour"] for card in bank}) == 12
    assert required <= words.keys(), (bundle, required - words.keys())
    assert len(packs) == 2
    for language in words:
        assert set(words[language]) == keys, (bundle, language, keys - words[language].keys())
        assert all(text.strip() for text in words[language].values()), (bundle, language)
        if language in languages_needing_translation:
            for key, text in words[language].items():
                if key not in shared_terms:
                    assert compare_form(text) != compare_form(words["en-US"][key]), (bundle, language, key)
        assert all(pack["name"].get(language) and set(pack["ids"]) <= ids for pack in packs)
        for card in bank:
            assert card["text"].get(language) and card["explanation"].get(language), (card["id"], language)
            choices = card["options"].get(language, [])
            assert len(choices) == len(set(choices)) == 4, (card["id"], language, choices)
            assert card["answer"] in range(4)
            if language in languages_needing_translation:
                for field in ("text", "explanation"):
                    english = card[field]["en-US"]
                    localized = card[field][language]
                    assert compare_form(localized) != compare_form(english), (card["id"], language, field)
                    assert set(years.findall(english)) <= set(years.findall(localized)), (card["id"], language, field)
                for localized, english in zip(choices, card["options"]["en-US"]):
                    if english in localizable_options:
                        assert compare_form(localized) != compare_form(english), (card["id"], language, english)
    stable = hashlib.sha256("\n".join(f"{q['id']}:{q['answer']}" for q in bank).encode()).hexdigest()
    sources = hashlib.sha256("\n".join(f"{q['id']}:{q['source']}:{q['checked']}" for q in bank).encode()).hexdigest()
    assert stable == expected_answers, bundle
    assert sources == expected_sources, bundle
    report["bundles"][bundle.name] = {
        "localizations": sorted(required),
        "catalogKeys": len(keys),
        "questionsPerLocale": len(ids),
        "eventPacksPerLocale": len(packs),
        "stableIDAndAnswerHash": stable,
        "stableSourceAndDateHash": sources,
        "englishFallbackFields": 0,
        "displayName": expected.decode()
    }
print(json.dumps(report, ensure_ascii=False, indent=2))
