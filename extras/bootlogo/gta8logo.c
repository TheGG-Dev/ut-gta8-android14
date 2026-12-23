// SPDX-License-Identifier: GPL-2.0
/*
 * gta8logo: expose the bootloader logo buffer of the Galaxy Tab A8 (SM-X200)
 * as /dev/gta8logo so userspace can replace the picture that stays on screen
 * while Ubuntu Touch boots (the display keeps scanning this buffer until the
 * compositor takes over).
 *
 * The region is the device tree's reserved "logobuffer@9e000000" (10.4 MB),
 * set aside by the bootloader for exactly this purpose. Nothing else is
 * exposed: read/write are clamped to that range.
 *
 * SAFETY: sprd_dpu frees this region (free_reserved_area) when the compositor
 * shows its first frame, after which the pages belong to the kernel again.
 * Writing then would corrupt memory, so writes are only accepted in the first
 * WRITE_WINDOW_S seconds after boot, and only once per boot.
 */
#include <linux/fs.h>
#include <linux/io.h>
#include <linux/miscdevice.h>
#include <linux/mm.h>
#include <linux/module.h>
#include <linux/uaccess.h>
#include <linux/slab.h>
#include <linux/vmalloc.h>
#include <linux/timekeeping.h>

#define LOGO_BASE 0x9e000000UL
#define LOGO_SIZE 0x009e4000UL

static void *logo;
static bool written;
#define WRITE_WINDOW_S 20
static struct page **pages;

static ssize_t gl_read(struct file *f, char __user *buf, size_t len, loff_t *pos)
{
	if (*pos >= LOGO_SIZE)
		return 0;
	len = min_t(size_t, len, LOGO_SIZE - *pos);
	if (copy_to_user(buf, logo + *pos, len))
		return -EFAULT;
	*pos += len;
	return len;
}

static ssize_t gl_write(struct file *f, const char __user *buf, size_t len, loff_t *pos)
{
	if (ktime_get_boot_ns() > (u64)WRITE_WINDOW_S * NSEC_PER_SEC)
		return -EPERM;          /* logo memory may already be freed */
	if (*pos >= LOGO_SIZE)
		return -ENOSPC;
	len = min_t(size_t, len, LOGO_SIZE - *pos);
	if (copy_from_user(logo + *pos, buf, len))
		return -EFAULT;
	*pos += len;
	return len;
}

static loff_t gl_llseek(struct file *f, loff_t off, int whence)
{
	return fixed_size_llseek(f, off, whence, LOGO_SIZE);
}

static int gl_open(struct inode *i, struct file *f)
{
	if ((f->f_mode & FMODE_WRITE) && written)
		return -EPERM;          /* write-once per boot */
	if (f->f_mode & FMODE_WRITE)
		written = true;
	return 0;
}

static const struct file_operations gl_fops = {
	.owner = THIS_MODULE,
	.open = gl_open,
	.read = gl_read,
	.write = gl_write,
	.llseek = gl_llseek,
};

static struct miscdevice gl_dev = {
	.minor = MISC_DYNAMIC_MINOR,
	.name = "gta8logo",
	.fops = &gl_fops,
	.mode = 0600,
};

static int __init gl_init(void)
{
	/* Reserved System RAM. Map its pages write-combined (uncached, like a
	 * framebuffer) so writes reach RAM directly and the display engine,
	 * which reads RAM without going through the CPU caches, sees them. */
	unsigned long i, n = LOGO_SIZE >> PAGE_SHIFT;

	pages = kcalloc(n, sizeof(*pages), GFP_KERNEL);
	if (!pages)
		return -ENOMEM;
	for (i = 0; i < n; i++)
		pages[i] = pfn_to_page((LOGO_BASE >> PAGE_SHIFT) + i);
	logo = vmap(pages, n, VM_MAP, pgprot_writecombine(PAGE_KERNEL));
	if (!logo) {
		kfree(pages);
		return -ENOMEM;
	}
	return misc_register(&gl_dev);
}

static void __exit gl_exit(void)
{
	misc_deregister(&gl_dev);
	vunmap(logo);
	kfree(pages);
}

module_init(gl_init);
module_exit(gl_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Galaxy Tab A8 bootloader logo buffer access");
