#!/usr/bin/env bash
set -euo pipefail

# Wrapper around @picoxr/pico-cli (v1.0.0+) for GoldenMountainSpatial.
# Designed for Apple Silicon macOS (14+) or Windows with PICO Emulator / Spatial Editor 6.3.x.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PKG="com.jacolee.goldenmountain.spatial"
APK="$PROJECT_DIR/app/build/outputs/apk/debug/app-debug.apk"
REGION="${PICO_REGION:-cn}"
AGENT_TOOLS="${PICO_AGENT_TOOLS:-claude codex}"

cmd="${1:-help}"
shift || true

ensure_java_home() {
  if [[ -n "${JAVA_HOME:-}" && -x "$JAVA_HOME/bin/java" ]]; then
    export PATH="$JAVA_HOME/bin:$PATH"
    return
  fi
  local bundled
  bundled="$(ls -d "$HOME/.pico/primer-cli/jdk/"*"/Contents/Home" 2>/dev/null | head -n 1 || true)"
  if [[ -n "$bundled" && -x "$bundled/bin/java" ]]; then
    export JAVA_HOME="$bundled"
    export PATH="$JAVA_HOME/bin:$PATH"
    return
  fi
  if [[ -x "/usr/libexec/java_home" ]]; then
    local sys_jdk
    sys_jdk="$(/usr/libexec/java_home -v 17 2>/dev/null || /usr/libexec/java_home 2>/dev/null || true)"
    if [[ -n "$sys_jdk" && -x "$sys_jdk/bin/java" ]]; then
      export JAVA_HOME="$sys_jdk"
      export PATH="$JAVA_HOME/bin:$PATH"
    fi
  fi
}

require_pico_cli() {
  if ! command -v pico-cli >/dev/null 2>&1; then
    echo "pico-cli not found. Install it first:" >&2
    echo "  npm install -g @picoxr/pico-cli" >&2
    exit 1
  fi
}

case "$cmd" in
  sync-assets)
    "$SCRIPT_DIR/sync_assets.sh"
    ;;
  setup)
    require_pico_cli
    # shellcheck disable=SC2086
    pico-cli setup --agent-tool $AGENT_TOOLS --region "$REGION" --yes
    pico-cli doctor --format json
    ;;
  configure)
    require_pico_cli
    pico-cli project detect --project "$PROJECT_DIR" --format json || true
    # Configure against the first tool listed unless caller passes explicit flags.
    first_tool="${AGENT_TOOLS%% *}"
    pico-cli project configure --platform spatial --project "$PROJECT_DIR" --agent-tool "$first_tool" --yes
    pico-cli project compat --project "$PROJECT_DIR" || true
    ;;
  emulator-start)
    require_pico_cli
    pico-cli emulator doctor --format json
    pico-cli emulator setup
    pico-cli emulator start --format json
    pico-cli device list --format json
    ;;
  editor-start)
    require_pico_cli
    pico-cli editor install -y
    pico-cli editor start --project "$PROJECT_DIR/editor-asset/src/main/res3d/GoldenMountain" --no-headless
    ;;
  editor-pack)
    require_pico_cli
    pico-cli editor pack --project "$PROJECT_DIR/editor-asset/src/main/res3d/GoldenMountain" \
      --target-app-root "$PROJECT_DIR" --bundle-name editor-asset
    ;;
  test)
    ensure_java_home
    (cd "$PROJECT_DIR" && ./gradlew testDebugUnitTest --console=plain "$@")
    ;;
  build)
    ensure_java_home
    "$SCRIPT_DIR/sync_assets.sh"
    if [[ -x "$PROJECT_DIR/gradlew" ]]; then
      (cd "$PROJECT_DIR" && ./gradlew assembleDebug "$@")
    elif command -v gradle >/dev/null 2>&1; then
      echo "gradlew not found; using system gradle (run 'gradle wrapper' to generate ./gradlew)." >&2
      (cd "$PROJECT_DIR" && gradle assembleDebug "$@")
    else
      echo "Neither ./gradlew nor system gradle found in $PROJECT_DIR." >&2
      echo "Open pico-spatial/ in Android Studio or run 'gradle wrapper' (e.g. after 'brew install gradle')." >&2
      exit 1
    fi
    ;;
  deploy)
    ensure_java_home
    "$SCRIPT_DIR/sync_assets.sh"
    (cd "$PROJECT_DIR" && ./gradlew testDebugUnitTest assembleDebug --console=plain "$@")
    adb install -r -g "$APK"
    adb shell -n am force-stop "$PKG"
    adb shell -n am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n "$PKG/.platform.LaunchActivity"
    ;;
  verify-bundle)
    require_pico_cli
    pico-cli app bundle verify "$APK" --expected-bundle assets/editor-asset.bundle
    ;;
  run)
    require_pico_cli
    device_args=()
    if [[ $# -gt 0 ]]; then
      device_args=(--device "$1")
    fi
    pico-cli app install "$APK" -r -g ${device_args[@]+"${device_args[@]}"}
    pico-cli app launch "$PKG" ${device_args[@]+"${device_args[@]}"}
    pico-cli app watch-crash "$PKG" ${device_args[@]+"${device_args[@]}"}
    ;;
  screenshot)
    require_pico_cli
    out="${1:-$PROJECT_DIR/shot.png}"
    pico-cli capture screenshot --spatial --size 1920x1080 --out "$out" --replace
    ;;
  perf)
    require_pico_cli
    pico-cli perf live run --package "$PKG" --duration 30 --save --output "$PROJECT_DIR/live-report.json"
    ;;
  bridge-demo)
    python3 "$PROJECT_DIR/tools/pico-bridge-server.py" --demo "$@"
    ;;
  bridge)
    python3 "$PROJECT_DIR/tools/pico-bridge-server.py" "$@"
    ;;
  help|*)
    cat <<EOF
Usage: ./scripts/pico_dev.sh <command> [args]

Commands:
  sync-assets      Sync 110 mountain PNGs + peaks_meta.json from ../Resources
  setup            Run pico-cli user-level setup and doctor check
  configure        Register pico-spatial with Spatial SDK plugins & check compat
  emulator-start   Doctor + setup + launch PICO Emulator
  editor-start     Install & open PICO Spatial Editor GUI
  editor-pack      Compile Spatial Editor scene into assets/editor-asset.bundle
  build            Sync assets and run ./gradlew assembleDebug
  verify-bundle    Verify editor-asset.bundle is present and uncompressed in APK
  run [DEVICE_ID]  Install APK, launch $PKG, and watch for crashes
  screenshot [OUT] Capture 1920x1080 spatial screenshot
  perf             Record a 30s live performance report
  bridge-demo      Start local pairing bridge with synthetic multi-agent demo data
  bridge           Start local pairing bridge reading ~/.config/agy-fsd-dial/quota_snapshot.json
EOF
    ;;
esac
