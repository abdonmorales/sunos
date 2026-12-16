#!/bin/sh
# Builds the helloSystem desktop components from source inside the image, for
# architectures that helloSystem publishes no binaries for (it only has amd64
# builds). Called by settings/script.sunos with ${uzip} and ${cwd} set.
#
# Built here: launch (also open, bundle-thumbnailer, xdg-open), DSBexec,
# QKeySequenceOverride, QtPlugin, Filer, Menu and Dock, at the commits pinned below, with the build
# steps of each project's own FreeBSD CI (.cirrus.yml).
# KWin.app is a wrapper around FreeBSD's plasma6-kwin-x11 package: helloSystem's
# KWin.app bundles Plasma 5's KWin, which FreeBSD no longer packages.
# Not built yet on these architectures: gmenudbusmenuproxy (global menus for Gtk
# apps), QHexEdit, QTerminal, fuse-archive, elfsize, tuntox.

set -e

LAUNCH_COMMIT=15a936a1b1c2213838936d4533798299e78ed650
DSBEXEC_COMMIT=972688ea91a8c0165135ff1e9b11f326224af60d
QTPLUGIN_COMMIT=6d3bdb4efb221969e82ecbe34bab809fd26ec286
FILER_COMMIT=d4576b519a4a42e81e342c63f7f2a815c149656c
MENU_COMMIT=128001442d0e5a1c31ddda948e7424e7e68e064e
DOCK_COMMIT=7a3163abaea8a58941f9e7797e4c1e69950e9eff
QKSO_COMMIT=57e0332437c5bae9a2911ed4f4ed27c88d6598f7

# Needed only to build; removed again at the end unless the image already had them
BUILD_ONLY="git-lite cmake ninja kf6-extra-cmake-modules lxqt-build-tools"
# Libraries and headers the components need (from their .cirrus.yml files)
DEPS="pkgconf qt5-qmake qt5-buildtools qt5-linguisttools qt5-core qt5-gui qt5-widgets
  qt5-concurrent qt5-dbus qt5-x11extras qt5-multimedia qt5-quickcontrols qt5-quickcontrols2
  qt5-testlib kf5-kwindowsystem kf5-kdbusaddons kf5-baloo kf5-kglobalaccel kf5-kwayland
  libdbusmenu-qt5 libqalculate libfm menu-cache libqtxdg libXcomposite libXdamage libxcb
  plasma6-kwin-x11 plasma6-breeze"

had=$(/usr/local/sbin/pkg-static -c "${uzip}" query %n)
# shellcheck disable=SC2086
/usr/local/sbin/pkg-static -c "${uzip}" install -y ${BUILD_ONLY} ${DEPS}

src=/tmp/hello-src
rm -rf "${uzip}${src}"
mkdir -p "${uzip}${src}"
fetch_src()
{
  git clone -q "https://github.com/helloSystem/$1.git" "${uzip}${src}/$1"
  git -C "${uzip}${src}/$1" checkout -q "$2"
  # Filer and QtPlugin take their sounds from the helloSystem/Sounds submodule
  git -C "${uzip}${src}/$1" submodule update -q --init --recursive
}
fetch_src launch "${LAUNCH_COMMIT}"
fetch_src DSBexec "${DSBEXEC_COMMIT}"
fetch_src QtPlugin "${QTPLUGIN_COMMIT}"
fetch_src Filer "${FILER_COMMIT}"
fetch_src Menu "${MENU_COMMIT}"
fetch_src Dock "${DOCK_COMMIT}"
fetch_src QKeySequenceOverride "${QKSO_COMMIT}"

jobs=$(sysctl -n hw.ncpu)
inimage()
{
  chroot "${uzip}" /bin/sh -exc "$1"
}

# launch: the binaries go where script.sunos puts helloSystem's prebuilt ones
inimage "cd ${src}/launch && mkdir build && cd build && cmake .. -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr/local && make -j${jobs} launch open bundle-thumbnailer"
install -m 0755 "${uzip}${src}/launch/build/launch" "${uzip}/usr/local/sbin/xdg-open" # Overrides the one from devel/xdg-utils
install -m 0755 "${uzip}${src}/launch/build/launch" "${uzip}${src}/launch/build/open" "${uzip}${src}/launch/build/bundle-thumbnailer" "${uzip}/usr/local/bin/"

# DSBexec
inimage "cd ${src}/DSBexec && mkdir build && cd build && \$(ls /usr/local/lib/qt5/bin/qmake /usr/local/bin/qmake-qt5 2>/dev/null | head -n 1) .. && make -j${jobs}"
install -m 0755 "${uzip}${src}/DSBexec/build/dsbexec" "${uzip}/usr/local/bin/"

# QKeySequenceOverride: start-hello preloads it so that menus show keyboard shortcut
# symbols. Its current source is written for Qt 6 and doesn't build against Qt 5 yet;
# start-hello runs without it (menus then show "Ctrl+" instead of the symbols)
if inimage "cd ${src}/QKeySequenceOverride && \$(ls /usr/local/lib/qt5/bin/qmake /usr/local/bin/qmake-qt5 2>/dev/null | head -n 1) override.pro && make -j${jobs}" ; then
  install -m 0644 "${uzip}${src}/QKeySequenceOverride/libQKeySequenceOverride.so.1.0.0" "${uzip}/usr/local/lib/"
else
  echo "build-hello-apps.sh: QKeySequenceOverride did not build; leaving it out" 1>&2
fi

# QtPlugin: platform theme (panda), style, sounds and stylesheet
inimage "cd ${src}/QtPlugin && mkdir build && cd build && cmake .. -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr/local && make -j${jobs} && make install"

# Filer, Menu and Dock install themselves into /System/<name>.app
for app in Filer Menu Dock; do
  inimage "cd ${src}/${app} && mkdir build && cd build && cmake .. -DCMAKE_BUILD_TYPE=Release && make -j${jobs} && make install"
  ls -l "${uzip}/System/${app}.app"
done

# KWin.app: start-hello runs /System/KWin.app/KWin
mkdir -p "${uzip}/System/KWin.app"
cat > "${uzip}/System/KWin.app/KWin" <<'KWIN'
#!/bin/sh
# FreeBSD's plasma6-kwin-x11; helloSystem's KWin.app bundles Plasma 5's KWin
for k in /usr/local/bin/kwin_x11 /usr/local/bin/kwin ; do
  [ -x "${k}" ] && exec "${k}" "$@"
done
echo "KWin.app: kwin_x11 not found" 1>&2
exit 1
KWIN
chmod 0755 "${uzip}/System/KWin.app/KWin"

# Settings that script.sunos also installs with the prebuilt components
mkdir -p "${uzip}/usr/local/etc/xdg"
wget -q "https://raw.githubusercontent.com/helloSystem/BreezeEnhanced/master/etc/xdg/breezerc" -O "${uzip}/usr/local/etc/xdg/breezerc"
wget -q "https://raw.githubusercontent.com/helloSystem/BreezeEnhanced/master/etc/xdg/kwinrc" -O "${uzip}/usr/local/etc/xdg/kwinrc"
# Drag and drop in Filer shows the normal arrow pointer instead of one with "+"
chroot "${uzip}" ln -sf /usr/local/share/icons/default/cursors/left_ptr /usr/local/share/icons/default/cursors/dnd-copy

rm -rf "${uzip}${src}"
for p in ${BUILD_ONLY}; do
  if ! echo "${had}" | grep -qx "${p}" ; then
    /usr/local/sbin/pkg-static -c "${uzip}" delete -y "${p}" || true
  fi
done
