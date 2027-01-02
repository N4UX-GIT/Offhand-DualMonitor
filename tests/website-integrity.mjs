import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, extname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../Website');
const pages = readdirSync(root).filter(name => name.endsWith('.html'));
const attributes = text => Object.fromEntries([...text.matchAll(/([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g)]
    .map(match => [match[1].toLowerCase(), match[2] ?? match[3]]));
const idsByPage = new Map();
for (const page of pages) {
    const html = readFileSync(resolve(root, page), 'utf8');
    const ids = [...html.matchAll(/\bid="([^"]+)"/g)].map(match => match[1]);
    assert.equal(new Set(ids).size, ids.length, `${page}: duplicate static IDs`);
    idsByPage.set(page, new Set(ids));
    assert.equal((html.match(/<h1\b/gi) || []).length, 1, `${page}: expected one H1`);
}
// Published URLs must reach the desk even if a visitor skipped the homepage.
const steps = ['demo', 'install-addon', 'start-in-wow', 'span-preview', 'first-map', 'play'];
for (const page of pages) {
    const html = readFileSync(resolve(root, page), 'utf8');
    assert.doesNotMatch(html, /class="(?:navbar|nav-primary|site-menu-panel)"/, page);
    if (page === 'demonstration.html') {
        assert.match(html, /class="demonstration-page desk-tour standalone-tour"/);
        assert.match(html, /class="tour-nav"[\s\S]*href="index.html#demo"/);
        continue;
    }
    assert.match(html, /href="desk\/navigation\.css\?v=\d+"/, page);
    const nav = html.match(/<nav aria-label="Setup progress">([\s\S]*?)<\/nav>/)?.[1] || '';
    const base = page === 'index.html' ? '#' : 'index.html#';
    assert.deepEqual([...nav.matchAll(/href="([^"]+)"/g)].map(m => m[1]), steps.map(step => base + step), page);
}
let checked = 0;
const home = readFileSync(resolve(root, 'index.html'), 'utf8');
// The Windows path and its alternatives must stay reachable independently.
const setup = home.slice(home.indexOf('id="install-addon"'));
const downloads = setup.slice(0, setup.indexOf('id="method"'));
for (const url of ['https://www.curseforge.com/wow/addons/offhand', 'https://apps.microsoft.com/detail/9PL4PW84Q90W'])
    assert.ok(downloads.includes('href="' + url + '"'), url);
assert.deepEqual([...home.matchAll(/<section id="([^"]+)" class="chapter"/g)].map(match => match[1]),
    ['demo', 'install-addon', 'start-in-wow', 'span-preview', 'first-map', 'play']);
assert.match(setup, /href="#start-in-wow"[\s\S]*id="start-in-wow"/);
for (const name of ['manual','zones','linux','mac','companion']) assert.ok(downloads.includes(`data-route-link="${name}"`) || setup.includes(`data-method="${name}"`), name);
assert.match(home, /<img src="desk\/icon-80.png" class="slot-icon"/);
assert.doesNotMatch(home, /One game[.] Up to four monitors[.]/i);
assert.match(home, /rel="canonical" href="https:\/\/www.offhandwow.com\/"/);
assert.doesNotMatch(home, /noindex|\/classic\//i);
assert.ok(!existsSync(resolve(root, 'classic')));
const redirect = readFileSync(resolve(root, 'desk/index.html'), 'utf8');
assert.match(redirect, /location.replace\(.+location.search \+ location.hash/);
assert.match(redirect, /name="robots" content="noindex"/);
const companion = readFileSync(resolve(root, 'companion.html'), 'utf8');
const guide = readFileSync(resolve(root, 'in-game-setup.html'), 'utf8');
for (const page of [setup, companion.slice(companion.indexOf('id="first-setup"')), guide.slice(guide.indexOf('id="guided-setup"'))]) {
    let previous = -1;
    const actions = ['/offhand guide', 'Use Companion', 'Span WoW Now', 'Reload UI', 'Confirm &amp; open map'];
    // The desk presents the HUD-first branch in the optional decisions drawer.
    actions.push(...(page === setup ? ['Confirm and use this layout', 'Confirm &amp; set up HUD'] :
        ['Confirm &amp; set up HUD', 'Confirm and use this layout']));
    for (const action of actions) {
        const at = page.indexOf(action, previous + 1);
        assert.ok(at > previous, 'Missing or out-of-order setup action ' + action);
        previous = at;
    }
}
for (const control of ['Swap screens', 'Check again', 'Restore Window', 'Start Companion tutorial'])
    assert.ok(companion.includes(control), control);
assert.ok(setup.includes('Open map on Offhand'));
assert.doesNotMatch(guide, /arrow in the top-right corner of a preview/);
for (const path of ['../README.md', '../docs/CURSEFORGE_DESCRIPTION.md', '../Companion/PORTABLE-README.txt']) {
    const copy = readFileSync(resolve(root, path), 'utf8').replace(/\s+/g, ' ');
    for (const action of ['Confirm & open map', 'Confirm & set up HUD', 'Confirm and use this layout'])
        assert.ok(copy.includes(action), path + ' missing ' + action);
}
const metadata = [...home.matchAll(/<meta\b([^>]+)>/gi)].map(match => attributes(match[1]));
const heroCopy = 'Keep World of Warcraft centered on your main display. Give your map, bags and chat their own space across up to three additional monitors.';
const previews = {
    'og:title': 'Offhand – World of Warcraft on up to four monitors',
    'og:description': heroCopy,
    'og:image': 'https://www.offhandwow.com/assets/offhand-banner.png',
    'og:url': 'https://www.offhandwow.com/',
};
for (const [property, expected] of Object.entries(previews)) {
    assert.deepEqual(metadata.filter(tag => tag.property === property).map(tag => tag.content),
        [expected], 'Homepage social preview: ' + property);
}
for (const page of pages) {
    const html = readFileSync(resolve(root, page), 'utf8');
    for (const match of html.matchAll(/<(a|img|script|link|source|video)\b([^>]*)>/gi)) {
        const tag = match[1].toLowerCase();
        const attrs = attributes(match[2]);
        if (tag === 'img') assert.ok('alt' in attrs, `${page}: image missing alt`);
        for (const key of ['href', 'src', 'poster']) {
            const ref = attrs[key];
            if (!ref || /^(?:[a-z][\w+.-]*:|\/\/)/i.test(ref)) continue;
            const url = new URL(ref.replaceAll('&amp;', '&'), `https://local.test/${page}`);
            const target = decodeURIComponent(url.pathname).replace(/^\//, '');
            const path = resolve(root, target);
            assert.ok(path.startsWith(root), `${page}: reference escapes website: ${ref}`);
            assert.ok(existsSync(path), `${page}: missing local target ${ref}`);
            if (url.hash && extname(target) === '.html') {
                assert.ok(idsByPage.get(target)?.has(decodeURIComponent(url.hash.slice(1))),
                    `${page}: missing fragment ${ref}`);
            }
            checked++;
        }
    }
}
console.log(`Website integrity: ${pages.length} pages, ${checked} local references checked; static IDs, H1s, and image alt attributes passed.`);

// The listing ships independently, so catch bad handoffs and missing art
// against the local site before either surface goes public.
const listing = readFileSync(resolve(root, '../docs/CURSEFORGE_DESCRIPTION.md'), 'utf8').replace(/\r\n/g, '\n');
// The website links to the published GitHub pair. Listing copy ships separately.
const manifest = readFileSync(resolve(root, '../Offhand.toc'), 'utf8');
const candidate = readFileSync(resolve(root, '../Companion/Source/Program.cs'), 'utf8');
const addonVersion = manifest.match(/^## Version: (\S+)/m)[1];
const addonBeta = manifest.match(/^## X-Offhand-Addon-Release: beta\.(\d+)/m)[1];
const publicBuild = manifest.match(/^## X-Offhand-Companion-Version: (\S+)/m)[1]
    + '-' + manifest.match(/^## X-Offhand-Companion-Release: (\S+)/m)[1];
const [, appVersion, appBeta] = candidate.match(/BaseVersion = "([\d.]+)-beta\.(\d+)"/);
assert.ok(candidate.includes('AssemblyInformationalVersion("' + appVersion + '-beta.' + appBeta + '")'));
assert.equal(publicBuild, appVersion + '-beta.' + appBeta);
assert.ok(home.includes('/releases/tag/v' + addonVersion + '-beta.' + addonBeta));
for (const source of [home, listing, readFileSync(resolve(root, 'companion.html'), 'utf8')]) {
    assert.ok(source.includes(addonVersion + ' Beta ' + addonBeta));
    assert.ok(source.includes('Windows Companion ' + appVersion + ' Beta ' + appBeta));
    if (source === listing) {
        assert.doesNotMatch(source, /next release.*pending/i);
    } else {
        assert.match(source, /Available on GitHub/);
        assert.doesNotMatch(source, /Downloads (?:are )?pending|Next release|will work once/i);
        assert.ok(source.includes('/releases/tag/v' + addonVersion + '-beta.' + addonBeta));
        assert.ok(source.includes('/download/v' + publicBuild + '/Offhand-Companion-v' + publicBuild + '.zip'));
    }
}
for (const asset of home.matchAll(/(?:data-src|data-poster|srcset)="([^" ]+)/g)) {
    assert.ok(existsSync(resolve(root, asset[1])), asset[1]);
}
// Capture dimensions are used before lazy media arrives. Keep the cropped
// files, their intrinsic sizes and both desk sources in sync.
const capturePattern = /^offhand-(?:companion-b11|(?:guide|wizard|settings)-b56)-.+\.(png|jpg)$/;
const captures = new Set(readdirSync(resolve(root, 'assets')).filter(name => capturePattern.test(name)));
const captureRefs = new Set();
for (const page of [...pages, 'desk/index.html', 'desk/desk.js']) {
    const source = readFileSync(resolve(root, page), 'utf8');
    for (const match of source.matchAll(/<(?:img|image)\b[^>]*>/g)) {
        const image = attributes(match[0]);
        const path = image.src || image['data-src'] || image.href || '';
        const file = path.split('/').pop();
        if (/^offhand-(guide|wizard|settings)-.*\.(png|jpg)$/.test(file)) {
            assert.ok(capturePattern.test(file), page + ' older addon example ' + file);
        }
        if (!capturePattern.test(file)) continue;
        assert.ok(captures.has(file), page + ' missing capture ' + file);
        captureRefs.add(file);
        const addon = file.includes('-b56-');
        if (addon || image.width || image.height) {
            assert.ok(+image.width > 0 && +image.height > 0, file);
            if (file.endsWith('.png')) {
                const png = readFileSync(resolve(root, 'assets', file));
                assert.equal(Number(image.width), png.readUInt32BE(16), file);
                assert.equal(Number(image.height), png.readUInt32BE(20), file);
            }
        }
        if (page !== 'index.html' && !page.startsWith('desk/') && match[0].startsWith('<img ')) assert.ok(image.alt?.trim(), file);
        if (!addon) continue;
        if (page === 'index.html') assert.ok(image['data-caption']?.trim(), file);
        if (['index.html', 'in-game-setup.html', 'manual-spanning.html'].includes(page)) {
            const link = source.slice(0, match.index).match(/<a\b[^>]*>\s*$/);
            assert.equal(attributes(link?.[0] || '').href, path, page + ' full-size image ' + file);
        }
    }
}
for (const version of ['companion-b11', 'guide-b56', 'wizard-b56', 'settings-b56']) {
    assert.ok([...captures].some(name => name.startsWith('offhand-' + version + '-')), version);
}
assert.deepEqual(captureRefs, captures);
console.log('Companion and addon captures verified', captures.size);
const identity = 'Equip Your Offhand. Dual-Wield Your Monitors.';
for (const file of ['index.html', 'demonstration.js', '../docs/CURSEFORGE_DESCRIPTION.html', '../README.md']) {
    const text = readFileSync(resolve(root, file), 'utf8');
    assert.ok(text.includes('Dual-Wield Your Monitors'), file);
    assert.doesNotMatch(text, /dual\s+wield your monitors/i, file);
}
assert.ok(home.match(/<h1\b[^>]*>([\s\S]+?)<\/h1>/)?.[1].replace(/<[^>]+>/g, '') === identity);
assert.ok(listing.startsWith('## ' + identity + '\n\n' + heroCopy));
const lead = listing.split('**Public beta.**')[0];
assert.equal((lead.match(/^\d+\. /gm) ?? []).length, 3);
for (const item of ['Spada', 'Lodenk', 'Kaylani', 'offhand-irl.jpg', 'offhand-screenshot.jpg']) {
    assert.ok(home.indexOf(item) >= 0 && home.indexOf(item) < home.indexOf('id="install-addon"'), item);
    assert.ok(lead.includes(item), item);
}
assert.ok(lead.indexOf('offhand-irl.jpg') < lead.indexOf('offhand-map-comparison.png'));
assert.match(lead, /!\[Before[^\]]+With Offhand[^\]]+\]\([^)]*offhand-map-comparison\.png\)/);
assert.match(lead, /!\[Spada[^\]]+Lodenk[^\]]+Kaylani[^\]]+\]\([^)]*offhand-player-setups\.jpg\)/);
assert.doesNotMatch(listing, /!\[[^\]]*\]\([^)]*\.gif\)/i);
const prose = lead.replace(/!\[[^\]]*\]\([^)]+\)/g, '');
let lastAction = -1;
for (const label of ['one required download', '/offhand guide', 'Use Companion', 'Set to Windowed',
    'Span WoW Now', 'Reload UI', 'Confirm & open map', 'Confirm & set up HUD', 'Confirm and use this layout',
    'Open map on Offhand', 'Restore Window']) {
    const index = prose.indexOf(label);
    assert.ok(index > lastAction, 'CurseForge setup order: ' + label);
    lastAction = index;
}
let handoffs = 0;
for (const match of listing.matchAll(/\]\((https:\/\/[^)]+)\)/g)) {
    const url = new URL(match[1]);
    const raw = 'https://raw.githubusercontent.com/N4UX-GIT/Offhand-DualMonitor/main/Website/';
    if (url.href.startsWith(raw)) url.pathname = '/' + url.href.slice(raw.length);
    else if (!['www.offhandwow.com', 'offhandwow.com'].includes(url.hostname)) continue;
    const target = decodeURIComponent(url.pathname.slice(1)) || 'index.html';
    assert.ok(existsSync(resolve(root, target)), 'CurseForge target: ' + target);
    if (url.hash) assert.ok(idsByPage.get(target)?.has(decodeURIComponent(url.hash.slice(1))), match[1]);
    handoffs++;
}
console.log(`CurseForge: ${handoffs} local destinations, hero, player credits and text-only walkthrough passed.`);

// The formatted CurseForge listing is pasted as a fragment. It must also work
// without any preview scripts, unpublished art or version-specific entry points.
const formatted = readFileSync(resolve(root, '../docs/CURSEFORGE_DESCRIPTION.html'), 'utf8');
const betaNotice = 'Offhand is in public beta. You may run into bugs or conflicts with other addons.';
for (const copy of [home, formatted, listing])
    assert.ok(copy.replace(/<[^>]+>|\*\*/g, '').includes(betaNotice), 'Public beta notice missing');
assert.match(formatted, /Get help or report a problem<\/h2><\/div>\s*<div><strong[^>]*>Offhand is in public beta\./);
assert.doesNotMatch(formatted, /<script|<iframe|data:image|\/desk\/|\/classic\/|#setup"|localhost/i);
const comparison = 'One Game. Up to Four Monitors.';
assert.ok(home.includes('<p id="pitch">' + heroCopy + '</p>'));
assert.ok(listing.includes('## ' + comparison));
assert.equal(formatted.match(/<h2\b[^>]*>(.*?)<\/h2>/)?.[1].replace('<br>', ' ').replace(/<[^>]+>/g, ''), identity);
assert.ok(formatted.includes(heroCopy));
assert.ok(formatted.indexOf(comparison) > formatted.indexOf('offhand-map-loop.gif'));
assert.ok(formatted.indexOf(comparison) < formatted.indexOf('One ultrawide'));
for (const phrase of [comparison, 'Three workspaces', 'Windows Companion',
    'offhand-map-loop.gif', 'Kintrok', 'Buttchopper', 'Abezir', 'href="https://www.offhandwow.com/"'])
    assert.ok(formatted.includes(phrase), phrase);
for (const [, ref] of formatted.matchAll(/(?:href|src)="([^"]+)"/g)) {
    const url = new URL(ref);
    assert.equal(url.protocol, 'https:');
    if (url.hostname !== 'www.offhandwow.com') continue;
    const target = url.pathname.slice(1) || 'index.html';
    assert.ok(existsSync(resolve(root, target)), ref);
    if (url.hash) assert.ok(idsByPage.get(target)?.has(url.hash.slice(1)), ref);
}
console.log('Formatted CurseForge description, artwork and links passed.');
