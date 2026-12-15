// Best Block toolbar popup: per-site control for the current tab.
// The category list comes from the app, so this file never needs to change when it does.
import { followAppearance } from '../toolbar-icon.js';

const api = globalThis.browser ?? globalThis.chrome;

// The background page may have been unloaded through a theme change; opening the popup fixes it.
followAppearance();

const $ = (id) => document.getElementById(id);
const native = (message) => api.runtime.sendNativeMessage('application.id', message);

let tab = null;
let domain = null;
let state = null;
let reloadTimer = null;

function hostOf(url) {
    try {
        const u = new URL(url);
        return u.protocol === 'https:' || u.protocol === 'http:' ? u.hostname : null;
    } catch { return null; }
}

function render() {
    const categories = state.categories ?? [];
    const disabled = new Set(state.disabled ?? []);
    const paused = state.enabled === false;
    const allOff = categories.length > 0 && categories.every((c) => disabled.has(c.id));

    $('domain').textContent = domain ?? 'Best Block';
    $('global-off').hidden = !paused;
    $('site-toggle').checked = !allOff;
    $('site-toggle').disabled = !domain || paused;
    $('status').textContent = !domain ? 'Open a website to control it here'
        : paused ? 'Paused everywhere'
        : allOff ? 'Allowed: nothing blocked here'
        : disabled.size ? 'Partly on'
        : 'Protected';
    $('site-hint').textContent = allOff ? 'This site is on your allowlist' : 'Blocks ads, trackers and more';
    $('details').hidden = !domain;

    $('categories').replaceChildren(...categories.map((category) => {
        const input = Object.assign(document.createElement('input'), {
            type: 'checkbox',
            checked: category.enabled && !disabled.has(category.id),
            disabled: paused || !category.enabled,
        });
        input.setAttribute('role', 'switch');
        input.addEventListener('change', () => {
            if (input.checked) disabled.delete(category.id); else disabled.add(category.id);
            save([...disabled]);
        });
        const text = document.createElement('span');
        text.textContent = category.enabled ? category.title : `${category.title} (off in app)`;
        const label = document.createElement('label');
        label.append(text, input);
        const li = document.createElement('li');
        li.append(label);
        return li;
    }));
}

async function refresh() {
    state = await native({ action: 'getState', domain: domain ?? undefined }) ?? {};
    // A rule may belong to a parent domain (example.com covers news.example.com).
    if (state.domain) domain = state.domain;
    render();
}

async function save(disabledCategories) {
    await native({ action: 'setSiteRule', domain, disabledCategories });
    api.runtime.sendMessage({ type: 'invalidate' }).catch(() => {});
    await refresh();
    // Content blockers apply on the next load: reload the tab shortly after the last change.
    $('reload-note').hidden = false;
    clearTimeout(reloadTimer);
    reloadTimer = setTimeout(() => { if (tab?.id != null) api.tabs.reload(tab.id); }, 700);
}

$('site-toggle').addEventListener('change', (e) => {
    save(e.target.checked ? [] : (state.categories ?? []).map((c) => c.id));
});

$('open-app').addEventListener('click', (e) => {
    e.preventDefault();
    api.tabs.create({ url: 'bestblock://open' });
    window.close();
});

(async () => {
    [tab] = await api.tabs.query({ active: true, currentWindow: true });
    domain = hostOf(tab?.url ?? '');
    try {
        await refresh();
    } catch {
        $('status').textContent = 'Open the Best Block app once to finish setup.';
    }
})();
