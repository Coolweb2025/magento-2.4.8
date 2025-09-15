vcl 4.0;

backend default {
    .host = "magento_nginx";  # nazwa serwisu z docker-compose
    .port = "80";
    .first_byte_timeout = 300s;
    .between_bytes_timeout = 300s;
}

# --- VCL dla Magento 2 ---
sub vcl_recv {
    # Obsługa health checków
    if (req.url ~ "^/(pub/)?health_check.php$") {
        return (pass);
    }

    # Magento ustawia X-Magento-Vary do sterowania cachem
    if (req.http.X-Magento-Vary) {
        set req.hash += req.http.X-Magento-Vary;
    }

    # Nie cache’ujemy stron zalogowanych użytkowników, koszyka, checkoutu itd.
    if (
        req.url ~ "^/(checkout|customer|catalog/product_compare|wishlist)" ||
        req.http.cookie ~ "(PHPSESSID|private_content_version)"
    ) {
        return (pass);
    }

    # Usuwamy cookie, które nie są potrzebne do cache
    if (req.http.cookie) {
        set req.http.cookie = ";" + req.http.cookie;
        set req.http.cookie = regsuball(req.http.cookie, "; +", ";");
        set req.http.cookie = regsuball(req.http.cookie, ";(PHPSESSID|private_content_version)=[^;]*", "");
        set req.http.cookie = regsuball(req.http.cookie, "^;|;$", "");
        if (req.http.cookie == "") {
            unset req.http.cookie;
        }
    }
}

sub vcl_backend_response {
    # Domyślny TTL dla cache
    set beresp.ttl = 1h;

    # Jeśli backend ustawił no-cache/no-store → nie cachujemy
    if (beresp.http.Cache-Control ~ "no-cache|no-store") {
        set beresp.ttl = 0s;
        set beresp.uncacheable = true;
    }

    # Magento zwraca X-Magento-Tags – można logować/obsługiwać do czyszczenia cache
}

sub vcl_deliver {
    # Debug – dodaj nagłówek skąd przyszła odpowiedź
    if (obj.hits > 0) {
        set resp.http.X-Cache = "HIT";
    } else {
        set resp.http.X-Cache = "MISS";
    }
}

