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
  (dired-noselect (e2wm--project-root-dir)))

(defun e2wm-presets--open-dired-right ()
  "Return a Dired buffer for the `right' pane of `dired' perspective."
  (let* ((left-dir (expand-file-name (e2wm--project-root-dir)))
         (parent (file-name-directory (directory-file-name left-dir)))
         (target (if (and parent (file-directory-p parent)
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

(provide 'e2wm-presets)
;;; e2wm-presets.el ends here
