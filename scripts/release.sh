#!/usr/bin/env bash
# Builds this fork on this computer and publishes it as a GitHub release, for when GitHub Actions is not working.
# On Windows, run it in Git Bash. Windows needs what build-windows.bat needs; Linux needs Docker running.
#
#   scripts/release.sh [options] [tag]        tag: hyperx-<date>-<commit> by default
#     --windows | --linux   only that part (both by default)
#     --from <folder>       publish files that are already built, for example after a failed upload
#     --dry-run             build, but publish nothing
#
# Login: GH_TOKEN or GITHUB_TOKEN, or gh, or the login that git already uses for github.com.
set -euo pipefail

fail() { echo "ERROR: $*" >&2; exit 1; }
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
windows=1 linux=1 dry= from= tag=
while [ $# -gt 0 ]; do
    case $1 in
        --windows) linux= ;;
        --linux) windows= ;;
        --dry-run) dry=1 ;;
        --from) [ $# -ge 2 ] || fail "--from needs a folder"; from=$2; shift ;;
        -h|--help) sed -n '2,11s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"; exit ;;
        -*) fail "unknown option $1" ;;
        *) [ -z "$tag" ] || fail "only one tag"; tag=$1 ;;
    esac
    shift
done
[ -n "$windows$linux" ] || fail "--windows and --linux together leave nothing to build"

commit=$(git -C "$root" rev-parse HEAD)
short=${commit:0:7}
tag=${tag:-hyperx-$(date +%Y.%m.%d)-$short}
[[ $tag =~ ^[A-Za-z0-9._-]+$ ]] || fail "the tag may only have letters, digits, dots, dashes and underscores"
repo=$(git -C "$root" remote get-url origin | sed -E 's#^.*github\.com[:/]##; s#\.git$##')
[[ $repo =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]] || fail "origin is not a GitHub repository"
[ -z "$(git -C "$root" status --porcelain --untracked-files=no)" ] || echo "WARNING: changes that are not committed are left out"
# The release points to the commit, and the GPL asks for the source of what is published.
[ -n "$dry" ] || [ -n "$(git -C "$root" branch -r --list 'origin/*' --contains "$commit")" ] || fail "commit $short is not on GitHub; push it first"

native() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else echo "$1"; fi; }

build_windows() {
    local shell=powershell
    command -v pwsh >/dev/null && shell=pwsh
    git clone -q "$root" "$work/src"
    ( cd "$work/src"
      echo "Building for Windows, log in $out/windows.log"
      cmd //c "scripts\\build-windows.bat 6.8.3 2022 64" > "$out/windows.log" 2>&1 || { tail -20 "$out/windows.log"; exit 1; }
      $shell -NoProfile -ExecutionPolicy Bypass -File scripts/package-hyperx.ps1 -Zip OpenRGB.win.amd64.zip )
    ! grep -qaF "$(basename "$HOME")" "$work/src/OpenRGB Windows 64-bit/OpenRGB.exe" || echo "WARNING: the name of your user folder is in OpenRGB.exe"
    mv "$work/src/OpenRGB.win.amd64.zip" "$work/src/OpenRGB.win.amd64.zip.sha256" "$out/"
}

# in_docker <name> <image>, with the commands on the standard input. The same as .github/workflows/linux.yml.
in_docker() {
    echo "Building $1, log in $out/$1.log"
    { echo 'set -eo pipefail; git_ready() { git config --global --add safe.directory "*"; git clone -q /src /tmp/w/src; cd /tmp/w/src; }; mkdir /tmp/w'; cat; } |
        MSYS_NO_PATHCONV=1 docker run --rm -i -v "$(native "$root"):/src:ro" -v "$(native "$out"):/out" "$2" bash > "$out/$1.log" 2>&1 || { tail -20 "$out/$1.log"; exit 1; }
}

build_linux() {
    local images=registry.gitlab.com/openrgbdevelopers/openrgb-linux-ci-deb-builder debian
    for debian in bookworm trixie; do
        in_docker "$debian" "$images:$debian-amd64" <<EOF
git_ready
./scripts/build-package-files.sh debian/changelog
dpkg-buildpackage -us -B
rm ../openrgb-dbgsym*.deb
for f in ../openrgb*.deb; do cp "\$f" "/out/\$(basename "\$f" _amd64.deb)_${debian}_amd64.deb"; done
EOF
    done
    in_docker fedora fedora:44 <<'EOF'
dnf install -y git rpmdevtools dnf-plugins-core libcurl-devel qt6-qtbase-devel wget unzip < /dev/null
git_ready
mkdir /tmp/hidapi
wget -nv -O /tmp/hidapi/hidapi.zip 'https://gitlab.com/OpenRGBDevelopers/hidapi-hotplug/-/jobs/artifacts/master/download?job=Linux+amd64+F43+rpm'
unzip /tmp/hidapi/hidapi.zip -d /tmp/hidapi
dnf install -y /tmp/hidapi/*.rpm < /dev/null
./scripts/build-package-files.sh fedora/OpenRGB.spec
top=/tmp/rpmbuild
mkdir -p $top/SPECS $top/SOURCES
cp fedora/OpenRGB.spec $top/SPECS
cp -rp . $top/SOURCES/OpenRGB
dnf builddep -y $top/SPECS/OpenRGB.spec < /dev/null
rpmbuild -bb --define "_topdir $top" $top/SPECS/OpenRGB.spec < /dev/null
rm -f $top/RPMS/x86_64/*-debug*.rpm
cp $top/RPMS/x86_64/openrgb*.rpm /out/
EOF
    in_docker appimage "$images:trixie-amd64" <<'EOF'
git_ready
export $(dpkg-architecture)
./scripts/build-appimage.sh qt6 < /dev/null
cp OpenRGB-x86_64.AppImage /out/
EOF
}

if [ -n "$from" ]; then
    out=$(cd "$from" && pwd)
    echo "WARNING: check that the files in $out were built from commit $short"
else
    [ -z "$linux" ] || docker info >/dev/null 2>&1 || fail "Docker is not running (use --windows to leave Linux out)"
    [ -z "$windows" ] || command -v cmd >/dev/null || fail "the Windows version is only built on Windows (use --linux)"
    out=$root/build/$tag # ignored by git
    [ ! -e "$out" ] || fail "$out exists already; delete it, or publish it with --from"
    mkdir -p "$out"
    # Not in the temporary folder: the program keeps the paths of its source, and that one has the name of the user.
    work=$(mktemp -d "$root/build/work-XXXXXX")
    trap 'rm -rf "$work"' EXIT
    [ -z "$windows" ] || build_windows
    [ -z "$linux" ] || build_linux
fi

cd "$out"
shopt -s nullglob
# GitHub replaces characters such as ~ and ^ with dots. Doing it first keeps the names in SHA256SUMS.txt right.
for f in *.zip *.zip.sha256 *.deb *.rpm *.AppImage; do
    clean=${f//[^A-Za-z0-9._+-]/.}
    [ "$f" = "$clean" ] || mv -n "$f" "$clean"
done
files=(*.zip *.zip.sha256 *.deb *.rpm *.AppImage)
[ ${#files[@]} -gt 0 ] || fail "there are no packages in $out"
sha256sum --text "${files[@]}" > SHA256SUMS.txt
files+=(SHA256SUMS.txt)
printf '%s\n' "Release $tag of $repo, commit $short:" "${files[@]/#/  }"
if [ -n "$dry" ]; then echo "Nothing was published. To publish: scripts/release.sh --from \"$out\" $tag"; exit; fi

token=${GH_TOKEN:-${GITHUB_TOKEN:-}}
[ -n "$token" ] || token=$(gh auth token 2>/dev/null || true)
[ -n "$token" ] || token=$(printf 'protocol=https\nhost=github.com\n\n' | git credential fill 2>/dev/null | sed -n 's/^password=//p' || true)
[ -n "$token" ] || fail "no login for GitHub; set GH_TOKEN"
api=${GITHUB_API_URL:-https://api.github.com}/repos/$repo/releases

# The token goes through the standard input, so that it is not visible in the list of processes.
call() { printf 'header = "Authorization: Bearer %s"\n' "$token" | curl -K - -sS --fail-with-body -H 'Accept: application/vnd.github+json' "$@"; }
field() { sed -nE "s/.*\"$1\": *\"([^\"]*)\".*/\1/p" | head -1; }

code=$(call -o /dev/null -w '%{http_code}' "$api/tags/$tag" 2>/dev/null || true)
case $code in 404) ;; 200) fail "the release $tag exists already" ;; *) fail "GitHub answered $code; the files stay in $out" ;; esac

# A draft until every file is there, so that nobody sees half a release.
notes="OpenRGB with support for two more HyperX devices. Built from commit $commit of https://github.com/$repo, based on https://gitlab.com/CalcProgrammer1/OpenRGB (GPL-2.0-or-later).\\n\\nThe .deb and .rpm packages also need hidapi-hotplug: https://gitlab.com/OpenRGBDevelopers/hidapi-hotplug"
draft=$(call -d "{\"tag_name\":\"$tag\",\"target_commitish\":\"$commit\",\"name\":\"OpenRGB HyperX $tag\",\"body\":\"$notes\",\"draft\":true}" "$api") || fail "the release was not created: $draft"
upload=$(field upload_url <<< "$draft"); upload=${upload%%\{*}
id=${upload%/assets}; id=${id##*/}
[[ $id =~ ^[0-9]+$ ]] || fail "GitHub gave an unexpected answer"
undo() { call -X DELETE "$api/$id" >/dev/null || echo "Delete the draft $tag on GitHub yourself" >&2; fail "$1; the files stay in $out. Try again with --from"; }
for f in "${files[@]}"; do
    echo "Uploading $f"
    answer=$(call -H 'Content-Type: application/octet-stream' --data-binary "@$f" "$upload?name=${f//+/%2B}") || undo "$f was not uploaded: $answer"
done
done_=$(call -X PATCH -d '{"draft":false}' "$api/$id") || undo "the release was not published: $done_"
echo "Published: $(field html_url <<< "$done_")"
