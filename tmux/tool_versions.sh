#!/bin/sh
# Emit colored tmux status segments for language versions, read from files in
# the current folder (or a parent). File reads + directory stats only — no asdf
# shims, no `lang -v`, no BEAM/app boot — so it stays cheap on every redraw.
#
# Project-scoped: shows a version only when the current dir (or an ancestor)
# pins it. No global fallback — an unrelated folder shows nothing.
#
# Sources:
#   ruby/node/elixir/erlang/python  <- .tool-versions (asdf)
#   rails                           <- Gemfile.lock (locked gem)
#
# A pinned asdf version that isn't actually installed is flagged with a
# trailing "!" (checked via the asdf installs dir, a cheap stat).
#
# Called from tmux.conf status-right; #(...) runs in the server cwd, so the
# pane path must be passed in explicitly (#{pane_current_path}).
#
# Usage: tool_versions.sh <pane_path> <sep> <ruby> <rails> <node> <elixir> <erlang> <python>
# Colors are tmux colour codes (e.g. colour134) from the palette in tmux.conf.

path="$1"; sep="$2"; c_ruby="$3"; c_rails="$4"; c_node="$5"; c_elixir="$6"; c_erlang="$7"; c_python="$8"
asdf_installs="${ASDF_DATA_DIR:-$HOME/.asdf}/installs"

# Walk up from the pane's dir looking for <filename>; print its path or nothing.
find_up() {
    d="$path"
    while [ -n "$d" ] && [ "$d" != "/" ]; do
        [ -f "$d/$1" ] && { printf '%s' "$d/$1"; return; }
        d=$(dirname "$d")
    done
}

tv=$(find_up .tool-versions)
gemlock=$(find_up Gemfile.lock)

# Field 1 is the tool name, field 2 the version (trailing flags/comments ignored).
tv_version() { [ -n "$tv" ] && awk -v k="$1" '$1==k{print $2; exit}' "$tv"; }

# asdf-managed segment: appends "!" when the pinned version isn't installed.
asdf_seg() { # <tool> <Label> <color> <display_version> <raw_version>
    [ -z "$4" ] && return
    mark=""
    [ -d "$asdf_installs/$1/$5" ] || mark="!"
    printf ' #[fg=%s]| #[fg=%s]%s %s%s' "$sep" "$3" "$2" "$4" "$mark"
}

seg() { # <Label> <color> <value>  -- non-asdf source (rails)
    [ -n "$3" ] && printf ' #[fg=%s]| #[fg=%s]%s %s' "$sep" "$2" "$1" "$3"
}

ruby=$(tv_version ruby)
node=$(tv_version nodejs); [ -z "$node" ] && node=$(tv_version node)  # asdf keys it "nodejs"
elixir_raw=$(tv_version elixir); elixir=$(printf '%s' "$elixir_raw" | sed 's/-otp.*//')
erlang=$(tv_version erlang)
python=$(tv_version python)

# Gemfile.lock specs section pins rails as e.g. "    rails (8.1.2)".
rails=""
[ -n "$gemlock" ] && rails=$(awk '/^    rails \(/{gsub(/[()]/,"",$2); print $2; exit}' "$gemlock")

asdf_seg ruby   Ruby   "$c_ruby"   "$ruby"   "$ruby"
seg      Rails  "$c_rails" "$rails"
asdf_seg nodejs Node   "$c_node"   "$node"   "$node"
asdf_seg elixir Elixir "$c_elixir" "$elixir" "$elixir_raw"
asdf_seg erlang Erlang "$c_erlang" "$erlang" "$erlang"
asdf_seg python Python "$c_python" "$python" "$python"
