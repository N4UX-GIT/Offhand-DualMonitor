// A local example. Only explicit download links leave the desk.
(() => {
    const $ = selector => document.querySelector(selector);
    const all = selector => [...document.querySelectorAll(selector)];
    const root = document.documentElement;
    const chapters = all('.chapter');
    const links = all('.top nav a');
    const drawer = $('#drawer');
    if (!drawer.showModal) return;
    const desktop = matchMedia('(min-width: 1024px) and (min-height: 680px)');
    const compare = $('#compare');
    const uncover = $('#uncover');
    const swap = $('#swap');
    const method = $('#method');
    const menu = $('.site-menu');
    const layout = $('#layout');
    const controls = $('.hardware');
    const pitch = $('#pitch');
    const placement = $('#placement');
    const layouts = {
        portrait: [pitch.textContent, placement.textContent],
        pair: ['Keep the game centered on one display. Move the map, bags and chat to the monitor beside it.', placement.textContent],
        stack: ['Keep the game on one display and your workspace above or below it.',
            'Match the display order in Windows. Select both screens in Companion and choose Mainhand.'],
        triple: ['Keep WoW in the center and your map on one side. Leave a third screen for desktop apps.',
            'Select your game and workspace displays in Companion. For a second workspace, choose Advanced → Workspace layout → Multiple workspaces.'],
        wide: ['Play on one side of a single ultrawide. Keep your map and other panels open on the other side.',
            'Select one 32:9 or 32:10 screen. Enable Single-display 32:9 split and choose Game side.']
    };
    for (const chapter of chapters) {
        const monitor = document.createElement('div');
        monitor.className = 'monitor third';
        monitor.innerHTML = `<div class="glass"><a data-proof href="../assets/offhand-companion-multiple-workspaces-20261108.png">
            <img src="../assets/offhand-companion-multiple-workspaces-20261108.png" alt="" loading="lazy">
            <span>Multiple workspaces ↗</span></a></div>`;
        chapter.querySelector('.pair').prepend(monitor);
    }
    for (const glass of all('.world')) {
        glass.insertAdjacentHTML('beforeend', '<span class="game-map" aria-hidden="true"></span>');
    }
    for (const screen of all('.panels')) {
        screen.innerHTML = '<span class="work-map"></span><span class="work-bags"></span><span class="work-chat"></span>';
    }
    function setLayout() {
        resetPreview();
        root.dataset.layout = layout.value;
        [pitch.textContent, placement.textContent] = layouts[layout.value];
        const stacked = layout.value === 'stack';
        swap.lastChild.textContent = stacked ? ' Swap top/bottom' :
            layout.value === 'wide' ? ' Swap sides' : ' Swap screens';
        fit();
    }
    layout.addEventListener('change', setLayout);
    document.addEventListener('click', event => {
        if (!menu.open || event.target.closest('summary') === menu.querySelector('summary')) return;
        const item = event.target.closest('a,button');
        if (menu.contains(event.target) && !item) return;
        if (menu.contains(item)) menu.querySelector('summary').focus({preventScroll:true});
        menu.open = false;
    });
    document.addEventListener('keydown', event => {
        if (event.key === 'Escape' && menu.open) {
            menu.open = false;
            menu.querySelector('summary').focus();
        }
    });
    menu.addEventListener('focusout', event => {
        if (event.relatedTarget && !menu.contains(event.relatedTarget)) menu.open = false;
    });
    const screens = all('.monitor');
    let current = -1;
    let pinned = false;

    const motion = matchMedia('(prefers-reduced-motion:no-preference) and (forced-colors:none)');
    const map = document.createElement('span');
    map.className = 'transfer';
    map.setAttribute('aria-hidden', 'true');
    document.body.append(map);
    function stopTransfer() {
        root.classList.remove('transferring');
        map.getAnimations().forEach(animation => animation.cancel());
    }
    motion.addEventListener('change', stopTransfer);

    // Animate only the map. Use the visible glass, so a swapped desk takes
    // the same path in reverse. Both endpoints also work as still states.
    function transfer(toGame) {
        if (!motion.matches || !pinned) return;
        const game = $('.active .game-map').getBoundingClientRect();
        const work = $('.active .work-map').getBoundingClientRect();
        function position(rect) {
            return {transform: `translate(${rect.x}px, ${rect.y}px) scale(${rect.width / work.width}, ${rect.height / work.height})`};
        }
        const one = position(game);
        const two = position(work);
        map.style.width = work.width + 'px';
        map.style.height = work.height + 'px';
        root.classList.add('transferring');
        const movement = map.animate(toGame ? [two, one] : [one, two], {
            duration: 520, easing: 'ease-in-out'
        });
        movement.onfinish = () => root.classList.remove('transferring');
    }
    function resetPreview() {
        stopTransfer();
        root.classList.remove('before', 'full');
        compare.setAttribute('aria-pressed', 'false');
        uncover.setAttribute('aria-pressed', 'false');
        compare.textContent = 'Show before';
        uncover.textContent = 'See full game';
    }
    function activate(index) {
        if (current === index) return;
        const previous = chapters[current];
        const focusInPrevious = previous?.contains(document.activeElement);
        current = index;
        resetPreview();
        chapters.forEach((section, i) => {
            section.classList.toggle('active', i === current);
            if (i === current) links[i].setAttribute('aria-current', 'step');
            else links[i].removeAttribute('aria-current');
        });
        const intro = current === 0;
        const end = current === chapters.length - 1;
        compare.hidden = uncover.hidden = !intro && !end;
        $('.pager').hidden = intro;
        $('#next').disabled = end;
        $('.position').textContent = current + ' / ' + (chapters.length - 1) + ' · ' + links[current].textContent;
        if (pinned && (focusInPrevious || document.activeElement.hidden || document.activeElement.disabled)) {
            chapters[current].querySelector('h1,h2').focus({preventScroll: true});
        }
    }

    function sync() {
        const line = scrollY + innerHeight * (pinned ? .32 : .38);
        let index = 0;
        for (let i = 1; i < chapters.length; i++) {
            if (chapters[i].offsetTop <= line) index = i;
        }
        if (document.documentElement.scrollHeight - innerHeight - scrollY <= 1) index = chapters.length - 1;
        activate(index);
    }
    let pending = false;
    window.addEventListener('scroll', () => {
        if (pending) return;
        pending = true;
        requestAnimationFrame(() => { pending = false; sync(); });
    }, {passive:true});
    function go(index) {
        if (!chapters[index]) return;
        chapters[index].scrollIntoView({block:'start', behavior:'instant'});
        activate(index);
    }
    function targetIndex() {
        const target = document.getElementById(location.hash.slice(1));
        return chapters.indexOf(target?.closest('.chapter'));
    }
    // Keep room for enlarged fonts. Short or narrow windows get the same
    // instructions as normal document sections, with no nested scrolling.
    function fit() {
        stopTransfer();
        const wasPinned = pinned;
        pinned = desktop.matches;
        root.classList.toggle('immersive', pinned);
        if (pinned && all('.glass').some(el => el.scrollHeight > el.clientHeight + 2 ||
            el.scrollWidth > el.clientWidth + 2)) {
            root.classList.remove('immersive');
            pinned = false;
        }
        const container = pinned ? document.body : $('#mobile-layout');
        if (controls.parentNode !== container) container.append(controls);
        if (!pinned) resetPreview();
        if (current >= 0 && (wasPinned || pinned)) go(current);
    }
    screens.forEach(screen => {
        const foot = document.createElement('span');
        foot.className = 'stand';
        screen.append(foot);
    });
    root.classList.add('ready');
    setLayout();
    if (targetIndex() >= 0 && pinned) go(targetIndex());
    else sync();
    window.addEventListener('resize', fit);
    window.addEventListener('pageshow', sync);
    window.addEventListener('hashchange', () => {
        if (pinned && targetIndex() >= 0) go(targetIndex());
    });
    $('#previous').addEventListener('click', () => go(current - 1));
    $('#next').addEventListener('click', () => go(current + 1));
    swap.addEventListener('click', () => {
        stopTransfer();
        swap.setAttribute('aria-pressed', root.classList.toggle('reversed'));
    });
    compare.addEventListener('click', () => {
        const show = !root.classList.contains('before');
        resetPreview();
        if (show) {
            root.classList.add('before');
            compare.setAttribute('aria-pressed', 'true');
            compare.textContent = 'With Offhand';
        }
        transfer(show);
    });
    uncover.addEventListener('click', () => {
        const show = !root.classList.contains('full');
        resetPreview();
        if (show) {
            root.classList.add('full');
            uncover.setAttribute('aria-pressed', 'true');
            uncover.textContent = 'Show guide';
        }
    });
    function choose(value) {
        method.value = root.dataset.method = value;
        all('#switcher button[data-method]').forEach(button => {
            button.setAttribute('aria-pressed', button.dataset.method === value);
        });
        fit();
    }
    method.addEventListener('change', () => choose(method.value));
    choose(method.value);
    $('#copy-command').addEventListener('click', async event => {
        const button = event.currentTarget;
        const code = $('.command code');
        try {
            await navigator.clipboard.writeText(code.textContent);
            button.textContent = 'Copied';
        } catch {
            const range = document.createRange();
            range.selectNodeContents(code);
            const selection = getSelection();
            selection.removeAllRanges();
            selection.addRange(range);
            button.textContent = 'Text selected';
        }
        setTimeout(() => { button.textContent = 'Copy'; }, 2400);
    });

    // Optional details use a single modal with its own back button. Media
    // and full-length reference pages load only on explicit request.
    const path = [];
    const back = $('.go-back');
    const video = $('#movie video');
    const photos = all('[data-credit]');
    let photo = 0;
    function showPhoto(offset) {
        photo = (photo + offset + photos.length) % photos.length;
        const item = photos[photo];
        const image = $('#photo img');
        image.alt = item.querySelector('img')?.alt || item.textContent.trim();
        image.src = $('#original').href = item.href;
        $('#photo figcaption').textContent = item.dataset.credit || item.textContent.trim();
    }
    function unload() {
        $('#reference').replaceChildren();
        if (video.hasAttribute('src')) {
            video.pause();
            video.removeAttribute('src');
            video.load();
        }
    }
    function display() {
        const {name, trigger} = path[path.length - 1];
        unload();
        const pane = document.getElementById(name);
        for (const other of all('.drawer-body > section')) other.hidden = other !== pane;
        back.hidden = path.length < 2;
        drawer.dataset.pane = name;
        $('#drawer-title').textContent = pane.dataset.title;
        if (name === 'reference') {
            const frame = document.createElement('iframe');
            frame.title = $('#drawer-title').textContent = trigger.textContent.trim();
            frame.name = 'offhand-desk-reference';
            if (trigger.hasAttribute('data-tour')) {
                frame.title = $('#drawer-title').textContent = 'Offhand layout tour';
                frame.src = '../demonstration.html?desk-tour=1';
            } else frame.src = trigger.href;
            pane.append(frame);
        } else if (name === 'photo') {
            photo = photos.indexOf(trigger);
            $('.photo-buttons').hidden = photo === -1;
            if (photo === -1) {
                $('#drawer-title').textContent = trigger.textContent.trim();
                $('#photo img').src = trigger.href;
                $('#photo img').alt = trigger.textContent.trim();
                $('#photo figcaption').textContent = 'Example screen · Controls vary by version and client.';
            } else showPhoto(0);
        } else if (name === 'movie') {
            video.src = trigger.href;
            video.play().catch(() => {}); // Native controls remain available.
        }
        if (!drawer.open) drawer.showModal();
        else $('.close').focus();
        $('.drawer-body').scrollTop = 0;
    }
    document.addEventListener('click', event => {
        const link = event.target.closest('[data-gallery]') ? photos[0] :
            event.target.closest('[data-open], [data-credit], [data-ref], [data-proof], button[data-method]');
        if (!link || event.ctrlKey || event.shiftKey || event.metaKey || event.altKey || event.button) return;
        event.preventDefault();
        if (link.dataset.method) {
            choose(link.dataset.method);
            drawer.close();
            return;
        }
        const name = link.dataset.open || (link.hasAttribute('data-ref') ? 'reference' : 'photo');
        const earlier = path.findIndex(entry => entry.name === name);
        if (earlier !== -1) path.length = earlier;
        path.push({name, trigger:link});
        display();
    });
    $('#prev-photo').addEventListener('click', () => showPhoto(-1));
    $('#next-photo').addEventListener('click', () => showPhoto(1));
    drawer.addEventListener('keydown', event => {
        if (drawer.dataset.pane !== 'photo' || photo < 0 || event.altKey || event.ctrlKey || event.metaKey) return;
        if (event.key === 'ArrowLeft' || event.key === 'ArrowRight') {
            event.preventDefault();
            showPhoto(event.key === 'ArrowLeft' ? -1 : 1);
        }
    });
    back.addEventListener('click', () => {
        const {trigger} = path.pop();
        display();
        trigger.focus();
    });
    $('.close').addEventListener('click', () => drawer.close());
    drawer.addEventListener('close', () => { path.length = 0; unload(); });
    drawer.addEventListener('click', event => {
        if (event.target !== drawer) return;
        const r = drawer.getBoundingClientRect();
        if (event.clientX < r.left || event.clientX > r.right || event.clientY < r.top || event.clientY > r.bottom) drawer.close();
    });
})();
