// A local example only. It never reads the desktop or changes the player's setup.
(() => {
    const host = document.querySelector('[data-setup-tour]');
    if (!host) return;
    const layouts = {
        pair: ['Side by side', 'Choose two displays. Mainhand is where you play. Swap sides to try the other screen.'],
        stack: ['Stacked', 'Select both displays and set Mainhand to the wide screen. Arrange them in Windows as they sit on your desk.'],
        portrait: ['Portrait workspace', 'Choose the landscape screen for Mainhand. Offhand can use the portrait display beside it.'],
        triple: ['Three displays', 'Keep Mainhand for the game. Use Advanced → Workspace layout → Multiple workspaces and choose a default workspace.'],
        split: ['One ultrawide', 'On a single 32:9 or 32:10 display, use Single-display 32:9 split. Choose the side where you want to play.']
    };
    const steps = [
        ['Choose your game screen', ''],
        ['Span the window', 'WoW may look stretched. Return to the in-game guide and choose Reload UI when prompted.'],
        ['Check the split', 'Check Mainhand is on the correct screen. If offered, choose Confirm & open map to try the map before HUD setup.'],
        ['Try your map', 'Check that you can reach the map title bar, then finish HUD setup. To return to one window, choose Restore Window in Companion.']
    ];
    host.innerHTML = `
        <div class="st-art" aria-hidden="true">
            <div class="st-game"><i></i><span>Mainhand</span></div>
            <div class="st-work"><i></i><span>Offhand</span></div>
            <div class="st-extra"><i></i><span>Offhand 2</span></div>
            <b></b>
        </div>
        <div class="st-copy">
            <label class="st-layout">Try a layout <select></select></label>
            <div role="status" aria-atomic="true">
                <small></small><h3></h3><p></p>
            </div>
            <div class="st-controls">
                <button type="button" class="st-swap">Swap sides</button>
                <button type="button" class="st-back">Back</button>
                <button type="button" class="st-next">Next</button>
                <button type="button" class="st-motion">Pause animation</button>
            </div>
        </div>`;
    const element = selector => host.querySelector(selector);
    const next = element('.st-next');
    const back = element('.st-back');
    const motion = element('.st-motion');
    motion.addEventListener('click', () => {
        const paused = host.classList.toggle('st-paused');
        motion.textContent = paused ? 'Resume animation' : 'Pause animation';
    });
    const layout = element('select');
    for (const [value, [name]] of Object.entries(layouts)) layout.add(new Option(name, value));
    let step = 0;
    function show() {
        const reversed = host.classList.contains('st-reverse');
        const stacked = layout.value === 'stack';
        const side = stacked ? (reversed ? 'above' : 'below') : (reversed ? 'on the right' : 'on the left');
        host.dataset.step = step;
        host.dataset.layout = layout.value;
        element('.st-swap').textContent = stacked ? 'Swap top/bottom' : 'Swap sides';
        element('.st-work span').textContent = layout.value === 'triple' ? 'Offhand 1' : 'Offhand';
        element('small').textContent = `Example ${step + 1} of ${steps.length} · Game ${side}`;
        element('h3').textContent = steps[step][0];
        element('p').textContent = step ? steps[step][1] : layouts[layout.value][1];
        if (!step && document.activeElement === back) next.focus();
        back.disabled = !step;
        next.textContent = step === steps.length - 1 ? 'Start over' : 'Next';
    }
    layout.addEventListener('change', () => { step = 0; show(); });
    element('.st-swap').addEventListener('click', () => {
        host.classList.toggle('st-reverse');
        show();
    });
    back.addEventListener('click', () => { if (step) { step--; show(); } });
    next.addEventListener('click', () => { step = (step + 1) % steps.length; show(); });
    show();
})();
