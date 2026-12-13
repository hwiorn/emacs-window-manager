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

## Perspectives (Presets)

- `code` (`e2wm:dp-code`): VS Code-style IDE — `tree` (left 22%, `dired-sidebar`/`dired`) | `main` (upper 72%) | `outline` (right 24%, `imenu-list`, default hidden) / `sub` (lower 28%, terminal/Flymake/compilation/Help)
- `debug` (`e2wm:dp-debug`): LLDB / GDB / Dape debugger — `main` (65%, + `*dape-source*`) | `inspect` (35%, `*dape-info*`/`*dape-memory*`/`*dape-disassemble*`/`*locals of*`/`*stack frames of*`/`*registers of*`/`*disassembly of*`) / `repl` (30%, `*dape-repl*`/`*dape-shell*`/`*dape-connection*`/`*gud-*`/IO)
- `dired` (`e2wm:dp-dired`): Two-pane file manager + shell — `left` (50% Dired) | `right` (50% Dired, works with `dired-dwim-target`) / `shell` (28% `vterm`/`vtermrs`/`eshell`)
- `two` (`e2wm:dp-two`): `left` (50%) | `right` (50%) + toggleable `sub` bottom pane (`e2wm-swap-two` to swap)
- `doc` (`e2wm:dp-doc`): `main` (62%) | `sub` (38%)
- `magit` (`e2wm:dp-magit`): `status` (45%) | `detail` (55%, `magit-diff`/`log`/`revision`/`stash`)
- `review` (`e2wm:dp-review`): `main` (55%) | `diff` (upper 60%) / `notes` (lower 40%)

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
