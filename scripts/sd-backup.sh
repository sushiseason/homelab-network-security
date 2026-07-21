#!/usr/bin/env bash
#
# SD card backup / imaging workflow
# ---------------------------------
# Images the Pi's running microSD card, then shrinks the image with PiShrink so
# it can be written to a smaller card or archived compactly. Used to migrate to
# a new high-endurance card and to keep a fast-recovery image on hand.
#
# WHY: an SD card is the most failure-prone part of a Pi. A recent shrunk image
# turns "card died" from a rebuild-from-scratch afternoon into a 10-minute
# re-flash.
#
# This documents the workflow — read and adapt paths/devices to your own host.
# Running dd against the wrong device destroys data; confirm device names with
# `lsblk` before doing anything.

set -euo pipefail

# --- Config -----------------------------------------------------------------
SRC_DEVICE="/dev/mmcblk0"                       # the running SD card (verify!)
IMG_PATH="/mnt/external-ssd/homelab-pi.img"     # write image to external SSD,
                                                # NOT back onto the SD card
SHRUNK_PATH="/mnt/external-ssd/homelab-pi-small.img"

# --- 1. Quiesce services (reduce chance of an inconsistent image) -----------
# Stopping the busiest writers before imaging a live card lowers the risk of a
# torn write. Adjust to the services on your host.
echo "[*] Stopping services before imaging..."
sudo systemctl stop pihole-FTL unbound || true

# --- 2. Image the card with dd ----------------------------------------------
# bs=4M is a reasonable block size; status=progress shows a live throughput.
echo "[*] Imaging ${SRC_DEVICE} -> ${IMG_PATH} ..."
sudo dd if="${SRC_DEVICE}" of="${IMG_PATH}" bs=4M status=progress conv=fsync

# --- 3. Restart services ----------------------------------------------------
echo "[*] Restarting services..."
sudo systemctl start pihole-FTL unbound || true

# --- 4. Shrink the image with PiShrink --------------------------------------
# PiShrink trims the image down to the used size and sets it to auto-expand the
# filesystem on first boot of the new card. (Install from the PiShrink project.)
echo "[*] Shrinking image..."
sudo pishrink.sh "${IMG_PATH}" "${SHRUNK_PATH}"

echo "[+] Done. Shrunk image at: ${SHRUNK_PATH}"
echo
echo "Next steps (performed from a separate machine):"
echo "  1. Copy the shrunk image to your workstation."
echo "  2. Write it to the new card with Raspberry Pi Imager (or dd)."
echo "  3. Power the Pi off, swap the card, boot, and verify with"
echo "     scripts/health-check.sh."
echo
echo "Keep the OLD card untouched for a few days as a rollback before wiping it."
