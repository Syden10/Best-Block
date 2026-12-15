// Best Block web extension — background.
// Relays YouTube on/off checks to the native app (cached briefly per site).
import { followAppearance } from './toolbar-icon.js';

const api = globalThis.browser ?? globalThis.chrome;
const cache = new Map(); // host -> { active, at }
const TTL = 15_000;

const hostOf = (url) => { try { return new URL(url).hostname; } catch { return null; } };

async function youtubeActive(host) {
    const hit = cache.get(host ?? '');
    if (hit && Date.now() - hit.at < TTL) return hit.active;
    try {
        const state = await api.runtime.sendNativeMessage('application.id', { action: 'getState', domain: host ?? undefined });
        const active = state?.youtubeActive !== false;
        cache.set(host ?? '', { active, at: Date.now() });
        return active;
    } catch {
        return true; // fail open: keep blocking
    }
}

followAppearance();

api.runtime.onMessage.addListener((message, sender) => {
    // Only Best Block's own scripts may talk to the background page.
    if (sender.id !== api.runtime.id) return undefined;
    if (message?.type === 'ytState') {
        // Use the top page (tab) so exceptions apply to embedded players too.
        const host = hostOf(sender.tab?.url) ?? hostOf(sender.url);
        return youtubeActive(host).then((active) => ({ active }));
    }
    // Sent by the popup after a change. Content scripts (which run inside web pages) can't.
    if (message?.type === 'invalidate' && !sender.tab) {
        cache.clear();
        return Promise.resolve({ ok: true });
    }
    return undefined;
});
