# Developer Documentation

## Prerequisites

Install Docker Engine, Docker Compose, GNU Make, and OpenSSL on a Linux virtual machine. No configuration file has to be prepared by hand: the Makefile uses `id -un` as the 42 login and generates the rest. `sudo` is needed only for `fclean`, because the containers write files as `www-data` and `mysql`.

## Configuration

Repository structure:

- `Makefile`: generates `srcs/.env` and the secrets, then invokes Docker Compose.
- `srcs/docker-compose.yml`: declares services, networks, volumes, and secrets.
- `srcs/.env`: generated non-sensitive environment variables (gitignored).
- `secrets/`: generated password files (gitignored).
- `srcs/requirements/{mariadb,nginx,wordpress}/`: contains each Dockerfile, configuration file, and startup script.

`LOGIN` is set to `$(shell id -un)` and exported, so Make and Docker Compose use the same value. The Makefile checks that `/home/$(LOGIN)` exists and is writable before generating configuration. From that login it writes:

| Variable | Value |
| --- | --- |
| `LOGIN` | `id -un` |
| `DOMAIN_NAME` | `<login>.42.fr` |
| `WP_DOMAIN` | `https://<login>.42.fr` |
| `WP_TITLE` | `Inception` |
| `MYSQL_DB_NAME` | `inception_wordpress` |
| `MYSQL_DB_USER` | `wordpress` |
| `WP_ADMIN_USER` | `siteowner` |
| `WP_ADMIN_EMAIL` | `siteowner@<login>.42.fr` |
| `WP_USER` | `editor` |
| `WP_USER_EMAIL` | `editor@<login>.42.fr` |

`secrets/` is created with mode `700` and each password file with mode `600`:

- `secrets/db_password.txt`
- `secrets/db_root_password.txt`
- `secrets/wp_admin_password.txt`
- `secrets/wp_user_password.txt`

The `env` target uses an explicit `if [ ! -s ... ]` for each file: a missing or empty file is generated with `openssl rand -hex 16`, and an existing non-empty file is never overwritten. `srcs/.env` is written with mode `600`. Delete `srcs/.env` and run `make` again to regenerate it.

## Build and Launch

From the repository root:

```bash
make
```

`env` generates the secrets and `srcs/.env`. The `build` and `up` targets create `/home/<login>/data/mariadb` and `/home/<login>/data/wordpress` with `mkdir -p`. `build` creates the three images, `run` builds then starts the containers, and `up` starts containers from images already present. The Compose command used by the Makefile is:

```bash
docker compose -f srcs/docker-compose.yml up -d --remove-orphans mariadb wordpress nginx
```

Compose reads `srcs/.env` automatically because the project directory is the compose file's directory; no `--env-file` flag is needed. Cleanup targets work even when `srcs/.env` is missing (Compose only warns about unset variables).

## Container Management

```bash
make start
make stop
make down
make clean
make fclean
make re
make logs
make ps
make xmariadb
make xwp
make check
make help
docker volume ls
```

`make check` verifies `srcs/.env`, the four secret files, Docker availability, and a non-empty login. It warns if the `.env` login differs from the Unix login. `make clean` removes containers, images, volumes, and orphan containers, scoped to this project. `make fclean` additionally deletes `/home/<login>/data` with `sudo`, then removes `secrets/` and `srcs/.env`; it is a full reset and asks for a password. `make re` runs `fclean`, then regenerates everything and rebuilds.

## Data Persistence

MariaDB data is stored in `mariadb_data` and mapped to `/home/<login>/data/mariadb` on the host. WordPress files are stored in `wordpress_data` and mapped to `/home/<login>/data/wordpress`. These host paths survive container removal; only `make fclean` deletes them.

The containers communicate through the `inception` Docker bridge network. MariaDB listens on `3306`, WordPress PHP-FPM listens on `9000`, and NGINX publishes only port `443`.

## NGINX Configuration

`srcs/requirements/nginx/conf/nginx.conf` is a template containing `server_name __DOMAIN_NAME__;`. The Dockerfile copies it to `/etc/nginx/conf.d/default.conf.template`, and `tools/nginx.sh` substitutes `DOMAIN_NAME` from `srcs/.env` into `/etc/nginx/conf.d/default.conf` before starting NGINX. The same domain is used for the self-signed certificate subject.
