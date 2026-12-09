# Are.na Readings

A KOReader plugin that turns an [Are.na](https://www.are.na) channel of saved links into an offline reading list.

![The reading list](docs/images/reading-list.png)

- **Reading list.** Tools → Are.na Readings → Open the reading list shows the channel newest first, with All / Unread / Started / Finished tabs.
- **Refresh.** Fetches the text of up to 20 new articles at a time: the site first, then the Wayback Machine, then archive.ph.
- **Reading.** Articles open in KOReader's reader like books; closing one returns to the list with its progress shown.
- **Highlights and notes.** Saved on the device straight away and added to the article's Are.na block as comments when the device is online.

It needs KOReader only. It was built and tested on v2026.07.1, on one Kobo Libra Colour and in KOReader's desktop build; other devices are untested.

## Screenshots

*From KOReader's desktop build at the Kobo Libra Colour's screen size, showing the author's own Are.na reading list. The highlight was made in the desktop build.*

| The reading list | Started tab | Article menu |
|---|---|---|
| ![The reading list](docs/images/reading-list.png) | ![Started articles](docs/images/started-tab.png) | ![An article's menu](docs/images/article-menu.png) |

| An article | A highlight | Back on the list |
|---|---|---|
| ![An article open in KOReader](docs/images/article.png) | ![A highlighted passage](docs/images/highlight.png) | ![The list showing progress and a highlight](docs/images/after-reading.png) |

| Second page | Before setup |
|---|---|
| ![Page two of the list](docs/images/page-2.png) | ![The list before a channel is set](docs/images/not-set-up.png) |

## Install

### With a coding agent (recommended)

If you use Claude Code, Codex or a similar agent, connect your e-reader by USB and paste:

```text
Take a look at https://github.com/harshvardhaniimi/arena-readings, specifically INSTALL.md.
Install Are.na Readings on my e-reader by following it exactly.
Back up KOReader's folder first, explain each step in plain language, and ask me before anything optional.
When it is installed, tell me how to set it up and use it best.
```

### By yourself

1. Copy the `arenareadings.koplugin` folder into KOReader's `plugins` folder on the device (`.adds/koreader/plugins/` on a Kobo).
2. Eject the device and restart KOReader.
3. In Tools → Are.na Readings → Settings, enter the readings channel (its address or the last part of it) and an access token.

The token is a personal access token from are.na/settings with write access.
"Are.na Readings" can also be assigned to a gesture (it is listed under General).
[`INSTALL.md`](INSTALL.md) has the full steps, the folder for each kind of device, and tips for using it well.

## Privacy

- The access token is stored in `koreader/settings/arena-readings/arena.json` on the device and sent only to `api.are.na`. It is not part of this repository.
- Highlights and notes become comments on the article's block. Anyone who can see the block on Are.na can see them; keep the channel private if your notes are.
- An article that cannot be fetched from its site is asked for from the Wayback Machine and archive.ph, which learn its address (without its query string).
- Connections are HTTPS only, the certificate must name the host, and each request has size and time limits.

## Development

`sh tests/run.sh` runs the unit tests (LuaJIT).
`harness/run.sh` runs the plugin headlessly in KOReader's desktop build against a sandbox folder; see the comments at its top.

## Licence

AGPL-3.0-or-later, as KOReader. The reading list, article extraction and Are.na code come from [Woodland Journal](https://github.com/harshvardhaniimi/woodland-journal), a reading dashboard for KOReader with SimpleUI, by the same author.
