#!/bin/bash

# Create necessary directories
mkdir -p themes plugins

# Check which docker compose command is available
if command docker ps >/dev/null 2>&1; then
    COMPOSE_CMD="docker-compose"
elif command podman ps >/dev/null 2>&1; then
    COMPOSE_CMD="podman compose"
else
    echo "Error: Neither 'podman compose' nor 'docker-compose' found!" >&2
    exit 1
fi

# Start containers
$COMPOSE_CMD up -d

# Apply the permission fixes
$COMPOSE_CMD exec wordpress chown -R www-data:www-data /var/www/html
$COMPOSE_CMD exec wordpress chmod -R 775 /var/www/html/wp-content

# Wait for WordPress to be ready
echo "Waiting for WordPress to be ready..."
MAX_WAIT=300
WAIT_TIME=0
while [ $WAIT_TIME -lt $MAX_WAIT ]; do
    if curl -f http://localhost:8000/wp-admin/install.php > /dev/null 2>&1; then
        echo "WordPress is ready!"
        break
    fi
    echo "Waiting... ($((WAIT_TIME/10)) attempts)"
    sleep 10
    WAIT_TIME=$((WAIT_TIME + 10))
done

# Install WP-CLI
echo "Installing WP-CLI..."
$COMPOSE_CMD exec wordpress curl -o /usr/local/bin/wp https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar
$COMPOSE_CMD exec wordpress chmod +x /usr/local/bin/wp

echo "Installing WordPress..."
$COMPOSE_CMD exec wordpress wp core install \
    --url=http://localhost:8000 \
    --title="Photo Blog" \
    --admin_user=admin \
    --admin_password=password \
    --admin_email=admin@example.com \
    --allow-root

# Install required plugins
#$COMPOSE_CMD exec wordpress wp plugin install wp-stateless --activate --allow-root
$COMPOSE_CMD exec wordpress wp plugin install media-cloud-sync --activate --allow-root
#$COMPOSE_CMD exec wordpress wp plugin install elementor --activate
$COMPOSE_CMD exec wordpress wp plugin install all-in-one-wp-migration --activate --allow-root

# Install required themes
$COMPOSE_CMD exec wordpress wp theme install cubic --activate --allow-root

# Configure WP-Stateless for S3
$COMPOSE_CMD exec wordpress wp option update sm '{
  "mode": "cdn",
  "body": {
    "mode": "cdn",
    "bucket": "1781d75f2d53-prestigious-tamsin",
    "key": "NSY29D4TL3LKSXCB2EA2",
    "secret": "FVLenhe2Y0b4KQk31MJ6vca58fvlZ51jBlX34uUJ",
    "region": "ru1",
    "endpoint": "https://s3.ru1.storage.beget.cloud",
    "use_ssl": "true",
    "bucket_verified": "true"
  }
}' --format=json  --allow-root

# Set permalinks
$COMPOSE_CMD exec wordpress wp rewrite structure '/%postname%/' --allow-root
$COMPOSE_CMD exec wordpress wp rewrite flush --allow-root

echo "Setup complete! WordPress is running on http://localhost:8000"