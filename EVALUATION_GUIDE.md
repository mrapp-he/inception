# Guia de preparação para a avaliação

Este guia acompanha a lista de verificação da avaliação e descreve a configuração
atual do projeto. Use-o para preparar o clone, demonstrar os requisitos e explicar
o que cada serviço e script faz. O objetivo da defesa é demonstrar que compreende
e consegue modificar o projeto, não apenas executar comandos.

## 1. Preparação do clone

Clone o repositório na máquina de avaliação e trabalhe a partir da raiz:

```bash
git clone <URL-do-repositorio>
cd inception
```

O ficheiro `srcs/.env` e os ficheiros em `secrets/` são ignorados pelo Git para
não publicar credenciais. Por isso, crie-os localmente antes de executar `make`.
Adapte `mrapp-he` se o login da máquina de avaliação for diferente.

```bash
mkdir -p secrets
cat > srcs/.env <<'EOF'
DOMAIN_NAME=mrapp-he.42.fr
LOGIN=mrapp-he
WP_DOMAIN=https://mrapp-he.42.fr
WP_TITLE=Inception
MYSQL_DATABASE=wordpress
MYSQL_USER=wordpress
WP_ADMIN_USER=siteowner
WP_ADMIN_EMAIL=siteowner@mrapp-he.42.fr
WP_USER=editor
WP_USER_EMAIL=editor@mrapp-he.42.fr
EOF

printf '%s' 'dbpassword' > secrets/db_password.txt
printf '%s' 'rootpassword' > secrets/db_root_password.txt
printf '%s' 'adminpassword' > secrets/wp_admin_password.txt
printf '%s' 'userpassword' > secrets/wp_user_password.txt
chmod 600 secrets/*.txt
```

Estas palavras-passe são simples e destinam-se apenas à avaliação. Não as
reutilize noutros serviços nem adicione `.env` ou `secrets/` ao Git. Se mudar o
login, atualize também o domínio e o `server_name` em
`srcs/requirements/nginx/conf/nginx.conf`. O Makefile aceita, por exemplo,
`make LOGIN=outro-login`, mas isso só muda o caminho dos dados no host; não
atualiza o domínio.

Confirme que os ficheiros locais estão ignorados:

```bash
git check-ignore -v srcs/.env secrets/db_password.txt
git status --short
```

O domínio `mrapp-he.42.fr` tem de resolver para o IP da VM. Confirme com
`getent hosts mrapp-he.42.fr`; se for necessário, configure a resolução local
em `/etc/hosts` com o IP atual da VM, não com um IP copiado de outra máquina.

## 2. Iniciar e verificar

Valide a configuração e inicie os serviços:

```bash
docker compose -f srcs/docker-compose.yml --env-file srcs/.env config
make
docker compose -f srcs/docker-compose.yml --env-file srcs/.env ps
```

O resultado esperado é ter `mariadb` saudável e `wordpress` e `nginx` em
execução. Para investigar problemas:

```bash
docker compose -f srcs/docker-compose.yml --env-file srcs/.env logs mariadb
docker compose -f srcs/docker-compose.yml --env-file srcs/.env logs wordpress
docker compose -f srcs/docker-compose.yml --env-file srcs/.env logs nginx
```

Verifique a rede e os volumes:

```bash
docker network ls
docker volume ls
docker volume inspect srcs_mariadb_data
docker volume inspect srcs_wordpress_data
```

No resultado de `docker volume inspect`, mostre `Options.device`, que aponta
para `/home/mrapp-he/data/mariadb` e `/home/mrapp-he/data/wordpress`. Os nomes
podem ter outro prefixo se o nome do projeto Compose for diferente.

## 3. Demonstrar o site, TLS e utilizadores

- Abra `https://mrapp-he.42.fr` e depois `https://mrapp-he.42.fr/wp-admin`.
- Aceite o aviso do certificado autoassinado, se o navegador o apresentar.
- Confirme que a página WordPress está instalada, não no ecrã de instalação.
- Demonstre o início de sessão, uma alteração numa página e, se pedido, um
  comentário feito pelo utilizador normal.

Contas locais atuais:

| Utilizador | Palavra-passe | Utilização |
| --- | --- | --- |
| `siteowner` | `adminpassword` | Administrador WordPress |
| `editor` | `userpassword` | Utilizador WordPress com função author |
| `wordpress` | `dbpassword` | Utilizador da base de dados |
| `root` | `rootpassword` | Administrador MariaDB |

O nome `siteowner` não contém `admin`, como exigido. Os valores também estão
nos ficheiros locais ignorados em `secrets/`; nunca os coloques no código ou
num ficheiro versionado.

Confirme que só a porta 443 está publicada:

```bash
docker compose -f srcs/docker-compose.yml --env-file srcs/.env ps
curl -k -I https://mrapp-he.42.fr/
curl -I --max-time 5 http://mrapp-he.42.fr/
openssl s_client -connect mrapp-he.42.fr:443 -tls1_2 -brief </dev/null
openssl s_client -connect mrapp-he.42.fr:443 -tls1_3 -brief </dev/null
```

O HTTPS deve responder com sucesso; a ligação HTTP na porta 80 deve falhar.
NGINX permite apenas TLS 1.2 e TLS 1.3. As portas 3306 e 9000 são internas à
rede Docker e não estão publicadas no host.

## 4. Demonstrar MariaDB e persistência

Ligue-se à base de dados com o utilizador da aplicação:

```bash
docker exec -it mariadb mariadb -uwordpress -p wordpress
```

Introduza `dbpassword` no pedido de palavra-passe e execute:

```sql
SHOW TABLES;
```

Para demonstrar persistência, edite uma página WordPress, pare os serviços sem
remover os dados e volte a iniciá-los:

```bash
make down
make
```

Após reiniciar a VM, execute `make` novamente e confirme que a edição continua
presente. `make down` preserva os dados. `make clean` remove containers, imagens
e objetos de volumes Docker; `make fclean` também apaga `/home/<login>/data`.
Não execute `make fclean` durante o teste de persistência.

O comando global de limpeza usado pelo avaliador remove containers, imagens,
volumes e redes Docker de toda a máquina. Só o execute quando o avaliador pedir
e confirme que não existem outros projetos ou dados Docker a preservar.

## 5. Estrutura e escolhas técnicas

- `Makefile`: cria os diretórios de dados e chama Docker Compose para construir
  e iniciar os serviços. `LOGIN` define `/home/<login>/data`.
- `srcs/docker-compose.yml`: define três serviços, rede bridge, volumes
  nomeados, segredos, reinício automático e dependência de saúde da MariaDB.
- `srcs/requirements/`: mantém Dockerfile, configuração e script próprios para
  cada serviço.
- Volumes nomeados persistem a base de dados e os ficheiros WordPress; as opções
  do driver local encaminham os dados para `/home/<login>/data/`.
- A rede bridge permite que NGINX, WordPress e MariaDB se encontrem pelos nomes
  de serviço (`wordpress` e `mariadb`). Não é usada a rede `host` nem `links`.
- Os Dockerfiles partem de `debian:bookworm` e constroem as imagens do projeto.
  As imagens resultantes chamam-se `nginx:1.0`, `wordpress:1.0` e
  `mariadb:1.0`; não usam a tag `latest`.

Explicações curtas que deve conseguir dar:

- **Docker e Compose:** uma imagem é o modelo; um container é uma instância
  dessa imagem. Compose descreve os serviços, configurações e dependências da
  aplicação num único YAML e inicia-os em conjunto.
- **Imagem com e sem Compose:** sem Compose, teria de passar manualmente
  variáveis, portas, volumes e redes a cada `docker run`; Compose mantém essa
  configuração declarativa e repetível.
- **Docker e VMs:** containers partilham o kernel do host e isolam processos;
  uma VM executa um sistema operativo convidado completo.
- **Segredos e variáveis:** variáveis configuram valores não confidenciais;
  ficheiros de segredo fornecem palavras-passe sem as colocar nos Dockerfiles.
- **Rede Docker e host:** a bridge cria uma rede privada entre containers; a
  rede `host` exporia os serviços diretamente através da rede do host.
- **Volumes e bind mounts:** volumes são recursos geridos pelo Docker. Neste
  projeto são volumes nomeados, com o driver local configurado para guardar os
  dados no caminho exigido da VM.

## 6. O que faz cada Dockerfile e script

### MariaDB

- `requirements/mariadb/Dockerfile` instala apenas o servidor MariaDB, copia a
  configuração e o script de inicialização e define `mariadb.sh` como comando.
- `conf/mariadb.conf` define o endereço de escuta interno, a porta 3306, o
  diretório persistente, o socket e o conjunto de caracteres.
- `tools/mariadb.sh` valida as variáveis e ficheiros de segredo, inicializa as
  tabelas do sistema apenas quando ainda não existem, e prepara um ficheiro SQL
  temporário com permissões restritas. Depois executa `mysqld` em primeiro plano
  com `exec` e `--init-file`. O SQL cria a base de dados/utilizador e aplica as
  palavras-passe; não é iniciado nenhum processo MariaDB em background.

### WordPress com PHP-FPM

- `requirements/wordpress/Dockerfile` instala PHP-FPM, extensões PHP e o cliente
  MariaDB; descarrega WordPress e WP-CLI; não instala NGINX.
- `conf/wordpress.conf` configura o pool PHP-FPM para escutar internamente na
  porta 9000.
- `tools/wordpress.sh` verifica as variáveis e segredos, espera pela MariaDB
  com um número limitado de tentativas, cria `wp-config.php` se necessário,
  instala o WordPress uma vez, cria o utilizador author se ainda não existir e
  termina com `exec php-fpm8.2 -F`. O `exec` mantém PHP-FPM em primeiro plano
  como processo principal do container.

### NGINX

- `requirements/nginx/Dockerfile` instala NGINX e OpenSSL, copia a configuração
  e o script e documenta a porta 443.
- `conf/nginx.conf` configura HTTPS, limita TLS a 1.2/1.3, serve os ficheiros do
  volume WordPress e encaminha pedidos PHP para `wordpress:9000`.
- `tools/nginx.sh` remove o esquema `https://` do domínio usado no certificado,
  cria certificado autoassinado se ainda não existir e termina com
  `exec nginx -g "daemon off;"` para manter NGINX em primeiro plano.

Os scripts usam `exec` para que o serviço principal receba sinais do Docker e
termine corretamente. As tentativas de ligação do WordPress são limitadas; não
são loops infinitos nem usam `tail -f`, `sleep infinity` ou comandos equivalentes.

## 7. Alteração de configuração durante a defesa

Se lhe pedirem para alterar a porta pública do NGINX para 8443, pode manter o
listener interno em 443 e alterar o mapeamento em `docker-compose.yml`:

```yaml
ports:
  - "8443:443"
```

Explique que o formato é `porta-do-host:porta-do-container`, recrie o serviço
com `make` e teste `https://mrapp-he.42.fr:8443`. Depois da demonstração,
restaure `"443:443"` para voltar ao requisito normal do projeto.

## 8. Verificação final antes da avaliação

- [ ] Clone correto, Makefile na raiz e todos os ficheiros de configuração em
  `srcs/`.
- [ ] `srcs/.env` e os quatro segredos foram criados localmente e não estão no
  Git.
- [ ] README começa com a linha de autoria exigida e contém Description,
  Instructions e Resources, incluindo a utilização de IA.
- [ ] `USER_DOC.md` e `DEV_DOC.md` existem e não estão vazios.
- [ ] `make` constrói as imagens e inicia os três serviços sem falhas.
- [ ] A rede Docker existe; os dois volumes mostram o caminho em
  `/home/<login>/data/`.
- [ ] O site abre por HTTPS, não por HTTP, e o certificado negocia TLS 1.2/1.3.
- [ ] Existem dois utilizadores WordPress, e o nome do administrador não contém
  `admin`.
- [ ] Consegue demonstrar acesso à base de dados, uma alteração WordPress e a
  respetiva persistência após reinício.
- [ ] Consegue explicar e alterar uma configuração a pedido do avaliador.
