;;; e2wm-vcs.el --- Modern VCS (Magit v3/v4 & VC) perspective for e2wm -*- lexical-binding: t; -*-

;; Copyright (C) 2010-2024 Masashi Sakurai
;; Copyright (C) 2026 hwiorn

;; Author: hwiorn
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: vc, git, windows

;;; Commentary:

;; Modernized VCS perspective for `e2wm' v2.
;; Replaces legacy Magit v2, Monky (Mercurial), and dsvn (Subversion)
;; plugins with a clean 2-pane Magit v3/v4 perspective (with `vc-dir'
;; fallback when Magit is not installed).

;;; Code:

(require 'e2wm)

(declare-function magit-status-setup-buffer "magit-status")

(defun e2wm-vcs--open-status (wm)
  "Populate the `status' slot in WM using Magit (or `vc-dir' fallback)."
  (let ((dir (e2wm--project-root-dir)))
    (wlf-ng-select wm 'status)
    (cond
     ((require 'magit-status nil t)
      (let ((display-buffer-overriding-action
             '((wlf-ng-display-buffer-in-slot) (wlf-ng-slot . status))))
        (magit-status-setup-buffer dir)))
     (t
      (vc-dir dir)))))

(e2wm-define-perspective 'magit
  :title "Git / Magit"
  :recipe '(| (:left-size-ratio 0.45) status detail)
  :slots '((:name status)
           (:name detail :buffer "*scratch*"))
  :on-activate #'e2wm-vcs--open-status)

;;;###autoload
(defun e2wm:dp-magit ()
  "Switch to the `magit' VCS perspective."
  (interactive)
  (e2wm-activate-perspective 'magit))

(provide 'e2wm-vcs)
;;; e2wm-vcs.el ends here
