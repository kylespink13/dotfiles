;;; lib.el --- elisp helpers for the `roam' CLI -*- lexical-binding: t; -*-
;;
;; Loaded after init.el by every `roam' subcommand.  Each entry point prints the
;; path it produced on stdout and nothing else, so the shell can capture it.

;;; Code:

(require 'subr-x)
(require 'seq)


;;; Utilities

(defun roam/out (fmt &rest args)
  "Print FMT with ARGS to stdout, newline-terminated."
  (princ (apply #'format fmt args))
  (terpri))

(defun roam/env (name)
  "Value of environment variable NAME, or nil if unset or empty.
Paths and titles reach us through the environment rather than being spliced
into --eval, so quoting never has to survive two parsers."
  (let ((v (getenv name)))
    (unless (or (null v) (string-empty-p v)) v)))

(defun roam/encrypted-p (file)
  (string-match-p "\\.\\(gpg\\|age\\)\\'" file))

(defun roam/assert-plain (file)
  "Refuse to touch an encrypted FILE.
`epa-file-disable' in init.el means this process sees ciphertext as plain
text; writing such a buffer back would destroy the note.  See init.el."
  (when (roam/encrypted-p file)
    (error "roam: encrypted notes cannot be edited by this tool: %s"
           (file-name-nondirectory file))))

(defun roam/title-from-file (file)
  "Derive a human title from FILE's name.
`default-file-name-coding-system' is utf-8-hfs (init.el), so em-dashes and
curly quotes arrive NFC-composed and survive intact."
  (file-name-base file))

(defun roam/slug-tag (s)
  "Coerce S into something Org will accept as a tag.
Org tags allow only [[:alnum:]_@#%], so everything else collapses to `_'."
  (let ((s (replace-regexp-in-string "[^[:alnum:]_@#%]+" "_" s)))
    (replace-regexp-in-string "\\`_+\\|_+\\'" "" s)))

(defun roam/file-title (file)
  "Return FILE's #+title, or nil."
  (with-temp-buffer
    (insert-file-contents file nil 0 4096)
    (goto-char (point-min))
    (when (re-search-forward "^#\\+title:[ \t]*\\(.+?\\)[ \t]*$" nil t)
      (match-string 1))))

(defun roam/unique-path (dir base ext)
  "Return DIR/BASE.EXT, appending \" (2)\", \" (3)\"... until unused."
  (let ((path (expand-file-name (concat base ext) dir))
        (n 1))
    (while (file-exists-p path)
      (setq n (1+ n)
            path (expand-file-name (format "%s (%d)%s" base n ext) dir)))
    path))


;;; Making a file into a node

(defun roam/ensure-file-id ()
  "Ensure the current buffer has a *file-level* :ID:.  Return it.

Deliberately avoids `org-id-get-create'.  That function acts on the entry at
point, and when a file begins with a heading, point-min *is* that heading --
so it tags the heading rather than the file, and a later run then adds a
second, file-level ID.  Org requires the file-level drawer to be the very
first thing in the buffer, so we can place it textually with confidence."
  (goto-char (point-min))
  (if (looking-at-p "[ \t]*:PROPERTIES:")
      (let ((end (save-excursion
                   (re-search-forward "^[ \t]*:END:[ \t]*$" nil t))))
        (if (save-excursion
              (re-search-forward "^[ \t]*:ID:[ \t]+\\(\\S-+\\)" end t))
            (match-string-no-properties 1)
          (let ((id (org-id-new)))
            (forward-line 1)
            (insert (format ":ID:       %s\n" id))
            id)))
    (let ((id (org-id-new)))
      (insert (format ":PROPERTIES:\n:ID:       %s\n:END:\n" id))
      id)))

(defun roam/ensure-node (file &optional title tags)
  "Idempotently give FILE a file-level :ID: and a #+title:, then index it.
Prints FILE.  See `roam/ensure-node-1' for the editing half."
  (let ((file (roam/ensure-node-1 file title tags)))
    ;; Index just this file rather than walking the whole (slow) vault.
    (org-roam-db-update-file file)
    (roam/out "%s" file)
    file))

(defun roam/ensure-node-1 (file &optional title tags)
  "Give FILE a file-level :ID: and a #+title: if it lacks them.  Return FILE.
Does not touch the database -- `roam/adopt' batches that.
TITLE defaults to FILE's base name.  TAGS is a list of strings, applied only
if the file has no #+filetags yet.  Safe to run repeatedly.

A file-level ID is not cosmetic: org-roam only creates a *node* for a file
that has one (`org-roam-db-insert-file-node'), so a vault of ID-less files
indexes as 0 nodes and graphs as nothing at all."
  (let ((file (expand-file-name file)))
    (roam/assert-plain file)
    (unless (file-exists-p file)
      (error "roam: no such file: %s" file))
    ;; Must genuinely visit the file: `org-id-add-location' errors with
    ;; "`org-id-get' expects a file-visiting buffer" in a temp buffer.
    (let ((buf (find-file-noselect file t)))
      (unwind-protect
          (with-current-buffer buf
            (org-with-wide-buffer
             (let ((id (roam/ensure-file-id)))
               (org-id-add-location id file))

             ;; #+title: -- org-roam already falls back to the filename
             ;; (`org-roam-db--file-title', org-roam-db.el:279), so this is a
             ;; nicety that makes the title survive a later rename.
             (goto-char (point-min))
             (unless (cdr (assoc "TITLE" (org-collect-keywords '("TITLE"))))
               (goto-char (point-min))
               (when (looking-at-p "[ \t]*:PROPERTIES:")
                 (re-search-forward "^[ \t]*:END:[ \t]*$" nil t)
                 (forward-line 1))
               (insert (format "#+title: %s\n"
                               (or title (roam/title-from-file file)))))

             (when (and tags
                        (not (cdr (assoc "FILETAGS" (org-collect-keywords '("FILETAGS"))))))
               (goto-char (point-min))
               (if (re-search-forward "^#\\+title:.*$" nil t)
                   (progn (end-of-line) (insert "\n"))
                 (goto-char (point-min)))
               (insert (format "#+filetags: :%s:\n"
                               (string-join (mapcar #'roam/slug-tag tags) ":")))))
            (let ((before-save-hook nil) (after-save-hook nil))
              (save-buffer)))
        (kill-buffer buf)))
    file))

(defun roam/adopt (listfile &optional dry-run)
  "Give every readable note in LISTFILE a file-level :ID: and #+title:.
With DRY-RUN, report what would change without writing anything.
Prints \"<changed> <total> <failed>\"."
  (let ((files (with-temp-buffer
                 (insert-file-contents listfile)
                 (seq-remove #'string-empty-p
                             (split-string (buffer-string) "\n"))))
        (changed 0) (failed 0) (total 0))
    (dolist (f files)
      (unless (roam/encrypted-p f)
        (setq total (1+ total))
        (condition-case err
            (let ((had-id (with-temp-buffer
                            (insert-file-contents f nil 0 2048)
                            (goto-char (point-min))
                            (and (looking-at-p "[ \t]*:PROPERTIES:")
                                 (re-search-forward "^[ \t]*:ID:[ \t]+\\S-" nil t)))))
              (unless had-id
                (setq changed (1+ changed))
                (unless dry-run (roam/ensure-node-1 f))))
          (error
           (setq failed (1+ failed))
           (message "roam: skipped %s (%s)"
                    (file-name-nondirectory f) (error-message-string err))))))
    (roam/out "%d %d %d" changed total failed)))


;;; Creating notes

(defun roam/new-note (title &optional tags body)
  "Create a new note called TITLE in the vault.  Print its path."
  (let ((file (roam/unique-path roam/dir title ".org")))
    (with-temp-file file
      (insert (format ":PROPERTIES:\n:ID:       %s\n:END:\n#+title: %s\n" (org-id-new) title))
      (when tags
        (insert (format "#+filetags: :%s:\n"
                        (string-join (mapcar #'roam/slug-tag tags) ":"))))
      (insert "\n")
      (when body (insert body)))
    (roam/ensure-node file title)))

(defun roam/pdf-tags (pdf)
  "Derive tags for PDF from its path.
OneDrive scans live under Past Courses/<year>/<term>/<course>/, so lift the
term and the course code out of that when present."
  (let ((tags (list "pdf")))
    (when (string-match "/Past Courses/[^/]+/\\([^/]+\\)/\\([^/]+\\)/" pdf)
      (let* ((term   (match-string 1 pdf))
             (course (match-string 2 pdf))
             ;; "MAE 93—Electric Racing" -> "MAE 93"
             (code   (car (split-string course "[—–-]" t "[ \t]+"))))
        (setq tags (append tags (list term (string-trim code))))))
    (mapcar #'roam/slug-tag tags)))

(defun roam/pdf-source (pdf)
  "A human \"<term> / <course>\" breadcrumb for PDF, or nil."
  (when (string-match "/Past Courses/[^/]+/\\([^/]+\\)/\\([^/]+\\)/" pdf)
    (format "%s / %s" (match-string 1 pdf) (match-string 2 pdf))))

(defun roam/pdf-note (pdf &optional title)
  "Create a meta note in the vault linking to PDF where it already lives.
PDF is never moved or copied.  Prints the new note's path."
  (let* ((pdf (expand-file-name pdf))
         (_ (unless (file-exists-p pdf) (error "roam: no such PDF: %s" pdf)))
         (title (or title (roam/title-from-file pdf)))
         (file (roam/unique-path roam/dir title ".org"))
         (source (roam/pdf-source pdf)))
    (with-temp-file file
      (insert (format ":PROPERTIES:\n:ID:       %s\n:END:\n" (org-id-new)))
      (insert (format "#+title: %s\n" title))
      (insert (format "#+filetags: :%s:\n\n"
                      (string-join (roam/pdf-tags pdf) ":")))
      ;; Deliberately no :ROAM_REFS: -- `org-roam-db-insert-refs' parses refs as
      ;; citekeys or URLs, and a file: ref yields warnings plus junk refs rows.
      ;; The body link is what the graph and org-roam-ui actually consume.
      (insert (format "* [[file:%s][%s]]\n" pdf title))
      (when source (insert (format "* Source :: %s\n" source)))
      ;; A bare bullet, so the first thing to do is type.
      (insert "* "))
    (roam/ensure-node file title)))


;;; Linking

(defun roam/node-by-title (query)
  "Find exactly one node whose title matches QUERY, else error helpfully."
  (let* ((rows (org-roam-db-query
                [:select [id title file] :from nodes
                 :where (like (downcase title) $s1)]
                (concat "%" (downcase query) "%"))))
    (cond
     ((null rows) (error "roam: no note matching %S" query))
     ((= 1 (length rows)) (car rows))
     ;; Prefer an exact title match before complaining about ambiguity.
     ((seq-find (lambda (r) (string= (downcase (nth 1 r)) (downcase query))) rows))
     (t (error "roam: %S matches %d notes:\n%s"
               query (length rows)
               (mapconcat (lambda (r) (concat "  " (nth 1 r))) rows "\n"))))))

(defun roam/list-nodes ()
  "Print every node as ID<TAB>TITLE<TAB>FILE.
Done here rather than with sqlite3 because emacsql stores strings prin1'd,
so a shell client would have to unpick the quoting itself."
  (dolist (r (org-roam-db-query [:select [id title file] :from nodes]))
    (princ (format "%s\t%s\t%s\n"
                   (nth 0 r)
                   (replace-regexp-in-string "[\t\n]" " " (or (nth 1 r) ""))
                   (nth 2 r)))))

(defun roam/link-by-id (from-id to-id)
  "Append a link to TO-ID at the end of the note holding FROM-ID."
  (when (string= from-id to-id)
    (error "roam: cannot link a note to itself"))
  (let* ((src (car (org-roam-db-query
                    [:select [id title file] :from nodes :where (= id $s1)] from-id)))
         (dst (car (org-roam-db-query
                    [:select [id title file] :from nodes :where (= id $s1)] to-id))))
    (unless src (error "roam: no note with id %s" from-id))
    (unless dst (error "roam: no note with id %s" to-id))
    (let ((file (nth 2 src)))
      (roam/assert-plain file)
      (let ((buf (find-file-noselect file t)))
        (unwind-protect
            (with-current-buffer buf
              (org-with-wide-buffer
               (goto-char (point-max))
               (unless (bolp) (insert "\n"))
               (insert (format "* [[id:%s][%s]]\n" (nth 0 dst) (nth 1 dst))))
              (let ((before-save-hook nil) (after-save-hook nil))
                (save-buffer)))
          (kill-buffer buf)))
      (org-roam-db-update-file file)
      (roam/out "linked  %s" (nth 1 src))
      (roam/out "     ->  %s" (nth 1 dst)))))

(defun roam/link (from to)
  "Append a link to node TO at the end of node FROM.  Both are title queries."
  (let* ((src (roam/node-by-title from))
         (dst (roam/node-by-title to))
         (file (nth 2 src)))
    (when (string= (nth 0 src) (nth 0 dst))
      (error "roam: cannot link a note to itself"))
    (roam/assert-plain file)
    (let ((buf (find-file-noselect file t)))
      (unwind-protect
          (with-current-buffer buf
            (org-with-wide-buffer
             (goto-char (point-max))
             (unless (bolp) (insert "\n"))
             (insert (format "* [[id:%s][%s]]\n" (nth 0 dst) (nth 1 dst))))
            (let ((before-save-hook nil) (after-save-hook nil))
              (save-buffer)))
        (kill-buffer buf)))
    (org-roam-db-update-file file)
    (roam/out "linked %s -> %s" (nth 1 src) (nth 1 dst))
    (roam/out "%s" file)))


;;; Sync
;;
;; Google Drive content reads on de-hydrated (cloud-only) files block in
;; UNINTERRUPTIBLE I/O -- measured: `timeout 20 head -c 1' could not kill the
;; process.  So the shell classifies files first using stat(2) block counts,
;; which is pure metadata and cannot block, and hands us only the readable ones.
;; We override `org-roam-list-files' with exactly that set.

(defun roam/sync (listfile &optional force)
  "Index the newline-separated absolute paths in LISTFILE.
With FORCE, rebuild the database from scratch."
  (let ((files (with-temp-buffer
                 (insert-file-contents listfile)
                 (seq-remove #'string-empty-p
                             (split-string (buffer-string) "\n")))))
    (advice-add 'org-roam-list-files :override
                (lambda (&rest _) files)
                '((name . roam/pinned-file-list)))
    (unwind-protect
        (org-roam-db-sync force)
      (advice-remove 'org-roam-list-files 'roam/pinned-file-list))
    (roam/out "%d" (caar (org-roam-db-query [:select (funcall count *) :from nodes])))))

(provide 'roam-lib)
;;; lib.el ends here
