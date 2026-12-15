// Best Block — YouTube ad removal. Runs in the page's MAIN world at document_start,
// on youtube.com and inside YouTube players embedded on other sites.
//
// Strategy (layered, cheapest first):
//  1. Strip ad fields from player responses before the player reads them
//     (initial page data, JSON.parse, Response.json).
//  2. Hide leftover ad UI with CSS (youtube.css).
//  3. Fallback: if an ad still plays, mute + jump to its end and press Skip.
//     Driven by the video's own events, so it costs nothing while nothing plays.
//
// YouTube changes often; keep this file small and self-contained so it is easy to update.
// Leaves no globals behind: pages could use one to detect the blocker.
(() => {
    'use strict';

    const AD_KEYS = ['adPlacements', 'adSlots', 'playerAds', 'adBreakHeartbeatParams', 'adBreakParams'];
    const isOff = () => document.documentElement?.dataset?.bestblockYt === 'off';

    /** Removes ad keys from a player response (or an object wrapping one). Returns the same object. */
    const prune = (obj) => {
        if (!obj || typeof obj !== 'object' || isOff()) return obj;
        const targets = [obj, obj.playerResponse, obj.response?.playerResponse];
        if (Array.isArray(obj)) {
            for (const item of obj) if (item && typeof item === 'object') targets.push(item.playerResponse);
        }
        for (const t of targets) {
            if (!t || typeof t !== 'object') continue;
            for (const k of AD_KEYS) if (k in t) delete t[k];
            // Feed/search ad cards inside browse/next responses.
            if (t.contents) stripAdRenderers(t.contents);
        }
        return obj;
    };

    const AD_RENDERERS = ['adSlotRenderer', 'promotedSparklesWebRenderer', 'promotedVideoRenderer',
        'displayAdRenderer', 'compactPromotedVideoRenderer', 'statementBannerRenderer', 'bannerPromoRenderer'];

    const stripAdRenderers = (node, depth = 0) => {
        if (!node || typeof node !== 'object' || depth > 40) return;
        if (Array.isArray(node)) {
            for (let i = node.length - 1; i >= 0; i--) {
                const item = node[i];
                if (item && typeof item === 'object' && (
                    AD_RENDERERS.some((r) => r in item) ||
                    AD_RENDERERS.some((r) => item.richItemRenderer?.content?.[r]))) {
                    node.splice(i, 1);
                } else {
                    stripAdRenderers(item, depth + 1);
                }
            }
            return;
        }
        for (const k in node) stripAdRenderers(node[k], depth + 1);
    };

    // 1a. Initial data embedded in the page.
    for (const name of ['ytInitialPlayerResponse', 'ytInitialData']) {
        let value;
        try {
            Object.defineProperty(window, name, {
                configurable: true,
                get: () => value,
                set: (v) => { value = prune(v); },
            });
        } catch (e) { /* already defined by the page */ }
    }

    // 1b. Anything parsed later (XHR responses, inline JSON, ytcfg payloads).
    const nativeParse = JSON.parse;
    // One pass over the text (YouTube parses many large JSON strings; most have no ads).
    const AD_MARKER = /"adPlacements"|"playerAds"|"adSlots"|adSlotRenderer/;
    const looksRelevant = (text) => typeof text === 'string' && text.length > 200 && AD_MARKER.test(text);
    JSON.parse = new Proxy(nativeParse, {
        apply(target, thisArg, args) {
            const result = Reflect.apply(target, thisArg, args);
            return looksRelevant(args[0]) ? prune(result) : result;
        },
    });

    // 1c. fetch() responses for /youtubei/v1/player|next|browse|search|reel.
    const AD_ENDPOINTS = /\/youtubei\/v1\/(player|next|browse|search|reel)/;
    const PLAYER_ENDPOINTS = /\/youtubei\/v1\/(player|next)/;
    const nativeJson = Response.prototype.json;
    Response.prototype.json = new Proxy(nativeJson, {
        async apply(target, thisArg, args) {
            const result = await Reflect.apply(target, thisArg, args);
            return AD_ENDPOINTS.test(thisArg?.url || '') ? prune(result) : result;
        },
    });
    const nativeText = Response.prototype.text;
    Response.prototype.text = new Proxy(nativeText, {
        async apply(target, thisArg, args) {
            const text = await Reflect.apply(target, thisArg, args);
            if (!PLAYER_ENDPOINTS.test(thisArg?.url || '') || isOff() || !looksRelevant(text)) return text;
            try { return JSON.stringify(prune(nativeParse(text))); } catch (e) { return text; }
        },
    });

    // 3. Fallback for ads that slip through (e.g. server-side inserted).
    const skipAd = (event) => {
        if (isOff()) return;
        const player = event.target.closest?.('.html5-video-player');
        if (!player?.classList.contains('ad-showing')) return;
        const video = event.target;
        if (video) {
            video.muted = true;
            if (Number.isFinite(video.duration) && video.duration > 0) video.currentTime = video.duration;
            video.playbackRate = 16;
        }
        player.querySelector('.ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button, button[id^="skip-button"]')?.click();
    };
    // Media events don't bubble, but capture listeners on the document see every <video>.
    // This costs nothing while no video plays (no DOM observers, no timers).
    for (const type of ['loadedmetadata', 'play', 'timeupdate']) {
        document.addEventListener(type, skipAd, { capture: true, passive: true });
    }
})();
