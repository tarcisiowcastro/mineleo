#!/bin/sh
set -e

WORLD_DIR=/luanti/world
WORLD_MT="$WORLD_DIR/world.mt"
MODS="creatura animalia biofuel priviledges_manager unified_inventory mob_spawn_panel cg_plus tree_thinner decor_api craft_ingredients modern edit_skin automobiles_lib automobiles_beetle automobiles_buggy automobiles_catrelle automobiles_coupe automobiles_delorean automobiles_motorcycle automobiles_roadster automobiles_trans_am automobiles_vespa river_flow agua_regional correnteza xcompat travelnet turbo_fly mobs mobs_monster dmobs visual_harm_1ndicators worldedit worldedit_commands worldedit_gui worldedit_purge worldedit_shortcommands worldedit_brush airutils steampunk_blimp ww1_planes_lib albatros_d5 sopwith_f1_camel discovery_maps elevator serialize_lib advtrains advtrains_train_track advtrains_freight_train math_isfinite_polyfill areas working_villages building_sign handle_schematics cottages mg_villages mobs_animal village_populate cerebro_npc xdecor plutoniumships mundo_vivo no_lava pickaxe_only always_day trilho_cmd escavacao piso_escorregadio multidecor_fix pova other_worlds gravidade_painel ethereal planetas teleportes ajustes_inventario moreblocks ambience awards hangglider bike supercub hidroplane mobs_npc castle_masonry castle_gates castle_lighting castle_shields castle_storage anvil castle_farming castle_weapons crafting_bench orbs_of_time ropes mypaths christmastree size_editer tamanho_jogador modlib character_anim pescaria garrafa_tesouro painel_mineleo noite_perigosa unifieddyes ilights simple_streetlights odw lsw dsw lanterns summer mt_expansion colored_concrete x_clay herbs bench_n_stuff catalogo terreno_plano player_monoids lighting_monoid climate_api regional_weather clima_mineleo vida_comida mods_removidos 3d_armor 3d_armor_ui 3d_armor_stand shields wieldview armor_admin armor_wood armor_cactus armor_steel armor_bronze armor_diamond armor_gold armor_mithril armor_crystal armor_nether armor_leather armor_woven 3d_armor_gloves_redo speed_boots controls offhand wielded_light montaria cercas i3 i3_mineleo montar_padrao"

mkdir -p "$WORLD_DIR"
touch "$WORLD_MT"

# A brand-new world.mt has no gameid, and unlike most other fields
# minetestserver has no fallback for it -- it just refuses to start
# ("Game [] could not be found"). Only set it if missing so we never
# clobber an existing world's value.
if ! grep -q "^gameid = " "$WORLD_MT"; then
  printf 'gameid = minetest\n' >> "$WORLD_MT"
fi

# Strip every load_mod_* line first (not just ones for mods still in
# $MODS) so a mod removed from this list doesn't linger as a stale
# "could not be found" entry, then set exactly the current list.
sed -i '/^load_mod_/d' "$WORLD_MT"
for mod in $MODS; do
  printf 'load_mod_%s = true\n' "$mod" >> "$WORLD_MT"
done

# minetestserver only scans /root/.minetest/mods for global mods; it has no
# flag to point it at another path, so link our bind-mounted /luanti/mods in.
# O Luanti novo pode usar ~/.luanti: as duas pastas sao a mesma.
mkdir -p /root/.minetest
ln -sfn /luanti/mods /root/.minetest/mods
[ -e /root/.luanti ] || ln -s /root/.minetest /root/.luanti

# Jogo base: o mundo usa "gameid = minetest" (nome do 5.6 do Debian). No
# Luanti novo o pacote instala a pasta como minetest_game; se nao existir
# um jogo com o nome que o mundo pede, cria um atalho com esse nome.
GAMEID=$(sed -n 's/^gameid[[:space:]]*=[[:space:]]*//p' "$WORLD_MT" | tail -1)
GAME_DIRS="/usr/share/games/luanti/games /usr/share/luanti/games /usr/share/games/minetest/games /usr/share/minetest/games /root/.minetest/games"
found=""
for d in $GAME_DIRS; do
  if [ -d "$d/$GAMEID" ]; then found="$d/$GAMEID"; fi
done
if [ -z "$found" ]; then
  for d in $GAME_DIRS; do
    for g in minetest_game minetest; do
      if [ -z "$found" ] && [ -f "$d/$g/game.conf" ]; then found="$d/$g"; fi
    done
  done
  if [ -n "$found" ]; then
    mkdir -p /root/.minetest/games
    ln -sfn "$found" "/root/.minetest/games/$GAMEID"
    echo "jogo base: $GAMEID -> $found"
  else
    echo "AVISO: jogo base '$GAMEID' nao encontrado em: $GAME_DIRS"
  fi
fi

# Binario do servidor: luantiserver no Luanti novo, minetestserver no antigo.
SERVER_BIN=""
for b in /usr/games/luantiserver /usr/bin/luantiserver /usr/games/minetestserver /usr/bin/minetestserver; do
  if [ -z "$SERVER_BIN" ] && [ -x "$b" ]; then SERVER_BIN="$b"; fi
done

# Textura enviada pelo servidor (textures/server, baixada pelo
# install-mods.sh): o Luanti le <usuario>/textures/server com prioridade
# sobre as texturas do jogo e dos mods.
mkdir -p /luanti/textures
ln -sfn /luanti/textures /root/.minetest/textures

# noite_perigosa precisa de dano ligado (o mod impede que alguem morra:
# a vida para em 1) e de monstros permitidos. minetest.conf e um arquivo
# montado (bind mount), entao reescreve o conteudo sem trocar o arquivo.
CONF=/luanti/minetest.conf
if [ -f "$CONF" ]; then
  TMP=$(mktemp)
  grep -v -e '^[[:space:]]*enable_damage[[:space:]]*=' \
          -e '^[[:space:]]*only_peaceful_mobs[[:space:]]*=' \
          -e '^[[:space:]]*enable_pvp[[:space:]]*=' \
          -e '^[[:space:]]*moreblocks\.stairsplus_in_creative_inventory[[:space:]]*=' \
          -e '^[[:space:]]*regional_weather_snow_griefing[[:space:]]*=' \
          -e '^[[:space:]]*climate_api_damage[[:space:]]*=' \
          -e '^[[:space:]]*clothing_enable_craft[[:space:]]*=' \
          -e '^[[:space:]]*offhand_key[[:space:]]*=' "$CONF" > "$TMP" || true
  printf 'enable_damage = true\nonly_peaceful_mobs = false\nenable_pvp = false\n' >> "$TMP"
  # As ~50 formas (degrau, laje, rampa...) de cada bloco do More Blocks
  # lotavam o inventario (200+ paginas no celular). Continuam existindo e
  # saem da Serra Circular.
  printf 'moreblocks.stairsplus_in_creative_inventory = false\n' >> "$TMP"
  # Neve do Regional Weather: empilha camadas no chao e em cima das coisas,
  # mas sem destruir plantacoes.
  printf 'regional_weather_snow_griefing = false\n' >> "$TMP"
  # Clima nao tira vida (granizo e tempestade de areia machucavam).
  printf 'climate_api_damage = false\n' >> "$TMP"
  # Roupas sem as maquinas de tecer/tingir (pediriam o mod appliances).
  printf 'clothing_enable_craft = false\n' >> "$TMP"
  # Mao 2 troca no Z (zoom): aux1 (E) e correr e o atalho Shift+E do painel.
  printf 'offhand_key = zoom\n' >> "$TMP"
  # Configuracoes salvas pelo painel (world/painel.conf) vencem as daqui.
  PAINEL="$WORLD_DIR/painel.conf"
  if [ -f "$PAINEL" ]; then
    awk 'NR==FNR { if ($0 ~ /^[[:space:]]*[^#[:space:]].*=/) { k=$0; sub(/[[:space:]]*=.*/, "", k);
                     sub(/^[[:space:]]+/, "", k); keys[k]=1 }; next }
         { k=$0; sub(/[[:space:]]*=.*/, "", k); sub(/^[[:space:]]+/, "", k); if (!(k in keys)) print }' \
      "$PAINEL" "$TMP" > "$TMP.p"
    grep -E '^[[:space:]]*[^#[:space:]].*=' "$PAINEL" >> "$TMP.p" || true
    mv "$TMP.p" "$TMP"
  fi
  cat "$TMP" > "$CONF"
  rm -f "$TMP"
fi

# Textura do servidor: montada a cada inicio a partir do pacote completo,
# conforme o painel. mineleo.textura = false desliga (todo mundo ve a textura
# padrao); mineleo.textura_agua_original = false usa a agua do pacote.
# Pele (character.png) e screenshot sempre originais (Edit Skin).
conf_val() {
  grep -E "^[[:space:]]*$1[[:space:]]*=" "$CONF" 2>/dev/null | tail -1 \
    | sed 's/^[^=]*=[[:space:]]*//; s/[[:space:]]*$//'
}
PACK=/luanti/textures/pacote_drummyfish
SERVER_TX=/luanti/textures/server
if [ -d "$PACK" ]; then
  rm -rf "${SERVER_TX:?}"
  if [ "$(conf_val 'mineleo\.textura')" != "false" ]; then
    mkdir -p "$SERVER_TX"
    cp "$PACK"/*.png "$SERVER_TX"/ || true
    rm -f "$SERVER_TX/character.png" "$SERVER_TX/screenshot.png"
    if [ "$(conf_val 'mineleo\.textura_agua_original')" != "false" ]; then
      rm -f "$SERVER_TX"/default_water*.png "$SERVER_TX"/default_river_water*.png
    fi
    echo "textura: $(ls "$SERVER_TX" | wc -l) arquivos"
  else
    echo "textura do servidor desligada (mineleo.textura = false)"
  fi
fi

echo "servidor: ${SERVER_BIN:-nao encontrado}"
exec "${SERVER_BIN:-/usr/games/minetestserver}" --config /luanti/minetest.conf
