#!/bin/sh

# Copyright 2017, 2018, 2023, 2024, 2026  Patrick J. Volkerding, Sebeka, Minnesota, USA
# Copyright 2021  Heinz Wiesinger, Amsterdam, The Netherlands
# All rights reserved.
#
# Redistribution and use of this script, with or without modification, is
# permitted provided that the following conditions are met:
#
# 1. Redistributions of this script must retain the above copyright
#    notice, this list of conditions and the following disclaimer.
#
#  THIS SOFTWARE IS PROVIDED BY THE AUTHOR ``AS IS'' AND ANY EXPRESS OR IMPLIED
#  WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF
#  MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED.  IN NO
#  EVENT SHALL THE AUTHOR BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
#  SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
#  PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS;
#  OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
#  WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
#  OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
#  ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

# Call this script with the version of the Vulkan-LoaderAndValidationLayers-sdk
# that you would like to fetch the sources for. This will fetch the SDK from
# github, and then look at the revisions listed in the external_revisions
# directory to fetch the proper glslang, SPIRV-Headers, and SPIRV-Tools.
#
# Example:  VERSION=1.4.341.1 ./fetch-sources.sh

VERSION=${VERSION:-latest}

get_known_good() {
JSON_PATH=$1
DEP=$2
KEY=$3

DEP_COMMIT=$(python3 - << EOF
import json
with open('$JSON_PATH') as f:
	known_good = json.load(f)
name = '$DEP'
headers = next(commit for commit in known_good['$KEY'] if commit['name'] == name)
print(headers['commit'])
EOF
)

echo $DEP_COMMIT
}

rm -f *.tar.?z *.fetched release_notes.html

wget https://vulkan.lunarg.com/doc/view/$VERSION/linux/release_notes.html

VERSION=$(grep "Vulkan SDK" release_notes.html | head -n 1 | cut -f 2- -d ">" | cut -f 3 -d " ")
echo $VERSION > VERSION

# The release notes format changed: repos are now listed as markdown links with
# /tree/<tag> URLs instead of the old href="/commit/<hash>" format.
# Extract all github.com tree URLs and derive REPO and COMMIT (tag or hash) from them.
# As of 1.4.370 some repos (e.g. VulkanCapsViewer) are listed with a bare commit
# URL (https://github.com/OWNER/REPO/<hash>) instead of /tree/<ref>; match those
# too. The ref is the last path component in either format.
for i in $({ grep -oP 'https://github\.com/[^/]+/[^/]+/tree/[^)"]+' release_notes.html
             grep -oP 'https://github\.com/[^/]+/[^/]+/[0-9a-f]{40}' release_notes.html
           } | sort -u); do
  COMMIT=$(echo $i | sed 's|.*/||')
  REPO=$(echo $i | grep -oP 'https://github\.com/[^/]+/[^/]+')
  NAME=$(basename $REPO)
  echo ""
  echo "$NAME"
  echo ""

  # release notes for bugfix releases contain the repo list multiple times
  # only create tarballs for the most recent ones (on top)
  if ! [ -e $NAME.fetched ]; then
    git clone $REPO $NAME-$COMMIT
    cd $NAME-$COMMIT
      git reset --hard $COMMIT || git reset --hard origin/$COMMIT
      git submodule update --init --recursive
      git describe --tags > .git-version
    cd ..
    tar --exclude-vcs -cf $NAME-$COMMIT.tar $NAME-$COMMIT
    plzip -9 $NAME-$COMMIT.tar
    touch $NAME.fetched

    if [ "$NAME" = "glslang" -a ! -e SPIRV-Headers.fetched ]; then
      SPIRV_HEADERS_COMMIT=$(get_known_good glslang-$COMMIT/known_good.json spirv-tools/external/spirv-headers commits)

      git clone https://github.com/KhronosGroup/SPIRV-Headers.git SPIRV-Headers-$SPIRV_HEADERS_COMMIT
      cd SPIRV-Headers-$SPIRV_HEADERS_COMMIT
        git reset --hard $SPIRV_HEADERS_COMMIT || git reset --hard origin/$SPIRV_HEADERS_COMMIT
        git submodule update --init --recursive
        git describe --tags > .git-version
      cd ..
      tar --exclude-vcs -cf SPIRV-Headers-$SPIRV_HEADERS_COMMIT.tar SPIRV-Headers-$SPIRV_HEADERS_COMMIT
      plzip -9 SPIRV-Headers-$SPIRV_HEADERS_COMMIT.tar
      rm -rf SPIRV-Headers-$SPIRV_HEADERS_COMMIT
      touch SPIRV-Headers.fetched
    elif [ "$NAME" = "Vulkan-ValidationLayers" -a ! -e robin-hood-hashing.fetched ]; then
      ROBIN_HOOD_COMMIT=$(get_known_good Vulkan-ValidationLayers-$COMMIT/scripts/known_good.json robin-hood-hashing repos)

      if [ -n "$ROBIN_HOOD_COMMIT" ]; then
        git clone https://github.com/martinus/robin-hood-hashing.git robin-hood-hashing-$ROBIN_HOOD_COMMIT
        cd robin-hood-hashing-$ROBIN_HOOD_COMMIT
          git reset --hard $ROBIN_HOOD_COMMIT || git reset --hard origin/$ROBIN_HOOD_COMMIT
          git submodule update --init --recursive
          git describe --tags > .git-version
        cd ..
        tar --exclude-vcs -cf robin-hood-hashing-$ROBIN_HOOD_COMMIT.tar robin-hood-hashing-$ROBIN_HOOD_COMMIT
        plzip -9 robin-hood-hashing-$ROBIN_HOOD_COMMIT.tar
        rm -rf robin-hood-hashing-$ROBIN_HOOD_COMMIT
      fi
      touch robin-hood-hashing.fetched
    elif [ "$NAME" = "Vulkan-Profiles" ]; then
      if [ ! -e jsoncpp.fetched ]; then
        JSONCPP_COMMIT=$(get_known_good Vulkan-Profiles-$COMMIT/scripts/known_good.json jsoncpp repos)

        git clone https://github.com/open-source-parsers/jsoncpp.git jsoncpp-$JSONCPP_COMMIT
        cd jsoncpp-$JSONCPP_COMMIT
          git reset --hard $JSONCPP_COMMIT || git reset --hard origin/$JSONCPP_COMMIT
          git submodule update --init --recursive
          git describe --tags > .git-version
        cd ..
        tar --exclude-vcs -cf jsoncpp-$JSONCPP_COMMIT.tar jsoncpp-$JSONCPP_COMMIT
        plzip -9 jsoncpp-$JSONCPP_COMMIT.tar
        rm -rf jsoncpp-$JSONCPP_COMMIT
        touch jsoncpp.fetched
      fi
      if [ ! -e valijson.fetched ]; then
        VALIJSON_COMMIT=$(get_known_good Vulkan-Profiles-$COMMIT/scripts/known_good.json valijson repos)

        git clone https://github.com/tristanpenman/valijson.git valijson-$VALIJSON_COMMIT
        cd valijson-$VALIJSON_COMMIT
          git reset --hard $VALIJSON_COMMIT || git reset --hard origin/$VALIJSON_COMMIT
          # Intentionally skipping the submodules, as those result in a huge source tarball
          #git submodule update --init --recursive
          git describe --tags > .git-version
        cd ..
        tar --exclude-vcs -cf valijson-$VALIJSON_COMMIT.tar valijson-$VALIJSON_COMMIT
        plzip -9 valijson-$VALIJSON_COMMIT.tar
        rm -rf valijson-$VALIJSON_COMMIT
        touch valijson.fetched
      fi
    fi

    rm -rf $NAME-$COMMIT
  fi

done

# VulkanMemoryAllocator and VulkanCapsViewer use releases/tag URLs, not /tree/.
for i in $(grep -oP 'https://github\.com/[^/]+/[^/]+/releases/tag/[^)"]+' release_notes.html | sort -u); do
  TAG=$(echo $i | sed 's|.*/releases/tag/||')
  REPO=$(echo $i | grep -oP 'https://github\.com/[^/]+/[^/]+')
  NAME=$(basename $REPO)
  echo ""
  echo "$NAME"
  echo ""

  if ! [ -e $NAME.fetched ]; then
    git clone $REPO $NAME-$TAG
    cd $NAME-$TAG
      git reset --hard $TAG || git reset --hard origin/$TAG
      git submodule update --init --recursive
      git describe --tags > .git-version
    cd ..
    tar --exclude-vcs -cf $NAME-$TAG.tar $NAME-$TAG
    plzip -9 $NAME-$TAG.tar
    rm -rf $NAME-$TAG
    touch $NAME.fetched
  fi
done

# Vulkan-ExtensionLayer uses vulkan-sdk-X.Y.Z tag format (without the patch level)
if ! [ -e "Vulkan-ExtensionLayer.fetched" ]; then
    SDK_TAG="vulkan-sdk-$(echo $VERSION | cut -d. -f1-3)"
    git clone https://github.com/KhronosGroup/Vulkan-ExtensionLayer.git Vulkan-ExtensionLayer-$SDK_TAG
    cd Vulkan-ExtensionLayer-$SDK_TAG
      git reset --hard $SDK_TAG || git reset --hard origin/$SDK_TAG || \
      git reset --hard sdk-$VERSION || git reset --hard origin/sdk-$VERSION || \
      git reset --hard sdk-$VERSION-TAG || git reset --hard origin/sdk-$VERSION-TAG || \
      git reset --hard sdk.$VERSION-TAG || git reset --hard origin/sdk.$VERSION-TAG
      git submodule update --init --recursive
      git describe --tags > .git-version
    cd ..
    tar --exclude-vcs -cf Vulkan-ExtensionLayer-$SDK_TAG.tar Vulkan-ExtensionLayer-$SDK_TAG
    plzip -9 Vulkan-ExtensionLayer-$SDK_TAG.tar
    rm -rf Vulkan-ExtensionLayer-$SDK_TAG
    touch Vulkan-ExtensionLayer.fetched
fi

rm -f *.fetched

# Adding this kludge since 1.3.268 is somehow pulling a bad shaderc (the
# commit referenced can't be found in the repo, and a mostly empty archive
# is produced.) So, if we find an unreasonably small shaderc, just pull a
# recent one.
if [ "$(tar tf shaderc-*.tar.lz | wc -l)" -lt "7" ]; then
  rm shaderc-*.tar.*
  lftpget https://github.com/google/shaderc/archive/refs/tags/v2026.5.tar.gz  
  mv v2026.5.tar.gz shaderc-2026.5.tar.gz
  gzip -d shaderc-2026.5.tar.gz
  plzip -9 shaderc-2026.5.tar
fi
