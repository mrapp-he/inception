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

DB_PASSWORD="$(read_secret "$MYSQL_PASSWORD_FILE")"
ROOT_PASSWORD="$(read_secret "$MYSQL_ROOT_PASSWORD_FILE")"

mkdir -p /run/mysqld
chown -R mysql:mysql /run/mysqld /var/lib/mysql

if [ ! -d /var/lib/mysql/mysql ]; then
	mariadb-install-db --user=mysql --datadir=/var/lib/mysql >/dev/null

	mysqld --user=mysql --skip-networking --socket=/run/mysqld/mysqld.sock &

	for _ in $(seq 1 30); do
		if mariadb-admin --socket=/run/mysqld/mysqld.sock ping --silent >/dev/null 2>&1; then
			break
		fi
		sleep 1
	done

	mariadb --protocol=socket -uroot <<-SQL
		ALTER USER 'root'@'localhost' IDENTIFIED BY '${ROOT_PASSWORD}';
		CREATE DATABASE IF NOT EXISTS \`${MYSQL_DATABASE}\`;
		CREATE USER IF NOT EXISTS '${MYSQL_USER}'@'%' IDENTIFIED BY '${DB_PASSWORD}';
		GRANT ALL PRIVILEGES ON \`${MYSQL_DATABASE}\`.* TO '${MYSQL_USER}'@'%';
		FLUSH PRIVILEGES;
	SQL

	mariadb-admin --protocol=socket -uroot -p"${ROOT_PASSWORD}" shutdown
fi

exec mysqld --user=mysql --console
