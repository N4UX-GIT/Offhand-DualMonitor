"""Exercise the public Offhand desk locally, with public requests blocked."""
import argparse
import subprocess
from tempfile import TemporaryDirectory
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
import re
from pathlib import Path
from urllib.parse import urlsplit
from playwright.sync_api import sync_playwright

SITE = Path(__file__).resolve().parents[1] / 'Website'
INDEX = SITE / 'index.html'
CHAPTERS = ['demo', 'install-addon', 'start-in-wow', 'span-preview', 'first-map', 'play']


def check_links():
    html = INDEX.read_text(encoding='utf-8')
    for page in (INDEX, SITE / 'desk/index.html', SITE / 'support.html', SITE / 'support-uninstall.html'):
        assert not re.search(r'\bwow\s*up\b', page.read_text(encoding='utf-8'), re.I), page
    ids = re.findall(' id="([^"]+)"', html)
    assert len(ids) == len(set(ids))
    for value in re.findall(r'(?:href|src)="([^"]+)"', html):
        url = urlsplit(value)
        if url.scheme:
            assert url.scheme == 'https'
            continue
        path = (INDEX.parent / url.path).resolve() if url.path else INDEX
        assert path.is_file() and SITE in path.parents, value
        if url.fragment:
            assert f'id="{url.fragment}"' in path.read_text(encoding='utf-8'), value
    for name in re.findall(' data-open="([^"]+)"', html):
        assert name in ids
    assert 'Start setup' in html and 'href="#start-in-wow">Finish in WoW' in html
    assert 'href="in-game-setup.html">Finish in WoW' not in html
    print('PASS: page, asset, fragment and dialog targets')


def open_page(width, height, *, js=True, motion='reduce', anchor=''):
    p = browser.new_page(viewport=dict(width=width, height=height), java_script_enabled=js,
                         reduced_motion=motion, has_touch=width < 500)
    p.set_default_timeout(4200)
    p.route('https://**/*', lambda route: route.abort())
    p.on('pageerror', lambda error: errors.append(str(error)))
    p.goto(INDEX.as_uri() + anchor)
    return p


def settle(p):
    p.evaluate("() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(() => r(1))))")


def at(p, key):
    p.wait_for_selector(f'.chapter.active#{key}', state='attached')
    assert p.locator('nav [aria-current=step]').get_attribute('href') == '#' + key
    assert p.locator('#' + key + ' .copy').is_visible()
    assert p.url.split('#')[0] == INDEX.as_uri()


LAYOUTS = ('portrait', 'pair', 'wide', 'stack', 'triple')


def first_view():
    for width, height in ((320, 568), (390, 844), (844, 390), (1440, 900)):
        p = open_page(width, height)
        settle(p)
        assert p.locator('.top').bounding_box()['y'] >= 0
        icon = p.locator('#demo .slot-icon')
        assert icon.is_visible() and icon.evaluate('e => e.naturalWidth >= e.clientWidth')
        assert 'up to three additional monitors' in p.locator('#pitch').inner_text()
        assert 'up to four monitors' not in p.locator('#demo .copy').inner_text().lower()
        if width != 844:
            rail = p.locator('.photos').bounding_box()
            assert rail['y'] + rail['height'] <= height + 1, (width, rail)
        for selector in ('#demo .short-film', '#demo .copy > .quiet'):
            assert p.locator(selector).bounding_box()['height'] >= 44
        assert p.locator('#demo [data-tour]').inner_text().endswith('Explore layouts')
        assert p.locator('#compare').inner_text() == 'See without Offhand'
        p.locator('#compare').click()
        assert p.locator('#compare').inner_text() == 'Show Offhand'
        p.locator('#compare').click()
        p.close()
    print('PASS: first-view player photos, landscape header, comparison and tap targets')


def shared_screen():
    for w, h in ((320, 568), (390, 844), (1440, 900)):
        p = open_page(w, h, anchor='#play')
        for activity in ('map','gear','chat'):
            p.locator(f'[data-activity="{activity}"]').click()
            p.locator('#play [data-discord]').click()
            assert p.locator('#desktop').is_visible()
            assert p.locator('[data-example=desktop]').get_attribute('aria-pressed') == 'true'
            p.locator('#desktop img').evaluate('e=>e.decode()')
            p.locator('#desktop [data-proof]').click()
            p.locator('.go-back').click()
            assert p.locator('#desktop').is_visible()
            p.locator('[data-example=chat]').click()
            p.locator('#chat [data-ref]').click()
            p.locator('.go-back').click()
            assert p.locator('#chat').is_visible()
            p.locator('.close').click()
            assert p.locator('#play .panels').get_attribute('data-preview') == activity
            at(p, 'play')
        p.close()
    print('PASS: Discord example opens directly and keeps the Play activity across nested views')


def header_and_tour():
    for width, height in [(320, 675), (375, 812), (1024, 680), (1440, 900)]:
        p = open_page(width, height, motion='no-preference')
        assert not p.locator('iframe').count()
        for selector in ('.brand b', '.brand small', '.tools .curseforge-mark', '.community img',
                         '.tools summary', '#demo [data-tour]'):
            for item in p.locator(selector).all():
                box = item.bounding_box()
                assert box and box['x'] >= 0 and box['x'] + box['width'] <= width + 1, (width, selector)
        assert p.locator('.community').count() == 2
        assert p.locator('.top').bounding_box()['height'] < 110, width
        assert p.locator('.brand small').text_content() == 'Dual-Wield Your Monitors'
        menu = p.locator('.site-menu')
        summary = menu.locator('summary')
        summary.press('Enter')
        panel = menu.locator('.menu-panel')
        assert panel.is_visible()
        rect = panel.bounding_box()
        assert rect['x'] >= 0 and rect['x']+rect['width'] <= width + 1
        assert panel.evaluate('e=>e.scrollWidth <= e.clientWidth + 1')
        p.keyboard.press('Escape')
        assert not panel.is_visible()
        summary.click()
        menu.get_by_text('Player setups').click()
        assert p.locator('#photo').is_visible()
        p.locator('.close').click()
        summary.click()
        menu.get_by_text('Finish in WoW').click()
        assert not panel.is_visible()
        assert p.url.endswith('#start-in-wow')
        p.locator('.brand').click()
        p.locator('#demo [data-tour]').click()
        tour = p.frame_locator('#reference iframe')
        tour.locator('body.desk-tour').wait_for(state='attached')
        assert tour.locator('.tour-nav').is_hidden() and tour.locator('video').count() == 0
        assert tour.get_by_role('button', name='Pause tour', exact=True).is_visible()
        assert tour.locator('#layouts button').count() == 11
        tour.locator('#play').click()
        assert tour.get_by_role('button', name='Play tour', exact=True).is_visible()
        tour.locator('#layout-explorer summary').click()
        tour.locator('#layouts button').nth(6).click()
        assert tour.locator('#layouts button').nth(6).get_attribute('aria-pressed') == 'true'
        p.locator('.close').click()
        p.wait_for_selector('iframe', state='detached')
        assert p.url.endswith('#demo')
        p.emulate_media(reduced_motion='reduce')
        summary.click()
        menu.locator('[data-tour]').click()
        tour.locator('body.desk-tour').wait_for(state='attached')
        assert tour.get_by_role('button', name='Play tour', exact=True).is_visible()
        assert tour.locator('#layouts button').nth(2).get_attribute('aria-pressed') == 'true'
        p.locator('.close').click()
        p.close()
    print('PASS: header, dropdown, original tour playback, scene control, cleanup and still alternative')


def tour_fit_and_exit():
    for width, height in [(1280, 1024), (320, 568), (568, 320), (1366, 720)]:
        p = open_page(width, height)
        p.locator('#demo [data-tour]').click()
        tour = p.frame_locator('#reference iframe')
        tour.locator('body.desk-tour').wait_for(state='attached')
        for i in range(11):
            tour.locator('#layout-explorer summary').click()
            tour.locator('#layouts button').nth(i).click()
            assert tour.locator('#layout-explorer').get_attribute('open') is None
            metrics = tour.locator('body').evaluate("""() => {
                const page = document.scrollingElement;
                const box = selector => document.querySelector(selector).getBoundingClientRect();
                return [page.scrollHeight-innerHeight, page.scrollWidth-innerWidth,
                    box('#layout-description').bottom-innerHeight, -box('#layout-kicker').top,
                    box('#layout-description').bottom-box('.playback').top, box('#scene').height];
            }""")
            assert max(metrics[:4]) <= 1 and metrics[5] >= 92, (width, i, metrics)
            if width == 568:
                assert metrics[4] <= 1, (width, i, metrics)
        if width in (1280, 320):
            tour.locator('.ending-cta').wait_for(timeout=30000)
            if width == 1280:
                tour.locator('.ending-cta').click()
            else:
                tour.locator('#ending-setup').press('Enter')
            at(p, 'install-addon')
            p.locator('#reference iframe').wait_for(state='detached')
            assert p.locator('#install-addon h2').evaluate('e => e === document.activeElement')
            assert p.url.endswith('#install-addon')
        p.close()
    print('PASS: eleven scenes fit without scrolling, mouse and keyboard return to Install on the desk')


def check_combined_workspace(panel, activity=None):
    # Compare rendered crops against the three regions of offhand-screenshot.jpg.
    result = panel.evaluate("""(glass, selected) => {
        const area = glass.getBoundingClientRect();
        const tiles = Array.from(glass.querySelectorAll('.workspace-grid > span'));
        const boxes = tiles.map(n => n.getBoundingClientRect());
        const labels = ['map','gear','chat'];
        if (tiles.length !== 3) return 'missing panel';
        for (const [i, tile] of tiles.entries()) {
            const b = boxes[i], css = getComputedStyle(tile);
            if (b.width < 1 || b.height < 1 || css.visibility !== 'visible' ||
                !css.backgroundImage.includes('offhand-screenshot.jpg') || Number(css.opacity) < .4)
                return labels[i] + ' hidden';
            if (Math.abs(b.width / b.height - 369 / [280,184,191][i]) > .035)
                return labels[i] + ' distorted';
            if (b.top < area.top - 1 || b.bottom > area.bottom + 1 ||
                b.left < area.left - 1 || b.right > area.right + 1) return labels[i] + ' clipped';
            if (boxes.slice(0, i).some(r => r.right > b.left + 1 && r.left < b.right - 1 &&
                r.top < b.bottom - 1 && r.bottom > b.top + 1)) return labels[i] + ' overlap';
            if (selected && (css.opacity === '1' && css.outlineStyle === 'solid') !== (selected === labels[i]))
                return labels[i] + ' highlight';
        }
        if (new Set(tiles.map(t => getComputedStyle(t).backgroundPosition)).size !== 3) return 'duplicate crop';
    }""", activity)
    assert not result, (activity, result)


def arrangements():
    for width, height in [(1024, 680), (1280, 720), (1440, 900)]:
        p = open_page(width, height)
        for name in LAYOUTS:
            p.locator('#layout').select_option(name)
            assert p.locator('html.immersive').count(), (width, name)
            for _ in range(2):
                before = p.locator('.active .mainhand').bounding_box()
                after = p.locator('.active .offhand').bounding_box()
                flipped = p.locator('#swap').get_attribute('aria-pressed') == 'true'
                if name == 'stack':
                    assert (before['y'] < after['y']) == flipped
                else:
                    assert (before['x'] > after['x']) == flipped
                assert p.locator('.active .third').is_visible() == (name == 'triple')
                if name == 'wide':
                    assert abs(abs(before['x'] - after['x']) - before['width']) < 1
                check_combined_workspace(p.locator('#demo .panels'))
                p.locator('#swap').click()
            for method in ('companion', 'manual', 'zones'):
                p.locator('#install-addon').evaluate('e => e.scrollIntoView()')
                at(p, 'install-addon')
                p.locator('#method').select_option(method)
                assert p.locator('html.immersive').count(), (width, name, method)
                assert p.locator('.glass').evaluate_all("""nodes=>nodes.every(e=>
                    e.scrollHeight <= e.clientHeight + 2 && e.scrollWidth <= e.clientWidth + 2)"""), (width, name, method)
            p.locator('#method').select_option('companion')
            for key in CHAPTERS[2:]:
                p.locator('#'+key).evaluate('e=>e.scrollIntoView()')
                at(p, key)
                assert p.locator('#layout').input_value() == name
                if key == 'span-preview':
                    screens = p.locator('.active .diagram i')
                    first, second = [node.bounding_box() for node in screens.all()]
                    if name == 'stack':
                        assert first['y'] > second['y']
                    else:
                        assert first['x'] < second['x']
                    if name == 'portrait':
                        assert second['height'] > second['width']
                    if name == 'wide':
                        assert abs(first['x'] + first['width'] - second['x']) < 1
                    if name == 'triple':
                        assert p.locator('.active .diagram').evaluate(
                            "e => getComputedStyle(e, '::before').content !== 'none'")
                for img in p.locator('.active .proof img:visible').all():
                    img.evaluate('e=>e.decode()')
            p.locator('.brand').click()
            at(p, 'demo')
        p.close()
    p = open_page(390, 844)
    for name in LAYOUTS:
        p.locator('#layout').select_option(name)
        assert p.locator('.mini i:visible').count() == (3 if name == 'triple' else 2)
        check_combined_workspace(p.locator('.mini i:nth-child(2)'))
        assert p.evaluate('document.documentElement.scrollWidth <= innerWidth + 1')
    p.close()
    print('PASS: five desk arrangements, swapping, three methods, image decoding and phone previews')


def desk_sizes():
    for w, h in [(1024, 680), (1280, 720), (1366, 768), (1440, 900), (1920, 1080)]:
        p = open_page(w, h)
        assert p.locator('html.immersive').count(), (w, h)
        assert p.locator('h1').text_content() == 'Equip Your Offhand. Dual-Wield Your Monitors.'
        controls = p.locator('.hardware').bounding_box()
        assert p.locator('.shelf').bounding_box()['y'] >= controls['y'] + controls['height'], (w, h)
        notice = p.locator('#player-setups .beta-notice').bounding_box()
        assert notice['y'] + notice['height'] <= h, (w, h)
        for key in CHAPTERS:
            p.locator('#'+key).evaluate('e => e.scrollIntoView()')
            at(p, key)
            assert p.locator('.active .glass:visible').evaluate_all("""nodes => nodes.every(e => {
                const r = e.getBoundingClientRect();
                return r.y > 40 && r.bottom < innerHeight && r.x > 0 && r.right <= innerWidth &&
                    e.scrollHeight <= e.clientHeight+2 && e.scrollWidth <= e.clientWidth+2;
            })"""), (w, h, key)
        assert p.evaluate('!document.getAnimations().length')
        p.close()
    print('PASS: all steps at five desktop sizes, ordinary scrolling and reduced motion')


def check_play_art(p):
    # Test glyphs and button edges, not the full width of a block heading.
    art = p.locator('#play .equipped img')
    art.evaluate('e=>e.decode()')
    metrics = art.evaluate("""img => {
        const a = img.getBoundingClientRect(), screen = img.closest('.world');
        const b = screen.getBoundingClientRect(), inset = 1;
        const overlap = rect => rect.left < a.right && rect.right > a.left &&
            rect.top < a.bottom && rect.bottom > a.top;
        const hits = [...screen.querySelectorAll('h2,.eyebrow,button,p,a')].filter(node => {
            if (!node.offsetHeight) return false;
            if (node.matches('button,a')) return overlap(node.getBoundingClientRect());
            const range = document.createRange();
            range.selectNodeContents(node);
            return [...range.getClientRects()].some(overlap);
        });
        return {
            within: a.left >= b.left-inset && a.right <= b.right+inset &&
                a.top >= b.top-inset && a.bottom <= b.bottom+inset,
            width: a.width/b.width,
            hits: hits.map(e=>e.textContent)
        };
    }""")
    assert metrics['within'] and metrics['width'] >= .30 and not metrics['hits'], metrics


def transfers():
    p = open_page(1440, 900, motion='no-preference')
    for _ in range(2):
        for destination in ('.world', '.panels'):
            p.locator('#compare').click()
            geometry = p.evaluate("""selector => {
                const map = document.querySelector('.transfer');
                const [move] = map.getAnimations();
                move.pause();
                move.currentTime = 519;
                const r = map.getBoundingClientRect();
                const d = document.querySelector('.active ' + selector).getBoundingClientRect();
                move.play();
                return [Math.abs(r.x + r.width / 2 - d.x - d.width / 2),
                        Math.abs(r.y + r.height / 2 - d.y - d.height * (selector === '.world' ? .5 : .2135))];
            }""", destination)
            assert max(geometry) < 2, (destination, geometry)
            p.wait_for_selector('.transfer', state='hidden')
        p.locator('#swap').click()
    p.locator('#compare').click()
    p.emulate_media(reduced_motion='reduce')
    p.wait_for_selector('.transfer', state='hidden')
    p.locator('#compare').click()
    assert p.locator('.transfer').is_hidden()
    p.locator('nav [href="#play"]').click()
    at(p, 'play')
    for layout in LAYOUTS:
        p.locator('#layout').select_option(layout)
        for activity in ('gear', 'chat', 'map'):
            p.locator(f'button[data-activity="{activity}"]').click()
            check_play_art(p)
            assert p.locator('#play .mainhand .glass').evaluate('e => e.scrollHeight <= e.clientHeight + 2')
            panels = p.locator('#play .panels')
            check_combined_workspace(panels, activity)
            p.locator('#compare').click()
            assert p.locator('#play .game-map').is_visible()
            assert not panels.locator('span:visible').count()
            p.locator('#compare').click()
            check_combined_workspace(panels, activity)
    p.close()
    print('PASS: one-shot map transfer geometry in both directions and live motion preference changes')


def paths():
    p = open_page(1440, 900)
    p.locator('#swap').click()
    assert p.locator('.active .offhand').bounding_box()['x'] < p.locator('.active .mainhand').bounding_box()['x']
    for control in ['compare', 'uncover']:
        p.locator('#' + control).press('Enter')
        assert p.locator('h1').is_hidden()
        p.locator('#' + control).press('Enter')
        at(p, 'demo')
    p.locator('.active .gold').click()
    at(p, 'install-addon')
    p.locator('.active .gold').click()
    at(p, 'start-in-wow')
    p.go_back()
    at(p, 'install-addon')
    p.go_forward()
    at(p, 'start-in-wow')
    for method, text, verb in [('companion', 'Use Companion', 'Span WoW Now'),
                               ('manual', 'Configure Manually', 'Drag Windowed WoW'),
                               ('zones', 'Use FancyZones', 'Canvas zone')]:
        p.locator('nav a[href="#install-addon"]').click()
        p.locator('#method').select_option(method)
        for step in CHAPTERS[2:]:
            p.locator(f'.active .copy [href="#{step}"]').press('Enter')
            at(p, step)
            words = p.locator('.active').inner_text()
            if step == 'start-in-wow':
                assert text in words and '/offhand guide' in words
            if step == 'span-preview':
                assert verb in words
            if step == 'first-map':
                if method == 'companion':
                    p.locator('#first-map [data-open=hud]').click()
                    assert all(label in p.locator('#hud').inner_text() for label in
                               ('Confirm & set up HUD', 'Open map on Offhand'))
                    p.locator('.close').click()
                assert 'Reload UI' in words
                assert ('Confirm & open map' in words) == (method == 'companion')
                assert ('Start Calibration' in words) == (method != 'companion')
                assert ('Continue calibration' in words) == (method != 'companion')
                proof = p.locator('.active .mainhand [data-proof]:visible')
                expected = 'placement-confirm' if method == 'companion' else 'manual-calibration'
                assert proof.get_attribute('href').endswith('offhand-guide-b56-' + expected + '.png')
                proof.click()
                photo = p.locator('#photo img')
                photo.evaluate('img => img.decode()')
                assert photo.get_attribute('src').endswith(proof.get_attribute('href').split('/')[-1])
                assert 'Offhand Beta 56' in p.locator('#photo figcaption').inner_text()
                p.keyboard.press('Escape')
                at(p, step)
        p.locator('#restore-window').click()
        assert ('Restore Window' in p.locator('#restore').inner_text()) == (method == 'companion')
        p.keyboard.press('Escape')
        at(p, 'play')
        p.locator('#previous').click()
        at(p, 'first-map')
        p.locator('#next').click()
        at(p, 'play')
    p.close()
    print('PASS: side swap, comparison, history, keyboard, three placement routes and restore')


def extras():
    p = open_page(1366, 768, motion='no-preference')
    assert not p.locator('iframe').count()
    assert not p.locator('video').get_attribute('src')
    p.locator('.photos a').first.press('Enter')
    for n in range(6):
        photo = p.locator('#photo img')
        photo.evaluate('e => e.decode()')
        assert photo.get_attribute('src').endswith(p.locator('[data-credit]').nth(n).get_attribute('data-picture')[2:])
        p.keyboard.press('ArrowRight')
    p.keyboard.press('Escape')
    assert p.locator('.photos a').first.evaluate('e => e === document.activeElement')
    p.locator('#demo [data-open=movie]').click()
    p.wait_for_function('document.querySelector("video").currentTime > 0')
    p.locator('.close').click()
    p.wait_for_function('!document.querySelector("video").hasAttribute("src")')
    p.locator('nav [href="#start-in-wow"]').click()
    at(p, 'start-in-wow')
    p.locator('#start-in-wow .mainhand [data-proof]').click()
    p.locator('#photo img').evaluate('e=>e.decode()')
    p.locator('.close').click()
    p.locator('#start-in-wow [data-ref]').click()
    frame = p.frame_locator('#reference iframe')
    frame.locator('h1').wait_for()
    assert frame.locator('.top').is_hidden()
    p.locator('.close').click()
    p.wait_for_selector('iframe', state='detached')
    p.locator('.help').click()
    p.locator('#help [data-open=options]').click()
    p.locator('#options [data-open=zip]').click()
    p.locator('#zip summary').nth(1).click()
    assert 'CompanionWindowCoverage.lua' in p.locator('#zip').inner_text()
    p.locator('.go-back').click()
    p.locator('#options [data-open=switcher]').click()
    p.locator('#switcher [data-method=manual]').click()
    at(p, 'start-in-wow')
    assert 'Configure Manually' in p.locator('.active').inner_text()
    p.locator('#next').click()
    at(p, 'span-preview')
    assert p.locator('.active .span').evaluate("e=>getComputedStyle(e,'::after').animationName") == 'span'
    p.emulate_media(reduced_motion='reduce')
    settle(p)
    assert not p.evaluate('document.getAnimations().length')
    p.close()
    print('PASS: six photos, video cleanup, on-demand references, settings, focus and motion preference')


def placement_labels():
    # At 200% browser zoom a 2560px screen can fall back to the reading layout.
    p = open_page(1280, 652, anchor='#desk/span-preview/mac/wide/swapped')
    labels = """nodes => nodes.map(node => getComputedStyle(node, '::after').content)"""
    frames = p.locator('#span-preview .pair .monitor:visible')
    for width, height, immersive in [(1280, 652, False), (1440, 900, True), (390, 844, False)]:
        p.set_viewport_size(dict(width=width, height=height))
        p.wait_for_function("mode => document.documentElement.classList.contains('immersive') === mode",
                            arg=immersive)
        settle(p)
        if width <= 700:
            p.locator('#span-preview .pocket summary').click()
        assert p.locator('#screen-role').inner_text() == 'Game on the right half'
        game = p.locator('#span-preview .diagram i').first.bounding_box()
        workspace = p.locator('#span-preview .diagram i').last.bounding_box()
        assert game['x'] > workspace['x'], (width, game, workspace)
        captions = frames.evaluate_all(labels)
        if immersive:
            assert captions == ['"MAINHAND"', '"OFFHAND"'], captions
            assert frames.first.bounding_box()['x'] > frames.last.bounding_box()['x']
        else:
            assert captions == ['none', 'none'], (width, captions)
    p.close()
    print('PASS: swapped placement keeps screen labels on the actual preview when reading or zoomed')


def reading():
    for w, h in [(320, 650), (390, 844), (768, 1024), (1180, 570)]:
        p = open_page(w, h)
        assert not p.locator('html.immersive').count()
        if w < 500:
            p.locator('.photos a').nth(1).tap()
            assert 'Spada' in p.locator('#photo figcaption').inner_text()
            p.locator('.close').tap()
        for method in ('companion', 'manual', 'zones'):
            p.locator('#method').select_option(method)
            assert p.evaluate('document.documentElement.scrollWidth <= innerWidth + 1'), (w, method)
            assert p.locator('.chapter .copy').evaluate_all('nodes=>nodes.every(e=>e.clientWidth+1 >= e.scrollWidth)')
        p.close()
    p = open_page(1440, 900, anchor='#first-map')
    at(p, 'first-map')
    p.set_viewport_size(dict(width=390, height=844))
    p.wait_for_function("!document.documentElement.classList.contains('immersive')")
    settle(p)
    at(p, 'first-map')
    assert abs(p.locator('#first-map').bounding_box()['y']) < 110
    for width in (768, 390, 1440):
        p.set_viewport_size(dict(width=width, height=900))
        p.wait_for_function("small => !!document.querySelector('.pocket') === small", arg=width <= 700)
        settle(p)
        at(p, 'first-map')
        assert abs(p.locator('#first-map').bounding_box()['y']) < 110
    p.close()
    p = open_page(320, 700, js=False)
    assert p.locator('.chapter').count() == 6
    assert 'Reload UI' in p.locator('#first-map').inner_text()
    assert p.locator('.active').count() == 0
    assert p.evaluate('document.documentElement.scrollWidth <= innerWidth+1')
    p.close()
    print('PASS: touch, natural reading order, deep links, resize and script-free fallback')


def fresh_setup_links(url):
    # A previous route must not warm the image cache for this check. Use a
    # separate browsing context for each recipient, including a real HTTP load.
    for width, height in [(390, 844), (1440, 900)]:
        for platform, step, asset in [
            ('mac', 'span-preview', 'offhand-guide-b56-manual-wide.png'),
            ('mac', 'first-map', 'offhand-guide-b56-manual-calibration.png'),
            ('linux', 'first-map', 'offhand-guide-b56-placement-confirm.png'),
            ('linux', 'span-preview', 'offhand-guide-b56-first-span.png'),
        ]:
            p = browser.new_page(viewport=dict(width=width, height=height), has_touch=width < 500,
                                 reduced_motion='reduce')
            p.set_default_timeout(6500)
            p.route('https://**/*', lambda route: route.abort())
            p.on('pageerror', lambda error: errors.append(str(error)))
            p.goto(f'{url}#desk/{step}/{platform}/wide/swapped')
            p.locator(f'#{step}.active').wait_for()
            assert p.locator(f'html.reversed[data-route={platform}][data-layout=wide]').count()
            image = p.locator(f'#{step} .mainhand .proof:visible img')
            assert image.count() == 1
            assert image.evaluate("async e=>{await e.decode();return e.currentSrc}").endswith('/' + asset)
            p.close()
    print('PASS: cold HTTP arrivals show the matching Mac and Linux screenshots on phone and desktop')


def adjacent_step_handoff():
    p = open_page(390, 844, anchor='#install-addon')
    p.locator('#method').select_option('companion')
    trial = p.locator('.trial-link')
    trial.evaluate("e=>e.scrollIntoView({block:'end'})")
    at(p, 'start-in-wow')
    trial.tap()
    p.locator('#trial [data-open=restore]').tap()
    p.keyboard.press('Escape')
    p.locator('#drawer').wait_for(state='hidden')
    settle(p)
    at(p, 'span-preview')
    assert p.url.endswith('#span-preview')
    p.locator('.site-menu summary').tap()
    p.locator('.site-menu [data-open=handoff]').tap()
    assert p.locator('#setup-link').input_value() == 'desk/span-preview/companion/portrait/normal'
    p.close()
    print('PASS: tapping help in the next visible chapter preserves that step for handoff')


def inline_handoff():
    for width, height, enlarged in [(844, 390, False), (320, 568, True), (1440, 900, True)]:
        p = open_page(width, height, anchor='#desk/span-preview/linux/triple/swapped')
        if enlarged:
            p.add_style_tag(content='html {font-size:200% !important}')
            p.wait_for_selector('html.text-flow')
        assert p.locator('.top').evaluate("e=>getComputedStyle(e).position !== 'sticky'")
        for step in CHAPTERS[1:]:
            button = p.locator('#' + step + ' .continue-pc')
            button.click()
            assert p.locator('#setup-link').input_value() == 'desk/' + step + '/linux/triple/swapped'
            assert p.locator('.drawer-body').evaluate("e=>e.scrollWidth <= e.clientWidth+1")
            p.locator('#drawer .close').click()
        p.close()
    print('PASS: inline handoff keeps each chapter in landscape and with 200% text')


def handoff():
    p = open_page(390, 844, anchor='#install-addon')
    p.locator('#method').select_option('mac')
    p.locator('#install-addon .continue-pc').tap()
    assert p.locator('#setup-link').input_value() == 'desk/install-addon/mac/portrait/normal'
    p.locator('.close').tap()
    p.locator('nav [href="#span-preview"]').tap()
    p.locator('#span-preview [data-open=switcher]').tap()
    p.locator('#guide-layout').select_option('wide')
    p.locator('#guide-swap').tap()
    p.locator('.close').tap()
    p.locator('.tools summary').tap()
    p.locator('.site-menu [data-open=handoff]').tap()
    code = p.locator('#setup-link').input_value()
    assert code == 'desk/span-preview/mac/wide/swapped', code
    p.evaluate("Object.defineProperty(navigator,'clipboard',{configurable:true,value:undefined})")
    p.locator('#copy-setup').tap()
    assert 'selected' in p.locator('#handoff-status').inner_text()
    p.close()

    pc = open_page(1440, 900)
    pc.locator('.tools summary').click()
    pc.locator('.site-menu [data-open=handoff]').click()
    pc.locator('#handoff summary').click()
    for invalid in ('broken', code+'/extra', code.replace('mac', 'toString'), code.replace('wide', 'none'),
                    code.replace('span-preview', 'help'), code.replace('swapped', 'wrong')):
        pc.locator('#setup-code').fill(invalid)
        pc.locator('#setup-code').press('Enter')
        assert pc.locator('#code-error').inner_text()
        assert pc.locator('#method').input_value() == 'manual'
    pc.locator('#setup-code').fill(code)
    pc.locator('#setup-code').press('Enter')
    at(pc, 'span-preview')
    assert pc.locator('#method').input_value() == 'mac'
    assert pc.locator('html.reversed[data-layout=wide]').count()
    pc.close()

    def hosted_page():
        page = browser.new_page(viewport=dict(width=1440,height=900), reduced_motion='reduce')
        page.set_default_timeout(5500)
        def local(route):
            path = (SITE / urlsplit(route.request.url).path.lstrip('/')).resolve()
            if SITE in path.parents and path.is_file():
                route.fulfill(path=path)
            else:
                route.abort()
        page.route('**/*', local)
        page.on('pageerror', lambda error: errors.append(str(error)))
        return page
    url = 'https://preview.invalid/index.html'
    source = hosted_page()
    source.add_init_script("""Object.defineProperty(navigator, 'share', {value:async d=>{
          if (window.shareError) throw new DOMException('Simulated', window.shareError);
          window.shared=d;
       }});
       Object.defineProperty(navigator,'clipboard',{value:{writeText:async text=>window.copied=text}});""")
    source.goto(url+'?ignore=private#'+code)
    source.locator('.tools summary').click()
    source.locator('.site-menu [data-open=handoff]').click()
    link = source.locator('#setup-link').input_value()
    assert link == url+'#'+code
    source.locator('#copy-setup').click()
    source.locator('#share-setup').click()
    assert source.evaluate("window.shared.url === window.copied && window.copied") == link
    source.evaluate("window.shareError='AbortError'")
    source.locator('#share-setup').click()
    assert not source.locator('#handoff-status').inner_text()
    source.evaluate("window.shareError='NotAllowedError'")
    source.locator('#share-setup').click()
    assert 'Use Copy' in source.locator('#handoff-status').inner_text()
    source.locator('#copy-setup').click()
    assert source.locator('#handoff-status').inner_text() == 'Link copied.'
    source.close()
    pc = hosted_page()
    pc.goto(url)
    pc.locator('#method').select_option('zones', force=True)
    pc.goto(link)
    pc.wait_for_selector('#span-preview.active')
    assert pc.locator('html.reversed[data-layout=wide][data-route=mac]').count()
    pc.reload()
    assert pc.locator('html.reversed[data-layout=wide][data-route=mac]').count()
    pc.locator('.help').click()
    pc.locator('#reset-desk').click()
    pc.reload()
    assert pc.locator('html:not(.reversed)[data-layout=portrait][data-route=manual]').count()
    pc.goto(url+'#desk/play/retired/stack/normal')
    pc.wait_for_function("location.hash==='#demo'")
    pc.close()
    print('PASS: offline phone code, private hosted link, copy/share, invalid values and reset')


def tailored_routes():
    for w, h in ((1440, 900), (390, 844)):
        p = open_page(w, h, anchor='#span-preview')
        for route in ('linux', 'companion', 'mac', 'zones', 'manual'):
            p.locator('#span-preview [data-open=switcher]').click()
            p.locator('#guide-layout').select_option('wide')
            p.locator(f'#switcher [data-method={route}]').click()
            at(p, 'span-preview')
            words = p.locator('#span-preview .copy').inner_text()
            if route in ('linux', 'companion'):
                assert 'Single-display 32:9 split' in words
                assert 'across your displays' not in words
                assert (route == 'linux') == ('Linux guide' in words)
                p.locator('.trial-link').click()
                trial = p.locator('#trial').inner_text()
                assert ('32:10' in trial) == (route == 'companion')
                assert ('Start Test' in trial and 'Keep Layout' in trial and 'Undo' in trial) if route == 'linux' else (
                    'Start test' in trial and 'Keep span' in trial and 'Undo' not in trial)
                p.locator('.close').click()
            else:
                assert 'ultrawide' in words and 'across your displays' not in words
                if route == 'mac':
                    assert p.locator('#manual-details').get_attribute('href').endswith('#macos')
            p.locator('#span-preview [data-open=switcher]').click()
            for name in LAYOUTS:
                p.locator('#guide-layout').select_option(name)
                old = p.locator('#guide-swap').inner_text()
                p.locator('#guide-swap').click()
                assert p.locator('#guide-swap').inner_text() != old
                assert p.locator('#layout').input_value() == name
                assert p.locator('#screen-role').text_content() in p.locator('#guide-swap').inner_text()
            p.locator('.close').click()
        p.close()
    print('PASS: five placement routes, trial labels, guide layout and both screen orders')


def install_choices():
    for width, height in [(1440, 900), (390, 844), (320, 568)]:
        p = open_page(width, height)
        p.locator('#demo .copy .gold').click()
        at(p, 'install-addon')
        assert p.locator('#method').input_value() == 'manual'
        install = p.locator('#install-addon')
        download = install.get_by_role('link', name='Get on CurseForge')
        assert download.get_attribute('href') == 'https://www.curseforge.com/wow/addons/offhand'
        assert download.get_attribute('target') == '_blank'
        assert install.get_by_role('combobox', name='How will you position WoW?').is_visible()
        assert install.locator('#method-label').bounding_box()['height'] > 10
        assert 'Manual setup' in p.locator('#next-route').inner_text()
        # The gold action advances setup. Downloading never gates the guide.
        assert install.locator('.gold').evaluate("""() => {
            const elem = s => document.querySelector(s);
            const style = s => getComputedStyle(elem(s)).backgroundImage;
            const next = elem('#install-addon .gold').getBoundingClientRect();
            const choice = elem('#method').getBoundingClientRect();
            return style('#install-addon .gold') === style('#start-in-wow .gold') &&
                style('.install-source .line') !== style('#install-addon .gold') &&
                Math.max(next.bottom, choice.bottom) <= innerHeight + 1 &&
                next.top >= elem('#method-label').getBoundingClientRect().bottom - 1;
        }"""), (width, height)
        notice = p.locator('.build-notice').inner_text()
        assert all(label in notice for label in ('Beta 56', 'Beta 11')) and 'pending' not in notice.lower()
        p.locator('#install-addon .gold').click()
        assert 'Configure Manually' in p.locator('#start-in-wow').inner_text()
        assert 'Use Companion' not in p.locator('#start-in-wow').inner_text()
        p.locator('nav a[href="#install-addon"]').click()
        p.locator('.install-source [data-open=options]').click()
        assert 'Portable Windows' in p.locator('#options').inner_text()
        p.locator('#options [data-open=zip]').click()
        assert 'Updating a manual ZIP' in p.locator('#zip').inner_text()
        p.locator('.close').click()
        for route in ('linux', 'companion', 'mac'):
            item = p.locator(f'.method-picker [data-route-link="{route}"]')
            if route != 'mac':
                # Exercise the real link listener without leaving the private preview.
                item.evaluate("a=>a.addEventListener('click',e=>e.preventDefault(),{once:true})")
            item.click()
            assert p.locator('#method').input_value() == route
            if route == 'mac':
                assert p.locator('#reference iframe').get_attribute('src').endswith('#macos')
                p.locator('.close').click()
        p.close()
    print('PASS: addon-only setup, platform choices, release versions and alternate downloads')


def mainhand_only():
    for width, height in [(320, 675), (375, 667), (390, 844), (1440, 900)]:
        p = open_page(width, height, anchor='#install-addon')
        for route, choice in [('manual', 'Configure Manually'), ('zones', 'Use FancyZones'),
                              ('companion', 'Use Companion')]:
            p.locator('nav [href="#install-addon"]').click()
            at(p, 'install-addon')
            p.locator('#method').select_option(route)
            requirements = [
                ['only required download', 'Companion is optional', 'Microsoft Store', 'Linux', 'macOS guide'],
                ['opens automatically', '/offhand guide', 'backup', 'UI profiles', choice, 'Set to Windowed'],
                ['Mainhand', 'Span WoW Now'] if route == 'companion' else ['Window is positioned'],
                ['Reload UI', 'Mainhand', 'Confirm & open map', 'Confirm and use this layout',
                 'Set up HUD first?'] if route == 'companion' else
                ['Reload UI', 'Confirm placement', 'Save WoW window', 'Start Calibration', 'Finish Setup']
            ]
            for step, required in zip(CHAPTERS[1:5], requirements):
                at(p, step)
                copy = p.locator('#' + step + ' .mainhand .copy')
                text = ' '.join(copy.inner_text().split()).split('Next ·')
                assert len(text) == 2 and all(word in text[0] for word in required), (width, step, route, text)
                assert copy.locator('a:visible,button:visible,select:visible').last.get_attribute('href').startswith('#')
                copy.locator('.gold').press('Enter')
        p.close()
    print('PASS: all required instructions and actions precede Next on Mainhand')


def navigation():
    for height in (720, 900):
        p = open_page(1366, height)
        for key in CHAPTERS[1:]:
            p.keyboard.press('PageDown')
            p.wait_for_timeout(460)
            assert p.url.endswith('#' + key), (height, key, p.url, p.evaluate('scrollY'))
            at(p, key)
        p.close()
    p = open_page(1440, 900)
    p.locator('#compare').click()
    p.locator('.brand').click()
    at(p, 'demo')
    p.locator('#demo .gold').click()
    p.locator('#method').select_option('zones')
    p.locator('#layout').select_option('wide')
    p.locator('#swap').click()
    p.locator('#install-addon .gold').click()
    p.locator('#next').click()
    at(p, 'span-preview')
    assert p.url.endswith('#span-preview')
    p.go_back()
    at(p, 'start-in-wow')
    p.go_forward()
    at(p, 'span-preview')
    p.reload()
    at(p, 'span-preview')
    assert p.locator('#method').input_value() == 'zones'
    assert p.locator('#layout').input_value() == 'wide'
    assert p.locator('#swap').get_attribute('aria-pressed') == 'true'
    p.mouse.wheel(0, 600)
    at(p, 'first-map')
    assert p.url.endswith('#first-map')
    p.go_back()
    at(p, 'start-in-wow')
    p.locator('.help').click()
    p.locator('#reset-desk').click()
    at(p, 'demo')
    assert p.locator('#method').input_value() == 'manual'
    assert p.locator('#layout').input_value() == 'portrait'
    assert p.locator('#swap').get_attribute('aria-pressed') == 'false'
    p.add_init_script("Object.defineProperty(window, 'sessionStorage', {get() {throw Error('blocked')}})")
    p.goto(INDEX.as_uri() + '?fresh#install-addon')
    p.locator('#method').select_option('zones')
    p.locator('.active .gold').click()
    assert 'Use FancyZones' in p.locator('#start-in-wow').inner_text()
    p.close()
    print('PASS: Page Down, Home, history, pager, wheel, storage, reset and refresh')


def arrivals():
    for anchor, step, pane in [
        ('setup', 'install-addon', ''), ('placement-method', 'install-addon', ''),
        ('player-setups', 'demo', ''), ('manual-route', 'start-in-wow', ''),
        ('try-map', 'play', ''), ('features', 'play', 'explore'), ('faq', 'demo', 'reference'),
        ('client-versions', 'install-addon', 'reference'), ('restore-window', 'play', 'restore'),
        ('support', 'demo', 'help')
    ]:
        p = open_page(1366, 720, anchor='#' + anchor)
        at(p, step)
        if pane:
            assert p.locator('#' + pane).is_visible(), anchor
            if pane == 'reference':
                assert p.locator('#reference iframe').get_attribute('src').endswith('#' + anchor)
            p.keyboard.press('Escape')
            p.wait_for_selector('#drawer', state='hidden')
        if anchor == 'placement-method':
            assert p.locator('#method').evaluate('e => e === document.activeElement')
        if anchor == 'manual-route':
            assert p.locator('#method').input_value() == 'manual'
        p.close()
    p = open_page(375, 667, anchor='#player-setups')
    box = p.locator('.photos').bounding_box()
    assert box['y'] >= 0 and box['y'] + box['height'] <= 667, box
    p.close()
    print('PASS: legacy arrivals, shelf, method, recovery and full reference targets')


def compare_and_try():
    for width, height in [(375, 667), (1440, 900)]:
        p = open_page(width, height)
        compact = width < 500
        for layout in LAYOUTS:
            p.locator('#layout').select_option(layout)
            p.locator('#compare').click()
            endpoint = '.mini-game-map' if compact else '.active .game-map'
            assert p.locator(endpoint).is_visible(), (width, layout)
            assert p.locator('#demo .copy .gold' if compact else '#preview-setup').is_visible()
            assert p.locator('.transfer').is_hidden()
            p.locator('#compare').click()
            assert not p.locator(endpoint).is_visible()
        for n, (name, flipped) in enumerate([('portrait', True), ('stack', True), ('stack', False),
                                              ('triple', True), ('portrait', True), ('portrait', True)]):
            p.locator('.photos a').first.click()
            for _ in range(n):
                p.keyboard.press('ArrowRight')
            item = p.locator('[data-credit]').nth(n)
            assert p.locator('#photo figcaption').inner_text() == item.get_attribute('data-credit')
            assert not p.locator('#photo a, #original').count()
            assert p.locator('#photo img').get_attribute('src') == item.get_attribute('data-picture')
            assert item.get_attribute('href') == '#photo'
            if n == 0:
                assert 'N4UX' in p.locator('#photo figcaption').inner_text()
            if n in [2, 3, 5]:
                assert 'Closest preview' in p.locator('#match').inner_text()
            p.locator('#try-arrangement').press('Enter')
            assert p.locator('#layout').input_value() == name
            assert p.locator('#swap').get_attribute('aria-pressed') == str(flipped).lower()
            assert p.locator('#layout').evaluate('el => el === document.activeElement')
            at(p, 'demo')
        if not compact:
            p.locator('#uncover').click()
            p.locator('#preview-setup').click()
            at(p, 'install-addon')
        p.close()
    print('PASS: mobile and desktop comparison, all six photos, credits and layout shortcuts')


def phone_proof_order():
    for width, height in ((320, 568), (390, 844), (430, 932)):
        p = open_page(width, height, anchor='#install-addon')
        for method in ('manual', 'companion', 'mac', 'linux', 'zones'):
            p.locator('#method').select_option(method)
            p.locator('#install-addon .gold').tap()
            for step in CHAPTERS[2:5]:
                at(p, step)
                check = p.locator('#' + step + ' .phone-check')
                proof = check.locator('.proof:visible')
                assert proof.count() == 1
                proof.locator('img').evaluate('e=>e.decode()')
                assert check.evaluate('e=>e.getBoundingClientRect().bottom <= e.nextElementSibling.querySelector(".gold").getBoundingClientRect().top + 1')
                if step == 'first-map':
                    assert check.locator('[data-open=fix]').is_visible()
                if step == 'start-in-wow':
                    assert check.locator('[href*="support-windowed"]').is_visible()
                if method == 'manual':
                    proof.tap()
                    p.locator('#photo img').evaluate('e=>e.decode()')
                    p.locator('.close').tap()
                p.locator('#'+step+' .gold').tap()
            p.locator('nav [href="#install-addon"]').tap()
        assert p.locator('.pocket summary').evaluate_all(
            "els => els.length === 4 && els.every(e => getComputedStyle(e).display === 'list-item')")
        p.locator('#install-addon .pocket summary').tap()
        assert p.locator('#install-addon .offhand').is_visible()
        p.set_viewport_size(dict(width=1440, height=900))
        p.locator('#first-map .offhand [data-open=fix]').wait_for(state='attached')
        assert not p.locator('.pocket,.phone-check').count()
        assert p.locator('#span-preview .mainhand .glass > [data-proof]').count() == 4
        p.close()
    print('PASS: all phone proofs and recovery precede Next, expanded detail and desktop restoration')


def phone_play():
    for width, height in [(320, 568), (375, 667), (390, 844)]:
        p = open_page(width, height, anchor='#first-map')
        p.locator('#first-map .gold').tap()
        at(p, 'play')
        for activity in ('map', 'gear', 'chat'):
            p.locator(f'[data-activity="{activity}"]').tap()
            check_play_art(p)
            p.locator('#play .panels').wait_for()
            check_combined_workspace(p.locator('#play .panels'), activity)
            box = p.locator('#play .panels').bounding_box()
            assert box['y'] + box['height'] <= height + 1, (width, activity, box)
            assert p.locator('#play > .play-links').bounding_box()['y'] >= box['y'] + box['height']
        p.set_viewport_size(dict(width=1440, height=900))
        p.locator('#play .copy .play-links').wait_for(state='attached')
        assert p.locator('#play .play-links').count() == 1
        p.close()
    print('PASS: phone Play previews stay in view and follow-up controls return on desktop')


def first_success():
    for width, height in [(1440, 900), (390, 844)]:
        p = open_page(width, height, anchor='#install-addon')
        p.locator('#method').select_option('companion')
        p.locator('nav a[href="#span-preview"]').click()
        p.locator('.trial-link').click()
        assert all(word in p.locator('#trial').inner_text() for word in ['Test WoW Span', 'Keep span', '20 seconds', 'Restore Window'])
        p.locator('#trial [data-open=restore]').click()
        assert 'Restore Window' in p.locator('#restore').inner_text()
        p.keyboard.press('Escape')
        at(p, 'span-preview')
        p.locator('#span-preview .gold').click()
        p.locator('#first-map [data-open=fix]').click()
        assert 'Identify Displays' in p.locator('#fix').inner_text()
        p.keyboard.press('Escape')
        p.locator('#first-map .gold').click()
        at(p, 'play')
        assert 'Pick a quest' in p.locator('#play .copy').inner_text()
        assert p.locator('#play .equipped img').get_attribute('src').endswith('offhand-banner.png')
        for name in ('gear', 'chat', 'map'):
            choice = p.locator(f'[data-activity="{name}"]')
            choice.click()
            check_play_art(p)
            assert choice.get_attribute('aria-pressed') == 'true'
            assert p.locator('#play [data-tip]:visible').get_attribute('data-tip') == name
            assert p.locator('#play .panels').get_attribute('data-preview') == name
        if width == 390:
            # The previous scene's help link must clear the sticky toolbar.
            assert p.locator('#play').bounding_box()['y'] <= 110
        p.locator('#play [data-open=fix]').click()
        p.locator('#fix summary').filter(has_text='The guide is on the other screen').click()
        assert 'Before spanning' in p.locator('#fix').inner_text()
        assert 'choose that same side before spanning' in p.locator('#span-preview [data-for=companion]').first.text_content()
        assert '/reload' in p.locator('#fix').inner_text()
        p.locator('#fix summary').filter(has_text='My map is on the wrong screen').click()
        assert 'Choose opening position' in p.locator('#fix').inner_text()
        assert 'Apply position' in p.locator('#fix').inner_text()
        assert 'title bar' in p.locator('#fix').inner_text()
        assert 'Recover Missing UI' in p.locator('#fix').inner_text()
        p.locator('#fix [data-open=restore]').click()
        p.locator('.go-back').click()
        assert p.locator('#fix').is_visible()
        p.keyboard.press('Escape')
        p.locator('#play .gold').click()
        for example in ('chat', 'desktop', 'bags'):
            button = p.locator(f'[data-example="{example}"]')
            button.press('Enter')
            assert button.get_attribute('aria-pressed') == 'true'
            assert p.locator('#benefits > div:visible').get_attribute('id') == example
            if example == 'desktop':
                p.locator('#desktop img').evaluate('e=>e.decode()')
                p.locator('#desktop [data-proof]').click()
                assert p.locator('#try-desk').is_hidden()
                p.locator('.go-back').click()
            p.locator('#' + example + ' [data-ref]').click()
            p.wait_for_selector('#reference iframe')
            p.locator('.go-back').click()
            assert p.locator('#' + example).is_visible()
        p.keyboard.press('Escape')
        at(p, 'play')
        p.close()
    print('PASS: trial, first-map decisions, recovery and three optional examples')


def access_and_loading():
    p = open_page(1440, 900)
    p.locator('#demo .copy .gold').press('Enter')
    sequence = ['.install-source .line', '[data-open=options]',
                '.method-picker [href*="apps.microsoft.com"]', '.method-picker [href*="Companion/Linux"]',
                '[data-route-link=mac]', '#method', '#install-addon .gold']
    actual = p.locator('#install-addon .copy :is(a,button,select):visible').evaluate_all(
        '(els, sequence) => els.map((e, i) => e.matches(sequence[i]))', sequence)
    assert actual == [True] * len(sequence)
    # Playwright WebKit's default keyboard setting tabs through form controls only.
    controls_only = browser.browser_type.name == 'webkit'
    for selector in ['#method'] if controls_only else sequence:
        p.keyboard.press('Tab')
        assert p.evaluate('s=>document.activeElement.matches(s)', selector), selector
    if controls_only:
        p.locator('#install-addon .gold').focus()
    p.keyboard.press('Enter')
    at(p, 'start-in-wow')
    p.locator('.help').click()
    p.locator('#reading-mode').click()
    settle(p)
    assert p.locator('.chapter .copy:visible').count() == 6
    at(p, 'start-in-wow')
    p.reload()
    settle(p)
    at(p, 'start-in-wow')
    assert p.locator('.chapter .copy:visible').count() == 6
    p.locator('.help').click()
    p.locator('#reading-mode').click()
    assert p.locator('html.immersive').count()
    at(p, 'start-in-wow')
    p.close()
    for width, height in [(320, 675), (390, 844), (1280, 720), (1440, 900)]:
        p = open_page(width, height)
        p.add_style_tag(content='html {font-size:200% !important}')
        p.wait_for_selector('html.text-flow')
        settle(p)
        assert p.evaluate('document.documentElement.scrollWidth <= innerWidth + 1'), width
        assert p.locator('.top').evaluate("e=>getComputedStyle(e).position === 'relative'")
        if width < 500:
            assert p.locator('#method-alternate').is_visible()
            p.locator('#method-alternate').click()
            p.locator('#switcher [data-method=zones]').click()
            assert 'FancyZones' in p.locator('#method-alternate').inner_text()
            p.locator('#method-alternate').click()
            p.locator('#switcher [data-method=companion]').click()
        assert p.locator('.copy, .top, .hardware, .downloads, .command, .glass').evaluate_all(
            'els=>els.every(e=>e.scrollWidth <= e.clientWidth + 2)'), width
        p.locator('.site-menu summary').click()
        assert p.locator('.menu-panel').evaluate('e=>e.scrollWidth <= e.clientWidth+1')
        p.close()
    p = open_page(320, 675, js=False)
    assert p.locator('#install-addon .copy a[href="manual-spanning.html"]:visible').count() >= 1
    p.close()
    # Use HTTP for the network checks. Firefox doesn't report file requests.
    class LocalSite(SimpleHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def copyfile(self, source, outputfile):
            try:
                super().copyfile(source, outputfile)
            except ConnectionError:
                # Closing the video cancels the in-flight media stream.
                pass

    with ThreadingHTTPServer(('127.0.0.1', 0), partial(LocalSite, directory=str(SITE))) as server:
        Thread(target=server.serve_forever, daemon=True).start()
        try:
            url = f'http://127.0.0.1:{server.server_port}/'
            fresh_setup_links(url)
            media_loading(url)
        finally:
            server.shutdown()
    print('PASS: keyboard order, continuous reading, 200% text, script-free alternatives and deferred media')


def check_studio_theme(studio):
    # A malformed remote font import in an offline build used to invalidate :root.
    result = studio.locator('body').evaluate("""body => {
        const theme = getComputedStyle(document.documentElement);
        const style = selector => getComputedStyle(document.querySelector(selector));
        const active = style('.source-tab.is-active'), step = style('.step-number');
        const luminance = rgb => {
            const [r, g, b] = rgb.match(/[0-9]+/g).map(n => n / 255)
                .map(v => v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4);
            return .2126 * r + .7152 * g + .0722 * b;
        };
        return [theme.getPropertyValue('--rio-gold') !== '', theme.getPropertyValue('--radius-md') !== '',
            getComputedStyle(body).fontFamily.includes('Segoe UI'), active.backgroundColor !== 'rgba(0, 0, 0, 0)',
            active.backgroundColor === step.backgroundColor, active.color !== active.backgroundColor,
            (luminance(style('.package-facts dt').color) + .05) /
                (luminance(style('.package-facts div').backgroundColor) + .05) >= 4.5,
            style('.security-warning a').textDecorationLine.includes('underline'),
            document.scrollingElement.scrollWidth <= innerWidth+1];
    }""")
    assert all(result), result


def offline_studio():
    with TemporaryDirectory() as folder:
        output = Path(folder) / 'studio.html'
        subprocess.run(['node', 'scripts/New-OfflineBackgroundStudio.mjs', str(output)],
                       cwd=SITE.parent, check=True, stdout=subprocess.PIPE)
        wrapper = Path(folder) / 'desk.html'
        wrapper.write_text('<!doctype html><style>body{margin:0}iframe{width:100%;height:100vh;border:0}</style>'
                           '<iframe name="offhand-desk-reference" src="studio.html"></iframe>', encoding='utf-8')
        for w, h in ((306, 494), (373, 762), (1182, 840)):
            p = browser.new_page(viewport=dict(width=w, height=h))
            p.set_default_timeout(6500)
            p.route('https://**/*', lambda route: route.abort())
            p.on('pageerror', lambda error: errors.append(str(error)))
            p.goto(wrapper.as_uri())
            studio = p.frame_locator('iframe')
            studio.locator('body.desk-reference').wait_for(state='attached')
            check_studio_theme(studio)
            studio.locator('#tab-package').click()
            check_studio_theme(studio)
            studio.locator('#tab-image').click()
            studio.locator('.privacy-banner summary').click()
            assert studio.locator('.privacy-banner span').is_visible()
            p.close()
    print('PASS: rendered offline Studio theme, selection, privacy disclosure and narrow widths')


def media_loading(url):
    for width, height in [(1440, 900), (390, 844)]:
        p = browser.new_page(viewport=dict(width=width, height=height),
                             device_scale_factor=3 if width < 500 else 1)
        requested = set()
        p.on('request', lambda r: requested.add(Path(urlsplit(r.url).path).name))
        p.route('https://**/*', lambda route: route.abort())
        p.goto(url)
        settle(p)
        assert {'offhand-screenshot.jpg', 'offhand-irl.jpg', 'offhand-setup-spada.webp'} <= requested
        assert not any('offhand-guide-' in name or 'offhand-in-game-demo' in name or
                       name in ('offhand-icon.png', 'offhand-banner.png') or 'offhand-companion-' in name for name in requested), requested
        p.locator('#demo [data-open=movie]').click()
        assert p.locator('video').get_attribute('poster')
        p.keyboard.press('Escape')
        p.wait_for_function("!document.querySelector('video').hasAttribute('poster')")
        p.locator('nav [href="#start-in-wow"]').click()
        p.wait_for_function("""() => {
            const img = document.querySelector('#start-in-wow .mainhand img')
            return img.complete && img.naturalWidth > 0
        }""", timeout=5000)
        p.locator('#start-in-wow .mainhand img').evaluate('e=>e.decode()')
        assert not p.locator('#studio iframe').count()
        studio = p.frame_locator('#studio iframe')
        for first in (True, False):
            p.locator('.tools summary').click()
            p.locator('.site-menu [data-open=studio]').click()
            studio.locator('body.desk-reference').wait_for(state='attached')
            assert not studio.locator('.top').is_visible()
            check_studio_theme(studio)
            if first:
                studio.locator('#image-input').set_input_files(SITE / 'assets/offhand-banner.png')
                studio.locator('#generate-button:enabled').wait_for(timeout=10000)
            assert studio.locator('#generate-button').is_enabled()
            assert studio.locator('#fact-source').inner_text() == '1024×384'
            p.locator('#drawer .close').click()
            assert p.url == url + '#start-in-wow'
        p.close()


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--browser', choices=['chromium', 'firefox', 'webkit'], default='chromium')
    check_links()
    errors = []
    with sync_playwright() as engine:
        browser = getattr(engine, parser.parse_args().browser).launch()
        first_view()
        header_and_tour()
        tour_fit_and_exit()
        arrangements()
        desk_sizes()
        transfers()
        paths()
        extras()
        placement_labels()
        reading()
        install_choices()
        tailored_routes()
        handoff()
        inline_handoff()
        adjacent_step_handoff()
        mainhand_only()
        navigation()
        arrivals()
        compare_and_try()
        first_success()
        shared_screen()
        phone_play()
        phone_proof_order()
        access_and_loading()
        offline_studio()
        browser.close()
    assert not errors, errors
