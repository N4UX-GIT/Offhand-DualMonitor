// Keep the destination visible when a menu link jumps within the current page,
// and auto-expand any collapsed <details> ancestor when a hash points inside it.
const siteMenu = document.querySelector('.site-menu');

// The desk's optional reference viewer already supplies navigation and Close.
if (window.parent !== window && window.name === 'offhand-desk-reference') {
    document.body.classList.add('desk-reference');
    for (const node of document.querySelectorAll('.navbar, footer, nav[aria-label="Breadcrumb"]')) {
        node.style.display = 'none';
    }
    for (const link of document.querySelectorAll('a[href^="https://"]')) {
        link.target = '_blank';
        link.relList.add('noopener');
    }
}

function openDetailsForHash(hashId) {
    if (!hashId || typeof document.getElementById !== 'function') return;
    let id;
    try {
        id = decodeURIComponent(hashId);
    } catch {
        // A truncated escape in a shared URL should behave like an unknown anchor.
        return;
    }
    const target = document.getElementById(id);
    if (!target) return;
    let openedAny = false;
    let cursor = target;
    while (cursor && cursor !== document.body) {
        if (cursor.tagName === 'DETAILS' && !cursor.open) {
            cursor.open = true;
            openedAny = true;
        }
        cursor = cursor.parentElement;
    }
    if (openedAny && typeof requestAnimationFrame === 'function') {
        requestAnimationFrame(() => target.scrollIntoView({ block: 'start' }));
    }
}

window.addEventListener('DOMContentLoaded', () => {
    if (typeof location !== 'undefined' && location.hash && location.hash.length > 1) {
        openDetailsForHash(location.hash.slice(1));
    }
});

window.addEventListener('hashchange', () => {
    if (typeof location !== 'undefined' && location.hash && location.hash.length > 1) {
        openDetailsForHash(location.hash.slice(1));
    }
});

window.addEventListener('click', event => {
    const link = event && event.target && event.target.closest ? event.target.closest('a[href*="#"]') : null;
    if (link && typeof location !== 'undefined') {
        try {
            const url = new URL(link.getAttribute('href'), location.href);
            if (url.origin === location.origin && url.pathname === location.pathname && url.hash.length > 1) {
                openDetailsForHash(url.hash.slice(1));
            }
        } catch {
            // Ignore malformed links.
        }
    }
    if (siteMenu && siteMenu.open && (!siteMenu.contains(event.target) || (event.target && event.target.closest && event.target.closest('a')))) {
        siteMenu.open = false;
    }
});

window.addEventListener('keydown', event => {
    if (siteMenu && event.key === 'Escape' && siteMenu.open) {
        siteMenu.open = false;
        const summary = siteMenu.querySelector('summary');
        if (summary) summary.focus();
    }
});
