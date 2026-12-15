#!/bin/sh
# Builds the helloSystem desktop components (KWin, Filer, Menu, Dock, launch,
# QtPlugin, DSBexec) from source inside the image, for architectures that
# helloSystem publishes no binaries for. Called by settings/script.sunos with
# ${uzip} and ${cwd} set.
#
# Not written yet: for now the arm64 image boots without these components.
echo "build-hello-apps.sh: building the helloSystem components from source is not implemented yet; skipping" 1>&2
