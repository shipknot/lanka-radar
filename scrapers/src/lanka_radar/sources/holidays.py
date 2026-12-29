"""Public holidays, Poya days included, from the government's own list and, for a year
without one here, from Google's public Sri Lanka holiday calendar.

They go to datasets/holidays.json for the app's "next holiday" and its reminders the
evening before; holidays are not feed items.
"""

from __future__ import annotations

import re
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import date

from lanka_radar.store import Store
from lanka_radar.web import Web

NAME = "holidays"
URL = (
    "https://calendar.google.com/calendar/ical/"
    "en.lk%23holiday%40group.v.calendar.google.com/public/basic.ics"
)
HISTORY_START = date(2026, 1, 1)

# The public holidays the government gazetted for a year, under the calendar's names for
# them: those are the names the app knows (app/assets/holidays_ta.json).
OFFICIAL = {
    # Gazette Extraordinary No. 2493/05 of 16 June 2026.
    2027: {
        "Tamil Thai Pongal Day": date(2027, 1, 15),
        "Duruthu Full Moon Poya Day": date(2027, 1, 22),
        "National Day": date(2027, 2, 4),
        "Navam Full Moon Poya Day": date(2027, 2, 20),
        "Mahasivarathri Day": date(2027, 3, 6),
        "Eid al-Fitr": date(2027, 3, 10),
        "Madin Full Moon Poya Day": date(2027, 3, 22),
        "Good Friday": date(2027, 3, 26),
        "Sinhala and Tamil New Year's Eve": date(2027, 4, 13),
        "Sinhala and Tamil New Year's Day": date(2027, 4, 14),
        "Bak Full Moon Poya Day": date(2027, 4, 20),
        "May Day": date(2027, 5, 1),
        "Eid al-Adha": date(2027, 5, 17),
        "Vesak Full Moon Poya Day": date(2027, 5, 19),
        "Day after Vesak Full Moon Poya Day": date(2027, 5, 20),
        "Poson Full Moon Poya Day": date(2027, 6, 18),
        "Esala Full Moon Poya Day": date(2027, 7, 18),
        "Milad-Un-Nabi": date(2027, 8, 15),
        "Nikini Full Moon Poya Day": date(2027, 8, 16),
        "Binara Full Moon Poya Day": date(2027, 9, 15),
        "Vap Full Moon Poya Day": date(2027, 10, 15),
        "Deepavali": date(2027, 10, 28),
        "Il Full Moon Poya Day": date(2027, 11, 13),
        "Unduvap Full Moon Poya Day": date(2027, 12, 13),
        "Christmas Day": date(2027, 12, 25),
    },
}

_LINE = re.compile(r"^([A-Z-]+)(?:;[^:]*)?:(.*)$")


@dataclass(frozen=True)
class Holiday:
    day: date
    name: str
    tentative: bool


def parse(ics: str) -> list[Holiday]:
    """Public holidays only; observances such as Mother's Day are left out."""
    # Unfold continuation lines (RFC 5545): a line break followed by a space or tab.
    text = re.sub(r"\r?\n[ \t]", "", ics).replace("\r\n", "\n")
    holidays = []
    for block in text.split("BEGIN:VEVENT")[1:]:
        fields = _fields(block)
        description = _unescape(fields.get("DESCRIPTION", ""))
        start = fields.get("DTSTART", "")
        if not description.startswith("Public holiday") or not re.fullmatch(r"\d{8}", start):
            continue
        name = re.sub(r"\s*\(tentative\)$", "", _unescape(fields.get("SUMMARY", "")).strip())
        day = date(int(start[:4]), int(start[4:6]), int(start[6:]))
        holidays.append(Holiday(day, name, "tentative" in description.lower()))
    return sorted(holidays, key=_by_day)


def with_official(calendar: Iterable[Holiday]) -> list[Holiday]:
    """The calendar, with the official list in its place for the years that have one. A day
    declared after that list, as the Fuel Conservation Holidays of 2026 were, still comes
    from the calendar."""
    holidays = [
        Holiday(day, name, tentative=False)
        for listed in OFFICIAL.values()
        for name, day in listed.items()
    ]
    for holiday in calendar:
        listed = OFFICIAL.get(holiday.day.year, {})
        declared = holiday.name not in listed and holiday.day not in listed.values()
        if not listed or (declared and not holiday.tentative):
            holidays.append(holiday)
    return sorted(holidays, key=_by_day)


def run(web: Web, store: Store, today: date) -> int:
    calendar = [holiday for holiday in parse(web.get(URL).text) if holiday.day >= HISTORY_START]
    if not calendar:
        raise ValueError("no public holidays in the calendar")
    rows = [
        {"date": holiday.day.isoformat(), "name": holiday.name, "tentative": holiday.tentative}
        for holiday in with_official(calendar)
    ]
    store.write_dataset(NAME, {"holidays": rows})
    return 0


def _by_day(holiday: Holiday) -> tuple[date, str]:
    return holiday.day, holiday.name


def _fields(block: str) -> dict[str, str]:
    fields: dict[str, str] = {}
    for line in block.split("\n"):
        match = _LINE.match(line.strip())
        if match:
            fields.setdefault(match.group(1), match.group(2))
    return fields


def _unescape(value: str) -> str:
    return (
        value.replace("\\n", "\n").replace("\\N", "\n").replace("\\,", ",").replace("\\;", ";")
    ).replace("\\\\", "\\")
