#!/bin/sh
set -eu

read_secret() {
	secret_file="$1"
	if [ ! -f "$secret_file" ]; then
		echo "Secret file not found: $secret_file" >&2
		exit 1
	fi
	tr -d '\r\n' < "$secret_file"
}

required_vars="WORDPRESS_DB_HOST WORDPRESS_DB_NAME WORDPRESS_DB_USER WORDPRESS_DB_PASSWORD_FILE WP_DOMAIN WP_TITLE WP_ADMIN_USER WP_ADMIN_EMAIL WP_USER WP_USER_EMAIL WP_ADMIN_PASSWORD_FILE WP_USER_PASSWORD_FILE"
for var in $required_vars; do
	eval "value=\${$var:-}"
	if [ -z "$value" ]; then
		echo "$var must be set" >&2
		exit 1
	fi
done

DB_PASSWORD="$(read_secret "$WORDPRESS_DB_PASSWORD_FILE")"
WP_ADMIN_PASSWORD="$(read_secret "$WP_ADMIN_PASSWORD_FILE")"
WP_USER_PASSWORD="$(read_secret "$WP_USER_PASSWORD_FILE")"

DB_HOST="$WORDPRESS_DB_HOST"
DB_PORT="3306"
if printf "%s" "$WORDPRESS_DB_HOST" | grep -q ':'; then
	DB_HOST="${WORDPRESS_DB_HOST%%:*}"
	DB_PORT="${WORDPRESS_DB_HOST##*:}"
fi

for _ in $(seq 1 60); do
	if mariadb-admin ping -h "$DB_HOST" -P "$DB_PORT" -u"$WORDPRESS_DB_USER" -p"$DB_PASSWORD" --silent >/dev/null 2>&1; then
		break
	fi
	sleep 1
done

cd /var/www/html

if [ ! -f wp-config.php ]; then
	wp config create \
		--allow-root \
		--dbname="$WORDPRESS_DB_NAME" \
		--dbuser="$WORDPRESS_DB_USER" \
		--dbpass="$DB_PASSWORD" \
		--dbhost="$WORDPRESS_DB_HOST"
fi

if ! wp core is-installed --allow-root >/dev/null 2>&1; then
	wp core install \
		--allow-root \
		--url="$WP_DOMAIN" \
		--title="$WP_TITLE" \
		--admin_user="$WP_ADMIN_USER" \
		--admin_password="$WP_ADMIN_PASSWORD" \
		--admin_email="$WP_ADMIN_EMAIL" \
		--skip-email
fi

if ! wp user get "$WP_USER" --allow-root >/dev/null 2>&1; then
	wp user create "$WP_USER" "$WP_USER_EMAIL" \
		--allow-root \
		--user_pass="$WP_USER_PASSWORD" \
		--role=author
fi

exec php-fpm8.2 -F
