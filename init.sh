#!/usr/bin/env bash
# Lance Jekyll en local avec régénération et rechargement automatique du navigateur
set -euo pipefail

if (( EUID == 0 )); then
  echo "Lancez ./init.sh sans sudo : Ruby appartient à votre utilisateur." >&2
  exit 1
fi
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
export PATH="$HOME/.rbenv/shims:$HOME/.rbenv/bin:$PATH"
if ! command -v ruby >/dev/null || ! command -v bundle >/dev/null; then
  echo "Ruby/Bundler introuvables. Vérifiez votre installation rbenv." >&2
  exit 1
fi
ruby --version
bundle --version
bundle config set --local path vendor/bundle

# Jekyll surveille déjà les pages, données et assets, mais ne relit jamais
# _config.yml ni le Gemfile à chaud : pour eux, il faut redémarrer le serveur.
config_state() { stat -c %Y _config.yml Gemfile 2>/dev/null || true; }

server_pid=""
stop_server() {
  [[ -n $server_pid ]] || return 0
  kill -INT "$server_pid" 2>/dev/null || true # INT : arrêt propre, comme Ctrl+C
  wait "$server_pid" 2>/dev/null || true
  server_pid=""
}
trap stop_server EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

while true; do
  state=$(config_state)
  bundle check || bundle install
  printf '\nAperçu : http://localhost:4000/ — arrêt avec Ctrl+C\n'
  bundle exec jekyll serve --host 127.0.0.1 --livereload "$@" &
  server_pid=$!

  while [[ $(config_state) == "$state" ]]; do
    if ! kill -0 "$server_pid" 2>/dev/null; then
      wait "$server_pid" # propage l'erreur de Jekyll (port occupé, YAML invalide…)
      exit
    fi
    sleep 1
  done

  printf '\nConfiguration modifiée : redémarrage de Jekyll…\n'
  stop_server
done
