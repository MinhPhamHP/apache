#!/bin/bash

APACHE_DIR="/int_disk/pkg/platform/apache"

if [ "$USER" != "minhpv" ]; then
    echo "ERROR: Script only stopping with user 'minhpv'"
    echo "Current User : $USER"
    exit 1
fi

echo "Stopping apache process"
sudo $APACHE_DIR/bin/apachectl stop
