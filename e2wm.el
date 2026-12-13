;;; e2wm.el --- Lightweight modern window manager for Emacs (v2) -*- lexical-binding: t; -*-

;; Copyright (C) 2010-2024 Masashi Sakurai
;; Copyright (C) 2026 Tim Lee <hwiorn@gmail.com>

;; Author: Tim Lee <hwiorn@gmail.com> (forked & modernized from kiwanami/emacs-window-manager)
;; Version: 2.0.0
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0"))
;; Keywords: frames, windows, layout, convenience
;; URL: https://github.com/hwiorn/emacs-window-manager

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; Modernized, lightweight fork of `e2wm' built on `wlf-ng' and native
;; Emacs 29+/31+ primitives (`tab-bar-mode', `display-buffer-alist',
;; `window-parameter', `project.el').
;;
;; Obsolete Emacs 23/24 pieces (`cl', `defadvice' on `switch-to-buffer',
;; hand-rolled file tree/history/clock/top/dashboard, `monky', `dsvn')
;; have been removed in favor of modern Emacs packages (`dired-sidebar`,
;; `treemacs`, `imenu-list`, `vterm`/`eat`/`eshell`, `magit` v3/v4,
;; `vertico`/`consult`).

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'wlf-ng)

(defgroup e2wm nil
  "Lightweight modern window manager built on `wlf-ng'."
  :group 'windows
  :prefix "e2wm-")

(defcustom e2wm-default-perspective 'code
  "Perspective activated by `e2wm-start-management'."
  :type 'symbol
  :group 'e2wm)

(defcustom e2wm-sub-buffer-regexp
  (rx bos "*" (or "Help*" "Warnings*" "Compile-Log*" "Backtrace*"
                  "compilation*" "grep*" "Occur*" "xref*"
                  "Flymake" "eldoc*" "vterm*" "vtermrs*" "eat*" "eshell*"
                  "vtermrs-sessions*" "vtermrs-detached-list*"
                  "vtermrs-detached:"))
  "Regexp of secondary/ephemeral buffers routed to the `sub' slot."
  :type 'regexp
  :group 'e2wm)

(defcustom e2wm-sub-modes
  '(help-mode compilation-mode grep-mode occur-mode
              flymake-diagnostics-buffer-mode
              eshell-mode vterm-mode vtermrs-mode eat-mode)
  "Major modes routed to the `sub' slot in addition to `e2wm-sub-buffer-regexp'."
  :type '(repeat symbol)
  :group 'e2wm)

(defcustom e2wm-protected-buffer-regexp
  (rx bos "*" (or "Ediff" "Org Agenda*" "Password-Store"
                  "Group" "Server" "Gnus " "Summary " "Article "
                  "EMMS" "Emms"
                  "LV*" "edebug" "Embark Actions*" "Which-Key*" "transient*"
                  "gud-" "locals of " "stack frames of " "breakpoints of "
                  "input/output of " "disassembly of " "registers of "
                  "threads of " "memory of " "dape-"))
  "Regexp of buffers that own their own window layout (GDB/LLDB/Dape/Ediff/Apps).
The generic `sub' slot rule never hijacks buffers matching this regexp."
  :type 'regexp
  :group 'e2wm)

(cl-defstruct (e2wm-perspective (:constructor e2wm-perspective--create))
  "Definition of a named e2wm perspective."
  name
  title
  recipe
  slots
  display-rules
  on-activate
  on-deactivate)

(defvar e2wm--perspectives (make-hash-table :test 'eq)
  "Registry of defined perspectives keyed by symbol.")

(defvar e2wm--wm-perspectives (make-hash-table :test 'equal)
  "Map `wlf-ng-wm' ID to its active perspective symbol (per tab/frame).")

(defvar e2wm--display-rules nil
  "List of `display-buffer-alist' entries installed by `e2wm-mode'.")

;;; Perspective Registry

;;;###autoload
(cl-defun e2wm-define-perspective (name &key title recipe slots display-rules
                                       on-activate on-deactivate)
  "Register a perspective named NAME.
TITLE is a human-readable label.  RECIPE and SLOTS are passed to
`wlf-ng-layout'.  DISPLAY-RULES is an optional list of extra
`display-buffer-alist' entries active while NAME is selected.
ON-ACTIVATE receives the `wlf-ng-wm' instance."
  (declare (indent 1))
  (puthash name
           (e2wm-perspective--create
            :name name
            :title (or title (capitalize (symbol-name name)))
            :recipe recipe
            :slots slots
            :display-rules display-rules
            :on-activate on-activate
            :on-deactivate on-deactivate)
           e2wm--perspectives)
  (when (bound-and-true-p e2wm-mode)
    (e2wm--install-display-rules)))

(defun e2wm-current-perspective (&optional frame)
  "Return the active perspective symbol for the current tab or FRAME, or nil."
  (when-let* ((wm (wlf-ng-current-wm frame)))
    (gethash (wlf-ng-wm-id wm) e2wm--wm-perspectives)))

(defun e2wm--guard-rule-for-perspective (pst-name rule)
  "Wrap `display-buffer-alist' RULE so it only matches when PST-NAME is active."
  (let ((cond-fn (car rule))
        (rest (cdr rule)))
    (cons (lambda (buf action)
            (and (eq (e2wm-current-perspective) pst-name)
                 (cond
                  ((functionp cond-fn) (funcall cond-fn buf action))
                  ((stringp cond-fn)
                   (let ((name (if (bufferp buf) (buffer-name buf) buf)))
                     (and (stringp name) (string-match-p cond-fn name))))
                  (t nil))))
          rest)))

(defun e2wm--make-sub-display-rule ()
  "Build default `sub' slot rule (regexp + major-mode), skipping protected buffers."
  (let* ((matcher (list :regexp e2wm-sub-buffer-regexp :modes e2wm-sub-modes))
         (base (wlf-ng-make-display-rule matcher 'sub))
         (base-cond (car base)))
    (cons (lambda (buf action)
            (let ((name (if (bufferp buf) (buffer-name buf) buf)))
              (and (not (and (stringp name)
                             (string-match-p e2wm-protected-buffer-regexp name)))
                   (funcall base-cond buf action))))
          (cdr base))))

(defun e2wm--make-display-rules ()
  "Return `display-buffer-alist' entries managed by `e2wm-mode'.
Includes perspective-guarded `:display-rules' for all registered perspectives
so multiple tabs/frames can run different perspectives simultaneously."
  (let (rules)
    (maphash (lambda (pst-name pst)
               (dolist (rule (e2wm-perspective-display-rules pst))
                 (push (e2wm--guard-rule-for-perspective pst-name rule) rules)))
             e2wm--perspectives)
    (append (nreverse rules)
            (list (e2wm--make-sub-display-rule)))))

(defun e2wm--install-display-rules ()
  "Install `e2wm' slot routing rules at the front of `display-buffer-alist'."
  (e2wm--remove-display-rules)
  (setq e2wm--display-rules (e2wm--make-display-rules))
  (dolist (rule (reverse e2wm--display-rules))
    (push rule display-buffer-alist)))

(defun e2wm--remove-display-rules ()
  "Remove `e2wm' slot routing rules from `display-buffer-alist'."
  (dolist (rule e2wm--display-rules)
    (setq display-buffer-alist (delq rule display-buffer-alist)))
  (setq e2wm--display-rules nil))

(defun e2wm--reassert-rules-after-popper ()
  "Keep `e2wm' predicate rules ahead of `popper' when `popper-mode' toggles."
  (when (bound-and-true-p e2wm-mode)
    (e2wm--install-display-rules)))

(declare-function dired-get-file-for-visit "dired")

(defun e2wm--dired-find-file-in-main (orig-fn &rest args)
  "Open regular files from the `tree' slot into `main' (VS Code Explorer style).
Works for both `dired-find-file' and `dired-sidebar-find-file'.
Directories continue to open inside the `tree' slot."
  (let* ((win (selected-window))
         (wm (and (bound-and-true-p e2wm-mode)
                  (eq (window-parameter win 'wlf-ng-slot) 'tree)
                  (wlf-ng-current-wm)))
         (file (and wm
                    (wlf-ng-slot-defined-p wm 'main)
                    (or (and (stringp (car args)) (car args))
                        (and (fboundp 'dired-get-file-for-visit)
                             (ignore-errors (dired-get-file-for-visit)))))))
    (if (and file (not (file-directory-p file)))
        (let ((buf (find-file-noselect file)))
          (wlf-ng-set-buffer wm 'main buf t))
      (apply orig-fn args))))

;;;###autoload
(define-minor-mode e2wm-mode
  "Global minor mode enabling `e2wm' declarative slot routing."
  :global t
  :lighter " e2wm"
  :group 'e2wm
  (if e2wm-mode
      (progn
        (e2wm--install-display-rules)
        (add-hook 'popper-mode-hook #'e2wm--reassert-rules-after-popper)
        (advice-add 'dired-find-file :around #'e2wm--dired-find-file-in-main)
        (advice-add 'dired-sidebar-find-file :around #'e2wm--dired-find-file-in-main))
    (remove-hook 'popper-mode-hook #'e2wm--reassert-rules-after-popper)
    (advice-remove 'dired-find-file #'e2wm--dired-find-file-in-main)
    (advice-remove 'dired-sidebar-find-file #'e2wm--dired-find-file-in-main)
    (e2wm--remove-display-rules)))

;;; Modern Helper Buffers (with built-in fallbacks)

(defcustom e2wm-allow-remote-io nil
  "When nil, avoid blocking `project-current'/`dired' I/O on TRAMP remote paths."
  :type 'boolean
  :group 'e2wm)

(defun e2wm--project-root-dir ()
  "Return current project root directory, or `default-directory'.
Avoids blocking `project-current' VC probes on TRAMP remote directories
when `e2wm-allow-remote-io' is nil."
  (if (and (not e2wm-allow-remote-io) (file-remote-p default-directory))
      (expand-file-name "~")
    (if-let* ((proj (and (fboundp 'project-current) (project-current))))
        (if (fboundp 'project-root)
            (project-root proj)
          default-directory)
      default-directory)))

(defcustom e2wm-code-tree-function #'e2wm--open-tree-buffer
  "Function returning a buffer for the `tree' slot in `code' perspective."
  :type 'function
  :group 'e2wm)

(defcustom e2wm-code-sub-function #'e2wm--open-sub-buffer
  "Function returning a buffer for the `sub' slot in `code' perspective."
  :type 'function
  :group 'e2wm)

(defcustom e2wm-code-outline-function #'e2wm--open-outline-buffer
  "Function returning a buffer for the `outline' slot in `code' perspective."
  :type 'function
  :group 'e2wm)

(declare-function dired-sidebar-get-or-create-buffer "dired-sidebar")

(defun e2wm--safe-local-dir (dir)
  "Return DIR if it is an existing local directory (or allowed remote), else `~'."
  (if (and (stringp dir)
           (or e2wm-allow-remote-io (not (file-remote-p dir)))
           (file-directory-p dir))
      dir
    (expand-file-name "~")))

(defun e2wm--open-tree-buffer ()
  "Return a VS Code-style explorer buffer (`dired-sidebar' or `dired') for `tree'.
Skips blocking remote TRAMP or deleted directories."
  (let ((dir (e2wm--safe-local-dir (e2wm--project-root-dir))))
    (if (and (require 'dired-sidebar nil t)
             (fboundp 'dired-sidebar-get-or-create-buffer))
        (or (ignore-errors (dired-sidebar-get-or-create-buffer dir))
            (dired-noselect dir))
      (dired-noselect dir))))

(defun e2wm--open-sub-buffer ()
  "Return an existing terminal/compilation buffer or `*scratch*' for `sub'."
  (or (cl-find-if (lambda (b)
                    (string-match-p
                     (rx bos "*" (or "vterm" "vtermrs" "eat" "eshell" "compilation"))
                     (buffer-name b)))
                  (buffer-list))
      (get-buffer-create "*scratch*")))

(declare-function imenu-list-get-buffer-create "imenu-list")
(declare-function imenu-list-update-safe "imenu-list")

(defun e2wm--open-outline-buffer ()
  "Return an outline/imenu buffer for the `outline' slot without blocking UI.
Uses `imenu-list' against the `main' slot buffer when installed, deferring
expensive symbol parsing to an idle timer in interactive sessions."
  (if (require 'imenu-list nil t)
      (let* ((wm (wlf-ng-current-wm))
             (main-buf (and wm (wlf-ng-get-buffer wm 'main)))
             (src-buf (if (buffer-live-p main-buf) main-buf (current-buffer)))
             (buf (imenu-list-get-buffer-create)))
        (if noninteractive
            (with-current-buffer src-buf
              (ignore-errors (imenu-list-update-safe)))
          (run-with-idle-timer
           0.05 nil
           (lambda (b)
             (when (buffer-live-p b)
               (with-current-buffer b
                 (ignore-errors (imenu-list-update-safe)))))
           src-buf))
        buf)
    (or (get-buffer "*Ilist*")
        (get-buffer-create "*e2wm-outline*"))))

;;; Perspective Activation & Interactive Commands

;;;###autoload
(defun e2wm-activate-perspective (name)
  "Activate registered perspective NAME and return its `wlf-ng-wm'."
  (interactive
   (list (intern (completing-read "Perspective: "
                                  (hash-table-keys e2wm--perspectives) nil t))))
  (let ((pst (gethash name e2wm--perspectives)))
    (unless pst
      (user-error "e2wm: unknown perspective `%s'" name))
    (when-let* ((prev-name (e2wm-current-perspective))
                (prev (gethash prev-name e2wm--perspectives))
                (deact (e2wm-perspective-on-deactivate prev)))
      (funcall deact))
    (when-let* ((old-wm (wlf-ng-detach-current)))
      (remhash (wlf-ng-wm-id old-wm) e2wm--wm-perspectives))
    (if e2wm-mode
        (e2wm--install-display-rules)
      (e2wm-mode 1))
    (let ((wm (wlf-ng-layout (e2wm-perspective-recipe pst)
                             (e2wm-perspective-slots pst))))
      (puthash (wlf-ng-wm-id wm) name e2wm--wm-perspectives)
      (when-let* ((act (e2wm-perspective-on-activate pst)))
        (funcall act wm))
      wm)))

;;;###autoload
(defun e2wm-start-management (&optional perspective)
  "Start `e2wm' management with PERSPECTIVE (default `e2wm-default-perspective')."
  (interactive)
  (e2wm-activate-perspective (or perspective e2wm-default-perspective)))

(defvar e2wm--last-main-slots)
(defvar e2wm--slot-active-view)

(defun e2wm--prune-wm-state (wm-id)
  "Remove per-WM state entries for WM-ID from internal tables."
  (remhash wm-id e2wm--wm-perspectives)
  (remhash wm-id e2wm--last-main-slots)
  (let (stale-keys)
    (maphash (lambda (k _v)
               (when (and (consp k) (equal (car k) wm-id))
                 (push k stale-keys)))
             e2wm--slot-active-view)
    (dolist (k stale-keys)
      (remhash k e2wm--slot-active-view))))

;;;###autoload
(defun e2wm-stop-management ()
  "Stop `e2wm' management for the current tab/frame without clobbering other tabs.
Disables `e2wm-mode' once no managed tabs remain."
  (interactive)
  (when-let* ((prev-name (e2wm-current-perspective))
              (prev (gethash prev-name e2wm--perspectives))
              (deact (e2wm-perspective-on-deactivate prev)))
    (funcall deact))
  (when-let* ((wm (wlf-ng-detach-current)))
    (e2wm--prune-wm-state (wlf-ng-wm-id wm)))
  ;; Prune any perspective entries whose tabs/frames were closed directly.
  (dolist (dead-id (wlf-ng-gc-dead-wms))
    (e2wm--prune-wm-state dead-id))
  (when (= (hash-table-count e2wm--wm-perspectives) 0)
    (e2wm-mode -1)))

;;;###autoload
(defun e2wm-stop-all ()
  "Stop `e2wm' management across all tabs and frames and disable `e2wm-mode'."
  (interactive)
  (dolist (fr (frame-list))
    (wlf-ng-detach-current fr))
  (clrhash e2wm--wm-perspectives)
  (clrhash e2wm--last-main-slots)
  (clrhash e2wm--slot-active-view)
  (wlf-ng-gc-dead-wms)
  (e2wm-mode -1))

;;;###autoload
(defun e2wm-switch-perspective ()
  "Interactively switch to a registered `e2wm' perspective."
  (interactive)
  (call-interactively #'e2wm-activate-perspective))

;;;###autoload
(defun e2wm-toggle-slot (slot)
  "Toggle visibility of SLOT in the active `wlf-ng-wm'."
  (interactive
   (let* ((wm (wlf-ng-current-wm))
          (names (when wm (wlf-ng-slot-names wm))))
     (unless wm (user-error "e2wm: no active layout"))
     (list (intern (completing-read "Toggle slot: " names nil t)))))
  (when-let* ((wm (wlf-ng-current-wm)))
    (wlf-ng-toggle wm slot)))

;;;###autoload
(defun e2wm-toggle-tree ()
  "Toggle the `tree' slot in the active `e2wm' layout."
  (interactive)
  (e2wm-toggle-slot 'tree))

;;;###autoload
(defun e2wm-toggle-sub ()
  "Toggle the `sub' slot in the active `e2wm' layout."
  (interactive)
  (e2wm-toggle-slot 'sub))

;;;###autoload
(defun e2wm-toggle-outline ()
  "Toggle the `outline' slot in the active `e2wm' layout."
  (interactive)
  (e2wm-toggle-slot 'outline))

;;;###autoload
(defun e2wm-select-slot (slot)
  "Focus SLOT in the active `wlf-ng-wm'."
  (interactive
   (let* ((wm (wlf-ng-current-wm))
          (names (when wm (wlf-ng-slot-names wm))))
     (unless wm (user-error "e2wm: no active layout"))
     (list (intern (completing-read "Select slot: " names nil t)))))
  (when-let* ((wm (wlf-ng-current-wm)))
    (wlf-ng-select wm slot)))

;;;###autoload
(defun e2wm-toggle-maximize ()
  "Toggle maximizing the current slot window."
  (interactive)
  (if-let* ((wm (wlf-ng-current-wm)))
      (wlf-ng-toggle-maximize wm)
    (user-error "e2wm: no active layout")))

;;;###autoload
(defun e2wm-reset-layout ()
  "Reset the active perspective's window ratios."
  (interactive)
  (if-let* ((wm (wlf-ng-current-wm)))
      (wlf-ng-reset-window-sizes wm)
    (user-error "e2wm: no active layout")))

;;;###autoload
(defun e2wm-swap-two ()
  "Swap buffers between `left' and `right' slots in the `two' perspective."
  (interactive)
  (let ((wm (wlf-ng-current-wm)))
    (unless (and wm (wlf-ng-slot-live-p wm 'left) (wlf-ng-slot-live-p wm 'right))
      (user-error "e2wm: `left' and `right' slots must both be visible"))
    (let ((lb (wlf-ng-get-buffer wm 'left))
          (rb (wlf-ng-get-buffer wm 'right)))
      (wlf-ng-set-buffer wm 'left rb)
      (wlf-ng-set-buffer wm 'right lb))))

(defun e2wm--live-slots (wm)
  "Return ordered list of currently live slot symbols in WM."
  (cl-remove-if-not (lambda (s) (wlf-ng-slot-live-p wm s))
                    (wlf-ng-slot-names wm)))

;;;###autoload
(defun e2wm-next-slot (&optional reverse)
  "Cycle focus to the next live slot in the active `e2wm' layout.
When REVERSE is non-nil, cycle to the previous live slot."
  (interactive)
  (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
         (live (e2wm--live-slots wm))
         (cur (window-parameter (selected-window) 'wlf-ng-slot))
         (idx (or (cl-position cur live) 0))
         (step (if reverse -1 1))
         (next-slot (nth (mod (+ idx step) (length live)) live)))
    (when next-slot
      (wlf-ng-select wm next-slot))))

;;;###autoload
(defun e2wm-prev-slot ()
  "Cycle focus to the previous live slot in the active `e2wm' layout."
  (interactive)
  (e2wm-next-slot t))

;;;###autoload
(defun e2wm-send-buffer-to-slot (slot &optional buffer)
  "Display BUFFER (default current buffer) in target SLOT and select it."
  (interactive
   (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
          (names (wlf-ng-slot-names wm)))
     (list (intern (completing-read "Send current buffer to slot: " names nil t)))))
  (let ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout"))))
    (wlf-ng-set-buffer wm slot (or buffer (current-buffer)) t)))

;;;###autoload
(defun e2wm-switch-buffer-in-slot (slot buffer-name)
  "Open or switch to BUFFER-NAME inside target SLOT and select it."
  (interactive
   (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
          (names (wlf-ng-slot-names wm))
          (target (intern (completing-read "Target slot: " names nil t)))
          (buf (read-buffer (format "Buffer for slot `%s': " target))))
     (list target buf)))
  (let ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout"))))
    (wlf-ng-set-buffer wm slot buffer-name t)))

;;;###autoload
(defun e2wm-swap-slots (slot-a slot-b)
  "Swap buffers between SLOT-A and SLOT-B in the active `e2wm' layout."
  (interactive
   (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
          (live (e2wm--live-slots wm))
          (cur (window-parameter (selected-window) 'wlf-ng-slot))
          (a (or cur (intern (completing-read "First slot: " live nil t))))
          (b (intern (completing-read (format "Swap `%s' with slot: " a)
                                      (remq a live) nil t))))
     (list a b)))
  (let ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout"))))
    (unless (and (wlf-ng-slot-live-p wm slot-a)
                 (wlf-ng-slot-live-p wm slot-b))
      (user-error "e2wm: both `%s' and `%s' must be visible" slot-a slot-b))
    (let ((ba (wlf-ng-get-buffer wm slot-a))
          (bb (wlf-ng-get-buffer wm slot-b)))
      (wlf-ng-set-buffer wm slot-a bb)
      (wlf-ng-set-buffer wm slot-b ba))))

;;; `ne2wm' Ring Rotation & Focus-Sub + `e2wm-sww' Slot View Switcher

(defvar e2wm--last-main-slots (make-hash-table :test 'equal)
  "Map `wlf-ng-wm' ID to the last non-`sub' slot focused before jumping to `sub'.")

(defvar e2wm--slot-active-view (make-hash-table :test 'equal)
  "Map `(WM-ID . SLOT)' to its currently active view symbol.")

(defun e2wm--open-problems-buffer ()
  "Return Flymake diagnostics buffer or `*Flymake diagnostics*'."
  (or (cl-find-if (lambda (b)
                    (string-prefix-p "*Flymake" (buffer-name b)))
                  (buffer-list))
      (get-buffer-create "*Flymake diagnostics*")))

(defun e2wm--open-compile-buffer ()
  "Return `*compilation*' buffer."
  (get-buffer-create "*compilation*"))

(defun e2wm--open-help-buffer ()
  "Return `*Help*' buffer."
  (get-buffer-create "*Help*"))

(defun e2wm--open-messages-buffer ()
  "Return `*Messages*' buffer."
  (get-buffer-create "*Messages*"))

(defcustom e2wm-slot-views
  '((tree . ((explorer . e2wm--open-tree-buffer)
             (outline  . e2wm--open-outline-buffer)
             (buffers  . list-buffers-noselect)))
    (sub  . ((terminal . e2wm--open-sub-buffer)
             (problems . e2wm--open-problems-buffer)
             (compile  . e2wm--open-compile-buffer)
             (help     . e2wm--open-help-buffer)
             (messages . e2wm--open-messages-buffer))))
  "Alist mapping slot symbol to `(VIEW-NAME . BUFFER-FN)' views (`e2wm-sww' style)."
  :type '(alist :key-type symbol :value-type (alist :key-type symbol :value-type function))
  :group 'e2wm)

;;;###autoload
(defun e2wm-slot-switch-view (slot view-name)
  "Switch SLOT to registered VIEW-NAME from `e2wm-slot-views'."
  (interactive
   (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
          (cur (window-parameter (selected-window) 'wlf-ng-slot))
          (candidates (cl-remove-if-not (lambda (s) (alist-get s e2wm-slot-views))
                                        (wlf-ng-slot-names wm)))
          (target (if (and cur (memq cur candidates))
                      cur
                    (intern (completing-read "Slot: " candidates nil t))))
          (views (mapcar #'car (alist-get target e2wm-slot-views)))
          (view (intern (completing-read (format "View for `%s': " target) views nil t))))
     (list target view)))
  (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
         (views (alist-get slot e2wm-slot-views))
         (fn (alist-get view-name views)))
    (unless fn
      (user-error "e2wm: unknown view `%s' for slot `%s'" view-name slot))
    (let ((buf (funcall fn)))
      (puthash (cons (wlf-ng-wm-id wm) slot) view-name e2wm--slot-active-view)
      (wlf-ng-set-buffer wm slot buf)
      buf)))

;;;###autoload
(defun e2wm-slot-next-view (&optional slot)
  "Cycle to the next registered view for SLOT (default current slot or `sub')."
  (interactive)
  (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
         (cur (window-parameter (selected-window) 'wlf-ng-slot))
         (target (or slot
                     (and (alist-get cur e2wm-slot-views) cur)
                     (cl-find-if (lambda (s) (alist-get s e2wm-slot-views))
                                 (wlf-ng-slot-names wm))))
         (views (mapcar #'car (alist-get target e2wm-slot-views))))
    (unless views
      (user-error "e2wm: no switchable views configured for this layout"))
    (let* ((cur-view (gethash (cons (wlf-ng-wm-id wm) target) e2wm--slot-active-view))
           (idx (or (cl-position cur-view views) -1))
           (next-view (nth (mod (1+ idx) (length views)) views)))
      (e2wm-slot-switch-view target next-view)
      (message "e2wm: slot `%s' -> %s" target next-view)
      next-view)))

;;;###autoload
(defun e2wm-ring-rotate (&optional reverse)
  "Rotate buffers across all live slots while keeping focus in the current slot.
When REVERSE is non-nil, rotate in the opposite direction (`ne2wm' style)."
  (interactive "P")
  (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
         (live (e2wm--live-slots wm)))
    (when (> (length live) 1)
      (let* ((bufs (mapcar (lambda (s) (wlf-ng-get-buffer wm s)) live))
             (rotated (if reverse
                          (append (cdr bufs) (list (car bufs)))
                        (cons (car (last bufs)) (butlast bufs)))))
        (cl-loop for slot in live
                 for buf in rotated
                 do (wlf-ng-set-buffer wm slot buf))))))

;;;###autoload
(defun e2wm-ring-push (&optional reverse)
  "Push the current slot's buffer to the next slot and follow it (`ne2wm' style).
When REVERSE is non-nil, push to the previous slot."
  (interactive "P")
  (e2wm-ring-rotate reverse)
  (e2wm-next-slot reverse))

;;;###autoload
(defun e2wm-toggle-focus-sub ()
  "Toggle focus between the `sub' slot and the previously focused main slot."
  (interactive)
  (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
         (cur (window-parameter (selected-window) 'wlf-ng-slot)))
    (unless (wlf-ng-slot-defined-p wm 'sub)
      (user-error "e2wm: current layout has no `sub' slot"))
    (if (eq cur 'sub)
        (let* ((last-slot (gethash (wlf-ng-wm-id wm) e2wm--last-main-slots))
               (back (or (and last-slot
                              (wlf-ng-slot-live-p wm last-slot)
                              last-slot)
                         (car (remq 'sub (e2wm--live-slots wm))))))
          (when back (wlf-ng-select wm back)))
      (puthash (wlf-ng-wm-id wm) cur e2wm--last-main-slots)
      (wlf-ng-select wm 'sub))))

;;; Built-in Modern Perspectives

(e2wm-define-perspective 'code
  :title "Code"
  :recipe '(| (:left-size-ratio 0.22)
              tree
              (- (:upper-size-ratio 0.72)
                 (| (:right-size-ratio 0.24) main outline)
                 sub))
  :slots (list (list :name 'tree    :buffer (lambda () (funcall e2wm-code-tree-function)))
               (list :name 'main    :buffer #'current-buffer)
               (list :name 'outline :buffer (lambda () (funcall e2wm-code-outline-function))
                     :default-hide t)
               (list :name 'sub     :buffer (lambda () (funcall e2wm-code-sub-function)))))

(e2wm-define-perspective 'two
  :title "Two-Column"
  :recipe '(- (:upper-size-ratio 0.78)
              (| (:left-size-ratio 0.5) left right)
              sub)
  :slots (list (list :name 'left  :buffer #'current-buffer)
               (list :name 'right :buffer #'other-buffer)
               (list :name 'sub   :buffer #'e2wm--open-sub-buffer :default-hide t)))

(e2wm-define-perspective 'doc
  :title "Document"
  :recipe '(| (:left-size-ratio 0.62) main sub)
  :slots (list (list :name 'main :buffer #'current-buffer)
               (list :name 'sub  :buffer "*Help*")))

;;; Legacy Compatibility Aliases

;;;###autoload
(defalias 'e2wm:start-management #'e2wm-start-management)
;;;###autoload
(defalias 'e2wm:stop-management #'e2wm-stop-management)
;;;###autoload
(defun e2wm:dp-code () "Switch to `code' perspective." (interactive) (e2wm-activate-perspective 'code))
;;;###autoload
(defun e2wm:dp-two () "Switch to `two' perspective." (interactive) (e2wm-activate-perspective 'two))
;;;###autoload
(defun e2wm:dp-doc () "Switch to `doc' perspective." (interactive) (e2wm-activate-perspective 'doc))

(provide 'e2wm)
;;; e2wm.el ends here
