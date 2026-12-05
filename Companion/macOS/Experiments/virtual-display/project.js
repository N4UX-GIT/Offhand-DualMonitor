"use strict";
const $ = id => document.getElementById(id);
const roles = {game: "Mainhand", workspace: "Workspace"};
const outputs = new Map();
const demo = {width: 4500, height: 1080, regions: {
    game: {x: 1920, y: 0, width: 2580, height: 1080},
    workspace: {x: 0, y: 0, width: 1920, height: 1080}
}};
let layout = null, session = null, fileRevision = 0;
let details = null;
function status(message) { $("status").textContent = message; }
function describe() {
    $("layout").textContent = layout ? "Drawable: " + layout.width + " × " + layout.height + " px" :
        "Test pattern default: 4500 × 1080 px. Live capture needs a layout file.";
}
function stop(message = "Projection stopped.") {
    disarm();
    const old = session;
    session = null;
    if (old) {
        clearInterval(old.pulse);
        clearInterval(old.metrics);
        clearInterval(old.watchdog);
        clearTimeout(old.timeout);
        old.stream?.getTracks().forEach(track => track.stop());
    }
    for (const output of outputs.values()) {
        if (output.win.closed) continue;
        output.stage.hidden = true;
        output.video.srcObject = null;
    }
    $("stop").disabled = true;
    $("point").textContent = "";
    $("metrics").textContent = "";
    status(message);
}
function position(output) {
    const s = session;
    if (!s || output.win.closed || !s.ready) return;
    const r = s.layout.regions[output.role];
    const f = ProjectionLayout.fit(r, output.win.innerWidth, output.win.innerHeight);
    Object.assign(output.stage.style, {
        left: f.x + "px", top: f.y + "px", width: r.width * f.scale + "px", height: r.height * f.scale + "px"
    });
    Object.assign(output.video.style, {
        width: s.layout.width * f.scale + "px", height: (s.layout.height + s.trim) * f.scale + "px",
        left: -r.x * f.scale + "px", top: -(r.y + s.trim) * f.scale + "px"
    });
}
function openOutput(role) {
    const existing = outputs.get(role);
    if (existing && !existing.win.closed) { existing.win.focus(); return; }
    if (session) stop("An output closed. Start projection again.");
    const win = window.open("", "_blank", "popup,width=800,height=500");
    if (!win) { status("Allow pop-ups for this page, then open the output again."); return; }
    const doc = win.document;
    doc.title = "Offhand · " + roles[role];
    doc.documentElement.style.cssText = "background:black;color:white;font:16px system-ui";
    doc.body.style.cssText = "margin:0;overflow:hidden";
    const stage = doc.createElement("div"), video = doc.createElement("video");
    stage.style.cssText = "position:absolute;overflow:hidden;pointer-events:none";
    stage.hidden = true;
    video.style.cssText = "position:absolute;max-width:none;max-height:none;object-fit:fill";
    video.muted = video.playsInline = video.autoplay = true;
    stage.append(video); doc.body.append(stage);
    const output = {win, stage, video, role};
    outputs.set(role, output);
    if (role === "workspace") wireWorkspace(win);
    win.addEventListener("resize", () => position(output));
    win.addEventListener("dblclick", () => {
        if (role === "workspace" && input) return;
        const action = doc.fullscreenElement ? doc.exitFullscreen() : doc.documentElement.requestFullscreen();
        action.catch(e => status(e.message));
    });
    win.addEventListener("click", e => {
        if (!session?.ready) return;
        const r = session.layout.regions[role];
        const f = ProjectionLayout.fit(r, win.innerWidth, win.innerHeight);
        const p = ProjectionLayout.canvasPoint(session.layout, r, f, e.clientX, e.clientY);
        $("point").textContent = roles[role] + (p ? " · addon pixel (" + p.join(", ") + ")" : " · outside the image");
    });
    win.addEventListener("pagehide", () => {
        if (outputs.get(role) === output) { outputs.delete(role); stop(roles[role] + " closed."); }
    });
    status(roles[role] + " output opened.");
}
function makePattern(s) {
    const canvas = document.createElement("canvas");
    canvas.width = s.layout.width; canvas.height = s.layout.height + s.trim;
    if (canvas.width * canvas.height > 32000000) throw Error("Test pattern limit is 32 megapixels.");
    const ctx = canvas.getContext("2d");
    ctx.fillStyle = "#804080"; ctx.fillRect(0, 0, canvas.width, canvas.height);
    for (const role of Object.keys(roles)) {
        const r = s.layout.regions[role], top = r.y + s.trim;
        ctx.fillStyle = role === "game" ? "#175979" : "#9d4524";
        ctx.fillRect(r.x, top, r.width, r.height);
        const mark = Math.min(80, Math.floor(Math.min(r.width, r.height) / 5));
        for (const [x,y,color] of [[0,0,"#ff0000"],[r.width-mark,0,"#00ff00"],
            [0,r.height-mark,"#0000ff"],[r.width-mark,r.height-mark,"#ffff00"]]) {
            ctx.fillStyle = color; ctx.fillRect(r.x+x, top+y, mark, mark);
        }
        ctx.fillStyle = "white"; ctx.font = Math.max(18, mark) + "px system-ui"; ctx.textAlign = "center";
        ctx.fillText(roles[role], r.x + r.width / 2, top + r.height * 0.38);
    }
    s.practice = practiceWorkspace(s, ctx);
    const stream = canvas.captureStream(4);
    let tick = false;
    function animate() {
        tick = !tick;
        for (const r of Object.values(s.layout.regions)) {
            ctx.fillStyle = tick ? "white" : "#222";
            ctx.fillRect(r.x + r.width / 3, s.trim + r.y + r.height * 0.7, 20, 20);
        }
    }
    s.pulse = setInterval(animate, 250);
    animate();
    return stream;
}
async function start(pattern) {
    stop();
    if (Object.keys(roles).some(role => !outputs.get(role) || outputs.get(role).win.closed)) {
        status("Open both output windows first."); return;
    }
    if (!pattern && !layout) { status("Load the layout file from the selected WoW installation."); return; }
    const trim = $("trim").valueAsNumber;
    if (!Number.isInteger(trim) || trim < 0 || trim > 256) { status("Enter a title-bar height from 0 to 256 pixels."); return; }
    const s = {layout: layout || demo, trim, ready: false};
    session = s; $("stop").disabled = false;
    try {
        let stream;
        if (pattern) stream = makePattern(s);
        else {
            status("In the sharing dialog choose the WoW window on your virtual display.");
            stream = await navigator.mediaDevices.getDisplayMedia({audio: false, video: {
                displaySurface: "window", resizeMode: "none", frameRate: {ideal: 60}, width: {ideal: s.layout.width},
                height: {ideal: s.layout.height + trim}
            }, surfaceSwitching: "exclude"});
        }
        if (session !== s) { stream.getTracks().forEach(t => t.stop()); return; }
        s.stream = stream;
        const track = stream.getVideoTracks()[0];
        if (!pattern && track.getSettings().displaySurface !== "window")
            throw Error("Choose an individual WoW window in a browser that identifies window captures.");
        for (const event of ["ended", "mute"]) track.addEventListener(event, () => {
            if (session === s) stop("Capture ended or was interrupted. Recheck WoW and the displays.");
        });
        s.watchdog = setInterval(() => {
            if (track.readyState === "ended" || [...outputs.values()].some(o => o.win.closed)) {
                stop("An output or the source closed. Recheck the display setup.");
            }
        }, 1000);
        function checkSize() {
            if (session !== s) return;
            for (const {video} of outputs.values()) {
                if (!video.videoWidth) return;
                if (video.videoWidth !== s.layout.width || video.videoHeight !== s.layout.height + trim) {
                    stop("Captured " + video.videoWidth + " × " + video.videoHeight + " px; expected " +
                        s.layout.width + " × " + (s.layout.height + trim) + ". Check the window, layout and title bar.");
                    return;
                }
            }
            if (!s.ready && !pattern) {
                const video = outputs.get("game").video;
                if (video.getVideoPlaybackQuality) {
                    let previous = video.getVideoPlaybackQuality(), since = performance.now();
                    s.metrics = setInterval(() => {
                        const next = video.getVideoPlaybackQuality(), now = performance.now();
                        const frames = next.totalVideoFrames - previous.totalVideoFrames;
                        const dropped = next.droppedVideoFrames - previous.droppedVideoFrames;
                        $("metrics").textContent = "Mainhand video: " + ((frames-dropped)*1000/(now-since)).toFixed(1) +
                            " frames/s presented, " + dropped + " dropped in this interval.";
                        previous = next; since = now;
                    }, 2000);
                }
            }
            s.ready = true; clearTimeout(s.timeout);
            for (const output of outputs.values()) { position(output); output.stage.hidden = false; }
            status(pattern ? "Test pattern running." : "Live window projection running.");
        }
        s.timeout = setTimeout(() => { if (session === s && !s.ready) stop("No video frames arrived."); }, 10000);
        for (const {video} of outputs.values()) {
            video.onresize = video.onloadeddata = checkSize;
            video.onerror = () => { if (session === s) stop("Video output failed."); };
            video.srcObject = stream;
            video.play().catch(e => { if (session === s) stop(e.message); });
        }
    } catch (e) { if (session === s) stop(e.message); }
}
$("file").onchange = async () => {
    stop();
    layout = null; describe();
    const revision = ++fileRevision, file = $("file").files[0];
    if (!file) return;
    try {
        if (file.size > 131072) throw Error("The layout file is too large.");
        const bytes = await file.arrayBuffer();
        const parsed = ProjectionLayout.fromBridge(new TextDecoder().decode(bytes));
        const digest = await crypto.subtle.digest("SHA-256", bytes);
        parsed.digest = Array.from(new Uint8Array(digest), v => v.toString(16).padStart(2,"0")).join("");
        if (revision !== fileRevision) return;
        layout = parsed; describe(); status("Layout loaded.");
    } catch (e) { if (revision === fileRevision) status(e.message); }
};
$("trim").onchange = () => stop("Capture dimensions changed. Start projection again.");
for (const role of Object.keys(roles)) $(role).onclick = () => openOutput(role);
$("input").onclick = enableInput;
$("pattern").onclick = () => start(true); $("live").onclick = () => start(false); $("stop").onclick = () => stop();
$("watch").onclick = async () => {
    try {
        if (!window.getScreenDetails) throw Error("Screen change notifications are unavailable here. Stop before rearranging displays.");
        details = await window.getScreenDetails();
        const changed = () => stop("Display configuration changed. Recheck the source and output windows.");
        const watchScreens = () => { for (const screen of details.screens) screen.onchange = changed; };
        details.onscreenschange = () => { watchScreens(); changed(); };
        watchScreens();
        $("watch").disabled = true;
        status("Watching for display configuration changes.");
    } catch (e) { status(e.message); }
};
window.addEventListener("pagehide", () => { stop(); for (const o of outputs.values()) o.win.close(); });
describe();
