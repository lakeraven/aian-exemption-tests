#!/usr/bin/env bash
# Copyright 2026 Lakeraven, LLC
# SPDX-License-Identifier: Apache-2.0

# Run the AI/AN exclusion behavior suite against OSCER.
#
#   OSCER_APP=/path/to/oscer/reporting-app bin/run oscer [extra cucumber args]
#
# What it does (nothing is written into OSCER's repo except Rails' own
# tmp/ and log/ files that booting the test environment creates):
#   1. Builds a runner bundle in $WORK from adapters/oscer/Gemfile (OSCER's Gemfile + cucumber).
#   2. Starts local Postgres if it is down and creates a CREATEDB-only role (random
#      password per run) + a separate test DB. AIAN_DB_CLEANUP=1 drops both after.
#   3. Loads OSCER's db/schema.rb into that DB (RAILS_ENV=test).
#   4. Runs cucumber from OSCER's Rails root with our features/, support and step
#      definitions loaded by path (-r). Our files are never copied into OSCER.
set -euo pipefail

CALLER_PWD="$PWD"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
: "${OSCER_APP:?set OSCER_APP to the oscer/reporting-app directory}"
OSCER_APP="$(cd "$OSCER_APP" && pwd)"
WORK="${WORK:-${XDG_CACHE_HOME:-$HOME/.cache}/aian-behavior-oscer}"
DB_USER="${AIAN_DB_USER:-aian_behavior}"
DB_PASS="${AIAN_DB_PASS:-$(openssl rand -hex 16)}"
# A new database for every run, named at random, holding a random token the
# adapter must find before it touches anything. It is dropped when the run ends.
RUN_TOKEN="$(openssl rand -hex 16)"
DB_NAME="aian_suite_$(openssl rand -hex 6)"

# These are interpolated into SQL, so only plain identifiers and an
# alphanumeric password are accepted.
[[ "$DB_USER" =~ ^[a-z_][a-z0-9_]*$ && "$DB_NAME" =~ ^[a-z_][a-z0-9_]*$ ]] \
  || { echo "AIAN_DB_USER must match [a-z_][a-z0-9_]*" >&2; exit 2; }
[[ "$DB_PASS" =~ ^[A-Za-z0-9]+$ ]] || { echo "AIAN_DB_PASS must be alphanumeric" >&2; exit 2; }

# The Gemfile in $WORK is Ruby that bundler executes, so $WORK must be a real
# directory owned by this user and closed to everyone else.
mkdir -p -m 700 "$WORK"
if [ -L "$WORK" ] || [ ! -O "$WORK" ]; then
  echo "$WORK must be a directory you own, not a symlink" >&2; exit 2
fi
chmod 700 "$WORK"
cp "$HERE/adapters/oscer/Gemfile" "$WORK/Gemfile"
cp "$OSCER_APP/Gemfile.lock" "$WORK/Gemfile.lock"

export BUNDLE_GEMFILE="$WORK/Gemfile"
export BUNDLE_WITHOUT="production"
export OSCER_APP
export RAILS_ENV=test
export AIAN_DB_NAME="$DB_NAME" AIAN_RUN_TOKEN="$RUN_TOKEN"
# The password reaches libpq through PGPASSWORD (exported after the role is
# set up), never through the URL or a command line.
export DATABASE_URL="postgres://${DB_USER}@127.0.0.1:5432/${DB_NAME}"
export AIAN_ENGINE="${AIAN_ENGINE:-oscer}"

bundle check >/dev/null 2>&1 || bundle install --jobs 8

# --- Postgres -------------------------------------------------------------
if ! pg_isready -h 127.0.0.1 -p 5432 >/dev/null 2>&1; then
  if command -v pg_ctlcluster >/dev/null; then
    pg_ctlcluster "$(pg_lsclusters -h | awk 'NR==1{print $1}')" main start
  else
    echo "Postgres is not running on 127.0.0.1:5432; start it and re-run." >&2
    exit 2
  fi
fi
# AIAN_PG_AS_SELF=1: run psql as the current user (e.g. Homebrew Postgres on macOS, no "postgres" OS user).
as_pg() {
  if [ -n "${AIAN_PG_AS_SELF:-}" ]; then sh -c "$1"
  elif [ "$(id -u)" = 0 ]; then su postgres -c "$1"
  else sudo -u postgres sh -c "$1"; fi
}
# Drop this run's database however the run ends, including on error.
trap 'as_pg "psql -c \"DROP DATABASE IF EXISTS ${DB_NAME}\"" >/dev/null 2>&1 || true' EXIT
# Least privilege: the suite only needs to create and load its own database
# (OSCER's schema enables plpgsql only), so the role gets CREATEDB and nothing
# more. The password is random per run unless AIAN_DB_PASS is set, so an
# existing role is re-keyed to this run's password and demoted if an earlier
# run made it a superuser.
# The statement goes to psql on stdin, so the password is not in any process's arguments.
if as_pg "psql -tAc \"SELECT 1 FROM pg_roles WHERE rolname='${DB_USER}'\"" | grep -q 1; then
  VERB=ALTER
else
  VERB=CREATE
fi
as_pg "psql -q -v ON_ERROR_STOP=1" >/dev/null <<SQL
${VERB} ROLE ${DB_USER} LOGIN CREATEDB NOSUPERUSER PASSWORD '${DB_PASS}';
SQL
export PGPASSWORD="$DB_PASS"

cd "$OSCER_APP"
bundle exec ruby bin/rails db:create db:schema:load >/dev/null
psql -q -v ON_ERROR_STOP=1 "postgres://${DB_USER}@127.0.0.1:5432/${DB_NAME}" >/dev/null <<SQL
CREATE TABLE aian_suite_marker (token text NOT NULL);
INSERT INTO aian_suite_marker (token) VALUES ('${RUN_TOKEN}');
SQL

# --- Cucumber -------------------------------------------------------------
# Feature paths given on the command line are resolved from where you ran the
# script; with none, the whole suite runs.
ARGS=(); HAS_PATH=0
for a in "$@"; do
  if [ -e "$CALLER_PWD/$a" ]; then ARGS+=("$(cd "$CALLER_PWD" && realpath "$a")"); HAS_PATH=1
  elif [ -e "$a" ]; then ARGS+=("$(realpath "$a")"); HAS_PATH=1
  else ARGS+=("$a"); fi
done
[ "$HAS_PATH" = 1 ] || ARGS+=("$HERE/features")

CUCUMBER_BIN="$(bundle exec ruby -e 'print Gem.bin_path("cucumber", "cucumber")')"
set +e
bundle exec ruby "$CUCUMBER_BIN" \
  -r "$HERE/features/support" \
  -r "$HERE/features/step_definitions" \
  --format pretty --no-color \
  --format json --out "$WORK/results.json" \
  "${ARGS[@]}"
RC=$?
set -e

# The EXIT trap drops the run's database. AIAN_DB_CLEANUP=1 also drops the role.
if [ -n "${AIAN_DB_CLEANUP:-}" ]; then
  as_pg "psql -c \"DROP DATABASE IF EXISTS ${DB_NAME}\"" >/dev/null || true
  as_pg "psql -c \"DROP ROLE IF EXISTS ${DB_USER}\"" >/dev/null || true
fi
exit "$RC"
