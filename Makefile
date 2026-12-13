EMACS ?= emacs
WLF_NG_DIR ?= ../2026_12_개인_wlf-ng

.PHONY: test compile check clean

compile:
	$(EMACS) -Q --batch -L . -L "$(WLF_NG_DIR)" \
	  --eval '(setq byte-compile-error-on-warn t)' \
	  -f batch-byte-compile e2wm.el e2wm-vcs.el e2wm-presets.el e2wm-ext.el e2wm-transient.el e2wm-config.el
	rm -f e2wm.elc e2wm-vcs.elc e2wm-presets.elc e2wm-ext.elc e2wm-transient.elc e2wm-config.elc

test:
	$(EMACS) -Q --batch -L . -L "$(WLF_NG_DIR)" \
	  -l test/e2wm-test.el -f ert-run-tests-batch-and-exit

check: compile test

clean:
	rm -f *.elc test/*.elc
