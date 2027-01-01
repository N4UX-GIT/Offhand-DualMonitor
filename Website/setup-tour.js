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
            <span class="st-sample"></span><b></b>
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
                <button type="button" class="st-compare">Show before</button>
                <button type="button" class="st-undo" hidden>Try Restore Window</button>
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
    const route = host.closest('.map-route');
    const scenes = route ? [...route.querySelectorAll('[data-scene]')] : [];
    const stepNames = ['desk', 'span', 'reload', 'map'];
    const controls = element('.st-controls');
    const compare = element('.st-compare');
    const undo = element('.st-undo');
    const art = element('.st-art');
    const status = element('[role=status]');
    let step = 0;
    let scene = 'desk';
    let pin = false;
    let activeSection = null;

    // Use actual screen centers so mirrored, portrait and stacked examples
    // take the same path, including when text size or orientation changes.
    function measure() {
        const area = art.getBoundingClientRect();
        const game = element('.st-game i').getBoundingClientRect();
        const work = element('.st-work i').getBoundingClientRect();
        if (!area.width) return;
        const x = game.left + game.width / 2;
        const y = game.top + game.height / 2;
        art.style.setProperty('--start-x', (x - area.left) + 'px');
        art.style.setProperty('--start-y', (y - area.top) + 'px');
        art.style.setProperty('--dx', (work.left + work.width / 2 - x) + 'px');
        art.style.setProperty('--dy', (work.top + work.height / 2 - y) + 'px');
        const size = Math.min(game.width, work.width, game.height * 1.9, work.height * 1.9);
        art.style.setProperty('--map-width', (size * .88) + 'px');
    }

    function show(name, fromScroll = false) {
        if (name !== scene) host.classList.remove('st-before', 'st-comparing');
        scene = name;
        step = name === 'guide' ? 0 : name === 'restore' ? 3 : stepNames.indexOf(name);
        const reversed = host.classList.contains('st-reverse');
        const stacked = layout.value === 'stack';
        const side = stacked ? (reversed ? 'above' : 'below') : (reversed ? 'on the right' : 'on the left');
        const before = host.classList.contains('st-before');
        const restored = scene === 'restore';
        const comparing = scene === 'desk';
        const focused = document.activeElement;
        // Scroll updates should never speak over a screen reader reading the guide.
        status.setAttribute('aria-live', fromScroll ? 'off' : 'polite');
        host.dataset.step = step;
        host.dataset.view = scene;
        host.classList.toggle('st-arrival', fromScroll && scene === 'map');
        host.dataset.layout = layout.value;
        element('.st-swap').textContent = stacked ? 'Swap top/bottom' : 'Swap sides';
        element('.st-work span').textContent = layout.value === 'triple' ? 'Offhand 1' : 'Offhand';
        element('small').textContent = (restored ? 'Restore Window' :
            'Example ' + (step + 1) + ' of ' + steps.length) + ' · Game ' + side;
        let [title, text] = steps[step];
        if (!step) text = layouts[layout.value][1];
        if (before) {
            title = 'Before Offhand';
            text = 'The open map covers the game. Compare this with the same desk using Offhand.';
        } else if (scene === 'guide') {
            title = 'Open the guide in WoW';
            text = 'Check your backup. Choose a placement method, then switch to Windowed mode if prompted.';
        } else if (restored) {
            title = 'Back to one window';
            text = 'Restore Window returns WoW to its previous window. Check your HUD separately in game.';
        }
        element('h3').textContent = title;
        element('p').textContent = text;
        compare.hidden = !comparing;
        compare.textContent = before ? 'Show with Offhand' : 'Show before';
        undo.hidden = step !== 3;
        undo.textContent = restored ? 'Show map' : 'Try Restore Window';
        if ((!step && focused === back) || (controls.contains(focused) && !focused.getClientRects().length)) {
            next.focus({preventScroll: true});
        }
        back.disabled = !step;
        next.textContent = step === steps.length - 1 ? 'Start over' : 'Next';
        measure();
    }

    // A manual step also takes the reader to the matching text on a wide
    // screen. Keep browser history for actual link navigation only.
    function select(name) {
        show(name);
        if (!pin) return;
        const target = scenes.find(node => node.dataset.scene === name);
        activeSection = target;
        target.scrollIntoView({block: 'start', behavior: 'instant'});
    }

    layout.addEventListener('change', () => {
        host.classList.remove('st-comparing', 'st-before');
        select('desk');
    });
    element('.st-swap').addEventListener('click', () => {
        host.classList.remove('st-comparing');
        host.classList.toggle('st-reverse');
        show(scene);
    });
    compare.addEventListener('click', () => {
        host.classList.add('st-comparing');
        host.classList.toggle('st-before');
        show('desk');
    });
    undo.addEventListener('click', () => select(scene === 'restore' ? 'map' : 'restore'));
    back.addEventListener('click', () => { if (step) select(stepNames[step - 1]); });
    next.addEventListener('click', () => select(stepNames[(step + 1) % steps.length]));
    show('desk');

    // The two reference pages, phones, and short viewports use manual steps.
    // Position changes never capture scroll input, change the hash or move focus.
    function sync() {
        if (!route) return;
        pin = getComputedStyle(host).position === 'sticky' && host.offsetHeight + 135 <= innerHeight;
        host.classList.toggle('st-too-tall', !pin);
        if (!pin) { activeSection = null; return; }
        const line = Math.min(innerHeight * .38, 280);
        const target = scenes.filter(node => node.getBoundingClientRect().top <= line).pop() || scenes[0];
        if (target !== activeSection) {
            activeSection = target;
            show(target.dataset.scene, true);
        }
    }
    let queued = false;
    function requestSync() {
        if (queued) return;
        queued = true;
        requestAnimationFrame(() => { queued = false; sync(); });
    }
    if (route) {
        window.addEventListener('scroll', requestSync, {passive: true});
        window.addEventListener('pageshow', requestSync);
        window.addEventListener('hashchange', requestSync);
        sync();
    }
    if (typeof ResizeObserver === 'function') {
        const observer = new ResizeObserver(() => { measure(); requestSync(); });
        observer.observe(host);
        observer.observe(art);
        if (route) observer.observe(route);
    }
    window.addEventListener('resize', () => { measure(); requestSync(); });
})();
