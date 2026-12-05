"use strict";
function practiceWorkspace(s, ctx) {
    const r = s.layout.regions.workspace, top = r.y + s.trim;
    const size = Math.max(8, Math.floor(Math.min(r.width * 0.11, r.height * 0.15)));
    const slots = [0,1,2].map(i => ({x:r.width*0.07+i*(size+4), y:r.height*0.54, w:size, h:size}));
    const map = {x:r.width*0.52, y:r.height*0.53, w:r.width*0.38, h:r.height*0.31};
    let item = 0, selected = false, offset = [0,0], held = null;
    const inside = (p,b) => p[0]>=b.x && p[1]>=b.y && p[0]<b.x+b.w && p[1]<b.y+b.h;
    function draw() {
        ctx.save(); ctx.translate(r.x, top);
        for (const [i,b] of slots.entries()) {
            ctx.fillStyle = "#292929"; ctx.fillRect(b.x,b.y,b.w,b.h);
            if (i === item) {
                ctx.fillStyle = selected ? "#fff5ad" : "#6ed9ff";
                ctx.fillRect(b.x+5,b.y+5,b.w-10,b.h-10);
            }
        }
        ctx.beginPath(); ctx.rect(map.x,map.y,map.w,map.h); ctx.clip();
        ctx.fillStyle = "#283e36"; ctx.fillRect(map.x,map.y,map.w,map.h);
        ctx.strokeStyle = "#83b997"; ctx.lineWidth = 3; ctx.beginPath();
        for (let x=map.x+(offset[0]%40)-40; x<map.x+map.w; x+=40) {ctx.moveTo(x,map.y);ctx.lineTo(x,map.y+map.h);}
        for (let y=map.y+(offset[1]%40)-40; y<map.y+map.h; y+=40) {ctx.moveTo(map.x,y);ctx.lineTo(map.x+map.w,y);}
        ctx.stroke(); ctx.restore();
    }
    function handle(m) {
        const p = [m.x-r.x, s.layout.height-1-m.y-r.y];
        if (m.op === "down") {
            held = inside(p,slots[item]) ? {kind:"bag",start:p} :
                inside(p,map) ? {kind:"map",start:p,origin:[...offset]} : null;
        } else if (held) {
            if (held.kind === "map") {
                offset = [held.origin[0]+p[0]-held.start[0], held.origin[1]+p[1]-held.start[1]];
                $("inputState").textContent = "Practice map offset: " + offset.join(", ");
            } else if (m.op === "up") {
                const i = slots.findIndex(b=>inside(p,b));
                if (i === item) selected = !selected;
                if (i >= 0) item = i;
                $("inputState").textContent = "Practice bag slot " + (item+1) + (selected ? " selected." : ".");
            }
            if (m.op === "up") held = null;
        }
        draw();
    }
    draw();
    return {handle, cancel:()=>{ held=null; }};
}
