#!/bin/bash

if [ -z "$HOME" ]; then
    echo "ERROR: Unable to determine HOME directory." >&2
    exit 1
fi

SERVICE_PREFIX="csm-"
BASE_DIR="$HOME/service-manager"
PENDING_DIR="$BASE_DIR/pending"
APPROVED_DIR="$BASE_DIR/approved"
REJECTED_DIR="$BASE_DIR/rejected"
KEYS_DIR="$BASE_DIR/keys"
SYSTEMD_USER_DIR="$HOME/.config/systemd/user"

CA_CERT="$KEYS_DIR/ca.crt"

mkdir -p "$PENDING_DIR" "$APPROVED_DIR" "$REJECTED_DIR" "$KEYS_DIR" "$SYSTEMD_USER_DIR"

if [ ! -f "$CA_CERT" ]; then
    echo "WARNING: Root CA file not found at $CA_CERT. Unable to verify." >&2
fi

for service_file in "$PENDING_DIR"/*.service; do
    [ -e "$service_file" ] || continue

    filename=$(basename "$service_file")
    sig_file="${service_file}.sig"
    cert_file="${service_file}.crt"

    echo "Processing: $filename"

    # Check prefix
    if [[ "$filename" != $SERVICE_PREFIX* ]]; then
        echo "ERROR: $filename does not have prefix '$SERVICE_PREFIX'. Rejected."
        mv "$service_file" "$REJECTED_DIR/"
        continue
    fi

    # Check required files
    if [ ! -f "$sig_file" ] || [ ! -f "$cert_file" ]; then
        echo "ERROR: Missing .sig or .crt file for $filename. Rejected."
        [ -f "$service_file" ] && mv "$service_file" "$REJECTED_DIR/"
        [ -f "$sig_file" ] && mv "$sig_file" "$REJECTED_DIR/"
        [ -f "$cert_file" ] && mv "$cert_file" "$REJECTED_DIR/"
        continue
    fi

    # Verify trust chain (Is the certificate trusted by the CA?)
    if ! openssl verify -CAfile "$CA_CERT" "$cert_file" &>/dev/null; then
        echo "ERROR: Certificate $cert_file is not trusted by the CA. Rejected."
        mv "$service_file" "$REJECTED_DIR/" && mv "$sig_file" "$REJECTED_DIR/" && mv "$cert_file" "$REJECTED_DIR/"
        continue
    fi

    # Verify signature (Does the signature match the service?)
    signer_pubkey=$(openssl x509 -in "$cert_file" -pubkey -noout)
    if ! openssl dgst -sha256 -verify <(echo "$signer_pubkey") -signature "$sig_file" "$service_file" &>/dev/null; then
        echo "ERROR: Invalid signature for $filename. Rejected."
        mv "$service_file" "$REJECTED_DIR/" && mv "$sig_file" "$REJECTED_DIR/" && mv "$cert_file" "$REJECTED_DIR/"
        continue
    fi
    
    echo "SUCCESS: $filename is valid."

    # Copy to Systemd
    cp "$service_file" "$SYSTEMD_USER_DIR/"

    # Copy to the whitelist (for Root Audit)    
    mv "$service_file" "$APPROVED_DIR/"
    mv "$sig_file" "$APPROVED_DIR/"
    mv "$cert_file" "$APPROVED_DIR/"
    
    echo "Activating service $filename..."
    systemctl --user daemon-reload
    systemctl --user enable --now "$filename"
    echo "Service $filename has been activated."

done
