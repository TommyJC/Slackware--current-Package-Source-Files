#!/bin/bash

# Copyright 2025 Christoph Willing,  Sydney Australia
# Copyright 2026  Patrick J. Volkerding, Sebeka, Minnesota, USA
# All rights reserved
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

# If a bcachefs module has been installed for a previous kernel version,
# update the bcachefs kernel module for the new kernel.
#
# Also repairs the same-version case: if the dkms database still reports
# the module "installed" for the current kernel but its files are missing
# from /lib/modules (e.g. the modules tree was purged or replaced by a
# kernel package reinstall without a preceding "dkms remove"), the hook
# forces a reinstall so the files and depmod data are restored.
#
# Requires: dkms


[ -z $KERNEL_VERSION ] && {
  echo "  No KERNEL_VERSION provided. Exiting now."
  exit
}
echo "Checking status of bcachefs kernel module..."

if [ -x /usr/sbin/dkms ]; then
  # Find existing bcachefs module
  BCACHEFS_MODULE=$(dkms status |grep bcachefs |tail -1|cut -d',' -f1|cut -d : -f1)

  # If there is a previously installed bcachefs module
  if [ x"$BCACHEFS_MODULE" = "x" ]; then
    echo "  No DKMS installed bcachefs kernel module found."
  else
    echo "  Found BCACHEFS_MODULE = $BCACHEFS_MODULE"
    # Is it already installed for this kernel version?
    if [ "$(dkms status -m bcachefs -k $KERNEL_VERSION |cut -d' ' -f 4)" = "installed" ]; then
      # A stale dkms database can report "installed" even though the
      # module files are gone (purged or replaced modules tree). Verify
      # the main module actually resolves for this kernel before doing
      # nothing; if it does not, force a reinstall.
      if modinfo -k "$KERNEL_VERSION" "${BCACHEFS_MODULE%%/*}" > /dev/null 2>&1; then
        # Nothing to do
        echo "  Module $BCACHEFS_MODULE is already installed for kernel $KERNEL_VERSION."
      else
        echo "  Module $BCACHEFS_MODULE reported installed for kernel $KERNEL_VERSION"
        echo "  but the module files are missing; forcing reinstall."
        dkms install --force "$BCACHEFS_MODULE" -k "$KERNEL_VERSION"
      fi
    else
      # Update bcachefs kernel module for new kernel version
      echo "  Installing bcachefs kernel module $BCACHEFS_MODULE for kernel version $KERNEL_VERSION:"
      dkms install $BCACHEFS_MODULE -k $KERNEL_VERSION
    fi
  fi
fi

