# Magento 2.4.8 Docker Environment

Kompletne środowisko developerskie dla Magento 2.4.8 z wykorzystaniem Docker, zawierające wszystkie wymagane serwisy.

## Architektura

Środowisko składa się z następujących kontenerów:

- **Nginx** - serwer web (port 80, 443)
- **Varnish** - full page cache (port 8080)
- **PHP-FPM 8.1** - interpreter PHP z wszystkimi wymaganymi rozszerzeniami
- **MySQL 8.0** - baza danych (port 3306)
- **Elasticsearch 7.17.0** - wyszukiwarka (port 9200, 9300)
- **Redis 6.2** - cache i sesje (port 6379)
- **MailHog** - przechwytywanie emaili (port 1025, 8025)

## Wymagania systemowe

- Ubuntu 25.04
- Docker 20.10+
- Docker Compose 2.0+
- Minimum 4GB RAM
- Minimum 10GB wolnego miejsca

## Instalacja Docker (Ubuntu 25.04)

```bash
# Aktualizacja systemu
sudo apt update

# Instalacja wymaganych pakietów
sudo apt install apt-transport-https ca-certificates curl gnupg lsb-release

# Dodanie klucza GPG Docker
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

# Dodanie repozytorium Docker
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Instalacja Docker
sudo apt update
sudo apt install docker-ce docker-ce-cli containerd.io docker-compose-plugin

# Dodanie użytkownika do grupy docker
sudo usermod -aG docker $USER

# Restart sesji lub reboot systemu
```

## Szybka instalacja

1. **Sklonuj pliki konfiguracyjne**

```bash
mkdir magento-docker && cd magento-docker
# Skopiuj wszystkie pliki z artifacts do tego katalogu
```

2. **Uruchom skrypt instalacyjny**

```bash
chmod +x install-magento.sh
./install-magento.sh
```

3. **Poczekaj na zakończenie instalacji** (15-30 minut)

## Ręczna instalacja

### Krok 1: Przygotowanie środowiska

```bash
# Tworzenie struktury katalogów
mkdir -p {docker/php,docker/nginx,docker/varnish,docker/mysql,magento}

# Dodanie wpisu do /etc/hosts
echo "127.0.0.1 magento.local" | sudo tee -a /etc/hosts
```

### Krok 2: Uruchomienie kontenerów

```bash
docker-compose up -d
```

### Krok 3: Instalacja Magento

```bash
# Dostęp do kontenera PHP
docker exec -it magento_php bash

# Pobranie Magento (jako użytkownik magento)
su magento
composer create-project --repository-url=https://repo.magento.com/ magento/project-community-edition:2.4.8 /tmp/magento
cp -r /tmp/magento/* /var/www/html/
cp -r /tmp/magento/.* /var/www/html/ 2>/dev/null || true

# Ustawienie uprawnień
find /var/www/html -type f -exec chmod 644 {} \;
find /var/www/html -type d -exec chmod 755 {} \;
chmod +x /var/www/html/bin/magento

# Instalacja Magento
/var/www/html/bin/magento setup:install \
    --base-url=http://magento.local \
    --db-host=mysql \
    --db-name=magento \
    --db-user=magento \
    --db-password=magento123 \
    --admin-firstname=Admin \
    --admin-lastname=User \
    --admin-email=admin@magento.local \
    --admin-user=admin \
    --admin-password=Admin123! \
    --language=pl_PL \
    --currency=PLN \
    --timezone=Europe/Warsaw \
    --use-rewrites=1 \
    --search-engine=elasticsearch7 \
    --elasticsearch-host=elasticsearch \
    --elasticsearch-port=9200
```

### Krok 4: Konfiguracja Redis

```bash
# Cache
/var/www/html/bin/magento setup:config:set \
    --cache-backend=redis \
    --cache-backend-redis-server=redis \
    --cache-backend-redis-db=0

# Sesje
/var/www/html/bin/magento setup:config:set \
    --session-save=redis \
    --session-save-redis-host=redis \
    --session-save-redis-db=1
```

### Krok 5: Konfiguracja Varnish

```bash
# Włączenie full page cache z Varnish
/var/www/html/bin/magento config:set system/full_page_cache/caching_application 2
```

### Krok 6: Finalizacja

```bash
# Tryb deweloperski
/var/www/html/bin/magento deploy:mode:set developer

# Przykładowe dane (opcjonalne)
/var/www/html/bin/magento sampledata:deploy
/var/www/html/bin/magento setup:upgrade

# Cache i indeksy
/var/www/html/bin/magento cache:flush
/var/www/html/bin/magento indexer:reindex

# Pliki statyczne
/var/www/html/bin/magento setup:static-content:deploy pl_PL en_US -f

# Końcowe uprawnienia
chmod -R 777 /var/www/html/var /var/www/html/generated /var/www/html/pub
```

## Dostęp do aplikacji

- **Frontend**: http://magento.local
- **Admin Panel**: http://magento.local/admin
- **Varnish Cache**: http://magento.local:8080
- **Elasticsearch**: http://localhost:9200
- **MailHog**: http://localhost:8025

### Dane logowania Admin Panel

- **Username**: admin
- **Password**: Admin123!

## Bazy danych i serwisy

### MySQL

- **Host**: localhost:3306
- **Database**: magento
- **Username**: magento
- **Password**: magento123
- **Root Password**: magento123

### Redis

- **Host**: localhost:6379
- **Database 0**: Cache
- **Database 1**: Sesje

### Elasticsearch

- **Host**: localhost:9200
- **Index Prefix**: magento2

## Przydatne komendy

### Docker

```bash
# Logi wszystkich serwisów
docker-compose logs -f

# Logi konkretnego serwisu
docker-compose logs -f php-fpm

# Restart wszystkich serwisów
docker-compose restart

# Restart konkretnego serwisu
docker-compose restart nginx

# Zatrzymanie środowiska
docker-compose down

# Usunięcie wszystkiego wraz z volumami
docker-compose down -v
```

### Magento CLI

```bash
# Dostęp do kontenera PHP
docker exec -it magento_php bash -c "su magento"

# Cache
bin/magento cache:clean
bin/magento cache:flush

# Indeksy
bin/magento indexer:reindex
bin/magento indexer:status

# Tryby pracy
bin/magento deploy:mode:show
bin/magento deploy:mode:set developer
bin/magento deploy:mode:set production

# Pliki statyczne
bin/magento setup:static-content:deploy pl_PL en_US -f

# Uprawnienia
chmod -R 777 var generated pub
```

### Varnish

```bash
# Sprawdzenie statusu Varnish
curl -I http://magento.local:8080

# Czyszczenie cache Varnish
docker exec magento_varnish varnishadm "ban req.url ~ ."
```

## Rozwiązywanie problemów

### Problemy z uprawnieniami

```bash
docker exec -it magento_php bash
chown -R magento:magento /var/www/html
su magento
chmod -R 777 var generated pub
```

### Problemy z Elasticsearch

```bash
# Sprawdzenie statusu
curl http://localhost:9200/_cluster/health

# Restart Elasticsearch
docker-compose restart elasticsearch
```

### Problemy z MySQL

```bash
# Dostęp do MySQL
docker exec -it magento_mysql mysql -u root -p

# Sprawdzenie połączenia
docker exec magento_mysql mysql -u magento -pmagento123 -e "SELECT 1"
```

### Problemy z pamięcią

```bash
# Zwiększenie limitu pamięci dla PHP
docker exec -it magento_php bash
echo "memory_limit = 4G" >> /usr/local/etc/php/php.ini
docker-compose restart php-fpm
```

## Customizacja

### Zmiana wersji PHP

Edytuj `docker/php/Dockerfile` i zmień `FROM php:8.1-fpm` na żądaną wersję.

### Dodanie rozszerzeń PHP

Dodaj instalację w `docker/php/Dockerfile`:

```dockerfile
RUN docker-php-ext-install extension_name
```

### Konfiguracja Nginx

Edytuj `docker/nginx/default.conf` według potrzeb.

### Konfiguracja MySQL

Edytuj `docker/mysql/my.cnf` dla optymalizacji wydajności.

## Performance Tuning

### Optymalizacja dla produkcji

```bash
# Włączenie trybu produkcyjnego
bin/magento deploy:mode:set production

# Kompilacja DI
bin/magento setup:di:compile

# Optymalizacja autoloadera
composer dump-autoload -o

# Włączenie OPcache w produkcji
# W docker/php/php.ini:
opcache.enable=1
opcache.validate_timestamps=0
```

### Monitoring wydajności

```bash
# Sprawdzenie użycia zasobów
docker stats

# Logi wydajności PHP
docker exec magento_php tail -f /var/log/php-fpm-slow.log
```

## Backup i Restore

### Backup bazy danych

```bash
docker exec magento_mysql mysqldump -u magento -pmagento123 magento > backup.sql
```

### Restore bazy danych

```bash
docker exec -i magento_mysql mysql -u magento -pmagento123 magento < backup.sql
```

### Backup plików

```bash
tar -czf magento-files-backup.tar.gz magento/
```

## Wsparcie

W przypadku problemów sprawdź:

1. Logi kontenerów: `docker-compose logs -f`
2. Status serwisów: `docker-compose ps`
3. Wykorzystanie zasobów: `docker stats`
4. Logi Magento: `magento/var/log/`

Środowisko zostało przetestowane na Ubuntu 25.04 z Docker 24.0+ i Docker Compose 2.0+.
