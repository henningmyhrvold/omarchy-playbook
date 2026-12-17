# Omarchy Workstation Playbook

Ansible playbook for configuring my Arch Linux workstation on top of **Omarchy 4**.

> Made for a fresh Omarchy 4 install. It does not clean up after older setups.

## Layering

Omarchy owns the desktop and a good deal more:

| Omarchy 4 owns | This playbook owns |
|---|---|
| Hyprland (Lua config), Quickshell shell (bar, menu, notifications, lock, OSD) | Extra packages from the official repos and AUR |
| foot, Neovim, fonts, audio, SDDM, themes | Zsh + Oh-My-Zsh + Powerlevel10k |
| Firewall baseline (ufw + ufw-docker) | Extra firewall rules |
| DNS (`omarchy-dns`, systemd-resolved) | WireGuard, Tor SOCKS proxy |
| Docker | |
| Coding agents, their skills, herdr | omp and pi, how omp behaves, their herdr integrations |
| Idle handling and the default hostname | Screensaver/lock timeouts, your own hostname |
| | Ghostty as default terminal, the Spectra theme, dotfile symlinks |

Nothing here writes into Omarchy's own files. Those live in
`/usr/share/omarchy`.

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

# Run one role (extra arguments are passed through to ansible-playbook)
./bootstrap.sh --tags zsh

# Run specific roles
./bootstrap.sh --tags "zsh,dotfiles"

# Cross-cutting tags spanning roles
./bootstrap.sh --tags packages
./bootstrap.sh --skip-tags packages

# Dry run — the primary way to validate a change
./bootstrap.sh --check

# Inspect (no sudo needed)
ansible-playbook playbook.yml --syntax-check
ansible-playbook playbook.yml --list-tags
```

## Roles

Each role installs its own packages, creates its own directories, and makes its
own symlinks, so `--tags <role>` works on its own. Your username, hostname and
repositories come from `config.yml`.

| Role | Description | Tag |
|------|-------------|-----|
| `hostname` | Renames the machine (set with `target_hostname` in `config.yml`) | `hostname` |
| `idle` | Screensaver/lock timeouts (set in `roles/idle/defaults/main.yml`) | `idle` |
| `pacman` | Extra packages from the official repos | `pacman` |
| `aur` | Asserts `yay` is available (Omarchy ships it) | `aur` |
| `aur_packages` | Extra packages from the AUR | `aur-packages` |
| `zsh` | Zsh with Oh-My-Zsh and Powerlevel10k (does not `chsh`) | `zsh` |
| `firewall` | Extra ufw rules on top of Omarchy's baseline | `firewall` |
| `wireguard` | WireGuard tooling, killswitch, `wg-on`/`wg-off` | `wireguard` |
| `tor_proxy` | SOCKS proxy over SSH to a Tor hidden service, `tor-on`/`tor-off` | `tor_proxy` |
| `folders` | Creates directories listed in `config.yml` | `folders` |
| `dotfiles` | Clones the dotfiles repo and symlinks configs | `dotfiles` |
| `links` | Extra symlinks from `regular_links` | `links` |
| `desktop` | Ghostty as default terminal, clones and links the Spectra theme | `desktop` |
| `coding_agents` | Installs omp and pi, sets omp behaviour, herdr integrations | `coding-agents` |

### Desktop

The `desktop` role only prepares files. Finish the setup from your logged-in Omarchy
session (safe to repeat):

```bash
~/src/omarchy-dotfiles/scripts/omarchy-mods-first-time.sh
```

This sets up the desktop and logos, installs apps and removes unwanted ones. Add
`--desktop-only` for just the theme, blur, keyboard, herdr and lock screen.

### Tor proxy

The role writes `~/.config/systemd/user/tor-socks-proxy.service` once and never
overwrites it. Replace `<your.onion>` in that file with the real address; don't put
the address in this repo.

It also adds **Google Chrome (Proxy)** to the app launcher, next to the regular Chrome.
It sends all browsing through the proxy and has its own profile, so bookmarks, logins
and extensions are separate. Pages won't load while the proxy is off (`tor-on` starts
it). Anything that can't use the proxy is blocked, so some video calls won't work, and
`localhost` means the machine at the far end of the proxy, not this one.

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

Edit `config.yml`. Username, hostname, GitHub account and the dotfiles folder are set
only there. Role defaults, such as the idle timeouts and omp's settings, live in
`roles/<role>/defaults/main.yml`, and anything in `config.yml` overrides them.

```yaml
# You and your machine
target_user: youruser
target_hostname: yourhost
github_user: yourgithubname   # owner of the dotfiles and theme repos

# Where the dotfiles repo is cloned
dotfiles_repo_local_destination: "{{ dotfiles_home }}/src/omarchy-dotfiles"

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
run, and removes it on exit. If a run is killed hard (power loss), the rule stops
working by itself 3 hours after the run started, and the next run replaces the file.

Always use `./bootstrap.sh <args>` rather than `ansible-playbook -K`. The
`aur_packages` and `zsh` roles require it: `yay` calls `sudo` itself and cannot
answer a prompt, so they stop with a message if `sudo` would ask for one. No role
changes the sudo rules.

## Requirements

- Arch Linux with **Omarchy 4**
- Ansible (`sudo pacman -S ansible`) — `bootstrap.sh` installs it if missing
- sudo privileges

## Companion Repositories

[omarchy-dotfiles](https://github.com/henningmyhrvold/omarchy-dotfiles) — the actual
config files that get symlinked, plus the Omarchy customization scripts.

[omarchy-spectra-theme](https://github.com/henningmyhrvold/omarchy-spectra-theme) — the
desktop theme.

The playbook clones both with `update: false`, so it never pulls over local edits.
Update them manually, for example with `git -C ~/src/omarchy-dotfiles pull`.
