#!/usr/bin/env python3
"""Print the free 一起愛睏 episodes as JSON, newest first, for shell_command.sleep_meditation_episodes.

Each item: label (menu text), title, url, minutes (or null), in_season (this month).
Falls back to the last good result when the feed cannot be read.
"""

import json
import sys
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime
from pathlib import Path

FEED = "https://feed.firstory.me/rss/user/ckgk7ej6h3uud081394y4caub"
HOST = "https://m.cdn.firstory.me/"
SERIES = "一起愛睏"
CACHE = Path(__file__).with_name("sleep_meditation_episodes.json")
ITUNES = "{http://www.itunes.com/dtds/podcast-1.0.dtd}"
SEASON_WORDS = {
    "winter": ("冬", "雪", "聖誕", "耶誕", "跨年", "新年"),
    "spring": ("春", "梅雨", "清明"),
    "summer": ("夏", "梅雨", "端午"),
    "autumn": ("秋",),
}


def minutes(raw):
    seconds = 0
    try:
        for part in raw.strip().split(":"):
            seconds = seconds * 60 + int(part)
    except (AttributeError, ValueError):
        return None
    return round(seconds / 60, 1)


def in_season(title, month):
    named = {s for s, words in SEASON_WORDS.items() if any(w in title for w in words)}
    return not named or list(SEASON_WORDS)[month % 12 // 3] in named


def fetch():
    with urllib.request.urlopen(FEED, timeout=20) as response:
        root = ET.fromstring(response.read())
    episodes = []
    for item in root.iter("item"):
        title = (item.findtext("title") or "").strip()
        enclosure = item.find("enclosure")
        url = enclosure.get("url", "") if enclosure is not None else ""
        if SERIES in title and "訂閱制" not in title and url.startswith(HOST):
            episodes.append({
                "label": title.replace("【Vitamind 一起愛睏】", "").strip()[:250],
                "title": title[:250],
                "url": url,
                "minutes": minutes(item.findtext(f"{ITUNES}duration")),
            })
    if not episodes:
        raise ValueError("no episodes in the feed")
    return episodes


def main():
    try:
        episodes = fetch()
        CACHE.write_text(json.dumps(episodes, ensure_ascii=False))
    except (OSError, ValueError, ET.ParseError) as error:
        print(f"feed failed, using the last good list: {error}", file=sys.stderr)
        episodes = json.loads(CACHE.read_text()) if CACHE.exists() else []
    month = datetime.now().month
    print(json.dumps([{**e, "in_season": in_season(e["title"], month)} for e in episodes], ensure_ascii=False))


if __name__ == "__main__":
    main()
