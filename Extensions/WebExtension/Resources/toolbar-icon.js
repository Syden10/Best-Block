// Toolbar icon that follows Safari's light or dark appearance, like the app icon does.
// Safari has no manifest key for theme icons, so the background page and the popup set it.
// The manifest's default is the light set, used until either runs.
const api = globalThis.browser ?? globalThis.chrome;
const SIZES = [16, 19, 32, 38, 48];

const iconPaths = (dark) => Object.fromEntries(
    SIZES.map((size) => [size, `/images/toolbar${dark ? '-dark' : ''}-${size}.png`]));

let current = null;

function apply(dark) {
    if (dark === current) return;
    current = dark;
    api.action.setIcon({ path: iconPaths(dark) }).catch(() => { current = null; });
}

/// Sets the icon for the current appearance and keeps it in step while this page is alive.
export function followAppearance() {
    const query = globalThis.matchMedia?.('(prefers-color-scheme: dark)');
    if (!query) return;
    apply(query.matches);
    query.addEventListener?.('change', (event) => apply(event.matches));
}
