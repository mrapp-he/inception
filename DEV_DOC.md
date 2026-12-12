# Developer Documentation

## Prerequisites

Install Docker Engine, Docker Compose, GNU Make, and OpenSSL on a Linux virtual machine. Configure the 42 login and domain in `srcs/.env` and `srcs/requirements/nginx/conf/nginx.conf`.

## Configuration

Repository structure:

- `Makefile`: builds directories and invokes Docker Compose.
- `srcs/docker-compose.yml`: declares services, networks, volumes, and secrets.
- `srcs/.env`: stores non-sensitive environment variables.
- `secrets/`: stores database and WordPress passwords.
- `srcs/requirements/{mariadb,nginx,wordpress}/`: contains each Dockerfile and configuration.

Secrets expected by the Compose file:

- `secrets/db_password.txt`
- `secrets/db_root_password.txt`
- `secrets/wp_admin_password.txt`
- `secrets/wp_user_password.txt`

Passwords must be stored as plain text secret files without extra formatting or secrets committed to Git.

## Build and Launch

From the repository root:

```bash
make LOGIN=<42-login>
```

This creates the host data directories and builds and starts the containers.

The Compose command is:

```bash
docker compose -f srcs/docker-compose.yml --env-file srcs/.env up -d --build
```

## Container Management

```bash
make down
make clean
make fclean
make re
docker compose -f srcs/docker-compose.yml ps
docker compose -f srcs/docker-compose.yml logs
```

`make clean` removes containers, images, volumes, and orphan containers. `make fclean` additionally removes host data under `/home/<login>/data`. `make re` recreates the complete project.

## Data Persistence

MariaDB data is stored in `mariadb_data` and mapped to `/home/<login>/data/mariadb` on the host. WordPress files are stored in `wordpress_data` and mapped to `/home/<login>/data/wordpress`.

The containers communicate through the `inception` Docker bridge network. MariaDB listens on `3306`, WordPress PHP-FPM listens on `9000`, and NGINX publishes only port `443`.