// A local example only. It never reads the desktop or changes the player's setup.
(() => {
    const host = document.querySelector('[data-setup-tour]');
    if (!host) return;
    const steps = [
        ['Choose your game screen', 'Mainhand is where you play. Swap sides here to see how Offhand would look on the other side.'],
        ['Span the window', 'WoW can look stretched across both screens. Return to the in-game guide and choose Reload UI when prompted.'],
        ['Check the split', 'Confirm the layout if Mainhand is on the correct screen. Check that your action bars are inside Mainhand.'],
        ['Try your map', 'Choose Open map on Offhand if offered. Check that you can reach the title bar. To use one screen again with Companion, choose Restore Window.']
    ];
    host.innerHTML = `
        <div class="st-art" aria-hidden="true">
            <div class="st-game"><i></i><span>Mainhand</span></div>
            <div class="st-work"><i></i><span>Offhand</span></div>
            <b></b>
        </div>
        <div class="st-copy">
            <div role="status" aria-atomic="true">
                <small></small><h3></h3><p></p>
            </div>
            <div class="st-controls">
                <button type="button" class="st-swap">Swap sides</button>
                <button type="button" class="st-back">Back</button>
                <button type="button" class="st-next">Next</button>
            </div>
        </div>`;
    const element = selector => host.querySelector(selector);
    const next = element('.st-next');
    const back = element('.st-back');
    let step = 0;
    function show() {
        const side = host.classList.contains('st-reverse') ? 'right' : 'left';
        host.dataset.step = step;
        element('small').textContent = `Example ${step + 1} of ${steps.length} · Game on the ${side}`;
        element('h3').textContent = steps[step][0];
        element('p').textContent = steps[step][1];
        back.disabled = !step;
        next.textContent = step === steps.length - 1 ? 'Start over' : 'Next';
    }
    element('.st-swap').addEventListener('click', () => {
        host.classList.toggle('st-reverse');
        show();
    });
    back.addEventListener('click', () => { if (step) { step--; show(); } });
    next.addEventListener('click', () => { step = (step + 1) % steps.length; show(); });
    show();
})();
