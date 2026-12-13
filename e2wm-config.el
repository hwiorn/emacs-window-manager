;;; e2wm-config.el --- Default keybindings and presets for e2wm v2 -*- lexical-binding: t; -*-

;; Copyright (C) 2010-2024 Masashi Sakurai
;; Copyright (C) 2026 hwiorn

;; Author: hwiorn
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: frames, windows, convenience

;;; Commentary:

;; Lightweight default keymap (`e2wm-prefix-map') and optional
;; dedicated App presets (GNUS, EMMS, Pass) built on `wlf-ng-define-app'.

;;; Code:

(require 'e2wm)
(require 'e2wm-vcs)
(require 'e2wm-presets)
(require 'e2wm-ext)
(require 'e2wm-transient)

(defvar e2wm-prefix-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "SPC") #'e2wm-transient)
    (define-key map (kbd "p") #'e2wm-switch-perspective)
    (define-key map (kbd "c") #'e2wm:dp-code)
    (define-key map (kbd "A") #'e2wm:dp-agent)
    (define-key map (kbd "t") #'e2wm:dp-two)
    (define-key map (kbd "w") #'e2wm:dp-three)
    (define-key map (kbd "O") #'e2wm:dp-one)
    (define-key map (kbd "h") #'e2wm:dp-htwo)
    (define-key map (kbd "d") #'e2wm:dp-doc)
    (define-key map (kbd "D") #'e2wm:dp-debug)
    (define-key map (kbd "f") #'e2wm:dp-dired)
    (define-key map (kbd "g") #'e2wm:dp-magit)
    (define-key map (kbd "R") #'e2wm:dp-review)
    (define-key map (kbd "a") #'e2wm:dp-array)
    (define-key map (kbd "B") #'e2wm:dp-dashboard)
    (define-key map (kbd "v") #'e2wm-slot-switch-view)
    (define-key map (kbd "V") #'e2wm-slot-next-view)
    (define-key map (kbd "j") #'e2wm-toggle-focus-sub)
    (define-key map (kbd ")") #'e2wm-ring-rotate)
    (define-key map (kbd "(") #'e2wm-ring-push)
    (define-key map (kbd "l") #'wlf-ng-toggle-slot-lock)
    (define-key map (kbd "S") #'wlf-ng-save-layout)
    (define-key map (kbd "L") #'wlf-ng-load-layout)
    (define-key map (kbd "m") #'e2wm-toggle-maximize)
    (define-key map (kbd "r") #'e2wm-reset-layout)
    (define-key map (kbd "s") #'e2wm-toggle-slot)
    (define-key map (kbd "1") #'e2wm-toggle-tree)
    (define-key map (kbd "2") #'e2wm-toggle-sub)
    (define-key map (kbd "3") #'e2wm-toggle-outline)
    (define-key map (kbd "o") #'e2wm-select-slot)
    (define-key map (kbd "]") #'e2wm-next-slot)
    (define-key map (kbd "[") #'e2wm-prev-slot)
    (define-key map (kbd ">") #'e2wm-send-buffer-to-slot)
    (define-key map (kbd "b") #'e2wm-switch-buffer-in-slot)
    (define-key map (kbd "x") #'e2wm-swap-two)
    (define-key map (kbd "X") #'e2wm-swap-slots)
    (define-key map (kbd "q") #'e2wm-stop-management)
    (define-key map (kbd "Q") #'e2wm-stop-all)
    map)
  "Default prefix keymap for `e2wm' commands.")

(defun e2wm-config-bind-prefix (&optional key)
  "Bind `e2wm-prefix-map' to KEY (default \"C-c ;\") in `global-map'."
  (define-key global-map (kbd (or key "C-c ;")) e2wm-prefix-map))

(provide 'e2wm-config)
;;; e2wm-config.el ends here
