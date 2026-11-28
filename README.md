# Kao for Chatterino

A Chatterino plugin that adds **Add to Discord (Kao)** to the right-click menu on 7TV and FFZ emotes
in chat, and a `/kao` command. It talks to Kao's extension API (`/api/extension/*`) with a token you
approve on usekao.com.

Works in Chatterino7 2.5.6+ and upstream Chatterino nightly (right-click and `/kao`), and in
Moltorino (right-click finds the emote by name in the channel's 7TV or FFZ set). Upstream Chatterino stable
2.5.6 has no right-click hook for plugins, so there it's `/kao add` only.

Each add is one status line that changes in place (purple adding, green added, red failed, with the
emote's image), copied into the Mentions tab so it can be found in a fast chat (`kao/status.lua`).

Install steps for users: [docs/install.md](docs/install.md).

## Commands

| Command | What it does |
| --- | --- |
| `/kao link` | Shows a usekao.com link and code; approve it there and the plugin links itself |
| `/kao servers` | Lists your servers with numbers |
| `/kao default <number or name>` | Sets the server `/kao add` uses (the same default as the browser extension) |
| `/kao add <emote name or link> [number or name]` | Adds a 7TV or FFZ emote: a name is looked up in the channel's 7TV and FFZ sets, then the global ones |
| `/kao undo` | Removes the emote you just added, within 30 seconds (each result line's Undo link targets its own add) |
| `/kao recent` | Lists your last 5 adds and how they went |
| `/kao status`, `/kao unlink` | Shows or removes the link |

## Layout

| Path | What |
| --- | --- |
| `kao/info.json` | Plugin metadata and permissions (Network, FilesystemRead, FilesystemWrite) |
| `kao/init.lua` | Registers `/kao` and the right-click hook |
| `kao/status.lua` | The status line: colours, emote image, in-place updates, the Mentions copy |
| `kao/emote.lua` | Reads emotes from `MessageElement:to_json()`, emote links and tooltips (pure) |
| `kao/link.lua` | Device-code linking (`/api/extension/device/*`) |
| `kao/servers.lua`, `kao/add.lua` | Server list and Quick add (`/api/extension/servers`, `/api/extension/imports`) |
| `kao/menu.lua` | The right-click menu |
| `kao/resolve.lua` | Name → 7TV ID for builds without `to_json` |
| `kao/store.lua` | `data/session.json` (the token) and `data/settings.json` |
| `test/` | A fake `c2` and tests that run the modules under plain Lua 5.4 |

The token is stored as plain text in `data/session.json`: Chatterino has no keychain API for
plugins. It's an extension token with Kao's extension scopes only, and it can be revoked from
Settings → Browser extension on usekao.com.

## Develop

```bash
bash scripts/test.sh      # Lua 5.4
bash scripts/package.sh   # dist/kao-chatterino-<version>.zip and its .sha256
```

The tests run with the `os` library removed, as in Chatterino's sandbox. To point a local copy at
a development Kao, put `{"base_url": "http://localhost:3000"}` in `data/settings.json`.
