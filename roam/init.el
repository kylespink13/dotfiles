;;; init.el --- isolated Emacs environment for the `roam' CLI -*- lexical-binding: t; -*-
;;
;; Loaded by every `roam' subcommand as:
;;   /opt/homebrew/bin/emacs -Q -l ~/.config/roam/init.el ...
;;
;; Deliberately does NOT load Doom.  This file is the single source of truth for
;; which notes directory and which database the CLI touches, so that `roam sync'
;; and `roam ui' can never disagree.
;;
;; NOTE: the Emacs binary must always be named by absolute path.  ~/.zshrc:8
;; aliases `emacs' to `emacsclient -c -a emacs', so a bare `emacs --batch' dies
;; with "unrecognized option '--batch'".

;;; Code:

(prefer-coding-system 'utf-8)
;; macOS hands us NFD-decomposed filenames.  utf-8-hfs normalizes to NFC, which
;; is what keeps em-dashes and curly quotes intact when we derive a note title
;; from a filename like "ENGR 54 Discussion 3—Bragg's Law.org".
(setq default-file-name-coding-system 'utf-8-hfs)

;; Machine-specific paths arrive through the environment, exported by the
;; `roam' script from ~/.config/roam/local.sh.  Keeping them out of this file
;; is what lets it live in a public dotfiles repo.
(defun roam/required-env (name what)
  (let ((v (getenv name)))
    (when (or (null v) (string-empty-p v))
      (error "roam: %s is not set (%s).
This file is meant to be loaded by the `roam' command, which exports it from
~/.config/roam/local.sh.  Copy local.sh.example there if it is missing" name what))
    v))

(defconst roam/straight-dir
  (file-name-as-directory (roam/required-env "ROAM_STRAIGHT" "the package directory"))
  "Doom's straight build directory.  `roam doctor' warns if this disappears.")

(defconst roam/state-dir (expand-file-name "~/.local/state/roam/"))
(make-directory roam/state-dir t)


;;; Load path

(unless (file-directory-p roam/straight-dir)
  (error "roam: package directory is missing: %s
Run `doom sync' in a terminal, then try again" roam/straight-dir))

(dolist (d (directory-files roam/straight-dir t "\\`[^.]"))
  (when (file-directory-p d)
    (add-to-list 'load-path d)))

;; Emacs 29.4 bundles org 9.6; straight has 9.7.11.  `add-to-list' above appends
;; in directory order, which is not enough to win against the built-in lisp
;; directory, so push org explicitly to the front.
(push (expand-file-name "org" roam/straight-dir) load-path)


;;; Never prompt, never hang
;;
;; This process has no user attached.  Anything that would block on input is a
;; bug, and we want it to surface as an error rather than deadlock a script.

(setq make-backup-files nil
      create-lockfiles nil
      auto-save-default nil
      auto-save-list-file-prefix nil
      ;; No git stat() storms against Google Drive.
      vc-handled-backends nil
      enable-local-variables nil
      enable-dir-local-variables nil
      ;; The element cache is a liability in short-lived batch processes and a
      ;; source of spurious warnings.
      org-element-use-cache nil
      org-startup-folded nil
      inhibit-startup-screen t)

;; gpg defence, layer 1.  The user keeps org-crypt'd `.org.gpg' notes.  With
;; epa-file active, merely visiting one blocks forever on a pinentry prompt that
;; nobody can answer.  Disabling it makes such a file read as raw ciphertext --
;; harmless, and never blocking.
(require 'epa-file)
(epa-file-disable)

(fset 'y-or-n-p    (lambda (prompt &rest _) (error "roam: unexpected prompt: %s" prompt)))
(fset 'yes-or-no-p (lambda (prompt &rest _) (error "roam: unexpected prompt: %s" prompt)))

(require 'org)
(require 'org-id)
(require 'org-roam)


;;; The vault

(defconst roam/dir
  (file-name-as-directory (roam/required-env "ROAM_DIR" "your notes folder"))
  "The notes directory.  Nothing here copies or relocates its contents.")

(defconst roam/db
  (roam/required-env "ROAM_DB" "the database")
  "Shared with the Doom GUI on purpose, so both show the same graph.
Concurrency is safe: emacsql sets SQLite busy_timeout to 20s on every
connection (emacsql-sqlite.el:94).")

(setq org-directory               roam/dir
      org-roam-directory          roam/dir
      org-roam-db-location        roam/db
      org-roam-database-connector 'sqlite-builtin
      org-roam-db-gc-threshold    most-positive-fixnum
      org-roam-v2-ack             t
      ;; Keep our own id locations file so the CLI never stomps Doom's.
      org-id-locations-file       (expand-file-name "org-id-locations" roam/state-dir)
      ;; gpg defence, layer 2.  `org-roam--list-files-search-globs'
      ;; (org-roam.el:302) unconditionally appends "*.org.gpg" and "*.org.age"
      ;; to every glob set, and the external-command paths (find/fd/rg -- the
      ;; default) return those matches straight through
      ;; `org-roam--shell-command-files' without ever consulting
      ;; `org-roam-file-p'.  So `org-roam-file-exclude-regexp' is silently
      ;; ignored unless we force the elisp lister, which is the only code path
      ;; that honours it (org-roam.el:336).
      ;;
      ;; Cheap here: this volume answers directory listings from local metadata
      ;; in ~11ms.  It is *content* reads that are expensive, not listing.
      org-roam-list-files-commands nil
      org-roam-file-exclude-regexp '("\\.gpg\\'" "\\.age\\'" "/\\."))

;; gpg defence, layer 3.  Belt and braces, in case anything later re-enables the
;; external file-search commands.
(advice-add 'org-roam-list-files :filter-return
            (lambda (files)
              (seq-remove (lambda (f)
                            (string-match-p "\\.\\(gpg\\|age\\)\\'" f))
                          files))
            '((name . roam/strip-encrypted)))


;;; org-roam-ui

;; Theme.
;;
;; org-roam-ui's frontend needs the FULL doom palette -- the 25 keys that
;; `org-roam-ui--update-theme' (org-roam-ui.el:554) takes off the front of
;; `doom-themes--colors': bg, bg-alt, base0..base8, fg, fg-alt, grey, red,
;; green, teal, blue, cyan, orange, yellow, magenta, violet, dark-blue,
;; dark-cyan.  The 12-colour list in the `org-roam-ui-custom-theme' docstring
;; is NOT sufficient: nodeColor reads one of the missing keys, gets undefined,
;; and the page dies with "a[...][...] is not a function".
;;
;; Loading doom-themes here also makes the graph match the editor, and it
;; dodges the other trap: the non-doom fallback `org-roam-ui-get-theme'
;; (org-roam-ui.el:622) evaluates (face-background hl-line-face), and under
;; `emacs -Q' hl-line.el is never loaded, so that symbol is void.
(defconst roam/ui-theme-loaded
  (let ((theme (intern (or (getenv "ROAM_UI_THEME") "doom-one"))))
    (and (require 'doom-themes nil t)
         (ignore-errors (load-theme theme t) t)
         (boundp 'doom-themes--colors)))
  "Non-nil when a doom theme supplied a complete palette.")

(with-eval-after-load 'org-roam-ui
  (setq
   org-roam-ui-sync-theme roam/ui-theme-loaded
   ;; Fallback for machines without doom-themes: a complete 25-key palette,
   ;; not the abridged 12 the docstring suggests.
   org-roam-ui-custom-theme
   (unless roam/ui-theme-loaded
     '((bg . "#21272e") (bg-alt . "#1B1F23")
       (base0 . "#10151a") (base1 . "#181A1F") (base2 . "#1B1F23")
       (base3 . "#262D35") (base4 . "#282C34") (base5 . "#2c313a")
       (base6 . "#3B4048") (base7 . "#495162") (base8 . "#606F73")
       (fg . "#f8f8f0") (fg-alt . "#6B717D") (grey . "#737c8c")
       (red . "#e74c3c") (green . "#53df83") (teal . "#1abc9c")
       (blue . "#56b5c2") (cyan . "#56b6c2") (orange . "#e67e22")
       (yellow . "#ECBE7B") (magenta . "#FFB8D1") (violet . "#C5A3FF")
       (dark-blue . "#2257A0") (dark-cyan . "#2e4a54")))
   ;; The shell opens the browser, but only after polling for readiness.
   ;; Letting Emacs call browse-url here races the HTTP server coming up.
   org-roam-ui-open-on-start nil
   ;; post-command-hook never fires in a daemon with no frame, so follow-mode
   ;; would be dead weight.
   org-roam-ui-follow nil
   org-roam-ui-update-on-save nil)

  ;; Make the UI's "Open in Emacs" button do something visible.
  ;;
  ;; `org-roam-ui--on-msg-open-node' (org-roam-ui.el:230) calls
  ;; find-file-noselect + split-window-horizontally, i.e. it opens the note
  ;; inside whatever Emacs is serving the UI. That is this daemon, which has
  ;; no frame -- so the note opens into an invisible window and is discarded
  ;; when the daemon exits. Forward the request to the user's real Emacs.
  (defun roam/open-node-in-gui (data)
    "Open the node described by DATA in the user's own Emacs."
    (let* ((id (alist-get 'id data))
           (node (ignore-errors (org-roam-node-from-id id))))
      (if (not node)
          (message "roam: no node with id %s" id)
        (let* ((file (org-roam-node-file node))
               (pos (or (org-roam-node-point node) 1))
               (line (condition-case nil
                         (with-temp-buffer
                           (insert-file-contents file)
                           (goto-char (min pos (point-max)))
                           (line-number-at-pos))
                       (error 1)))
               (client (or (getenv "ROAM_EMACSCLIENT") "emacsclient"))
               (server (or (getenv "ROAM_GUI_SERVER") "server")))
          ;; -n: return immediately instead of waiting for the user to finish.
          (if (zerop (call-process client nil nil nil
                                   "-s" server "-n"
                                   (format "+%d" line) file))
              ;; Bring the editor forward; the click happened in a browser.
              (call-process "open" nil nil nil "-a" "Emacs")
            ;; No server running (Emacs closed, or a different server name):
            ;; hand the file to the GUI app directly.
            (message "roam: no Emacs server named %S; falling back to open(1)" server)
            (call-process "open" nil nil nil "-a" "Emacs" file))))))

  (advice-add 'org-roam-ui--on-msg-open-node
              :override #'roam/open-node-in-gui)

  ;; Forbid caching of the served assets.
  ;;
  ;; simple-httpd sends Last-Modified and an ETag but no Cache-Control, so a
  ;; browser is free to apply heuristic freshness and serve index.html from
  ;; cache WITHOUT revalidating.  That silently defeats any edit to the page
  ;; (such as the sanitising guard `roam ui' injects), and makes "reload" and
  ;; "hard reload" behave differently for no visible reason.
  (defun roam/no-store-headers (args)
    (if (> (length args) 2)
        (append (seq-take args 3)
                (list :Cache-Control "no-store, must-revalidate")
                (seq-drop args 3))
      args))
  (advice-add 'httpd-send-header :filter-args #'roam/no-store-headers)

  ;; Push the theme on connect.
  ;;
  ;; `org-roam-ui--ws-on-open' (org-roam-ui.el:201) sends only "variables" and
  ;; "graphdata" -- never "theme".  Upstream, the theme is sent exclusively by
  ;; the interactive `org-roam-ui-sync-theme' command (org-roam-ui.el:718),
  ;; which nobody runs here because there is no interactive Emacs.  The page
  ;; therefore falls back to a built-in palette, and if nodeColor looks up a
  ;; key that palette lacks it throws
  ;;   TypeError: a[...][...] is not a function
  ;; and Next.js reports "a client-side exception has occurred".
  ;;
  ;; Sending a known-complete palette on every connect makes the colours
  ;; deterministic instead of depending on the frontend's defaults.
  (defun roam/send-theme-on-open (&rest _)
    (ignore-errors
      (websocket-send-text
       org-roam-ui-ws-socket
       (json-encode `((type . "theme")
                      (data . ,(org-roam-ui--update-theme)))))))

  ;; Off by default: upstream never sends a theme on connect, and the frontend
  ;; handles a "theme" message by REPLACING its colour palette
  ;; (index.js: case "theme": setEmacsTheme(["custom", data])).  The page's
  ;; highlight-colour table is built over a fixed list of Chakra tokens
  ;; ("white", "gray.500", "red.500", ...), so a palette that lacks those
  ;; names makes every lookup resolve to undefined and the graph dies with
  ;;   TypeError: a[...][...] is not a function   at nodeColor
  ;; Set ROAM_UI_SEND_THEME=1 to opt in.
  (when (equal (getenv "ROAM_UI_SEND_THEME") "1")
    (advice-add 'org-roam-ui--ws-on-open :after #'roam/send-theme-on-open)))

(provide 'roam-init)
;;; init.el ends here
