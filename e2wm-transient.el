;;; e2wm-transient.el --- Live Transient dashboard for e2wm v2 -*- lexical-binding: t; -*-

;; Copyright (C) 2026 hwiorn

;; Author: hwiorn
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: frames, windows, convenience

;;; Commentary:

;; Built-in `transient' live dashboard for `e2wm' v2, inspired by
;; `imakado/emacs-agentic-code'.  Displays the current active perspective
;; and live slots, and provides one-key access to all presets, slot view
;; switching, ring rotation, slot locking, and layout save/load.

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
      "e2wm [inactive]  (choose a preset to start)")))

;;;###autoload (autoload 'e2wm-transient "e2wm-transient" nil t)
(transient-define-prefix e2wm-transient ()
  "Interactive Transient dashboard for `e2wm' v2 window layouts."
  [:description e2wm-transient--status-description
   ["Core Presets"
    ("c" "Code (VS Code)"    e2wm:dp-code)
    ("A" "Agent (3-Col AI)"  e2wm:dp-agent)
    ("D" "Debug (Dape/LLDB)" e2wm:dp-debug)
    ("f" "Dired (2-Pane+Sh)" e2wm:dp-dired)
    ("g" "Magit VCS"         e2wm:dp-magit)
    ("R" "Code Review"       e2wm:dp-review)]
   ["Split & Classic"
    ("t" "Two-Column"        e2wm:dp-two)
    ("w" "Three-Column"      e2wm:dp-three)
    ("h" "Horizontal Two"    e2wm:dp-htwo)
    ("O" "One (Focus+Sub)"   e2wm:dp-one)
    ("d" "Document"          e2wm:dp-doc)
    ("a" "Array (2x2)"       e2wm:dp-array)
    ("B" "Dashboard"         e2wm:dp-dashboard)]
   ["Slots & Views (sww)"
    ("v" "Switch slot view"  e2wm-slot-switch-view)
    ("V" "Next slot view"    e2wm-slot-next-view)
    ("j" "Toggle focus sub"  e2wm-toggle-focus-sub)
    ("1" "Toggle tree"       e2wm-toggle-tree)
    ("2" "Toggle sub"        e2wm-toggle-sub)
    ("3" "Toggle outline"    e2wm-toggle-outline)
    ("o" "Select slot"       e2wm-select-slot)
    ("s" "Toggle any slot"   e2wm-toggle-slot)]
   ["Ring, Lock & State"
    ("." "Smart perspective" e2wm-activate-smart-perspective)
    ("P" "Agent prompt edit" e2wm-agent-prompt-edit)
    ("M" "Tail *Messages*"   e2wm-popup-messages)
    ("F" "Follow-tree mode"  e2wm-follow-tree-mode)
    ("H" "Slot headers mode" e2wm-slot-header-mode)
    ("Z" "Responsive mode"   e2wm-responsive-mode)
    (")" "Ring rotate"       e2wm-ring-rotate)
    ("(" "Ring push"         e2wm-ring-push)
    ("X" "Swap two slots"    e2wm-swap-slots)
    (">" "Send buf to slot"  e2wm-send-buffer-to-slot)
    ("l" "Toggle slot lock"  wlf-ng-toggle-slot-lock)
    ("S" "Save layout"       wlf-ng-save-layout)
    ("L" "Load layout"       wlf-ng-load-layout)
    ("m" "Maximize toggle"   e2wm-toggle-maximize)
    ("r" "Reset ratios"      e2wm-reset-layout)
    ("q" "Stop (this tab)"   e2wm-stop-management)
    ("Q" "Stop (all tabs)"   e2wm-stop-all)]])

(provide 'e2wm-transient)
;;; e2wm-transient.el ends here
