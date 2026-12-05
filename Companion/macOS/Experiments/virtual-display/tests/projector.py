"""Run with Python, Playwright, Pillow and a local Chrome installation."""
import io
import re
import sys
from pathlib import Path

from PIL import Image
from playwright.sync_api import expect, sync_playwright

ROOT = Path(__file__).resolve().parents[1]


def check_image(page, width, height, base):
    # Independent expected image positions, including letterbox and all four corners.
    w, h = page.evaluate("[innerWidth,innerHeight]")
    scale = min(w / width, h / height)
    dx, dy = (w - width * scale) / 2, (h - height * scale) / 2
    image = Image.open(io.BytesIO(page.screenshot())).convert("RGB")
    for x, y, rgb in [(20, 20, (255, 0, 0)), (width-20, 20, (0, 255, 0)),
                      (20, height-20, (0, 0, 255)), (width-20, height-20, (255, 255, 0)),
                      (width//2, height//2, base)]:
        pixel = image.getpixel((int(dx+x*scale), int(dy+y*scale)))
        assert max(abs(a-b) for a,b in zip(pixel, rgb)) < 32, (pixel, rgb, x, y)
    if dx > 2 or dy > 2:
        assert max(image.getpixel((1, 1))) < 8


def run(browser, app_dir):
    context = browser.new_context(viewport={"width": 800, "height": 520})
    page = context.new_page()
    page.goto((app_dir / "index.html").as_uri())
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    original = (ROOT / "tests" / "wide1.lua").read_text()
    for rejected in [
        "OffhandCompanionTopology = nil",
        original.replace('selectedDevices = { "MacDisplay1" }','selectedDevices = { "MacDisplay1", "MacDisplay2" }'),
        original.replace('primaryWorkspace = "A"','primaryWorkspace = "B"'),
        original.replace("workspace = { x = 0", "workspace = { x = 1"),
        original.replace("game = { x = 1920", "game = { x = 1919"),
        original.replace("physicalWidth = 4500", "physicalWidth = 4499"),
    ]:
        assert page.evaluate("""text => {
            try { ProjectionLayout.fromBridge(text); return false; } catch { return true; }
        }""", rejected)
    print("Rejected six incompatible layouts", flush=True)
    outputs = {}
    for role in ("game", "workspace"):
        with page.expect_popup() as popup:
            page.locator("#" + role).click()
        outputs[role] = popup.value
        outputs[role].set_viewport_size({"width": 670, "height": 412})
    status = page.locator("#status")
    for filename, game, workspace, trim in [
        ("wide1.lua", (2580,1080), (1920,1080), 32),
        ("tall2.lua", (3840,2096), (3840,2160), 64)
    ]:
        page.locator("#file").set_input_files(ROOT / "tests" / filename)
        expect(status).to_have_text("Layout loaded.")
        page.locator("#trim").fill(str(trim))
        page.locator("#pattern").click()
        expect(status).to_have_text("Test pattern running.", timeout=12000)
        for role, dims, rgb in [("game",game,(23,89,121)), ("workspace",workspace,(157,69,36))]:
            out = outputs[role]
            out.wait_for_function("document.querySelector('video').currentTime > 0")
            check_image(out, *dims, rgb)
            out.mouse.click(335,206)
            # Middle of each fitted region in addon bottom-left coordinates.
            x = dims[0]//2 + (1920 if filename == "wide1.lua" and role == "game" else 0)
            y = (2160 if filename == "tall2.lua" and role == "game" else 0) + dims[1]-1-dims[1]//2
            coords = page.locator("#point").inner_text()
            pair = re.search(r"\((\d+), (\d+)\)",coords)
            assert pair and max(abs(int(pair[1])-x),abs(int(pair[2])-y)) <= 1, (coords,x,y)
        page.locator("#stop").click()
        assert all(p.locator("video").evaluate("v=>v.srcObject===null") for p in outputs.values())
        print(filename, "passed rendered corners, letterbox, role mapping and cleanup", flush=True)

    # Supply a synthetic user-selected window via the live button. Chromium still encodes,
    # decodes and presents the MediaStream. The OS picker is outside this fixture.
    page.locator("#file").set_input_files(ROOT / "tests/wide1.lua")
    expect(status).to_have_text("Layout loaded.")
    page.locator("#trim").fill("0")
    page.evaluate("""() => {
        window.surface = 'window'; window.sourceWidth=4500;
        navigator.mediaDevices.getDisplayMedia = async () => {
            const c = document.createElement('canvas'); window.source = c;
            c.width=sourceWidth; c.height=1080;
            const ctx=c.getContext('2d');
            const stream=c.captureStream(8);
            const tick=setInterval(()=>{ctx.fillStyle='cyan';ctx.fillRect(0,0,c.width,c.height)},100);
            const track=stream.getVideoTracks()[0]; window.lastTrack=track;
            const old=track.getSettings.bind(track);
            track.getSettings=()=>({...old(),displaySurface:surface});
            const end=track.stop.bind(track);track.stop=()=>{clearInterval(tick);end()};
            return stream;
        };
        window.getScreenDetails = async () => (window.testScreens = {screens:[{}]});
    }""")
    def live():
        page.locator("#live").click()
        expect(status).to_have_text("Live window projection running.", timeout=12000)

    def blank():
        assert page.evaluate("lastTrack.readyState") == "ended"
        for out in outputs.values():
            if not out.is_closed():
                assert out.locator("video").evaluate("v=>v.srcObject===null && v.parentNode.hidden")

    page.locator("#watch").click()
    live()
    page.evaluate("source.width = 2084")
    expect(status).to_contain_text("Captured 2084", timeout=12000)
    blank()
    live()
    page.evaluate("testScreens.onscreenschange()")
    expect(status).to_contain_text("configuration changed")
    blank()
    live()
    page.evaluate("lastTrack.dispatchEvent(new Event('ended'))")
    expect(status).to_contain_text("Capture ended")
    blank()
    page.evaluate("surface='monitor'")
    page.locator("#live").click()
    expect(status).to_contain_text("individual WoW window")
    blank()
    page.evaluate("surface='window'")
    live()
    outputs["workspace"].close()
    expect(status).to_contain_text("Workspace closed")
    blank()
    assert not errors, errors
    context.close()
    print("Live control path passed resize, display change, track end, wrong surface and output loss", flush=True)


if __name__ == "__main__":
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(channel="chrome")
        try:
            run(browser, Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else ROOT)
        finally:
            browser.close()
