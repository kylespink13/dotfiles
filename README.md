# dotfiles

Personal configuration. Absolute paths that identify a specific machine are
redacted here (look for `""` and `REDACTED`) — fill them in locally.

| Path | What it is |
|---|---|
| `doom/` | Doom Emacs config (`init.el`, `config.el`, `packages.el`, `custom.el`) |
| `roam/` | `roam` — a shell CLI for org-roam |
| `ghostty/` | Ghostty terminal config |
| `Latex/` | LaTeX templates and `commands.sty` |
| `Raycast Commands/` | Raycast script commands |
| `Wallpapers/` | Desktop wallpapers |
| `karabiner.json` | Karabiner-Elements keymap |

## roam

A shell front-end for [org-roam](https://www.orgroam.com/), so the whole
note-graph workflow is usable without touching Emacs.

```
roam ui                        open the graph in your browser (Ctrl-C to stop)
roam adopt [--dry-run]         give every note an ID so it appears in the graph
roam sync [--full]             update the note database
roam add <file.org> [title]    move a note into the notes folder and register it
roam new <title>               create an empty note
roam pdf <file.pdf> [title]    create a note that links to a PDF
roam pdf --find <words>        ...searching your PDFs by name instead
roam find <query>              list notes whose title matches
roam tags                      list every tag in use
roam link [from] [to]          add a link from one note to another
                               (no arguments: pick both from a list)
roam edit <query>              open a note in your running Emacs
roam doctor                    check that everything works
```

`roam ui` runs the real [org-roam-ui](https://github.com/org-roam/org-roam-ui)
behind a headless `emacs --daemon`, waits for the server, opens a browser, and
tears everything down on Ctrl-C. It uses its own server name, so it never
collides with an Emacs session you already have open.

PDFs are linked where they already live — `roam pdf` never moves or copies one.

The UI's **Open in Emacs** button is rewired to forward the note to the Emacs
you actually have on screen. Upstream it calls `find-file-noselect` in whichever
Emacs serves the UI, which here is the headless daemon — so the note would open
into an invisible window and vanish on exit. Set `ROAM_GUI_SERVER` in `local.sh`
if your editing session uses a server name other than `server`.

### Install

```sh
cp roam/roam ~/.local/bin/roam && chmod +x ~/.local/bin/roam
mkdir -p ~/.config/roam
cp roam/init.el roam/lib.el ~/.config/roam/
cp roam/local.sh.example ~/.config/roam/local.sh
$EDITOR ~/.config/roam/local.sh     # set the paths for this machine
roam doctor
```

`~/.config/roam/local.sh` is the only file holding machine-specific paths, and
it is deliberately not tracked here. The `roam` script sources it and exports
the values; `init.el` reads them from the environment.

### If the graph shows "a client-side exception has occurred"

The settings live in the browser's `localStorage`, and org-roam-ui merges the
saved copy *over* its defaults — so one bad colour is permanent, and nothing
server-side can clear it. The colour lookup

    highlightColors[nodeColour][visuals.backgroundColor](alpha)

is unguarded, so `""` or an unknown name makes every frame throw.

`roam ui` injects a guard that repairs such values before the app loads, so
this should fix itself. If it ever does not:

1. Open **http://localhost:35901/roam-diag.html** — it reports which saved
   colour is invalid and offers a one-click fix.
2. Failing that, the same page can reset the colour settings or clear
   everything.

That page is installed automatically on every `roam ui`, as is the guard,
because `doom sync` replaces the package's files.

### Notes

- org-roam only creates a *node* for a file that has a file-level `:ID:`. A
  folder of ID-less `.org` files indexes as zero nodes and graphs as nothing —
  `roam adopt` is what fixes that.
- Requires `fd`, `sqlite3`, `curl`, `lsof`; `fzf` is optional but makes
  `roam pdf --find` much nicer.
- If your notes sit in a cloud-sync folder that keeps files online-only,
  `roam sync` detects the placeholders with `stat` and skips them rather than
  hanging on an unreadable file. It prints which ones and how to fix it.
