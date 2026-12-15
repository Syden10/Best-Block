// Best Block — isolated-world helper for youtube.js.
// Asks the app whether YouTube blocking is on for the *top* page's site
// (so an exception for news.com also covers videos embedded on news.com)
// and flags the document; youtube.js and youtube.css respect the flag.
(() => {
    const api = globalThis.browser ?? globalThis.chrome;
    api.runtime.sendMessage({ type: 'ytState' }).then((response) => {
        if (response && response.active === false) {
            document.documentElement.dataset.bestblockYt = 'off';
        }
    }).catch(() => {});
})();
