"""Playwright mouse input and projected video; synthetic Chrome host for live-path checks."""
import io
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from PIL import Image
from playwright.sync_api import expect, sync_playwright

ROOT = Path(__file__).resolve().parents[1]
EXTENSION = "agigllenddccmjaenhbbblhhmhaiabid"


def exercise(browser, directory):
    page = browser.new_page()
    def wait_js(expression):
        for _ in range(100):
            if page.evaluate(expression):
                return
            page.wait_for_timeout(40)
        raise AssertionError(expression)
    page.goto("chrome-extension://" + EXTENSION + "/index.html")
    outputs = {}
    for role in ("game", "workspace"):
        with page.expect_popup() as popup:
            page.locator("#"+role).click()
        outputs[role] = popup.value
        outputs[role].set_viewport_size({"width": 670, "height": 412})
    out = outputs["workspace"]
    button, state = page.locator("#input"), page.locator("#inputState")
    status = page.locator("#status")
    page.locator("#file").set_input_files(ROOT/"tests"/"wide1.lua")
    expect(status).to_have_text("Layout loaded.")
    page.locator("#pattern").click()
    expect(status).to_have_text("Test pattern running.")
    def xy(p):
        return (round(p[0]*670/1920), round((412-1080*670/1920)/2 + p[1]*670/1920))
    slot1, slot2 = xy((210,650)), xy((390,650))
    def color(p):
        return Image.open(io.BytesIO(out.screenshot())).convert("RGB").getpixel(p)
    def wait_color(p, rgb):
        for _ in range(20):
            if max(abs(a-b) for a,b in zip(color(p),rgb)) < 25:
                return
            page.wait_for_timeout(80)
        raise AssertionError((color(p), rgb))
    wait_color(slot1,(110,217,255))
    button.click()
    out.mouse.click(*slot1)
    expect(state).to_have_text("Practice bag slot 1 selected.")
    wait_color(slot1,(255,245,173))
    out.mouse.move(*slot1); out.mouse.down(); out.mouse.move(*slot2,steps=6); out.mouse.up()
    expect(state).to_have_text("Practice bag slot 2 selected.")
    wait_color(slot1,(41,41,41)); wait_color(slot2,(255,245,173))
    # A real drag within the map changes the grid pixels in the projected video.
    a, b = xy((1240,670)), xy((1300,700))
    box = (*xy((1100,620)),*xy((1550,790)))
    def patch():
        return Image.open(io.BytesIO(out.screenshot())).crop(box).tobytes()
    initial = patch()
    out.mouse.move(*a); out.mouse.down(); out.mouse.move(*b,steps=4); out.mouse.up()
    expect(state).to_contain_text("Practice map offset:")
    for _ in range(20):
        if patch() != initial: break
        page.wait_for_timeout(80)
    else: raise AssertionError("Map did not move in the rendered video")
    out.mouse.move(*slot2); out.mouse.down()
    out.keyboard.press("Escape"); out.mouse.up()
    expect(button).to_have_text("Enable Workspace input")
    button.click()
    out.mouse.move(*slot2); out.mouse.down(); out.mouse.move(slot2[0],1); out.mouse.up()
    expect(button).to_have_text("Enable Workspace input")
    print("PASS: extension, projected bag click and drop, map pan, letterbox drag cancellation",flush=True)

    # Capture a real canvas stream, then instrument just the native messaging boundary.
    page.evaluate("""() => {
      window.log=[]; window.activePort=null; window.delayDrag=false;
      chrome.runtime.connectNative = name => {
        if(name !== 'org.offhand.workspace_probe') throw Error('Wrong host');
        let receive, disconnect;
        const port={onMessage:{addListener:f=>receive=f},onDisconnect:{addListener:f=>disconnect=f},
          disconnect(){},postMessage(m){
            log.push(m);
            let response=m.op==='bind'?{type:'bound',pid:123,windowID:10,display:1,width:4500,height:1080,workspace:[0,0,1920,1080]}
              :m.op==='end'?{type:'ended'}:{type:'ack',op:m.op};
            if(m.op==='drag' && delayDrag) {window.ackDrag=()=>receive(response);return;}
            setTimeout(()=>receive(response),1);
          }};
        window.activePort=port; return port;
      };
      navigator.mediaDevices.getDisplayMedia=async()=>{
        const c=document.createElement('canvas'); c.width=4500;c.height=1080;
        const ctx=c.getContext('2d');window.tick=setInterval(()=>ctx.fillRect(0,0,100,100),90);
        const stream=c.captureStream(8), track=stream.getVideoTracks()[0];
        window.liveTrack=track;const get=track.getSettings.bind(track);
        track.getSettings=()=>({...get(),displaySurface:'window'}); return stream;
      }
    }""")
    page.locator("#live").click(); expect(status).to_have_text("Live window projection running.")
    button.click(); expect(button).to_have_text("Enable for WoW PID 123")
    out.mouse.click(*slot1)
    assert not page.evaluate("log.some(m=>m.op==='down')")
    button.click()
    outputs["game"].mouse.click(200,200)
    out.mouse.click(200,1)
    out.mouse.click(*slot1,button="right")
    out.keyboard.down("Shift"); out.mouse.click(*slot1); out.keyboard.up("Shift")
    assert not page.evaluate("log.some(m=>m.op==='down')")
    out.mouse.click(*slot1)
    wait_js("log.filter(m=>m.op==='up').length===1")
    page.evaluate("delayDrag=true")
    out.mouse.move(*slot1); out.mouse.down(); out.mouse.move(*slot2,steps=12); out.mouse.up()
    wait_js("typeof ackDrag === 'function'")
    page.evaluate("delayDrag=false;ackDrag()")
    wait_js("log.filter(m=>m.op==='up').length===2")
    events = page.evaluate("log.filter(m=>['down','drag','up'].includes(m.op))")
    assert [e["op"] for e in events][:3] == ["down","up","down"]
    assert len(events) <= 7 and events[-1]["op"]=="up" and any(e["op"]=="drag" for e in events)
    assert abs(events[-1]["x"]-390)<=2 and abs(events[-1]["y"]-(1079-650))<=2
    out.mouse.down()
    page.evaluate("liveTrack.dispatchEvent(new Event('ended'))")
    expect(button).to_have_text("Enable Workspace input")
    wait_js("log.at(-1).op==='end'")
    out.mouse.up()
    assert page.evaluate("log.at(-1).op")== "end"
    page.evaluate("clearInterval(tick)")
    print("PASS: explicit live pairing, Mainhand/letterbox exclusion, ordered drag under backpressure, capture-loss shutdown",flush=True)


if __name__ == "__main__":
    directory = Path(sys.argv[1]).resolve() if len(sys.argv)>1 else ROOT
    with sync_playwright() as p, TemporaryDirectory() as profile:
        ctx = p.chromium.launch_persistent_context(profile, channel="chromium",headless=True,
              args=["--disable-extensions-except="+str(directory),"--load-extension="+str(directory)])
        try: exercise(ctx,directory)
        finally: ctx.close()
