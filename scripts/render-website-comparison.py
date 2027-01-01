"""Capture the static comparison and gallery for the Markdown listing fallback.

Run with the same Playwright + Chromium environment as tests/website-setup-tour.py.
No network requests, image processing or publishing.
"""
from pathlib import Path
from playwright.sync_api import sync_playwright

SITE = Path(__file__).resolve().parents[1] / 'Website'
OUTPUT = SITE / 'assets/offhand-map-comparison.png'
GALLERY = SITE / 'assets/offhand-player-setups.jpg'

with sync_playwright() as engine:
    browser = engine.chromium.launch()
    page = browser.new_page(viewport={'width': 1200, 'height': 720}, reduced_motion='reduce')
    page.route('https://**/*', lambda route: route.abort())
    page.goto((SITE / 'companion.html').as_uri())
    page.add_style_tag(content="""
        .map-route .st-art { width: 538px; font: 600 25px/1.6 "Segoe UI", sans-serif; }
        .map-route .st-art i { border-width: 3px; border-radius: 7px; }
        #comparison {
            --st-gold: #ebc473;
            --st-teal: #52c9c7;
            background: #10151b;
            display: grid; grid-template-columns: 1fr 1fr;
            width: 1200px; text-align: center; color: #ebc473;
            border: 2px solid #594b37;
        }
        #comparison section { padding: 20px 0 14px; }
        #comparison .st-before { --st-teal: #a8b4bc; }
        #comparison section + section { border-left: 2px solid #39424a; }
        #comparison h2 { font: 700 40px/1.25 Georgia, serif; margin: 0 0 16px; color: #f5d492; }
        #comparison section:first-child h2 { color: #e3e5e6; }
        #comparison .st-art { margin: auto; width: 538px; }
    """)
    page.evaluate("""async () => {
        const artwork = new Image();
        artwork.src = 'assets/setup-tour.png';
        await artwork.decode();
        const tour = document.querySelector('[data-setup-tour]');
        const compare = tour.querySelector('.st-compare');
        const out = document.createElement('div');
        out.className = 'map-route';
        out.id = 'comparison';
        for (const heading of ['Before', 'With Offhand']) {
            compare.click();
            const scene = document.createElement('section');
            scene.dataset.view = tour.dataset.view;
            scene.className = tour.className;
            const title = document.createElement('h2');
            title.textContent = heading;
            scene.append(title, tour.querySelector('.st-art').cloneNode(true));
            if (scene.classList.contains('st-before')) {
                scene.querySelector('.st-game span').textContent = 'Game';
                scene.querySelector('.st-work span').textContent = 'Unused';
            }
            out.append(scene);
        }
        document.body.prepend(out);
        // The source guide is narrower than these export cards. Measure the
        // cloned screen in each card so the map never lands on the seam.
        for (const scene of out.children) {
            const art = scene.querySelector('.st-art');
            const box = art.getBoundingClientRect();
            const target = scene.querySelector(scene.classList.contains('st-before') ?
                '.st-game i' : '.st-work i').getBoundingClientRect();
            Object.assign(art.querySelector('.st-sample').style, {
                left: (target.x - box.x + target.width / 2) + 'px',
                top: (target.y - box.y + target.height / 2) + 'px',
                width: (target.width * .85) + 'px',
                transform: 'translate(-50%, -50%)'
            });
        }
    }""")
    page.locator('#comparison').screenshot(path=str(OUTPUT))
    page.goto((SITE / 'index.html').as_uri())
    # Show the complete player submissions at their original proportions.
    # Take the credits from the website so the two surfaces stay in sync.
    page.add_style_tag(content="""
        #desks {
            width: max-content; display: flex; gap: 20px; text-align: center;
            padding: 20px 20px 12px; background: #10151b;
            border: 2px solid #594b37; color: #f5d492;
            font: 700 34px/1.25 Georgia, serif;
        }
        #desks img { display: block; width: auto; height: 284px; margin-bottom: 10px; }
    """)
    page.evaluate("""async () => {
        const gallery = document.createElement('div');
        gallery.id = 'desks';
        for (const link of document.querySelectorAll('.photos a[data-credit]:not(:first-child)')) {
            const image = link.querySelector('img').cloneNode();
            const card = document.createElement('div');
            card.append(image, link.querySelector('span').textContent);
            gallery.append(card);
            await image.decode();
        }
        document.body.replaceChildren(gallery);
    }""")
    page.locator('#desks').screenshot(path=str(GALLERY), quality=90)
    browser.close()
print(GALLERY)
print(OUTPUT)
