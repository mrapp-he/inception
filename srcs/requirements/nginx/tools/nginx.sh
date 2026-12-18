#!/bin/sh
set -eu

DOMAIN="${DOMAIN_NAME:-${WP_DOMAIN:-localhost}}"
DOMAIN="${DOMAIN#https://}"
DOMAIN="${DOMAIN#http://}"

sed "s|__DOMAIN_NAME__|${DOMAIN}|g" \
	/etc/nginx/conf.d/default.conf.template > /etc/nginx/conf.d/default.conf

if [ ! -f /etc/nginx/ssl/inception.crt ] || [ ! -f /etc/nginx/ssl/inception.key ]; then
	openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
		-keyout /etc/nginx/ssl/inception.key \
		-out /etc/nginx/ssl/inception.crt \
		-subj "/C=PT/ST=Lisbon/L=Lisbon/O=42/OU=Inception/CN=${DOMAIN}"
fi

exec nginx -g "daemon off;"
