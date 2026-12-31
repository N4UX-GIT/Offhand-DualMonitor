"""Local, network-blocked Offhand landing page and listing regression checks."""
import argparse
import re
from pathlib import Path
from urllib.parse import urlparse
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / 'Website'
HOME = (SITE / 'index.html').as_uri()
MOCK = 'http://offhand.test/index.html'
PHRASE = 'Equip your Offhand. Dual wield your monitors.'


def serve_file(route):
    # Firefox doesn't intercept file: requests. Fulfil slow-load and
    # image-blocked fixtures locally, without opening a server.
    path = (SITE / urlparse(route.request.url).path.lstrip('/')).resolve()
    assert SITE in path.parents
    if path.is_file():
        route.fulfill(path=path)
    else:
        route.fulfill(status=404, body='')


def browser_page(browser, width, height=860, scripts=True, motion='reduce', touch=False):
    page = browser.new_page(viewport=dict(width=width, height=height), java_script_enabled=scripts,
                            reduced_motion=motion, has_touch=touch)
    page.route('https://**/*', lambda route: route.abort())
    page.on('pageerror', lambda exc: errors.append(exc))
    if not scripts:
        page.route('http://offhand.test/**', serve_file)
        page.route('**/assets/*', lambda route: route.abort())
    page.goto(HOME if scripts else MOCK, wait_until='domcontentloaded')
    return page


def check_gallery(browser):
    for width in (320, 390, 768, 1024, 1440):
        page = browser_page(browser, width, touch=width < 500)
        assert page.locator('h1').text_content() == PHRASE
        assert page.locator('.desk-frame img').bounding_box()['y'] < 685
        assert page.locator('.player-photos').bounding_box()['y'] < page.locator('#setup').bounding_box()['y']
        for name in ('Spada', 'Lodenk', 'Kaylani'):
            assert page.locator('#player-setups').get_by_text(name, exact=True).is_visible()
        photos = page.locator('[data-photo]')
        assert photos.count() == 6
        assert photos.evaluate_all("items=>items.every(e=>e.getAttribute('href')==='#photo-viewer')")
        dialog = page.get_by_role('dialog')
        if width < 500:
            photos.nth(2).tap()
            dialog.locator('.photo-prev').tap()
        else:
            photos.first.press('Enter')
            page.keyboard.press('ArrowRight')
        assert not dialog.locator('a').count()
        assert 'Black space' in dialog.locator('figcaption').inner_text()
        for index in (2, 3, 4, 5, 0, 1):
            dialog.locator('.photo-next').click()
            image = dialog.locator('img')
            image.evaluate('e => e.decode()')
            assert image.get_attribute('src').endswith(photos.nth(index).get_attribute('data-picture'))
            assert image.evaluate("e => getComputedStyle(e).objectFit === 'contain'")
            assert dialog.evaluate('e => e.scrollWidth <= e.clientWidth + 1')
        page.keyboard.press('Escape')
        assert not dialog.count()
        if width > 500:
            assert photos.first.evaluate('e => e === document.activeElement')
        page.close()
    print('PASS: original identity, six full-size photos, attribution, touch, keyboard and focus return')


SCENES = {
    'install-addon': 'desk', 'start-in-wow': 'guide', 'span-preview': 'span',
    'first-map': 'reload', 'try-map': 'map', 'restore-window': 'restore'
}


def settle(page):
    page.evaluate('() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(() => r(1))))')


def check_route(browser):
    for width, height in ((980, 710), (1024, 768), (1366, 768), (1440, 900)):
        page = browser_page(browser, width, height, motion='no-preference')
        tour = page.locator('[data-setup-tour]')
        if browser.browser_type.name == 'webkit':
            # WebKit's default Tab preference skips links.
            page.locator('.skip-setup').focus()
        else:
            page.keyboard.press('Tab')
        assert page.locator('.skip-setup').evaluate('e => e === document.activeElement')
        page.keyboard.press('Enter')
        page.wait_for_url('**/index.html#setup')
        page.add_style_tag(content='html {scroll-behavior: auto !important}')
        page.locator('.route-nav [href="#start-in-wow"]').press('Enter')
        page.wait_for_url('**/index.html#start-in-wow')
        page.go_back()
        assert page.url.endswith('#setup')
        page.go_forward()
        assert page.url.endswith('#start-in-wow')

        for anchor in [*SCENES, *reversed(SCENES)]:
            page.locator('#' + anchor).evaluate("e => e.scrollIntoView({behavior:'instant'})")
            settle(page)
            assert tour.get_attribute('data-view') == SCENES[anchor], (width, anchor)
            assert tour.locator('[role=status]').get_attribute('aria-live') == 'off'
            rect = tour.bounding_box()
            assert rect['y'] >= 85 and rect['y'] + rect['height'] <= height, (width, anchor, rect)
            if anchor == 'try-map':
                assert tour.locator('.st-motion').is_hidden()
                assert tour.locator('.st-sample').evaluate(
                    "e => getComputedStyle(e).animationName === 'st-arrive' && getComputedStyle(e).animationIterationCount === '1'")
        for button, scene in (('next', 'span'), ('back', 'desk'), ('next', 'span'), ('next', 'reload'),
                              ('next', 'map'), ('undo', 'restore'), ('undo', 'map'), ('next', 'desk')):
            tour.locator('.st-' + button).press('Enter')
            settle(page)
            assert tour.get_attribute('data-view') == scene, (width, button, scene)
            assert page.url.endswith('#start-in-wow')
            assert tour.locator('[role=status]').get_attribute('aria-live') == 'polite'
            target = page.locator('[data-scene="' + scene + '"]').bounding_box()
            assert 65 < target['y'] < 220, (scene, target)
        page.close()
    print('PASS: six scrolling scenes in both directions, restore, keyboard, hash history and short laptops')


def check_comparison(browser):
    for width, height in ((320, 680), (840, 630), (1440, 920)):
        page = browser_page(browser, width, height)
        tour = page.locator('[data-setup-tour]')
        for layout in ['pair', 'stack', 'portrait', 'triple', 'split']:
            tour.locator('select').select_option(layout)
            for _ in range(2):
                tour.locator('.st-swap').press('Enter')
                for destination in ('game', 'work'):
                    tour.locator('.st-compare').press('Space')
                    settle(page)
                    assert tour.locator('.st-sample').evaluate("""(e, name) => {
                        const r = e.getBoundingClientRect();
                        const d = e.parentNode.querySelector('.st-' + name + ' i').getBoundingClientRect();
                        return Math.abs(r.x + r.width/2 - d.x - d.width/2) < 2 &&
                            Math.abs(r.y + r.height/2 - d.y - d.height/2) < 2 &&
                            r.width <= d.width && r.height <= d.height && !e.getAnimations().length;
                    }""", destination), (width, layout, destination)
        page.locator('#start-in-wow').evaluate("e => e.scrollIntoView({behavior:'instant'})")
        settle(page)
        assert tour.get_attribute('data-view') == ('guide' if width == 1440 else 'desk')
        page.close()
    print('PASS: before and after on five layouts, both sides, no motion and mobile manual controls')


def check_fallback(browser):
    for width in (320, 1280):
        page = browser_page(browser, width, scripts=False)
        assert page.locator('.desk-frame img').evaluate('e => e.naturalWidth === 0')
        assert page.locator('.first-look h1').inner_text().replace('\n', ' ') == PHRASE
        assert page.locator('.quick-downloads a').count() == 2
        assert page.locator('[data-setup-tour]').is_hidden()
        assert page.locator('[data-photo][href]').count() == 6
        for link in page.locator('.setup-copy summary').all():
            link.click()
        copy = page.locator('.setup-copy').inner_text()
        for label in ('Complete ZIP', 'Updating a manual ZIP', 'Interface/AddOns/Offhand', 'FancyZones',
                      'Linux Companion', '/offhand guide', 'Window is positioned', 'Restore Window'):
            assert label in copy, (width, label)
        assert page.evaluate('document.documentElement.scrollWidth <= innerWidth + 1'), width
        page.close()
    print('PASS: blocked images and scripts, new installs, manual ZIP upgrades, alternatives and recovery')


def check_delayed_scripts(browser):
    page = browser.new_page(viewport=dict(width=390, height=844), reduced_motion='reduce')
    pending = []
    page.on('pageerror', lambda exc: errors.append(exc))
    page.route('https://**/*', lambda route: route.abort())
    page.route('http://offhand.test/**', serve_file)
    page.route(re.compile(r'\.js(?:\?|$)'), lambda route: pending.append(route))
    page.goto(MOCK, wait_until='commit')
    page.wait_for_selector('.version-line')
    assert pending and page.locator('[data-setup-tour]').is_hidden()
    assert page.get_by_role('heading', level=1, name=PHRASE).is_visible()
    assert page.get_by_role('link', name='Get the addon', exact=True).is_visible()
    page.locator('.first-look [href="#start-in-wow"]').click()
    visible = """() => {
        const y = document.getElementById('start-in-wow').getBoundingClientRect().y;
        return y > 55 && y < 165;
    }"""
    page.wait_for_function(visible)
    for route in pending:
        serve_file(route)
    page.wait_for_load_state()
    page.wait_for_selector('[data-setup-tour] select')
    page.wait_for_function(visible)
    assert page.url.endswith('#start-in-wow')
    page.close()
    print('PASS: heading, download and installed-user shortcut before deferred scripts load')


def check_demo(browser):
    page = browser_page(browser, 1280)
    assert not page.locator('video').count()
    page.locator('.film-link').click()
    page.wait_for_url('**/demonstration.html#in-game-footage')
    video = page.locator('#gameplay-recording')
    assert video.evaluate("e => e.paused && e.preload === 'none' && !e.autoplay")
    page.locator('#gameplay-watch').click()
    page.wait_for_function("document.querySelector('video').currentTime > 0")
    assert video.evaluate('e => { e.pause(); return Math.abs(e.duration - 30) < 0.2; }')
    page.locator('#layout-explorer summary').click()
    buttons = page.locator('#layouts button')
    assert buttons.count() == 11
    for button in buttons.all():
        button.press('Enter')
        assert button.get_attribute('aria-pressed') == 'true'
    page.locator('#next-steps a').click()
    page.wait_for_url('**/index.html#setup')
    page.locator('#install-addon [href="#placement-method"]').click()
    page.wait_for_selector('#placement-method[open]')
    page.close()
    print('PASS: on-demand 30-second recording, eleven demo selections and return to setup')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--browser', choices=['chromium', 'firefox', 'webkit'], default='chromium')
    args = parser.parse_args()
    errors = []
    with sync_playwright() as engine:
        browser = getattr(engine, args.browser).launch()
        check_delayed_scripts(browser)
        check_gallery(browser)
        check_route(browser)
        check_comparison(browser)
        check_fallback(browser)
        check_demo(browser)
        browser.close()
    assert not errors, errors
