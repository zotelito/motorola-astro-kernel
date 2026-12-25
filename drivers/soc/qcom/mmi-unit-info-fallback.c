// SPDX-License-Identifier: GPL-2.0
/*
 * Built-in fallback producer of the Motorola "unit info" record in SMEM.
 *
 * Motorola's modem firmware reads a 1024-byte record from shared memory
 * (SMEM item SMEM_ID_VENDOR0 = 134) that describes the unit: device name,
 * radio variant, hardware revision, serial, carrier, power-up reason.
 * The official producer is the out-of-tree module mmi_info.ko
 * (MotorolaMobilityLLC/motorola-kernel-modules, drivers/mmi_info/
 * mmi_unit_info.c, tag MMI-RPLS31.Q2-63-10-2-9), which userspace has to load.
 * The consumer (log_modem_sfr() in pil-q6v5-mss.c) is already in this tree.
 *
 * When mmi_info.ko is not loaded, the modem boots without that record.
 * This file publishes the very same record from inside the kernel, before
 * userspace can start the modem. Data sources, layout and size are the same
 * as in mmi_unit_info.c, so loading mmi_info.ko later is harmless: it finds
 * the same SMEM item (same id and size) and writes the same contents.
 *
 * Intentionally NOT done here: /proc/unitinfo, /proc/bootinfo, sysfs entries
 * (those stay with mmi_info.ko) and anything that touches EFS, persist or the
 * modem partitions. Serial/barcode are copied to SMEM (as the module does) but
 * are never printed to the kernel log.
 *
 * Based on: Copyright (C) 2013, 2018 Motorola Mobility LLC (GPL v2).
 */

#include <linux/err.h>
#include <linux/init.h>
#include <linux/io.h>
#include <linux/jiffies.h>
#include <linux/kernel.h>
#include <linux/of.h>
#include <linux/slab.h>
#include <linux/string.h>
#include <linux/types.h>
#include <linux/workqueue.h>
#include <soc/qcom/smem.h>

#include "mmi-unit-info.h"

#define MMI_UNIT_INFO_VER		3
#define SERIALNO_MAX_LEN		64
#define ANDROIDBOOT_DEVICE_MAX_LEN	32

#define MMI_UI_RETRY_MS			250
#define MMI_UI_RETRY_MAX		240	/* ~60 s in total */

static struct delayed_work mmi_ui_work;
static unsigned int mmi_ui_tries;

/*
 * Copy the value of "key" (for instance "androidboot.radio=") from the
 * kernel command line. The key must start a word. Returns true if found.
 */
static bool mmi_ui_bootarg(const char *cmdline, const char *key,
			   char *dst, size_t dstlen)
{
	const char *p = cmdline;
	size_t klen = strlen(key);
	size_t n;

	if (!cmdline)
		return false;

	while ((p = strstr(p, key)) != NULL) {
		if (p == cmdline || p[-1] == ' ') {
			p += klen;
			n = strcspn(p, " ");
			if (n >= dstlen)
				n = dstlen - 1;
			memcpy(dst, p, n);
			dst[n] = '\0';
			return true;
		}
		p += klen;
	}
	return false;
}

static struct mmi_unit_info *mmi_ui_build(void)
{
	struct mmi_unit_info *ui;
	struct device_node *np;
	const char *s;
	char radio_str[RADIO_MAX_LEN] = "";
	char device[ANDROIDBOOT_DEVICE_MAX_LEN] = "";
	char carrier[CARRIER_MAX_LEN] = "";
	char serialno[SERIALNO_MAX_LEN] = "";
	const char *bootargs = NULL;
	u32 radio = 0, system_rev = 0, serial_low = 0, serial_high = 0;
	u32 pu_reason = 0;
	char baseband[BASEBAND_MAX_LEN] = "";	/* from /chosen "mmi,baseband", as mmi_info.ko does */

	ui = kzalloc(SMEM_KERNEL_RESERVE_SIZE, GFP_KERNEL);
	if (!ui)
		return NULL;

	np = of_find_node_by_path("/chosen");
	if (np) {
		of_property_read_u32(np, "mmi,powerup_reason", &pu_reason);
		of_property_read_u32(np, "linux,hwrev", &system_rev);
		of_property_read_u32(np, "linux,seriallow", &serial_low);
		of_property_read_u32(np, "linux,serialhigh", &serial_high);
		if (!of_property_read_string(np, "mmi,baseband", &s))
			strlcpy(baseband, s, sizeof(baseband));
		if (of_property_read_string(np, "bootargs", &bootargs))
			bootargs = NULL;
	}
	if (!bootargs)
		bootargs = saved_command_line;

	if (mmi_ui_bootarg(bootargs, "androidboot.radio=",
			   radio_str, sizeof(radio_str))) {
		if (kstrtouint(radio_str, 16, &radio) < 0)
			radio = 0;
	}
	mmi_ui_bootarg(bootargs, "androidboot.device=", device, sizeof(device));
	mmi_ui_bootarg(bootargs, "androidboot.carrier=", carrier,
		       sizeof(carrier));
	mmi_ui_bootarg(bootargs, "androidboot.serialno=", serialno,
		       sizeof(serialno));

	ui->version = MMI_UNIT_INFO_VER;
	ui->system_rev = system_rev;
	ui->system_serial_low = serial_low;
	ui->system_serial_high = serial_high;
	strlcpy(ui->machine, "", MACHINE_MAX_LEN);
	strlcpy(ui->barcode, serialno, BARCODE_MAX_LEN);
	strlcpy(ui->baseband, baseband, BASEBAND_MAX_LEN);
	strlcpy(ui->carrier, carrier, CARRIER_MAX_LEN);
	strlcpy(ui->device, device, DEVICE_MAX_LEN);
	ui->radio = radio;
	strlcpy(ui->radio_str, radio_str, RADIO_MAX_LEN);
	ui->powerup_reason = pu_reason;

	if (np)
		of_node_put(np);

	return ui;
}

static void mmi_ui_publish(struct work_struct *work)
{
	struct mmi_unit_info *ui, *smem_ui;

	smem_ui = smem_alloc(SMEM_ID_VENDOR0, SMEM_KERNEL_RESERVE_SIZE, 0,
			     SMEM_ANY_HOST_FLAG);
	if (IS_ERR_OR_NULL(smem_ui)) {
		/* SMEM driver not probed yet (-EPROBE_DEFER) or not ready */
		if (++mmi_ui_tries < MMI_UI_RETRY_MAX) {
			schedule_delayed_work(&mmi_ui_work,
				msecs_to_jiffies(MMI_UI_RETRY_MS));
		} else {
			pr_err("mmi_unit_info fallback: SMEM item %d unavailable, giving up\n",
			       SMEM_ID_VENDOR0);
		}
		return;
	}

	ui = mmi_ui_build();
	if (!ui) {
		pr_err("mmi_unit_info fallback: out of memory\n");
		return;
	}

	/* SMEM is mapped as device memory: use the io accessors */
	memcpy_toio((void __iomem *)smem_ui, ui, SMEM_KERNEL_RESERVE_SIZE);
	wmb();

	pr_info("mmi_unit_info fallback: SMEM item %d published (version=0x%02x device='%s' radio=0x%x radio_str='%s' system_rev=0x%04x carrier='%s' baseband='%s' pu_reason=0x%08x serial=%s)\n",
		SMEM_ID_VENDOR0, ui->version, ui->device, ui->radio,
		ui->radio_str, ui->system_rev, ui->carrier, ui->baseband,
		ui->powerup_reason,
		(ui->system_serial_low || ui->system_serial_high ||
		 ui->barcode[0]) ? "set" : "unset");

	kfree(ui);
}

static int __init mmi_unit_info_fallback_init(void)
{
	INIT_DELAYED_WORK(&mmi_ui_work, mmi_ui_publish);
	/* run as early as possible: this is a late_initcall, SMEM is arch_initcall */
	schedule_delayed_work(&mmi_ui_work, 0);
	return 0;
}
late_initcall(mmi_unit_info_fallback_init);
