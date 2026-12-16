# Guia detalhado de estudo e avaliação — Inception

Este guia explica a arquitetura, os conceitos, os ficheiros e o fluxo de execução do projeto. Foi escrito para permitir não só iniciar a stack, mas também justificar as decisões, diagnosticar falhas e fazer pequenas alterações durante a avaliação. Os exemplos descrevem a implementação deste repositório; confirme sempre os valores locais antes da demonstração.

## 1. Objetivo e arquitetura

O projeto executa um site WordPress dividido por responsabilidades em três containers:

1. **NGINX** recebe ligações HTTPS públicas na porta 443, termina TLS e serve os ficheiros estáticos.
2. **WordPress + PHP-FPM** executa o código PHP. PHP-FPM não é um servidor HTTP: recebe os pedidos PHP do NGINX através do protocolo FastCGI na rede Docker.
3. **MariaDB** guarda os dados estruturados do WordPress: utilizadores, artigos, opções, comentários e metadados.

```mermaid
flowchart LR
    Browser[Browser] -->|HTTPS :443| N[NGINX]
    N -->|ficheiros do volume| WFiles[(wordpress_data)]
    N -->|FastCGI :9000| P[PHP-FPM / WordPress]
    P -->|SQL :3306| DB[MariaDB]
    P --> WFiles
    DB --> DBFiles[(mariadb_data)]
```

As portas 3306 e 9000 são usadas dentro da rede Docker, mas não são publicadas no host. A única entrada publicada é 443. Não existe redirecionamento HTTP: a configuração não abre a porta 80.

### Caminho de um pedido

1. O navegador resolve `<login>.42.fr` para o IP da VM e abre uma ligação TLS na porta 443.
2. NGINX apresenta o certificado local e decide o tratamento do URL. Conteúdo estático é lido de `/var/www/html`.
3. Para um URL PHP, NGINX envia os parâmetros FastCGI e o nome do script para `wordpress:9000`.
4. PHP-FPM executa WordPress. Quando necessário, WordPress liga-se a `mariadb:3306` usando o utilizador e a base de dados da aplicação.
5. A resposta regressa pelo caminho inverso até ao navegador.

Os nomes `wordpress` e `mariadb` são resolvidos pelo DNS interno da rede Compose; não são endereços IP fixos.

## 2. Conceitos fundamentais

### Imagem, container e serviço

- **Imagem:** modelo imutável construído a partir de um Dockerfile. Contém sistema base, pacotes, configuração e comandos.
- **Container:** processo isolado criado a partir de uma imagem, com rede, filesystem e mounts próprios.
- **Serviço Compose:** declaração de como executar um ou mais containers: imagem/build, variáveis, segredos, volumes, rede, dependências e política de reinício.

Por exemplo, `image: wordpress:1.0` é o nome/tag da imagem do projeto; `container_name: wordpress` dá um nome ao container atual. Recriar um container não apaga necessariamente os dados guardados em volumes.

### Containers versus máquinas virtuais

Uma VM executa um sistema operativo convidado completo sobre um hypervisor. Um container isola processos, filesystem e rede, mas partilha o kernel Linux do host. Por isso, containers tendem a ser mais leves e rápidos de iniciar, mas não equivalem a uma VM nem fornecem outro kernel.

### Dockerfile, build e Compose

O Dockerfile descreve como construir uma imagem. `docker compose up --build` constrói as imagens necessárias e cria/inicia os serviços segundo o YAML. A configuração declarativa é mais repetível do que executar vários `docker run` com opções manuais.

`EXPOSE 443`, por si só, documenta a porta esperada na imagem; não a publica no host. A publicação real deste projeto é `ports: "443:443"` no serviço NGINX. O formato geral é `porta-do-host:porta-do-container`.

### Rede bridge e descoberta de serviços

A rede `inception` é uma rede Docker do tipo `bridge`. Os containers ligados a ela comunicam entre si e o Compose fornece DNS interno pelos nomes dos serviços. WordPress usa `mariadb:3306`; NGINX usa `wordpress:9000`.

A rede não é `host`: MariaDB e PHP-FPM não ficam diretamente acessíveis a partir da rede da VM. A rede privada não substitui autenticação, controlo de permissões ou atualização dos serviços.

### Persistência: volume e bind mount

Um container tem uma camada gravável que pode desaparecer quando o container é removido. Um volume mantém dados fora dessa camada.

Este projeto declara volumes nomeados `mariadb_data` e `wordpress_data`, mas configura o driver `local` com `type: none`, `o: bind` e um caminho `device`. Na prática, os dados ficam nos diretórios da VM:

- `/home/<login>/data/mariadb` montado em `/var/lib/mysql`;
- `/home/<login>/data/wordpress` montado em `/var/www/html`.

Assim, os volumes continuam a ser declarados e geridos pelo Compose, enquanto a opção do driver aponta o armazenamento para os caminhos exigidos no host. O volume WordPress é leitura/escrita no container WordPress e leitura apenas (`:ro`) no NGINX.

### Variáveis e segredos

Variáveis de ambiente configuram valores não confidenciais, como nome da base de dados, domínio, título e utilizadores. Palavras-passe são lidas de ficheiros declarados em `secrets:` e montados nos containers em `/run/secrets/...`.

Neste projeto, Compose disponibiliza caminhos como `MYSQL_PASSWORD_FILE`; os scripts shell abrem esses ficheiros. Isto evita pôr a palavra-passe diretamente no Dockerfile ou no YAML. Em Docker Compose local, os ficheiros continuam a existir no host: secrets não devem ser tratados como cofre cifrado nem versionados. O `.gitignore` exclui `srcs/.env` e `secrets/`, mas é necessário confirmar permissões locais.

### Healthcheck versus ordem de arranque

`depends_on` simples controla ordem de criação/início, não garante que uma aplicação esteja pronta a aceitar pedidos. O serviço MariaDB tem healthcheck; WordPress usa `condition: service_healthy` e só deve arrancar quando a base de dados responder à verificação. NGINX usa `service_started` para WordPress, o que significa que o container WordPress iniciou — não que PHP-FPM já esteja pronto.

## 3. Preparar o clone para uma avaliação

Clone e entre na raiz do repositório. Os ficheiros `.env` e segredos não são fornecidos pelo Git, portanto têm de ser preparados localmente.

### 3.1 Alinhar login e domínio

O valor usado como login deve ser consistente em três pontos:

1. `LOGIN` no ficheiro `srcs/.env`;
2. `WP_DOMAIN`, que deve ser um URL completo, por exemplo `https://<login>.42.fr`;
3. `server_name` em `srcs/requirements/nginx/conf/nginx.conf`, que recebe apenas o hostname, por exemplo `<login>.42.fr` (sem `https://`).

O Makefile define `LOGIN ?= mrapp-he` e exporta-o para Compose. O Make não carrega `srcs/.env`; por isso, use `make LOGIN=<login>` para escolher o caminho dos dados e manter o valor coerente. Se executar Compose diretamente, passe `--env-file srcs/.env` para usar as mesmas variáveis de interpolação.

Nos comandos abaixo, defina o login uma vez e altere o valor para o login real da avaliação. `DOMAIN` é uma variável do terminal, apenas para evitar repetir o hostname:

```bash
LOGIN=mrapp-he
DOMAIN="${LOGIN}.42.fr"
```

**Atenção ao estado deste clone:** o `.env` verificado contém o marcador `USERNAME`, enquanto o `server_name` NGINX está fixo em `mrapp-he.42.fr`. `LOGIN` no `.env` também não altera automaticamente o `server_name`. Antes de avaliar, substitua os marcadores e confirme que os três valores correspondem. `DOMAIN_NAME` não é consumido pela configuração atual; não confie nele como substituto de `WP_DOMAIN` ou `server_name`.

Exemplo de valores não secretos para adaptar no `.env` local (não é necessário incluir `DOMAIN_NAME`):

```dotenv
LOGIN=<login>
MYSQL_DATABASE=wordpress
MYSQL_USER=wpuser
WP_DOMAIN=https://<login>.42.fr
WP_TITLE=Inception
WP_ADMIN_USER=siteowner
WP_ADMIN_EMAIL=siteowner@<login>.42.fr
WP_USER=author42
WP_USER_EMAIL=author42@<login>.42.fr
```

Não escreva os sinais `<` e `>` literalmente. Substitua cada marcador pelo login real. O utilizador administrador `siteowner` não contém a palavra `admin`, conforme o requisito habitual da avaliação.

### 3.2 Criar e proteger os ficheiros de segredo

São esperados quatro ficheiros, cada um com uma palavra-passe não vazia:

- `secrets/db_password.txt` — password do utilizador SQL da aplicação;
- `secrets/db_root_password.txt` — password do administrador MariaDB;
- `secrets/wp_admin_password.txt` — password do administrador WordPress;
- `secrets/wp_user_password.txt` — password do utilizador WordPress adicional.

Use passwords próprias, únicas e não reutilizadas. Um exemplo de geração de valor aleatório sem mostrar o segredo no comando é `openssl rand -base64 32`; introduza o resultado no ficheiro correspondente e não o copie para o repositório. Proteja os ficheiros com `chmod 600 secrets/*.txt`. Verifique apenas que existem e não estão vazios, sem imprimir o conteúdo:

```bash
for file in secrets/db_password.txt secrets/db_root_password.txt secrets/wp_admin_password.txt secrets/wp_user_password.txt; do
  test -s "$file" || echo "Ficheiro em falta ou vazio: $file"
done
git check-ignore -v srcs/.env secrets/db_password.txt
git status --short
```

O script MariaDB aborta deliberadamente se as palavras-passe SQL forem vazias. O estado deste clone pode conter ficheiros de exemplo/vazios; não assuma que uma tabela antiga deste guia descreve os segredos locais. Nunca mostre ou faça commit das passwords.

### 3.3 Resolver o domínio

O domínio precisa de resolver para o IP atual da VM. Verifique com `getent hosts "$DOMAIN"`. Se a infraestrutura da avaliação não fornecer DNS, configure `/etc/hosts` na máquina cliente usando o IP real da VM. Não copie o IP de outra máquina nem altere DNS público para uma demonstração local.

## 4. Construir, iniciar e verificar

Na raiz do projeto:

```bash
make LOGIN="$LOGIN"
```

O alvo padrão cria os diretórios de dados, depois executa `docker compose ... up -d --build`. `-d` deixa os containers em segundo plano; `--build` reconstrói imagens a partir dos Dockerfiles.

Antes de iniciar, é possível validar a interpolação e a estrutura do Compose:

```bash
docker compose -f srcs/docker-compose.yml --env-file srcs/.env config
```

Para observar o estado e os logs:

```bash
docker compose -f srcs/docker-compose.yml --env-file srcs/.env ps
docker compose -f srcs/docker-compose.yml --env-file srcs/.env logs --tail=100 mariadb
docker compose -f srcs/docker-compose.yml --env-file srcs/.env logs --tail=100 wordpress
docker compose -f srcs/docker-compose.yml --env-file srcs/.env logs --tail=100 nginx
```

Estado saudável esperado: MariaDB `healthy`; WordPress e NGINX em execução. Como WordPress e NGINX não têm healthchecks, `Up` não prova que o site já responde; teste também o endpoint HTTPS.

Comandos de verificação úteis:

```bash
curl -k -I "https://$DOMAIN/"
curl -I --max-time 5 "http://$DOMAIN/"
openssl s_client -connect "$DOMAIN:443" -tls1_2 -brief </dev/null
openssl s_client -connect "$DOMAIN:443" -tls1_3 -brief </dev/null
docker network ls
docker volume ls
docker volume inspect srcs_mariadb_data
docker volume inspect srcs_wordpress_data
```

`-k` desativa a validação da cadeia do certificado apenas nesse teste; não é uma recomendação para navegação normal. O certificado deste projeto é autoassinado. Só 443 deve estar publicada pelo Compose; o teste HTTP na porta 80 deve falhar ou não obter resposta porque não há serviço a escutar/publicar nessa porta. O prefixo real dos nomes dos volumes depende do nome do projeto Compose.

## 5. Ciclo de vida dos serviços

```mermaid
sequenceDiagram
    participant M as Makefile
    participant C as Compose
    participant DB as MariaDB
    participant WP as WordPress/PHP-FPM
    participant N as NGINX
    M->>C: up -d --build
    C->>DB: criar container e montar dados/segredos
    DB->>DB: inicializar datadir se necessário e aplicar SQL
    C->>DB: healthcheck de autenticação
    C->>WP: iniciar quando MariaDB estiver healthy
    WP->>DB: tentar ligação até 60 vezes
    WP->>WP: criar wp-config e instalar se necessário
    WP->>WP: exec php-fpm8.2 -F
    C->>N: iniciar após container WordPress iniciar
    N->>N: gerar certificado se não existir e manter NGINX em foreground
```

### MariaDB, passo a passo

1. O entrypoint `mariadb.sh` tem `set -eu`: erros em comandos e variáveis não definidas fazem o script parar.
2. Verifica as variáveis obrigatórias e restringe `MYSQL_DATABASE` e `MYSQL_USER` a letras, números e `_`.
3. Lê os segredos e remove `CR`/`LF`, para que uma quebra de linha final não passe a fazer parte da password. Passwords vazias são rejeitadas.
4. Escapa `\` e `'` antes de inserir passwords no SQL. Isto reduz erros de sintaxe e evita que caracteres de password terminem uma string SQL.
5. Cria `/run/mysqld`, ajusta proprietário e inicializa as tabelas de sistema apenas se `/var/lib/mysql/mysql` não existir. O diretório persistente é controlado pelo volume.
6. Escreve um SQL temporário com permissões `600`: define a password root, cria base de dados e utilizador se faltarem, reaplica a password configurada e concede permissões sobre essa base de dados.
7. `exec mysqld ... --init-file=...` substitui o processo shell pelo servidor MariaDB. O SQL de inicialização é executado pelo servidor antes de este servir a aplicação.

O script reaplica as passwords SQL quando o container arranca. Se mudar a password SQL, confirme também que WordPress usa o mesmo valor: o `wp-config.php` existente não é automaticamente recriado.

### WordPress e PHP-FPM, passo a passo

1. O entrypoint verifica que variáveis de ligação, domínio, título e utilizadores estão definidas e lê os três segredos usados pelo WordPress.
2. Se `WORDPRESS_DB_HOST` contiver `host:porta`, separa esses componentes. A configuração atual usa `mariadb:3306`.
3. Executa até 60 tentativas de `mariadb-admin ping`, com uma pausa de um segundo entre tentativas.
4. Entra em `/var/www/html`, que é o volume partilhado com NGINX. Se `wp-config.php` não existe, `wp config create` grava aí os dados de ligação.
5. `wp core is-installed` verifica a instalação. Se ainda não estiver instalado, `wp core install` define URL, título e conta administradora, sem enviar email (`--skip-email`).
6. `wp user get` evita criar repetidamente o segundo utilizador; caso não exista, `wp user create` cria-o com role `author`.
7. `exec php-fpm8.2 -F` mantém PHP-FPM em primeiro plano como processo principal do container.

**Limitação útil para explicar:** depois das 60 tentativas, o script atual não testa explicitamente se uma tentativa teve sucesso; continua para `wp config`/instalação, que provavelmente falhará se a base de dados ainda estiver indisponível. A espera é limitada, não infinita. Alterar variáveis de instalação depois de existir um `wp-config.php` e um site instalado também não atualiza automaticamente URL, título ou contas já criadas.

### NGINX e TLS, passo a passo

1. O entrypoint remove `https://` ou `http://` do valor de `WP_DOMAIN`, porque o certificado recebe um hostname, não um URL completo.
2. Se certificado/chave não existirem, `openssl req` gera uma chave RSA de 2048 bits e certificado autoassinado com validade de 365 dias.
3. `exec nginx -g "daemon off;"` substitui o shell e mantém NGINX em foreground, como o Docker espera.
4. A configuração escuta em 443 para IPv4/IPv6, permite TLS 1.2/1.3, define a raiz `/var/www/html` e envia ficheiros PHP para `wordpress:9000`.
5. `try_files` tenta encontrar o caminho ou diretório pedido; se não existir, encaminha para `index.php` com a query string, padrão necessário para os permalinks do WordPress.
6. A regra `location ~ /\\.ht` nega acesso a caminhos `.ht`.

O certificado e a chave vivem no filesystem do container NGINX e não têm volume persistente. Podem ser gerados novamente quando o container é recriado. `server_name` está escrito diretamente na configuração NGINX; mudar apenas `WP_DOMAIN` altera o CN do certificado, não muda essa diretiva.

### O que significa `exec` nos scripts?

Sem `exec`, o processo principal do container poderia ser o shell, com o servidor como subprocesso. Com `exec`, o shell é substituído pelo servidor; o processo recebe diretamente os sinais de paragem enviados pelo Docker. Isso permite encerramento mais previsível e evita manter um shell supervisor desnecessário.

## 6. Ler e explicar os ficheiros principais

| Ficheiro | Responsabilidade |
| --- | --- |
| `Makefile` | Define o comando Compose, o login/caminho de dados e os alvos de iniciar/parar/limpar. |
| `srcs/docker-compose.yml` | Declara serviços, build, dependências, healthcheck, portas, secrets, volumes e rede. |
| `requirements/*/Dockerfile` | Constrói uma imagem separada para cada serviço a partir de Debian Bookworm. |
| `requirements/mariadb/conf/mariadb.conf` | Define bind interno, porta, datadir, socket e charset/collation. |
| `requirements/wordpress/conf/wordpress.conf` | Define o pool PHP-FPM, utilizador, porta 9000 e limites de processos. |
| `requirements/nginx/conf/nginx.conf` | Define HTTPS, raiz web, encaminhamento FastCGI e regras de acesso. |
| `requirements/*/tools/*.sh` | Valida configuração e inicia o processo principal de cada container. |

### Como ler uma instrução Dockerfile

- `FROM debian:bookworm`: escolhe o sistema base. As três imagens são construídas pelo projeto, não descarregadas como imagens oficiais de WordPress/NGINX/MariaDB.
- `RUN apt-get ...`: instala dependências durante o build; não é um comando executado novamente a cada pedido web.
- `COPY`: coloca configurações/scripts na imagem.
- `EXPOSE`: documenta a porta interna esperada. A publicação continua a ser decidida no Compose.
- `CMD`: comando padrão do container; aqui chama o script de inicialização do serviço.

O Dockerfile WordPress instala PHP-FPM e cliente MariaDB, descarrega WP-CLI e WordPress 6.7.2. Não instala NGINX. O Dockerfile NGINX instala NGINX e OpenSSL. O Dockerfile MariaDB instala o servidor. Separar esses processos evita juntar os três serviços num único container.

## 7. Makefile e comandos: efeitos reais

- `make` / `make up`: cria `/home/<login>/data/mariadb` e `/home/<login>/data/wordpress`, depois constrói/inicia a stack.
- `make down`: para e remove containers e a rede do projeto; preserva os volumes/diretórios de dados.
- `make clean`: faz `down` e pede ao Compose para remover imagens do projeto, volumes Docker e containers órfãos. Como o armazenamento aponta para diretórios do host, confirme o estado desses diretórios antes de confiar numa limpeza.
- `make fclean`: executa `clean` e depois apaga `/home/<login>/data` com `sudo rm -rf`.
- `make re`: executa `fclean` e inicia novamente. **É destrutivo:** apaga o banco e os ficheiros do WordPress.

Para demonstrar persistência, use `make down` e depois `make LOGIN="$LOGIN"`; não use `make clean`, `make fclean` nem `make re` durante esse teste. Os alvos de limpeza afetam dados locais e não devem ser usados sem compreender o efeito.

## 8. Demonstração funcional

1. Abra `https://<login>.42.fr`. O certificado autoassinado pode gerar um aviso do browser.
2. Abra `https://<login>.42.fr/wp-admin` e entre com a conta WordPress criada a partir do segredo local.
3. Faça uma alteração simples numa página ou artigo e guarde-a.
4. Pare com `make down`, volte a iniciar com o mesmo login e verifique que a alteração existe.
5. Para demonstrar MariaDB, use o cliente dentro do container; a password deve ser introduzida no prompt, não escrita no comando:

```bash
docker exec -it mariadb mariadb -uwpuser -p wordpress
```

Depois de autenticar, comandos SQL simples de inspeção incluem `SHOW TABLES;` e `SELECT user_login FROM wp_users;`. O prefixo das tabelas pode variar; confirme a lista real antes de assumir `wp_`.

Para provar que a porta SQL não foi publicada no host, mostre a configuração de portas do serviço e compare com a rede interna. Evite expor passwords num terminal partilhado, screenshot ou histórico de shell.

## 9. Diagnóstico: sintoma → hipótese → verificação

| Sintoma | Hipóteses frequentes | O que verificar |
| --- | --- | --- |
| MariaDB termina imediatamente | Secret ausente/vazio; nome de DB/user inválido; erro no datadir | `logs mariadb`, existência e tamanho dos ficheiros de segredo, permissões e diretório `/home/<login>/data/mariadb`. |
| MariaDB fica `unhealthy` | Password root no healthcheck não corresponde; inicialização não terminou | Logs, conteúdo não vazio do segredo root sem o imprimir, estado do container e execução do healthcheck. |
| WordPress não inicia | MariaDB não está healthy; variáveis ou secrets WordPress ausentes | `ps`, logs de ambos os serviços, `docker compose config` e `test -s` dos segredos. |
| NGINX responde 502 | PHP-FPM ainda não iniciou, falhou ou não escuta em 9000 | Logs WordPress/NGINX; confirme que ambos estão na rede `inception` e que o alvo é `wordpress:9000`. |
| Domínio abre a página errada ou certificado não coincide | DNS, `WP_DOMAIN` e `server_name` não alinhados | `getent hosts`, `.env`, `nginx.conf`, certificado e URL guardado pelo WordPress. |
| Site não abre do host | Porta 443 ocupada/bloqueada, resolução DNS errada, container NGINX parado | `docker compose ps`, logs NGINX, firewall da VM, IP resolvido e publicação `443:443`. |
| Alterar .env não altera o site | Site já instalado e dados persistem no volume | WordPress guarda configuração no banco/`wp-config.php`; recriação do container não equivale a reinstalação. Faça uma alteração apropriada via WP-CLI/admin ou, só se autorizado, reinicie com dados limpos. |
| A password SQL foi alterada e WordPress perdeu a ligação | MariaDB reaplicou a nova password, mas `wp-config.php` ainda tem a anterior | Alinhe o segredo SQL e configuração WordPress; não apague os dados sem autorização. |

Ordem de investigação recomendada: primeiro `ps`, depois logs do serviço que falhou, depois configuração renderizada (`compose config`), mounts/segredos e por fim conectividade entre serviços. Evite começar por apagar volumes: isso pode destruir a prova da causa e os dados.

## 10. Perguntas comuns na avaliação

**Porque existem três containers?** Cada serviço tem uma responsabilidade e ciclo de vida próprios: entrada HTTPS, execução PHP e armazenamento SQL. Isso permite isolar dependências e comunicar pela rede privada.

**Porque WordPress não inclui NGINX?** PHP-FPM executa PHP via FastCGI, mas não é servidor HTTP completo. NGINX recebe HTTP(S), gere TLS e encaminha os scripts PHP para PHP-FPM.

**Porque publicar apenas 443?** NGINX é a única entrada pública. Portas 3306 e 9000 são necessárias entre containers, não para clientes externos.

**`EXPOSE` publica uma porta?** Não. É metadado/documentação da imagem. `ports` no Compose cria a publicação host:container.

**O que acontece se o container MariaDB for removido?** A camada do container desaparece, mas os dados permanecem no volume/diretório de dados enquanto não forem removidos. WordPress e MariaDB têm mounts separados.

**O que garante `depends_on`?** A ordem e, com `service_healthy`, a condição definida para MariaDB. Não garante automaticamente que a aplicação inteira esteja funcional; por isso também se verificam logs e endpoint.

**Porque não usar um loop infinito ou `tail -f`?** O processo real do serviço deve ser o processo principal. O Docker consegue acompanhar estado e sinais, e o container termina quando o serviço termina.

**O que é TLS neste projeto?** TLS protege a ligação entre cliente e NGINX e autentica o servidor pelo certificado. O certificado é autoassinado, por isso o cliente não confia nele automaticamente. TLS não cifra a comunicação interna automaticamente nem autentica utilizadores WordPress.

**Porque um volume não é backup?** Persistência protege contra remoção/recriação normal do container, mas não protege contra `fclean`, falha do disco ou corrupção. Um backup é uma cópia independente e recuperável.

## 11. Pequena alteração prática: mudar porta pública

Se pedirem para demonstrar a diferença entre porta host e porta interna, altere temporariamente no serviço NGINX:

```yaml
ports:
  - "8443:443"
```

O NGINX continua a escutar na porta interna 443; o host recebe na 8443. Recrie a stack e teste `https://<login>.42.fr:8443`. Reponha `"443:443"` no fim. Essa alteração não requer mudar os listeners MariaDB ou PHP-FPM.

## 12. Checklist final

- [ ] `LOGIN`, URL `WP_DOMAIN` e `server_name` correspondem ao login real.
- [ ] O domínio resolve para o IP atual da VM.
- [ ] Os quatro ficheiros de segredo existem, não estão vazios, têm permissões restritas e não são versionados.
- [ ] `docker compose ... config` valida sem variáveis em falta.
- [ ] MariaDB fica healthy; WordPress e NGINX permanecem em execução.
- [ ] Só 443 está publicada; 3306 e 9000 são internas.
- [ ] O site abre por HTTPS e a instalação WordPress está funcional.
- [ ] Existem a conta administradora e o utilizador adicional com os papéis esperados.
- [ ] Consegue mostrar uma consulta SQL e explicar a persistência sem destruir os dados.
- [ ] Consegue explicar a função de cada Dockerfile, configuração, script, volume, rede, secret e healthcheck.
- [ ] Sabe distinguir `down`, `clean`, `fclean` e `re` e reconhece que os últimos dois podem apagar dados.
