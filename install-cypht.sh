#!/bin/bash

# ==============================================================================
# Cypht Webmail Installer for Debian 13 (LXC)
# This script installs Cypht v2 and natively compiles the missing PHP 8.4 IMAP
# extension by temporarily fetching the legacy C-client from Debian 12.
# ==============================================================================

# Terminal Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}===========================================${NC}"
echo -e "${GREEN}   Cypht Webmail LXC Installer (Debian 13) ${NC}"
echo -e "${GREEN}===========================================${NC}\n"

# 1. Check for root privileges
if [ "$EUID" -ne 0 ]; then
  echo -e "${YELLOW}Please run this script as root.${NC}"
  exit 1
fi

# 2. Gather Configuration from User
echo -e "${YELLOW}--- Configuration ---${NC}"
read -p "Enter your primary IMAP server (e.g., mail.example.com): " IMAP_SERVER
if [ -z "$IMAP_SERVER" ]; then
    echo "IMAP server is required. Exiting."
    exit 1
fi

read -p "Enter IMAP port [993]: " IMAP_PORT
IMAP_PORT=${IMAP_PORT:-993} # Defaults to 993 if left blank

read -p "Use TLS? (true/false) [true]: " IMAP_TLS
IMAP_TLS=${IMAP_TLS:-true}

echo -e "\n${GREEN}[1/7] Applying Debian 12 workaround for PHP 8.4 IMAP extension...${NC}"
# Debian 13 dropped libc-client2007e. We temporarily add the Bookworm repo to fetch it.
echo "deb http://deb.debian.org/debian bookworm main" > /etc/apt/sources.list.d/bookworm.list
apt-get update -qq
apt-get install -y libc-client2007e-dev mlock
rm /etc/apt/sources.list.d/bookworm.list
apt-get update -qq

echo -e "${GREEN}[2/7] Installing Debian 13 core packages and dependencies...${NC}"
apt-get install -y nginx php-fpm php-mbstring php-curl php-xml php-sqlite3 php-zip \
php-soap php-intl composer git unzip curl php-dev php-pear libkrb5-dev libssl-dev pkg-config cron

echo -e "${GREEN}[3/7] Compiling IMAP extension from source via PECL...${NC}"
pecl channel-update pecl.php.net
# Automatically answers 'yes' to SSL and Kerberos prompts during compile
printf "yes\nyes\n" | pecl install imap
echo "extension=imap.so" > /etc/php/8.4/mods-available/imap.ini
phpenmod imap

echo -e "${GREEN}[4/7] Cloning and building Cypht v2...${NC}"
git clone https://github.com/cypht-org/cypht.git /var/www/cypht
cd /var/www/cypht
git config --global --add safe.directory /var/www/cypht
COMPOSER_ALLOW_SUPERUSER=1 composer install --no-dev

echo -e "${GREEN}[5/7] Configuring Cypht environment...${NC}"
cp .env.example .env
mkdir -p users attachments app_data

# Inject user variables into .env
sed -i 's/^AUTH_TYPE=.*/AUTH_TYPE=IMAP/' .env
sed -i "s/^IMAP_AUTH_SERVER=.*/IMAP_AUTH_SERVER=${IMAP_SERVER}/" .env
sed -i "s/^IMAP_AUTH_PORT=.*/IMAP_AUTH_PORT=${IMAP_PORT}/" .env
sed -i "s/^IMAP_AUTH_TLS=.*/IMAP_AUTH_TLS=${IMAP_TLS}/" .env

# Set local storage directories
sed -i 's|^USER_SETTINGS_DIR=.*|USER_SETTINGS_DIR=/var/www/cypht/users|' .env
sed -i 's|^ATTACHMENT_DIR=.*|ATTACHMENT_DIR=/var/www/cypht/attachments|' .env
sed -i 's|^APP_DATA_DIR=.*|APP_DATA_DIR=/var/www/cypht/app_data|' .env

chown -R www-data:www-data /var/www/cypht

echo -e "${GREEN}[6/7] Configuring Nginx and background Cron jobs...${NC}"
cat << 'EOF' > /etc/nginx/sites-available/default
server {
    listen 80;
    server_name _;
    root /var/www/cypht;
    index index.php;
    
    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }
    
    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/php8.4-fpm.sock;
    }
}
EOF

# Add the 5-minute background sync job to the www-data user
(crontab -u www-data -l 2>/dev/null; echo "*/5 * * * * /usr/bin/php8.4 /var/www/cypht/scripts/cron.php > /dev/null 2>&1") | crontab -u www-data -

echo -e "${GREEN}[7/7] Starting services...${NC}"
systemctl enable --now cron
systemctl restart php8.4-fpm nginx

# Get the container's IP address
LXC_IP=$(hostname -I | awk '{print $1}')

echo -e "\n${GREEN}===========================================${NC}"
echo -e "${YELLOW}Installation Complete!${NC}"
echo -e "Access Cypht at: ${GREEN}http://${LXC_IP}${NC}"
echo -e "Log in using an existing email/password from ${IMAP_SERVER}"
echo -e "${GREEN}===========================================${NC}\n"