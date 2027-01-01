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
let checked = 0;
const home = readFileSync(resolve(root, 'index.html'), 'utf8');
// The Windows path and its alternatives must stay reachable independently.
const setup = home.slice(home.indexOf('id="setup"'), home.indexOf('class="faq-card setup-optional"'));
const downloads = setup.match(/<div class="quick-downloads">([\s\S]*?)<\/div>/)?.[1] ?? '';
assert.deepEqual([...downloads.matchAll(/href="([^"]+)"/g)].map(link => link[1]), [
    'https://www.curseforge.com/wow/addons/offhand', 'https://apps.microsoft.com/detail/9PL4PW84Q90W'
]);
assert.equal((setup.match(/class="setup-stage"/g) ?? []).length, 3);
assert.match(setup, /href="#start-in-wow"[\s\S]*id="start-in-wow"/);
const alternatives = setup.match(/<details id="placement-method">([\s\S]*?)<\/details>/)?.[1] ?? '';
for (const name of ['FancyZones', 'Manual', 'Linux', 'portable ZIP']) assert.ok(alternatives.includes(name), name);
const companion = readFileSync(resolve(root, 'companion.html'), 'utf8');
const guide = readFileSync(resolve(root, 'in-game-setup.html'), 'utf8');
for (const page of [setup, companion.slice(companion.indexOf('id="first-setup"')), guide.slice(guide.indexOf('id="guided-setup"'))]) {
    let previous = -1;
    for (const action of ['/offhand guide', 'Use Companion', 'Span WoW Now', 'Reload UI', 'Confirm &amp; open map', 'Confirm &amp; set up HUD', 'Confirm and use this layout']) {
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
const previews = {
    'og:title': 'Offhand – Dual-Monitor Addon for World of Warcraft',
    'og:description': 'Dual-wield your monitors in World of Warcraft. Keep your game centered on your main screen while moving your map, bags, and UI panels to a second monitor.',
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
const listing = readFileSync(resolve(root, '../docs/CURSEFORGE_DESCRIPTION.md'), 'utf8');
// The website links to the published GitHub pair. Listing copy ships separately.
const manifest = readFileSync(resolve(root, '../Offhand.toc'), 'utf8');
const candidate = readFileSync(resolve(root, '../Companion/Source/Program.cs'), 'utf8');
const desktop = readFileSync(resolve(root, 'desk/index.html'), 'utf8');
const addonVersion = manifest.match(/^## Version: (\S+)/m)[1];
const addonBeta = manifest.match(/^## X-Offhand-Addon-Release: beta\.(\d+)/m)[1];
const publicBuild = manifest.match(/^## X-Offhand-Companion-Version: (\S+)/m)[1]
    + '-' + manifest.match(/^## X-Offhand-Companion-Release: (\S+)/m)[1];
const [, appVersion, appBeta] = candidate.match(/BaseVersion = "([\d.]+)-beta\.(\d+)"/);
assert.ok(candidate.includes('AssemblyInformationalVersion("' + appVersion + '-beta.' + appBeta + '")'));
assert.equal(publicBuild, appVersion + '-beta.' + appBeta);
assert.ok(home.includes('/releases/tag/v' + addonVersion + '-beta.' + addonBeta));
for (const source of [home, desktop, listing, readFileSync(resolve(root, 'companion.html'), 'utf8')]) {
    assert.ok(source.includes(addonVersion + ' Beta ' + addonBeta));
    assert.ok(source.includes('Windows Companion ' + appVersion + ' Beta ' + appBeta));
    if (source === listing) {
        assert.match(source, /pending/i);
    } else {
        assert.match(source, /Available on GitHub/);
        assert.doesNotMatch(source, /Downloads (?:are )?pending|Next release|will work once/i);
        assert.ok(source.includes('/releases/tag/v' + addonVersion + '-beta.' + addonBeta));
        assert.ok(source.includes('/download/v' + publicBuild + '/Offhand-Companion-v' + publicBuild + '.zip'));
    }
}
assert.match(desktop, /name="robots" content="noindex"/);
for (const asset of desktop.matchAll(/(?:data-src|data-poster|srcset)="([^" ]+)/g)) {
    assert.ok(existsSync(resolve(root, 'desk', asset[1])), asset[1]);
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
        if (!page.startsWith('desk/') && match[0].startsWith('<img ')) assert.ok(image.alt?.trim(), file);
        if (!addon) continue;
        if (page === 'desk/index.html') assert.ok(image['data-caption']?.trim(), file);
        if (['desk/index.html', 'in-game-setup.html', 'manual-spanning.html'].includes(page)) {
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
const identity = 'Equip your Offhand. Dual wield your monitors.';
assert.ok(home.match(/<h1\b[^>]*>([\s\S]+?)<\/h1>/)?.[1].replace(/<[^>]+>/g, '') === identity);
assert.ok(listing.startsWith('## ' + identity));
const lead = listing.split('**Public beta.**')[0];
assert.equal((lead.match(/^\d+\. /gm) ?? []).length, 3);
for (const item of ['Spada', 'Lodenk', 'Kaylani', 'offhand-irl.jpg', 'offhand-screenshot.jpg']) {
    assert.ok(home.indexOf(item) >= 0 && home.indexOf(item) < home.indexOf('id="setup"'), item);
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
