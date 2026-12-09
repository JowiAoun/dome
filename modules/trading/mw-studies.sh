# mw-studies: make, build and load your own MotiveWave studies.
# modules/trading/default.nix wraps this, with MW_SDK, MW_JDK and MW_TEMPLATE set.

EXT_DIR="$HOME/MotiveWave Extensions"
DEFAULT_PROJECT="$HOME/p/motivewave-studies"

usage() {
  cat <<EOF
Usage: mw-studies <command> [project folder]

  init [dir]          Start a studies project (default: $DEFAULT_PROJECT)
  build [dir]         Compile, copy the classes into MotiveWave, and reload them
  jar [dir] [name]    Package the studies as one jar in "$EXT_DIR/lib"
  clean [dir]         Remove the project's build folder
  sdk [update]        Print the SDK and JDK paths, or download the SDK again

Run build or jar from inside a project folder, or give its path.
In MotiveWave, a new study shows in the Study menu under the "menu" its
@StudyHeader names. Changes to a study already on a chart show once it reloads.
EOF
}

die() { echo "mw-studies: $*" >&2; exit 1; }

# Empty a build or deploy folder, and only one of those: the path must end in
# one of the folder names this script makes, so a bad variable can never
# empty anything else.
empty_dir() {
  case "$1" in
    */build/classes|*/build|"$HOME/MotiveWave Extensions/dev") ;;
    *) die "refusing to empty $1" ;;
  esac
  mkdir -p "$1"
  find "$1" -mindepth 1 -delete
}

# A project is a folder with src/ in it. With no argument, the current folder.
project_dir() {
  local dir="${1:-$PWD}"
  [ -d "$dir/src" ] || die "$dir has no src/ folder. Run 'mw-studies init' first, or give the project's path"
  (cd "$dir" && pwd)
}

SDK_ZIP_URL="https://www.motivewave.com/sdk/MotiveWave_Studies.zip"

# Download the SDK from MotiveWave's sample project into $SDK_HOME: the jar to
# compile against, and its Javadoc.
fetch_sdk() {
  local tmp
  tmp="$(mktemp -d)"
  echo "Downloading the MotiveWave SDK from $SDK_ZIP_URL"
  curl -fsSL -o "$tmp/sdk.zip" "$SDK_ZIP_URL" || die "download failed"
  unzip -q -j -o "$tmp/sdk.zip" '*/lib/mwave_sdk.jar' '*/lib/sdk_api_doc.zip' -d "$tmp" \
    || die "the download has no lib/mwave_sdk.jar"
  # The full SDK lists the nested enums; the stripped one has no Enums$BarInput.
  # The listing is captured first: with pipefail, `unzip | grep -q` can report
  # a match as a failure when grep exits before unzip is done writing.
  local listing
  listing="$(unzip -l "$tmp/mwave_sdk.jar")"
  # The $ is part of the class file's name, so it stays unexpanded.
  # shellcheck disable=SC2016
  grep -qF 'Enums$BarInput.class' <<<"$listing" \
    || die "the downloaded SDK looks incomplete, so it was not kept"
  mkdir -p "$SDK_HOME"
  mv "$tmp/mwave_sdk.jar" "$tmp/sdk_api_doc.zip" "$SDK_HOME/"
  rm -f "$tmp/sdk.zip"
  rmdir "$tmp"
  echo "SDK saved in $SDK_HOME"
}

check_sdk() {
  [ -f "$MW_SDK" ] || fetch_sdk
  [ -f "$MW_SDK" ] || die "no SDK at $MW_SDK"
}

compile() {
  local dir="$1" out="$1/build/classes"
  check_sdk
  empty_dir "$out"
  mapfile -t sources < <(find "$dir/src" -name '*.java')
  [ "${#sources[@]}" -gt 0 ] || die "no .java files under $dir/src"
  echo "Compiling ${#sources[@]} file(s) with Java $("$MW_JDK/bin/javac" -version 2>&1 | cut -d' ' -f2)"
  "$MW_JDK/bin/javac" --release 25 -encoding UTF-8 -g \
    -cp "$MW_SDK" -d "$out" "${sources[@]}"
  # Strings for the study menus and dialogs live in .properties files next to
  # the code, and MotiveWave reads them from the same place as the classes.
  (cd "$dir/src" && find . -name '*.properties' -exec cp --parents {} "$out/" \;)
}

reload() {
  # MotiveWave checks the extensions folder for changes when this file's time moves.
  touch "$EXT_DIR/.last_updated"
}

cmd="${1:-help}"
[ $# -gt 0 ] && shift

case "$cmd" in
  init)
    dir="${1:-$DEFAULT_PROJECT}"
    [ -e "$dir/src" ] && die "$dir already has a src/ folder"
    mkdir -p "$dir"
    cp -r "$MW_TEMPLATE"/. "$dir/"
    chmod -R u+w "$dir"
    check_sdk
    # The editor settings point at the SDK and the JDK on this machine.
    sed -i -e "s#@MW_SDK@#$MW_SDK#g" -e "s#@MW_JDK@#$MW_JDK_LINK#g" "$dir/.vscode/settings.json"
    echo "Made a studies project in $dir"
    echo "Next: cd \"$dir\" && mw-studies build"
    ;;
  build)
    dir="$(project_dir "${1:-}")"
    compile "$dir"
    # dev/ is emptied first, so a study you renamed or deleted goes away too.
    empty_dir "$EXT_DIR/dev"
    cp -r "$dir/build/classes/." "$EXT_DIR/dev/"
    reload
    echo "Loaded into $EXT_DIR/dev. MotiveWave picks the change up while it runs."
    ;;
  jar)
    dir="$(project_dir "${1:-}")"
    name="${2:-$(basename "$dir")}"
    compile "$dir"
    mkdir -p "$dir/build" "$EXT_DIR/lib"
    "$MW_JDK/bin/jar" --create --file "$dir/build/$name.jar" -C "$dir/build/classes" .
    cp "$dir/build/$name.jar" "$EXT_DIR/lib/"
    reload
    echo "Made $dir/build/$name.jar and copied it to $EXT_DIR/lib"
    echo "The same studies may also be in $EXT_DIR/dev from 'build'. Remove one copy, or MotiveWave loads both"
    ;;
  clean)
    dir="$(project_dir "${1:-}")"
    empty_dir "$dir/build"
    rmdir "$dir/build"
    echo "Removed $dir/build"
    ;;
  sdk)
    if [ "${1:-}" = update ] || [ ! -f "$MW_SDK" ]; then fetch_sdk; fi
    echo "SDK jar: $MW_SDK"
    echo "Javadoc: $SDK_HOME/sdk_api_doc.zip, or online:"
    echo "JDK:     $MW_JDK"
    echo "         https://www.motivewave.com/sdk/javadoc/index.html"
    ;;
  help|-h|--help)
    usage
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
