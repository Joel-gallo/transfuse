#!/bin/sh
# Makes a .deb and an .AppImage from build/transfuse. Needs dpkg-deb and mksquashfs.
# Usage: pack-linux.sh RUNTIME, the start of every AppImage, from github.com/AppImage/type2-runtime.
set -eu
runtime=$(realpath "$1")
cd "$(dirname "$0")/.."
version=$(sed -n 's/^ *version: "\(.*\)"/\1/p' package.blood)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
root=$work/deb

mkdir -p "$root/DEBIAN" "$root/usr/bin" "$root/usr/lib/transfuse" "$root/usr/share/applications" \
  "$root/usr/share/icons/hicolor/256x256/apps" "$root/usr/share/doc/transfuse"
cp build/transfuse/transfuse build/transfuse/libwgpu_native.so "$root/usr/lib/transfuse/"
ln -s ../lib/transfuse/transfuse "$root/usr/bin/transfuse"
cp assets/transfuse.png "$root/usr/share/icons/hicolor/256x256/apps/"
cp THIRD-PARTY-NOTICES.md "$root/usr/share/doc/transfuse/"
cp LICENSE.md "$root/usr/share/doc/transfuse/copyright"
# On X11 the window is called Transfuse, and on Wayland transfuse, like this file.
cat > "$root/usr/share/applications/transfuse.desktop" <<'D'
[Desktop Entry]
Type=Application
Name=Transfuse
GenericName=API client
Comment=Send and test API requests
Exec=transfuse
Icon=transfuse
Terminal=false
Categories=Development;
Keywords=API;HTTP;REST;GraphQL;WebSocket;
StartupWMClass=Transfuse
D
# The build machine is Ubuntu 24.04, so the app asks for its C library or a newer one.
cat > "$root/DEBIAN/control" <<C
Package: transfuse
Version: $version
Architecture: amd64
Maintainer: Transfuse <s-kris@users.noreply.github.com>
Installed-Size: $(du -sk "$root/usr" | cut -f1)
Depends: libc6 (>= 2.38), libgcc-s1, curl, libfontconfig1, libfreetype6, libharfbuzz0b, libvulkan1, libwayland-client0, libxcb1, libxcb-randr0, libxkbcommon0
Recommends: mesa-vulkan-drivers | vulkan-icd, libglib2.0-bin, openssl, xdg-utils, zenity
Suggests: fonts-noto-cjk
Section: devel
Priority: optional
Homepage: https://github.com/s-kris/transfuse
Description: Small API client that needs no account
 Sends HTTP requests, GraphQL queries and WebSocket messages, and keeps
 them as plain files. Imports Postman, Bruno and OpenAPI files.
C
chmod -R u=rwX,go=rX "$root"
dpkg-deb --root-owner-group -Zxz --build "$root" build/transfuse-linux-x86_64.deb

# The AppImage has the same files. It starts with a small program that opens the rest as a disk.
app=$work/app
mkdir "$app"
cp -a "$root/usr" "$app/usr"
ln -s usr/lib/transfuse/transfuse "$app/AppRun"
cp "$app/usr/share/applications/transfuse.desktop" "$app/usr/share/icons/hicolor/256x256/apps/transfuse.png" "$app/"
ln -s transfuse.png "$app/.DirIcon"
mksquashfs "$app" "$work/app.squashfs" -root-owned -noappend -comp zstd -Xcompression-level 22 -quiet -no-progress
cat "$runtime" "$work/app.squashfs" > build/transfuse-linux-x86_64.AppImage
chmod +x build/transfuse-linux-x86_64.AppImage
ls -l build
