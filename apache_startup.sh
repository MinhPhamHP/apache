#!/bin/bash

APACHE_DIR="/int_disk/pkg/platform/apache"
LOG_DIR="/int_disk/logs/platform/apache"

mkdir -p $LOG_DIR

if [ "$USER" != "minhpv" ]; then
    echo "ERROR: Script only running with user 'minhpv'"
    echo "Current User : $USER"
    exit 1
fi

echo "Starting apache process"
sudo $APACHE_DIR/bin/apachectl start
