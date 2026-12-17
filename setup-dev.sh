#!/bin/sh
set -eu
cd "$(dirname "$0")"
docker info >/dev/null
docker compose build web
docker compose run --rm web bash -ec 'bundle install && bin/rails db:prepare'
docker compose up web
