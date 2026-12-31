"""Exercise the unlisted dual-monitor desk locally, with public requests blocked."""
import argparse
import re
from pathlib import Path
from urllib.parse import urlsplit
from playwright.sync_api import sync_playwright

SITE = Path(__file__).resolve().parents[1] / 'Website'
INDEX = SITE / 'desk/index.html'
CHAPTERS = ['demo', 'install-addon', 'start-in-wow', 'span-preview', 'first-map', 'play']


def check_links():
    html = INDEX.read_text(encoding='utf-8')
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
    assert 'Start setup' in html and 'Finish in WoW' not in html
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


def desk_sizes():
    for w, h in [(1024, 680), (1280, 720), (1366, 768), (1440, 900), (1920, 1080)]:
        p = open_page(w, h)
        assert p.locator('html.immersive').count(), (w, h)
        assert p.locator('h1').text_content() == 'Equip your Offhand. Dual wield your monitors.'
        assert p.locator('.shelf').bounding_box()['y'] > p.locator('.hardware').bounding_box()['y']
        for key in CHAPTERS:
            p.locator('#'+key).evaluate('e => e.scrollIntoView()')
            at(p, key)
            assert p.locator('.active .glass').evaluate_all("""nodes => nodes.every(e => {
                const r = e.getBoundingClientRect();
                return r.y > 40 && r.bottom < innerHeight && r.x > 0 && r.right <= innerWidth &&
                    e.scrollHeight <= e.clientHeight+2 && e.scrollWidth <= e.clientWidth+2;
            })"""), (w, h, key)
        assert p.evaluate('!document.getAnimations().length')
        p.close()
    print('PASS: all steps at five desktop sizes, ordinary scrolling and reduced motion')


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
                        Math.abs(r.y + r.height / 2 - d.y - d.height * (selector === '.world' ? .5 : .205))];
            }""", destination)
            assert max(geometry) < 2, (destination, geometry)
            p.wait_for_selector('.transfer', state='hidden')
        p.locator('#swap').click()
    p.locator('#compare').click()
    p.emulate_media(reduced_motion='reduce')
    p.wait_for_selector('.transfer', state='hidden')
    p.locator('#compare').click()
    assert p.locator('.transfer').is_hidden()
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
    p.locator('.active .ghost').click()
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
                assert 'Reload UI' in words
                assert ('Confirm & open map' in words) == (method == 'companion')
                assert ('Start Calibration' in words) == (method != 'companion')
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
        assert photo.get_attribute('src').endswith(p.locator('[data-credit]').nth(n).get_attribute('href')[2:])
        p.keyboard.press('ArrowRight')
    p.keyboard.press('Escape')
    assert p.locator('.photos a').first.evaluate('e => e === document.activeElement')
    p.locator('[data-open=movie]').click()
    p.wait_for_function('document.querySelector("video").currentTime > 0')
    p.locator('.close').click()
    p.wait_for_function('!document.querySelector("video").hasAttribute("src")')
    p.locator('nav [href="#start-in-wow"]').click()
    at(p, 'start-in-wow')
    p.locator('[data-proof]').first.click()
    p.locator('#photo img').evaluate('e=>e.decode()')
    p.locator('.close').click()
    p.locator('#start-in-wow [data-ref]').click()
    frame = p.frame_locator('#reference iframe')
    frame.locator('h1').wait_for()
    assert frame.locator('.navbar').is_hidden()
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
    assert abs(p.locator('#first-map').bounding_box()['y']) < 110
    p.close()
    p = open_page(320, 700, js=False)
    assert p.locator('.chapter').count() == 6
    assert 'Reload UI' in p.locator('#first-map').inner_text()
    assert p.locator('.active').count() == 0
    assert p.evaluate('document.documentElement.scrollWidth <= innerWidth+1')
    p.close()
    print('PASS: touch, natural reading order, deep links, resize and script-free fallback')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--browser', choices=['chromium', 'firefox', 'webkit'], default='chromium')
    check_links()
    errors = []
    with sync_playwright() as engine:
        browser = getattr(engine, parser.parse_args().browser).launch()
        desk_sizes()
        transfers()
        paths()
        extras()
        reading()
        browser.close()
    assert not errors, errors
