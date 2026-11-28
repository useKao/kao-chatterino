# Install Kao in Chatterino

About two minutes. You need a Kao account with at least one server set up (usekao.com/add).

## 1. Check your Chatterino

Kao's right-click menu needs **Chatterino7 2.5.6 or newer** (or Moltorino, or an upstream
Chatterino nightly). Upstream Chatterino 2.5.6 stable works too, but only with `/kao add <link>`.
Your version is in Settings → About.

## 2. Download the plugin

Download `kao-chatterino-<version>.zip` from the latest release. The release lists the file's
SHA-256; on macOS you can check it with `shasum -a 256 kao-chatterino-*.zip`, on Windows with
`Get-FileHash kao-chatterino-*.zip`.

## 3. Put it in the Plugins folder

1. Open Chatterino's Settings and choose **Plugins** in the list on the left.
2. Click the link **the Plugins directory**. It opens the folder.
3. Unzip the download there, so you have a folder called `kao` with `init.lua` and `info.json`
   inside.

If the link doesn't open, the folder is:

| System | Plugins folder |
| --- | --- |
| Windows | `%APPDATA%\Chatterino2\Plugins` |
| macOS | `~/Library/Application Support/chatterino/Plugins` |
| Linux | `~/.local/share/chatterino/Plugins` |

## 4. Turn it on

1. On the Plugins page, tick **Enable plugins**.
2. Find **Kao** in the list. It asks for these permissions:
   - **Network**, to talk to usekao.com and look up 7TV and FFZ emotes;
   - **Read and write files in its own data folder**, to remember your link.
3. Click **Enable** under Kao.

## 5. Link your Kao account

1. In any chat, type `/kao link`.
2. Click the usekao.com link Kao posts in chat. Sign in if asked.
3. Check that the code on the page is the same as the one in chat, then click **Link Chatterino**.
4. Back in Chatterino, Kao says "Linked to Kao" within a few seconds.

## 6. Add an emote

Right-click a 7TV or FFZ emote in chat → **Add to Discord (Kao)** → pick a server.

Kao posts one line for the add and keeps changing that same line: purple while it's adding, green
with ✓ when it's in your server (with **Undo** for 30 seconds and **View**), red with ✗ and the reason
if it failed (with **Fix** when there's something to fix).

**In a busy chat, open a Mentions split.** The line scrolls away fast in a big chat, so Kao copies it
into Chatterino's Mentions tab too: click **+** in a split's header (or Add split) and choose
**Mentions**. Mentions doesn't show colours, so look for ✓ and ✗. `/kao recent` lists your last 5
adds and how they went.

Without right-click (upstream Chatterino stable), type `/kao add <emote name>` in the channel the
emote is from, or `/kao add <emote link>`. Set the server it uses with `/kao servers` and
`/kao default <number>`.

## Troubleshooting

- **No "Add to Discord (Kao)" item.** It only appears on 7TV and FFZ emotes. BTTV emotes can't be
  added yet, and Twitch emotes never can. On upstream Chatterino stable there is no right-click
  hook; use `/kao add <link>`.
- **"Not linked" or "Your Kao link has ended".** Type `/kao link` again. Links end after 30 days
  without use, or when they're removed on usekao.com.
- **"… is out of static slots", "You've used today's imports", permission messages.** These come
  from Kao and are the same as on the website; fix them there.
- **Chatterino7 and Moltorino on the same Mac** share one settings folder, so one plugin install
  serves both. Each may ask "Show changelog?" after the other has run; that's harmless.
- **Unlink:** `/kao unlink`, or Settings → Browser extension on usekao.com (it's listed as
  "Chatterino").
- **Where is my link stored?** In `Plugins/kao/data/session.json` as plain text, because Chatterino
  has no secure storage for plugins. Anyone with access to your computer account could read it; if
  that's a worry, unlink when you're done.
