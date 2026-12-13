;;; e2wm-ext.el --- P2 extensions for e2wm v2 (follow, headers, responsive, agent prompt) -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Tim Lee <hwiorn@gmail.com>

;; Author: Tim Lee <hwiorn@gmail.com>
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: frames, windows, convenience, tools

;;; Commentary:

;; Optional P2 ergonomics extensions for `e2wm' v2:
;; 1. `e2wm-follow-tree-mode' — auto-update `tree' slot when `main' switches dir.
;; 2. `e2wm-slot-header-mode' — clickable/compact view tabs in slot `header-line'.
;; 3. `e2wm-activate-smart-perspective' — `.dir-locals.el' & major-mode auto preset.
;; 4. `e2wm-responsive-mode' — frame-width-aware hide/show of `tree' and `outline'.
;; 5. `e2wm-popup-sub-tail' & `e2wm-popup-messages' — noselect tailing log in `sub'.
;; 6. `e2wm-agent-prompt-edit' / `e2wm-agent-prompt-send' — compose & send prompts
;;    to the `agent' slot (`vterm' / `vtermrs' / `comint' / `gptel').

;;; Code:

(require 'cl-lib)
(require 'subr-x)
(require 'wlf-ng)
(require 'e2wm)
(require 'e2wm-presets)

(declare-function vterm-send-string "vterm")
(declare-function vterm-send-return "vterm")
(declare-function vtermrs-send-string "vtermrs")
(declare-function comint-send-string "comint")

;;; 1. Auto-follow `tree' slot directory (`purpose-x-code1' inspired)

(defcustom e2wm-follow-tree-delay 0.2
  "Idle delay in seconds before `e2wm-follow-tree-mode' syncs the `tree' slot."
  :type 'number
  :group 'e2wm)

(defcustom e2wm-follow-tree-allow-remote nil
  "When nil, `e2wm-follow-tree-mode' skips TRAMP remote files to avoid hangs."
  :type 'boolean
  :group 'e2wm)

(defvar e2wm-ext--follow-tree-timer nil
  "Pending idle timer for debounced `e2wm-follow-tree-mode' updates.")

(defun e2wm-ext--sync-tree-for-window (&optional frame)
  "Update `tree' slot directory when `main' displays a file in another directory."
  (when-let* ((wm (wlf-ng-current-wm frame))
              ((wlf-ng-slot-live-p wm 'tree))
              ((wlf-ng-slot-live-p wm 'main))
              (main-buf (wlf-ng-get-buffer wm 'main))
              ((buffer-live-p main-buf))
              (file (buffer-file-name main-buf)))
    (when (or e2wm-follow-tree-allow-remote (not (file-remote-p file)))
      (let* ((dir (expand-file-name (file-name-directory file)))
             (tree-buf (wlf-ng-get-buffer wm 'tree))
             (tree-dir (and (buffer-live-p tree-buf)
                            (with-current-buffer tree-buf
                              (when (derived-mode-p 'dired-mode)
                                (expand-file-name default-directory))))))
        (when (and tree-dir (not (equal dir tree-dir)))
          (let ((default-directory dir))
            (wlf-ng-set-buffer wm 'tree (funcall e2wm-code-tree-function))))))))

(defun e2wm-ext--schedule-sync-tree (&optional frame)
  "Debounce `e2wm-ext--sync-tree-for-window' on an idle timer to prevent UI lag."
  (when (timerp e2wm-ext--follow-tree-timer)
    (cancel-timer e2wm-ext--follow-tree-timer))
  (setq e2wm-ext--follow-tree-timer
        (run-with-idle-timer
         e2wm-follow-tree-delay nil
         (lambda (fr)
           (setq e2wm-ext--follow-tree-timer nil)
           (when (and (bound-and-true-p e2wm-follow-tree-mode) (frame-live-p fr))
             (e2wm-ext--sync-tree-for-window fr)))
         (or frame (selected-frame)))))

;;;###autoload
(define-minor-mode e2wm-follow-tree-mode
  "Automatically sync `tree' slot directory when `main' switches files."
  :global t
  :lighter ""
  :group 'e2wm
  (if e2wm-follow-tree-mode
      (add-hook 'window-buffer-change-functions #'e2wm-ext--schedule-sync-tree)
    (remove-hook 'window-buffer-change-functions #'e2wm-ext--schedule-sync-tree)
    (when (timerp e2wm-ext--follow-tree-timer)
      (cancel-timer e2wm-ext--follow-tree-timer)
      (setq e2wm-ext--follow-tree-timer nil))))

;;; 2. Slot `header-line' View Tab Strip (`e2wm-sww' modernized)

(defun e2wm-ext--slot-header-tabs ()
  "Format a compact view-tab strip for the current window's slot, or nil."
  (when-let* ((wm (wlf-ng-current-wm))
              (slot (window-parameter (selected-window) 'wlf-ng-slot))
              (views (alist-get slot e2wm-slot-views)))
    (let ((active (or (gethash (cons (wlf-ng-wm-id wm) slot) e2wm--slot-active-view)
                      (caar views))))
      (concat
       " "
       (mapconcat
        (lambda (entry)
          (let* ((vname (car entry))
                 (label (capitalize (symbol-name vname))))
            (if (eq vname active)
                (propertize (format "[%s]" label) 'face 'bold)
              (propertize label 'face 'shadow))))
        views
        "  ")))))

(defvar-local e2wm-ext--saved-header-line nil
  "Previous `header-line-format' saved by `e2wm-slot-header-mode'.")

(defun e2wm-ext--refresh-slot-headers (&optional frame)
  "Apply slot view-tab `header-line-format' to buffers in switchable slots."
  (when-let* ((wm (wlf-ng-current-wm frame)))
    (dolist (slot (e2wm--live-slots wm))
      (when (alist-get slot e2wm-slot-views)
        (when-let* ((buf (wlf-ng-get-buffer wm slot)))
          (with-current-buffer buf
            (unless (equal header-line-format '(:eval (e2wm-ext--slot-header-tabs)))
              (setq e2wm-ext--saved-header-line header-line-format)
              (setq-local header-line-format '(:eval (e2wm-ext--slot-header-tabs))))))))))

(defun e2wm-ext--restore-slot-headers ()
  "Restore saved `header-line-format' modified by `e2wm-slot-header-mode'."
  (dolist (buf (buffer-list))
    (with-current-buffer buf
      (when (equal header-line-format '(:eval (e2wm-ext--slot-header-tabs)))
        (setq-local header-line-format e2wm-ext--saved-header-line)))))

;;;###autoload
(define-minor-mode e2wm-slot-header-mode
  "Display compact view-switcher tabs in `header-line' for switchable slots."
  :global t
  :lighter ""
  :group 'e2wm
  (if e2wm-slot-header-mode
      (progn
        (add-hook 'window-buffer-change-functions #'e2wm-ext--refresh-slot-headers)
        (e2wm-ext--refresh-slot-headers))
    (remove-hook 'window-buffer-change-functions #'e2wm-ext--refresh-slot-headers)
    (e2wm-ext--restore-slot-headers)))

;;; 3. Smart Perspective Selection (`.dir-locals.el' & major-mode)

(defcustom e2wm-mode-default-perspective-alist
  '((org-mode      . doc)
    (markdown-mode . doc)
    (dired-mode    . dired)
    (prog-mode     . code))
  "Alist mapping major modes to default `e2wm' perspectives."
  :type '(alist :key-type symbol :value-type symbol)
  :group 'e2wm)

(defvar-local e2wm-project-default-perspective nil
  "Buffer/project-local default `e2wm' perspective (safe for `.dir-locals.el').")
(put 'e2wm-project-default-perspective 'safe-local-variable #'symbolp)

(defun e2wm-resolve-smart-perspective (&optional buffer)
  "Return the recommended perspective symbol for BUFFER (default current buffer)."
  (with-current-buffer (or buffer (current-buffer))
    (or e2wm-project-default-perspective
        (cdr (cl-find-if (lambda (entry) (derived-mode-p (car entry)))
                         e2wm-mode-default-perspective-alist))
        e2wm-default-perspective)))

;;;###autoload
(defun e2wm-activate-smart-perspective ()
  "Activate the best matching perspective for the current buffer/project."
  (interactive)
  (let ((pst (e2wm-resolve-smart-perspective)))
    (e2wm-activate-perspective pst)))

;;; 4. Responsive Frame-Width Layout Adaptation

(defcustom e2wm-narrow-frame-width 110
  "Frame column threshold below which auxiliary slots (`outline') auto-hide."
  :type 'integer
  :group 'e2wm)

(defcustom e2wm-very-narrow-frame-width 85
  "Frame column threshold below which `tree' also auto-hides."
  :type 'integer
  :group 'e2wm)

(defcustom e2wm-wide-frame-width 190
  "Frame column threshold above which `tree' auto-shows on wide monitors."
  :type 'integer
  :group 'e2wm)

(defvar e2wm-ext--in-responsive nil
  "Re-entrancy guard for `e2wm-apply-responsive-layout'.")

;;;###autoload
(defun e2wm-apply-responsive-layout (&optional frame)
  "Adjust visible auxiliary slots in FRAME based on its column width."
  (interactive)
  (unless e2wm-ext--in-responsive
    (let ((e2wm-ext--in-responsive t)
          (fr (or frame (selected-frame))))
      (when-let* ((wm (wlf-ng-current-wm fr))
                  (w (frame-width fr)))
        (cond
         ((< w e2wm-very-narrow-frame-width)
          (when (and (wlf-ng-slot-defined-p wm 'outline)
                     (wlf-ng-slot-live-p wm 'outline))
            (wlf-ng-hide wm 'outline))
          (when (and (wlf-ng-slot-defined-p wm 'tree)
                     (wlf-ng-slot-live-p wm 'tree))
            (wlf-ng-hide wm 'tree)))
         ((< w e2wm-narrow-frame-width)
          (when (and (wlf-ng-slot-defined-p wm 'outline)
                     (wlf-ng-slot-live-p wm 'outline))
            (wlf-ng-hide wm 'outline)))
         ((>= w e2wm-wide-frame-width)
          (when (and (wlf-ng-slot-defined-p wm 'tree)
                     (not (wlf-ng-slot-live-p wm 'tree)))
            (wlf-ng-show wm 'tree))))))))

(defcustom e2wm-responsive-delay 0.15
  "Idle debounce delay in seconds for `e2wm-responsive-mode' resize events."
  :type 'number
  :group 'e2wm)

(defvar e2wm-ext--responsive-timer nil
  "Pending idle timer for debounced `e2wm-responsive-mode' updates.")

(defun e2wm-ext--schedule-responsive (&optional frame)
  "Debounce `e2wm-apply-responsive-layout' during live frame resize drags."
  (when (timerp e2wm-ext--responsive-timer)
    (cancel-timer e2wm-ext--responsive-timer))
  (setq e2wm-ext--responsive-timer
        (run-with-idle-timer
         e2wm-responsive-delay nil
         (lambda (fr)
           (setq e2wm-ext--responsive-timer nil)
           (when (and (bound-and-true-p e2wm-responsive-mode) (frame-live-p fr))
             (e2wm-apply-responsive-layout fr)))
         (or frame (selected-frame)))))

;;;###autoload
(define-minor-mode e2wm-responsive-mode
  "Automatically adapt auxiliary slots when the Emacs frame width changes."
  :global t
  :lighter ""
  :group 'e2wm
  (if e2wm-responsive-mode
      (add-hook 'window-size-change-functions #'e2wm-ext--schedule-responsive)
    (remove-hook 'window-size-change-functions #'e2wm-ext--schedule-responsive)
    (when (timerp e2wm-ext--responsive-timer)
      (cancel-timer e2wm-ext--responsive-timer)
      (setq e2wm-ext--responsive-timer nil))))

;;; 5. Noselect Tailing Log / Messages in `sub' (`ne2wm-utils.el')

;;;###autoload
(defun e2wm-popup-sub-tail (buffer-or-name)
  "Display BUFFER-OR-NAME in `sub' slot scrolled to end without stealing focus."
  (interactive "bTail buffer in sub: ")
  (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
         (orig-win (selected-window))
         (buf (if (bufferp buffer-or-name)
                  buffer-or-name
                (get-buffer-create buffer-or-name))))
    (unless (wlf-ng-slot-defined-p wm 'sub)
      (user-error "e2wm: current layout has no `sub' slot"))
    (wlf-ng-set-buffer wm 'sub buf nil)
    (when-let* ((sub-win (wlf-ng-get-window wm 'sub)))
      (with-current-buffer buf
        (set-window-point sub-win (point-max))))
    (when (window-live-p orig-win)
      (select-window orig-win))
    buf))

;;;###autoload
(defun e2wm-popup-messages ()
  "Show `*Messages*' tailed at end in `sub' slot without stealing focus."
  (interactive)
  (e2wm-popup-sub-tail "*Messages*"))

;;; 6. Agentic Prompt Edit & Send (`imakado/emacs-agentic-code')

(defvar e2wm-agent-prompt-mode-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "C-c C-c") #'e2wm-agent-prompt-send)
    (define-key map (kbd "C-c C-k") #'e2wm-agent-prompt-cancel)
    map)
  "Keymap for `e2wm-agent-prompt-mode'.")

(define-minor-mode e2wm-agent-prompt-mode
  "Minor mode for composing prompts in the `agent' perspective's `prompt' slot."
  :lighter " AgentPrompt"
  :keymap e2wm-agent-prompt-mode-map)

;;;###autoload
(defun e2wm-agent-prompt-edit ()
  "Open `*agentic-prompt*' in the `prompt' slot of the `agent' perspective."
  (interactive)
  (unless (eq (e2wm-current-perspective) 'agent)
    (e2wm-activate-perspective 'agent))
  (let* ((wm (wlf-ng-current-wm))
         (buf (get-buffer-create "*agentic-prompt*")))
    (wlf-ng-set-buffer wm 'prompt buf t)
    (with-current-buffer buf
      (e2wm-agent-prompt-mode 1))
    buf))

(defun e2wm-ext--deliver-to-agent-buffer (agent-buf text)
  "Deliver TEXT to AGENT-BUF (`vterm', `vtermrs', `comint', or plain buffer)."
  (with-current-buffer agent-buf
    (cond
     ((and (derived-mode-p 'vtermrs-mode) (fboundp 'vtermrs-send-string))
      (vtermrs-send-string (concat text "\n")))
     ((and (derived-mode-p 'vterm-mode) (fboundp 'vterm-send-string))
      (vterm-send-string text)
      (when (fboundp 'vterm-send-return) (vterm-send-return)))
     ((and (get-buffer-process agent-buf) (fboundp 'comint-send-string))
      (comint-send-string (get-buffer-process agent-buf) (concat text "\n")))
     (t
      (let ((inhibit-read-only t))
        (goto-char (point-max))
        (unless (bolp) (insert "\n"))
        (insert text "\n"))))))

;;;###autoload
(defun e2wm-agent-prompt-send ()
  "Send `*agentic-prompt*' text to the `agent' slot, clear, and hide `prompt'."
  (interactive)
  (let* ((wm (or (wlf-ng-current-wm) (user-error "e2wm: no active layout")))
         (prompt-buf (get-buffer "*agentic-prompt*"))
         (agent-buf (wlf-ng-get-buffer wm 'agent)))
    (unless (buffer-live-p prompt-buf)
      (user-error "e2wm: no `*agentic-prompt*' buffer"))
    (unless (buffer-live-p agent-buf)
      (user-error "e2wm: no live `agent' slot buffer"))
    (let ((text (string-trim (with-current-buffer prompt-buf (buffer-string)))))
      (when (string-empty-p text)
        (user-error "e2wm: prompt is empty"))
      (e2wm-ext--deliver-to-agent-buffer agent-buf text)
      (with-current-buffer prompt-buf
        (erase-buffer))
      (when (wlf-ng-slot-live-p wm 'prompt)
        (wlf-ng-hide wm 'prompt))
      (wlf-ng-select wm 'agent)
      text)))

;;;###autoload
(defun e2wm-agent-prompt-cancel ()
  "Clear and hide the `prompt' slot without sending."
  (interactive)
  (when-let* ((buf (get-buffer "*agentic-prompt*")))
    (with-current-buffer buf (erase-buffer)))
  (when-let* ((wm (wlf-ng-current-wm)))
    (when (wlf-ng-slot-live-p wm 'prompt)
      (wlf-ng-hide wm 'prompt))))

(provide 'e2wm-ext)
;;; e2wm-ext.el ends here
