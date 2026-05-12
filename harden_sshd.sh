#!/bin/sh

################################################################################
# Date: 2026.05.11
# Author: Antarkadia / https://antarkadia.com
# File: harden_sshd.sh - A comprehensive script to harden the OpenSSH deamon 
# configuration on FreeBSD 15.
################################################################################
# WARNING: Ensure you have an SSH Key configured and working before running!
#
# SUMMARY:
# This script automates the process of securing OpenSSH on FreeBSD. It backs up
# your current configuration, applies modern cryptographic standards (disabling
# weak ciphers and NIST curves), disables password and root authentication, and
# optionally regenerates strong host keys. It features built-in syntax checking
# and will automatically revert changes if the new configuration is invalid.
#
# USAGE:
# 1. Ensure your public SSH key is correctly added to ~/.ssh/authorized_keys.
# 2. Make the script executable: chmod +x harden_sshd.sh
# 3. Run the script as root: sudo ./harden_sshd.sh
# 4. Follow the interactive prompts to regenerate host keys and restart sshd.
################################################################################

set -eu

SSHD_CONFIG="/etc/ssh/sshd_config"
BACKUP_FILE="${SSHD_CONFIG}.$(date +%s).bak"

# 1. Check for root privileges
if [ "$(id -u)" -ne 0 ]; then
  echo "[-] Error: This script must be run as root." >&2
  exit 1
fi

echo "[+] Creating backup of ${SSHD_CONFIG} at ${BACKUP_FILE}"
cp "${SSHD_CONFIG}" "${BACKUP_FILE}"

echo "[+] Applying hardened configurations..."

# 2 & 3. Define and apply the hardened parameters
while read -r key value || [ -n "$key" ]; do
    # Skip comments and empty lines
    case "$key" in
        ""|\#*) continue ;;
    esac

    # If the parameter exists (either commented or not), replace it
    if grep -qiE "^[#[:space:]]*${key}([[:space:]]|$)" "${SSHD_CONFIG}"; then
        # FreeBSD sed uses -i '' for in-place editing without backup
        sed -i '' -E "s/^[#[:space:]]*${key}([[:space:]]|$).*/${key} ${value}/i" "${SSHD_CONFIG}"
    else
        # If the parameter does not exist, safely insert it at the top of the file
        temp_file=$(mktemp)
        echo "${key} ${value}" > "$temp_file"
        cat "${SSHD_CONFIG}" >> "$temp_file"
        cat "$temp_file" > "${SSHD_CONFIG}"
        rm -f "$temp_file"
    fi
    echo "  -> Set ${key} to ${value}"
done << 'EOF'
# Authentication & Access
PermitRootLogin no
PasswordAuthentication no
PermitEmptyPasswords no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
MaxAuthTries 3
MaxSessions 2

# Forwarding & Tunneling
X11Forwarding no
AllowAgentForwarding no
AllowTcpForwarding no

# Session Management
ClientAliveInterval 300
ClientAliveCountMax 2
TCPKeepAlive no

# Obsolete & Weak Authentications
GSSAPIAuthentication no
HostbasedAuthentication no
IgnoreRhosts yes
UseDNS no

# Auditing
LogLevel VERBOSE

# Modern Cryptography (Mozilla / OpenSSH Best Practices)
HostKeyAlgorithms ssh-ed25519,ssh-ed25519-cert-v01@openssh.com,rsa-sha2-512,rsa-sha2-512-cert-v01@openssh.com,rsa-sha2-256,rsa-sha2-256-cert-v01@openssh.com
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com,aes256-ctr,aes192-ctr,aes128-ctr
KexAlgorithms curve25519-sha256@libssh.org,curve25519-sha256,diffie-hellman-group16-sha512,diffie-hellman-group18-sha512
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,umac-128-etm@openssh.com
EOF

# 4. (Optional) Regenerate Host Keys
echo ""
echo "========================================================================"
echo " WARNING: Regenerating host keys will change this server's fingerprint."
echo " Existing clients will get a 'REMOTE HOST IDENTIFICATION HAS CHANGED'"
echo " warning and will need to update their ~/.ssh/known_hosts file."
echo "========================================================================"
printf "[?] Do you want to regenerate the SSH host keys now? (y/N) "
read -r regen_response
case "$regen_response" in
    [yY]|[yY][eE][sS])
        echo "[+] Backing up and removing old host keys..."
        mkdir -p /etc/ssh/old_keys_backup
        mv /etc/ssh/ssh_host_*_key /etc/ssh/ssh_host_*_key.pub /etc/ssh/old_keys_backup/ 2>/dev/null || true
        echo "[+] Generating new Ed25519 host key..."
        ssh-keygen -t ed25519 -f /etc/ssh/ssh_host_ed25519_key -N "" -q
        echo "[+] Generating new 4096-bit RSA host key..."
        ssh-keygen -t rsa -b 4096 -f /etc/ssh/ssh_host_rsa_key -N "" -q
        echo "[+] Host keys regenerated successfully."
        ;;
    *)
        echo "[-] Skipping host key regeneration."
        ;;
esac
echo ""

echo "[+] Verifying configuration syntax..."

# 5. Validate configuration before restarting
if sshd -t -f "${SSHD_CONFIG}"; then
    echo "[+] Configuration is valid."
    echo ""
    echo "========================================================================"
    echo " WARNING: Password authentication and Root login have been disabled."
    echo " Ensure your SSH key is authorized before closing your current session!"
    echo "========================================================================"
    echo ""
    
    printf "[?] Do you want to restart the SSH service now? (y/N) "
    read -r response
    case "$response" in
        [yY]|[yY][eE][sS])
            if command -v service >/dev/null 2>&1; then
                service sshd restart
            else
                /etc/rc.d/sshd restart
            fi
            echo "[+] SSH service restarted successfully."
            ;;
        *)
            echo "[-] SSH service was NOT restarted. Changes will apply on next restart."
            ;;
    esac
else
    echo "[-] ERROR: Invalid configuration generated! Reverting to backup..." >&2
    cp "${BACKUP_FILE}" "${SSHD_CONFIG}"
    echo "[-] Reverted to backup. Check your OpenSSH version compatibility." >&2
    exit 1
fi
