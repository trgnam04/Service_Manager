#!/bin/bash

LOGFILE="/home/trgnam04/my_service.log"

echo "=== Service started at $(date) ===" >> "$LOGFILE"

while true; do
    echo "Service is running at $(date)" >> "$LOGFILE"
    sleep 5
done
