#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

MODE="test-only"
EXPORT_PATH=""
RUNS=3
ENV_FILE=""
CUSTOM_TEMPLATE=""
BASELINE_APK_BYTES=23688815

usage() {
	cat <<'EOF'
Usage: verify_release.sh [--test-only] [--export <apk_path>] [--runs <N>] [--env-file <path>] [--custom-template <apk_path>]

Options:
  --test-only                  Run hygiene, import, GUT runs, and verbose leak checks (default).
  --export <path>              Run all checks, then export and apksigner-verify release APK.
  --runs <N>                   Consecutive GUT runs for zero-flake check (default: 3).
  --env-file <path>            Optional env file to source keystore vars before export.
  --custom-template <apk_path> Optional custom release template APK injected ONLY into a temporary
                               export project's export_presets.cfg (never mutates tracked config).
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--test-only)
			MODE="test-only"
			EXPORT_PATH=""
			shift
			;;
		--export)
			[[ $# -ge 2 && -n "${2:-}" ]] || { echo "ERROR: --export requires <apk_path>" >&2; exit 2; }
			MODE="export"
			EXPORT_PATH="$2"
			shift 2
			;;
		--runs)
			[[ $# -ge 2 && -n "${2:-}" ]] || { echo "ERROR: --runs requires <N>" >&2; exit 2; }
			[[ "$2" =~ ^[1-9][0-9]*$ ]] || { echo "ERROR: --runs must be a positive integer" >&2; exit 2; }
			RUNS="$2"
			shift 2
			;;
		--env-file)
			[[ $# -ge 2 && -n "${2:-}" ]] || { echo "ERROR: --env-file requires <path>" >&2; exit 2; }
			ENV_FILE="$2"
			shift 2
			;;
		--custom-template)
			[[ $# -ge 2 && -n "${2:-}" ]] || { echo "ERROR: --custom-template requires <apk_path>" >&2; exit 2; }
			CUSTOM_TEMPLATE="$2"
			shift 2
			;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			echo "ERROR: Unknown option: $1" >&2
			usage >&2
			exit 2
			;;
	esac
done

if [[ -n "$ENV_FILE" ]]; then
	[[ -f "$ENV_FILE" && -r "$ENV_FILE" ]] || { echo "ERROR: Env file not found or unreadable" >&2; exit 1; }
	set +x
	set -a
	# shellcheck disable=SC1090
	source "$ENV_FILE"
	set +a
fi

CUSTOM_TEMPLATE_ABS=""
if [[ -n "$CUSTOM_TEMPLATE" ]]; then
	[[ -f "$CUSTOM_TEMPLATE" && -r "$CUSTOM_TEMPLATE" ]] || {
		echo "ERROR: Custom template not found or unreadable: $CUSTOM_TEMPLATE" >&2
		exit 1
	}
	CUSTOM_TEMPLATE_ABS="$(cd "$(dirname "$CUSTOM_TEMPLATE")" && pwd)/$(basename "$CUSTOM_TEMPLATE")"
fi

cd "$REPO_ROOT"

git_ro() {
	git -c safe.directory='*' -C "$REPO_ROOT" "$@"
}

check_gut_clean() {
	local gut_status
	gut_status="$(git_ro status --porcelain -- addons/gut)"
	if [[ -n "$gut_status" ]] || ! git_ro diff --quiet -- addons/gut; then
		echo "ERROR: addons/gut/ has git modifications:" >&2
		printf '%s\n' "$gut_status" >&2
		exit 1
	fi
}

restore_benign_gut_font_imports() {
	local gut_status non_font_status
	gut_status="$(git_ro status --porcelain -- addons/gut)"
	if [[ -n "$gut_status" ]]; then
		# Godot 4.3 automatically inserts disable_embedded_bitmaps=true into legacy GUT font .import files.
		# Allow and restore ONLY that exact benign font-importer touch; fail on any other addons/gut change.
		non_font_status="$(printf '%s\n' "$gut_status" | grep -Ev '^ M addons/gut/fonts/[^/]+\.ttf\.import$' || true)"
		if [[ -z "$non_font_status" ]] && git_ro diff -- addons/gut | awk '
			/^diff --git / || /^index / || /^--- / || /^\+\+\+ / || /^@@ / || /^ / { next }
			/^\+disable_embedded_bitmaps=true$/ { next }
			{ bad = 1 }
			END { exit bad }
		'; then
			git_ro checkout -- addons/gut/fonts/*.ttf.import
		fi
	fi
	check_gut_clean
}

prepare_temp_custom_export_project() {
	local template_abs="$1"
	local stage_dir="$TMP_DIR/export_project"
	mkdir -p "$stage_dir"

	local entry base
	shopt -s dotglob nullglob
	for entry in "$REPO_ROOT"/*; do
		base="$(basename "$entry")"
		case "$base" in
			.|..|.git|build|export_presets.cfg)
				continue
				;;
		esac
		ln -s "$entry" "$stage_dir/$base"
	done
	shopt -u dotglob nullglob

	awk -v tpl="$template_abs" '
		BEGIN { in_opts = 0; injected = 0 }
		/^\[preset\.0\.options\]$/ {
			in_opts = 1
			print
			next
		}
		/^\[/ {
			if (in_opts && !injected) {
				printf "custom_template/release=\"%s\"\n", tpl
				injected = 1
			}
			in_opts = 0
			print
			next
		}
		in_opts && /^custom_template\/release=/ {
			next
		}
		{ print }
		END {
			if (in_opts && !injected) {
				printf "custom_template/release=\"%s\"\n", tpl
				injected = 1
			}
			if (!injected) {
				exit 1
			}
		}
	' "$REPO_ROOT/export_presets.cfg" > "$stage_dir/export_presets.cfg" || {
		echo "ERROR: Failed to inject custom_template/release into temporary export_presets.cfg" >&2
		exit 1
	}

	if ! grep -Fq "custom_template/release=\"$template_abs\"" "$stage_dir/export_presets.cfg"; then
		echo "ERROR: Temporary export_presets.cfg verification failed" >&2
		exit 1
	fi

	printf '%s\n' "$stage_dir"
}

verify_custom_apk_manifest() {
	local apk_path="$1"
	command -v aapt >/dev/null 2>&1 || { echo "ERROR: aapt not found in PATH (required to verify allowBackup and permissions)" >&2; exit 1; }

	local perms_log="$TMP_DIR/aapt_permissions.log"
	local manifest_log="$TMP_DIR/aapt_manifest.log"
	aapt dump permissions "$apk_path" >"$perms_log" 2>&1
	if grep -qE '^uses-permission:' "$perms_log"; then
		cat "$perms_log" >&2
		echo "ERROR: Expected 0 Android permissions in exported APK" >&2
		exit 1
	fi

	aapt dump xmltree "$apk_path" AndroidManifest.xml >"$manifest_log" 2>&1
	if ! grep -qE 'android:allowBackup\([^)]+\)=\(type 0x12\)0x0\b' "$manifest_log"; then
		cat "$manifest_log" >&2
		echo "ERROR: Expected android:allowBackup=false in exported APK manifest" >&2
		exit 1
	fi
	echo "  Manifest check OK (allowBackup=false, 0 permissions)."
}

print_size_comparison() {
	local apk_bytes="$1"
	awk -v cur="$apk_bytes" -v base="$BASELINE_APK_BYTES" '
		BEGIN {
			cur_mb = cur / 1048576.0
			base_mb = base / 1048576.0
			diff = base - cur
			diff_mb = diff / 1048576.0
			pct = (diff / base) * 100.0
			printf "  Size comparison vs v1.4.0 baseline: %.2f MB (%d bytes) vs %.2f MB (%d bytes) -> saved %.2f MB (%.1f%%)\n", cur_mb, cur, base_mb, base, diff_mb, pct
		}
	'
}

echo "[1/7] Checking addons/gut/ git cleanliness..."
check_gut_clean

echo "[2/7] Scanning export_presets.cfg for hardcoded keystore secrets..."
[[ -f "$REPO_ROOT/export_presets.cfg" ]] || { echo "ERROR: export_presets.cfg not found" >&2; exit 1; }
while IFS= read -r line; do
	case "$line" in
		keystore/*)
			val="${line#*=}"
			if [[ "$val" != '""' && "$val" != "" ]]; then
				echo "ERROR: Hardcoded keystore value found in export_presets.cfg (${line%%=*})" >&2
				exit 1
			fi
			;;
	esac
done < "$REPO_ROOT/export_presets.cfg"

echo "[3/7] Checking version parity between project.godot and export_presets.cfg..."
[[ -f "$REPO_ROOT/project.godot" ]] || { echo "ERROR: project.godot not found" >&2; exit 1; }
PROJ_VERSION="$(sed -nE 's/^config\/version="([^"]+)"$/\1/p' "$REPO_ROOT/project.godot" | head -n 1)"
[[ -n "$PROJ_VERSION" ]] || { echo "ERROR: Failed to extract config/version from project.godot" >&2; exit 1; }
PRESET_VERSIONS="$(sed -nE 's/^version\/name="([^"]+)"$/\1/p' "$REPO_ROOT/export_presets.cfg")"
[[ -n "$PRESET_VERSIONS" ]] || { echo "ERROR: Failed to extract version/name from export_presets.cfg" >&2; exit 1; }
while IFS= read -r pver; do
	if [[ "$pver" != "$PROJ_VERSION" ]]; then
		echo "ERROR: Version mismatch (project.godot=$PROJ_VERSION vs export_presets.cfg=$pver)" >&2
		exit 1
	fi
done <<< "$PRESET_VERSIONS"
echo "  Version parity OK: $PROJ_VERSION"

command -v godot >/dev/null 2>&1 || { echo "ERROR: godot binary not found in PATH" >&2; exit 1; }

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[4/7] Running godot --headless --import and re-checking addons/gut/..."
godot --headless --path "$REPO_ROOT" --import
restore_benign_gut_font_imports

check_gut_output() {
	local log_file="$1"
	local label="$2"
	if grep -qiE "SCRIPT ERROR:|Parse Error:" "$log_file"; then
		cat "$log_file" >&2
		echo "ERROR: Script/Parse error in $label" >&2
		exit 1
	fi
	if ! grep -Fq -- "---- All tests passed! ----" "$log_file" || grep -qE "^[[:space:]]*Failing[[:space:]]+[1-9]" "$log_file"; then
		cat "$log_file" >&2
		echo "ERROR: Failing tests reported in $label" >&2
		exit 1
	fi
}

echo "[5/7] Running full GUT suite ($RUNS consecutive runs)..."
for run_idx in $(seq 1 "$RUNS"); do
	RUN_LOG="$TMP_DIR/gut_run_${run_idx}.log"
	echo "  GUT run $run_idx/$RUNS..."
	if ! godot --headless --path "$REPO_ROOT" -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit >"$RUN_LOG" 2>&1; then
		cat "$RUN_LOG" >&2
		echo "ERROR: GUT run $run_idx/$RUNS failed (non-zero exit)" >&2
		exit 1
	fi
	check_gut_output "$RUN_LOG" "GUT run $run_idx/$RUNS"
	grep -E "^(Scripts|Tests|  Passing|Asserts|Time|---- All tests)" "$RUN_LOG" || tail -n 15 "$RUN_LOG"
done

echo "[6/7] Running 1x verbose GUT leak check..."
VERBOSE_LOG="$TMP_DIR/gut_verbose.log"
if ! godot --headless --verbose --path "$REPO_ROOT" -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit >"$VERBOSE_LOG" 2>&1; then
	cat "$VERBOSE_LOG" >&2
	echo "ERROR: Verbose GUT run failed" >&2
	exit 1
fi
check_gut_output "$VERBOSE_LOG" "verbose GUT run"
if grep -qiE "resources still in use at exit|ObjectDB instances leaked at exit" "$VERBOSE_LOG"; then
	grep -niE "resources still in use at exit|ObjectDB instances leaked at exit" "$VERBOSE_LOG" >&2
	echo "ERROR: Resource/ObjectDB exit leak detected!" >&2
	exit 1
fi
echo "  Verbose leak check OK (0 resource / ObjectDB exit leaks)."

if [[ "$MODE" != "export" ]]; then
	echo "DONE (--test-only): All verification gates passed."
	exit 0
fi

echo "[7/7] Exporting and verifying signed release APK..."
command -v apksigner >/dev/null 2>&1 || { echo "ERROR: apksigner not found in PATH" >&2; exit 1; }
for req_var in GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; do
	if [[ -z "${!req_var:-}" ]]; then
		echo "ERROR: Required keystore environment variable $req_var is not set" >&2
		exit 1
	fi
done
if [[ ! -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" ]]; then
	echo "ERROR: Release keystore file referenced by GODOT_ANDROID_KEYSTORE_RELEASE_PATH does not exist" >&2
	exit 1
fi

if [[ "$EXPORT_PATH" != /* ]]; then
	EXPORT_ABS="$REPO_ROOT/$EXPORT_PATH"
else
	EXPORT_ABS="$EXPORT_PATH"
fi
mkdir -p "$(dirname "$EXPORT_ABS")"

EXPORT_PROJECT_DIR="$REPO_ROOT"
if [[ -n "$CUSTOM_TEMPLATE_ABS" ]]; then
	echo "  Using custom release template (temp export_presets.cfg): $CUSTOM_TEMPLATE_ABS"
	EXPORT_PROJECT_DIR="$(prepare_temp_custom_export_project "$CUSTOM_TEMPLATE_ABS")"
fi

godot --headless --path "$EXPORT_PROJECT_DIR" --export-release "Android APK" "$EXPORT_ABS"
restore_benign_gut_font_imports
[[ -s "$EXPORT_ABS" ]] || { echo "ERROR: Exported APK is missing or empty: $EXPORT_ABS" >&2; exit 1; }

VERIFY_LOG="$TMP_DIR/apksigner.log"
if ! apksigner verify --verbose --print-certs "$EXPORT_ABS" >"$VERIFY_LOG" 2>&1; then
	cat "$VERIFY_LOG" >&2
	echo "ERROR: apksigner verification failed" >&2
	exit 1
fi
cat "$VERIFY_LOG"

for expected in \
	"Verifies" \
	"Verified using v1 scheme (JAR signing): true" \
	"Verified using v2 scheme (APK Signature Scheme v2): true" \
	"Verified using v3 scheme (APK Signature Scheme v3): true" \
	"CN=Cozy Farm"; do
	if ! grep -Fq "$expected" "$VERIFY_LOG"; then
		echo "ERROR: apksigner output missing expected signature check: $expected" >&2
		exit 1
	fi
done

if [[ -n "$CUSTOM_TEMPLATE_ABS" ]]; then
	verify_custom_apk_manifest "$EXPORT_ABS"
fi

APK_BYTES="$(wc -c < "$EXPORT_ABS" | tr -d '[:space:]')"
APK_SHA256="$(sha256sum "$EXPORT_ABS" | awk '{print $1}')"
echo "APK_PATH=$EXPORT_ABS"
echo "APK_BYTES=$APK_BYTES"
echo "APK_SHA256=$APK_SHA256"
if [[ -n "$CUSTOM_TEMPLATE_ABS" ]]; then
	print_size_comparison "$APK_BYTES"
fi
echo "DONE (--export): All verification gates and APK signing checks passed."
