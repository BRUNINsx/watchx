#!/bin/bash
# Baixa o acervo CC0 do MakeHuman usado pelo voluntário para MH_DIR (padrão ~/.cache/tombo_mh).
set -e
D="${MH_DIR:-$HOME/.cache/tombo_mh}"; mkdir -p "$D/mpfb" "$D/p"
P=https://files.makehumancommunity.org/asset_packs
curl -fsSL -o "$D/mpfb2.zip" https://codeload.github.com/makehumancommunity/mpfb2/zip/refs/heads/master
unzip -qo "$D/mpfb2.zip" -d "$D/mpfb"
pacote() { curl -fsSL -o "$D/$1.zip" "$2" && unzip -qo "$D/$1.zip" -d "$D/p/$1"; }
pacote sys "$P/makehuman_system_assets/makehuman_system_assets_cc0.zip"
for n in hair01 shirts01 pants01 shoes01 hats01 glasses01 eyebrows01 eyelashes01; do pacote $n "$P/$n/${n}_cc0.zip"; done
pacote faceunits01 https://files.makehumancommunity.org/functional/faceunits01.zip
