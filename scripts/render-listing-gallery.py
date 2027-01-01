"""Capture the four CurseForge preview cards with Playwright and Chromium.

The listing editor and public renderer handle CSS sizing differently. Give
each link the same intrinsic shape and keep the original media on the desk.
"""
from pathlib import Path

from playwright.sync_api import sync_playwright


ASSETS = Path(__file__).resolve().parents[1] / 'Website/assets'
SOURCES = {
    'spada': 'offhand-setup-spada.webp',
    'lodenk': 'offhand-mixed-monitors-stacked.webp',
    'kaylani': 'offhand-setup-kaylani.webp',
    'demo': 'offhand-in-game-demo-poster.jpg',
}


def main():
    with sync_playwright() as engine:
        browser = engine.chromium.launch()
        page = browser.new_page(viewport={'width': 640, 'height': 480})
        # Keep the page local so the exported cards always match this checkout.
        page.route('**/*', lambda route: route.abort())
        for name, source in SOURCES.items():
            url = f'https://listing.test/{source}'
            page.route(url, lambda route: route.fulfill(path=ASSETS / source), times=1)
            page.set_content(f"""
                <!doctype html><style>
                    body {{ margin:0; background:#0b0c10 }}
                    figure {{ margin:0; height:100vh; display:flex; align-items:center; overflow:hidden }}
                    img {{ width:100%; height:100%; object-fit:contain; min-height:0 }}
                    /* Frame the two stacked screens between the dark desk margins. */
                    .spada img {{ height:133%; }}
                </style>
                <figure class="{name}"><img src="{url}" alt=""></figure>
            """)
            page.locator('img').evaluate('image => image.decode()')
            page.locator('figure').screenshot(path=ASSETS / 'listing' / f'gallery-{name}.jpg', quality=90)
        browser.close()


if __name__ == '__main__':
    main()
