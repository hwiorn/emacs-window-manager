;;; e2wm-presets.el --- Built-in layout presets (Debug/Dape, Review, Dired) -*- lexical-binding: t; -*-

;; Copyright (C) 2026 hwiorn

;; Author: hwiorn
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: frames, windows, tools, debugging

;;; Commentary:

;; Additional ready-to-use layout presets for `e2wm' v2:
;;
;; - `debug' (`e2wm:dp-debug'): Debugger layout compatible with Dape
;;   (codelldb / lldb-dap / debugpy / dlv), GDB (`gdb-many-windows'),
;;   and LLDB (`gud-lldb').  Routes `*dape-source *' to `main',
;;   inspector buffers (`*dape-info*', `*dape-memory*', `*dape-disassemble*',
;;   locals, stack, breakpoints, registers, disassembly) to `inspect',
;;   and REPL/GUD/connection/IO buffers to `repl'.
;;
;; - `review' (`e2wm:dp-review'): 3-pane code review layout (`main' |
;;   `diff' / `notes').
;;
;; - `dired' (`e2wm:dp-dired'): Dual-pane file manager + bottom shell
;;   (`left' Dired | `right' Dired / `shell' vterm/eshell), designed
;;   to work with `dired-dwim-target'.

;;; Code:

(require 'e2wm)

(defcustom e2wm-debug-source-buffer-regexp
  (rx bos "*dape-source ")
  "Regexp of virtual debugger source buffers routed to the `main' slot."
  :type 'regexp
  :group 'e2wm)

(defcustom e2wm-debug-inspect-buffer-regexp
  (rx bos "*" (or "dape-info" "dape-memory" "dape-disassemble*"
                  "locals of " "stack frames of " "breakpoints of "
                  "registers of " "disassembly of " "threads of " "memory of "))
  "Regexp of debugger inspection buffers routed to the `inspect' slot."
  :type 'regexp
  :group 'e2wm)

(defcustom e2wm-debug-repl-buffer-regexp
  (rx bos "*" (or "dape-repl*" "dape-shell*" "dape-connection"
                  "gud-" "input/output of "
                  "compilation*" "vterm*" "vtermrs*" "eshell*"))
  "Regexp of debugger REPL/GUD/IO buffers routed to the `repl' slot."
  :type 'regexp
  :group 'e2wm)

(defcustom e2wm-review-diff-buffer-regexp
  (rx (or "magit-diff" "magit-revision" "*Diff*" "*vc-diff*" "*forge-"))
  "Regexp of diff/PR buffers routed to the `diff' slot in `review' perspective."
  :type 'regexp
  :group 'e2wm)

(defcustom e2wm-dired-shell-buffer-regexp
  (rx bos "*" (or "vterm*" "vtermrs*" "eat*" "eshell*" "terminal*"
                  "shell command" "Shell Command Output*"))
  "Regexp of shell/terminal buffers routed to the `shell' slot in `dired'."
  :type 'regexp
  :group 'e2wm)

(defun e2wm-presets--open-debug-inspect ()
  "Return an existing debugger inspector buffer or `*e2wm-debug-inspect*'."
  (or (cl-find-if (lambda (b)
                    (string-match-p e2wm-debug-inspect-buffer-regexp (buffer-name b)))
                  (buffer-list))
      (get-buffer-create "*e2wm-debug-inspect*")))

(defun e2wm-presets--open-debug-repl ()
  "Return an existing debugger REPL/GUD buffer or `*e2wm-debug-repl*'."
  (or (cl-find-if (lambda (b)
                    (string-match-p e2wm-debug-repl-buffer-regexp (buffer-name b)))
                  (buffer-list))
      (get-buffer-create "*e2wm-debug-repl*")))

(defun e2wm-presets--open-dired-left ()
  "Return a Dired buffer for the `left' pane of `dired' perspective."
  (let* ((raw (e2wm--project-root-dir))
         (dir (if (and (not e2wm-allow-remote-io) (file-remote-p raw))
                  (expand-file-name "~")
                raw)))
    (dired-noselect dir)))

(defun e2wm-presets--open-dired-right ()
  "Return a Dired buffer for the `right' pane of `dired' perspective."
  (let* ((raw (e2wm--project-root-dir))
         (left-dir (if (and (not e2wm-allow-remote-io) (file-remote-p raw))
                       (expand-file-name "~")
                     (expand-file-name raw)))
         (parent (file-name-directory (directory-file-name left-dir)))
         (target (if (and parent (not (file-remote-p parent))
                          (file-directory-p parent)
                          (not (equal parent left-dir)))
                     parent
                   (expand-file-name "~"))))
    (dired-noselect target)))

(defun e2wm-presets--open-dired-shell ()
  "Return an existing terminal/eshell buffer or `*e2wm-shell*' for `dired'."
  (or (cl-find-if (lambda (b)
                    (string-match-p e2wm-dired-shell-buffer-regexp (buffer-name b)))
                  (buffer-list))
      (get-buffer-create "*eshell*")))

(e2wm-define-perspective 'debug
  :title "Debug (LLDB/GDB/Dape)"
  :recipe '(- (:upper-size-ratio 0.70)
              (| (:left-size-ratio 0.65) main inspect)
              repl)
  :slots (list (list :name 'main    :buffer #'current-buffer)
               (list :name 'inspect :buffer #'e2wm-presets--open-debug-inspect)
               (list :name 'repl    :buffer #'e2wm-presets--open-debug-repl))
  :display-rules (list (wlf-ng-make-display-rule e2wm-debug-source-buffer-regexp 'main)
                       (wlf-ng-make-display-rule e2wm-debug-inspect-buffer-regexp 'inspect)
                       (wlf-ng-make-display-rule e2wm-debug-repl-buffer-regexp 'repl)))

(e2wm-define-perspective 'review
  :title "Code Review"
  :recipe '(| (:left-size-ratio 0.55)
              main
              (- (:upper-size-ratio 0.60) diff notes))
  :slots (list (list :name 'main  :buffer #'current-buffer)
               (list :name 'diff  :buffer #'other-buffer)
               (list :name 'notes :buffer "*scratch*"))
  :display-rules (list (wlf-ng-make-display-rule e2wm-review-diff-buffer-regexp 'diff)
                       (wlf-ng-make-display-rule e2wm-sub-buffer-regexp 'notes)))

(e2wm-define-perspective 'dired
  :title "Dired (Two-Pane + Shell)"
  :recipe '(- (:upper-size-ratio 0.72)
              (| (:left-size-ratio 0.5) left right)
              shell)
  :slots (list (list :name 'left  :buffer #'e2wm-presets--open-dired-left)
               (list :name 'right :buffer #'e2wm-presets--open-dired-right)
               (list :name 'shell :buffer #'e2wm-presets--open-dired-shell))
  :display-rules (list (wlf-ng-make-display-rule e2wm-dired-shell-buffer-regexp 'shell)))

;;; Classic `e2wm' Imported Presets (`htwo', `dashboard', `array')

(e2wm-define-perspective 'htwo
  :title "Horizontal Two-Pane"
  :recipe '(- (:upper-size-ratio 0.5)
              upper
              (- (:upper-size-ratio 0.72) lower sub))
  :slots (list (list :name 'upper :buffer #'current-buffer)
               (list :name 'lower :buffer #'other-buffer)
               (list :name 'sub   :buffer #'e2wm--open-sub-buffer :default-hide t)))

(defun e2wm-presets--open-dashboard-buffers ()
  "Return a buffer list for the `dashboard' perspective."
  (list-buffers-noselect))

(e2wm-define-perspective 'dashboard
  :title "Dashboard"
  :recipe '(| (:left-size-ratio 0.5)
              (- (:upper-size-ratio 0.55) main sub)
              buffers)
  :slots (list (list :name 'main    :buffer #'current-buffer)
               (list :name 'sub     :buffer #'e2wm--open-sub-buffer)
               (list :name 'buffers :buffer #'e2wm-presets--open-dashboard-buffers)))

(defun e2wm-presets--array-buffers ()
  "Return up to 4 visible/recent user buffers for the `array' Exposé grid."
  (let ((bufs (cl-remove-if
               (lambda (b) (string-prefix-p " " (buffer-name b)))
               (buffer-list))))
    (cl-subseq bufs 0 (min 4 (length bufs)))))

(defun e2wm-presets--activate-array (wm)
  "Populate the 2x2 `array' Exposé grid slots in WM with recent buffers."
  (let ((bufs (e2wm-presets--array-buffers))
        (slots '(cell-1 cell-2 cell-3 cell-4)))
    (cl-loop for slot in slots
             for idx from 0
             for buf = (or (nth idx bufs) (get-buffer-create "*scratch*"))
             do (wlf-ng-set-buffer wm slot buf))
    (wlf-ng-select wm 'cell-1)))

(e2wm-define-perspective 'array
  :title "Array (Exposé 2x2 Grid)"
  :recipe '(- (:upper-size-ratio 0.5)
              (| (:left-size-ratio 0.5) cell-1 cell-2)
              (| (:left-size-ratio 0.5) cell-3 cell-4))
  :slots '((:name cell-1) (:name cell-2) (:name cell-3) (:name cell-4))
  :on-activate #'e2wm-presets--activate-array)

;;; Legacy `e2wm' / `window-layout.el' Preset Importer

;;;###autoload
(defun e2wm-import-preset (name recipe &optional winfo title display-rules)
  "Import a legacy `e2wm'/`wlf' RECIPE and WINFO list as perspective NAME.
WINFO entries may contain legacy keys (`:plugin', `:hide', `:default-hide',
`:buffer', `:name'); unknown keys are safely ignored while `:hide' is mapped
to `:default-hide'."
  (let ((normalized
         (mapcar (lambda (entry)
                   (if (symbolp entry)
                       (list :name entry)
                     (let ((slot (plist-get entry :name))
                           (buf (plist-get entry :buffer))
                           (hide (or (plist-get entry :default-hide)
                                     (plist-get entry :hide)))
                           (ded (plist-get entry :dedicated)))
                       (append (list :name slot)
                               (when buf (list :buffer buf))
                               (when hide (list :default-hide t))
                               (when ded (list :dedicated ded))))))
                 winfo)))
    (e2wm-define-perspective name
      :title (or title (capitalize (symbol-name name)))
      :recipe recipe
      :slots normalized
      :display-rules display-rules)))

;;;###autoload
(defun e2wm:dp-debug ()
  "Switch to the `debug' (LLDB/GDB/Dape) perspective."
  (interactive)
  (e2wm-activate-perspective 'debug))

;;;###autoload
(defun e2wm:dp-review ()
  "Switch to the `review' (Code Review) perspective."
  (interactive)
  (e2wm-activate-perspective 'review))

;;;###autoload
(defun e2wm:dp-dired ()
  "Switch to the `dired' (Two-Pane + Shell) perspective."
  (interactive)
  (e2wm-activate-perspective 'dired))

;;;###autoload
(defun e2wm:dp-htwo ()
  "Switch to the `htwo' (Horizontal Two-Pane) perspective."
  (interactive)
  (e2wm-activate-perspective 'htwo))

;;;###autoload
(defun e2wm:dp-dashboard ()
  "Switch to the `dashboard' perspective."
  (interactive)
  (e2wm-activate-perspective 'dashboard))

;;;###autoload
(defun e2wm:dp-array ()
  "Switch to the `array' (Exposé 2x2 Grid) perspective."
  (interactive)
  (e2wm-activate-perspective 'array))

;;; `ne2wm' (`three', `one') & `emacs-agentic-code' (`agent') Presets

(defcustom e2wm-agent-buffer-regexp
  (rx bos "*" (or "gptel" "claude" "aider" "codex" "agent" "vterm" "vtermrs"))
  "Regexp of AI agent buffers routed to the `agent' slot in `agent' perspective."
  :type 'regexp
  :group 'e2wm)

(defcustom e2wm-agent-prompt-buffer-regexp
  (rx bos "*agentic-prompt")
  "Regexp of prompt composition buffers routed to `prompt' in `agent' perspective."
  :type 'regexp
  :group 'e2wm)

(defun e2wm-presets--open-agent-buffer ()
  "Return an active AI chat/agent buffer (`gptel'/terminal) or `*agent*'."
  (or (cl-find-if (lambda (b)
                    (string-match-p e2wm-agent-buffer-regexp (buffer-name b)))
                  (buffer-list))
      (get-buffer-create "*agent*")))

(e2wm-define-perspective 'three
  :title "Three-Column (Wide)"
  :recipe '(- (:upper-size-ratio 0.78)
              (| (:left-size-ratio 0.33)
                 left
                 (| (:left-size-ratio 0.5) center right))
              sub)
  :slots (list (list :name 'left   :buffer #'other-buffer)
               (list :name 'center :buffer #'current-buffer)
               (list :name 'right  :buffer "*scratch*")
               (list :name 'sub    :buffer #'e2wm--open-sub-buffer :default-hide t)))

(e2wm-define-perspective 'one
  :title "One (Focus + Sub)"
  :recipe '(- (:upper-size-ratio 0.75) main sub)
  :slots (list (list :name 'main :buffer #'current-buffer)
               (list :name 'sub  :buffer #'e2wm--open-sub-buffer :default-hide t)))

(e2wm-define-perspective 'agent
  :title "Agentic Coding (3-Col AI)"
  :recipe '(- (:upper-size-ratio 0.78)
              (| (:left-size-ratio 0.25)
                 ref
                 (| (:left-size-ratio 0.56) main agent))
              prompt)
  :slots (list (list :name 'ref    :buffer #'other-buffer)
               (list :name 'main   :buffer #'current-buffer)
               (list :name 'agent  :buffer #'e2wm-presets--open-agent-buffer)
               (list :name 'prompt :buffer "*agentic-prompt*" :default-hide t))
  :display-rules (list (wlf-ng-make-display-rule e2wm-agent-prompt-buffer-regexp 'prompt)
                       (wlf-ng-make-display-rule e2wm-agent-buffer-regexp 'agent)))

;;;###autoload
(defun e2wm:dp-three ()
  "Switch to the `three' (Wide 3-Column) perspective."
  (interactive)
  (e2wm-activate-perspective 'three))

;;;###autoload
(defun e2wm:dp-one ()
  "Switch to the `one' (Focused Single + Sub) perspective."
  (interactive)
  (e2wm-activate-perspective 'one))

;;;###autoload
(defun e2wm:dp-agent ()
  "Switch to the `agent' (3-Column AI Coding) perspective."
  (interactive)
  (e2wm-activate-perspective 'agent))

(provide 'e2wm-presets)
;;; e2wm-presets.el ends here
