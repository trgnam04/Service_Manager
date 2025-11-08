#!/bin/bash

# This is the wrapper script invoked by the user
# It will call the logic (process) script with the user's privileges
LOGIC_SCRIPT_PATH="/usr/local/lib/csm/process_services.sh"

if [ ! -f "$LOGIC_SCRIPT_PATH" ]; then
    echo "ERROR: Service Manager processing script not found." >&2
    exit 1
fi

case "$1" in
    update)
        echo "Executing 'update' as user $USER..."
        # Run the logic script
        /bin/bash "$LOGIC_SCRIPT_PATH"
        echo "'update' process completed."
        ;;
    help|""|*)
        echo "Usage: service-manager [command]"
        echo ""
        echo "Commands:"
        echo "  update   Scan the 'pending' directory and activate valid signed services."
        echo "  help     Display help."
        ;;
esac
