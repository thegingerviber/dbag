#!/bin/sh
# Lint and unit tests for dbag. Needs Lua 5.1, luacheck and busted:
#   luarocks --lua-version=5.1 install luacheck
#   luarocks --lua-version=5.1 install busted
set -e
cd "$(dirname "$0")"
echo "== luacheck"
luacheck .
echo "== busted"
busted
