#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

DO_SYNC=false
DO_RESTART=false
for arg in "$@"; do
    case "$arg" in
        --upstream|--sync) DO_SYNC=true ;;
        --restart) DO_RESTART=true ;;
    esac
done

if $DO_SYNC; then
    echo "==> Upstream güncellemeleri çekiliyor (DayDve/FancyTasksNG)..."
    git fetch upstream
    UPSTREAM_BRANCH="$(git remote show upstream 2>/dev/null | sed -n '/HEAD branch/s/.*: //p')"
    UPSTREAM_BRANCH="${UPSTREAM_BRANCH:-main}"
    git merge "upstream/${UPSTREAM_BRANCH}" --no-edit
    if command -v xgettext >/dev/null 2>&1; then
        echo "==> Yeni çeviri dizgileri taranıyor..."
        ./tools/extract_messages.sh || true
    fi
fi

echo "==> Türkçe çeviri doğrulanıyor ve derleniyor..."
msgfmt --check --statistics -o /tmp/fancytasksng-tr-check.mo tools/translate/languages/tr.po
rm -f /tmp/fancytasksng-tr-check.mo
./tools/compile_messages.sh

echo "==> Plasmoid ve Türkçe dil dosyası sisteme kuruluyor..."
DOMAIN="plasma_applet_io.github.daydve.fancytasksng"
PLASMOID_DIR="$HOME/.local/share/plasma/plasmoids/io.github.daydve.fancytasksng"
MO_SRC="$REPO_DIR/package/contents/locale/tr/LC_MESSAGES/${DOMAIN}.mo"

# Plasmoid güncelle/kur
if [[ -d "$PLASMOID_DIR" ]]; then
    kpackagetool6 -t Plasma/Applet --upgrade "$REPO_DIR/package" >/dev/null 2>&1 || {
        rm -rf "$PLASMOID_DIR"
        kpackagetool6 -t Plasma/Applet --install "$REPO_DIR/package"
    }
else
    kpackagetool6 -t Plasma/Applet --install "$REPO_DIR/package"
fi

# Hem plasmoid içi hem kullanıcı yerel dizinine .mo kur
install -Dm644 "$MO_SRC" "$PLASMOID_DIR/contents/locale/tr/LC_MESSAGES/${DOMAIN}.mo"
install -Dm644 "$MO_SRC" "$HOME/.local/share/locale/tr/LC_MESSAGES/${DOMAIN}.mo"

echo "==> Kurulum tamamlandı!"
if $DO_RESTART; then
    echo "==> plasmashell yeniden başlatılıyor..."
    systemctl --user restart plasma-plasmashell.service
fi
