# SPDX-License-Identifier: GPL-2.0-only
# 16+32 MiB layout inside the OEM 48 MiB first slot. This is for upgrades
# of a running slot1 system only. No install, env update or slot switching.

zte_slot1_check_mtd() {
	local name="$1" start="$2" size="$3" writable="$4" idx dir flags

	idx="$(find_mtd_index "$name")"
	case "$idx" in ''|*[!0-9]*) return 1 ;; esac
	dir="/sys/class/mtd/mtd$idx"
	[ "$(cat "$dir/name")" = "$name" ] &&
		[ "$(cat "$dir/offset")" = "$((start * 1048576))" ] &&
		[ "$(cat "$dir/size")" = "$((size * 1048576))" ] &&
		[ "$(cat "$dir/erasesize")" = 131072 ] &&
		[ "$(cat "$dir/writesize")" = 2048 ] || return 1
	flags="$(cat "$dir/flags")" || return 1
	[ -n "$flags" ] && [ "$(( (flags & 0x400) != 0 ))" = "$writable" ] || return 1
	# Initial qualification is for a device with no bad blocks in slot 1.
	[ "$writable" = 0 ] || {
		[ "$(cat "$dir/bad_blocks")" = 0 ] && [ "$(cat "$dir/ecc_failures")" = 0 ]
	}
}

zte_slot1_check_image() {
	local board="$1" img="$2" id dir cmd members control ksz rsz

	case "$board" in
		*-slot1) ;;
		*) v "Slot 1 diagnostics are read-only"; return 1 ;;
	esac
	[ -z "$(find_mtd_index kernel1)" ] &&
		zte_slot1_check_mtd kernel 23 16 1 &&
		zte_slot1_check_mtd ubi 39 32 1 &&
		zte_slot1_check_mtd kernel2 71 48 0 &&
		zte_slot1_check_mtd osgi1 119 44 0 &&
		zte_slot1_check_mtd osgi2 163 44 0 &&
		zte_slot1_check_mtd plugin_data 207 49 0 || {
			v "Slot 1 MTD layout, protection or NAND health check failed"
			return 1
		}

	# Require exactly the archive produced by sysupgrade-tar.sh. The stock
	# NAND checker also accepts raw FIT/UBI files and checks CONTROL by size.
	id="${board//,/_}"
	dir="sysupgrade-$id"
	cmd="$(identify_if_gzip "$img")cat"
	nand_verify_if_gzip_file "$img" "$cmd" || return 1
	nand_verify_tar_file "$img" "$cmd" || return 1
	members="$($cmd < "$img" | tar tf -)" || return 1
	[ "$members" = "$(printf '%s\n' "$dir/" "$dir/CONTROL" "$dir/kernel" "$dir/root")" ] || {
		v "Expected one $dir archive with CONTROL, kernel and root"
		return 1
	}
	control="$($cmd < "$img" | tar xOf - "$dir/CONTROL")" || return 1
	[ "$control" = "BOARD=$id" ] &&
		[ "$(identify_tar "$img" "$cmd" "$dir/kernel")" = fit ] &&
		[ "$(identify_tar "$img" "$cmd" "$dir/root")" = squashfs ] || {
			v "Slot 1 requires matching CONTROL, FIT kernel and SquashFS root"
			return 1
		}
	ksz="$($cmd < "$img" | tar xOf - "$dir/kernel" | wc -c)"
	rsz="$($cmd < "$img" | tar xOf - "$dir/root" | wc -c)"
	[ "$ksz" -ge 4096 ] && [ "$ksz" -le $((16 * 1048576)) ] &&
		[ "$rsz" -ge 4096 ] && [ "$rsz" -le $((160 * 126976)) ] || {
			v "Slot 1 image size exceeds the NAND budget or is truncated"
			return 1
		}
}
