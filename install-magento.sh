#!/bin/bash

# Kolory dla lepszej czytelności
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}===============================================${NC}"
echo -e "${BLUE}    Instalacja Magento 2.4.8 z Docker       ${NC}"
echo -e "${BLUE}===============================================${NC}"

# Sprawdzenie czy Docker jest zainstalowany
if ! command -v docker &> /dev/null; then
    echo -e "${RED}Docker nie jest zainstalowany. Proszę zainstalować Docker i Docker Compose.${NC}"
    exit 1
fi

# Sprawdzenie czy Docker Compose jest zainstalowany
if ! command -v docker-compose &> /dev/null; then
    echo -e "${RED}Docker Compose nie jest zainstalowany. Proszę zainstalować Docker Compose.${NC}"
    exit 1
fi

# Utworzenie struktury katalogów
echo -e "${YELLOW}Tworzenie struktury katalogów...${NC}"
mkdir -p {docker/php,docker/nginx,docker/varnish,docker/mysql,magento}

# Dodanie wpisu do /etc/hosts
if ! grep -q "magento.local" /etc/hosts; then
    echo -e "${YELLOW}Dodawanie wpisu do /etc/hosts...${NC}"
    echo "127.0.0.1 magento.local" | sudo tee -a /etc/hosts
fi

# Uruchomienie kontenerów
echo -e "${YELLOW}Uruchamianie kontenerów Docker...${NC}"
docker-compose up -d

# Oczekiwanie na uruchomienie serwisów
echo -e "${YELLOW}Oczekiwanie na uruchomienie serwisów...${NC}"
sleep 30

# Sprawdzenie czy MySQL jest gotowy
echo -e "${YELLOW}Sprawdzanie połączenia z MySQL...${NC}"
while ! docker exec magento_mysql mysql -u root -pmagento123 -e "SELECT 1" >/dev/null 2>&1; do
    echo -e "${YELLOW}Oczekiwanie na MySQL...${NC}"
    sleep 5
done

# Sprawdzenie czy Elasticsearch jest gotowy
echo -e "${YELLOW}Sprawdzanie połączenia z Elasticsearch...${NC}"
while ! curl -s http://localhost:9200/_cluster/health | grep -q '"status":"green\|yellow"'; do
    echo -e "${YELLOW}Oczekiwanie na Elasticsearch...${NC}"
    sleep 5
done

# Pobieranie Magento 2.4.8
echo -e "${YELLOW}Pobieranie Magento 2.4.8...${NC}"
docker exec -u magento magento_php composer create-project --repository-url=https://repo.magento.com/ magento/project-community-edition:2.4.8 /tmp/magento

# Przeniesienie plików Magento
echo -e "${YELLOW}Przenoszenie plików Magento...${NC}"
docker exec -u magento magento_php bash -c "cp -r /tmp/magento/* /var/www/html/ && cp -r /tmp/magento/.* /var/www/html/ 2>/dev/null || true"

# Ustawienie uprawnień
echo -e "${YELLOW}Ustawianie uprawnień...${NC}"
docker exec magento_php chown -R magento:magento /var/www/html
docker exec -u magento magento_php find /var/www/html -type f -exec chmod 644 {} \;
docker exec -u magento magento_php find /var/www/html -type d -exec chmod 755 {} \;
docker exec -u magento magento_php chmod +x /var/www/html/bin/magento

# Instalacja Magento
echo -e "${YELLOW}Instalacja Magento 2.4.8...${NC}"
docker exec -u magento magento_php /var/www/html/bin/magento setup:install \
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
    --elasticsearch-port=9200 \
    --elasticsearch-index-prefix=magento2 \
    --elasticsearch-timeout=15

# Konfiguracja Redis dla cache i sesji
echo -e "${YELLOW}Konfiguracja Redis...${NC}"
docker exec -u magento magento_php /var/www/html/bin/magento setup:config:set \
    --cache-backend=redis \
    --cache-backend-redis-server=redis \
    --cache-backend-redis-db=0

docker exec -u magento magento_php /var/www/html/bin/magento setup:config:set \
    --session-save=redis \
    --session-save-redis-host=redis \
    --session-save-redis-db=1

# Konfiguracja Varnish
echo -e "${YELLOW}Konfiguracja Varnish...${NC}"
docker exec -u magento magento_php /var/www/html/bin/magento config:set --scope=default --scope-code=0 system/full_page_cache/caching_application 2

# Włączenie modułów deweloperskich
echo -e "${YELLOW}Przełączanie na tryb deweloperski...${NC}"
docker exec -u magento magento_php /var/www/html/bin/magento deploy:mode:set developer

# Instalacja przykładowych danych (opcjonalne)
echo -e "${YELLOW}Czy chcesz zainstalować przykładowe dane? (y/n)${NC}"
read -r install_sample_data
if [[ $install_sample_data =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Instalacja przykładowych danych...${NC}"
    docker exec -u magento magento_php /var/www/html/bin/magento sampledata:deploy
    docker exec -u magento magento_php /var/www/html/bin/magento setup:upgrade
fi

# Czyszczenie cache
echo -e "${YELLOW}Czyszczenie cache...${NC}"
docker exec -u magento magento_php /var/www/html/bin/magento cache:clean
docker exec -u magento magento_php /var/www/html/bin/magento cache:flush

# Reindeksacja
echo -e "${YELLOW}Reindeksacja...${NC}"
docker exec -u magento magento_php /var/www/html/bin/magento indexer:reindex

# Kompilacja statycznych plików
echo -e "${YELLOW}Kompilacja plików statycznych...${NC}"
docker exec -u magento magento_php /var/www/html/bin/magento setup:static-content:deploy pl_PL en_US -f

# Ustawienie końcowych uprawnień
echo -e "${YELLOW}Ustawianie końcowych uprawnień...${NC}"
docker exec -u magento magento_php chmod -R 777 /var/www/html/var /var/www/html/generated /var/www/html/pub

echo -e "${GREEN}===============================================${NC}"
echo -e "${GREEN}           INSTALACJA ZAKOŃCZONA!            ${NC}"
echo -e "${GREEN}===============================================${NC}"
echo -e "${GREEN}Magento 2.4.8 jest dostępne pod adresami:${NC}"
echo -e "${GREEN}Frontend: http://magento.local${NC}"
echo -e "${GREEN}Admin Panel: http://magento.local/admin${NC}"
echo -e "${GREEN}Varnish: http://magento.local:8080${NC}"
echo ""
echo -e "${GREEN}Dane logowania do panelu administracyjnego:${NC}"
echo -e "${GREEN}Username: admin${NC}"
echo -e "${GREEN}Password: Admin123!${NC}"
echo ""
echo -e "${GREEN}Dane dostępu do bazy danych:${NC}"
echo -e "${GREEN}Host: localhost:3306${NC}"
echo -e "${GREEN}Database: magento${NC}"
echo -e "${GREEN}Username: magento${NC}"
echo -e "${GREEN}Password: magento123${NC}"
echo ""
echo -e "${GREEN}Elasticsearch: http://localhost:9200${NC}"
echo -e "${GREEN}Redis: localhost:6379${NC}"
echo -e "${GREEN}MailHog: http://localhost:8025${NC}"
echo ""
echo -e "${BLUE}Przydatne komendy:${NC}"
echo -e "${BLUE}docker-compose logs -f [service_name]  # Logi serwisu${NC}"
echo -e "${BLUE}docker-compose restart                 # Restart wszystkich serwisów${NC}"
echo -e "${BLUE}docker-compose down                    # Zatrzymanie wszystkich serwisów${NC}"
echo -e "${BLUE}docker exec -it magento_php bash      # Dostęp do kontenera PHP${NC}"
