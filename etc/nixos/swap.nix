{ ... }:

# Two layers of swap, used in priority order.
#
# zram (priority 100) is a compressed block device living in RAM: pages
# swapped there are compressed with zstd (~3:1 on typical anonymous memory)
# instead of hitting the disk, so it costs CPU rather than I/O and wears
# nothing out. It takes everything until it fills up.
#
# /swapfile (priority 0) is the 32 GiB overflow on the NVMe root. It only
# starts being used once zram is full -- the safety net that keeps the OOM
# killer away during a big Nix build with games/browsers still open.
{
  # memoryPercent is the *uncompressed* capacity of the zram device, not the
  # RAM it consumes: 50% of 31 GiB = ~15.5 GiB of swap that physically
  # occupies roughly 5 GiB once compressed.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 50;
    priority = 100;
  };

  # size is in MiB. NixOS creates the file on activation if it is missing or
  # the wrong size, with `dd if=/dev/zero` -- the first rebuild after adding
  # this writes 32 GiB to the NVMe, so it takes a minute.
  swapDevices = [
    {
      device = "/swapfile";
      size = 32768;
      priority = 0;
    }
  ];

  boot.kernel.sysctl = {
    # Default is 60, tuned for swap that costs a disk seek. Here the first
    # swap tier is RAM, so pushing cold anonymous pages out is cheaper than
    # dropping file cache: 180 tells the kernel to prefer it.
    "vm.swappiness" = 180;
    # Swap readahead, as 2^n pages. Pointless for zram (no seek latency to
    # amortise) and nearly free to skip on NVMe, so read one page at a time.
    "vm.page-cluster" = 0;
  };
}
