# **************************************************************************** #
#                                                                              #
#                                                         :::      ::::::::    #
#    Makefile                                           :+:      :+:    :+:    #
#                                                     +:+ +:+         +:+      #
#    By: mrapp-he <mrapp-he@student.42lisboa.com>   +#+  +:+       +#+         #
#                                                 +#+#+#+#+#+   +#+            #
#    Created: 2026/11/28 20:36:24 by mrapp-he          #+#    #+#              #
#    Updated: 2026/12/03 20:45:21 by mrapp-he         ###   ########.fr        #
#                                                                              #
# **************************************************************************** #

COMPOSE = docker compose -f srcs/docker-compose.yml --env-file srcs/.env
LOGIN ?= mrapp-he
export LOGIN
DATA_PATH = /home/$(LOGIN)/data

all:
	@mkdir -p $(DATA_PATH)/mariadb $(DATA_PATH)/wordpress
	$(COMPOSE) up -d --build

up: all

down:
	$(COMPOSE) down

clean: down
	$(COMPOSE) down --rmi all --volumes --remove-orphans

fclean: clean
	@sudo rm -rf $(DATA_PATH)

re: fclean all

.PHONY: all up down clean fclean re