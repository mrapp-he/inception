# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    Makefile                                           :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: mrapp-he <mrapp-he@student.42lisboa.com>   +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2026/11/28 20:36:24 by mrapp-he          #+#    #+#              #
#    Updated: 2026/12/18 00:10:00 by mrapp-he         ###   ########.fr        #
#                                                                              #

COMPOSE   := docker compose -f srcs/docker-compose.yml
ENV_FILE  := srcs/.env
LOGIN     := $(shell id -un)
export LOGIN
DATA_PATH := /home/$(LOGIN)/data
SECRETS   := db_password db_root_password wp_admin_password wp_user_password

all: env run

env:
	@[ -d "/home/$(LOGIN)" ] && [ -w "/home/$(LOGIN)" ] || \
		{ echo "no writable /home/$(LOGIN) - use your real 42 login" >&2; exit 1; }
	@mkdir -p secrets && chmod 700 secrets
	@for s in $(SECRETS); do \
		if [ ! -s secrets/$$s.txt ]; then \
			umask 077; \
			openssl rand -hex 16 > secrets/$$s.txt; \
		fi; \
		chmod 600 secrets/$$s.txt; \
	done
	@if [ ! -f $(ENV_FILE) ]; then \
		domain="$(LOGIN).42.fr"; \
		( umask 077; printf '%s\n' \
			"LOGIN=$(LOGIN)" \
			"DOMAIN_NAME=$$domain" \
			"WP_DOMAIN=https://$$domain" \
			"WP_TITLE=Inception" \
			"MYSQL_DB_NAME=inception_wordpress" \
			"MYSQL_DB_USER=wordpress" \
			"WP_ADMIN_USER=siteowner" \
			"WP_ADMIN_EMAIL=siteowner@$$domain" \
			"WP_USER=editor" \
			"WP_USER_EMAIL=editor@$$domain" > $(ENV_FILE) ); \
		chmod 600 $(ENV_FILE); \
	fi

check:
	@test -n "$(strip $(LOGIN))" || { echo "LOGIN is empty" >&2; exit 1; }
	@test -f $(ENV_FILE) || { echo "missing $(ENV_FILE) - run 'make env'" >&2; exit 1; }
	@for s in $(SECRETS); do \
		test -s secrets/$$s.txt || { echo "missing/empty secrets/$$s.txt" >&2; exit 1; }; \
	done
	@command -v docker >/dev/null || { echo "docker is required" >&2; exit 1; }
	@grep -q '^LOGIN=$(LOGIN)$$' $(ENV_FILE) || \
		echo "warning: .env LOGIN differs from $(LOGIN)" >&2

build: check
	mkdir -p "$(DATA_PATH)/mariadb" "$(DATA_PATH)/wordpress"
	$(COMPOSE) build mariadb wordpress nginx

run: build
	$(COMPOSE) up -d --remove-orphans mariadb wordpress nginx

up: check
	mkdir -p "$(DATA_PATH)/mariadb" "$(DATA_PATH)/wordpress"
	$(COMPOSE) up -d --remove-orphans mariadb wordpress nginx

start:
	$(COMPOSE) start

stop:
	$(COMPOSE) stop

down:
	$(COMPOSE) down --remove-orphans

clean:
	$(COMPOSE) down --rmi all --volumes --remove-orphans

fclean: clean
	@test -n "$(strip $(LOGIN))" || { echo "LOGIN is empty" >&2; exit 1; }
	@case "$(LOGIN)" in *[!A-Za-z0-9_-]*) echo "invalid LOGIN" >&2; exit 1;; esac
	@if [ -d "$(DATA_PATH)" ]; then \
		sudo rm -rf -- "$(DATA_PATH)"; \
	fi
	@if [ -d secrets ]; then \
		rm -rf -- secrets; \
	fi
	@if [ -f $(ENV_FILE) ]; then \
		rm -f -- $(ENV_FILE); \
	fi

re: fclean
	$(MAKE) all

logs:
	$(COMPOSE) logs -f

ps:
	$(COMPOSE) ps

xmariadb:
	docker exec -it mariadb sh

xwp:
	docker exec -it wordpress sh

help:
	@printf '\nInception - available targets\n\n'
	@printf '  Setup (runs once per VM)\n'
	@printf '    env          Create secrets/ (700) and srcs/.env (600) from your Unix login\n'
	@printf '\n  Build and run\n'
	@printf '    build        Build the three images only; no containers are started\n'
	@printf '    up           Create/start containers from existing images\n'
	@printf '    run          Build images, then create/start containers (used by make)\n'
	@printf '\n  Container lifecycle\n'
	@printf '    start        Start stopped containers without recreating them\n'
	@printf '    stop         Stop containers without removing them\n'
	@printf '    down         Remove containers + network; keep images and data\n'
	@printf '\n  Cleanup\n'
	@printf '    clean        down + purge this project images and volumes\n'
	@printf '    fclean       clean + delete /home/<login>/data, secrets/ and srcs/.env (sudo)\n'
	@printf '    re           fclean, then full rebuild and run\n'
	@printf '\n  Inspect\n'
	@printf '    check        Verify .env, secrets, docker and login consistency\n'
	@printf '    logs         Follow logs of all three services\n'
	@printf '    ps           Show container status\n'
	@printf '    xmariadb     Interactive sh inside mariadb\n'
	@printf '    xwp          Interactive sh inside wordpress\n'
	@printf '\n  Login: %s | Data: %s | Domain: %s.42.fr\n' '$(LOGIN)' '$(DATA_PATH)' '$(LOGIN)'
	@printf '  To regenerate srcs/.env: rm srcs/.env && make\n'

.NOTPARALLEL:

.PHONY: all env check build run up start stop down clean fclean re logs ps xmariadb xwp help
