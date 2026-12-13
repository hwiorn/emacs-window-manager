;;; e2wm-presets.el --- Built-in layout presets (Debug/LLDB/GDB/Dape, Review) -*- lexical-binding: t; -*-

;; Copyright (C) 2026 hwiorn

;; Author: hwiorn
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: frames, windows, tools, debugging

;;; Commentary:

;; Additional ready-to-use layout presets for `e2wm' v2:
;;
;; - `debug' (`e2wm:dp-debug'): Debugger layout compatible with Dape
;;   (codelldb / lldb-dap / debugpy / dlv), GDB (`gdb-many-windows'),
;;   and LLDB (`gud-lldb').  Routes inspector buffers (locals, stack,
;;   breakpoints, registers, disassembly, dape-info) to `inspect' and
;;   REPL/GUD/IO buffers to `repl' without breaking debugger windows.
;;
;; - `review' (`e2wm:dp-review'): 3-pane code review layout (`main' |
;;   `diff' / `notes') routing diff/PR buffers to `diff' and diagnostics
;;   or notes to `notes'.

;;; Code:

(require 'e2wm)

(defcustom e2wm-debug-inspect-buffer-regexp
  (rx bos "*" (or "dape-info" "dape-memory"
                  "locals of " "stack frames of " "breakpoints of "
                  "registers of " "disassembly of " "threads of " "memory of "))
  "Regexp of debugger inspection buffers routed to the `inspect' slot."
  :type 'regexp
  :group 'e2wm)

(defcustom e2wm-debug-repl-buffer-regexp
  (rx bos "*" (or "dape-repl*" "dape-shell*" "gud-" "input/output of "
                  "compilation*" "vterm*" "vtermrs*" "eshell*"))
  "Regexp of debugger REPL/GUD/IO buffers routed to the `repl' slot."
  :type 'regexp
  :group 'e2wm)

(defcustom e2wm-review-diff-buffer-regexp
  (rx (or "magit-diff" "magit-revision" "*Diff*" "*vc-diff*" "*forge-"))
  "Regexp of diff/PR buffers routed to the `diff' slot in `review' perspective."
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

(e2wm-define-perspective 'debug
  :title "Debug (LLDB/GDB/Dape)"
  :recipe '(- (:upper-size-ratio 0.70)
              (| (:left-size-ratio 0.65) main inspect)
              repl)
  :slots (list (list :name 'main    :buffer #'current-buffer)
               (list :name 'inspect :buffer #'e2wm-presets--open-debug-inspect)
               (list :name 'repl    :buffer #'e2wm-presets--open-debug-repl))
  :display-rules (list (wlf-ng-make-display-rule e2wm-debug-inspect-buffer-regexp 'inspect)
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

(provide 'e2wm-presets)
;;; e2wm-presets.el ends here
