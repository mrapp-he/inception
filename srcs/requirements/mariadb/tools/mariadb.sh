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

if [ -z "${MYSQL_DATABASE:-}" ] || [ -z "${MYSQL_USER:-}" ]; then
	echo "MYSQL_DATABASE and MYSQL_USER must be set" >&2
	exit 1
fi

if [ -z "${MYSQL_PASSWORD_FILE:-}" ] || [ -z "${MYSQL_ROOT_PASSWORD_FILE:-}" ]; then
	echo "MYSQL_PASSWORD_FILE and MYSQL_ROOT_PASSWORD_FILE must be set" >&2
	exit 1
fi

case "${MYSQL_DATABASE}${MYSQL_USER}" in
	*[!A-Za-z0-9_]*)
		echo "MYSQL_DATABASE and MYSQL_USER may contain only letters, numbers, and underscores" >&2
		exit 1
		;;
esac

DB_PASSWORD="$(read_secret "$MYSQL_PASSWORD_FILE")"
ROOT_PASSWORD="$(read_secret "$MYSQL_ROOT_PASSWORD_FILE")"
if [ -z "$DB_PASSWORD" ] || [ -z "$ROOT_PASSWORD" ]; then
	echo "Database passwords must not be empty" >&2
	exit 1
fi

sql_escape() {
	printf '%s' "$1" | sed "s/\\\\/\\\\\\\\/g; s/'/''/g"
}

DB_PASSWORD_SQL="$(sql_escape "$DB_PASSWORD")"
ROOT_PASSWORD_SQL="$(sql_escape "$ROOT_PASSWORD")"

mkdir -p /run/mysqld
chown -R mysql:mysql /run/mysqld /var/lib/mysql

if [ ! -d /var/lib/mysql/mysql ]; then
	mariadb-install-db --user=mysql --datadir=/var/lib/mysql >/dev/null
fi

INIT_FILE=/run/mysqld/init.sql
cat > "$INIT_FILE" <<-SQL
	ALTER USER 'root'@'localhost' IDENTIFIED BY '${ROOT_PASSWORD_SQL}';
	CREATE DATABASE IF NOT EXISTS \`${MYSQL_DATABASE}\`;
	CREATE USER IF NOT EXISTS '${MYSQL_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD_SQL}';
	ALTER USER '${MYSQL_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD_SQL}';
	GRANT ALL PRIVILEGES ON \`${MYSQL_DATABASE}\`.* TO '${MYSQL_USER}'@'%';
	FLUSH PRIVILEGES;
SQL
chown mysql:mysql "$INIT_FILE"
chmod 600 "$INIT_FILE"

exec mysqld --user=mysql --console --init-file="$INIT_FILE"
