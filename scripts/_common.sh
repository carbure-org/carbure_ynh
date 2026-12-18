#!/bin/bash

#=================================================
# COMMON VARIABLES AND CUSTOM HELPERS
#=================================================

# woob version tested by Carbure (WOOB_VERSION of its docker/Dockerfile)
woob_version="3.7"

# Python packages required by some bank modules, that woob does not install itself
woob_packages="curl_cffi>=0.7 python-jose chompjs schwifty pycryptodomex"

# Key that encrypts the bank credentials kept by woob (Carbure #532). It lives outside
# the data directory: a copy of $data_dir (snapshot, stolen disk) holds no usable credential
secret_key_file="/etc/$app/secret_key"

# Write the key from the app setting secret_key, generated the first time (install, upgrade
# from a package without it, restore of an older backup). A key left by an install removed
# without --purge is reused: the credentials kept in its data directory stay readable.
# The app user reads it (PHP-FPM and woob, through CARBURE_SECRET_KEY_FILE), never writes it.
_secret_key_setup() {
    local secret_key
    secret_key=$(ynh_app_setting_get --key=secret_key)
    if [ -z "$secret_key" ] && [ -s "$secret_key_file" ]; then
        secret_key=$(cat "$secret_key_file")
    fi
    if [ -z "$secret_key" ]; then
        secret_key=$(ynh_string_random --length=64)
    fi
    ynh_app_setting_set --key=secret_key --value="$secret_key"

    mkdir -p "/etc/$app"
    chown "root:$app" "/etc/$app"
    chmod 750 "/etc/$app"
    (umask 077; printf '%s\n' "$secret_key" > "$secret_key_file")
    chown "root:$app" "$secret_key_file"
    chmod 640 "$secret_key_file"

    # woob decrypts a credential with tools/carbure-secret.php, whose shebang finds php
    # without the PATH of the shell (PHP-FPM clears the environment): /bin or /usr/bin
    if ! env -i /usr/bin/env php -r 'exit(function_exists("sodium_crypto_secretbox") ? 0 : 1);' > /dev/null 2>&1; then
        ynh_print_warn "No php command with the sodium extension in /usr/bin: woob will not read the encrypted bank credentials"
    fi
}

# Build the woob virtualenv, only when woob, its packages or Python changed (slow)
_woob_install() {
    local wanted
    wanted="$woob_version $woob_packages python$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
    if [ -x "$install_dir/woob/bin/woob" ] && [ "$(ynh_app_setting_get --key=woob_built)" = "$wanted" ]; then
        ynh_print_info "woob $woob_version is already installed"
        return 0
    fi

    ynh_print_info "Installing woob $woob_version (bank synchronization), this takes a few minutes..."
    ynh_safe_rm "$install_dir/woob"
    ynh_exec_as_app python3 -m venv "$install_dir/woob"
    ynh_exec_as_app "$install_dir/woob/bin/pip" install --quiet --no-cache-dir --upgrade "pip>=26.1.2" "setuptools>=78.1.1"
    # shellcheck disable=SC2086
    ynh_exec_as_app "$install_dir/woob/bin/pip" install --quiet --no-cache-dir "woob==$woob_version" $woob_packages
    ynh_exec_as_app "$install_dir/woob/bin/python" -c "import curl_cffi, lxml.etree, woob, jose, chompjs, schwifty, Cryptodome"
    ynh_app_setting_set --key=woob_built --value="$wanted"
}

# Update the bank modules of woob. Without a trusted keyring yet, Carbure trusts the
# official one if it matches the keyring it pins (tools/woob-trust.php). Never fatal.
_woob_update() {
    if [ -z "$(ls -A "$data_dir/woob/.local/share/woob/keyrings" 2>/dev/null)" ]; then
        ynh_exec_as_app env CARBURE_SECRET_KEY_FILE="$secret_key_file" "php$php_version" "$install_dir/tools/woob-trust.php" < /dev/null > /dev/null 2>&1 \
            || ynh_print_warn "The woob repository is not trusted yet: confirm its fingerprint from the Accounts page of Carbure (update the bank modules)"
        return 0
    fi
    ynh_exec_as_app env HOME="$data_dir/woob" CARBURE_SECRET_KEY_FILE="$secret_key_file" "$install_dir/woob/bin/woob" config update < /dev/null \
        || ynh_print_warn "The bank modules of woob could not be updated: update them from the Accounts page of Carbure"
}
