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
PHRASE = 'Equip Your Offhand. Dual-Wield Your Monitors.'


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
    page.set_default_timeout(5500)
    page.route('https://**/*', lambda route: route.abort())
    page.on('pageerror', lambda exc: errors.append(exc))
    if not scripts:
        page.route('http://offhand.test/**', serve_file)
        page.route('**/assets/*', lambda route: route.abort())
    page.goto(HOME if scripts else MOCK, wait_until='domcontentloaded')
    return page


def check_gallery(browser):
    for width in (320, 390, 768, 1024, 1440):
        page = browser_page(browser, width)
        assert page.locator('h1').text_content() == PHRASE
        assert page.locator('#demo .slot-icon').is_visible()
        assert page.locator('#demo.active #player-setups').is_visible()
        notice = page.locator('#player-setups .beta-notice')
        assert notice.is_visible() and notice.locator('a').get_attribute('href') == 'support.html#community'
        photos_box = page.locator('#player-setups .photos').bounding_box()
        assert notice.bounding_box()['y'] >= photos_box['y'] + photos_box['height']
        assert notice.evaluate('el => el.scrollWidth <= el.clientWidth + 1')
        # Pinned chapters share a viewport. In flowing layouts the photos follow the preview.
        if page.locator('html.immersive').count():
            assert page.locator('#player-setups').bounding_box()['y'] < page.viewport_size['height']
        else:
            assert page.locator('#player-setups').bounding_box()['y'] < page.locator('#install-addon').bounding_box()['y']
        for name in ('Spada','Lodenk','Kaylani'):
            assert page.locator('#player-setups').get_by_text(name, exact=True).is_visible()
        photos = page.locator('[data-credit]')
        assert photos.count() == 6
        photos.first.click()
        for index in range(6):
            dialog = page.locator('#photo')
            assert not dialog.locator('a').count()
            assert dialog.locator('img').get_attribute('src') == photos.nth(index).get_attribute('data-picture')
            assert dialog.evaluate('e => e.scrollWidth <= e.clientWidth + 1')
            if index == 4:
                assert 'Black space' in dialog.locator('figcaption').inner_text()
            page.keyboard.press('ArrowRight')
        page.keyboard.press('Escape')
        page.wait_for_selector('#drawer', state='hidden')
        page.close()
    print('PASS: first-screen icon, six keyboard-accessible photos, fit and credits')


def check_route(browser):
    for width, height in ((980, 710), (1024, 768), (1366, 768), (1440, 900)):
        page = browser_page(browser, width, height)
        page.locator('.skip').press('Enter')
        for chapter in ('install-addon', 'start-in-wow', 'span-preview', 'first-map', 'play'):
            page.wait_for_selector('#' + chapter + '.active', state='attached')
            assert page.url.endswith('#' + chapter)
            if chapter != 'play':
                page.locator('#' + chapter + ' .gold').first.press('Enter')
        page.close()
    print('PASS: keyboard setup path through first map and Play')


def check_comparison(browser):
    page = browser_page(browser, 1440)
    for width, height in ((320, 680), (840, 630), (1440, 920)):
        page.set_viewport_size(dict(width=width, height=height))
        for choice in ('portrait','stack','pair','wide','triple'):
            page.locator('#layout').select_option(choice)
            for _ in range(2):
                page.locator('#compare').click()
                assert page.locator('#compare').inner_text() == 'Show Offhand'
                assert page.locator('.transfer').is_hidden()
                page.locator('#compare').click()
                page.locator('#swap').click()
    page.close()
    print('PASS: five arrangements in both orientations at three sizes with reduced motion')


def check_fallback(browser):
    for width in (320, 1280):
        page = browser_page(browser, width, scripts=False)
        assert page.locator('.photos img').first.evaluate('e => e.naturalWidth === 0')
        assert page.get_by_role('heading', level=1, name=PHRASE).is_visible()
        assert page.locator('#demo [href="#install-addon"]').is_visible()
        assert page.locator('#install-addon a[href="manual-spanning.html"]:visible').count()
        assert '/offhand guide' in page.locator('body').inner_text()
        page.locator('#demo .gold').click()
        page.wait_for_url('**/index.html#install-addon')
        assert page.evaluate('document.documentElement.scrollWidth') <= width + 1
        page.close()
    print('PASS: install and manual setup without scripts or artwork')


def check_desk_bookmarks(browser):
    page = browser_page(browser, 1280)
    for suffix, step in [('setup', 'install-addon'), ('desk/play/linux/wide/swapped', 'play')]:
        page.goto((SITE / 'desk/index.html').as_uri() + '?ref=bookmark#' + suffix)
        page.wait_for_selector('#' + step + '.active', state='attached')
        assert page.url.startswith(HOME + '?ref=bookmark#')
        if step == 'play':
            assert page.locator('#method').input_value() == 'linux'
            assert page.locator('#layout').input_value() == 'wide'
            assert page.locator('#swap').get_attribute('aria-pressed') == 'true'
    for section in ('faq','client-versions'):
        page.goto(HOME + '#' + section)
        nested = page.frame_locator('#reference iframe')
        nested.locator('#' + section).wait_for(state='visible')
        assert page.locator('#reference iframe').get_attribute('src').endswith('support.html#' + section)
        page.keyboard.press('Escape')
    page.close()
    print('PASS: old desk bookmarks, query parameters, saved setup codes and help links')


def check_listing_gallery(browser):
    listing = (ROOT / 'docs/CURSEFORGE_DESCRIPTION.html').read_text(encoding='utf8')
    # The editor and public page sanitize CSS differently. Each linked card
    # must keep its proportions even when the browser uses the intrinsic ratio.
    listing = listing.replace('https://www.offhandwow.com/', 'http://offhand.test/')
    page = browser.new_page(java_script_enabled=False)
    page.route('**/*', lambda route: route.abort())
    page.route('http://offhand.test/**', serve_file)
    page.set_content('<style>body{margin:0}img{max-width:100%;height:auto}</style>' + listing)
    cards = page.locator('a').filter(has_text=re.compile('Spada|Lodenk|Kaylani|Watch in game'))
    assert cards.count() == 4
    for width, columns in ((804, 4), (620, 4), (560, 2), (358, 2), (288, 2)):
        # The description includes a 16px gutter on either side.
        page.set_viewport_size(dict(width=width + 32, height=900))
        boxes = cards.evaluate_all("""links => links.map(link => {
            const image = link.querySelector('img');
            const box = image.getBoundingClientRect();
            return [image.naturalWidth / image.naturalHeight, box.width, box.height,
                    link.querySelector('span span').getBoundingClientRect().top];
        })""")
        assert all(ratio == 4/3 and abs(w * .75 - h) < 1 for ratio, w, h, _ in boxes), boxes
        assert max(b[1] for b in boxes) - min(b[1] for b in boxes) < 1
        for start in range(0, 4, columns):
            assert all(abs(b[3] - boxes[start][3]) < 1 for b in boxes[start:start+columns]), (width, boxes)
        if columns == 2:
            assert boxes[2][3] > boxes[0][3]
    page.close()
    print('PASS: four equal CurseForge frames and aligned captions at five listing widths')


def check_hosted_desk(browser):
    # Match the static host's catch-all and DENY header without external requests.
    origin = 'https://offhand.test/'
    def serve_hosted(route):
        path = (SITE / urlparse(route.request.url).path.lstrip('/')).resolve()
        assert path == SITE or SITE in path.parents
        if not path.is_file():
            path = SITE / 'index.html'
        route.fulfill(path=path, headers={'X-Frame-Options': 'DENY'})

    page = browser.new_page(viewport=dict(width=1280, height=800), reduced_motion='reduce')
    page.set_default_timeout(6500)
    page.on('pageerror', lambda exc: errors.append(exc))
    page.route('**/*', lambda route: route.abort())
    page.route(origin + '**', serve_hosted)
    # Exercise direct entry from the listing. Following a link from the desk
    # alone can mask a route that only works when rewritten by its caller.
    listing = (ROOT / 'docs/CURSEFORGE_DESCRIPTION.html').read_text(encoding='utf8')
    paths = set(re.findall(r'href="https://www\.offhandwow\.com/([^"]*)"', listing))
    assert {'demonstration.html#layout-tour', 'demonstration.html#in-game-footage'} <= paths
    setups = {'#setup-spada', '#setup-lodenk', '#setup-kaylani'}
    assert setups <= paths
    entries = sorted(path for path in paths if not path.startswith('assets/'))
    for path in entries + ['demonstration.html', 'demonstration.html?desk-tour=1', 'demonstration.html#illustrated-layouts', 'support-windowed.html']:
        page.goto(origin + path, wait_until='commit')
        url = urlparse(path)
        if path in setups:
            page.wait_for_selector('#photo img')
            source = page.locator(path)
            credit = source.get_attribute('data-credit')
            assert credit.lower().startswith(path.removeprefix('#setup-'))
            assert page.locator('#photo figcaption').inner_text() == credit
            assert page.locator('#photo img').get_attribute('src') == source.get_attribute('data-picture')
            page.keyboard.press('ArrowRight')
            assert page.locator('#photo figcaption').inner_text() != credit
            page.locator('#prev-photo').click()
            assert page.locator('#photo figcaption').inner_text() == credit
            page.keyboard.press('Escape')
            page.wait_for_selector('#drawer', state='hidden')
            page.wait_for_url(origin + '#demo')
        elif url.fragment == 'in-game-footage':
            page.wait_for_selector('#movie video')
            assert page.locator('#gameplay-watch').is_visible()
            page.keyboard.press('Escape')
            page.wait_for_url(origin + 'index.html#demo')
            assert page.locator('#demo.active .slot-icon').is_visible()
        elif url.path == 'demonstration.html':
            page.wait_for_selector('body.standalone-tour .tour-nav')
            page.locator('#layouts button').nth(10).wait_for(state='attached')
            assert page.locator('#layouts button').count() == 11
            assert page.locator('#stage').is_visible() and page.locator('video').count() == 0
            page.locator('.tour-nav [href$="#demo"]').click()
            page.wait_for_selector('#demo.active .slot-icon')
        else:
            page.wait_for_selector('.top nav')
            assert page.locator('.top nav a').count() == 6, path
            if url.fragment:
                page.locator('#' + url.fragment).wait_for(state='visible')
            if url.path:
                page.locator('.top nav [href="index.html#demo"]').click()
                page.wait_for_selector('#demo.active .slot-icon')
        assert page.locator('.navbar, .nav-primary, .site-menu-panel').count() == 0
    print(f'PASS: {len(entries)} distinct published website links and legacy entries with framing denied')
    # A queued close from Try this arrangement must leave the next photo link intact.
    page.goto(origin + '#setup-spada')
    page.wait_for_selector('#photo img')
    page.evaluate("""() => {
        document.getElementById('try-arrangement').click();
        location.hash = '#setup-lodenk';
    }""")
    page.locator('#photo figcaption').filter(has_text='Lodenk').wait_for()
    page.keyboard.press('Escape')
    page.wait_for_url(origin + '#demo')
    # Both photo and video links should leave the top of the desk visible on close.
    for w, h in ((320, 568), (568, 320)):
        page.set_viewport_size(dict(width=w, height=h))
        page.goto(origin + '#setup-spada', wait_until='commit')
        page.wait_for_selector('#photo img')
        page.wait_for_load_state()
        page.locator('button.close').click()
        page.wait_for_url(origin + '#demo')
        assert page.locator('#demo h1').bounding_box()['y'] >= page.locator('.top').bounding_box()['height']
        page.goto(origin + 'demonstration.html#in-game-footage', wait_until='commit')
        page.wait_for_selector('#movie video')
        page.wait_for_load_state()
        page.locator('button.close').click()
        page.wait_for_url(origin + 'index.html#demo')
        assert page.locator('#demo h1').bounding_box()['y'] >= page.locator('.top').bounding_box()['height']
    page.set_viewport_size(dict(width=1280, height=800))
    page.goto(origin + 'classic/?ref=test#demo', wait_until='commit')
    page.wait_for_url(origin + '?ref=test#demo')
    page.locator('#layout').select_option('triple')
    page.locator('#demo [data-tour]').click()
    page.wait_for_selector('body.standalone-tour')
    assert page.locator('#layouts button').count() == 11
    assert page.locator('.navbar').is_hidden()
    for width, height in ((1280,800), (390,844), (844,390)):
        page.set_viewport_size(dict(width=width, height=height))
        assert page.locator('.tour-nav').is_visible()
        assert page.locator('#layout-tour').bounding_box()['y'] > 0
        assert page.evaluate('document.documentElement.scrollWidth') <= width + 1
        assert page.locator('#layout-description').bounding_box()['y'] < height
    page.locator('#layout-explorer summary').click()
    four = page.locator('#layouts button').filter(has_text='Four monitors')
    four.click()
    assert four.get_attribute('aria-pressed') == 'true'
    assert page.locator('#layout-title').inner_text() == 'One Game. Up to Four Monitors.'
    page.locator('.tour-nav [href$="#demo"]').click()
    page.wait_for_selector('html.ready')
    assert page.locator('#layout').input_value() == 'triple'
    page.set_viewport_size(dict(width=1280, height=800))
    page.locator('#demo [data-tour]').click()
    page.locator('.tour-nav [href$="#install-addon"]').click()
    page.wait_for_selector('#install-addon.active', state='attached')
    for section in ('faq', 'client-versions'):
        page.goto(origin + '#' + section, wait_until='commit')
        page.wait_for_url(origin + 'support.html#' + section)
        assert page.locator('#' + section).is_visible()
    page.goto(origin)
    page.locator('.site-menu summary').click()
    page.locator('.site-menu [data-open="studio"]').click()
    page.wait_for_url(origin + 'background-studio.html')
    assert page.locator('#tab-image').is_visible()
    page.close()
    print('PASS: hosted desk, tour, restored selection, setup, support and Studio with framing denied')


def check_delayed_scripts(browser):
    page = browser.new_page(viewport=dict(width=390, height=844), reduced_motion='reduce')
    pending = []
    page.on('pageerror', lambda exc: errors.append(exc))
    page.set_default_timeout(5500)
    page.route('https://**/*', lambda route: route.abort())
    page.route('http://offhand.test/**', serve_file)
    page.route(re.compile(r'\.js(?:\?|$)'), lambda route: pending.append(route))
    page.goto(MOCK, wait_until='commit')
    page.wait_for_selector('.build-notice')
    assert pending and page.locator('#layout').is_hidden()
    assert page.get_by_role('heading', level=1, name=PHRASE).is_visible()
    assert page.locator('#install-addon a[href*="curseforge.com"]').is_visible()
    page.locator('#demo [href="#start-in-wow"]').click()
    visible = """() => {
        const y = document.getElementById('start-in-wow').getBoundingClientRect().y;
        return y >= -1 && y < 165;
    }"""
    page.wait_for_function(visible)
    for route in pending:
        serve_file(route)
    page.wait_for_load_state()
    page.wait_for_selector('#start-in-wow.active', state='attached')
    page.wait_for_function(visible)
    assert page.url.endswith('#start-in-wow')
    page.close()
    print('PASS: heading, download and installed-user shortcut before deferred scripts load')


def check_demo(browser):
    page = browser_page(browser, 1280)
    assert not page.locator('video').get_attribute('src')
    page.goto((SITE / 'demonstration.html').as_uri() + '#in-game-footage')
    page.wait_for_url('**/index.html#in-game-footage')
    page.wait_for_selector('#movie video')
    video = page.locator('#gameplay-recording')
    assert video.evaluate("e => e.paused && e.preload === 'none' && !e.autoplay")
    page.locator('#gameplay-watch').click()
    page.wait_for_function("document.querySelector('video').currentTime > 0")
    assert video.evaluate('e => { e.pause(); return Math.abs(e.duration - 30) < 0.2; }')
    page.locator('button.close').click()
    page.wait_for_url('**/index.html#demo')
    assert page.locator('#demo.active .slot-icon').is_visible()
    assert not video.get_attribute('src')
    page.goto((SITE / 'demonstration.html').as_uri() + '#layout-tour')
    page.wait_for_selector('body.standalone-tour .tour-nav')
    buttons = page.locator('#layouts button')
    assert buttons.count() == 11
    for button in buttons.all():
        page.locator('#layout-explorer summary').click()
        button.press('Enter')
        assert button.get_attribute('aria-pressed') == 'true'
        if button.inner_text() in ('Three monitors', 'Four monitors'):
            for label in ['OFFHAND 1','OFFHAND 2','MAINHAND','MAP','BAGS']:
                page.locator('#scene').get_by_text(label, exact=True).first.wait_for()
            if button.inner_text() == 'Four monitors':
                page.locator('#scene').get_by_text('OFFHAND 3', exact=True).first.wait_for()
                page.locator('#scene').get_by_text('CHAT', exact=True).first.wait_for()
    page.locator('.tour-nav #next-steps').click()
    page.wait_for_url('**/index.html#install-addon')
    page.locator('#install-addon [data-open="options"]').click()
    page.wait_for_selector('#options')
    page.close()
    print('PASS: on-demand 30-second recording, eleven demo selections and return to setup')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--browser', choices=['chromium', 'firefox', 'webkit'], default='chromium')
    args = parser.parse_args()
    errors = []
    with sync_playwright() as engine:
        browser = getattr(engine, args.browser).launch()
        check_listing_gallery(browser)
        check_hosted_desk(browser)
        check_desk_bookmarks(browser)
        check_delayed_scripts(browser)
        check_gallery(browser)
        check_route(browser)
        check_comparison(browser)
        check_fallback(browser)
        check_demo(browser)
        browser.close()
    assert not errors, errors
