#!/usr/bin/env bash
# Fail-fast pre-merge gate for the Sunrise ports of Mystical Agriculture and Mystical Agradditions.
set -uo pipefail

readonly COORD="${SUNRISE_COORD:-/home/sirus/code/mysticalagriculture-sunrise}"
readonly SCANNER_DEFAULT="$HOME/code/sunrise-mods/scanner/scan.py"

usage() {
	cat <<'EOF'
Usage: tools/gate.sh [--ship] [--with <path>]...

Runs, in order, stopping at the first failure:
   1. name-gate.sh
   2. cargo sunrise-mod build
   3. CARGO_INCREMENTAL=0 cargo test
   4. cargo clippy --all-targets -- -D warnings
   5. cargo fmt --check
   6. cargo sunrise-mod check
   7. shellcheck on tests/*.sh and tests/lib/*.sh
   8. licence-gate.sh --repo . --smod <built .smod>
  --ship adds:
   9. name-gate.sh --smod <built .smod>
  10. the sunrise-mods scanner on the unpacked .smod, which must report "Hard failures: None."

  --with <path>   library for build and check, repeatable (also $SUNRISE_WITH, ':'-separated).
                  mysticalagradditions auto-uses a sibling MysticalAgriculture-Sunrise checkout.
  --ship          run the ship-only steps; fails closed if the scanner is missing

Scanner: $SUNRISE_SCANNER, else ~/code/sunrise-mods/scanner/scan.py.
Shared gate scripts: <repo>/tools/, else $SUNRISE_COORD/tools/ (default /home/sirus/code/mysticalagriculture-sunrise).

Exit codes: 0 every step passed, 1 a step failed, 2 usage or configuration error (fail closed).
EOF
}

die() {
	printf 'gate: ERROR: %s\n' "$*" >&2
	exit 2
}

ship=0
withs=()
if [ -n "${SUNRISE_WITH:-}" ]; then
	IFS=':' read -r -a withs <<<"$SUNRISE_WITH"
fi
while [ $# -gt 0 ]; do
	case "$1" in
	--ship) ship=1; shift ;;
	--with)
		[ $# -ge 2 ] || die "--with needs a path"
		withs+=("$2"); shift 2 ;;
	-h | --help) usage; exit 0 ;;
	*) usage >&2; die "unknown argument: $1" ;;
	esac
done

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)" || die "cannot resolve the repo root"
cd "$repo" || die "cannot enter $repo"
[ -f sunrise-mod.toml ] || die "no sunrise-mod.toml in $repo; run the gate from a mod repo"
mod_id="$(sed -n 's/^id = "\(.*\)"$/\1/p' sunrise-mod.toml | head -n 1)"
[ -n "$mod_id" ] || die "no id in sunrise-mod.toml"

find_tool() {
	local name="$1" dir
	for dir in "$repo/tools" "$COORD/tools"; do
		if [ -f "$dir/$name" ]; then
			printf '%s\n' "$dir/$name"
			return 0
		fi
	done
	die "$name not found in $repo/tools or $COORD/tools"
}

# A worktree has no sibling checkout, so fall back to the main checkout's sibling.
sibling_ma() {
	local main
	if [ -d "$repo/../MysticalAgriculture-Sunrise" ]; then
		printf '%s\n' "$repo/../MysticalAgriculture-Sunrise"
		return 0
	fi
	main="$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 1
	main="$(dirname "$main")/../MysticalAgriculture-Sunrise"
	[ -d "$main" ] || return 1
	printf '%s\n' "$main"
}

if [ ${#withs[@]} -eq 0 ] && [ "$mod_id" = "mysticalagradditions" ]; then
	if ma="$(sibling_ma)"; then
		withs=("$(cd "$ma" && pwd)")
	fi
fi
with_args=()
for w in "${withs[@]+"${withs[@]}"}"; do
	[ -e "$w" ] || die "--with path does not exist: $w"
	with_args+=(--with "$w")
done

name_gate="$(find_tool name-gate.sh)" || exit 2
licence_gate="$(find_tool licence-gate.sh)" || exit 2
smod="$repo/target/sunrise-mod/$mod_id.smod"
scratch=""
trap '[ -n "$scratch" ] && rm -rf "$scratch"' EXIT

step=0
run() {
	local title="$1" rc
	shift
	step=$((step + 1))
	printf '\n== %d. %s ==\n' "$step" "$title"
	"$@"
	rc=$?
	if [ "$rc" -ne 0 ]; then
		printf '\ngate: FAILED at step %d (%s), exit %d\n' "$step" "$title" "$rc" >&2
		exit 1
	fi
}

shellcheck_tests() {
	local files=()
	shopt -s nullglob
	files=(tests/*.sh tests/lib/*.sh)
	shopt -u nullglob
	if [ ${#files[@]} -eq 0 ]; then
		echo "no tests/*.sh or tests/lib/*.sh; nothing to check"
		return 0
	fi
	command -v shellcheck >/dev/null 2>&1 || { echo "shellcheck is not installed" >&2; return 1; }
	shellcheck "${files[@]}"
}

scan_smod() {
	local scanner="${SUNRISE_SCANNER:-$SCANNER_DEFAULT}" summary
	[ -f "$scanner" ] || { echo "scanner not found: $scanner (set SUNRISE_SCANNER)" >&2; return 1; }
	command -v unzip >/dev/null 2>&1 || { echo "unzip is not installed" >&2; return 1; }
	scratch="$(mktemp -d)" || return 1
	mkdir "$scratch/release" || return 1
	unzip -q "$smod" -d "$scratch/release" || return 1
	summary="$scratch/summary.md"
	python3 -I "$scanner" "$scratch/release" --output "$summary" || { cat "$summary" 2>/dev/null; return 1; }
	cat "$summary"
	awk 'BEGIN { rc = 1 } /^### Hard failures$/ { getline; rc = ($0 == "None.") ? 0 : 1; exit } END { exit rc }' "$summary" || {
		echo "scanner reported hard failures or gave no verdict" >&2
		return 1
	}
	if grep -q '^### Scan incomplete$' "$summary"; then
		echo "scanner could not finish" >&2
		return 1
	fi
	echo "Hard failures: None."
}

run "name-gate" "$name_gate"
# -D warnings is inert while sunrise-mod caps lints; step 4 (clippy) is what enforces warnings.
run "cargo sunrise-mod build" env RUSTFLAGS="${RUSTFLAGS:+$RUSTFLAGS }-D warnings" cargo sunrise-mod build ${with_args[@]+"${with_args[@]}"}
run "cargo test" env CARGO_INCREMENTAL=0 cargo test
run "cargo clippy" cargo clippy --all-targets -- -D warnings
run "cargo fmt --check" cargo fmt --check
run "cargo sunrise-mod check" cargo sunrise-mod check ${with_args[@]+"${with_args[@]}"}
run "shellcheck tests" shellcheck_tests
run "licence-gate" "$licence_gate" --repo . --smod "$smod"
if [ "$ship" -eq 1 ]; then
	run "name-gate on .smod" "$name_gate" --smod "$smod"
	run "sunrise-mods scanner" scan_smod
fi

printf '\ngate: all %d steps passed%s\n' "$step" "$([ "$ship" -eq 1 ] && echo ' (ship)')"
