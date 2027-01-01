// Local previews embed reference pages. The published site denies framing,
// including same-origin pages, so follow their real links there.
(() => {
    const $ = selector => document.querySelector(selector);
    const all = selector => [...document.querySelectorAll(selector)];
    const root = document.documentElement;
    const chapters = all('.chapter');
    const links = all('.top nav a');
    const drawer = $('#drawer');
    const standalone = location.protocol === 'https:';
    if (!drawer.showModal) return;
    const desktop = matchMedia('(min-width: 1024px) and (min-height: 680px)');
    const compare = $('#compare');
    const uncover = $('#uncover');
    const swap = $('#swap');
    const method = $('#method');
    const routes = new Map([...method.options].map(option => [option.value, option]));
    const menu = $('.site-menu');
    const layout = $('#layout');
    const guideLayout = $('#guide-layout');
    guideLayout.append(...[...layout.options].map(option => option.cloneNode(true)));
    guideLayout.addEventListener('change', () => {
        layout.value = guideLayout.value;
        setLayout();
    });
    $('#guide-swap').addEventListener('click', () => swap.click());
    const controls = $('.hardware');
    const reading = $('#reading-mode');
    const pitch = $('#pitch');
    const layouts = {
        portrait: pitch.textContent,
        pair: 'Keep the game centered on one display. Move the map, bags and chat to the monitor beside it.',
        stack: 'Keep the game on one display and your workspace above or below it.',
        triple: 'Keep WoW in the center. Add a second workspace or leave a screen free for desktop apps.',
        wide: 'Play on one side of a single ultrawide. Keep your map and other panels open on the other side.'
    };
    const routeNames = {manual:'Manual', companion:'Windows app', linux:'Linux app', mac:'Mac', zones:'FancyZones'};
    function arrangement() {
        const flipped = root.classList.contains('reversed');
        const side = flipped ? 'right' : 'left';
        const other = flipped ? 'left' : 'right';
        const vertical = flipped ? 'top' : 'bottom';
        switch (layout.value) {
            case 'wide':
                return {
                    game:side + ' half', area:'both halves of the ultrawide',
                    place:'Enable Single-display 32:9 split. Set the game side to ' + side + '.',
                    manual:'Resize Windowed WoW to cover both regions of your ultrawide. Keep the title bar in reach.',
                    check:'Use one screen. Keep the game on the ' + side + ' and Offhand on the ' + other + '.'
                };
            case 'stack':
                return {
                    game:vertical + ' screen', area:'both stacked screens',
                    place:'Select both screens. Set the ' + vertical + ' one as Mainhand.',
                    manual:'Drag Windowed WoW over both stacked screens. Resize vertically and keep the title bar in reach.',
                    check:'Match the vertical order in display settings. Check the top and bottom edges.'
                };
            case 'triple':
                return {
                    game:'center screen', area:'the center and ' + other + ' screens',
                    place:'Select the center and ' + other + ' screens. Set the center as Mainhand.',
                    manual:'Drag Windowed WoW across the center and ' + other + ' screens. Leave the third screen free.',
                    check:'Use the ' + other + ' display for Offhand. Leave the ' + side + ' display for desktop apps.'
                };
            default:
                return {
                    game:side + ' screen', area:'both displays',
                    place:'Select both displays. Set the ' + side + ' screen as Mainhand.',
                    manual:'Drag Windowed WoW across your displays. Resize it to cover both areas and keep the title bar in reach.',
                    check:layout.value === 'portrait' ? 'Check the shared edge and the ends of the portrait screen.' :
                        'Check the outside edges of both screens. Keep the title bar in reach.'
                };
        }
    }
    function updateGuide() {
        const desk = arrangement();
        const route = method.value;
        const linux = route === 'linux', mac = route === 'mac';
        const app = linux || route === 'companion';
        for (const el of all('[data-linux]')) el.hidden = !linux;
        for (const el of all('[data-windows]')) el.hidden = route !== 'companion';
        for (const el of all('.route-name')) el.textContent = routeNames[route];
        $('#where').textContent = app ? 'In Companion' : route === 'zones' ? 'In FancyZones' : 'On your desktop';
        $('#placement').textContent = desk.place;
        $('#manual-placement').textContent = desk.manual;
        $('#manual-intro').textContent = mac ? 'On a Mac, use standard Windowed mode. Check your arrangement in System Settings → Displays.' :
            'Resize WoW to cover ' + desk.area + '. No extra app needed.';
        $('#zones-placement').textContent = 'Create a Canvas zone over ' + desk.area + '. Hold Shift and drag Windowed WoW into it.';
        $('#manual-details').hash = mac ? 'macos' : 'manual';
        $('#manual-details').textContent = mac ? 'Mac guide' : 'Placement details';
        $('#placement-tip').textContent = desk.check;
        guideLayout.value = layout.value;
        const position = layout.value === 'triple' ? 'Offhand on the ' + (root.classList.contains('reversed') ? 'left' : 'right') :
            'Game on the ' + desk.game;
        $('#guide-swap').textContent = position + ' · Swap';
        $('#screen-role').textContent = position;
        const selection = layout.value !== 'wide' ? '' :
            linux ? 'Select just the ultrawide. ' : 'Select one 32:9 or 32:10 display. ';
        $('#test-side').textContent = selection + desk.place;
        $('#window-preview').textContent = layout.selectedOptions[0].textContent;
        $('#confirm-side').textContent = 'marks your game area (' + desk.game + ' in this preview)';
        $('#fix-side').textContent = selection + desk.place;
        $('#test-start').textContent = linux ? 'Start Test' : 'Start test';
        $('#test-keep').textContent = linux ? 'Keep Layout' : 'Keep span';
    }
    for (const chapter of chapters) {
        const monitor = document.createElement('div');
        monitor.className = 'monitor third';
        monitor.innerHTML = `<div class="glass"><a data-proof href="assets/offhand-companion-b11-multiple.png">
            <img data-src="assets/offhand-companion-b11-multiple.png" alt="" loading="lazy">
            <span>Multiple workspaces ↗</span></a></div>`;
        chapter.querySelector('.pair').append(monitor);
    }
    for (const glass of all('.world')) {
        glass.insertAdjacentHTML('beforeend', '<span class="game-map" aria-hidden="true"></span>');
    }
    // Keep each crop in its own slot so the comparison animation can land on it.
    for (const screen of all('.panels, .mini i:nth-child(2)')) {
        screen.innerHTML = '<span class="workspace-grid"><span class="work-map"></span><span class="work-bags"></span><span class="work-chat"></span></span>';
    }
    const playPanel = $('#play .panels');
    const playLinks = $('#play .play-links');
    // At large text sizes and in short windows the menu scrolls out of
    // view. Going back up to reach it would share Overview instead.
    const handoffButton = $('#install-addon .continue-pc');
    for (const chapter of chapters.slice(2)) {
        (chapter.id === 'play' ? playLinks : chapter).append(handoffButton.cloneNode(true));
    }
    const phone = matchMedia('(max-width:700px)');
    let phoneLayout = phone.matches;
    const activities = all('[data-activity]');
    // Keep the same illustration and selected activity in the comparison view.
    function playExample(button) {
        const name = button.dataset.activity;
        playPanel.dataset.preview = name;
        for (const item of activities) item.setAttribute('aria-pressed', String(item === button));
        for (const tip of all('[data-tip]')) tip.hidden = tip.dataset.tip !== name;
        playPanel.setAttribute('aria-label', 'Map, gear and bags, and chat on Offhand. Highlighted panel is ' + button.textContent + '.');
    }
    activities.forEach(button => button.addEventListener('click', () => playExample(button)));
    playExample(activities[0]);
    const preferenceKey = 'offhand.desk.v1';
    function remember() {
        try {
            sessionStorage.setItem(preferenceKey, JSON.stringify({
                method: method.value, layout: layout.value,
                reversed: root.classList.contains('reversed'), continuous: reading.getAttribute('aria-pressed') === 'true'
            }));
        } catch { /* Private browsing or storage disabled. */ }
    }
    function reverse(value) {
        stopTransfer();
        root.classList.toggle('reversed', value);
        swap.setAttribute('aria-pressed', String(value));
    }
    function restoreChoices() {
        let prefs;
        try { prefs = JSON.parse(sessionStorage.getItem(preferenceKey)); } catch { /* Use defaults. */ }
        layout.value = Object.hasOwn(layouts, prefs?.layout) ? prefs.layout : 'portrait';
        method.value = routes.has(prefs?.method) ? prefs.method : 'manual';
        reverse(prefs?.reversed === true);
        reading.setAttribute('aria-pressed', String(prefs?.continuous === true));
    }
    function setLayout() {
        resetPreview();
        root.dataset.layout = layout.value;
        pitch.textContent = layouts[layout.value];
        updateGuide();
        const stacked = layout.value === 'stack';
        swap.lastChild.textContent = stacked ? ' Swap top/bottom' :
            layout.value === 'wide' ? ' Swap sides' : ' Swap screens';
        fit();
        remember();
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

    // Animate only the selected panel. Use the visible glass, so a swapped desk takes
    // the same path in reverse. Both endpoints also work as still states.
    function transfer(toGame) {
        if (!motion.matches) return;
        const game = $(pinned ? '.active .game-map' : '.mini-game-map').getBoundingClientRect();
        const panel = playPanel.closest('.active') ?
            {gear: '.work-bags', chat: '.work-chat'}[playPanel.dataset.preview] : null;
        const work = $(pinned ? '.active ' + (panel || '.work-map') : '.mini .work-map').getBoundingClientRect();
        if (!game.width || !work.width) return;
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
        compare.textContent = 'See without Offhand';
        uncover.textContent = 'See full game';
    }
    function syncComparisonControls() {
        // In the scrolling layout these buttons live in the overview. Hiding
        // them between steps would change its height and shift every anchor.
        compare.hidden = uncover.hidden = pinned && current !== 0 && current !== chapters.length - 1;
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
        loadImages(chapters[index]);
        const intro = current === 0;
        const end = current === chapters.length - 1;
        syncComparisonControls();
        $('.pager').hidden = intro;
        $('#next').disabled = end;
        $('.position').textContent = current + ' / ' + (chapters.length - 1) + ' · ' + links[current].textContent;
        if (pinned && (focusInPrevious || document.activeElement.hidden || document.activeElement.disabled)) {
            chapters[current].querySelector('h1,h2').focus({preventScroll: true});
        }
    }

    // The fragment follows the visible chapter. Only deliberate jumps add a
    // history entry. Native scrolling, including Page Down, is never intercepted.
    const setupPhotos = new Map(all('.photos a[id][data-credit]').map(link => [link.id, link]));
    const aliases = {
        setup: 'install-addon', 'placement-method': 'install-addon', 'manual-route': 'start-in-wow',
        'try-map': 'play', 'restore-window': 'play', features: 'play', 'background-promo-title': 'play',
        'client-versions': 'install-addon', 'companion-preview-title': 'install-addon',
        'in-game-footage': 'demo', faq: 'demo', support: 'demo', 'community-support-title': 'demo', 'player-setups': 'demo',
        'player-title': 'demo', 'photo-viewer': 'demo', 'demo-panel-title': 'demo'
    };
    for (const id of setupPhotos.keys()) aliases[id] = 'demo';
    function destination(id) {
        const name = Object.hasOwn(aliases, id) ? aliases[id] : id;
        return chapters.findIndex(chapter => chapter.id === name);
    }
    function sync() {
        if (drawer.open) return;
        const line = scrollY + innerHeight * (pinned ? .44 : .38);
        let index = 0;
        for (let i = 1; i < chapters.length; i++) {
            if (chapters[i].offsetTop <= line) index = i;
        }
        if (root.scrollHeight - innerHeight - scrollY <= 1) index = chapters.length - 1;
        trackChapter(index);
    }
    function trackChapter(index) {
        if (index === current) return;
        activate(index);
        if (destination(location.hash.slice(1)) !== index) {
            history.replaceState(null, '', '#' + chapters[index].id);
        }
    }
    function align(index) {
        if (!pinned && index === 0) window.scrollTo({top:0, behavior:'instant'});
        else chapters[index].scrollIntoView({block:'start', behavior:'instant'});
        activate(index);
    }
    function navigate(id, push = true) {
        const index = destination(id);
        if (index < 0) return;
        if (drawer.open) drawer.close();
        if (push && location.hash !== '#' + id) history.pushState(null, '', '#' + id);
        resetPreview();
        align(index);
        const title = chapters[index].querySelector('h1,h2');
        if (push) {
            title.focus({preventScroll:true});
            $('#announcement').textContent = links[index].textContent + ' · ' + title.textContent;
        }
        if (setupPhotos.has(id)) {
            setupPhotos.get(id).click();
            return;
        }
        if (id === 'placement-method') focusMethod();
        if (id === 'manual-route') choose('manual');
        if (id === 'player-setups' || id === 'player-title') {
            if (!pinned) $('#player-setups').scrollIntoView({block:'center'});
            $('.photos a').focus({preventScroll:true});
        }
        const open = {
            'in-game-footage': '#demo [data-open=movie]', 'restore-window': '#restore-window', features: '[data-open=explore]',
            'companion-preview-title': '[data-open=options]', 'client-versions': '[href="support.html#client-versions"]',
            faq: '[href="support.html#faq"]', support: '.tools .help', 'community-support-title': '.tools .help',
            'background-promo-title': '[data-open=explore]', 'photo-viewer': '.photos a'
        };
        if (Object.hasOwn(open, id)) {
            const trigger = $(open[id]);
            // Replace the alias so Back cannot bounce the visitor into the guide again.
            if (standalone && trigger.hasAttribute('data-ref')) location.replace(trigger.href);
            else trigger.click();
        }
    }
    document.addEventListener('click', event => {
        const link = event.target.closest('a[href^="#"]');
        if (!link || event.button || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
        const id = link.hash.slice(1);
        if (destination(id) < 0) return;
        event.preventDefault();
        navigate(id);
    });
    window.addEventListener('scroll', sync, {passive:true});
    // Keep one set of proof links and help controls. On phones, place them in
    // reading and tab order before Next. Move secondary detail below the pair.
    const extraTitles = ['Placement preview', 'Windowed mode example', 'Check the window edges', 'After confirmation'];
    const instructions = chapters.slice(1, -1).map((chapter, index) => {
        const screen = chapter.querySelector('.offhand');
        const detail = document.createElement('details');
        detail.className = 'pocket';
        const title = document.createElement('summary');
        title.textContent = extraTitles[index];
        detail.append(title);
        const check = document.createElement('div');
        check.className = 'phone-check';
        const proofs = [...chapter.querySelectorAll('.mainhand .proof')];
        const actions = chapter.querySelector('.mainhand .actions');
        const help = chapter.querySelector('.offhand [data-open=fix], .offhand [href*="support-windowed"]');
        const guides = [...actions.querySelectorAll('[data-ref]')];
        return compact => {
            if (compact === detail.isConnected) return;
            if (compact) {
                screen.before(detail);
                detail.append(screen);
                if (proofs.length) {
                    check.append(...proofs, ...guides);
                    if (help) check.append(help);
                    actions.before(check);
                }
            } else {
                detail.replaceWith(screen);
                if (proofs.length) {
                    chapter.querySelector('.mainhand .glass').append(...proofs);
                    if (help) screen.querySelector('.secondary p').after(help);
                    actions.querySelector('.gold').before(...guides);
                    check.remove();
                }
            }
        };
    });
    // Keep room for enlarged fonts. Short or narrow windows get the same
    // instructions as normal document sections, with no nested scrolling.
    function fit() {
        stopTransfer();
        const wasPinned = pinned;
        const enlarged = $('#text-size').offsetWidth > 18;
        root.classList.toggle('text-flow', enlarged);
        const continuous = reading.getAttribute('aria-pressed') === 'true';
        reading.hidden = (!desktop.matches || enlarged) && !continuous;
        // On phones keep the changed panel next to its activity buttons.
        // On WebKit the phone layout can change a frame after leaving the
        // pinned desk. Re-anchor the same chapter when its contents move.
        const reflowed = phoneLayout !== phone.matches;
        phoneLayout = phone.matches;
        instructions.forEach(reflow => reflow(phoneLayout));
        const preview = $('#mobile-layout'), shelf = $('#player-setups');
        if (phoneLayout && shelf.nextElementSibling !== preview) preview.before(shelf);
        if (!phoneLayout && preview.nextElementSibling !== shelf) preview.after(shelf);
        const linksParent = $(phoneLayout ? '#play' : '#play .copy');
        if (playLinks.parentNode !== linksParent) linksParent.append(playLinks);
        pinned = desktop.matches && !enlarged && !continuous;
        root.classList.toggle('immersive', pinned);
        if (pinned && all('.glass').some(el => el.scrollHeight > el.clientHeight + 2 ||
            el.scrollWidth > el.clientWidth + 2)) {
            root.classList.remove('immersive');
            pinned = false;
        }
        const container = pinned ? document.body : $('#mobile-layout');
        if (controls.parentNode !== container) container.append(controls);
        syncComparisonControls();
        if (!pinned) resetPreview();
        if (current >= 0) {
            loadImages(chapters[current]);
            if (wasPinned || pinned || reflowed) align(current);
        }
    }
    screens.forEach(screen => {
        const foot = document.createElement('span');
        foot.className = 'stand';
        screen.append(foot);
    });
    window.addEventListener('resize', fit);
    // WebKit can report the previous media query values during resize.
    phone.addEventListener('change', fit);
    desktop.addEventListener('change', fit);
    $('#previous').addEventListener('click', () => navigate(chapters[current - 1].id));
    $('#next').addEventListener('click', () => navigate(chapters[current + 1].id));
    swap.addEventListener('click', () => {
        reverse(!root.classList.contains('reversed'));
        updateGuide();
        fit();
        remember();
    });
    reading.addEventListener('click', () => {
        drawer.close();
        reading.setAttribute('aria-pressed', String(reading.getAttribute('aria-pressed') !== 'true'));
        remember();
        fit();
        chapters[current].querySelector('h1,h2').focus({preventScroll:true});
    });
    $('#reset-desk').addEventListener('click', () => {
        drawer.close();
        reading.setAttribute('aria-pressed', 'false');
        playExample(activities[0]);
        reverse(false);
        layout.value = 'portrait';
        setLayout();
        choose('manual');
        navigate('demo');
    });
    compare.addEventListener('click', () => {
        const show = !root.classList.contains('before');
        resetPreview();
        if (show) {
            root.classList.add('before');
            compare.setAttribute('aria-pressed', 'true');
            compare.textContent = 'Show Offhand';
        }
        const example = pinned && playPanel.closest('.active') ? $('[data-activity][aria-pressed=true]').textContent : 'Map';
        $('#announcement').textContent = example + (show ? ' over the game.' : ' beside the game on Offhand.');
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
    function focusMethod() {
        (method.offsetWidth ? method : $('#method-alternate')).focus();
    }
    function choose(value) {
        if (!routes.has(value)) return;
        method.value = root.dataset.route = value;
        updateGuide();
        root.dataset.method = value === 'linux' ? 'companion' : value === 'mac' ? 'manual' : value;
        $('#next-route').textContent = routes.get(value).dataset.next;
        $('#method-alternate').textContent = method.selectedOptions[0].textContent + ' · Change';
        all('#switcher button[data-method]').forEach(button => {
            button.setAttribute('aria-pressed', button.dataset.method === value);
        });
        fit();
        remember();
    }
    method.addEventListener('change', () => choose(method.value));
    for (const link of all('[data-route-link]')) {
        link.addEventListener('click', () => choose(link.dataset.routeLink));
    }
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
    const watch = $('#gameplay-watch');
    function playVideo() {
        video.play().then(() => video.focus({preventScroll:true})).catch(() => {
            // Native controls and the retry button remain available.
            watch.hidden = false;
        });
    }
    watch.addEventListener('click', playVideo);
    video.addEventListener('play', () => { watch.hidden = true; });
    video.addEventListener('ended', () => {
        watch.textContent = 'Replay · 30 seconds';
        watch.hidden = false;
    });
    const photos = all('[data-credit]');
    for (const item of photos) {
        item.dataset.picture = item.getAttribute('href');
        item.href = '#photo';
        item.setAttribute('aria-haspopup', 'dialog');
    }
    $('[data-gallery]').href = '#photo';
    let photo = 0;
    function showPhoto(offset) {
        photo = (photo + offset + photos.length) % photos.length;
        const item = photos[photo];
        const image = $('#photo img');
        image.alt = item.querySelector('img')?.alt || item.textContent.trim();
        image.src = item.dataset.picture;
        $('#photo figcaption').textContent = item.dataset.credit || item.textContent.trim();
        const match = item.dataset.arrangement;
        const side = match === 'stack' ? (item.hasAttribute('data-flipped') ? 'above' : 'below') :
            (item.hasAttribute('data-flipped') ? 'right' : 'left');
        const position = match === 'triple' ? 'game in the center' : 'game ' + side;
        const label = layout.querySelector('[value="' + match + '"]').textContent;
        $('#match').textContent = (item.hasAttribute('data-approximate') ? 'Closest preview · ' : '') +
            label + ' · ' + position;
    }
    function unload() {
        $('#reference').replaceChildren();
        if (video.hasAttribute('src')) {
            video.pause();
            video.removeAttribute('poster');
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
        if (name === 'handoff') prepareHandoff(trigger);
        if (name === 'studio') {
            // Keep the user's local image and adjustments when the drawer closes.
            if (!pane.firstElementChild) {
                const frame = document.createElement('iframe');
                frame.name = 'offhand-desk-reference';
                frame.title = pane.dataset.title;
                frame.src = trigger.href;
                pane.append(frame);
            }
        } else if (name === 'reference') {
            const frame = document.createElement('iframe');
            frame.title = $('#drawer-title').textContent = trigger.textContent.trim();
            frame.name = 'offhand-desk-reference';
            if (trigger.hasAttribute('data-tour')) {
                frame.title = $('#drawer-title').textContent = 'Offhand layout tour';
                frame.dataset.tour = '';
                frame.src = trigger.href;
            } else frame.src = trigger.href;
            pane.append(frame);
        } else if (name === 'photo') {
            photo = photos.indexOf(trigger);
            $('.photo-buttons').hidden = $('#try-desk').hidden = photo === -1;
            if (photo === -1) {
                $('#drawer-title').textContent = trigger.textContent.trim() || trigger.querySelector('img').alt;
                $('#photo img').src = trigger.href;
                $('#photo img').alt = $('#drawer-title').textContent;
                $('#photo figcaption').textContent = trigger.href.includes('offhand-companion-b11-')
                    ? 'Companion Beta 11 · Your displays may differ.'
                    : trigger.href.includes('offhand-guide-b56-')
                        ? 'Offhand Beta 56 · ' + trigger.querySelector('img').dataset.caption
                        : 'Example screen · Controls vary by version and client.';
            } else showPhoto(0);
        } else if (name === 'movie') {
            video.poster = video.dataset.poster;
            video.src = trigger.href;
            // A direct link opens the player without starting a media download.
            watch.textContent = 'Watch · 30 seconds';
            watch.hidden = false;
            if (location.hash !== '#in-game-footage') playVideo();
        }
        if (!drawer.open) drawer.showModal();
        else $('.close').focus();
        $('.drawer-body').scrollTop = 0;
    }
    document.addEventListener('click', event => {
        const link = event.target.closest('[data-gallery]') ? photos[0] :
            event.target.closest('[data-open], [data-credit], [data-ref], [data-proof], button[data-method]');
        if (!link || event.ctrlKey || event.shiftKey || event.metaKey || event.altKey || event.button) return;
        if (standalone && link.matches('a[data-ref], a[data-open="studio"]')) return;
        event.preventDefault();
        if (link.dataset.method) {
            choose(link.dataset.method);
            if (drawer.open) drawer.close();
            else focusMethod();
            return;
        }
        // A control at the bottom of the viewport can belong to the next
        // step before the scroll tracker reaches it. Keep that explicit
        // choice for the drawer, return focus and a subsequent handoff.
        const source = event.target.closest('.chapter');
        if (!pinned && source && source !== chapters[current]) {
            if (source.getBoundingClientRect().top > 0) {
                source.scrollIntoView({block:'start', behavior:'instant'});
            }
            trackChapter(chapters.indexOf(source));
        }
        const name = link.dataset.open || (link.hasAttribute('data-ref') ? 'reference' : 'photo');
        const earlier = path.findIndex(entry => entry.name === name);
        if (earlier !== -1) path.length = earlier;
        path.push({name, trigger:link});
        display();
        // Only set the initial example when entering from Play. Back keeps
        // the last example the visitor selected in this drawer.
        if (link.hasAttribute('data-discord')) $('[data-example=desktop]').click();
    });
    window.addEventListener('message', event => {
        const tour = $('#reference iframe[data-tour]');
        if (!drawer.open || !tour || event.source !== tour.contentWindow) return;
        // Local previews have opaque file origins. Only accept the active tour frame.
        if (event.origin !== location.origin && !(location.protocol === 'file:' && event.origin === 'null')) return;
        if (event.data === 'offhand:start-setup') navigate('install-addon');
    });
    for (const option of all('[data-example]')) {
        option.addEventListener('click', () => {
            const selected = document.getElementById(option.dataset.example);
            for (const button of all('[data-example]')) {
                button.setAttribute('aria-pressed', String(button === option));
            }
            for (const example of all('#benefits > div')) example.hidden = example !== selected;
            loadImages(selected);
        });
    }
    function loadImages(container) {
        for (const image of container.querySelectorAll('img[data-src]')) {
            // WebKit may report a box for an image before hidden ancestors
            // have finished layout. Check the chosen route before requesting it.
            if (image.closest('[hidden]')) continue;
            if (image.closest('.third') && (!pinned || layout.value !== 'triple')) continue;
            const routes = image.closest('[data-for]')?.dataset.for.split(' ');
            // macOS uses the manual guide and Linux shares Companion's
            // confirmation. Use the same content group as the CSS.
            if (routes && !routes.includes(root.dataset.method)) continue;
            image.loading = 'eager';
            image.src = image.dataset.src;
            image.removeAttribute('data-src');
        }
    }
    $('#try-arrangement').addEventListener('click', () => {
        const item = photos[photo];
        drawer.close();
        navigate('demo');
        layout.value = item.dataset.arrangement;
        reverse(item.hasAttribute('data-flipped'));
        setLayout();
        if (!pinned) $('#mobile-layout').scrollIntoView({block:'center'});
        layout.focus({preventScroll:true});
        $('#announcement').textContent = item.dataset.credit + '. ' + $('#match').textContent;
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
    drawer.addEventListener('close', () => {
        if (drawer.open) return;
        const opener = path[0]?.trigger;
        path.length = 0;
        unload();
        const id = location.hash.slice(1);
        // Close is queued. A new photo link may already be waiting for hashchange.
        if (setupPhotos.has(id) && setupPhotos.get(id) !== opener) return;
        if (destination(id) === current && id !== chapters[current].id) {
            history.replaceState(null, '', '#' + chapters[current].id);
            // A direct photo fragment also scrolls the page behind the dialog.
            if (setupPhotos.has(id)) align(current);
        }
    });
    drawer.addEventListener('click', event => {
        if (event.target !== drawer) return;
        const r = drawer.getBoundingClientRect();
        if (event.clientX < r.left || event.clientX > r.right || event.clientY < r.top || event.clientY > r.bottom) drawer.close();
    });

    // A setup never carries storage contents, query strings, local paths or
    // Studio data. A file preview can travel as a code in another local copy.
    const setupLink = $('#setup-link');
    const status = $('#handoff-status');
    const hosted = ['https:', 'http:'].includes(location.protocol);
    function prepareHandoff(trigger) {
        // A phone can show parts of two chapters at once. An inline button
        // belongs to its own step even when the next one has scrolled in.
        const chapter = trigger.closest('.chapter') || chapters[current];
        const side = root.classList.contains('reversed') ? 'swapped' : 'normal';
        const code = ['desk', chapter.id, method.value, layout.value, side].join('/');
        setupLink.value = hosted ? location.origin + location.pathname + '#' + code : code;
        $('#handoff-summary').textContent = [links[chapters.indexOf(chapter)].textContent, routeNames[method.value],
            layout.selectedOptions[0].textContent, $('#screen-role').textContent].join(' · ');
        $('#handoff-hint').textContent = hosted ?
            'Open this link on your computer to resume here with the same instructions.' :
            'In a second copy of this preview, go to Menu → Continue on PC → Open a setup code.';
        $('#copy-setup').textContent = hosted ? 'Copy link' : 'Copy code';
        $('#share-setup').hidden = typeof navigator.share !== 'function';
        $('#handoff details').open = false;
        $('#setup-code').value = $('#code-error').textContent = status.textContent = '';
    }
    function resumeSetup(code, push) {
        const parts = code.split('/');
        const [prefix, step, route, arrangement, side] = parts;
        if (prefix !== 'desk' || parts.length !== 5 || !chapters.some(item => item.id === step) ||
            !routes.has(route) || !Object.hasOwn(layouts, arrangement) ||
            !['normal', 'swapped'].includes(side)) return false;
        layout.value = arrangement;
        reverse(side === 'swapped');
        choose(route);
        setLayout();
        if (!push) history.replaceState(null, '', '#' + step);
        navigate(step, push);
        return true;
    }
    $('#copy-setup').addEventListener('click', async () => {
        try {
            await navigator.clipboard.writeText(setupLink.value);
            status.textContent = hosted ? 'Link copied.' : 'Code copied.';
        } catch {
            setupLink.focus();
            setupLink.select();
            status.textContent = 'Setup selected. Use Copy on your device.';
        }
    });
    $('#share-setup').addEventListener('click', async () => {
        status.textContent = '';
        try {
            await navigator.share(hosted ? {title:'Offhand setup', url:setupLink.value} :
                {title:'Offhand setup', text:setupLink.value});
        } catch (error) {
            if (error.name !== 'AbortError') status.textContent = 'Sharing is unavailable. Use Copy instead.';
        }
    });
    $('#apply-setup').addEventListener('submit', event => {
        event.preventDefault();
        const value = $('#setup-code').value.trim();
        // Never navigate to an address supplied in the input.
        if (!resumeSetup(value.slice(value.lastIndexOf('#') + 1), true)) {
            $('#code-error').textContent = 'Check the setup code and paste it again.';
        }
    });
    function followAddress() {
        let id = location.hash.slice(1);
        try { id = decodeURIComponent(id); }
        catch { id = 'demo'; }
        if (id.startsWith('desk/')) {
            if (resumeSetup(id, false)) return;
            history.replaceState(null, '', '#demo');
        }
        navigate(destination(id) < 0 ? 'demo' : id, false);
    }
    history.scrollRestoration = 'manual';
    if ('ResizeObserver' in window) {
        const observer = new ResizeObserver(() => {
            if (root.classList.contains('text-flow') !== ($('#text-size').offsetWidth > 18)) fit();
        });
        observer.observe($('#text-size'));
    }
    // In continuous reading mode, make a screenshot ready as its chapter enters view.
    if ('IntersectionObserver' in window) {
        const observer = new IntersectionObserver(entries => {
            if (!pinned) for (const entry of entries) {
                if (entry.isIntersecting) loadImages(entry.target);
            }
        });
        chapters.forEach(chapter => observer.observe(chapter));
    }
    root.classList.add('ready');
    restoreChoices();
    setLayout();
    choose(method.value);
    followAddress();
    window.addEventListener('hashchange', followAddress);
    window.addEventListener('pageshow', event => {
        if (event.persisted) fit();
    });
})();
