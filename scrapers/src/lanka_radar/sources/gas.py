"""LP gas prices from Litro. The price list is one image, and a new image means new
prices. Until December 2026 its file name carried the date (Price-List-06.10.2026.webp);
newer names don't (Price-List-refill-12-7.webp, for prices from 5 December), so such a
list is dated by the "Effective from" line printed on it.

Each list's image is read once with OCR (see ocr.py) into a price per district for each
cylinder size, checked (every district, every size, a sensible price per kilogram)
before it is used. A list that can't be read stays a link to its image, unless its date
can't be read either: then the run fails, since the list can't be filed. The lists the
page no longer shows are read from their stored items.
"""

from __future__ import annotations

import re
import subprocess
from datetime import date
from typing import Any

import httpx

from lanka_radar import districts, ocr
from lanka_radar.items import Item, KeyNumber, short_date
from lanka_radar.store import Store
from lanka_radar.web import Web

NAME = "gas"
PAGE = "https://www.litrogas.com/price-list/"
ISSUER = "Litro Gas Lanka"
HISTORY_START = date(2026, 1, 1)
# The OCR reader's version, kept with each list's reading.
READER = 1
# The district whose prices are the item's key numbers (Litro's own headline price).
HEADLINE_DISTRICT = "Colombo"

# A price per kilogram outside this is a misread digit.
_PER_KG = (150.0, 900.0)

# Groups: the year and month of the uploads folder, when the image went up.
_IMAGE = re.compile(
    r"https://www\.litrogas\.com/wp-content/uploads/(\d{4})/(\d{2})/[\w.%-]*?"
    r"Price[-_ ]?List[\w.%-]*?\.(?:webp|jpe?g|png)",
    re.IGNORECASE,
)
_DATED = re.compile(r"Price[-_ ]?List[-_ ]?(\d{1,2})[.\-_](\d{1,2})[.\-_](\d{4})", re.IGNORECASE)
_RESIZED = re.compile(r"-\d+x\d+(?=\.\w+$)")
_EFFECTIVE = re.compile(
    r"Effective\s+from\s+(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?([A-Za-z]+)\W*(\d{4})",
    re.IGNORECASE,
)
_MONTHS = ("jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec")
# A printed date further than this from the month the image went up is a misread.
_UPLOAD_SLACK_DAYS = 62
_SIZE = re.compile(r"(\d+(?:\.\d+)?)\s*kg", re.IGNORECASE)
_PRICE = r"(\d[\d,]*\.\d{2})"
_ROW = re.compile(rf"^\s*([A-Za-z][A-Za-z .']*?)\s+{_PRICE}\s+{_PRICE}\s+{_PRICE}\b")


def parse(html: str) -> list[tuple[date | None, str]]:
    """Each price list on the page: its full-size image (the shortest URL; the longer ones
    are resized copies such as -300x374.webp) and the date its file name gives, if any."""
    found: dict[str, str] = {}
    for match in _IMAGE.finditer(html):
        url = match.group(0)
        key = _RESIZED.sub("", url)
        if key not in found or len(url) < len(found[key]):
            found[key] = url
    if not found:
        raise ValueError("no price list image on the page")
    lists: list[tuple[date | None, str]] = []
    for url in found.values():
        dated = _DATED.search(url.rsplit("/", 1)[-1])
        day = date(int(dated[3]), int(dated[2]), int(dated[1])) if dated else None
        lists.append((day, url))
    return lists


def printed_date(text: str, image: str) -> date | None:
    """The date in the "Effective from 05 of December 2026" line printed on a list, from
    its OCR text; None when it isn't there or reads as more than two months away from
    the month the image went up."""
    printed = _EFFECTIVE.search(text)
    uploaded = _IMAGE.match(image)
    if not printed or not uploaded:
        return None
    month = printed[2][:3].lower()
    if month not in _MONTHS:
        return None
    try:
        day = date(int(printed[3]), _MONTHS.index(month) + 1, int(printed[1]))
    except ValueError:
        return None
    went_up = date(int(uploaded[1]), int(uploaded[2]), 1)
    return day if abs((day - went_up).days) <= _UPLOAD_SLACK_DAYS else None


def parse_prices(text: str) -> tuple[list[str], dict[str, list[float]]]:
    """The sizes ("12.5 kg") and each district's price for each, from the OCR text of a
    price list. Raises ValueError when anything is missing or doesn't add up."""
    sizes: list[str] = []
    prices: dict[str, list[float]] = {}
    for line in text.splitlines():
        found = _SIZE.findall(line)
        if not sizes and len(found) >= 2:
            sizes = [f"{size} kg" for size in found]
            continue
        match = _ROW.match(line)
        if not match:
            continue
        name = districts.district(match.group(1))
        if name is None:
            raise ValueError(f"unknown district {match.group(1)!r}")
        if name in prices:
            raise ValueError(f"{name} is listed twice")
        prices[name] = [float(value.replace(",", "")) for value in match.groups()[1:]]
    if len(sizes) != 3:
        raise ValueError(f"expected three cylinder sizes, found {sizes}")
    missing = [name for name in districts.DISTRICTS if name not in prices]
    if missing:
        raise ValueError(f"no prices for {', '.join(missing)}")
    kilograms = [float(size.split()[0]) for size in sizes]
    for district, values in prices.items():
        for value, weight in zip(values, kilograms, strict=True):
            if not _PER_KG[0] <= value / weight <= _PER_KG[1]:
                raise ValueError(f"{district}: {value} for {weight} kg doesn't add up")
    return sizes, {name: prices[name] for name in districts.DISTRICTS}


def item_for(
    day: date,
    image: str,
    reading: dict[str, Any] | None = None,
    before: dict[str, Any] | None = None,
) -> Item:
    """The list's item; with `reading` (its prices) it has every district's prices, and the
    ones of the list `before` it when that one was read too. The headline district's are
    its key numbers."""
    numbers: list[KeyNumber] = []
    data: dict[str, Any] = {}
    if reading:
        sizes, prices = reading["sizes"], reading["prices"]
        earlier = before["prices"] if before and before["sizes"] == sizes else None
        data = {"sizes": sizes, "districts": prices}
        if earlier:
            data["before"] = earlier
        previous = earlier[HEADLINE_DISTRICT] if earlier else None
        numbers = [
            KeyNumber(size, value, "LKR", previous[index] if previous else None)
            for index, (size, value) in enumerate(
                zip(sizes, prices[HEADLINE_DISTRICT], strict=True)
            )
        ]
        data["district"] = HEADLINE_DISTRICT
    return Item(
        id=f"gas-litro-{day.isoformat()}",
        source=NAME,
        topic="prices",
        issuer=ISSUER,
        headline_en=f"Litro gas prices from {short_date(day)}",
        published=day,
        effective=day,
        links={"image": image, "page": PAGE},
        key_numbers=numbers,
        data=data,
        alert=True,
    )


def _read(web: Web, image: str) -> tuple[dict[str, Any], date | None]:
    """The list's reading (its prices, or why they couldn't be read) and the date printed
    on it. Raises httpx.HTTPError when the image can't be downloaded."""
    web.pause(1.0)
    data = web.get(image).content
    reading: dict[str, Any] = {"image": image, "reader": READER}
    printed = None
    try:
        text = ocr.table_text(data)
        printed = printed_date(text, image)
        reading["sizes"], reading["prices"] = parse_prices(text)
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        reading["error"] = f"{type(error).__name__}: {error}"[:200]
    return reading, printed


def _date_of(web: Web, image: str, readings: dict[str, Any]) -> date | None:
    """The date of a list whose file name has none: the one printed on it, read once and
    kept as the date of its reading. None without OCR."""
    for day, reading in readings.items():
        if reading.get("image") == image:
            return date.fromisoformat(day)
    if not ocr.available():
        return None
    reading, printed = _read(web, image)
    if printed is None:
        raise ValueError(f"no date printed on {image.rsplit('/', 1)[-1]}")
    readings[printed.isoformat()] = reading
    return printed


def run(web: Web, store: Store, today: date) -> int:
    on_page = parse(web.get(PAGE).text)
    found = {
        date.fromisoformat(item["effective"]): item["links"]["image"]
        for item in store.read_items(f"{NAME}-litro-")
        if item.get("effective") and item.get("links", {}).get("image")
    }
    readings: dict[str, Any] = (store.read_state(NAME) or {}).get("lists", {})
    if not ocr.available():
        print("gas: tesseract is not installed, so the price lists stay images")
    for day, image in on_page:
        listed = day or _date_of(web, image, readings)
        if listed:
            found[listed] = image
    lists = sorted((day, image) for day, image in found.items() if day >= HISTORY_START)

    for day, image in lists:
        reading = readings.get(day.isoformat())
        if not ocr.available() or (
            reading and reading.get("image") == image and reading.get("reader") == READER
        ):
            continue
        try:
            reading, _ = _read(web, image)
        except httpx.HTTPError:
            continue  # tried again on the next run
        readings[day.isoformat()] = reading
    store.write_state(NAME, {"lists": readings})

    changed = 0
    before = None
    for day, image in lists:
        reading = readings.get(day.isoformat())
        read = (
            reading if reading and reading.get("image") == image and "prices" in reading else None
        )
        changed += store.put_item(item_for(day, image, read, before))
        before = read or before
    return changed
