#!/bin/bash
# SessionStart hook for Claude Code sessions.
#
# Cloud sessions (CLAUDE_CODE_REMOTE=true): makes the project's specs and linters runnable. Idempotent and
# non-interactive; the container state is cached after it finishes.
#
# Local sessions (an Orca worker's too, #289): puts .ruby-version's Ruby first on the PATH of the session's
# commands. Orca starts the session with macOS's Ruby 2.6 first, so a bare `ruby` or `bundle` failed with
# "Could not find 'bundler'" (#268's setup fix and #270's hook fix don't reach the model's own commands).
set -euo pipefail

# Prints the path of the nearest .ruby-version: the current folder's, else each parent's, stopping at the
# first folder that holds .git (a file in a linked worktree, a folder otherwise), which is the repository
# root. Prints nothing when there is none. Spec 095 decision 6: the one .ruby-version lives at the
# repository root and the session's folder is its app/, so a bare `[ -f .ruby-version ]` finds nothing
# once the app moves; the lookup must not leave the repository, whose parent folders may hold another's.
find_ruby_version() {
  local d="$PWD"
  while :; do
    if [ -f "$d/.ruby-version" ]; then printf '%s\n' "$d/.ruby-version"; return 0; fi
    if [ -e "$d/.git" ] || [ "$d" = "/" ]; then return 0; fi
    d="$(dirname "$d")"
  done
}

if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  # A local session must never fail here: every step that can go wrong exits 0 and leaves the PATH alone.
  cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
  ruby_version_file="$(find_ruby_version)"
  [ -n "${CLAUDE_ENV_FILE:-}" ] && [ -x script/worktree/with_mise ] && [ -n "$ruby_version_file" ] || exit 0
  wanted="$(tr -d '[:space:]' < "$ruby_version_file" | sed 's/^ruby-//')"
  # Ask script/worktree/with_mise (which knows where mise lives, and drops mise's directories from the PATH
  # so it can put them first) which `ruby` it resolves, and its version, in one call. With --optional, no mise
  # means the session's own ruby, so CI runners, containers and any machine without mise get no change. The
  # version must be .ruby-version's: with_mise strips the session's own mise directories, so a mise that
  # resolves no Ruby for the checkout leaves /usr/bin's, and putting that first would make things worse.
  # MISE_EXEC_AUTO_INSTALL=0: a session start must not wait on a Ruby install (the check then finds no Ruby).
  # Only Ruby's directory is added, not the other tools mise has (node, java): this is the Ruby 2.6 problem,
  # not a toolchain switch.
  found="$(MISE_EXEC_AUTO_INSTALL=0 script/worktree/with_mise --optional sh -c \
    'r=$(command -v ruby) && printf "%s\n" "$r" && "$r" -e "print RUBY_VERSION"' 2>/dev/null || true)"
  mise_ruby="$(printf '%s\n' "$found" | sed -n 1p)"
  [ "$(printf '%s\n' "$found" | sed -n 2p)" = "$wanted" ] || exit 0
  case "$mise_ruby" in /*) ;; *) exit 0 ;; esac
  # The hook runs again on resume and compact; the line is written once, and is safe to source twice. It tests
  # for the directory *first* in the PATH, not anywhere in it: Orca's login shell keeps mise's directories
  # behind /usr/bin (#268), and the session's commands run in a shell whose PATH may differ from this hook's, so
  # a Ruby this hook sees first is not skipped. %q quotes a directory with spaces or shell characters.
  dir="$(dirname "$mise_ruby")"
  line="$(printf 'case ":$PATH:" in :%q:*) ;; *) export PATH=%q:"$PATH" ;; esac' "$dir" "$dir")"
  { grep -qxF "$line" "$CLAUDE_ENV_FILE" 2>/dev/null || echo "$line" >> "$CLAUDE_ENV_FILE"; } 2>/dev/null || true
  exit 0
fi

cd "${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}"

ruby_version_file="$(find_ruby_version)"
if [ -z "$ruby_version_file" ]; then
  echo "No .ruby-version in $PWD or a parent folder up to the repository root; the cloud session can't pick a Ruby." >&2
  exit 1
fi
RUBY_VERSION="$(tr -d '[:space:]' < "$ruby_version_file" | sed 's/^ruby-//')"
export RBENV_ROOT="${RBENV_ROOT:-/opt/rbenv}"
export PATH="$RBENV_ROOT/shims:$RBENV_ROOT/bin:$PATH"

# 1. Ruby. The image's default Ruby is older than .ruby-version, so build the pinned one with rbenv.
if [ ! -x "$RBENV_ROOT/versions/$RUBY_VERSION/bin/ruby" ]; then
  definitions="$RBENV_ROOT/plugins/ruby-build/share/ruby-build"
  build_definition="$RUBY_VERSION"
  if [ ! -e "$definitions/$RUBY_VERSION" ]; then
    # The image's ruby-build can lag behind a new patch release; derive a definition from the closest
    # older one and pin the tarball's checksum (from https://cache.ruby-lang.org/pub/ruby/index.txt).
    case "$RUBY_VERSION" in
      4.0.7) sha256="911ace20f90d068ca0e4dda6d0e4f0f81e52e52f2dd4f4004c721e253412e82d" ;;
      4.0.10) sha256="b53eef3371fa5d3e3b74340edcd015f06d5d8853968d4e539a5264fce41ed9f1" ;;
      *) echo "No ruby-build definition or pinned checksum for Ruby $RUBY_VERSION; update this hook." >&2; exit 1 ;;
    esac
    base="$(ls "$definitions" | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1)"
    build_definition="${TMPDIR:-/tmp}/ruby-build-$RUBY_VERSION"
    sed -E "s|ruby-[0-9.]+\.tar\.gz#[0-9a-f]+|ruby-$RUBY_VERSION.tar.gz#$sha256|; s|ruby-$base|ruby-$RUBY_VERSION|g; s|/ruby/[0-9]+\.[0-9]+/|/ruby/${RUBY_VERSION%.*}/|" \
      "$definitions/$base" > "$build_definition"
  fi
  MAKE_OPTS="-j$(nproc)" RUBY_CONFIGURE_OPTS="--disable-install-doc" \
    "$RBENV_ROOT/plugins/ruby-build/bin/ruby-build" "$build_definition" "$RBENV_ROOT/versions/$RUBY_VERSION"
fi
# .ruby-version names the version "ruby-4.0.10", which is the directory name rbenv looks for.
pinned="$(tr -d '[:space:]' < "$ruby_version_file")"
[ "$pinned" = "$RUBY_VERSION" ] || ln -sfn "$RBENV_ROOT/versions/$RUBY_VERSION" "$RBENV_ROOT/versions/$pinned"
rbenv rehash

# Make the pinned Ruby the one the session's commands use.
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  {
    echo "export RBENV_ROOT=\"$RBENV_ROOT\""
    echo "export PATH=\"$RBENV_ROOT/shims:$RBENV_ROOT/bin:\$PATH\""
  } >> "$CLAUDE_ENV_FILE"
fi

# 2. Gems (prefer install over a frozen install: the cached container reuses what is already there).
bundle check >/dev/null 2>&1 || bundle install

# 3. OCR engine (checksum-verified, ignored by git; the scanner specs fail without it).
bin/fetch-ocr-engine

# 4. Databases (development and test).
bin/rails db:prepare
[ ! -f db/schema.rb ] || bin/rails db:test:prepare
