"use strict";
// One native port per pairing. Keep at most one unacknowledged operation;
// replace consecutive drag positions while preserving press and release ordering.
function pairWorkspace(s, bound, failed) {
    if (!globalThis.chrome?.runtime?.connectNative) throw Error("Open the installed Offhand projector extension for live input.");
    const port = chrome.runtime.connectNative("org.offhand.workspace_probe");
    let waiting = "bind", queue = [], closing = false, closed = false;
    let deadline;
    function timed() { clearTimeout(deadline); deadline = setTimeout(() => fail("Input helper timed out."), 4000); }
    function send(m) { waiting = m.op; port.postMessage(m); timed(); }
    function enqueue(m) {
        if (closing || closed) return;
        if (!waiting) send(m);
        else if (m.op === "drag" && queue.at(-1)?.op === "drag") queue[queue.length-1] = m;
        else if (queue.length < 16) queue.push(m);
        else fail("Input helper fell behind.");
    }
    function finish() {
        if (closed) return;
        closed = true; clearInterval(heartbeat); clearTimeout(deadline); port.disconnect();
    }
    function end() {
        if (closing || closed) return;
        closing = true; queue = []; clearInterval(heartbeat);
        // Already posted events precede end on this port. The host balances a held press.
        try { port.postMessage({op:"end"}); } catch { finish(); return; }
        clearTimeout(deadline); deadline = setTimeout(finish, 1000);
    }
    function fail(reason) { if (!closing && !closed) { end(); failed(reason); } }
    port.onMessage.addListener(m => {
        if (closing) { if (m.type === "ended" || m.type === "error") finish(); return; }
        if (m.type === "error") { fail(m.message); return; }
        if (waiting === "bind" && m.type === "bound") {
            const r = s.layout.regions.workspace;
            const expected = [r.x, s.layout.height-r.y-r.height, r.width, r.height];
            if (m.width !== s.layout.width || m.height !== s.layout.height ||
                !Array.isArray(m.workspace) || expected.some((v,i) => v !== m.workspace[i])) {
                fail("The helper and projected Workspace disagree."); return;
            }
            bound(m);
        } else if (m.type !== "ack" || m.op !== waiting) { fail("Unexpected input helper reply."); return; }
        waiting = null; clearTimeout(deadline);
        if (queue.length) send(queue.shift());
    });
    port.onDisconnect.addListener(() => {
        const reason = chrome.runtime.lastError?.message || "Input helper disconnected.";
        const notify = !closing && !closed;
        closed = true; clearTimeout(deadline); clearInterval(heartbeat);
        if (notify) failed(reason);
    });
    const heartbeat = setInterval(() => { if (!waiting && !closing) enqueue({op:"ping"}); }, 1000);
    send({op:"bind", digest:s.layout.digest});
    return {send:enqueue, end};
}

let input = null;
function disarm(reason = "") {
    const old = input;
    input = null;
    if (old) {
        if (old.s.practice) old.s.practice.cancel();
        old.link?.end();
        if (old.id != null && old.capture?.hasPointerCapture(old.id)) old.capture.releasePointerCapture(old.id);
    }
    $("input").textContent = "Enable Workspace input";
    $("inputState").textContent = reason;
}
function enableInput() {
    const s = session;
    if (!s?.ready) { disarm("Start the test pattern or live projection first."); return; }
    if (input?.state === "paired") {
        input.link.send({op:"arm"});
        input.state = "armed";
    } else if (input) { disarm("Workspace input off."); return; }
    else {
        const current = {s, state:s.practice ? "armed" : "pairing", id:null};
        input = current;
        if (!s.practice) {
            try {
                current.link = pairWorkspace(s, m => {
                    if (input !== current) return;
                    current.state = "paired";
                    $("input").textContent = "Enable for WoW PID " + m.pid;
                    $("inputState").textContent = "Verify the shared game is WoW PID " + m.pid +
                        ", window " + m.windowID + ", source display " + m.display + ".";
                }, reason => { if (input === current) disarm(reason); });
                $("input").textContent = "Cancel pairing";
                $("inputState").textContent = "Checking the running game and its installed layout…";
                return;
            } catch (e) { disarm(e.message); return; }
        }
    }
    $("input").textContent = "Disable Workspace input";
    $("inputState").textContent = s.practice ? "Practice: click or drag the blue bag item, or drag the grid to pan." :
        "Workspace input enabled. Escape turns it off.";
}
function wireWorkspace(win) {
    const capture = win.document.documentElement;
    function point(e) {
        const s = input.s, r = s.layout.regions.workspace;
        return ProjectionLayout.canvasPoint(s.layout, r, ProjectionLayout.fit(r, win.innerWidth, win.innerHeight), e.clientX, e.clientY);
    }
    function emit(phase, p) {
        const m = {op:phase, x:p[0], y:p[1]};
        if (input.s.practice) input.s.practice.handle(m);
        else input.link.send(m);
    }
    win.addEventListener("pointerdown", e => {
        if (!e.isTrusted || input?.state !== "armed" || !e.isPrimary || e.pointerType !== "mouse" ||
            e.button !== 0 || e.buttons !== 1 || e.shiftKey || e.ctrlKey || e.metaKey || e.altKey || input.id != null) return;
        const p = point(e);
        if (!p) return;
        e.preventDefault();
        capture.setPointerCapture(e.pointerId);
        input.id = e.pointerId; input.capture = capture;
        emit("down", p);
    });
    function held(e) { return e.isTrusted && input?.state === "armed" && input.id === e.pointerId; }
    win.addEventListener("pointermove", e => {
        if (!held(e)) return;
        const p = point(e);
        if (!p || e.buttons !== 1) { disarm("Drag interrupted. Workspace input off."); return; }
        emit("drag", p);
    });
    win.addEventListener("pointerup", e => {
        if (!held(e)) return;
        const p = point(e);
        if (!p || e.button !== 0) { disarm("Drag interrupted. Workspace input off."); return; }
        input.id = null;
        emit("up", p);
        if (capture.hasPointerCapture(e.pointerId)) capture.releasePointerCapture(e.pointerId);
    });
    for (const event of ["pointercancel","lostpointercapture"]) win.addEventListener(event, e => {
        if (held(e)) disarm("Drag cancelled. Workspace input off.");
    });
    for (const event of ["blur","resize"]) win.addEventListener(event, () => {
        if (input?.id != null) disarm("Workspace changed during a drag. Input off.");
    });
    win.addEventListener("keydown", e => { if (e.key === "Escape") disarm("Workspace input off."); });
}
