FROM php:8.3-fpm

# Install system dependencies
RUN apt-get update && apt-get install -y \
    libfreetype6-dev \
    libjpeg62-turbo-dev \
    libpng-dev \
    libwebp-dev \
    libxpm-dev \
    libzip-dev \
    libicu-dev \
    libxml2-dev \
    libxslt1-dev \
    libsodium-dev \
    libonig-dev \
    git \
    curl \
    zip \
    unzip \
    vim \
    cron \
    supervisor \
    && rm -rf /var/lib/apt/lists/*

# Configure and install PHP extensions
RUN docker-php-ext-configure gd --with-freetype --with-jpeg --with-webp --with-xpm \
    && docker-php-ext-install -j$(nproc) \
    gd \
    intl \
    mbstring \
    mysqli \
    pdo_mysql \
    soap \
    xsl \
    zip \
    sodium \
    sockets \
    opcache \
    bcmath \
    ftp \
    calendar \
    exif \
    gettext \
    pcntl \
    sysvmsg \
    sysvsem \
    sysvshm

# Install Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Install Node.js and npm
RUN curl -sL https://deb.nodesource.com/setup_16.x | bash - \
    && apt-get install -y nodejs

# Create magento user
RUN groupadd -g 1000 magento \
    && useradd -u 1000 -g magento -m magento \
    && usermod -aG www-data magento

# Set working directory
WORKDIR /var/www/html

# Set proper permissions
RUN chown -R magento:magento /var/www/html

# Switch to magento user
USER magento

# Expose port 9000
EXPOSE 9000

CMD ["php-fpm"]
