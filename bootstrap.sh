#!/bin/bash
set -euo pipefail

DOTFILES_PLAYBOOK=$(dirname "$(realpath "${BASH_SOURCE[0]}")")

# Verify Omarchy 4 ("Quattro") is installed.
#
# Keyed on the package rather than ~/.local/share/omarchy: on Quattro that path
# is only a compatibility symlink to /usr/share/omarchy, so `-d` succeeds on
# both 3.x and 4.x and proves nothing about the version. The `omarchy` package
# is what actually defines the Quattro layout.
if ! command -v pacman &> /dev/null; then
    echo "Error: pacman not found. This playbook targets Arch/Omarchy."
    exit 1
fi

if ! pacman -Q omarchy &> /dev/null; then
    echo "Error: Omarchy 4 (Quattro) not detected — the 'omarchy' package is missing."
    if [ -d "$HOME/.local/share/omarchy" ]; then
        echo "An older Omarchy appears to be installed (version: $(cat "$HOME/.local/share/omarchy/version" 2>/dev/null || echo unknown))."
        echo "This playbook no longer supports Omarchy 3.x. Upgrade first:"
        echo "    omarchy-upgrade-to-quattro"
    else
        echo "Install Omarchy 4 first."
    fi
    exit 1
fi

echo "Omarchy detected: $(pacman -Q omarchy)"
[[ $(omarchy version) == 4.* ]] || { echo 'This playbook requires Omarchy 4.' >&2; exit 1; }

# Run `omarchy update` separately when needed so Omarchy's migrations run too.

# Install Ansible if not present
if ! command -v ansible &> /dev/null; then
    echo "Installing Ansible..."
    sudo pacman -S --noconfirm ansible
    hash -r
fi

# Install Ansible requirements
echo "Installing Ansible requirements..."
ansible-galaxy install -r "$DOTFILES_PLAYBOOK/requirements.yml"

# Privilege escalation
#
# Omarchy puts pam_fprintd in front of the password in /etc/pam.d/sudo
# (whenever the laptop lid is open and a finger is enrolled). Ansible feeds
# sudo the become password on stdin and waits for a password prompt, but PAM
# asks for a finger first, so a task's escalation times out and the run stops
# right after "BECOME password:". Instead, authenticate once here (finger or
# password, interactively), then allow passwordless sudo for this user only
# while the playbook runs. The drop-in is removed however the script exits.
SUDOERS_DROPIN=/etc/sudoers.d/zz-omarchy-playbook
echo "Authenticating sudo (fingerprint or password)..."
sudo -v

remove_sudoers_dropin() { sudo rm -f "$SUDOERS_DROPIN"; }
trap remove_sudoers_dropin EXIT
trap 'exit 130' INT TERM HUP

dropin_tmp=$(mktemp)
# The rule also expires by itself, in case the script is killed or power is lost.
expires=$(date -u -d '+3 hours' +%Y%m%d%H%M%SZ)
printf '%s ALL=(ALL:ALL) NOTAFTER=%s NOPASSWD: ALL\n' "$(id -un)" "$expires" >"$dropin_tmp"
sudo visudo -cqf "$dropin_tmp"
sudo install -m 0440 -o root -g root "$dropin_tmp" "$SUDOERS_DROPIN"
rm -f "$dropin_tmp"

# Run playbook
echo "Running Ansible playbook..."
cd "$DOTFILES_PLAYBOOK"
ansible-playbook playbook.yml --diff -v "$@"

echo "Done!"
