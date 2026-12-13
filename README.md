# emacs-window-manager (e2wm v2)

Lightweight, modernized fork of [`kiwanami/emacs-window-manager`](https://github.com/kiwanami/emacs-window-manager) rebuilt on [`wlf-ng`](https://github.com/hwiorn/wlf-ng) and Emacs 29+/31+ native primitives.

## What Changed in v2

| Legacy e2wm (v1.x, ~5,000 LOC) | Modernized e2wm (v2.0, ~330 LOC) |
|---|---|
| `window-layout.el` + Emacs 23 `cl` | [`wlf-ng`](https://github.com/hwiorn/wlf-ng) (`window-parameter`, `window-state-get/put`, `tab-bar`) |
| `defadvice` on `switch-to-buffer`/`pop-to-buffer`/`bury-buffer` | Clean `display-buffer-alist` routing via `e2wm-mode` |
| Hand-rolled file tree, history list, clock, `top`, GC dashboard | Delegates to modern packages (`dired`/`project.el`, `vterm`/`eat`/`eshell`, `vertico`/`consult`) |
| Magit v2, Monky (Hg), dsvn (SVN) | Modern Magit v3/v4 (`e2wm-vcs.el`) with `vc-dir` fallback |
| Ecukes / Cask / Travis CI | Built-in ERT (`make check`) + strict `byte-compile-error-on-warn` |

## Perspectives

- `code` (`e2wm:dp-code`): `tree` (left 22%) | `main` (upper 72%) / `sub` (lower 28%)
- `two` (`e2wm:dp-two`): `left` (50%) | `right` (50%) + toggleable `sub` bottom pane (`e2wm-swap-two` to swap)
- `doc` (`e2wm:dp-doc`): `main` (62%) | `sub` (38%)
- `magit` (`e2wm:dp-magit`): `status` (45%) | `detail` (55%)

## Usage (Elpaca)

```elisp
(use-package wlf-ng
  :ensure (:host github :repo "hwiorn/wlf-ng"))

(use-package e2wm
  :ensure (:host github :repo "hwiorn/emacs-window-manager")
  :after wlf-ng
  :commands (e2wm-start-management e2wm-switch-perspective
             e2wm:dp-code e2wm:dp-two e2wm:dp-doc e2wm:dp-magit)
  :config
  (require 'e2wm-config)
  (e2wm-config-bind-prefix "C-c ;"))
```

## Development

```bash
make check
```
