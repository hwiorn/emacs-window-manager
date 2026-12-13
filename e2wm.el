;;; e2wm.el --- Lightweight modern window manager for Emacs (v2) -*- lexical-binding: t; -*-

;; Copyright (C) 2010-2024 Masashi Sakurai
;; Copyright (C) 2026 hwiorn

;; Author: hwiorn (forked & modernized from kiwanami/emacs-window-manager)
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
                  "Flymake" "eldoc*" "vterm*" "eat*" "eshell*"))
  "Regexp of secondary/ephemeral buffers routed to the `sub' slot."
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

(defvar e2wm--active-perspective nil
  "Currently active perspective symbol.")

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
           e2wm--perspectives))

(defun e2wm-current-perspective ()
  "Return the currently active perspective symbol, or nil."
  e2wm--active-perspective)

(defun e2wm--make-display-rules (&optional perspective-name)
  "Return `display-buffer-alist' entries managed by `e2wm-mode'.
Includes perspective-specific `:display-rules' for PERSPECTIVE-NAME when set."
  (let* ((pst (and perspective-name
                   (gethash perspective-name e2wm--perspectives)))
         (extra (and pst (e2wm-perspective-display-rules pst))))
    (append extra
            (list (wlf-ng-make-display-rule e2wm-sub-buffer-regexp 'sub)))))

(defun e2wm--install-display-rules (&optional perspective-name)
  "Install `e2wm' slot routing rules into `display-buffer-alist'."
  (e2wm--remove-display-rules)
  (setq e2wm--display-rules
        (e2wm--make-display-rules (or perspective-name e2wm--active-perspective)))
  (dolist (rule (reverse e2wm--display-rules))
    (push rule display-buffer-alist)))

(defun e2wm--remove-display-rules ()
  "Remove `e2wm' slot routing rules from `display-buffer-alist'."
  (dolist (rule e2wm--display-rules)
    (setq display-buffer-alist (delq rule display-buffer-alist)))
  (setq e2wm--display-rules nil))

;;;###autoload
(define-minor-mode e2wm-mode
  "Global minor mode enabling `e2wm' declarative slot routing."
  :global t
  :lighter " e2wm"
  :group 'e2wm
  (if e2wm-mode
      (e2wm--install-display-rules)
    (e2wm--remove-display-rules)))

;;; Modern Helper Buffers (with built-in fallbacks)

(defun e2wm--project-root-dir ()
  "Return current project root directory, or `default-directory'."
  (if-let* ((proj (and (fboundp 'project-current) (project-current))))
      (if (fboundp 'project-root)
          (project-root proj)
        default-directory)
    default-directory))

(defun e2wm--open-tree-buffer ()
  "Return a directory/tree buffer for the `tree' slot."
  (dired-noselect (e2wm--project-root-dir)))

(defun e2wm--open-sub-buffer ()
  "Return a terminal or scratch buffer for the `sub' slot."
  (or (cl-find-if (lambda (b)
                    (string-match-p (rx bos "*" (or "vterm" "eat" "eshell"))
                                    (buffer-name b)))
                  (buffer-list))
      (get-buffer-create "*scratch*")))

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
    (when-let* ((prev (and e2wm--active-perspective
                           (gethash e2wm--active-perspective e2wm--perspectives)))
                (deact (e2wm-perspective-on-deactivate prev)))
      (funcall deact))
    (setq e2wm--active-perspective name)
    (if e2wm-mode
        (e2wm--install-display-rules name)
      (e2wm-mode 1))
    (let ((wm (wlf-ng-layout (e2wm-perspective-recipe pst)
                             (e2wm-perspective-slots pst))))
      (when-let* ((act (e2wm-perspective-on-activate pst)))
        (funcall act wm))
      wm)))

;;;###autoload
(defun e2wm-start-management (&optional perspective)
  "Start `e2wm' management with PERSPECTIVE (default `e2wm-default-perspective')."
  (interactive)
  (e2wm-activate-perspective (or perspective e2wm-default-perspective)))

;;;###autoload
(defun e2wm-stop-management ()
  "Stop `e2wm' management and remove slot routing rules."
  (interactive)
  (when-let* ((prev (and e2wm--active-perspective
                         (gethash e2wm--active-perspective e2wm--perspectives)))
              (deact (e2wm-perspective-on-deactivate prev)))
    (funcall deact))
  (setq e2wm--active-perspective nil)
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
          (names (when wm (hash-table-keys (wlf-ng-wm-slots wm)))))
     (unless wm (user-error "e2wm: no active layout"))
     (list (intern (completing-read "Toggle slot: " names nil t)))))
  (when-let* ((wm (wlf-ng-current-wm)))
    (wlf-ng-toggle wm slot)))

;;;###autoload
(defun e2wm-select-slot (slot)
  "Focus SLOT in the active `wlf-ng-wm'."
  (interactive
   (let* ((wm (wlf-ng-current-wm))
          (names (when wm (hash-table-keys (wlf-ng-wm-slots wm)))))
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

;;; Built-in Modern Perspectives

(e2wm-define-perspective 'code
  :title "Code"
  :recipe '(| (:left-size-ratio 0.22)
              tree
              (- (:upper-size-ratio 0.72)
                 main
                 sub))
  :slots (list (list :name 'tree :buffer #'e2wm--open-tree-buffer)
               (list :name 'main :buffer #'current-buffer)
               (list :name 'sub  :buffer #'e2wm--open-sub-buffer)))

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
