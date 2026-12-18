# User Documentation

## Services

The project provides three containers:

- **NGINX:** HTTPS entry point on port 443 with TLSv1.2 or TLSv1.3. It is the only service exposed to the host.
- **WordPress:** Website and administration application using PHP-FPM; it is not reachable directly from the host.
- **MariaDB:** WordPress database service, reachable only through the private Docker network.

## Start and Stop

From the repository root:

```bash
make
make stop
make start
make down
```

`make` uses your Unix account name as the 42 login. On the first run it generates `srcs/.env` and the password files in `secrets/`, then builds and starts the containers. Later runs reuse those files and never overwrite your passwords. To regenerate `srcs/.env`, run `rm srcs/.env && make`.

Use `make re` after changing configuration or source files, `make build` to only rebuild images, and `make run` to rebuild and restart. `make help` lists every target. `make fclean` deletes the data directory, `secrets/`, and `srcs/.env`; it needs `sudo` because the containers created some of those files as `www-data` and `mysql`.

## Access

Open:

```text
https://<login>.42.fr
```

The domain must resolve to the IP address of the virtual machine. The TLS certificate is self-signed, so the browser may require a local security warning to be accepted.

The WordPress administration panel is available at:

```text
https://<login>.42.fr/wp-admin
```

## Credentials

The website administrator and database credentials are generated automatically the first time you run `make`:

- `secrets/db_password.txt`: WordPress database user password.
- `secrets/db_root_password.txt`: MariaDB root password.
- `secrets/wp_admin_password.txt`: WordPress administrator password.
- `secrets/wp_user_password.txt`: additional WordPress user password.

Usernames are stored in `srcs/.env`: `siteowner` for the administrator and `editor` for the additional user. The corresponding emails are `siteowner@<login>.42.fr` and `editor@<login>.42.fr`.

To read a password, use for example:

```bash
cat secrets/wp_admin_password.txt
```

To regenerate a single password, delete its file and run `make` again. Missing or empty files are recreated; existing files are kept. Use `make fclean` only when you want to erase everything, including all passwords and the site data.

The files are private (`600`) and never committed. Do not add credentials to Git or Dockerfiles.

## Status and Troubleshooting

Check container status:

```bash
make ps
```

Inspect service logs:

```bash
make logs
```

Check that the generated files are present:

```bash
make check
```

If WordPress is unavailable, verify that MariaDB is healthy, port 443 is listening, and the domain points to the virtual machine. You can open a shell inside a container with `make xmariadb` or `make xwp`.
