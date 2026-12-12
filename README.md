*This project has been created as part of the 42 curriculum by mrapp-he.*

# Description

This project deploys a small WordPress infrastructure using Docker Compose. It contains dedicated containers for NGINX, WordPress with PHP-FPM, and MariaDB. NGINX is the only public entry point and serves the site over TLS on port 443.

The project stores MariaDB data and WordPress files in Docker named volumes mounted below `/home/mrapp-he/data` on the host. Docker secrets are used for database and WordPress passwords.

## Docker overview

- **Virtual Machines vs Docker:** Virtual machines include a complete operating system, while Docker containers share the host kernel and isolate applications more lightly.
- **Secrets vs Environment Variables:** Environment variables configure non-sensitive settings. Secrets store passwords in files that Docker mounts into containers.
- **Docker Network vs Host Network:** The `inception` bridge network lets containers communicate privately. Host networking is not used.
- **Docker Volumes vs Bind Mounts:** Docker named volumes manage persistent storage. This project configures them with local bind-style storage locations under `/home/mrapp-he/data`, while keeping the volumes themselves Docker-managed.

# Instructions

Requirements:

- Linux virtual machine
- Docker Engine
- Docker Compose
- GNU Make

Before starting:

1. Replace `USERNAME` in `srcs/.env` and the NGINX server name with the 42 login.
2. Replace placeholder passwords in `secrets/db_password.txt`, `secrets/db_root_password.txt`, `secrets/wp_admin_password.txt`, and `secrets/wp_user_password.txt`.

Build and start the project:

```bash
make
```

Stop, remove containers, or reset data:

```bash
make down
make clean
make fclean
make re
```

Access the site at `https://USERNAME.42.fr` once the domain resolves to the virtual machine's IP address.

# Resources

- Docker documentation: <https://docs.docker.com/>
- Docker Compose documentation: <https://docs.docker.com/compose/>
- NGINX documentation: <https://nginx.org/en/docs/>
- MariaDB documentation: <https://mariadb.com/kb/en/documentation/>
- WordPress documentation: <https://wordpress.org/documentation/>
- WP-CLI documentation: <https://wp-cli.org/>

AI was used to reduce repetitive configuration work, suggest initial Docker and shell templates, and organize project documentation. All generated configuration was reviewed and adapted for this project.