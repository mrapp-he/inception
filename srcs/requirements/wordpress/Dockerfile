FROM debian:bookworm

RUN apt-get update \
	&& apt-get install -y --no-install-recommends \
		ca-certificates \
		curl \
		mariadb-client \
		php-cli \
		php-fpm \
		php-mysql \
	&& rm -rf /var/lib/apt/lists/*

RUN mkdir -p /run/php /var/www/html

RUN curl -fsSL https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar -o /usr/local/bin/wp \
	&& chmod +x /usr/local/bin/wp

RUN curl -fsSL https://wordpress.org/wordpress-6.7.2.tar.gz | tar -xz -C /tmp \
	&& cp -a /tmp/wordpress/. /var/www/html/ \
	&& rm -rf /tmp/wordpress

COPY conf/wordpress.conf /etc/php/8.2/fpm/pool.d/www.conf
COPY tools/wordpress.sh /usr/local/bin/wordpress.sh

RUN chown -R www-data:www-data /var/www/html \
	&& chmod +x /usr/local/bin/wordpress.sh

EXPOSE 9000

CMD ["wordpress.sh"]
