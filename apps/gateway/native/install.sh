#!/bin/sh
set -eu
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 077
unit=/etc/systemd/system/gateway.service
bin=/usr/local/bin/gateway
data=/var/lib/rtc-gateway
user=rtc-gateway
marker='# Managed by Streamly Gate'
die() { echo "$*" >&2; exit 1; }

[ -d /run/systemd/system ] && command -v systemctl >/dev/null ||
    die 'Instalasi memerlukan Linux dengan systemd aktif.'
if [ -e "$unit" ] || [ -L "$unit" ]; then
    [ ! -L "$unit" ] && [ -f "$unit" ] && grep -Fxq -e "$marker" -e "# Managed by BloodRTC Gateway" "$unit" ||
        die "Unit lain sudah ada di $unit."
else
    for path in "$bin" "$data" /run/systemd/system/gateway.service /usr/local/lib/systemd/system/gateway.service /usr/lib/systemd/system/gateway.service /lib/systemd/system/gateway.service; do
        if [ -e "$path" ] || [ -L "$path" ]; then die "Lokasi sudah digunakan: $path"; fi
    done
    if id "$user" >/dev/null 2>&1; then die "Akun $user sudah digunakan."; fi
    if [ -e gateway-cert.pem ] || [ -e gateway-key.pem ]; then
        [ -f gateway-cert.pem ] && [ -f gateway-key.pem ] || die 'Pasangan TLS tidak lengkap.'
    fi
fi

[ -d /usr/local/bin ] || install -d -m 755 /usr/local/bin
tmpbin=$(mktemp /usr/local/bin/.gateway.XXXXXX)
tmpunit=
stage=
setup=
trap 'rm -f "$tmpbin" "$tmpunit"; if [ -n "$stage" ]; then rm -rf "$stage"; fi; if [ -n "$setup" ]; then rm -rf "$setup"; fi' EXIT
tmpunit=$(mktemp /etc/systemd/system/.gateway.XXXXXX)
install -m 755 "$1" "$tmpbin"
cat > "$tmpunit" <<'UNIT'
# Managed by Streamly Gate
[Unit]
Description=Streamly Gate
Wants=network-online.target
After=network-online.target

[Service]
Type=exec
User=rtc-gateway
WorkingDirectory=/var/lib/rtc-gateway
EnvironmentFile=-/etc/rtc-gateway.env
ExecStart=/usr/local/bin/gateway serve
Restart=on-failure
RestartSec=10s
UMask=0077
NoNewPrivileges=yes
PrivateTmp=yes
ProtectHome=yes
ProtectSystem=strict
ReadWritePaths=/var/lib/rtc-gateway

[Install]
WantedBy=multi-user.target
UNIT
chmod 644 "$tmpunit"

create_admin() {
    setup=$(mktemp -d /var/lib/.gateway-setup.XXXXXX)
    (cd "$setup" && "$tmpbin" init-admin)
}

# Import only on first installation. Never overwrite service state on upgrades.
if [ ! -e "$unit" ]; then
    stage=$(mktemp -d /var/lib/.rtc-gateway.XXXXXX)
    for file in gateway-cert.pem gateway-key.pem gateway-admin gateway-users.json gateway-hosts.json gateway-hosts.json.identity gateway-hosts.json.preferences; do
        [ ! -L "$file" ] || die "Symlink ditolak: $file"
        if [ -e "$file" ]; then
            [ -f "$file" ] || die "Berkas tidak valid: $file"
            install -m 600 "$file" "$stage/$file"
        fi
    done
    if [ ! -f "$stage/gateway-admin" ]; then
        create_admin
        mv "$setup/gateway-admin" "$stage/"
    fi
    useradd --system --no-create-home --home-dir "$data" --shell /usr/sbin/nologin "$user"
    chown -R "$user" "$stage"
    mv -T "$stage" "$data"
    stage=
elif [ ! -f "$data/gateway-admin" ]; then
    create_admin
    chown "$user" "$setup/gateway-admin"
    mv -nT "$setup/gateway-admin" "$data/gateway-admin"
fi
mv -Tf "$tmpbin" "$bin"
mv -Tf "$tmpunit" "$unit"
systemctl daemon-reload
systemctl enable gateway.service
systemctl restart gateway.service
systemctl is-active --quiet gateway.service
echo 'gateway.service aktif dan diaktifkan saat boot.'
echo 'Log: journalctl -u gateway.service -n 30'
