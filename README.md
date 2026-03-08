# Cypht Webmail Installer for Debian 13

A hands-free bash script to deploy [Cypht v2](https://github.com/cypht-org/cypht) and configure a native unified inbox. 

### 🖥️ Environment & Compatibility
* **Architecture:** 64-bit systems only (amd64/x86_64).
* **Environment:** While this script can technically be executed on bare metal or standard VMs, it has been specifically developed and **tested exclusively inside LXC containers running on Proxmox VE**.

### 🛠️ The Problem It Solves
Debian 13 (Trixie) ships with PHP 8.4, which removed the core IMAP extension. This causes Cypht (and other IMAP-dependent webmails) to fail on installation. This script seamlessly works around the issue by:
1. Temporarily pulling the legacy `libc-client2007e-dev` library from the Debian 12 repository.
2. Compiling the PHP 8.4 IMAP extension natively via PECL.
3. Automatically configuring Nginx, PHP-FPM, local storage, and background sync cron jobs.

### 🚀 Usage
Run the following commands as `root` inside your Debian 13 LXC:

```bash
wget [https://raw.githubusercontent.com/vladimirkaplan/cypht/main/install-cypht.sh](https://raw.githubusercontent.com/vladimirkaplan/cypht/main/install-cypht.sh)
chmod +x install-cypht.sh
./install-cypht.sh