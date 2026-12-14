;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
(setq doom-theme 'doom-henna)

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type t)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "") ;; REDACTED for the public repo: set to your notes folder.
;; Must be an absolute path with no leading "~/", and must be set before org loads.


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `after!' block, otherwise Doom's defaults may override your settings. E.g.
;;
;;   (after! PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look up their documentation).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `use-package!' for configuring packages
;; - `after!' for running code after a package has loaded
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.

(add-hook 'window-setup-hook #'toggle-frame-maximized) ;; maximizes emacs window to fill screen

(setq confirm-kill-emacs nil) ;; supresses confirm to quit prompt

(add-to-list 'auto-mode-alist '("\\.org\\'" . org-mode)) ;; tells Emacs to open files ending in .org with org-mode

(add-hook 'window-setup-hook
          (lambda ()
            (set-frame-parameter nil 'alpha '(95 . 100)))) ;; sets transparency

;; org-directory is set at the top of this file, where it must be: it has to be
;; set before org loads. The duplicate that used to live here had a leading "~/"
;; in front of an absolute path, so it expanded to ~/Users/<you>/... and
;; pointed at a directory that does not exist.

(after! org
  (setq org-todo-keywords
        '((sequence "TODO(t)" "IN-PROGRESS(i)" "WAITING(w)" "|" "DONE(d)" "CANCELLED(c)" "IDEA(a)" "PROJ(p)" "HOLD(h)"))))

(setq org-lowest-priority ?Z) ;; sets Org Mode priorities A through Z

;; Enable custom time display
(setq org-display-custom-times t)

;; Set custom time format for timestamps
(setq org-time-stamp-custom-formats '("<%Y-%m-%d %a %I:%M %p>" . "<%Y-%m-%d %a %I:%M %p>"))

;; Change zoom step level amount to 10%
(setq text-scale-mode-step 1.1)

(defun my-custom-banner ()
  "Insert a centered custom ASCII banner."
  (let* ((banner '("
                        )@>
 <                    +@]
    @                 ] <
    #>               +  ]
    ) *           -     ]
 =)  ]@=-]* <   +     <
 ]    -    *    >    +-
    )    -   +    +-    #
)-   -   -     >   :>
*: @ *   )    +   -=
=  =@=>  }@  -*   >
*   @%) :@@@%[  -
+ : @@@]@@@@@+@>
 <+@@@@@@@@@@@@:                                                          >
<<@@@ @@@=@@@]                       --:*<<<)>=                  :)%@@[-   *}
 <@@@]  - )@@@ -:        <]>><**++*-:      #@@@@@@[>+=+=+%@@@@@@@@[-=++=@@@@@}*
     ]#@@=    :=@  =)            *]=+>>>=-: =@@@}]>>@%[#@][@<}@@@@@@@@@@@@@@@%@@@@@}+
     -@@  <%@#:@*  >%               =[]::**@@]@@=}@%]@@@)@%]@#*}}%@@@]*@@@@@@@@@@] )
     <+ ]@[>%}@  >}<:                =#%)]+}@[*+<+%%><@#<[@#[ > @@@    )@@@@@@@@@}
         -[@@}@%@)@-%<-}>++ --     >##[#@%#@-:}%]         *@>>%@+@:         @@@@@@>
         =@@#@>  *@]) >]++-<}<@@)@[%@%}-%##@>@            *%)@]@       [@@@@@@>  :*<
             @@@@   >  >>->    +[@[+  :=[[-         -==      <}@%@@%    %@@@@@@=
             <@@[%[[  %%]]  *)+: -=+==-:   =[)*)[}@@@@@})+   >>@@#]@= ]@@@@@=<
              <@@* }@@@@}[@%*-*   >@@@@@@@@@@><<)]-         =)]=@=@@@@@@@]=
                 <%>}=@*@@@@          >@@>@@}-             }]  ] @}]%@@)
                      %@]%<] >@#:      =[@[@@@@@}<          :@@<}<:@@@[
                      %@]@@@@@-]@]}@@}@@)}@}@@}    [@}] >}@@[@%@}
                           +#@*%[%)@-@[% @@@%@} =@]@@@)@@[@@%<#@@:
                           =>->%@@}@#@@@@<@@]@@#@@* -)@@@@@@@@)
                          -%#<      <              }<@   + }@@@@]:
                              +>>+                #    *}  >: ])::
                                                 : *+        :)
                                                 :}<    ]    [+
                                                  @  >=-   <%
                                                 <[*=  +<<
                                                 #   >:
                                                   @*
                                                )-
                                                                                      "))
         (max-width (apply 'max (mapcar #'string-width banner))) ; Find the widest line
         (buffer-width (window-width (get-buffer-window)))       ; Get the dashboard width
         (padding (max 0 (/ (- buffer-width max-width) 2))))     ; Calculate padding
    (dolist (line banner)
      (insert (make-string padding ? )) ; Add spaces for padding
      (insert line "\n"))))             ; Insert each line of the banner

(setq +doom-dashboard-functions
      (cons 'my-custom-banner
            (remove 'doom-dashboard-widget-banner +doom-dashboard-functions))
            )
(after! multiple-cursors
  (map! :nv "C->" #'mc/mark-next-like-this
        :nv "C-<" #'mc/mark-previous-like-this
        :nv "M->" #'mc/mark-all-like-this
        :nv "M-<" #'mc/unmark-next-like-this
        :nv "g l" #'mc/edit-lines))

(require 'org-crypt)
(org-crypt-use-before-save-magic)

(setq org-tags-exclude-from-inheritance '("crypt"))
(setq org-crypt-key nil) ;; Use symmetric encryption (i.e., password)

;; Optionally, auto-save all .org files before encryption
(setq org-crypt-disable-auto-save nil)

(after! org
  (defun my-show-agenda ()
    (interactive)
    (let ((agenda-frame (make-frame '((name . "org-agenda")))))
      (with-selected-frame agenda-frame
        (org-agenda-list)
        (switch-to-buffer "*Org Agenda*")
        (x-focus-frame agenda-frame)))))

;; Native macOS notifications for Org agenda appointments/TODOs
;; Based on Christian Tietze's approach:
;; https://christiantietze.de/posts/2019/12/emacs-notifications/
(after! org
  ;; Use the built-in appointment facility
  (require 'appt)
  (require 'subr-x)

  ;; Clear any stale appointments and configure how warnings are shown
  (setq appt-time-msg-list nil
        appt-display-interval 5          ; repeat every 5 minutes (set to nil to disable repeats)
        appt-message-warning-time 15     ; first warning 15 minutes before
        appt-display-mode-line nil       ; don't touch the modeline
        appt-display-format 'window)     ; delegate to our custom display function

  (defun my/org-send-notification (title msg)
    "Send a native macOS notification for Org using alerter, terminal-notifier, or AppleScript.

Prefers `alerter' if available, then `terminal-notifier', then falls back to AppleScript.
AppleScript is built into macOS so it should always work."
    (let ((alerter-path (executable-find "alerter"))
          (terminal-notifier-path (executable-find "terminal-notifier")))
      (cond
       (alerter-path
        ;; alerter supports -sender and -activate
        (start-process
         "org-appt-notification"
         nil
         alerter-path
         "-message" msg
         "-title" title
         "-sender" "org.gnu.Emacs"
         "-activate" "org.gnu.Emacs")
        (message "Sent notification via alerter: %s" title))
       (terminal-notifier-path
        ;; terminal-notifier uses simpler syntax
        (start-process
         "org-appt-notification"
         nil
         terminal-notifier-path
         "-message" msg
         "-title" title)
        (message "Sent notification via terminal-notifier: %s" title))
       ((featurep 'ns)  ; macOS Emacs
        ;; Fallback to AppleScript (built into macOS)
        (do-applescript
         (format "display notification \"%s\" with title \"%s\""
                 (replace-regexp-in-string "\"" "\\\"" msg)
                 (replace-regexp-in-string "\"" "\\\"" title)))
        (message "Sent notification via AppleScript: %s" title))
       (t
        (message "Warning: No notification method available")))))

  (defun my/org-appt-display-notification (min-to-app _new-time msg)
    "Display Org appointment MSG as a native macOS notification."
    (my/org-send-notification
     (if (numberp min-to-app)
         (format "Appointment in %s minutes" min-to-app)
       "Org appointment")
     (format "%s" msg)))

  ;; Tell `appt' to use our display function with custom warning time support
  (setq appt-disp-window-function #'my/org-appt-display-notification-with-custom-warn)

  ;; Custom function to get remind time from tags or properties
  (defun my/org-get-remind-time ()
    "Get reminder time in minutes from :remind-X: tag or :APPT_WARNTIME: property.
Returns the number of minutes, or nil if neither is set."
    (let ((tags (org-get-tags))
          (prop (org-entry-get nil "APPT_WARNTIME")))
      (cond
       (prop (string-to-number prop))  ; Property takes precedence
       (t (catch 'found
            (dolist (tag tags)
              (when (string-match "^remind-\\([0-9]+\\)$" tag)
                (throw 'found (string-to-number (match-string 1 tag)))))
            nil)))))

  ;; Store custom warning times for appointments (for DEADLINE items)
  (defvar my/org-appt-warning-times (make-hash-table :test 'equal)
    "Hash table storing custom warning times for appointments.
Key is (hour min message), value is warning time in minutes.")
  (defvar my/org-appt-notified (make-hash-table :test 'equal)
    "Hash table tracking which appointments have been notified.
Key is (hour min message), value is t if notified.")

  ;; Custom function to sync appointments including DEADLINE items and tag-based reminders
  (defun my/org-sync-appointments ()
    "Sync appointments from Org agenda, including DEADLINE items and :remind-X: tags.
Reads :remind-X: tags (or :APPT_WARNTIME: properties) and processes both SCHEDULED and DEADLINE items."
    (interactive)
    ;; Clear existing appointments and warning times
    (setq appt-time-msg-list nil)
    (clrhash my/org-appt-warning-times)
    (clrhash my/org-appt-notified)
    ;; Process SCHEDULED items (org-agenda-to-appt handles these and respects :APPT_WARNTIME:)
    ;; First, temporarily set properties from tags so org-agenda-to-appt can see them
    (dolist (file (org-agenda-files))
      (when (file-exists-p file)
        (with-current-buffer (find-file-noselect file)
          (org-map-entries
           (lambda ()
             (let ((remind-time (my/org-get-remind-time))
                   (has-scheduled (org-entry-get nil "SCHEDULED")))
               (when (and remind-time has-scheduled)
                 (let ((current-prop (org-entry-get nil "APPT_WARNTIME")))
                   (unless current-prop
                     (org-set-property "APPT_WARNTIME" (number-to-string remind-time)))))))
           nil 'file))))
    ;; Now call org-agenda-to-appt (it will see the properties we just set)
    (org-agenda-to-appt)
    ;; Also process DEADLINE items (org-agenda-to-appt doesn't handle these by default)
    (dolist (file (org-agenda-files))
      (when (file-exists-p file)
        (with-current-buffer (find-file-noselect file)
          (org-map-entries
           (lambda ()
             (let ((deadline (org-entry-get nil "DEADLINE")))
               (when deadline
                 (let ((time (org-time-string-to-time deadline))
                       (msg (org-get-heading t t t t t))
                       (remind-time (my/org-get-remind-time)))
                   (when (time-less-p nil time)
                     (let ((time-string (format-time-string "%H%M" time))
                           (appt-hour (string-to-number (substring time-string 0 2)))
                           (appt-min (string-to-number (substring time-string 2)))
                           (warn-min (or remind-time appt-message-warning-time)))
                       ;; Store the appointment with its custom warning time
                       (let ((appt-key (list appt-hour appt-min msg)))
                         (puthash appt-key warn-min my/org-appt-warning-times)
                         (add-to-list 'appt-time-msg-list (list (list appt-hour appt-min) msg))))))))
           nil 'file)))))
    (message "Appointments synced: %d events" (length appt-time-msg-list)))

  ;; Custom timer to check appointments with individual warning times
  (defvar my/org-appt-custom-timer nil
    "Timer for checking appointments with custom warning times.")

  ;; Function to check and notify for appointments with custom warning times
  (defun my/org-check-custom-appointments ()
    "Check appointments with custom warning times and send notifications."
    (let ((now (decode-time))
          (current-hour (nth 2 now))
          (current-min (nth 1 now)))
      (maphash
       (lambda (appt-key warn-min)
         (let ((appt-hour (car appt-key))
               (appt-min (cadr appt-key))
               (msg (caddr appt-key))
               (appt-time-minutes (+ (* appt-hour 60) appt-min))
               (current-time-minutes (+ (* current-hour 60) current-min))
               (warn-time-minutes (- appt-time-minutes warn-min))
               (already-notified (gethash appt-key my/org-appt-notified)))
           ;; Check if we're at the warning time (within 1 minute tolerance)
           (when (and (not already-notified)
                      (>= current-time-minutes warn-time-minutes)
                      (< current-time-minutes (+ warn-time-minutes 2)))
             (let ((min-to-app (- appt-time-minutes current-time-minutes)))
               (when (and (>= min-to-app 0) (<= min-to-app warn-min))
                 (my/org-appt-display-notification min-to-app nil msg)
                 (puthash appt-key t my/org-appt-notified))))))
       my/org-appt-warning-times)))

  ;; Override the display function - for items without custom warning times, use default
  (defun my/org-appt-display-notification-with-custom-warn (min-to-app _new-time msg)
    "Display Org appointment MSG as a native macOS notification.
For items with custom warning times, they're handled by the custom timer.
This function handles items without custom warning times (SCHEDULED items)."
    ;; Check if this appointment has a custom warning time
    (let ((has-custom nil))
      (maphash
       (lambda (key _val)
         (when (string= (caddr key) msg)
           (setq has-custom t)))
       my/org-appt-warning-times))
      ;; Only display if it doesn't have a custom warning time (those are handled by timer)
      (unless has-custom
        (my/org-appt-display-notification min-to-app _new-time msg))))

  ;; Activate appointment checking
  (appt-activate 1)
  ;; Also start custom timer for appointments with individual warning times (checks every minute)
  (when my/org-appt-custom-timer
    (cancel-timer my/org-appt-custom-timer))
  (setq my/org-appt-custom-timer (run-at-time nil 60 'my/org-check-custom-appointments))

  ;; Populate appointments from your Org agenda files now and keep them fresh
  (my/org-sync-appointments)
  (run-at-time "24:01" 3600 #'my/org-sync-appointments) ; refresh hourly
  (add-hook 'org-finalize-agenda-hook #'my/org-sync-appointments)
  ;; Auto-sync when saving org files
  (add-hook 'org-after-save-hook #'my/org-sync-appointments)

  ;; Debug/test functions
  (defun my/org-test-notification ()
    "Test the notification system by sending a test notification."
    (interactive)
    (message "Testing notification system...")
    (message "Alerter path: %s" (executable-find "alerter"))
    (message "Terminal-notifier path: %s" (executable-find "terminal-notifier"))
    (message "macOS Emacs: %s" (featurep 'ns))
    (my/org-send-notification "Test Notification" "This is a test from Emacs Org mode"))

  (defun my/org-show-appointments ()
    "Display current appointments in the message area."
    (interactive)
    (message "Current appointments: %s" appt-time-msg-list)
    (message "Appt activated: %s" appt-timer))

  (defun my/org-refresh-appointments ()
    "Manually refresh appointments from agenda."
    (interactive)
    (org-agenda-to-appt)
    (message "Appointments refreshed. Current list: %s" appt-time-msg-list)))

(use-package! org-roam
  :after org
  :custom
  (org-roam-directory "")) ;; REDACTED for the public repo: same path as org-directory.
;; NOTE: no (org-roam-setup) here on purpose. It is an obsolete alias for
;; `org-roam-db-autosync-enable', which calls `org-roam-db-sync' immediately.
;; Doom's +roam2 module already enables autosync lazily, and deliberately stubs
;; that initial sync out (modules/lang/org/contrib/roam2.el:39). Calling it
;; directly bypasses the stub, which would block Emacs startup for minutes
;; while it walks the Google Drive folder.
;;
;; The shell equivalent is `roam sync`, which also pre-warms this same database.
