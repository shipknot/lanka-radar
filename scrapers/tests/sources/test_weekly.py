import json
from collections.abc import Callable, Iterable
from dataclasses import replace
from datetime import date, timedelta
from types import SimpleNamespace
from typing import Any

import httpx
import pytest

from lanka_radar import documents
from lanka_radar.sources import weekly
from lanka_radar.sources.weekly import Line, Notice
from lanka_radar.store import Store
from lanka_radar.web import Web

PDF = "weekly-2510-iia-en.pdf"
DAY = date(2026, 10, 9)


def content(file: str, language: str = "ENGLISH", section: int = 2, kind: str = "PDF") -> dict:
    return {
        "sectionId": section,
        "language": language,
        "uploadedFile": file,
        "uploadedFileFormat": kind,
    }


def week(day: str, *contents: dict) -> dict:
    return {"fullDate": f"{day}T00:00:00.000Z", "content": list(contents)}


def answer(rows: list[dict], pages: int = 1) -> str:
    payload = {"data": rows, "pagination": {"total": len(rows), "limit": 100, "totalPages": pages}}
    return '0:{"a":"$@1","f":"","q":"","i":false}\n1:' + json.dumps(payload) + "\n"


def site(pages: dict[int, str], pdfs: dict[str, bytes]) -> tuple[Web, list[Any]]:
    """A fake documents.gov.lk: the weekly list by page, and a PDF when its name holds one
    of the keys of `pdfs`."""
    calls: list[Any] = []

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.path == "/api/content-file-proxy":
            name = request.url.params["file"]
            calls.append(name)
            match = next((data for key, data in pdfs.items() if key in name), None)
            return httpx.Response(200, content=match) if match else httpx.Response(404)
        body = json.loads(request.content)[0]
        calls.append((request.url.path, body["apiEndpoint"], body["page"]))
        return httpx.Response(200, text=pages[body["page"]])

    return Web(transport=httpx.MockTransport(handler), sleep=lambda seconds: None), calls


def test_reads_the_notices_of_a_weekly_gazette(fixture_bytes: Callable[[str], bytes]) -> None:
    number, found, texts = weekly.read(fixture_bytes(PDF), DAY)

    assert number == "2510"
    assert len(texts) == 45
    assert [(notice.section, notice.page) for notice in found] == [
        ("vacancies", 4),
        ("vacancies", 5),
        ("vacancies", 8),
        ("vacancies", 9),
        ("vacancies", 12),
        ("vacancies", 17),
        ("vacancies", 23),
        ("exams", 35),
        ("exams", 38),
        ("exams", 43),
        ("exams", 44),
    ]
    assert found[0] == Notice(
        "vacancies",
        "Registrar General's Department",
        "Post of Registrar of Muslim Marriages (Sinhala)",
        4,
        date(2026, 11, 9),
    )
    # The department isn't repeated in front of the title, nor "Calling Applications For".
    assert found[5].issuer == "Department of Government Factory"
    assert found[5].title.startswith("Open Recruitment To Posts In The Primary Unskilled")
    assert found[5].closes == date(2026, 11, 6)
    assert (
        found[7].title
        == "Open Competitive Examination for Recruitment to the Post of Excise Guard Driver - 2026"
    )
    assert found[7].closes == date(2026, 10, 30)
    # Only "before 31st October 2026" says when this one closes.
    assert found[10].closes == date(2026, 10, 31)


@pytest.mark.parametrize(
    ("text", "closes"),
    [
        ("forwarded on or before 09 th November, 2026, by registered post", date(2026, 11, 9)),
        ("on or before 06.11.2026 Open Recruitment", date(2026, 11, 6)),
        ("Applications closes on 9.00 pm of 2 nd of November, 2026.", date(2026, 11, 2)),
        ("not later than 12.00 hrs on 31 December 2026", date(2026, 12, 31)),
        # The spaces, commas and orders the PDFs really have.
        ("(b) The closing date of application is : 04 - 01 - 2027 (c)", date(2027, 1, 4)),
        ("Colombo 08 on or before 04.01. 202 7 (b)", date(2027, 1, 4)),
        ("and will close on December, 07, 2026, at 9.00 p.m.", date(2026, 12, 7)),
        ("and closed on October 30 th ,2026, at 09:00 PM.", date(2026, 10, 30)),
        ("on or before the 30th day of October, Two Thousand (30.10.2026).", date(2026, 10, 30)),
        # Other words for it.
        ("The last date for calling applications is 04.12.2026.", date(2026, 12, 4)),
        ("Applications will be accepted until 08 th November 2026.", date(2026, 11, 8)),
        (
            "send the receipt by post to No. 94, Main Street before 31st October 2026.",
            date(2026, 10, 31),
        ),
        (
            "Acceptance of applications starts on 14.10.2026 and ends at 9 pm on 12.11.2026.",
            date(2026, 11, 12),
        ),
        ("30.10.2026 Closing Date for Applications: The Department", date(2026, 10, 30)),
        # A period: its end, not its start.
        (
            "Online applications will be accepted from 9.00 a.m. on 26 October, 2026 until "
            "9.00 p.m. on 20 November, 2026.",
            date(2026, 11, 20),
        ),
        (
            "Filling of applications is strictly allowed during the period from 8.00 a.m. on "
            "03.12.2026 up to 4.00 p.m. on 17.12.2026.",
            date(2026, 12, 17),
        ),
        (
            "The application form can be completed only during the period from 8:00 a.m. on "
            "November 20,2026, to 12:00 midnight on December 04,2026.",
            date(2026, 12, 4),
        ),
        # An extension, with the date it replaces and the one the qualifications count from.
        (
            "The closing date of 16.10.2026 for the posts published in Gazette No. 2509 is "
            "extended to 2026.11.09.",
            date(2026, 11, 9),
        ),
        (
            "All qualifications must have been fulfilled on or before 12 October 2026. "
            "However, the closing date is hereby extended to 12 November, 2026.",
            date(2026, 11, 12),
        ),
        # Other days.
        ("born on or before 28.09.2008 and on or after 28.09.1990", None),
        ("If recruited before 01.01.2027, salaries will be paid", None),
        ("The basic salary is up to December 31,2026", None),
        ("as at the closing date of applications. Applications close", None),
        ("Age as at the closing date for receipt of applications (20.11.2026) : Years", None),
        ("after the closing date. The examination is on 12.12.2026.", None),
        ("The closing date for the examination to be held in Colombo on 12.12.2026", None),
        # The gazette can leave its date blank.
        (
            "to reach the above address on or before ............ 2026. Applications received "
            "after this date will be rejected. (If recruitment is made before 01.01.2027",
            None,
        ),
    ],
)
def test_closing_dates(text: str, closes: date | None) -> None:
    assert weekly.closes(text, DAY) == closes


INVITED = (
    "APPLICATIONS are invited from citizens of Sri Lanka who have the qualifications given "
    "below, to fill the vacancies in this post."
)
FORM = "For office use only. 01. Name with initials : ........ 02. Address : ........"
VACANCIES = Line(4, 0, 116.0, 14.0, "Posts - Vacant")


def read_notices(*parts: tuple[int, str, str]) -> list[Notice]:
    """The notices of a gazette given as headings, each with its page and the text under it."""
    lines, text = [VACANCIES], f"{VACANCIES.text} "
    for number, (page, title, under) in enumerate(parts):
        lines.append(Line(page, 0, 200.0 + 100 * number, 11.0, title, len(text)))
        text += f"{title} {under} "
    return weekly.find(lines, text, DAY)


def test_a_closing_date_comes_from_the_notices_own_text() -> None:
    found = read_notices(
        (4, "DEPARTMENT OF ARCHAEOLOGY", ""),
        (4, "Recruitment to the Post of Driver", INVITED),
        (4, "Recruitment to the Post of Librarian", f"{INVITED} Closing date : 06.11.2026"),
        # A bold line inside a notice.
        (5, "Recruitment to the Post of Technician", INVITED),
        (5, "for the Technical Segment -", "The closing date is 09.11.2026."),
        # A heading in two parts, each found as a title.
        (6, "Extension of the Closing Date for Applications", "JUDICIAL SERVICE COMMISSION"),
        (6, "Appointment of Members to the Boards of Review", f"{INVITED} On or before 10.11.2026"),
    )

    assert [(notice.title[-12:], notice.closes) for notice in found] == [
        ("st of Driver", None),
        ("of Librarian", date(2026, 11, 6)),
        ("f Technician", date(2026, 11, 9)),
        ("ds of Review", date(2026, 11, 10)),
    ]


def test_a_form_that_repeats_its_notice_is_left_out() -> None:
    found = read_notices(
        (
            6,
            "Recruitment on Contract Basis to the Post of Keeper",
            f"{INVITED} Deadline 06.11.2026",
        ),
        (8, "Vacancies for the Post of Keeper", "Regional office, number of vacancies"),
        (9, "Recruitment to the Post of Keeper on Contract Basis", FORM),
        # Another post: only a number in its title says so.
        (11, "Efficiency Bar Examination, Class 1", f"{INVITED} Deadline 09.11.2026"),
        (16, "DEPARTMENT OF ARCHAEOLOGY", ""),
        (16, "Efficiency Bar Examination, Class 3", INVITED),
        # A table that goes with it.
        (18, "Subjects of the Efficiency Bar Examination", "Accounts, Office Management"),
    )

    assert [(notice.page, notice.closes) for notice in found] == [
        (6, date(2026, 11, 6)),
        (11, date(2026, 11, 9)),
        (16, None),
    ]


def test_a_form_stands_for_a_notice_whose_title_was_not_found() -> None:
    [notice] = read_notices(
        (
            20,
            "MINISTRY OF AGRICULTURE",
            "EXAMINATION FOR RECRUITMENT TO THE POST OF SUPERINTENDENT OF WORKS - 2026 "
            f"{INVITED} To be sent on or before 05 November 2026.",
        ),
        (25, "Examination for Recruitment to the Post of Superintendent of Works", FORM),
    )

    assert notice.title == "Examination for Recruitment to the Post of Superintendent of Works"
    assert (notice.page, notice.closes) == (20, date(2026, 11, 5))


def find(lines: Iterable[Line], day: date = DAY) -> list[Notice]:
    """The notices of a gazette of only these lines."""
    placed, text = [], ""
    for line in lines:
        placed.append(replace(line, at=len(text)))
        text += f"{line.text} "
    return weekly.find(placed, text, day)


def cut_out(data: bytes, day: date) -> list[Line]:
    """That gazette's lines in weekly-headings.txt."""
    rows = data.decode("utf-8").split(f"# {day}\n")[1].split("\n# ")[0]
    lines = []
    for row in rows.splitlines():
        page, column, top, middle, size, weight, text = row.split(None, 6)
        lines.append(
            Line(
                int(page),
                int(column),
                float(top),
                float(size),
                text,
                bold=weight == "b",
                middle=float(middle),
            )
        )
    return lines


@pytest.mark.parametrize(
    ("day", "expected"),
    [
        # Each title names its department itself; the heading before them only sums them up.
        (
            date(2026, 9, 11),
            [
                (
                    4,
                    date(2026, 10, 12),
                    None,
                    "Recruitment for the Posts of Examiner (Engineering) and Port State Controller "
                    "(Engineering) in the Merchant Shipping Secretariat of the Ministry of Ports "
                    "and Civil Aviation - 2026",
                ),
                (
                    9,
                    date(2026, 10, 12),
                    None,
                    "Recruitment for the Post of Legal Officer of the Merchant Shipping "
                    "Secretariat of the Ministry of Ports and Civil Aviation - 2026",
                ),
            ],
        ),
        # The form's larger heading, four pages on, stands for the notice.
        (
            date(2026, 9, 18),
            [
                (
                    10,
                    date(2026, 10, 15),
                    None,
                    "Industrial Engineering Training Institute - Moratuwa Apprentice Recruitment "
                    "Application",
                ),
            ],
        ),
        # An extension "up to" a date; and a page in two columns.
        (
            date(2026, 9, 25),
            [
                (
                    22,
                    date(2026, 10, 9),
                    "Public Service Commission",
                    "Recruitment to the Post of Legal Officer (Grade III of the Executive Service "
                    "Category) on Open Basis of the Department of Measurement Units, Standards and "
                    "Services - 2026",
                ),
                (
                    37,
                    date(2026, 10, 23),
                    "Department of Labour",
                    "Limited Competitive Examination For Recruitment To The Post of Assistant "
                    "Commissioner of Labour (Departmental) Executive Service Category (Grade III) "
                    "of The Department of Labour- 2026",
                ),
            ],
        ),
        # Bold capitals inside the first notice; "Extension of ..." above another's heading; a
        # title a little off the middle of its department.
        (
            date(2026, 10, 16),
            [
                (
                    13,
                    date(2026, 10, 31),
                    "Sri Lanka Air Force",
                    "Sri Lanka Regular / Volunteer Air Force Airwomen Vacancies",
                ),
                (
                    24,
                    date(2026, 11, 10),
                    None,
                    "Appointment of members to the Boards of Review (Panel) required to establish "
                    "Agrarian Boards of Review",
                ),
                (
                    37,
                    date(2026, 11, 13),
                    "Department of Census and Statistics",
                    "Second Efficiency Bar Examination for Grade I Statistical Officers in the "
                    "Department of Census and Statistics - 2017 (2026)",
                ),
            ],
        ),
        # Bold lines in the notice's own text, and its form.
        (
            date(2026, 10, 23),
            [
                (
                    4,
                    date(2026, 11, 23),
                    "Ministry of Jus Tice and National Integration",
                    "Recruitment to the Post of Labour Tribunal Assistant Secretary",
                ),
            ],
        ),
        # A title of one word, one over two paragraphs, forms, and the tables of a notice.
        (
            date(2026, 10, 30),
            [
                (
                    8,
                    date(2026, 11, 20),
                    "Registrar General's Department",
                    "Recruitment to Grade III of the Office Employees' Service of the Combined "
                    "Service",
                ),
                (14, date(2026, 11, 16), "Parliament of Sri Lanka", "Vacancies"),
                (
                    30,
                    date(2026, 12, 7),
                    "Ministry of Education, Higher Education and Vocational Education",
                    "Registration of External Resource Persons as Visiting Instructors for "
                    "Academic Year 2027",
                ),
                (
                    34,
                    date(2026, 12, 4),
                    "Department of Technical Education and Training",
                    "Admission of Students to Courses Conducted at Colleges of Technology/ "
                    "Technical Colleges - 2027",
                ),
            ],
        ),
        # Only its grade says that this is a post.
        (
            date(2026, 11, 6),
            [
                (
                    4,
                    date(2026, 11, 30),
                    "Ministry of Rural Development, Social Security and Community Empowerment",
                    "Department of Social Services Vocational Instructor (Grade III)",
                ),
            ],
        ),
        # A department smaller than its title; and a title no larger than the text, like its
        # department, which comes back on a form.
        (
            date(2026, 12, 4),
            [
                (
                    4,
                    date(2026, 12, 31),
                    "Sri Lanka Army Regular Force",
                    "Enlistment Officer Cadets to The Regular Force of The Sri Lanka Army",
                ),
                (
                    9,
                    date(2027, 1, 1),
                    None,
                    "Recruitment to the post of Marine Engineer (Fisheries and Aquatic Resources) "
                    "Grade III (in the Departmental Executive Category) of the Department of "
                    "Fisheries and Aquatic Resources - 2026",
                ),
                (
                    18,
                    date(2027, 1, 1),
                    "Department of Government Factory",
                    "Open Competitive Examination for Recruitment to Posts in the Supervisory "
                    "Management Assistant - Technological Services Category of the Department of "
                    "Government Factory - 2026",
                ),
                (
                    23,
                    date(2027, 1, 4),
                    "Public Service Commission",
                    "Competitive Examination For Recruitment To The Post of Labour Officer "
                    "(Special Grade) In The Management Assistant Supra Grade Service Category of "
                    "The Department of Labour on Merit Basis 2026",
                ),
            ],
        ),
    ],
    ids=str,
)
def test_reads_titles_in_the_size_of_the_text(
    fixture_bytes: Callable[[str], bytes],
    day: date,
    expected: list[tuple[int, date, str | None, str]],
) -> None:
    found = find(cut_out(fixture_bytes("weekly-headings.txt"), day), day)

    assert [
        (notice.page, notice.closes, notice.issuer, notice.title) for notice in found
    ] == expected


def heading(page: int, top: float, text: str, column: int = 0) -> Line:
    return Line(page, column, top, 11.0, text)


def small(top: float, text: str, bold: bool = False, middle: float = 0.0) -> Line:
    """A line in the size of the text."""
    return Line(4, 0, top, 10.0, text, bold=bold, middle=middle)


def test_a_title_in_capitals_is_told_from_the_lines_around_it() -> None:
    [notice] = find(
        [
            VACANCIES,
            small(140, "DEPARTMENT OF EXAMINATIONS", bold=True),
            small(152, "RECRUITMENT TO THE POST OF DRIVER (GRADE II, PL 3)"),
            small(176, "KANDY DISTRICT"),
            small(200, "APPLICATIONS are invited on or before 06.11.2026."),
        ]
    )

    assert notice.issuer == "Department of Examinations"
    assert notice.title == "Recruitment to the Post of Driver (Grade II, PL 3)"


@pytest.mark.parametrize(
    "lines",
    [
        [
            small(140, "DEPARTMENT OF BUILDINGS", bold=True),
            small(164, "RECRUITMENT TO THE POST OF DRIVER"),
            small(188, "APPLICATIONS are invited from drivers."),
        ],
        # Where the text's own lines start.
        [
            small(140, "DEPARTMENT OF BUILDINGS", bold=True, middle=297.0),
            small(164, "RECRUITMENT TO THE POST OF DRIVER", middle=140.0),
            small(188, "APPLICATIONS are invited on or before 06.11.2026.", middle=297.0),
        ],
        [
            small(140, "DEPARTMENT OF BUILDINGS", bold=True),
            small(164, "SPECIMEN FORM", bold=True),
            small(188, "RECRUITMENT TO THE POST OF DRIVER"),
            small(212, "TO be sent on or before 06.11.2026."),
        ],
        # Parts of a notice.
        [
            small(140, "SUBMISSION OF APPLICATIONS", bold=True),
            small(164, "APPLICATIONS should be sent on or before 06.11.2026."),
        ],
        [
            small(140, "POSTS VACANT IN THE DEPARTMENT OF BUILDINGS", bold=True),
            small(164, "Drivers : 3. To be sent on or before 06.11.2026."),
        ],
    ],
    ids=["no closing date", "on the left", "a form", "no department", "no text of its own"],
)
def test_what_is_no_notice_in_the_size_of_the_text(lines: list[Line]) -> None:
    assert find([VACANCIES, *lines]) == []


def test_a_form_in_larger_letters_does_not_double_its_notice() -> None:
    [notice] = find(
        [
            VACANCIES,
            # The notice's heading holds a larger line, which could start a heading itself.
            small(140, "MINISTRY OF HOUSING, CONSTRUCTION, WATER SUPPLY AND ESTATE", bold=True),
            small(152, "INFRASTRUCTURE DEVELOPMENT", bold=True),
            heading(4, 176, "Department of Buildings"),
            small(200, "RECRUITMENT TO THE POST OF DRIVER"),
            small(224, "APPLICATIONS are invited on or before 06.11.2026."),
            heading(6, 100, "Recruitment to the Post of Driver"),
            Line(6, 0, 124.0, 10.0, "To be sent on or before 06.11.2026.", bold=False),
        ]
    )

    assert (notice.page, notice.closes) == (4, date(2026, 11, 6))


def test_text_hidden_beside_a_page_is_left_out() -> None:
    # From 20 November 2026: a page of another gazette lies to the left of this one.
    words = [
        {"text": text, "x0": x0, "x1": x1, "top": top}
        for text, x0, x1, top in (
            ("Number", -303.8, -271.6, 152.4),
            ("Number", -111.5, -79.3, 152.4),
            ("Limited", 64.6, 101.9, 154.4),
            ("Competitive", 104.6, 162.0, 154.4),
            ("Examination", 164.8, 225.3, 154.4),
        )
    ]
    page = SimpleNamespace(width=595.3, extract_words=lambda **options: words)

    [[line]] = weekly._rows(page)

    assert (line.text, line.top) == ("Limited Competitive Examination", 154.4)


def test_weeks_keep_the_latest_upload_of_each_language() -> None:
    rows = [
        week(
            "2026-10-09",
            content("gazette-content/I-II(A) (E)_1792148816.pdf"),
            content("gazette-content/I-II(A) (E)_1792000000.pdf"),
            content("gazette-content/I-II(A) (E)_1792148835.epub", kind="EPUB"),
            content("gazette-content/II Legal (E)_1791786730.pdf", section=5),
        ),
        week("2026-10-09", content("gazette-content/I-II A (T)_1792131944.pdf", "TAMIL")),
        week("2026-10-02"),
    ]

    assert weekly.weeks(rows) == [
        weekly.Week(
            date(2026, 10, 9),
            {
                "en": "gazette-content/I-II(A) (E)_1792148816.pdf",
                "ta": "gazette-content/I-II A (T)_1792131944.pdf",
            },
        ),
        weekly.Week(date(2026, 10, 2), {}),
    ]


def test_a_wrapped_department_is_one_issuer_and_forms_are_not_notices() -> None:
    sections = [(4, "exams")]
    lines = [
        heading(4, 100, "MINISTRY OF EDUCATION, HIGHER"),
        heading(4, 112, "EDUCATION AND VOCATIONAL"),
        heading(4, 124, "EDUCATION"),
        heading(4, 150, "Efficiency Bar Examination III for Pirivena"),
        heading(4, 162, "Teachers - 2026"),
        # The application form after it repeats the title in capitals.
        heading(6, 100, "MINISTRY OF EDUCATION"),
        heading(6, 112, "EFFICIENCY BAR EXAMINATION III FOR PIRIVENA TEACHERS - 2026"),
        heading(7, 100, "Specimen Application Form"),
        heading(7, 112, "Efficiency Bar Examination III for Pirivena Teachers"),
    ]

    assert weekly.notices(sections, lines) == [
        Notice(
            "exams",
            "Ministry of Education, Higher Education and Vocational Education",
            "Efficiency Bar Examination III for Pirivena Teachers - 2026",
            4,
        )
    ]


def test_a_department_set_apart_from_its_title_is_still_its_issuer() -> None:
    lines = [
        heading(9, 100, "PUBLIC SERVICE COMMISSION"),
        heading(9, 140, "Ministry of Agriculture"),
        heading(10, 300, "Limited Competitive Examination for Recruitment - 2026"),
        # A form's heading that repeats the title inside a longer one.
        heading(14, 100, "Application for Limited Competitive Examination for Recruitment"),
    ]

    [notice] = weekly.notices([(9, "exams")], lines)

    assert notice.issuer == "Ministry of Agriculture"
    assert notice.title == "Limited Competitive Examination for Recruitment - 2026"


def test_runs_read_each_weeks_pdf_once(fixture_bytes: Callable[[str], bytes], store: Store) -> None:
    english = "gazette-content/I-II(A) - (09.10.2026) - Press (E)_1792148816.pdf"
    tamil = "gazette-content/I-II A (T) 09.10.2026_1792131944.pdf"
    old = "gazette-content/I-II(A) (E) 21.08.2026_1788000000.pdf"
    rows = [week("2026-10-09", content(english)), week("2026-08-21", content(old))]
    web, calls = site({1: answer(rows)}, {"(E)_1792148816": fixture_bytes(PDF)})

    assert weekly.run(web, store, date(2026, 10, 21)) == 11

    pdfs = [call for call in calls if isinstance(call, str)]
    assert pdfs == ["/" + english]  # nothing from before HISTORY_START
    item_id = (store.read_state("weekly") or {})["weeks"]["2026-10-09"]["items"][7]
    [path] = store.root.glob(f"items/2026/10/{item_id}.json")
    item = json.loads(path.read_text("utf-8"))
    assert item["source"] == "weekly"
    assert item["topic"] == "exams"
    assert item["issuer"] == "Sri Lanka Excise Department"
    assert item["alert"] is False
    assert item["data"] == {
        "week": "2026-10-09",
        "section": "exams",
        "page": 35,
        "number": "2510",
        "closes": "2026-10-30",
    }
    assert item["links"]["pdf_en"] == documents.pdf_link(english)
    assert "Excise Guard Driver" in (store.root / f"text/2026/10/{item_id}.txt").read_text("utf-8")

    # The Tamil PDF comes out: the items link it, and the English one isn't read again.
    calls.clear()
    rows[0] = week("2026-10-09", content(english), content(tamil, "TAMIL"))
    web, calls = site({1: answer(rows)}, {})

    assert weekly.run(web, store, date(2026, 10, 22)) == 11

    assert [call for call in calls if isinstance(call, str)] == []
    item = json.loads(path.read_text("utf-8"))
    assert item["links"]["pdf_ta"] == documents.pdf_link(tamil)


def test_a_newer_reader_reads_the_weeks_again(
    fixture_bytes: Callable[[str], bytes], store: Store
) -> None:
    english = "gazette-content/I-II(A) - (09.10.2026) - Press (E)_1792148816.pdf"
    list_page = {1: answer([week("2026-10-09", content(english))])}
    web, calls = site(list_page, {"(E)_1792148816": fixture_bytes(PDF)})
    weekly.run(web, store, date(2026, 10, 21))
    kept = sorted(path.name for path in store.root.glob("items/*/*/*.json"))
    # The older reader took a form's heading for a notice.
    form = weekly.item_for(
        weekly.Week(DAY, {"en": english}), "2510", Notice("vacancies", None, "Form", 10)
    )
    store.put_item(form)
    state = store.read_state("weekly") or {}
    state["weeks"]["2026-10-09"]["reader"] = weekly.READER - 1
    state["weeks"]["2026-10-09"]["items"].append(form.id)
    store.write_state("weekly", state)
    calls.clear()

    assert weekly.run(web, store, date(2026, 10, 22)) == 1  # the form is gone, nothing else

    assert "/" + english in calls
    assert sorted(path.name for path in store.root.glob("items/*/*/*.json")) == kept


def test_the_last_weeks_pdfs_go_to_a_dataset(store: Store) -> None:
    rows = [
        week("2026-10-16", content("x/S.pdf", "SINHALA"), content("x/T.pdf", "TAMIL")),
        week("2026-10-09"),  # listed, but nothing is out yet
    ]
    rows += [
        week((date(2026, 10, 2) - timedelta(weeks=n)).isoformat(), content(f"x/E {n}.pdf"))
        for n in range(12)
    ]
    web, _ = site({1: answer(rows)}, {})

    weekly.run(web, store, date(2026, 10, 21))

    body = json.loads((store.root / "datasets/weekly-gazettes.json").read_text("utf-8"))
    assert body["schema"] == 1
    assert len(body["gazettes"]) == 10
    assert body["gazettes"][:2] == [
        {
            "week": "2026-10-16",
            "links": {
                "pdf_si": documents.pdf_link("x/S.pdf"),
                "pdf_ta": documents.pdf_link("x/T.pdf"),
            },
        },
        {"week": "2026-10-02", "links": {"pdf_en": documents.pdf_link("x/E 0.pdf")}},
    ]
