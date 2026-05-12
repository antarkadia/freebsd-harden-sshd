# FreeBSD SSHD Hardening Script

## Summary
`harden_sshd.sh` is a comprehensive, interactive shell script designed to secure the OpenSSH daemon configuration on FreeBSD 15 systems. 

It implements modern security best practices by:
- **Disabling weak authentication**: Disables root logins, password authentication, and interactive keyboard authentications.
- **Enforcing modern cryptography**: Restricts Ciphers, KEX (Key Exchange), and MACs to strong, modern standards (e.g., dropping vulnerable NIST elliptic curves and weak Diffie-Hellman groups).
- **Restricting features**: Disables X11, TCP, and agent forwarding to minimize the attack surface.
- **Improving auditing & session management**: Increases logging verbosity and automatically drops idle connections.
- **Regenerating Host Keys (Optional)**: Automatically backs up and replaces old, potentially weak host keys (like ECDSA/DSA) with newly generated, strong Ed25519 and 4096-bit RSA keys.

The script is designed to be safe: it creates a backup of your configuration before making changes, validates the configuration syntax before applying it, and automatically reverts to the backup if any errors are detected.

## Usage

**⚠️ WARNING:** Before running this script, you **must** ensure that you have an SSH public key successfully added to your user's `~/.ssh/authorized_keys` file and that it functions correctly. Password authentication will be disabled by this script, and failing to have a working key could lock you out of your server!

1. **Transfer the script to your FreeBSD server**.
2. **Make the script executable**:
   ```bash
   chmod +x harden_sshd.sh
   ```
3. **Run the script as root**:
   ```bash
   sudo ./harden_sshd.sh
   ```
4. **Follow the interactive prompts**:
   - The script will ask if you want to regenerate the SSH host keys. (Select `y` to apply the strongest keys and remove old ones, but note that this will trigger a "Remote Host Identification Has Changed" warning on existing clients).
   - The script will ask if you want to restart the `sshd` service to apply the new changes immediately.