#!/usr/bin/env python3
"""Print the podcast's bedtime-suitable episodes as JSON, newest first, for shell_command.sleep_meditation_episodes.

Each item: label (menu text), title, url, minutes (or null), series (一起愛睏, shown in the menu),
random (may be chosen at random this month).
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
RANDOM_MINUTES = (5, 35)
# Talk, promotion, and Cantonese versions of Mandarin episodes.
SKIP_WORDS = ("聊聊", "試聽", "訂閱制", "邀請", "預告", "公告", "廣東話")
DAYTIME_WORDS = (
    "晨間", "早安", "早晨", "早上", "清晨", "起床", "賴床", "通勤", "跑步", "散步", "開會", "會議", "面試", "上台",
    "讀書", "學測", "考生", "打卡", "提神", "工作冥想", "工作充電", "開工", "飲食", "進食", "好好吃飯", "洗碗", "飛機", "專注", "集中精神", "心流",
    "排隊", "午休", "泡澡", "泡杯茶",
)
SITUATION_WORDS = ("失戀", "悲傷", "孕", "經痛", "經前", "生理期", "新手父母", "不舒服", "不適", "頭痛", "詐騙", "求職")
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
        series = SERIES in title
        unsuitable = any(w in title for w in SKIP_WORDS) or (
            not series and "睡前" not in title and any(w in title for w in DAYTIME_WORDS)
        )
        if url.startswith(HOST) and not unsuitable:
            episodes.append({
                "label": title.replace("【Vitamind 一起愛睏】", "").strip()[:250],
                "series": series,
                "title": title[:250],
                "url": url,
                "minutes": minutes(item.findtext(f"{ITUNES}duration")),
            })
    if not episodes:
        raise ValueError("no episodes in the feed")
    return episodes


def random_ok(episode, month):
    title = episode["title"]
    return (
        in_season(title, month)
        and RANDOM_MINUTES[0] <= (episode["minutes"] or RANDOM_MINUTES[0]) <= RANDOM_MINUTES[1]
        and not any(w in title for w in SITUATION_WORDS)
    )


def main():
    try:
        episodes = fetch()
        CACHE.write_text(json.dumps(episodes, ensure_ascii=False))
    except (OSError, ValueError, ET.ParseError) as error:
        print(f"feed failed, using the last good list: {error}", file=sys.stderr)
        episodes = json.loads(CACHE.read_text()) if CACHE.exists() else []
    month = datetime.now().month
    print(json.dumps([{**e, "random": random_ok(e, month)} for e in episodes], ensure_ascii=False))


if __name__ == "__main__":
    main()
