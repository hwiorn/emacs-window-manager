;;; e2wm-config.el --- Minimal single-key setup for e2wm v2 -*- lexical-binding: t; -*-

;; Copyright (C) 2010-2024 Masashi Sakurai
;; Copyright (C) 2026 Tim Lee <hwiorn@gmail.com>

;; Author: Tim Lee <hwiorn@gmail.com>
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: frames, windows, convenience

;;; Commentary:

;; Single-entry configuration for `e2wm' v2: binds one key (default
;; `C-c ;') directly to `e2wm-transient' instead of sprawling prefix maps.

;;; Code:

(require 'e2wm)
(require 'e2wm-vcs)
(require 'e2wm-presets)
(require 'e2wm-ext)
(require 'e2wm-transient)

(defun e2wm-config-bind-prefix (&optional key)
  "Bind `e2wm-transient' to KEY (default \"C-c ;\") in `global-map'."
  (define-key global-map (kbd (or key "C-c ;")) #'e2wm-transient))

(provide 'e2wm-config)
;;; e2wm-config.el ends here
