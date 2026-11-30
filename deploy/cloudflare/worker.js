// Serves the web build only to someone who gives the site's password (HTTP
// Basic sign-in: any user name, the password set with
// `npx wrangler secret put SITE_PASSWORD`). Without that secret every request
// is refused, so a fresh deploy shows nothing.

const REALM = 'Broken Seal Arena';

function refuse(message, status = 401) {
  return new Response(message, {
    status,
    headers: {
      'WWW-Authenticate': `Basic realm="${REALM}", charset="UTF-8"`,
      'Cache-Control': 'no-store',
      'Content-Type': 'text/plain; charset=utf-8',
    },
  });
}

// Compares two strings in time that does not depend on where they differ.
async function same(a, b) {
  const enc = new TextEncoder();
  const [x, y] = await Promise.all([
    crypto.subtle.digest('SHA-256', enc.encode(a)),
    crypto.subtle.digest('SHA-256', enc.encode(b)),
  ]);
  return crypto.subtle.timingSafeEqual(x, y);
}

export default {
  async fetch(request, env) {
    if (!env.SITE_PASSWORD)
      return new Response('This site has no password set yet.', { status: 503 });
    const header = request.headers.get('Authorization') || '';
    const [scheme, encoded] = header.split(' ');
    if (scheme !== 'Basic' || !encoded) return refuse('Sign in to play.');
    let password = '';
    try {
      const decoded = atob(encoded);
      password = decoded.slice(decoded.indexOf(':') + 1);
    } catch {
      return refuse('Sign in to play.');
    }
    if (!(await same(password, env.SITE_PASSWORD))) return refuse('Wrong password.');
    const response = await env.ASSETS.fetch(request);
    // Private: no shared cache keeps a copy.
    const headers = new Headers(response.headers);
    headers.set('Cache-Control', 'private, no-cache');
    return new Response(response.body, { status: response.status, headers });
  },
};
