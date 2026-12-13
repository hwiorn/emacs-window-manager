;;; e2wm-test.el --- ERT test suite for modernized e2wm -*- lexical-binding: t; -*-

;;; Commentary:
;; Tests e2wm v2 perspectives, wlf-ng integration, display-buffer routing,
;; Magit v4/vc-dir VCS perspective, and backward-compatible command aliases.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'wlf-ng)
(require 'e2wm)
(require 'e2wm-vcs)
(require 'e2wm-config)

(ert-deftest e2wm-test-register-and-activate-code-perspective ()
  "Activating the `code' perspective should build tree/main/sub slots."
  (unwind-protect
      (let ((wm (e2wm-activate-perspective 'code)))
        (should (wlf-ng-wm-p wm))
        (should (eq (e2wm-current-perspective) 'code))
        (should (wlf-ng-slot-live-p wm 'main))
        (should (wlf-ng-slot-live-p wm 'tree))
        (should (wlf-ng-slot-live-p wm 'sub)))
    (e2wm-stop-management)
    (delete-other-windows)))

(ert-deftest e2wm-test-two-perspective-and-swap ()
  "Activating `two' should create left/right slots and `e2wm-swap-two' should swap buffers."
  (let ((buf-a (get-buffer-create "*e2wm-a*"))
        (buf-b (get-buffer-create "*e2wm-b*")))
    (unwind-protect
        (let ((wm (e2wm-activate-perspective 'two)))
          (wlf-ng-set-buffer wm 'left buf-a)
          (wlf-ng-set-buffer wm 'right buf-b)
          (should (eq (wlf-ng-get-buffer wm 'left) buf-a))
          (should (eq (wlf-ng-get-buffer wm 'right) buf-b))
          (e2wm-swap-two)
          (should (eq (wlf-ng-get-buffer wm 'left) buf-b))
          (should (eq (wlf-ng-get-buffer wm 'right) buf-a)))
      (e2wm-stop-management)
      (dolist (b (list buf-a buf-b))
        (when (buffer-live-p b) (kill-buffer b)))
      (delete-other-windows))))

(ert-deftest e2wm-test-mode-manages-display-buffer-rules-cleanly ()
  "Enabling `e2wm-mode' adds slot routing rules; disabling removes them cleanly."
  (let ((orig-len (length display-buffer-alist)))
    (unwind-protect
        (progn
          (e2wm-mode 1)
          (should (> (length display-buffer-alist) orig-len))
          (should (cl-some (lambda (r)
                             (and (listp (cadr r))
                                  (memq 'wlf-ng-display-buffer-in-slot (cadr r))))
                           display-buffer-alist))
          (e2wm-mode -1)
          (should (= (length display-buffer-alist) orig-len)))
      (when e2wm-mode (e2wm-mode -1)))))

(ert-deftest e2wm-test-vcs-perspective-registered-and-activates ()
  "`magit' VCS perspective should be registered and build status/detail slots."
  (should (gethash 'magit e2wm--perspectives))
  (cl-letf (((symbol-function 'e2wm-vcs--open-status)
             (lambda (wm)
               (wlf-ng-set-buffer wm 'status (get-buffer-create "*e2wm-vcs-status*")))))
    (unwind-protect
        (let ((wm (e2wm-activate-perspective 'magit)))
          (should (wlf-ng-wm-p wm))
          (should (wlf-ng-slot-live-p wm 'status))
          (should (wlf-ng-slot-live-p wm 'detail)))
      (e2wm-stop-management)
      (when (get-buffer "*e2wm-vcs-status*")
        (kill-buffer "*e2wm-vcs-status*"))
      (delete-other-windows))))

(ert-deftest e2wm-test-legacy-aliases-exist ()
  "Legacy `e2wm:*' entry points should remain callable as aliases."
  (should (fboundp 'e2wm:start-management))
  (should (fboundp 'e2wm:stop-management))
  (should (fboundp 'e2wm:dp-code))
  (should (fboundp 'e2wm:dp-two))
  (should (fboundp 'e2wm:dp-doc))
  (should (fboundp 'e2wm:dp-magit)))

(provide 'e2wm-test)
;;; e2wm-test.el ends here
