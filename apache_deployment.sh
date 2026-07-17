#!/bin/bash

APACHE_VERSION="2.4.65"
APR_VERSION="1.7.6"
APR_UTIL_VERSION="1.6.3"
BUILD_DIR="/admdata/apache"
INSTALL_PREFIX="/int_disk/pkg/platform/apache"

TARGET_SERVER="minhpv@192.168.5.94"
TARGET_PATH="/int_disk/pkg/platform"

# ============================================
# Step 1: Install build dependencies
# ============================================
echo "=== Installing build dependencies ==="
sudo apt update
sudo apt install -y build-essential libpcre3 libpcre3-dev libexpat1-dev libssl-dev wget tar

# ============================================
# Step 3: Configure and build Apache
# ============================================
echo "=== Configuring Apache ==="
cd $INSTALL_PREFIX
rm -rf ./*

## build apache pkg
cd $BUILD_DIR

if [ ! -f "httpd-${APACHE_VERSION}.tar.gz" ]; then
    wget https://archive.apache.org/dist/httpd//httpd-${APACHE_VERSION}.tar.gz
fi

if [ ! -f "apr-${APR_VERSION}.tar.gz" ]; then
    wget https://archive.apache.org/dist/apr/apr-${APR_VERSION}.tar.gz
fi

if [ ! -f "apr-util-${APR_UTIL_VERSION}.tar.gz" ]; then
    wget https://archive.apache.org/dist/apr/apr-util-${APR_UTIL_VERSION}.tar.gz
fi

echo "=== Cleaning old extracted directories ==="
rm -rf apr-${APR_VERSION} apr-util-${APR_UTIL_VERSION} httpd-${APACHE_VERSION}

echo "=== Extracting source files ==="
tar -xzvf httpd-${APACHE_VERSION}.tar.gz
tar -xzvf apr-${APR_VERSION}.tar.gz
tar -xzvf apr-util-${APR_UTIL_VERSION}.tar.gz

# ============================================
# Step 5: Configure and build Apache
# ============================================
cd httpd-${APACHE_VERSION}
mv ../apr-${APR_VERSION} ./srclib/apr
mv ../apr-util-${APR_UTIL_VERSION} ./srclib/apr-util

# if [ -f "Makefile" ]; then
#     echo "Cleaning previous build..."
#     make clean
# fi

echo "=== Building apache source ==="
./configure --prefix=${TARGET_PATH}/apache \
  --enable-so \
  --enable-proxy \
  --enable-proxy-fcgi \
  --enable-actions \
  --enable-setenvif \
  --with-mpm=event

echo "=== Compile apache file"
make -j$(nproc)
make install

echo "=== Copying startup script ==="
if [ -f "$BUILD_DIR/apache_startup.sh" ]; then
    cp $BUILD_DIR/apache_startup.sh $INSTALL_PREFIX/bin/startup.sh
    cp $BUILD_DIR/apache_shutdown.sh $INSTALL_PREFIX/bin/shutdown.sh
    chmod +x $INSTALL_PREFIX/bin/startup.sh
    chmod +x $INSTALL_PREFIX/bin/shutdown.sh
    echo "Manage script copied and made executable"
else
    echo "WARNING: apache_startup.sh not found in $BUILD_DIR"
fi

echo "=== Copying service files ==="
if [ -f "$BUILD_DIR/httpd.service" ]; then
    cp $BUILD_DIR/httpd.service $INSTALL_PREFIX/bin/httpd.service
    echo "Apache service file copied"
else
    echo "WARNING: httpd.service not found in $BUILD_DIR"
fi

echo "=== Copying extra config ==="
if [ -f "$BUILD_DIR/apache_php-fpm.conf" ]; then
    cp $BUILD_DIR/apache_php-fpm.conf $INSTALL_PREFIX/conf/extra/php-fpm.conf
    echo "php-fpm.conf copied"
else
    echo "WARNING: apache_php-fpm.conf not found in $BUILD_DIR"
fi

echo "=== Copying main config ==="
if [ -f "$BUILD_DIR/httpd.conf" ]; then
    cp $BUILD_DIR/httpd.conf $INSTALL_PREFIX/conf/httpd.conf
    echo "httpd.conf copied"
else
    echo "WARNING: httpd.conf not found in $BUILD_DIR"
fi

echo "=== Copying nextcloud config ==="
if [ -f "$BUILD_DIR/nextcloud.conf" ]; then
    cp $BUILD_DIR/nextcloud.conf $INSTALL_PREFIX/conf/nextcloud.conf
    echo "nextcloud.conf copied"
else
    echo "WARNING: nextcloud.conf not found in $BUILD_DIR"
fi

echo "=== Copying raspap config ==="
if [ -f "$BUILD_DIR/raspap.conf" ]; then
    cp $BUILD_DIR/raspap.conf $INSTALL_PREFIX/conf/raspap.conf
    echo "raspap.conf copied"
else
    echo "WARNING: raspap.conf not found in $BUILD_DIR"
fi

# # ============================================
# # Step 9: Compress apache platform
# # ============================================
echo "=== Compressing Apache platform ==="
cd $TARGET_PATH
tar -czvf $BUILD_DIR/apache.tar.gz apache

# # ============================================
# # Step 10: Deploy to target server (optional)
# # ============================================
echo "=== Ready to deploy to target server ==="
echo "scp $BUILD_DIR/apache.tar.gz $TARGET_SERVER:$TARGET_PATH"
echo ""
read -p "Do you want to deploy now? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "=== Deploying to target server ==="
    scp $BUILD_DIR/apache.tar.gz $TARGET_SERVER:$TARGET_PATH
    echo "Deployment completed!"
else
    echo "Skipped deployment.
    rm $BUILD_DIR/apache.tar.gz"
fi

ssh -t $TARGET_SERVER << EOF
echo "=== 1. Stop httpd services (if running) ==="
sudo systemctl stop httpd || true
echo "=== 2. Remove old Apache directory package version ==="
rm -rf $TARGET_PATH/apache
echo "=== 3. Extracting new Apache version ==="
cd $TARGET_PATH
tar -xzvf apache.tar.gz
echo "=== 4. Checking and Updating Systemd Service Files ==="
NEED_RELOAD=0
if ! cmp -s "$TARGET_PATH/apache/bin/httpd.service" "/etc/systemd/system/httpd.service"; then
    echo "-> httpd.service has changes. Copying..."
    sudo cp $TARGET_PATH/apache/bin/httpd.service /etc/systemd/system/httpd.service
    NEED_RELOAD=1
else
    echo "-> httpd.service is identical. Skipping copy."
fi
echo "=== 5. Reload Systemd & Enable Services ==="
if [ \$NEED_RELOAD -eq 1 ]; then
    echo "-> Changes detected, performing daemon-reload..."
    sudo systemctl daemon-reload
else
    echo "-> No service file changes. Skipping daemon-reload."
fi
sudo systemctl enable httpd
echo "=== 6. Startup Apache Services ==="
sudo systemctl start httpd
echo "=== 7. Verify Status ==="
sudo systemctl status httpd --no-pager -l
EOF

# ssh -t $TARGET_SERVER << EOF
# echo "=== Shutdown Apache ==="
# $TARGET_PATH/apache/bin/shutdown.sh &
# wait $! 
# echo "=== Remove old Apache version ==="
# rm -rf $TARGET_PATH/apache
# echo "=== Installing new Apache version ==="
# cd $TARGET_PATH
# tar -xzvf apache.tar.gz
# echo "=== Startup Apache ==="
# $TARGET_PATH/apache/bin/startup.sh
# EOF