# The web build on Cloudflare, behind a password

The web build (`build/web/`, from `.\build.ps1 -Web`) holds the game's
graphics and text, so it must never be public. This folder deploys it as a
Cloudflare Worker with static assets: `worker.js` asks for a password (the
browser's own sign-in box; any user name) before it serves any file, and
refuses everything while no password is set.

Cloudflare Access (a sign-in with your email) would do the same without a
password, but needs Zero Trust turned on for the account; this needs nothing
beyond Workers.

## First time

From this folder, with Wrangler signed in to your account (`npx wrangler
login`; `npx wrangler whoami` shows the account):

```sh
npx wrangler deploy                      # uploads build/web and worker.js
npx wrangler secret put SITE_PASSWORD    # type the password; nothing is served before this
```

The site is then at `https://broken-seal-arena.<your subdomain>.workers.dev/`
(`wrangler deploy` prints the address).

## After each web build

```sh
npx wrangler deploy
```

The password stays. To change it, run `secret put` again; to take the site
down, `npx wrangler delete`.
