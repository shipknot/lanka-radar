"""Vacancies and examinations from the weekly gazette (documents.gov.lk).

Each Friday's gazette comes in parts, one PDF per part and language. Part I Section (IIA)
carries "Posts - Vacant" and "Examinations, Results of Examinations": every notice in it
becomes an item, vacancies under jobs and examinations under exams. Its English PDF comes
out about five days after the gazette's date and is read once (again only when its file
changes). A notice is found by its heading, set bold and a little larger than the text: the
department in capitals, then the notice's title. Many titles are set like the text, though,
and only centred under the department; those count when the notice has a closing date. Each
item keeps the notice's page and the closing date for applications when the notice gives one
("on or before 06.11.2026").

The notices don't alert one by one: the app makes one notification for the week.

The last weeks' PDFs in each language also go to datasets/weekly-gazettes.json: the Sinhala
and Tamil ones are out days, sometimes weeks, before the English one.
"""

from __future__ import annotations

import hashlib
import io
import re
from collections.abc import Iterable, Sequence
from dataclasses import dataclass, field, replace
from datetime import date, timedelta
from itertools import chain, takewhile
from typing import Any

import httpx
import pdfplumber

from lanka_radar import documents
from lanka_radar.items import Item
from lanka_radar.store import Store
from lanka_radar.web import Web

NAME = "weekly"
LIST_PAGE = f"{documents.SITE}/web/gazettes"
ENDPOINT = "http://gvp-api:4500/website-data/gazette/get-all-gazette"
PAGE_SIZE = 100
SECTION_IIA = 2
HISTORY_START = date(2026, 9, 1)
# PDFs read per run; the first run reads the weeks since HISTORY_START.
PDF_BUDGET = 8
# The notice reader's version, kept with each week's reading.
READER = 2
# Pages of a notice kept for search.
TEXT_PAGES = 3
# The dataset of the last weeks' PDFs, and how many weeks it holds.
GAZETTES = "weekly-gazettes"
GAZETTE_WEEKS = 10

TOPICS = {"vacancies": "jobs", "exams": "exams"}

# Text is made plain ASCII as it is read (dashes and quotes), so the rules below are too.
_PLAIN = str.maketrans(
    {chr(0x2013): "-", chr(0x2014): "-", chr(0x2018): "'", chr(0x2019): "'"}
    | {chr(0x201C): '"', chr(0x201D): '"'}
)
_SECTIONS = (
    (re.compile(r"^posts?\s*-\s*vacan", re.IGNORECASE), "vacancies"),
    (re.compile(r"^examinations", re.IGNORECASE), "exams"),
)
# The Department of Examinations and the Department for Registration of Persons aren't titles.
_TITLE_WORDS = re.compile(
    r"(?<!department of )(?<!department for )(?:examination|recruit|\bposts?\b|\bgrade\b|course"
    r"|admission|appointment|vacan|application|registration|enrol|selection|intake|diploma"
    r"|degree|programme|scholarship)",
    re.IGNORECASE,
)
# Headings of the forms, schedules and appendices that follow a notice.
_NOT_NOTICES = re.compile(
    r"^(specimen|schedule|(first|second|third)?\s*appendix|annex|application\s+(form|for)"
    r"|form\s+of\s+application|model\s+application)",
    re.IGNORECASE,
)
_ORGANISATION = re.compile(
    r"\b(ministry|department|commission|institute|office|board|council|authority|university"
    r"|division|bureau|corporation|secretariat|parliament)\b|^sri lanka\b",
    re.IGNORECASE,
)
_PREFIXES = re.compile(
    r"^(notice\s+)?(calling|inviting)\s+(for\s+)?applications\s+(for|to)\s+(the\s+)?",
    re.IGNORECASE,
)
# A notice's text opens with a word in capitals: APPLICATIONS are invited, THE closing date.
_TEXT_OPENS = re.compile(r"[A-Z]{2,} [a-z]")
_VACANCIES_AT = re.compile(r"^vacancies\s+(at|in)\s+(the\s+)?", re.IGNORECASE)
_NUMBER = re.compile(r"No\.\s*(\d[\d,]*)\s*-")
_UPLOADED = re.compile(r"_(\d+)\.pdf$", re.IGNORECASE)
_MONTHS = {
    name: number
    for number, names in enumerate(
        (
            ("jan", "january"),
            ("feb", "february"),
            ("mar", "march"),
            ("apr", "april"),
            ("may",),
            ("jun", "june"),
            ("jul", "july"),
            ("aug", "august"),
            ("sep", "sept", "september"),
            ("oct", "october"),
            ("nov", "november"),
            ("dec", "december"),
        ),
        start=1,
    )
    for name in names
}
# The forms of a date, with the spaces the PDFs leave inside them: 06.11.2026 and "04 - 01 -
# 202 7", 2026.12.09, 6th (day) of November 2026, and November 6, 2026.
_YEAR = r"(?P<year>20\s?\d\s?\d)(?!\d)"
_MONTH = rf"(?P<month>{'|'.join(_MONTHS)})(?![a-z])"
_DAY = r"(?<!\d)(?P<day>\d{1,2})\s*(?:st|nd|rd|th)?"
_DATES = tuple(
    re.compile(form, re.IGNORECASE)
    for form in (
        rf"(?<!\d)(?P<day>\d{{1,2}})\s*[./-]\s*(?P<month>\d{{1,2}})\s*[./-]\s*{_YEAR}",
        r"(?<!\d)(?P<year>20\d\d)\s*[./-]\s*(?P<month>\d{1,2})\s*[./-]\s*(?P<day>\d{1,2})(?!\d)",
        rf"{_DAY}\s*(?:day\s+)?(?:of\s+)?{_MONTH}[\s.,]*{_YEAR}",
        rf"\b{_MONTH}[\s.,]*{_DAY}[\s.,]*{_YEAR}",
    )
)
# One more character of a sentence. Initials ("P. O. Box") and "No. 10" don't end it.
_ON = r"(?:(?!(?<!(?-i:[A-Z]))[.;]\s+\(?(?-i:[A-Z])).)"
_TIME = r"(?:[\d.:]+\s*(?:[ap]\.?m\.?|noon|midnight|hrs|hours)\s+(?:on\s+)?)?"
# What stands before a closing date, the surest first.
_CLOSING = tuple(
    re.compile(lead + "$", re.IGNORECASE)
    for lead in (
        # An extension names the old date too, so it comes first.
        rf"\bclosing\s+date\b{_ON}{{0,400}}?\bextended\s+(?:(?:up\s*)?to\s+|until\s+|till\s+)?{_TIME}",
        rf"\bextend\s+the\s+closing\s+date\b{_ON}{{0,400}}?\bup\s*to\s+{_TIME}",
        r"(?:(?<!as at the )\bclosing\s+date|\bclos(?:e|es|ed)\s+(?:at|on)|\bdeadline"
        rf"|\blast\s+date\s+for\b{_ON}{{0,30}}?\bapplications?)\b{_ON}{{0,90}}",
        # "Applications will be accepted from 26 October until 20 November 2026."
        rf"\bapplications?\b{_ON}{{0,100}}?\b(?:end(?:s|ed)\s+(?:at|on)"
        rf"|(?:accepted|during\s+the\s+period)\b{_ON}{{0,60}}\b(?:until|till|(?:up\s*)?to))"
        rf"\s+{_TIME}",
        # This can also be the day the qualifications count from.
        rf"\b(?:on\s+or\s+before|(?:not|no)\s+later\s+than)\b{_ON}{{0,90}}",
        # Something is sent before it: "If recruited before 01.01.2027" is about the salary.
        rf"\b(?:sen[dt]|submit\w*|forward\w*|reach|applications?\b{_ON}{{0,60}}?\breceived)\b"
        rf"{_ON}{{0,200}}\b(?:before|until|till|up\s*to|by)\s+(?:the\s+)?{_TIME}",
    )
)
# In a table the date can come out just before its label.
_LABEL = re.compile(r"\s*closing\s+date", re.IGNORECASE)
# The day something begins or takes place: "from 26 October 2026", "to be held on ...".
_NOT_CLOSING = re.compile(
    r"\b(?:from|commenc\w*|start\w*|open\w*|(?:held|conducted)(?:\s+(?:in|at)\s+\w+)?)"
    r"(?:\s+(?:at|on|in|from|or|before|the|[\d.:]+|[ap]\.?m\.?))*\s*$",
    re.IGNORECASE,
)
# How far before a date these are looked for.
_LEAD = 500
# Two headings closer than this are one notice's: the first only introduces the second.
_SAME_HEADING = 80
# A notice's form starts at most this many pages after it, and this much of a notice's text
# names its post.
_FORM_PAGES = 10
_OPENING = 1000
# Words further apart than this across the middle of the page are in two columns.
_GUTTER = 5.0
# A section's heading is at least this large, and a notice's larger than the text, which is 10
# points; the lines of a centred heading are at most _AXIS off one axis.
_SECTION_SIZE = 13.0
_TEXT_SIZE = 10.6
_AXIS = 5.0


@dataclass(frozen=True)
class Week:
    day: date
    files: dict[str, str]


@dataclass(frozen=True)
class Line:
    """One line of a column (0 or 1); a line across the page counts with the left column."""

    page: int
    column: int
    top: float
    size: float
    text: str
    # Where the line starts in the gazette's text.
    at: int = 0
    bold: bool = True
    middle: float = 0.0


@dataclass(frozen=True)
class Notice:
    section: str
    issuer: str | None
    title: str
    page: int
    closes: date | None = None
    # Where its heading starts in the gazette's text; only needed while it is read.
    at: int = field(default=0, compare=False)

    def to_json(self) -> dict[str, Any]:
        data: dict[str, Any] = {"section": self.section, "title": self.title, "page": self.page}
        if self.issuer:
            data["issuer"] = self.issuer
        if self.closes:
            data["closes"] = self.closes.isoformat()
        return data

    @staticmethod
    def from_json(data: dict[str, Any]) -> Notice:
        closes = data.get("closes")
        return Notice(
            data["section"],
            data.get("issuer"),
            data["title"],
            data["page"],
            date.fromisoformat(closes) if closes else None,
        )


def weeks(rows: Iterable[dict[str, Any]]) -> list[Week]:
    """Each week's Part I (IIA) PDFs by language, the latest upload of each. A week can
    come back on the next page of the list with the same files, so they are merged."""
    found: dict[date, dict[str, str]] = {}
    for row in rows:
        files = found.setdefault(date.fromisoformat(row["fullDate"][:10]), {})
        for content in row.get("content") or []:
            language = documents.LANGUAGES.get(content.get("language", ""))
            path = content.get("uploadedFile") or ""
            if (
                content.get("sectionId") != SECTION_IIA
                or content.get("uploadedFileFormat") != "PDF"
                or not language
                or not path
            ):
                continue
            if language not in files or _uploaded(path) > _uploaded(files[language]):
                files[language] = path
    return [Week(day, files) for day, files in sorted(found.items(), reverse=True)]


def _uploaded(path: str) -> int:
    match = _UPLOADED.search(path)
    return int(match.group(1)) if match else 0


def read(data: bytes, day: date) -> tuple[str | None, list[Notice], dict[int, str]]:
    """The gazette's number, its notices, and the text of each page."""
    lines: list[Line] = []
    texts: dict[int, str] = {}
    at = 0
    with pdfplumber.open(io.BytesIO(data)) as pdf:
        for number, page in enumerate(pdf.pages, start=1):
            parts = _in_reading_order(_rows(page))
            lines += _lines(number, parts, at)
            texts[number] = " ".join(part.text for part in parts)
            at += len(texts[number]) + 1
    match = _NUMBER.search(texts.get(1, ""))
    number = match.group(1).replace(",", "") if match else None
    return number, find(lines, " ".join(texts.values()), day), texts


@dataclass(frozen=True)
class _Part:
    """The words of one line on one side of the page (column 0 or 1), or across it (-1)."""

    column: int
    top: float
    words: list[dict[str, Any]]

    @property
    def text(self) -> str:
        return " ".join(word["text"] for word in self.words).translate(_PLAIN)


def _rows(page: Any) -> list[list[_Part]]:
    """The page's lines, top to bottom, each split at the gutter when it has two columns."""
    middle = page.width / 2
    rows: dict[int, list[dict[str, Any]]] = {}
    for word in page.extract_words(extra_attrs=["fontname", "size"], x_tolerance=2):
        # Some pages hide an older gazette's text beside them.
        if word["x1"] > 0 and word["x0"] < page.width:
            rows.setdefault(round(word["top"] / 3), []).append(word)
    lines = []
    for _, row in sorted(rows.items()):
        row.sort(key=lambda word: word["x0"])
        top = min(word["top"] for word in row)
        left = [word for word in row if word["x1"] <= middle]
        right = [word for word in row if word["x0"] >= middle]
        gap = (right[0]["x0"] if right else middle) - (left[-1]["x1"] if left else middle)
        if len(left) + len(right) == len(row) and (not left or not right or gap > _GUTTER):
            lines.append(
                [_Part(column, top, part) for column, part in ((0, left), (1, right)) if part]
            )
        else:
            lines.append([_Part(-1, top, row)])
    return lines


def _in_reading_order(rows: Sequence[Sequence[_Part]]) -> list[_Part]:
    """The page's parts as they are read: where it has two columns, the left one first."""
    out: list[_Part] = []
    columns: list[list[_Part]] = [[], []]
    for row in rows:
        if row[0].column == -1:
            out += columns[0] + columns[1] + [row[0]]
            columns = [[], []]
            continue
        for part in row:
            columns[part.column].append(part)
    return out + columns[0] + columns[1]


def _lines(number: int, parts: Sequence[_Part], at: int) -> list[Line]:
    """The lines below the head of a page whose text starts `at` in the gazette's."""
    lines = []
    for part in parts:
        words = part.words
        if part.top >= 60:
            lines.append(
                Line(
                    number,
                    max(part.column, 0),
                    part.top,
                    max(word["size"] for word in words),
                    part.text,
                    at,
                    all("bold" in word["fontname"].lower() for word in words),
                    (words[0]["x0"] + words[-1]["x1"]) / 2,
                )
            )
        at += len(part.text) + 1
    return lines


def find(lines: Sequence[Line], text: str, day: date) -> list[Notice]:
    """The notices of a gazette, given as its lines in reading order and its text."""
    sections, larger = headings(lines)
    found = notices(sections, larger)
    blocks = _blocks(larger)
    taken = _within(blocks, found)
    rest = [
        block for block in centred(lines) if taken.isdisjoint(line.at for line in chain(*block))
    ]
    plain = plain_notices(sections, rest, text)
    # The larger lines of a plain title's heading don't start one of their own.
    taken = _within(rest, plain)
    starts = {notice.at: notice.page for notice in plain} | {
        block[0][0].at: block[0][0].page
        for block in blocks
        if _names(block) and block[0][0].at not in taken
    }
    return dated(found, plain, starts, text, day)


def _within(blocks: Iterable[list[list[Line]]], found: Iterable[Notice]) -> set[int]:
    """Where the heading lines of these notices start."""
    starts = {notice.at for notice in found}
    return {line.at for block in blocks if block[0][0].at in starts for line in chain(*block)}


def headings(lines: Iterable[Line]) -> tuple[list[tuple[int, str]], list[Line]]:
    """The section headings, and the bold lines set between the text's size and theirs, the
    left column of a page before the right."""
    sections: list[tuple[int, str]] = []
    larger = []
    for line in sorted(lines, key=lambda line: (line.page, line.column, line.top)):
        if line.bold and line.size >= _SECTION_SIZE:
            if line.page > 1:
                section = next((name for rule, name in _SECTIONS if rule.search(line.text)), "")
                sections.append((line.page, section))
        elif line.bold and line.size > _TEXT_SIZE:
            larger.append(line)
    return sections, larger


def centred(lines: Sequence[Line]) -> list[list[list[Line]]]:
    """The headings that go on in the text's size, by paragraph: one in bold, larger than the
    text or in capitals, and those centred under it."""
    found: list[list[list[Line]]] = []
    for block in _blocks(lines):
        heading: list[list[Line]] = []
        for paragraph in block:
            first = paragraph[0]
            if heading and _is_centred(paragraph, heading[0][0].middle):
                heading.append(paragraph)
                continue
            heading = []
            marked = first.bold and (first.size > _TEXT_SIZE or _capitals(first.text))
            if marked and _is_centred(paragraph, first.middle):
                heading = [paragraph]
                found.append(heading)
    return found


def _is_centred(paragraph: Sequence[Line], middle: float) -> bool:
    """Whether all its lines are, below the section's heading. A paragraph of the text isn't:
    its last line ends early, or its first opens with a word in capitals."""
    return not _TEXT_OPENS.match(paragraph[0].text) and all(
        line.size < _SECTION_SIZE and abs(line.middle - middle) <= _AXIS for line in paragraph
    )


def notices(sections: Sequence[tuple[int, str]], lines: Sequence[Line]) -> list[Notice]:
    """Notices from the heading lines. Lines about a line apart are one paragraph (a name
    or a title wrapped); paragraphs close together are one heading. In a heading, the
    paragraph in capitals is the issuer and the first that names a post, an examination
    or a course is the title. A heading of capitals only, or one that starts like a form
    or an appendix, belongs to the notice before it."""
    found: list[Notice] = []
    seen: list[str] = []
    pending: tuple[int, str] | None = None
    for block in _blocks(lines):
        page = block[0][0].page
        section = _section_at(sections, page)
        texts = _paragraphs(block)
        if not section or _NOT_NOTICES.match(texts[0]):
            pending = None
            continue
        title_at = next(
            (
                i
                for i, text in enumerate(texts)
                if not _capitals(text) and _TITLE_WORDS.search(text)
            ),
            None,
        )
        if title_at is None:
            if all(_capitals(text) for text in texts) and any(map(_TITLE_WORDS.search, texts)):
                pending = None  # a form's heading
            elif _capitals(texts[-1]) or _ORGANISATION.search(texts[-1]):
                pending = (page, texts[-1])
            continue
        issuer = _department_in(texts[:title_at])
        if issuer is None and pending and page - pending[0] <= 2:
            issuer = pending[1]
        pending = None
        title = _tidy(texts[title_at], issuer)
        key = _key(title)
        if not _is_title(title) or any(key in other or other in key for other in seen):
            continue
        seen.append(key)
        found.append(
            Notice(section, _issuer(issuer) if issuer else None, title, page, at=block[0][0].at)
        )
    return found


def plain_notices(
    sections: Sequence[tuple[int, str]], blocks: Iterable[list[list[Line]]], text: str
) -> list[Notice]:
    """Notices from the headings with a title in the text's size, most often in capitals. The
    title is under its department, or names it itself; then the text has to open one."""
    found = []
    for block in blocks:
        first, last, words = block[0][0], block[-1][-1], _paragraphs(block)
        section = _section_at(sections, first.page)
        title_at = next((i for i, line in enumerate(words) if _TITLE_WORDS.search(line)), None)
        if not section or title_at is None or any(map(_NOT_NOTICES.match, words)):
            continue
        above, title = words[:title_at], words[title_at]
        if not any(map(_ORGANISATION.search, above or [title])):
            continue
        if not above and not _TEXT_OPENS.match(text, last.at + len(last.text) + 1):
            continue
        if _capitals(title):
            # "... TO COURSES CONDUCTED" goes on with "AT COLLEGES OF TECHNOLOGY".
            more = takewhile(
                lambda line: _capitals(line) and line.split()[0].lower() in _SMALL,
                words[title_at + 1 :],
            )
            title = _title_case(" ".join([title, *more]))
        issuer = _department_in(above)
        title = _tidy(title, issuer)
        if _is_title(title):
            issuer = _issuer(issuer) if issuer else None
            found.append(Notice(section, issuer, title, first.page, at=first.at))
    return found


def _department_in(texts: Sequence[str]) -> str | None:
    """The department a heading's paragraphs name: the last in capitals, or else the last
    that sounds like one."""
    named = [text for text in texts if _capitals(text)] or [
        text for text in texts if _ORGANISATION.search(text)
    ]
    return named[-1] if named else None


def _is_title(title: str) -> bool:
    return not (
        _NOT_NOTICES.match(title)
        or "...." in title
        or (title.startswith("(") and title.endswith(")"))
    )


def dated(
    found: Sequence[Notice],
    plain: Sequence[Notice],
    starts: dict[int, int],
    text: str,
    day: date,
) -> list[Notice]:
    """The notices with their closing dates, each from its own text, up to the next heading
    in `starts` (each with its page): a neighbour on the same page has a date too. A heading
    that repeats an earlier one is that notice's form or annex: it is left out, or stands for
    the notice, with its page and date, when only a plain title or none was found there. Any
    other plain title counts only with a closing date, and once."""
    seen, unread = {notice.at for notice in found}, {notice.at for notice in plain}
    out = []
    for notice in found:
        # The first of two headings in one, such as "Extension of the Closing Date".
        if any(notice.at < at <= notice.at + _SAME_HEADING for at in seen):
            continue
        closing = closes(_under(notice.at, starts, text), day)
        first = _repeated(notice, starts, text)
        earlier = None if first is None else closes(_under(first, starts, text), day)
        if closing is None or (first in unread and closing == earlier):
            if first in seen:
                continue
            if first is not None:
                notice, closing = replace(notice, page=starts[first], at=first), earlier
        # A table of the notice before it.
        if closing is None and notice.issuer is None:
            continue
        out.append(replace(notice, closes=closing))
    for notice in plain:
        closing = closes(_under(notice.at, starts, text), day)
        others = {other.at: other.page for other in out}
        if closing and notice.at not in others and _repeated(notice, others, text) is None:
            out.append(replace(notice, closes=closing))
    return sorted(out, key=lambda notice: notice.at)


def _under(start: int, starts: Iterable[int], text: str) -> str:
    """The text from the heading at `start` to the next one."""
    return text[start : min((at for at in starts if at > start + _SAME_HEADING), default=None)]


def _repeated(notice: Notice, starts: dict[int, int], text: str) -> int | None:
    """Where the nearest earlier heading for the same post is: the text under it opens with
    every telling word of this title."""
    words = _telling(notice.title) or _telling(notice.issuer or "")
    for at in sorted(starts, reverse=True):
        if at < notice.at and notice.page - starts[at] <= _FORM_PAGES:
            opening = _under(at, starts, text)[: min(_OPENING, notice.at - at)]
            if words <= _telling(opening):
                return at
    return None


def _paragraphs(block: Sequence[Sequence[Line]]) -> list[str]:
    return [" ".join(line.text for line in paragraph) for paragraph in block]


def _names(block: Sequence[Sequence[Line]]) -> bool:
    """Whether a heading names a department or a title, and isn't a stray bold line."""
    return any(
        _capitals(text) or _ORGANISATION.search(text) or _TITLE_WORDS.search(text)
        for text in _paragraphs(block)
    )


def _blocks(lines: Sequence[Line]) -> list[list[list[Line]]]:
    """The lines by paragraph (about a line apart, and all bold or none), and the paragraphs
    that are close together as one block."""
    blocks: list[list[list[Line]]] = []
    before: Line | None = None
    for line in lines:
        same = before is not None and (before.page, before.column) == (line.page, line.column)
        step = line.top - before.top if before is not None and same else None
        if step is not None and step <= line.size * 1.5 and line.bold == before.bold:
            blocks[-1][-1].append(line)
        elif step is not None and step <= line.size * 3.2:
            blocks[-1].append([line])
        else:
            blocks.append([[line]])
        before = line
    return blocks


def _section_at(sections: Sequence[tuple[int, str]], page: int) -> str:
    current = ""
    for start, name in sections:
        if start <= page:
            current = name
    return current


def _capitals(text: str) -> bool:
    letters = [char for char in text if char.isascii() and char.isalpha()]
    return len(letters) >= 3 and all(char.isupper() for char in letters)


def _key(title: str) -> str:
    """A title reduced to its letters and numbers, without the year at its end, so a
    form's heading that repeats its notice's title is found inside it."""
    return re.sub(r"[^a-z0-9]", "", re.sub(r"[-(\s]*\d{4}\)?\s*$", "", title.lower()))


_SMALL = {"of", "and", "the", "for", "to", "in", "at", "on", "or", "a", "an", "as", "&"}
# Roman numerals, and codes: they have no vowel.
_AS_PRINTED = re.compile(r"[IVX]+|[^AEIOUYaeiouy]+")
_COMMON = _SMALL | {"post", "posts", "application", "applications", "recruitment", "vacancies"}


def _telling(text: str) -> set[str]:
    """The words that tell one post from another, numbers included ("Class 3")."""
    return set(re.findall(r"[a-z0-9]+", text.lower())) - _COMMON


def _tidy(title: str, issuer: str | None) -> str:
    """The title without the department repeated in front of it or a "Calling for
    applications for" start: "Open Recruitment to Posts in ...", "Post of Registrar ..."."""
    title = " ".join(title.split())
    title = re.sub(r"\b(\d+) (st|nd|rd|th)\b", r"\1\2", title)
    if issuer and title.lower().startswith(issuer.lower() + " "):
        title = title[len(issuer) + 1 :]
    title = _PREFIXES.sub("", title)
    return title[:1].upper() + title[1:]


def _issuer(text: str) -> str:
    return _title_case(_VACANCIES_AT.sub("", " ".join(text.split())))


def _title_case(text: str) -> str:
    """Capitals made readable: REGISTRAR GENERAL'S DEPARTMENT becomes Registrar General's
    Department. Roman numerals and codes stay (Grade III, PL 3)."""

    def word(match: re.Match[str]) -> str:
        found = match[0]
        if found.lower() in _SMALL and text[: match.start()].endswith(" "):
            return found.lower()
        return found if _AS_PRINTED.fullmatch(found) else found.capitalize()

    return re.sub(r"[A-Za-z]+(?:'[A-Za-z]+)?", word, text)


def closes(text: str, day: date) -> date | None:
    """The closing date for applications in a notice's text: the first date that the
    strongest of _CLOSING's leads comes before. It falls within six months after the gazette
    (a notice also names older days, such as the one it was signed on)."""
    dates = []
    for form in _DATES:
        for match in form.finditer(text):
            found = _date(match)
            start = match.start()
            if (
                found
                and day < found <= day + timedelta(days=183)
                and not _NOT_CLOSING.search(text, max(0, start - _LEAD), start)
            ):
                dates.append((start, match.end(), found))
    dates.sort()
    for lead in _CLOSING:
        for start, _, found in dates:
            if lead.search(text, max(0, start - _LEAD), start):
                return found
    return next((found for _, end, found in dates if _LABEL.match(text, end)), None)


def _date(match: re.Match[str]) -> date | None:
    month = match["month"].lower()
    try:
        return date(
            int("".join(match["year"].split())),
            int(month) if month.isdigit() else _MONTHS[month],
            int(match["day"]),
        )
    except ValueError:
        return None


def item_id(number: str | None, day: date, notice: Notice) -> str:
    key = f"{notice.issuer or ''}|{notice.title}".lower()
    digest = hashlib.sha1(key.encode("utf-8")).hexdigest()[:8]
    return f"weekly-{number or day.strftime('%Y%m%d')}-{digest}"


def item_for(week: Week, number: str | None, notice: Notice) -> Item:
    data: dict[str, Any] = {"week": week.day.isoformat(), "section": notice.section}
    data["page"] = notice.page
    if number:
        data["number"] = number
    if notice.closes:
        data["closes"] = notice.closes.isoformat()
    return Item(
        id=item_id(number, week.day, notice),
        source=NAME,
        topic=TOPICS[notice.section],
        issuer=notice.issuer,
        headline_en=notice.title,
        published=week.day,
        links={"page": LIST_PAGE} | _links(week),
        data=data,
        alert=False,
    )


def _links(week: Week) -> dict[str, str]:
    return {
        f"pdf_{language}": documents.pdf_link(path) for language, path in sorted(week.files.items())
    }


def run(web: Web, store: Store, today: date) -> int:
    state = store.read_state(NAME) or {}
    action = state.get("action", documents.KNOWN_ACTION)
    try:
        rows, pages = _fetch(web, action, 1)
    except (httpx.HTTPStatusError, ValueError):
        action = documents.find_action(web, LIST_PAGE)
        print(f"weekly: the site has a new action ID, {action}")
        rows, pages = _fetch(web, action, 1)
    page = 1
    while rows and _oldest(rows) >= HISTORY_START and page < pages:
        page += 1
        web.pause(1.0)
        rows += _fetch(web, action, page)[0]

    out = [week for week in weeks(rows) if week.files]
    store.write_dataset(
        GAZETTES,
        {
            "gazettes": [
                {"week": week.day.isoformat(), "links": _links(week)}
                for week in out[:GAZETTE_WEEKS]
            ]
        },
    )

    readings: dict[str, Any] = state.get("weeks", {})
    budget = PDF_BUDGET
    changed = 0
    listed = [week for week in out if week.day >= HISTORY_START and "en" in week.files]
    for week in listed:
        reading = readings.get(week.day.isoformat())
        if reading and reading.get("file") == week.files["en"] and reading.get("reader") == READER:
            continue
        if budget == 0:
            continue
        budget -= 1
        web.pause(1.0)
        try:
            data = web.get(documents.pdf_link(week.files["en"])).content
        except httpx.HTTPError:
            continue
        number, found, texts = read(data, week.day)
        before = set((reading or {}).get("items", []))
        ids = []
        for notice in found:
            item = item_for(week, number, notice)
            last = min(notice.page + TEXT_PAGES - 1, len(texts))
            text = " ".join(texts[page] for page in range(notice.page, last + 1))
            store.put_text(item.id, item.published, text)
            ids.append(item.id)
        for gone in before - set(ids):
            changed += store.drop_item(gone)
        readings[week.day.isoformat()] = {
            "file": week.files["en"],
            "reader": READER,
            "number": number,
            "notices": [notice.to_json() for notice in found],
            "items": ids,
        }
    # Every run writes the items again, so links to the Tamil and Sinhala PDFs come in
    # when they are out.
    for week in listed:
        reading = readings.get(week.day.isoformat())
        if not reading or reading.get("file") != week.files["en"]:
            continue
        for notice in map(Notice.from_json, reading["notices"]):
            changed += store.put_item(item_for(week, reading.get("number"), notice))
    store.write_state(NAME, {"action": action, "weeks": readings})
    return changed


def _fetch(web: Web, action: str, page: int) -> tuple[list[dict[str, Any]], int]:
    return documents.fetch_table(web, LIST_PAGE, ENDPOINT, action, page, PAGE_SIZE)


def _oldest(rows: Sequence[dict[str, Any]]) -> date:
    return min(date.fromisoformat(row["fullDate"][:10]) for row in rows)
