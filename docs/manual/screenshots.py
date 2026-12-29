"""Takes the screenshots for the manual by really using the pages, and notes where each numbered
mark belongs. Stops if a page reports an error, so it is also a quick check of the whole site.

    python docs/manual/screenshots.py        (needs: pip install playwright, and ui/model.js built)

It drives the Microsoft Edge that comes with Windows, so no browser has to be downloaded.
"""

import json
from pathlib import Path

from playwright.sync_api import Page, sync_playwright

ROOT = Path(__file__).parents[2]
FIGURES = Path(__file__).parent / "figures"
marks: dict = {}


def shot(page: Page, name: str, first: str, last: str, places: list, pad: int = 14) -> None:
    """Saves the area from element `first` to element `last`. A place is (selector, x, y): where
    inside that element mark 1, 2, 3 ... goes, from 0 to 1. An x of -1 puts it at the left edge of the picture."""
    page.evaluate("scrollTo(0, 0)")
    page.mouse.move(2, 2)
    page.evaluate("document.activeElement.blur()")
    page.wait_for_timeout(100)
    a, b = page.locator(first).first.bounding_box(), page.locator(last).first.bounding_box()
    if name == "guide":  # the panel on the right belongs in the picture too
        b["width"] = page.viewport_size["width"]
    x = max(0, min(a["x"], b["x"]) - pad)
    y = max(0, min(a["y"], b["y"]) - pad)
    w = min(page.viewport_size["width"], max(a["x"] + a["width"], b["x"] + b["width"]) + pad) - x
    h = max(a["y"] + a["height"], b["y"] + b["height"]) + pad - y
    page.screenshot(path=FIGURES / f"{name}.png", full_page=True, clip={"x": x, "y": y, "width": w, "height": h})
    at = []
    for selector, u, v in places:
        box = page.locator(selector).first.bounding_box()
        if u == -1:
            at.append([0, (box["y"] + v * box["height"] - y) / h])
            continue
        beside = {0.0: -24, 1.0: 24}.get(u, 0)  # do not cover what the mark points at
        at.append([(box["x"] + u * box["width"] + beside - x) / w, (box["y"] + v * box["height"] - y) / h])
    marks[name] = {"ratio": h / w, "marks": at}
    print(f"{name}: {w:.0f} x {h:.0f}, {len(at)} marks")


def choose(page: Page, group: str, value: str) -> None:
    page.locator(f"[name={group}][value='{value}']").check(force=True)


def next_step(page: Page) -> None:
    page.wait_for_selector("#guide-next:not([hidden])")
    page.click("#guide-next")


def drag(page: Page, path: list) -> None:
    box = page.locator("#photo").bounding_box()
    points = [(box["x"] + u * box["width"], box["y"] + v * box["height"]) for u, v in path]
    page.mouse.move(*points[0])
    page.mouse.down()
    for p in points[1:]:
        page.mouse.move(*p, steps=12)
    page.mouse.up()


def first_page(page: Page, url: str) -> None:
    page.goto(url + "index.html")
    page.wait_for_selector("#receive")
    page.click("#receive")
    page.wait_for_selector("#guide:not([hidden])")
    shot(page, "guide", ".monitor", "#printout", [
        (".monitor", 0.0, 0.12), ("#printout", 0.0, 0.5), ("#guide-title", 0.97, 0.4), ("#control-repair .keys", 0.0, 0.5),
        ("#guide-skip", 1.0, 0.5)])
    choose(page, "view", "on")
    next_step(page)
    page.locator("#static").fill("19")
    next_step(page)
    choose(page, "view", "half")
    line = page.locator("#divider").bounding_box()
    y = line["y"] + line["height"] / 2
    page.mouse.move(line["x"] + 22, y)
    page.mouse.down()
    page.mouse.move(line["x"] + 250, y, steps=8)
    page.mouse.move(line["x"] - 20, y, steps=8)
    page.mouse.up()
    next_step(page)
    drag(page, [(0.18, 0.75), (0.45, 0.25), (0.62, 0.8), (0.9, 0.3)])
    next_step(page)
    choose(page, "tool", "look")
    page.locator("#photo").click(position={"x": 420, "y": 95})
    page.wait_for_selector("#dot:not([hidden])")
    next_step(page)
    page.evaluate("document.getElementById('dot').hidden = true")
    shot(page, "console", ".monitor", ".panel", [
        ("#control-repair .keys", 0.0, 0.5), ("#divider", 0.5, 0.25), ("#static", 0.0, 0.5),
        ("#control-touch .keys", 0.0, 0.5), ("#clean", 1.0, 0.5), ("#again", 0.0, 0.5), (".file", 1.0, 0.5),
        ("#guide-restart", 1.0, 0.5), ("#headline", 0.0, 0.5)])
    page.evaluate("document.getElementById('dot').hidden = false")
    shot(page, "dot", "#dot", "#dot", [
        ("#bare-grey", 0.0, 0.5), ("#cells6", 0.0, 0.5), ("#coded-grey", 0.0, 0.5), ("#cells32", 0.0, 0.25),
        ("#match", 0.0, 0.25), ("#dot-more", 1.0, 0.5)], pad=0)


def other_pages(page: Page, url: str) -> None:
    page.goto(url + "mariner.html#m=011010&e=10010000010000101000010001000000")
    page.wait_for_selector("#word32 button")
    shot(page, "one-dot", "main section", "#scores-text", [
        ("#word32", -1, 0.25), ("#verdict", -1, 0.5), (".score.peak", 1.4, 0.8)], pad=6)

    page.goto(url + "bits.html#m=1011&e=00100000&s=6")
    page.wait_for_selector("#received8 button")
    shot(page, "eight-bits", "main section", "main section", [], pad=0)
    shot(page, "butterflies", "#more-transform .transform", "#more-transform .transform", [], pad=10)

    page.goto(url + "photo.html")
    page.wait_for_selector("[data-bet]")
    page.click("[data-bet=coded]")
    shot(page, "fair-test", "#result", "#result", [], pad=0)

    page.goto(url + "hardware.html")
    page.wait_for_selector("#play")
    page.locator("#clock").fill("40")
    assert page.inner_text("#clock-text").startswith("40 "), "the clock slider does not move the clock"
    page.wait_for_timeout(400)
    shot(page, "race", "main section", "main section", [], pad=0)
    page.locator(".dies img").last.wait_for()
    for name in ("correlator", "butterfly", "parallel"):  # the page shows them in grey, which prints better
        page.locator(f".dies img[src*={name}]").screenshot(path=FIGURES / f"die-{name}.png")

    page.goto(url + "hqc.html")
    page.wait_for_selector("#official")
    shot(page, "keys", "main section", "#scores-text", [
        ("#rate", 0.72, 0.5), ("fieldset", -1, 0.5), ("#official", -1, 0.5), ("#verdict", -1, 0.5), ("#scores", -1, 0.3)], pad=6)


def phone(page: Page, url: str) -> None:
    page.goto(url + "index.html")
    page.wait_for_selector("#receive")
    page.tap("#receive")
    page.wait_for_selector("#guide:not([hidden])")
    choose(page, "view", "on")
    page.wait_for_selector("#guide-next:not([hidden])")
    page.evaluate("scrollTo(0, 0)")
    page.screenshot(path=FIGURES / "phone.png")


def main() -> None:
    FIGURES.mkdir(exist_ok=True)
    errors = []
    url = (ROOT / "ui").as_uri() + "/"
    with sync_playwright() as p:
        browser = p.chromium.launch(channel="msedge")
        wide = browser.new_page(viewport={"width": 1180, "height": 820}, device_scale_factor=2)
        small = browser.new_context(
            viewport={"width": 375, "height": 720}, device_scale_factor=3, has_touch=True).new_page()
        for page in (wide, small):
            page.on("pageerror", lambda e: errors.append(str(e)))
            page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        first_page(wide, url)
        other_pages(wide, url)
        phone(small, url)
    (FIGURES / "marks.json").write_text(json.dumps(marks, indent=1), encoding="utf-8")
    if errors:
        raise SystemExit("errors on the pages:\n" + "\n".join(errors))
    print("no errors on any page")


main()
