#!/usr/bin/env bash
# Wane verification helper. It writes only under .verify/ and never touches the game's folders.
#   verify.sh offline   syntax check, every test file against a fake client, and the release zip's contents
#   verify.sh doctor    will the game load this checkout as it stands?
#   verify.sh state     the settings the game last wrote, one sorted line per value
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../../.." && pwd)"
GAME="${WANE_GAME_DIR:-$HOME/Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_}"
EVIDENCE="$ROOT/.verify"

account_dir() {
    # the one account folder under WTF/Account; SavedVariables next to it is not an account
    local found=()
    for dir in "$GAME"/WTF/Account/*/; do
        [[ -d "${dir}SavedVariables" ]] && found+=("${dir%/}")
    done
    if [[ ${#found[@]} -ne 1 ]]; then
        echo "expected one account under $GAME/WTF/Account, found ${#found[@]}; set WANE_ACCOUNT_DIR" >&2
        return 1
    fi
    echo "${found[0]}"
}

saved_file() {
    local account
    account="${WANE_ACCOUNT_DIR:-$(account_dir)}" || return 1
    echo "$account/SavedVariables/Wane.lua"
}

game_running() { pgrep -af 'Wow\.exe' | grep -qi '[\\/]_forever_[\\/]Wow\.exe'; }

toc_files() { grep -v '^#' "$ROOT/Wane.toc" | tr -d '\r' | sed 's#\\#/#g' | grep -v '^$'; }

# WaneDB as sorted "path = value" lines. A group in defs is keyed by its name, not its position.
flatten() {
    WANE_SAVED="$1" lua -e '
        local env = {}
        assert(loadfile(os.getenv("WANE_SAVED"), "t", env))()
        local lines = {}
        local function walk(value, path)
            if type(value) ~= "table" then
                lines[#lines + 1] = path .. " = " .. tostring(value)
                return
            end
            if next(value) == nil then lines[#lines + 1] = path .. " = {}" end
            for key, inner in pairs(value) do
                if path == "defs" then
                    walk(inner, ("defs[%s]"):format(tostring(inner.name)))
                    lines[#lines + 1] = ("defs[%s].position = %d"):format(tostring(inner.name), key)
                else
                    walk(inner, path .. "." .. tostring(key))
                end
            end
        end
        for key, value in pairs(env.WaneDB or {}) do walk(value, tostring(key)) end
        table.sort(lines)
        print(table.concat(lines, "\n"))'
}

# the release zip is these files and nothing else; the toc and the files it loads are added to them
SHIP_EXTRA="CHANGELOG.md LICENSE icon.tga minimap.tga"

wanted() { echo Wane.toc; toc_files; tr ' ' '\n' <<<"$SHIP_EXTRA"; }

# what the packager would zip: every file git would commit, minus dot paths (the packager skips
# those itself) and minus the ignore list in .pkgmeta
shipped() {
    local file entry skip
    git -C "$ROOT" ls-files --cached --others --exclude-standard | grep -Ev '(^|/)\.' | while read -r file; do
        [[ -f "$ROOT/$file" ]] || continue
        skip=0
        while read -r entry; do
            [[ "$file" == "$entry" || "$file" == "$entry"/* ]] && skip=1
        done < <(awk '/^ignore:/ {on = 1; next} /^[^ ]/ {on = 0} on && /^ *- / {sub(/^ *- */, ""); print}' "$ROOT/.pkgmeta" | tr -d '\r')
        [[ $skip == 1 ]] || echo "$file"
    done
}

release() {
    local failed=0 file tag top changed
    while read -r file; do
        echo "FAIL  $file would ship to players in the release zip: list it under ignore: in .pkgmeta, or add it to SHIP_EXTRA in verify.sh if players need it"; failed=1
    done < <(LC_ALL=C comm -23 <(shipped | LC_ALL=C sort) <(wanted | LC_ALL=C sort))
    while read -r file; do
        echo "FAIL  the release zip needs $file and would not contain it: create it, and keep it out of .gitignore and the ignore: list in .pkgmeta"; failed=1
    done < <(LC_ALL=C comm -13 <(shipped | LC_ALL=C sort) <(wanted | LC_ALL=C sort))
    tag="$(git -C "$ROOT" describe --tags --abbrev=0 --match 'v*' 2>/dev/null)"
    if [[ -z "$tag" ]]; then
        echo "note  no release tag is reachable from here, so the changelog was not checked"
        return $failed
    fi
    top="$(sed -n 's/^## *//p' "$ROOT/CHANGELOG.md" 2>/dev/null | head -1 | tr -d '\r')"
    changed="$(wanted | while read -r file; do
        git -C "$ROOT" diff --quiet "$tag" -- "$file" 2>/dev/null && git -C "$ROOT" cat-file -e "$tag:$file" 2>/dev/null || echo "$file"
    done | tr '\n' ' ')"
    if [[ -n "$changed" ]] && { [[ -z "$top" ]] || git -C "$ROOT" rev-parse -q --verify "refs/tags/v$top" >/dev/null; }; then
        echo "FAIL  files players get changed since $tag (${changed% }) and the top entry of CHANGELOG.md is ${top:-missing}: add a '## <next version>' entry above it saying what changed for players"; failed=1
    fi
    return $failed
}

offline() {
    local failed=0
    cd "$ROOT" || return 1
    while read -r file; do
        luajit -bl "$file" >/dev/null || { echo "syntax error in $file"; failed=1; }
    done < <(toc_files | grep -v '^Libs/')
    # The game runs Lua 5.1, so that is what the tests run on.
    for test in tests/*_test.lua; do
        lua5.1 "$test" || failed=1
    done
    echo "== release zip contents and changelog"
    release || failed=1
    return $failed
}

doctor() {
    local failed=0 link="$GAME/Interface/AddOns/Wane" saved toc client
    if [[ "$(readlink -f "$link" 2>/dev/null)" == "$ROOT" ]]; then
        echo "ok    the game loads this checkout ($link)"
    else
        echo "FAIL  $link does not point at $ROOT"; failed=1
    fi
    while read -r file; do
        [[ -f "$ROOT/$file" ]] || { echo "FAIL  Wane.toc lists $file, which does not exist"; failed=1; }
    done < <(toc_files)
    for file in "$ROOT"/*.lua; do
        toc_files | grep -qx "$(basename "$file")" || echo "note  $(basename "$file") is not in Wane.toc, so the game does not load it"
    done
    toc="$(grep -i '^## Interface' "$ROOT/Wane.toc" | tr -d '\r' | grep -o '[0-9]\+')"
    client="$(awk -F'|' '$NF == "wowf" { split($(NF-2), v, "."); print v[1] * 10000 + v[2] * 100 + v[3] }' "$GAME/../.build.info" 2>/dev/null)"
    if [[ "$toc" == "$client" ]]; then
        echo "ok    Interface $toc matches the installed client"
    else
        echo "FAIL  Wane.toc says Interface $toc, the installed client is ${client:-unknown}: the game lists Wane as out of date"; failed=1
    fi
    if game_running; then
        echo "note  the game is running: files show the last /reload or logout, not what is on screen"
    else
        echo "note  the game is closed: files are final"
    fi
    saved="$(saved_file)" || return 1
    if [[ -f "$saved" ]]; then
        echo "ok    settings written $(stat -c %y "$saved" | cut -c1-19) ($(flatten "$saved" | wc -l) values; see 'verify.sh state')"
    else
        echo "note  no settings file yet: a new install, until the first /reload or logout"
    fi
    return $failed
}

state() {
    local saved
    saved="$(saved_file)" || return 2
    [[ -f "$saved" ]] || { echo "no settings file yet at $saved" >&2; return 2; }
    echo "written  $(stat -c %y "$saved" | cut -c1-19)"
    flatten "$saved"
}

command="${1:-}"
shift || true
case "$command" in
    offline | doctor | state) ;;
    *) sed -n '2,5p' "${BASH_SOURCE[0]}"; exit 2 ;;
esac
mkdir -p "$EVIDENCE"
out="$EVIDENCE/$(date +%Y%m%d-%H%M%S)-$command-$$.txt"
{
    echo "\$ verify.sh $command $*"
    "$command" "$@"
    status=$?
    echo "exit $status"
    exit $status
} 2>&1 | tee "$out"
status=${PIPESTATUS[0]}
echo "kept: $out"
exit "$status"
