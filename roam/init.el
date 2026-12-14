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

(with-eval-after-load 'org-roam-ui
  (setq
   ;; `org-roam-ui-get-theme' (org-roam-ui.el:622) evaluates
   ;; (face-background hl-line-face).  Under `emacs -Q' hl-line.el is neither
   ;; loaded nor autoloaded, so `hl-line-face' is void and the call is a hard
   ;; crash.  `org-roam-ui--update-theme' only reaches it when sync-theme is
   ;; non-nil and doom-themes--colors is unbound -- exactly our situation.
   ;; Pin an explicit palette instead.
   org-roam-ui-sync-theme nil
   org-roam-ui-custom-theme
   '((bg      . "#1E2029") (bg-alt  . "#282a36")
     (fg      . "#f8f8f2") (fg-alt  . "#6272a4")
     (red     . "#ff5555") (orange  . "#ffb86c")
     (yellow  . "#f1fa8c") (green   . "#50fa7b")
     (cyan    . "#8be9fd") (blue    . "#61bfff")
     (violet  . "#bd93f9") (magenta . "#ff79c6"))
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
              :override #'roam/open-node-in-gui))

(provide 'roam-init)
;;; init.el ends here
