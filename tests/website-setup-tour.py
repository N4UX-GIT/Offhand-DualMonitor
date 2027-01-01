"""Local Chromium exercise for the optional setup example (requires Playwright)."""
from pathlib import Path
from playwright.sync_api import sync_playwright


def check_example(page, site, width, reduced):
    url = Path(__file__).resolve().parents[1] / 'Website' / (site + '.html')
    page.goto(url.as_uri(), wait_until='domcontentloaded')
    host = page.locator('[data-setup-tour]')
    assert host.count() == 1
    page.add_style_tag(content='html { scroll-behavior: auto !important }')
    def check(step):
        assert host.get_attribute('data-step') == str(step)
        assert page.evaluate('document.documentElement.scrollWidth') <= width + 1
        assert host.locator('.st-back').is_disabled() == (step == 0)
        assert host.locator('.st-next').is_visible()
        assert host.locator('.st-motion').is_visible() == (step == 3 and not reduced)
    check(0)
    assert page.evaluate("""async () => {
        const img = new Image();
        img.src = 'assets/setup-tour.png';
        await img.decode();
        return img.naturalWidth === 512 && img.naturalHeight === 256;
    }""")
    left = host.locator('.st-game').bounding_box()['x']
    host.locator('.st-swap').press('Space')
    assert host.locator('.st-game').bounding_box()['x'] > left
    assert 'right' in host.locator('[role=status]').inner_text().lower()
    for step in (1, 2, 3):
        host.locator('.st-next').press('Enter')
        check(step)
    assert (host.locator('.st-art b').evaluate('e => getComputedStyle(e).animationName') == 'none') == reduced
    if not reduced:
        assert host.locator('.st-art b').evaluate('e => getComputedStyle(e).animationIterationCount') == 'infinite'
        animation = host.locator('.st-art b')
        def playback():
            return animation.evaluate('e => getComputedStyle(e).animationPlayState')
        host.get_by_role('button', name='Pause animation').press('Space')
        assert playback() == 'paused'
        host.locator('.st-swap').press('Enter')
        host.locator('.st-back').press('Enter')
        check(2)
        host.locator('.st-next').press('Enter')
        assert playback() == 'paused'
        host.get_by_role('button', name='Resume animation').press('Enter')
        assert playback() == 'running'
        page.emulate_media(reduced_motion='reduce')
        assert not host.locator('.st-motion').is_visible()
        assert animation.evaluate('e => !e.getAnimations().length')
        page.emulate_media(reduced_motion='no-preference')
    assert host.locator('.st-next').inner_text().lower() == 'start over'
    host.locator('.st-back').click()
    check(2)
    host.locator('.st-next').click()
    host.locator('.st-next').click()
    check(0)
    host.locator('.st-next').press('Enter')
    host.locator('.st-back').press('Enter')
    assert host.locator('.st-next').evaluate('e => e === document.activeElement')
    chooser = host.get_by_role('combobox', name='Try a layout')
    for mode in ('stack', 'portrait', 'triple', 'split', 'pair'):
        chooser.select_option(mode)
        check(0)
        assert host.locator('.st-extra').is_visible() == (mode == 'triple')
        for step in (1, 2, 3):
            host.locator('.st-next').press('Enter')
            check(step)
        for _ in range(2):
            game = host.locator('.st-game i').bounding_box()
            work = host.locator('.st-work i').bounding_box()
            if mode == 'stack':
                assert abs(game['width'] - 2 * work['width']) < 2
                assert ('above' in host.locator('small').inner_text()) == (game['y'] < work['y'])
            else:
                assert ('left' in host.locator('small').inner_text()) == (game['x'] < work['x'])
                assert (work['height'] > work['width']) == (mode == 'portrait')
            art = host.locator('.st-art b')
            if reduced:
                assert not art.is_visible()
            else:
                for ms, target in ((0, game), (1250, work)):
                    art.evaluate('(e,t) => {const a=e.getAnimations()[0]; a.pause(); a.currentTime=t}', ms)
                    box = art.bounding_box()
                    for axis, size in (('x','width'), ('y','height')):
                        assert abs(box[axis]+box[size]/2-target[axis]-target[size]/2)<5, (mode,width,axis,target,box)
            host.locator('.st-swap').press('Space')
    assert page.url == url.as_uri()


def check_touch(browser, errors):
    root = Path(__file__).resolve().parents[1] / 'Website'
    for width, height, density in ((360, 740, 3), (844, 390, 2), (768, 1024, 2)):
        page = browser.new_page(viewport={'width': width, 'height': height},
                                is_mobile=True, has_touch=True, device_scale_factor=density,
                                reduced_motion='reduce')
        page.route('https://**/*', lambda route: route.abort())
        page.on('pageerror', lambda exc: errors.append(exc))
        for site in ('companion', 'in-game-setup'):
            page.goto((root / (site + '.html')).as_uri(), wait_until='domcontentloaded')
            page.add_style_tag(content='html { scroll-behavior: auto !important }')
            menu = page.locator('.site-menu')
            for opened in (True, False):
                menu.locator('summary').first.tap()
                assert menu.evaluate('e => e.open') == opened
            tour = page.locator('[data-setup-tour]')
            tour.locator('.st-swap').tap()
            assert 'right' in tour.locator('[role=status]').inner_text().lower()
            page.emulate_media(reduced_motion='no-preference')
            for step in (1, 2, 3, 0):
                tour.locator('.st-next').tap()
                assert tour.get_attribute('data-step') == str(step)
                if step == 3:
                    tour.get_by_role('button', name='Pause animation').tap()
                    assert tour.locator('.st-art b').evaluate('e => getComputedStyle(e).animationPlayState') == 'paused'
                    tour.get_by_role('button', name='Resume animation').tap()
                if step == 0:
                    page.emulate_media(reduced_motion='reduce')
                assert page.evaluate('document.documentElement.scrollWidth') <= width + 1
        page.goto((root / 'index.html').as_uri() + '#placement-method')
        page.locator('#method').select_option('manual')
        page.locator('nav [href="#span-preview"]').tap()
        page.locator('#manual-details').tap()
        page.wait_for_selector('#reference iframe[src$="manual-spanning.html#manual"]', timeout=5000)
        page.close()
    print('PASS: 6 emulated touch tours and 3 manual setup links')


def check_alternatives(browser, errors):
    root = Path(__file__).resolve().parents[1] / 'Website'
    for scripts in (False, True):
        page = browser.new_page(viewport={'width': 320, 'height': 640}, forced_colors='active',
                                reduced_motion='no-preference', java_script_enabled=scripts)
        page.route('https://**/*', lambda route: route.abort())
        page.on('pageerror', lambda exc: errors.append(exc))
        for site in ('companion', 'in-game-setup'):
            page.goto((root / (site + '.html')).as_uri(), wait_until='domcontentloaded')
            text = page.locator('body').inner_text()
            for action in ('/offhand guide', 'Reload UI', 'Confirm & open map', 'Confirm & set up HUD'):
                assert action.lower() in text.lower(), (site, action)
            tour = page.locator('[data-setup-tour]')
            if not scripts:
                assert tour.locator('button').count() == 0
                continue
            page.add_style_tag(content='html { font-size: 200% !important; scroll-behavior: auto !important }')
            for _ in range(3):
                tour.locator('.st-next').press('Enter')
            assert tour.locator('.st-motion').is_hidden()
            assert tour.locator('.st-art b').evaluate('e => !e.getAnimations().length')
            assert tour.locator('.st-next').evaluate(
                'e => document.activeElement === e && getComputedStyle(e).outlineStyle !== "none"')
            assert tour.evaluate('e => e.scrollWidth <= e.clientWidth + 1'), site
        page.close()
    print('PASS: text-only setup and forced colors at 320px with enlarged text on both guide pages')


def check_navigation(browser, errors):
    root = Path(__file__).resolve().parents[1] / 'Website'
    page = browser.new_page(reduced_motion='reduce')
    page.route('https://**/*', lambda route: route.abort())
    page.on('pageerror', lambda exc: errors.append(exc))
    pages = sorted(root.glob('*.html'))
    widths = (320, 375, 768, 1024, 1440)
    for site in pages:
        page.goto(site.as_uri() + '#%zz', wait_until='domcontentloaded')
        for width in widths:
            page.set_viewport_size({'width': width, 'height': 780})
            assert page.evaluate('document.documentElement.scrollWidth') <= width + 1, (site, width)
        if site.name == 'demonstration.html':
            assert page.locator('.tour-nav').is_visible()
            assert page.locator('#layout-explorer summary').is_visible()
            continue
        menu = page.locator('.site-menu')
        toggle = menu.locator('summary').first
        toggle.press('Enter')
        assert menu.evaluate('e => e.open'), site
        page.keyboard.press('Escape')
        assert menu.evaluate('e => !e.open') and toggle.evaluate('e => e === document.activeElement'), site
    page.goto((root / 'index.html').as_uri() + '#%E0%A4', wait_until='domcontentloaded')
    page.evaluate("location.hash = 'placement%2Dmethod'")
    page.wait_for_selector('#method:focus', timeout=3000)
    page.close()
    print(f'PASS: {len(pages)-1} desk menus and the tour navigation, malformed and encoded links, {len(pages)*len(widths)} viewport checks')


if __name__ == '__main__':
    with sync_playwright() as engine:
        browser = engine.chromium.launch()
        errors = []
        for width, reduced in ((320, True), (390, False), (768, True), (1440, False)):
            page = browser.new_page(viewport={'width': width, 'height': 900},
                                    reduced_motion='reduce' if reduced else 'no-preference')
            page.route('https://**/*', lambda route: route.abort())
            page.on('pageerror', lambda exc: errors.append(exc))
            for site in ('companion', 'in-game-setup'):
                check_example(page, site, width, reduced)
            page.close()
        check_alternatives(browser, errors)
        check_navigation(browser, errors)
        check_touch(browser, errors)
        browser.close()
        assert not errors, errors
        print('PASS: 8 setup examples including keyboard, looping and reduced motion')
