// SPDX-License-Identifier: GPL-2.0-only
// Read-only subset of the FF-A protocol from arthurbkeller/sparkbreeze,
// kernel/dgx_spark_fan.c. No binding, mailbox writes or shared page access.
#include <linux/arm_ffa.h>
#include <linux/device.h>
#include <linux/dmi.h>
#include <linux/module.h>
#include <linux/unaligned.h>
#include <linux/uuid.h>

static const uuid_t oem = UUID_INIT(0x884a63a0,0x3285,0x4120,
	0x83,0xaa,0xee,0xc0,0x08,0xa0,0xa5,0x46);
static char result[160];
module_param_string(snapshot, result, sizeof(result), 0444);

static int match(struct device *dev, const void *id)
{
	return uuid_equal(&to_ffa_dev(dev)->uuid, id);
}

static int read_ec(struct ffa_device *f, u32 addr, u8 len, u8 *out)
{
	struct ffa_send_direct_data2 m = {};
	u8 *b = (u8 *)m.data;
	int ret;

	b[0] = 12;
	put_unaligned_le32(addr, b + 1);
	put_unaligned_le32(len, b + 5);
	ret = f->ops->msg_ops->sync_send_receive2(f, &m);
	if (!ret)
		memcpy(out, b, len);
	return ret;
}

static int __init gx10_init(void)
{
	struct device *dev;
	struct ffa_device *f;
	int ret = -ENODEV;
	u8 status, tach[4], native[4], input[8];

	if (!dmi_match(DMI_SYS_VENDOR, "ASUSTeK COMPUTER INC.") ||
	    !dmi_match(DMI_BOARD_NAME, "GX10") ||
	    !dmi_match(DMI_BIOS_VERSION, "GX10DGX.0108.2026.1201.0713"))
		return -ENODEV;
	dev = bus_find_device(&ffa_bus_type, NULL, &oem, match);
	if (!dev)
		return -ENODEV;
	f = to_ffa_dev(dev);
	device_lock(dev);
	if (!dev->driver || strcmp(dev->driver->name, "nvidia-ffa-ec") ||
	    f->vm_id != 0x8003 || f->properties != 0x109 ||
	    !f->ops || !f->ops->msg_ops || !f->ops->msg_ops->sync_send_receive2 ||
	    !f->ops->info_ops || !f->ops->info_ops->api_version_get ||
	    f->ops->info_ops->api_version_get() != FFA_VERSION_1_2)
		goto out;
	ret = read_ec(f, 0x06000504, 1, &status);
	if (ret)
		goto out;
	if (status & 3) {
		ret = -EBUSY;
		goto out;
	}
	ret = read_ec(f, 0x06000704, sizeof(tach), tach);
	if (ret)
		goto out;
	ret = read_ec(f, 0x06000790, sizeof(native), native);
	if (ret)
		goto out;
	ret = read_ec(f, 0x06000800, sizeof(input), input);
	if (!ret)
		scnprintf(result, sizeof(result),
			  "status=%02x tach_le16=%u,%u native_raw=%4phN input_raw=%8phN",
			  status, get_unaligned_le16(tach), get_unaligned_le16(tach+2),
			  native, input);
out:
	device_unlock(dev);
	put_device(dev);
	return ret;
}
static void __exit gx10_exit(void) {}
module_init(gx10_init);
module_exit(gx10_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("ASUS GX10 read-only FF-A fan snapshot");
