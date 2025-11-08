#!/bin/bash

SERVICE_PREFIX="csm-"
BASE_HOME_DIR="/home"

for user_home in "$BASE_HOME_DIR"/*; do
        
    if [ ! -d "$user_home" ]; then
        continue
    fi
    
    USER_NAME=$(basename "$user_home")
    APPROVED_DIR="$user_home/service-manager/approved"
    SYSTEMD_USER_DIR="$user_home/.config/systemd/user"
    LOG_FILE="$user_home/service-manager/audit.log"
        
    if [ ! -d "$APPROVED_DIR" ] || [ ! -d "$SYSTEMD_USER_DIR" ]; then
        continue
    fi
    
    USER_UID=$(id -u "$USER_NAME")
    if [ -z "$USER_UID" ]; then
        continue
    fi
    
    export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$USER_UID/bus"
        
    if [ ! -S "/run/user/$USER_UID/bus" ]; then
        echo "User $USER_NAME is not logged in, skipping monitoring." >> "$LOG_FILE"
        continue
    fi
    
    run_user_systemctl() {
        sudo -u "$USER_NAME" DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS systemctl --user "$@"
    }
    
    approved_list=$(ls -1 "$APPROVED_DIR"/*.service 2>/dev/null | xargs -n 1 basename)
    active_list=$(ls -1 "$SYSTEMD_USER_DIR"/*.service 2>/dev/null | xargs -n 1 basename)

    for service in $active_list; do
        # # 1. Skip if it doesn't have the prefix
        # if [[ "$service" != $SERVICE_PREFIX* ]]; then
        #     continue 
        # fi
        
        # 2. If it has the prefix, check the "whitelist"
        if ! echo "$approved_list" | grep -q "^$service$"; then
            echo "$(date): ROOT AUDIT: Detected unauthorized service $service for user $USER_NAME. Removing." | tee -a "$LOG_FILE"
            
            run_user_systemctl stop "$service"
            run_user_systemctl disable "$service"
            
            rm -f "$SYSTEMD_USER_DIR/$service"
        fi
    done
    
    run_user_systemctl daemon-reload

done
