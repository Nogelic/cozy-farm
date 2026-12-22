#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

GODOT_BIN="${GODOT_BIN:-godot}"
MODE="test-only"
EXPORT_PATH=""
RUNS=3
ENV_FILE=""
CUSTOM_TEMPLATE=""
CHECK_16KB=0
BASELINE_APK_BYTES=23688815

usage() {
	cat <<'EOF'
Usage: verify_release.sh [--test-only] [--export <apk_path>] [--runs <N>] [--env-file <path>] [--custom-template <apk_path>] [--check-16kb]

Options:
  --test-only                  Run hygiene, import, GUT runs, and verbose leak checks (default).
  --export <path>              Run all checks, then export and apksigner-verify release APK.
  --runs <N>                   Consecutive GUT runs for zero-flake check (default: 3).
  --env-file <path>            Optional env file to source keystore vars before export.
  --custom-template <apk_path> Optional custom release template APK injected ONLY into a temporary
                               export project's export_presets.cfg (never mutates tracked config).
  --check-16kb                 Verify 16 KB ELF alignment (readelf -lW) and 16 KB ZIP alignment
                               (zipalign -c -P 16 -v 4 or local-header offset check) on exported APK.
                               Enabled automatically when exporting with Godot 4.5+.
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
		--check-16kb)
			CHECK_16KB=1
			shift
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
		# Godot 4.3/4.5 may automatically insert benign font importer defaults into GUT font .import files.
		# Allow and restore ONLY those exact benign font-importer touches; fail on any other addons/gut change.
		non_font_status="$(printf '%s\n' "$gut_status" | grep -Ev '^ M addons/gut/fonts/[^/]+\.ttf\.import$' || true)"
		if [[ -z "$non_font_status" ]] && git_ro diff -- addons/gut | awk '
			/^diff --git / || /^index / || /^--- / || /^\+\+\+ / || /^@@ / || /^ / { next }
			/^\+(disable_embedded_bitmaps=true|modulate_color_glyphs=false|keep_rounding_remainders=true)$/ { next }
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

verify_exported_pck_and_uid_leaks() {
	local apk_path="$1"
	command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 not found in PATH" >&2; exit 1; }
	python3 - "$apk_path" <<'PYEOF'
import re
import sys
import zipfile

apk_path = sys.argv[1]
forbidden = re.compile(r"^assets/(tests|addons/gut|docs|site|scripts|build_profiles)/|^assets/[^/]+\.md$", re.IGNORECASE)

with zipfile.ZipFile(apk_path, "r") as zf:
    names = zf.namelist()

leaks = [n for n in names if forbidden.search(n)]
if leaks:
    print("ERROR: Non-game files/sidecars leaked into exported APK:", file=sys.stderr)
    for item in leaks[:30]:
        print(f"  - {item}", file=sys.stderr)
    sys.exit(1)

has_payload = any(
    n == "assets/project.binary" or n == "assets/main.pck" or n.startswith("assets/autoload/")
    for n in names
)
if not has_payload:
    print("ERROR: Exported APK missing Godot game payload under assets/", file=sys.stderr)
    sys.exit(1)

uid_entries = [n for n in names if n.startswith("assets/") and n.endswith(".uid")]
print(f"  APK/PCK leak check OK (0 excluded-tree leaks; {len(uid_entries)} game .uid entries).")
PYEOF
}

find_zipalign_16kb() {
	local cand
	local candidates=()
	if command -v zipalign >/dev/null 2>&1; then
		candidates+=("$(command -v zipalign)")
	fi
	local sdk_root="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/opt/android-sdk}}"
	if [[ -d "$sdk_root/build-tools" ]]; then
		while IFS= read -r cand; do
			candidates+=("$cand")
		done < <(find "$sdk_root/build-tools" -maxdepth 2 -type f -name zipalign 2>/dev/null | sort -rV)
	fi
	for cand in "${candidates[@]}"; do
		[[ -x "$cand" ]] || continue
		local out=""
		out="$("$cand" 2>&1 || true)"
		if [[ "$out" != *"Exec format error"* ]] && grep -qE -- '^[[:space:]]*-P[[:space:]]' <<< "$out"; then
			printf '%s\n' "$cand"
			return 0
		fi
	done
	return 1
}

verify_16kb_alignment() {
	local apk_path="$1"
	command -v readelf >/dev/null 2>&1 || { echo "ERROR: readelf not found in PATH" >&2; exit 1; }
	command -v unzip >/dev/null 2>&1 || { echo "ERROR: unzip not found in PATH" >&2; exit 1; }
	command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 not found in PATH" >&2; exit 1; }

	local libs_dir="$TMP_DIR/apk_libs"
	rm -rf "$libs_dir"
	mkdir -p "$libs_dir"
	unzip -q -o "$apk_path" "lib/*/*.so" -d "$libs_dir"

	local req_so
	for req_so in "$libs_dir/lib/arm64-v8a/libgodot_android.so" "$libs_dir/lib/arm64-v8a/libc++_shared.so"; do
		[[ -s "$req_so" ]] || { echo "ERROR: Missing expected native library in APK: ${req_so#$libs_dir/}" >&2; exit 1; }
	done

	local so_file rel_so bad_align file_info
	while IFS= read -r so_file; do
		rel_so="${so_file#$libs_dir/}"
		bad_align="$(readelf -lW "$so_file" | awk '
			$1 == "LOAD" {
				count++
				align = $NF
				if (align !~ /^0x[0-9a-fA-F]+$/) { print "invalid_align=" align; next }
				val = strtonum(align)
				if (val < 16384 || (val % 16384) != 0) { print "non16k_LOAD=" align }
			}
			END { if (count == 0) print "no_LOAD_segments" }
		')"
		if [[ -n "$bad_align" ]]; then
			readelf -lW "$so_file" >&2
			echo "ERROR: 16 KB ELF alignment check failed for $rel_so ($bad_align)" >&2
			exit 1
		fi
		if command -v file >/dev/null 2>&1; then
			file_info="$(file -b "$so_file")"
			echo "  ELF 16 KB OK ($rel_so): $file_info"
			if [[ "$file_info" == *"not stripped"* ]]; then
				echo "ERROR: Expected stripped native library in APK: $rel_so" >&2
				exit 1
			fi
		else
			echo "  ELF 16 KB OK ($rel_so)"
		fi
	done < <(find "$libs_dir" -type f -name '*.so' | sort)

	local zipalign_16kb=""
	if zipalign_16kb="$(find_zipalign_16kb)"; then
		echo "  Running $zipalign_16kb -c -P 16 -v 4..."
		if ! "$zipalign_16kb" -c -P 16 -v 4 "$apk_path" >"$TMP_DIR/zipalign_16kb.log" 2>&1; then
			cat "$TMP_DIR/zipalign_16kb.log" >&2
			echo "ERROR: zipalign 16 KB check (-P 16) failed" >&2
			exit 1
		fi
		echo "  zipalign -c -P 16 -v 4 OK."
	else
		echo "  NOTE: Host lacks runnable zipalign with -P 16 (e.g. aarch64 host); running baseline zipalign + Python 16 KB offset check..."
		if command -v zipalign >/dev/null 2>&1; then
			zipalign -c -p -v 4 "$apk_path" >/dev/null 2>&1 || {
				echo "ERROR: baseline zipalign -c -p -v 4 failed" >&2
				exit 1
			}
		fi
	fi

	python3 - "$apk_path" <<'PYEOF'
import struct
import sys
import zipfile

apk_path = sys.argv[1]
so_checked = 0
with open(apk_path, "rb") as raw, zipfile.ZipFile(apk_path, "r") as zf:
    for info in zf.infolist():
        if not info.filename.endswith(".so"):
            continue
        raw.seek(info.header_offset)
        hdr = raw.read(30)
        sig, _, _, _, _, _, _, _, _, fn_len, ex_len = struct.unpack("<IHHHHHIIIHH", hdr)
        if sig != 0x04034B50:
            print(f"ERROR: Invalid ZIP local header signature for {info.filename}", file=sys.stderr)
            sys.exit(1)
        data_offset = info.header_offset + 30 + fn_len + ex_len
        so_checked += 1
        if info.compress_type == zipfile.ZIP_STORED:
            if data_offset % 16384 != 0:
                print(f"ERROR: {info.filename} stored data_offset={data_offset} not 16 KB aligned (mod 16384 = {data_offset % 16384})", file=sys.stderr)
                sys.exit(1)
            print(f"  ZIP 16 KB offset OK (stored): {info.filename} (offset={data_offset}, mod16k=0)")
        elif info.compress_type == zipfile.ZIP_DEFLATED:
            print(f"  ZIP entry OK (compressed/extractNativeLibs): {info.filename} (offset={data_offset})")
        else:
            print(f"ERROR: Unexpected compression method {info.compress_type} for {info.filename}", file=sys.stderr)
            sys.exit(1)

if so_checked == 0:
    print("ERROR: No .so entries found in APK for 16 KB verification", file=sys.stderr)
    sys.exit(1)
PYEOF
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

command -v "$GODOT_BIN" >/dev/null 2>&1 || { echo "ERROR: $GODOT_BIN binary not found in PATH" >&2; exit 1; }
GODOT_VERSION="$("$GODOT_BIN" --version 2>/dev/null | head -n 1 || true)"
echo "  Using Godot ($GODOT_BIN): $GODOT_VERSION"
if [[ "$CHECK_16KB" -eq 0 ]] && [[ "$GODOT_VERSION" =~ ^([0-9]+)\.([0-9]+) ]]; then
	if (( BASH_REMATCH[1] > 4 || (BASH_REMATCH[1] == 4 && BASH_REMATCH[2] >= 5) )); then
		CHECK_16KB=1
	fi
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[4/7] Running $GODOT_BIN --headless --import and re-checking addons/gut/..."
"$GODOT_BIN" --headless --path "$REPO_ROOT" --import --quit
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
	if ! "$GODOT_BIN" --headless --path "$REPO_ROOT" -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit >"$RUN_LOG" 2>&1; then
		cat "$RUN_LOG" >&2
		echo "ERROR: GUT run $run_idx/$RUNS failed (non-zero exit)" >&2
		exit 1
	fi
	check_gut_output "$RUN_LOG" "GUT run $run_idx/$RUNS"
	grep -E "^(Scripts|Tests|  Passing|Asserts|Time|---- All tests)" "$RUN_LOG" || tail -n 15 "$RUN_LOG"
done

echo "[6/7] Running 1x verbose GUT leak check..."
VERBOSE_LOG="$TMP_DIR/gut_verbose.log"
if ! "$GODOT_BIN" --headless --verbose --path "$REPO_ROOT" -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit >"$VERBOSE_LOG" 2>&1; then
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

"$GODOT_BIN" --headless --path "$EXPORT_PROJECT_DIR" --export-release "Android APK" "$EXPORT_ABS"
restore_benign_gut_font_imports
[[ -s "$EXPORT_ABS" ]] || { echo "ERROR: Exported APK is missing or empty: $EXPORT_ABS" >&2; exit 1; }

VERIFY_LOG="$TMP_DIR/apksigner.log"
if ! apksigner verify --verbose --print-certs "$EXPORT_ABS" >"$VERIFY_LOG" 2>&1; then
	cat "$VERIFY_LOG" >&2
	echo "ERROR: apksigner verification failed" >&2
	exit 1
fi
cat "$VERIFY_LOG"

expected_checks=(
	"Verifies"
	"Verified using v2 scheme (APK Signature Scheme v2): true"
	"Verified using v3 scheme (APK Signature Scheme v3): true"
	"CN=Cozy Farm"
)
if [[ "$CHECK_16KB" -eq 0 ]]; then
	expected_checks+=("Verified using v1 scheme (JAR signing): true")
fi
for expected in "${expected_checks[@]}"; do
	if ! grep -Fq "$expected" "$VERIFY_LOG"; then
		echo "ERROR: apksigner output missing expected signature check: $expected" >&2
		exit 1
	fi
done

verify_exported_pck_and_uid_leaks "$EXPORT_ABS"

if [[ -n "$CUSTOM_TEMPLATE_ABS" ]]; then
	verify_custom_apk_manifest "$EXPORT_ABS"
fi

if [[ "$CHECK_16KB" -eq 1 ]]; then
	verify_16kb_alignment "$EXPORT_ABS"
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
