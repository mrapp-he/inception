# User Documentation

## Services

The project provides three containers:

- **NGINX:** HTTPS entry point on port 443 with TLSv1.2 or TLSv1.3.
- **WordPress:** Website and administration application using PHP-FPM.
- **MariaDB:** WordPress database service.

## Start and Stop

From the repository root:

```bash
make LOGIN=<42-login>
make down
```

Use `make re` to rebuild and restart the project after changing configuration or source files.

## Access

Open:

```text
https://<42-login>.42.fr
```

The domain must resolve to the IP address of the virtual machine. The TLS certificate is self-signed, so the browser may require a local security warning to be accepted.

The WordPress administration panel is available at:

```text
https://<42-login>.42.fr/wp-admin
```

## Credentials

The website administrator and database credentials are read from files in `secrets/`:

- `db_password.txt`: WordPress database user password.
- `db_root_password.txt`: MariaDB root password.
- `wp_admin_password.txt`: WordPress administrator password.
- `wp_user_password.txt`: additional WordPress user password.

Non-sensitive usernames and domain settings are defined in `srcs/.env`. Credentials must not be added to Git or Dockerfiles.

## Status and Troubleshooting

Check container status:

```bash
docker compose -f srcs/docker-compose.yml ps
```

Inspect service logs:

```bash
docker compose -f srcs/docker-compose.yml logs nginx
docker compose -f srcs/docker-compose.yml logs wordpress
docker compose -f srcs/docker-compose.yml logs mariadb
```

If WordPress is unavailable, verify that MariaDB is healthy, port 443 is listening, and the domain points to the virtual machine.