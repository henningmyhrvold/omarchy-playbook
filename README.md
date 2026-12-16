# Omarchy Workstation Playbook

Ansible playbook for configuring my Arch Linux workstation on top of **Omarchy 4 ("Quattro")**.

> **Requires Omarchy 4.** `bootstrap.sh` refuses to run on Omarchy 3.x. Upgrade with
> `omarchy-upgrade-to-quattro` first. See [PLAN.md](PLAN.md) for what the migration changed.

## Layering

Omarchy owns the desktop and, as of Quattro, a good deal more:

| Omarchy 4 owns | This playbook owns |
|---|---|
| Hyprland (Lua config), Quickshell shell (bar, menu, notifications, lock, OSD) | Extra packages from the official repos and AUR |
| foot, Neovim, fonts, audio, SDDM, themes | Zsh + Oh-My-Zsh + Powerlevel10k |
| Firewall baseline (ufw + ufw-docker) | Extra firewall rules |
| DNS (`omarchy-dns`, systemd-resolved) | WireGuard, Tor SOCKS proxy |
| `/etc/docker/daemon.json` | Docker service, group membership, Python bindings |
| Coding agents, their skills, herdr and its integrations | |
| | VSCode, Go, dotfile symlinks |

Nothing here writes into Omarchy's own files. On Quattro those live in
`/usr/share/omarchy` (pacman-owned); `~/.local/share/omarchy` is a compatibility symlink.

## Quick Start

```bash
# Set target_user, target_hostname and github_user to yours
$EDITOR config.yml

# Run the playbook
./bootstrap.sh
```

## Usage

```bash
# Run everything
./bootstrap.sh

# Extra arguments are passed through to ansible-playbook
./bootstrap.sh --tags zsh

# Run specific roles (they're self-contained)
ansible-playbook playbook.yml --tags zsh
ansible-playbook playbook.yml --tags "zsh,dotfiles"

# Cross-cutting tags spanning roles
ansible-playbook playbook.yml --tags packages
ansible-playbook playbook.yml --skip-tags packages

# Dry run — the primary way to validate a change
ansible-playbook playbook.yml --check --diff

# Inspect
ansible-playbook playbook.yml --syntax-check
ansible-playbook playbook.yml --list-tags
```

## Roles

Each role is self-contained: it installs its own packages, creates its own
directories, and makes its own symlinks, so `--tags <role>` is always a
complete standalone run.

| Role | Description | Tag |
|------|-------------|-----|
| `hostname` | Renames the machine (set with `target_hostname` in `config.yml`) | `hostname` |
| `idle` | Screensaver/lock timeouts (set in `roles/idle/defaults/main.yml`) | `idle` |
| `pacman` | Extra packages from the official repos | `pacman` |
| `aur` | Asserts `yay` is available (Omarchy ships it) | `aur` |
| `aur_packages` | Extra packages from the AUR | `aur-packages` |
| `zsh` | Zsh with Oh-My-Zsh and Powerlevel10k (does not `chsh`) | `zsh` |
| `vscode` | VSCode with Wayland flags, extensions, settings | `vscode` |
| `go` | Go toolchain and `GOPATH` workspace | `go` |
| `firewall` | Extra ufw rules on top of Omarchy's baseline | `firewall` |
| `wireguard` | WireGuard tooling, killswitch, `wg-on`/`wg-off` | `wireguard` |
| `tor_proxy` | Tor SOCKS proxy with `tor-on`/`tor-off` | `tor_proxy` |
| `docker_engine` | Docker service, docker group, Python bindings | `docker` |
| `folders` | Creates directories listed in `config.yml` | `folders` |
| `dotfiles` | Clones the dotfiles repo and symlinks configs | `dotfiles` |
| `links` | Extra symlinks from `regular_links` | `links` |
| `coding_agents` | Installs omp and pi, sets omp behaviour, herdr integrations | `coding-agents` |

Dormant roles, present but not in `playbook.yml`: `permissions`.

### Coding agents

Omarchy 4 owns the coding agents, their shared skills (`~/.agents/skills`) and the
herdr integrations. Most agents are installed by `scripts/omarchy-mods-installs.sh`
in the dotfiles repo. Pick a default with:

```bash
omarchy default agent claude   # or omp, pi, codex, opencode …
```

The `coding_agents` role installs `omp` and `pi` and sets how omp behaves. Models and
logins are not managed: run `/login` and `/model` inside each tool.

## Configuration

Edit `config.yml` — it is the single file you change. Role defaults live in
`roles/<role>/defaults/main.yml` and anything in `config.yml` overrides them.

```yaml
# Official repos
pacman_installed_packages:
  - package-name

# AUR
aur_installed_packages:
  - aur-package-name

# Extra firewall rules (Omarchy owns the deny-in baseline)
firewall_allowed_tcp_ports: [22]

# Dotfile symlinks
dotfiles_links:
  - { src: "app/config", dest: ".config/app/config" }
```

### Fingerprint sudo

With a fingerprint enrolled, Omarchy's `/etc/pam.d/sudo` asks for a finger
before the password (while the lid is open). Ansible's `--ask-become-pass`
can't answer that, so escalation times out right after `BECOME password:`.
`bootstrap.sh` handles it: it runs `sudo -v` once (finger or password), installs
a temporary `NOPASSWD` drop-in at `/etc/sudoers.d/zz-omarchy-playbook` for the
run, and removes it on exit. Prefer `./bootstrap.sh <args>` over calling
`ansible-playbook -K` directly. If a run is ever killed hard (power loss),
delete that file by hand.

## Requirements

- Arch Linux with **Omarchy 4**
- Ansible (`sudo pacman -S ansible`) — `bootstrap.sh` installs it if missing
- sudo privileges

## Companion Repository

[omarchy-dotfiles](https://github.com/henningmyhrvold/omarchy-dotfiles) — the actual
config files that get symlinked, plus the Omarchy customization scripts. Note the
playbook clones it with `update: false`, so it never pulls over local edits; update
it manually with `git -C ~/src/omarchy-dotfiles pull`.
