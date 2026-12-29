#!/usr/bin/env bash
# Builds everything for players into build/: Windows, Mac and Linux packages and the web app for phones (build/pages).
# Needs Godot 4.8 with its export templates. GitHub runs this too, see .github/workflows/release.yml.
#
#   GODOT=/path/to/godot release/build.sh           tests first, then the packages
#   GODOT=/path/to/godot release/build.sh packages  only the packages
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT=${GODOT:-godot}
WHAT=${1:-everything}

# Godot sometimes reports success although something went wrong, so its output is checked as well.
run() {
	local log
	log=$(mktemp)
	if ! "$GODOT" --headless --path . "$@" >"$log" 2>&1 || grep -qE "SCRIPT ERROR|Parse Error|Failed to load|export.*failed|NICHT ERFUELLT" "$log"; then
		tail -40 "$log"
		echo "Failed: $*"
		exit 1
	fi
	tail -1 "$log"
	rm -f "$log"
}

mkdir -p build
touch build/.gdignore
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true  # the first import complains about files it is just creating

if [ "$WHAT" = everything ]; then
	run --script res://tests/test_regeln.gd  # tests/test_bedienung.gd needs a screen
fi

rm -rf build/*
python3 web/build.py
mkdir -p build/windows build/linux build/Licenses
run --export-release Windows build/windows/Blobnet.exe
run --export-release Mac build/Blobnet_Mac.zip
run --export-release Linux build/linux/Blobnet.x86_64
run --script res://release/godot_license.gd -- build/Licenses/LICENSE_GODOT.txt
cp schrift/LICENSE.txt build/Licenses/LICENSE_Nunito.txt
cp release/HOW_TO_PLAY.txt build/

(cd build && zip -qr Blobnet_Mac.zip HOW_TO_PLAY.txt Licenses)
chmod +x build/linux/Blobnet.x86_64
for system in Windows Linux; do
	folder=build/$(tr '[:upper:]' '[:lower:]' <<<"$system")
	cp -r build/HOW_TO_PLAY.txt build/Licenses "$folder/"
	mv "$folder" build/Blobnet
	(cd build && zip -qr "Blobnet_$system.zip" Blobnet)
	rm -r build/Blobnet
done
rm -r build/Licenses build/HOW_TO_PLAY.txt

for z in build/Blobnet_*.zip; do
	list=$(unzip -Z1 "$z")
	for needed in HOW_TO_PLAY.txt LICENSE_GODOT.txt LICENSE_Nunito.txt; do
		grep -q "$needed" <<<"$list" || { echo "$needed is missing in $z"; exit 1; }
	done
done
ls -lh build
