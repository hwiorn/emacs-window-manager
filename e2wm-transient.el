;;; e2wm-transient.el --- Single-entry Transient dashboard for e2wm v2 -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Tim Lee <hwiorn@gmail.com>

;; Author: Tim Lee <hwiorn@gmail.com>
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: frames, windows, convenience

;;; Commentary:

;; Single, clean `transient' entry point for all `e2wm' v2 presets,
;; slot controls, view switching, ring actions, and layout state.
;; Bind a single key (e.g. `SPC w P' or `C-c ;') to `e2wm-transient'.

;;; Code:

(require 'transient)
(require 'e2wm)
(require 'e2wm-vcs)
(require 'e2wm-presets)
(require 'e2wm-ext)

(defun e2wm-transient--status-description ()
  "Return a compact status header showing active perspective and live slots."
  (let* ((pst (e2wm-current-perspective))
         (wm (wlf-ng-current-wm))
         (slots (when wm
                  (mapconcat #'symbol-name (e2wm--live-slots wm) " | "))))
    (if pst
        (format "e2wm [%s]  slots: %s" pst (or slots "none"))
      "e2wm [inactive]  — pick a preset")))

;;;###autoload (autoload 'e2wm-transient "e2wm-transient" nil t)
(transient-define-prefix e2wm-transient ()
  "Single-entry Transient hub for `e2wm' v2 window layouts."
  [:description e2wm-transient--status-description
   ["Presets"
    ("c" "Code (VS Code)"    e2wm:dp-code)
    ("A" "Agent (3-Col AI)"  e2wm:dp-agent)
    ("D" "Debug (Dape/LLDB)" e2wm:dp-debug)
    ("f" "Dired (2-Pane+Sh)" e2wm:dp-dired)
    ("g" "Magit VCS"         e2wm:dp-magit)
    ("R" "Code Review"       e2wm:dp-review)
    ("t" "Two-Column"        e2wm:dp-two)
    ("w" "Three-Column"      e2wm:dp-three)
    ("p" "All presets..."    e2wm-switch-perspective)
    ("." "Smart preset"      e2wm-activate-smart-perspective)]
   ["Slots"
    ("1" "Toggle tree"       e2wm-toggle-tree)
    ("2" "Toggle sub"        e2wm-toggle-sub)
    ("3" "Toggle outline"    e2wm-toggle-outline)
    ("v" "Next slot view"    e2wm-slot-next-view)
    ("V" "Pick slot view"    e2wm-slot-switch-view)
    ("j" "Focus sub <-> main" e2wm-toggle-focus-sub)
    ("m" "Maximize toggle"   e2wm-toggle-maximize)
    ("r" "Reset ratios"      e2wm-reset-layout)
    ("l" "Lock/unlock slot"  wlf-ng-toggle-slot-lock)]
   ["Actions"
    ("P" "Agent prompt"      e2wm-agent-prompt-edit)
    ("M" "Tail *Messages*"   e2wm-popup-messages)
    (")" "Ring rotate"       e2wm-ring-rotate)
    ("(" "Ring push"         e2wm-ring-push)
    ("X" "Swap two slots"    e2wm-swap-slots)
    (">" "Send buf to slot"  e2wm-send-buffer-to-slot)
    ("S" "Save layout"       wlf-ng-save-layout)
    ("L" "Load layout"       wlf-ng-load-layout)
    ("q" "Stop (this tab)"   e2wm-stop-management)
    ("Q" "Stop (all tabs)"   e2wm-stop-all)]])

(provide 'e2wm-transient)
;;; e2wm-transient.el ends here
