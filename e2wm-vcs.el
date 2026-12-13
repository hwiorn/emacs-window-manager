;;; e2wm-vcs.el --- Modern VCS (Magit v3/v4 & VC) perspective for e2wm -*- lexical-binding: t; -*-

;; Copyright (C) 2010-2024 Masashi Sakurai
;; Copyright (C) 2026 Tim Lee <hwiorn@gmail.com>

;; Author: Tim Lee <hwiorn@gmail.com>
;; Package-Requires: ((emacs "29.1") (wlf-ng "0.1.0") (e2wm "2.0.0"))
;; Keywords: vc, git, windows

;;; Commentary:

;; Modernized VCS perspective for `e2wm' v2.
;; Replaces legacy Magit v2, Monky (Mercurial), and dsvn (Subversion)
;; plugins with a clean 2-pane Magit v3/v4 perspective (with `vc-dir'
;; fallback when Magit is not installed).

;;; Code:

(require 'e2wm)

(defvar magit-display-buffer-function)
(declare-function magit-status-setup-buffer "magit-status")
(declare-function magit-toplevel "magit-git")

(defcustom e2wm-vcs-allow-remote nil
  "When nil, skip blocking Git/VC probing on TRAMP remote directories."
  :type 'boolean
  :group 'e2wm)

(defun e2wm-vcs--open-status (wm)
  "Populate the `status' slot in WM using Magit (or `vc-dir' / info fallback)."
  (let* ((remote (and (not e2wm-vcs-allow-remote)
                      (file-remote-p default-directory)))
         (dir (if remote default-directory (e2wm--project-root-dir)))
         (remote (or remote (and (not e2wm-vcs-allow-remote) (file-remote-p dir))))
         (magit-ok (and (not remote) (require 'magit-status nil t)))
         (git-root (and magit-ok
                        (fboundp 'magit-toplevel)
                        (magit-toplevel dir))))
    (wlf-ng-select wm 'status)
    (cond
     (git-root
      (let ((magit-display-buffer-function #'display-buffer)
            (display-buffer-overriding-action
             '((wlf-ng-display-buffer-in-slot) (wlf-ng-slot . status))))
        (magit-status-setup-buffer git-root)))
     ((and (not remote)
           (fboundp 'vc-responsible-backend)
           (ignore-errors (vc-responsible-backend dir t)))
      (vc-dir dir))
     (t
      (let ((buf (get-buffer-create "*e2wm-vcs*")))
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (erase-buffer)
            (insert (if remote
                        (format "e2wm-vcs: skipped remote TRAMP dir %s (non-blocking).\n" dir)
                      (format "e2wm-vcs: %s is not inside a Git/VC repository.\n" dir)))))
        (wlf-ng-set-buffer wm 'status buf t)
        (message "e2wm-vcs: %s" (if remote "skipped remote TRAMP dir" "not inside a Git/VC repository")))))))

(defcustom e2wm-vcs-detail-buffer-regexp
  (rx (or "magit-diff" "magit-log" "magit-revision" "magit-stash" "magit-process"))
  "Regexp of Magit secondary buffers routed to the `detail' slot."
  :type 'regexp
  :group 'e2wm)

(e2wm-define-perspective 'magit
  :title "Git / Magit"
  :recipe '(| (:left-size-ratio 0.45) status detail)
  :slots '((:name status)
           (:name detail :buffer "*scratch*"))
  :display-rules (list (wlf-ng-make-display-rule e2wm-vcs-detail-buffer-regexp 'detail))
  :on-activate #'e2wm-vcs--open-status)

;;;###autoload
(defun e2wm:dp-magit ()
  "Switch to the `magit' VCS perspective."
  (interactive)
  (e2wm-activate-perspective 'magit))

(provide 'e2wm-vcs)
;;; e2wm-vcs.el ends here
