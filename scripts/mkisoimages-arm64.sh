#!/bin/sh
#
# Makes a bootable arm64 ISO image. arm64 boots only through UEFI, so this is
# mkisoimages-amd64.sh without the BIOS boot code, like FreeBSD's
# release/arm64/mkisoimages.sh.
#
# Usage:
#
# mkisoimages-arm64.sh [-b] image-label image-name base-bits-dir [extra-bits-dir]
#
# Where -b is passed if the ISO image should be made bootable.

set -e

HERE="$(dirname "$(readlink -f "${0}")")"
# make_esp_file names the loader after TARGET (EFI/BOOT/bootaa64.efi), not the host
TARGET=arm64
. ${HERE}/install-boot.sh

if [ -z $ETDUMP ]; then
    ETDUMP=etdump
fi

if [ -z $MAKEFS ]; then
    MAKEFS=makefs
fi

if [ -z $MKIMG ]; then
    MKIMG=mkimg
fi

if [ "$1" = "-b" ]; then
    BASEBITSDIR="$4"

    # Make EFI system partition.
    espfilename=$(mktemp /tmp/efiboot.XXXXXX)
    # ESP file size in KB.
    espsize="4096"
    make_esp_file ${espfilename} ${espsize} ${BASEBITSDIR}/boot/loader.efi
    bootable="-o bootimage=efi;${espfilename} -o no-emul-boot -o platformid=efi"

    shift
else
    BASEBITSDIR="$3"
    bootable=""
fi

if [ $# -lt 3 ]; then
    echo "Usage: $0 [-b] image-label image-name base-bits-dir [extra-bits-dir]"
    exit 1
fi

LABEL=`echo "$1" | tr '[:lower:]' '[:upper:]'`; shift
NAME="$1"; shift

publisher=" "
$MAKEFS -t cd9660 $bootable -o rockridge -o label="$LABEL" -o publisher="$publisher" "$NAME" "$@"
rm -f "$BASEBITSDIR/etc/fstab"
rm -f ${espfilename}

if [ "$bootable" != "" ]; then
    # Look for the EFI System Partition image we dropped in the ISO image.
    for entry in `$ETDUMP --format shell $NAME`; do
        eval $entry
        if [ "$et_platform" = "efi" ]; then
            espstart=`expr $et_lba \* 2048`
            espsize=`expr $et_sectors \* 512`
            espparam="-p efi::$espsize:$espstart"
            break
        fi
    done

    # Create a GPT that points at the ESP, so that the image also boots
    # when written to a USB stick or attached as a disk
    imgsize=`stat -f %z "$NAME"`
    $MKIMG -s gpt \
        --capacity $imgsize \
        $espparam \
        -o hybrid.img

    # Drop the PMBR and GPT into the System Area of the ISO.
    dd if=hybrid.img of="$NAME" bs=32k count=1 conv=notrunc
    rm -f hybrid.img
fi
