*This project has been created as part of the 42 curriculum by mrapp-he.*

# Description

This project builds a small WordPress infrastructure with Docker Compose. Its goal is to deploy a complete website in three separate containers: NGINX as the only public HTTPS entry point, WordPress with PHP-FPM as the application, and MariaDB as the database. NGINX terminates TLS on port 443 and forwards PHP requests to WordPress; the database is reachable only from inside the private Docker network.

Non-sensitive settings live in a generated `srcs/.env`, while database and WordPress passwords are stored as Docker secrets in `secrets/`. Persistent data is placed under `/home/<login>/data` on the host through Docker volumes.

## Sources included in the project

- `Makefile`: automates setup, secret generation, build, launch, and cleanup.
- `srcs/docker-compose.yml`: defines the three services, the `inception` network, the named volumes, and the Docker secrets.
- `srcs/requirements/mariadb/`: MariaDB image with its configuration and startup script.
- `srcs/requirements/wordpress/`: WordPress + PHP-FPM image with its configuration and setup script.
- `srcs/requirements/nginx/`: NGINX image with its TLS configuration and startup script.
- `srcs/.env` and `secrets/`: generated locally on first run and ignored by Git.

## Main design choices

- Only NGINX publishes a port; MariaDB and PHP-FPM stay inside the private network.
- Passwords never appear in `.env`, Dockerfiles, or Git: they are read from secret files at container startup.
- Each service has its own image and startup script, built from its own directory.
- NGINX renders its `server_name` from `DOMAIN_NAME` when the container starts, so the same image works for any login.
- Data survives container recreation because it is stored in named volumes with fixed host paths.

## Docker overview

- **Virtual Machines vs Docker:** A virtual machine boots a whole guest operating system with its own kernel and consumes a large amount of memory and disk. A Docker container shares the host kernel and isolates only the process and its filesystem, so it starts in seconds and is much lighter. This project uses containers because the three services need isolation but not three separate operating systems.
- **Secrets vs Environment Variables:** Environment variables are convenient for non-sensitive values such as the domain or the database name, but they can be inspected with `docker inspect` and are often copied into logs. Docker secrets mount passwords as files under `/run/secrets/`, which limits exposure. Here `.env` holds only public settings; the four passwords are secret files.
- **Docker Network vs Host Network:** With host networking, containers share the host's network stack and port conflicts are possible. A user-defined bridge network gives containers a private DNS name (for example `mariadb`) and keeps unused services unreachable from outside. This project uses the `inception` bridge network; only NGINX maps port 443 to the host.
- **Docker Volumes vs Bind Mounts:** A bind mount maps an arbitrary host path straight into a container, which couples the container to the host layout. A Docker-managed named volume is handled by Docker and is easier to back up and reuse. This project uses named volumes configured with `type: none`, `o: bind`, and a `device` path under `/home/<login>/data`, combining predictable host storage with Compose-managed volumes.

# Instructions

Requirements:

- Linux virtual machine
- Docker Engine and Docker Compose
- GNU Make
- OpenSSL

Build and start the project from the repository root:

```bash
make
```

`make` uses your Unix account name (`id -un`) as the 42 login. On the first run it creates:

- `srcs/.env` with non-sensitive values derived from that login (`<login>.42.fr`)
- `secrets/` with four randomly generated password files

Neither `srcs/.env` nor `secrets/` is committed to Git. Existing secret files are never regenerated. To recreate `srcs/.env`, remove it and run `make` again.

Useful commands:

```bash
make            # set up (once), build and start the mandatory services
make build      # build the three images only
make up         # start containers from existing images
make run        # rebuild images and restart containers
make start      # start stopped containers
make stop       # stop containers
make down       # remove containers and networks
make clean      # also purge this project images and volumes
make fclean     # also delete /home/<login>/data, secrets/ and srcs/.env (asks for sudo)
make re         # fclean, rebuild and run
make logs       # follow service logs
make ps         # show container status
make help       # list all targets
```

Access the site at `https://<login>.42.fr` once the domain resolves to the virtual machine's IP address. The WordPress administration panel is at `https://<login>.42.fr/wp-admin`. NGINX renders its `server_name` from `DOMAIN_NAME` in `srcs/.env` when the container starts.

# Resources

- Docker documentation: <https://docs.docker.com/>
- Docker Compose documentation: <https://docs.docker.com/compose/>
- NGINX documentation: <https://nginx.org/en/docs/>
- MariaDB documentation: <https://mariadb.com/kb/en/documentation/>
- WordPress documentation: <https://wordpress.org/documentation/>
- WP-CLI documentation: <https://wp-cli.org/>

AI was used to draft the `Makefile` (setup targets, secret generation, cleanup guards), the NGINX runtime templating in `srcs/requirements/nginx/Dockerfile` and `srcs/requirements/nginx/tools/nginx.sh`, and the structure and wording of this README and the `USER_DOC.md` / `DEV_DOC.md` files. All generated configuration was reviewed and adapted manually for this project.
