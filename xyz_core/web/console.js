'use strict';

const $ = selector => document.querySelector(selector);
const all = selector => [...document.querySelectorAll(selector)];
const set = (selector, value) => { $(selector).textContent = value; };
const t = {
    overview: 'Overview', resources: 'Resources', systems: 'Integrations', settings: 'Settings',
    refresh: 'Refresh', close: 'Close', online: 'System online', attention: 'Check server status',
    active: 'resources running', connected: 'integrations connected', players: 'players online', updated: 'Updated',
    search: 'Search', noneFound: 'No matches', clear: 'Show all', copy: 'Copy details', copied: 'Copied', failed: 'Copy failed',
    resource: 'Resource', system: 'Integration', installed: 'Installed version', latest: 'Latest version',
    required: 'Required core', compatible: 'Compatibility', yes: 'Compatible', no: 'Incompatible',
    version: 'Version', provider: 'Provider', mode: 'Configuration', debug: 'Debug mode', on: 'On', off: 'Off',
    started: 'Running', stopped: 'Stopped', missing: 'Missing', localState: 'Built in', disabled: 'Disabled',
    starting: 'Starting', stopping: 'Stopping', unknown: 'Unknown', pending: 'Checking…', unchecked: 'Not checked', unavailable: 'Unavailable',
    local: 'Console preferences', settingsInfo: 'Changes are saved on this device. Other admins keep their own settings.',
    defaults: 'Restore defaults', restored: 'Defaults restored', openOn: 'Start page', auto: 'Auto-refresh',
    zoom: 'Panel size', dim: 'Background dimming', showStopped: 'Show stopped resources',
    failure: 'Server did not respond', storage: 'Preferences will only last for this session', refreshed: 'Updated',
    Framework: 'Framework', Inventory: 'Inventory', Target: 'Target', Database: 'Database',
    Notify: 'Notifications', Progress: 'Progress bar', TextUI: 'Text UI'
};

const choices = { tab: ['overview', 'resources', 'systems'], interval: [0, 10, 30, 60], scale: [85, 100, 115] };
const providers = { Framework: 'layers', Inventory: 'cube', Target: 'aim', Database: 'db' };
const icons = { ...providers, Notify: 'bell', Progress: 'progress', TextUI: 'text' };
const frameworks = { esx: 'ESX Legacy', qbox: 'Qbox', qbcore: 'QBCore', standalone: 'Standalone', custom: 'Custom' };
const storageKey = 'xyz.console.v1';
let snapshot, defaults, prefs, page, stamp, chosen, filtered = [], highlighted;
let toastTimer, pending, autoTimer, manual = false, overrides = {};
try {
    const saved = JSON.parse(localStorage.getItem(storageKey));
    if (saved && typeof saved === 'object' && !Array.isArray(saved)) {
        for (const key of [...Object.keys(choices), 'dim', 'stopped']) {
            if (Object.prototype.hasOwnProperty.call(saved, key)) overrides[key] = saved[key];
        }
        if (Object.keys(saved).length !== Object.keys(overrides).length) {
            localStorage.setItem(storageKey, JSON.stringify(overrides));
        }
    }
} catch {}

function preferences(values) {
    const next = { tab: 'overview', interval: 0, scale: 100, dim: 55, stopped: true };
    for (const [key, list] of Object.entries(choices)) {
        if (list.includes(values[key])) next[key] = values[key];
    }
    if (Number.isInteger(values.dim)) next.dim = Math.max(0, Math.min(90, values.dim));
    if (typeof values.stopped === 'boolean') next.stopped = values.stopped;
    return next;
}

function toast(message) {
    clearTimeout(toastTimer);
    set('#toast', message);
    $('#toast').hidden = false;
    toastTimer = setTimeout(() => { $('#toast').hidden = true; }, 1800);
}

function save(key, value) {
    if (key) overrides[key] = value;
    else overrides = {};
    prefs = preferences({ ...defaults, ...overrides });
    try {
        localStorage.setItem(storageKey, JSON.stringify(overrides));
        if (!key) toast(t.restored);
    }
    catch { toast(t.storage); }
    if (key === 'interval' || !key) schedule();
    if (!key) render();
    else {
        appearance();
        renderPreferences();
    }
}

function appearance() {
    if (!prefs) return;
    const natural = Math.min(innerWidth / 1450, innerHeight / 845, 1.65);
    const scale = Math.min(natural * prefs.scale / 100, (innerWidth - 24) / 1160, (innerHeight - 24) / 598);
    $('#panel').style.transform = 'translate(-50%, -50%) scale(' + scale + ')';
    document.body.style.backgroundColor = 'rgba(7,8,12,' + prefs.dim / 100 + ')';
}

function renderPreferences() {
    for (const group of all('[data-setting]')) {
        const key = group.dataset.setting;
        if (!group.childElementCount) {
            for (const value of choices[key]) {
                const button = document.createElement('button');
                button.onclick = () => save(key, value);
                group.append(button);
            }
        }
        choices[key].forEach((value, i) => {
            const button = group.children[i];
            button.textContent = key === 'scale' ? value + '%' : key === 'interval' ? (value ? value + ' s' : t.off) : t[value];
            button.setAttribute('aria-pressed', prefs[key] === value);
        });
    }
    $('#dim').value = prefs.dim;
    set('output', prefs.dim + '%');
    $('#showStopped').setAttribute('aria-checked', prefs.stopped);
}

function active(row) {
    return row && (row.state === 'started' || row.state === 'local') && row.provider !== 'none';
}

function readable(value) {
    if (!value) return '—';
    return Object.prototype.hasOwnProperty.call(t, value) ? t[value] : value;
}

function nameFor(row) {
    if (row.provider) return readable(row.name);
    if (row.name === 'xyz_core') return 'XYZ Core';
    if (row.name === 'xyz_hoodrelations') return 'Hood Relations';
    return row.name.replace(/^xyz_/, '').split('_').map(part => part.charAt(0).toUpperCase() + part.slice(1)).join(' ');
}

function displayProvider(row) {
    if (!row || row.provider === 'none') return t.disabled;
    if (row.name === 'Framework') return frameworks[row.provider] || row.provider;
    return row.provider;
}

function version(value) {
    return /^\d/.test(value) ? 'v' + value : readable(value);
}

function status(row) {
    if (row.provider === 'none') return t.disabled;
    if (row.state === 'local') return t.localState;
    return readable(row.state);
}

function count(selector, rows, label) {
    const value = document.createElement('b');
    value.textContent = rows.filter(active).length + ' / ' + rows.length;
    $(selector).replaceChildren(value, document.createTextNode(label));
}

function overview() {
    const { resources, systems, players, maxPlayers } = snapshot;
    const healthy = resources.every(row => active(row) && row.compatible !== false) && systems.every(row => row.provider === 'none' || active(row));
    set('#health', healthy ? t.online : t.attention);
    set('#version', version(snapshot.version));
    set('#count', players);
    set('#max', '/ ' + maxPlayers);
    count('#running', resources, t.active);
    count('#connected', systems, t.connected);
    const grid = $('#providers');
    grid.replaceChildren();
    for (const [key, icon] of Object.entries(providers)) {
        const row = systems.find(item => item.name === key);
        const button = document.createElement('button');
        button.className = 'provider';
        button.innerHTML = '<svg><use href="#' + icon + '"/></svg><span><small></small><strong></strong></span><svg><use href="#chev"/></svg>';
        button.querySelector('small').textContent = t[key];
        button.querySelector('strong').textContent = displayProvider(row);
        button.toggleAttribute('data-off', !active(row));
        button.disabled = !row;
        button.onclick = () => navigate('systems', key);
        grid.append(button);
    }
    const visible = resources.filter(row => prefs.stopped || active(row));
    highlighted = visible.find(item => item.name === 'xyz_hoodrelations') || visible.find(item => item.name !== 'xyz_core') || visible[0];
    $('#spotlight').hidden = !highlighted;
    if (highlighted) {
        set('.featureName strong', nameFor(highlighted));
        set('.featureName small', version(highlighted.version) + '  ·  ' + status(highlighted));
        $('.featureIcon use').setAttribute('href', highlighted.name === 'xyz_hoodrelations' ? '#map' : '#cube');
    }
}

function detail(row) {
    const isResource = page === 'resources';
    const isCore = row.name === 'xyz_core';
    set('#title', nameFor(row));
    set('#detailType', isResource ? t.resource : t.system);
    set('#slug', isResource ? row.name : row.resource || displayProvider(row));
    set('#state', status(row));
    $('#state').toggleAttribute('data-off', !active(row));
    const facts = isResource ? [
        [t.installed, version(row.version)], [t.latest, version(row.latest)],
        isCore ? [t.Framework, displayProvider(snapshot.systems.find(item => item.name === 'Framework'))] :
            [t.required, row.required ? version(row.required) + '+' : '—'],
        isCore ? [t.debug, snapshot.debug ? t.on : t.off] :
            [t.compatible, row.required ? (row.compatible ? t.yes : t.no) : '—']
    ] : [
        [t.provider, displayProvider(row)], [t.resource, row.resource || '—'],
        [t.mode, row.mode === 'required' ? 'Required' : row.mode || '—'],
        [t.version, version(row.version)]
    ];
    const list = $('#specs');
    list.replaceChildren();
    for (const [name, value] of facts) {
        const pair = document.createElement('div');
        const term = document.createElement('dt'), description = document.createElement('dd');
        term.textContent = name;
        description.textContent = value;
        description.title = value;
        pair.append(term, description);
        list.append(pair);
    }
}

function selectRow(row, scroll) {
    chosen = row.name;
    const buttons = all('.item');
    buttons.forEach((button, i) => button.setAttribute('aria-pressed', filtered[i] === row));
    if (scroll) buttons[filtered.indexOf(row)]?.scrollIntoView({ block: 'nearest' });
    detail(row);
}

function catalog(scroll = false) {
    const list = $('#rows');
    const query = $('#query').value.toLowerCase().trim();
    const isResource = page === 'resources';
    const collection = snapshot[page];
    const visible = collection.filter(row => !isResource || prefs.stopped || active(row));
    filtered = visible.filter(row => [nameFor(row), row.name, row.provider, row.resource, row.version, status(row)].join(' ').toLowerCase().includes(query));
    set('#listName', t[page]);
    set('#total', filtered.length + ' / ' + collection.length);
    $('#query').placeholder = t.search;
    $('#query').setAttribute('aria-label', t.search);
    const offset = list.scrollTop;
    list.replaceChildren();
    $('#details').hidden = !filtered.length;
    $('#noMatch').hidden = !!filtered.length;
    if (!filtered.length) return;
    for (const row of filtered) {
        const button = document.createElement('button');
        const icon = isResource ? (row.name === 'xyz_core' ? 'chip' : row.name === 'xyz_hoodrelations' ? 'map' : 'cube') : icons[row.name] || 'link';
        button.className = 'item';
        button.innerHTML = '<svg><use href="#' + icon + '"/></svg><span><strong></strong><small></small></span><svg><use href="#chev"/></svg>';
        button.querySelector('strong').textContent = isResource ? row.name : nameFor(row);
        button.querySelector('small').textContent = (isResource ? version(row.version) : displayProvider(row)) + '  ·  ' + status(row);
        button.onclick = () => selectRow(row, true);
        list.append(button);
    }
    list.scrollTop = offset;
    selectRow(filtered.find(row => row.name === chosen) || filtered[0], scroll);
}

function render(scroll = false) {
    for (const element of all('[data-t]')) element.textContent = t[element.dataset.t];
    for (const button of all('[data-page]')) {
        if (button.dataset.page === page) button.setAttribute('aria-current', 'page');
        else button.removeAttribute('aria-current');
    }
    $('#close').title = t.close + ' (Esc)';
    $('#close').setAttribute('aria-label', t.close);
    $('#overview').hidden = page !== 'overview';
    $('#catalog').hidden = page !== 'resources' && page !== 'systems';
    $('#settings').hidden = page !== 'settings';
    for (const clock of all('time')) clock.textContent = stamp;
    appearance();
    if (page === 'overview') overview();
    else if (page === 'settings') renderPreferences();
    else catalog(scroll);
}

function navigate(destination, selection) {
    page = destination;
    chosen = selection;
    $('#query').value = '';
    $('#rows').scrollTop = 0;
    render(true);
}

async function post(action) {
    const resource = GetParentResourceName();
    if (resource !== 'xyz_core') throw Error('Unknown resource');
    const response = await fetch('https://' + resource + '/' + action, {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}'
    });
    if (!response.ok || (await response.json()).ok === false) throw Error('Request rejected');
}

function finish() {
    clearTimeout(pending);
    pending = null;
    $('#reload').disabled = false;
}

function refresh(show) {
    if (document.body.hidden || pending) return;
    manual = show;
    $('#reload').disabled = true;
    const wait = setTimeout(fail, 5000);
    pending = wait;
    function fail() {
        if (pending !== wait) return;
        finish();
        toast(t.failure);
    }
    post('refresh').catch(fail);
}

function schedule() {
    clearInterval(autoTimer);
    if (prefs.interval && !document.body.hidden) autoTimer = setInterval(() => refresh(false), prefs.interval * 1000);
}

function closePanel(send) {
    clearInterval(autoTimer);
    clearTimeout(toastTimer);
    finish();
    $('#toast').hidden = true;
    document.body.hidden = true;
    if (send) post('close').catch(() => {
        if (document.body.hidden) {
            document.body.hidden = false;
            toast(t.failure);
            schedule();
        }
    });
}

function openPanel(data) {
    const fresh = document.body.hidden;
    const wasManual = pending && manual;
    finish();
    snapshot = data;
    stamp = new Date().toTimeString().slice(0, 8);
    defaults = preferences(data.defaults || {});
    prefs = preferences({ ...defaults, ...overrides });
    document.body.hidden = false;
    if (fresh) {
        navigate(prefs.tab);
        schedule();
    } else {
        render();
        if (wasManual) toast(t.refreshed + '  ' + stamp);
    }
}

window.addEventListener('message', event => {
    const msg = event.data;
    if (msg?.action === 'open' && Array.isArray(msg.data?.resources) && Array.isArray(msg.data?.systems)) openPanel(msg.data);
    if (msg?.action === 'close') closePanel(false);
});
window.addEventListener('resize', appearance);
for (const button of all('[data-page]')) button.onclick = () => navigate(button.dataset.page);
$('#brand').onclick = () => navigate('overview');
$('#close').onclick = () => closePanel(true);
$('#reload').onclick = () => refresh(true);
$('#running').onclick = () => navigate('resources');
$('#connected').onclick = () => navigate('systems');
$('#spotlight').onclick = () => navigate('resources', highlighted?.name);
$('#showStopped').onclick = () => save('stopped', !prefs.stopped);
$('#dim').oninput = event => save('dim', Number(event.target.value));
$('#resetButton').onclick = () => save();
$('#query').oninput = () => catalog(true);
$('#clear').onclick = () => {
    if (page === 'resources' && !prefs.stopped && !snapshot.resources.some(active)) save('stopped', true);
    navigate(page);
    $('#query').focus();
};
$('#copydata').onclick = () => {
    const temp = document.createElement('textarea');
    temp.value = [chosen, $('#state').textContent, ...[...$('#specs').children].map(pair =>
        pair.firstChild.textContent + ' = ' + pair.lastChild.textContent)].join('\n');
    document.body.append(temp);
    temp.select();
    let ok = false;
    try { ok = document.execCommand('copy'); } catch {}
    temp.remove();
    toast(ok ? t.copied : t.failed);
    $('#copydata').focus();
};
document.addEventListener('keydown', event => {
    if (document.body.hidden) return;
    if (event.key === 'Escape') { event.preventDefault(); closePanel(true); return; }
    if ($('#catalog').hidden) return;
    if (event.key === '/' && event.target !== $('#query')) { event.preventDefault(); $('#query').focus(); }
    if (!filtered.length || !['ArrowUp', 'ArrowDown'].includes(event.key)) return;
    event.preventDefault();
    const step = event.key === 'ArrowDown' ? 1 : -1;
    const index = filtered.findIndex(row => row.name === chosen);
    const next = (index + step + filtered.length) % filtered.length;
    selectRow(filtered[next], true);
    if (event.target !== $('#query')) all('.item')[next].focus({ preventScroll: true });
});
