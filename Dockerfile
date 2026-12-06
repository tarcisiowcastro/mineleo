FROM debian:forky-slim

# Luanti 5.15 (Debian testing "forky"). O bookworm so tinha o 5.6.1.
# luanti-game-minetest e o jogo base (minetest_game), que no 5.6 vinha
# dentro do pacote do servidor.
RUN apt-get update && apt-get install -y --no-install-recommends \
        luanti-server \
        luanti-game-minetest \
        ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /luanti

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

VOLUME ["/luanti/world", "/luanti/mods"]
EXPOSE 30000/udp

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
