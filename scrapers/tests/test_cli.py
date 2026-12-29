import json
from datetime import UTC, date, datetime, timedelta
from pathlib import Path
from types import SimpleNamespace
from typing import Any

import pytest

from lanka_radar import cli
from lanka_radar.items import Item
from lanka_radar.store import Store

# 20:00 UTC is 01:30 the next morning in Sri Lanka.
NOW = datetime(2026, 10, 16, 20, 0, tzinfo=UTC)


def source(run: Any) -> Any:
    return SimpleNamespace(NAME="test", run=run)


def broken(web: Any, store: Store, today: date) -> int:
    raise ValueError("the page layout changed")


def test_one_broken_source_does_not_stop_the_others(store: Store) -> None:
    days: list[date] = []

    def fine(web: Any, store: Store, today: date) -> int:
        days.append(today)
        store.put_item(Item(id="x-1", source="x", topic="prices", headline_en="x", published=today))
        return 1

    code = cli.run(store, None, ["b", "a"], NOW, {"a": source(fine), "b": source(broken)})

    assert code == 0
    assert days == [date(2026, 10, 17)]
    report = json.loads((store.root / "status.json").read_text(encoding="utf-8"))
    assert report["sources"]["a"]["failures"] == 0
    assert report["sources"]["b"] == {
        "lastRun": "2026-10-16T20:00:00Z",
        "lastSuccess": None,
        "lastError": "ValueError: the page layout changed",
        "failures": 1,
    }
    latest = json.loads((store.root / "latest.json").read_text(encoding="utf-8"))
    assert [entry["id"] for entry in latest["items"]] == ["x-1"]
    month = json.loads((store.root / "months" / "2026-10.json").read_text(encoding="utf-8"))
    assert [entry["id"] for entry in month["items"]] == ["x-1"]


def test_exits_1_once_when_a_source_fails_three_runs_in_a_row(store: Store) -> None:
    sources = {"b": source(broken)}

    codes = [cli.run(store, None, ["b"], NOW + timedelta(hours=3 * n), sources) for n in range(4)]

    assert codes == [0, 0, 1, 0]


def test_a_run_without_alerts_leaves_the_outage_to_the_next_run(store: Store) -> None:
    sources = {"b": source(broken)}

    quiet = [
        cli.run(store, None, ["b"], NOW + timedelta(hours=n), sources, alert=False)
        for n in range(4)
    ]
    later = [cli.run(store, None, ["b"], NOW + timedelta(hours=n), sources) for n in (4, 5)]

    assert quiet == [0, 0, 0, 0]
    assert later == [1, 0]


def test_no_alert_turns_the_alert_off(monkeypatch: pytest.MonkeyPatch, tmp_path: Path) -> None:
    alerts: list[bool] = []

    def run(*args: Any, alert: bool = True) -> int:
        alerts.append(alert)
        return 0

    monkeypatch.setattr(cli, "run", run)

    cli.main(["run", "--data", str(tmp_path)])
    cli.main(["run", "--data", str(tmp_path), "--no-alert"])

    assert alerts == [True, False]


def test_drops_the_psc_lists_of_people_already_appointed(store: Store) -> None:
    # Two of the ten in the data branch, and a notice of the same month as the first.
    for item_id, title, day in (
        (
            "jobs-psc-1789464305",
            "Recruitment to the Posts of Legal Officer (Executive Service Grade III) in "
            "Environment Ministry - Open Stream - 2026",
            date(2026, 9, 15),
        ),
        (
            "jobs-psc-1794802966",
            "Recruitment to the Post of Legal Officer Grade III Department of Public Trustee",
            date(2026, 11, 16),
        ),
        ("weekly-2507-0a1b2c3d", "Post of Legal Officer", date(2026, 9, 18)),
    ):
        store.put_item(
            Item(id=item_id, source="jobs", topic="jobs", headline_en=title, published=day)
        )
    store.write_months()

    cli.run(store, None, ["b"], NOW, {"b": source(lambda web, store, today: 0)})

    assert [item["id"] for item in store.read_items("")] == ["weekly-2507-0a1b2c3d"]
    latest = json.loads((store.root / "latest.json").read_text(encoding="utf-8"))
    assert [entry["id"] for entry in latest["items"]] == ["weekly-2507-0a1b2c3d"]
    index = json.loads((store.root / "months" / "index.json").read_text(encoding="utf-8"))
    assert [(entry["month"], entry["count"]) for entry in index["months"]] == [("2026-09", 1)]
    assert not (store.root / "months" / "2026-11.json").exists()


def test_drops_the_status_of_a_removed_source(store: Store) -> None:
    store.write_status({"sources": {"fuel": {"failures": 1}}}, NOW)

    cli.run(store, None, ["b"], NOW, {"b": source(lambda web, store, today: 0)})

    report = json.loads((store.root / "status.json").read_text(encoding="utf-8"))
    assert list(report["sources"]) == ["b"]
