{ config, lib, pkgs, inputs, ... }:

# Fortnite / Easy Anti-Cheat Linux v2 -- EXPERIMENTAL.
#
# Adds a second boot entry, "eac", that runs CachyOS's prebuilt kernel signed
# with the CachyOS EAC key (from github:xddxdd/nix-cachyos-kernel, flake input
# `nix-cachyos-kernel`). The normal NixOS entry keeps the regular kernel and
# everything else: pick "eac" in the boot menu only to play.
#
# EAC also needs, outside of Nix (firmware setup):
#   - Secure Boot ON, TPM 2.0 ON, IOMMU ON (AMD-Vi / VT-d).
#   - The firmware must trust the CachyOS EAC CA, which signs both this
#     systemd-boot and the kernel. This config puts the certificate at
#     /etc/cachyos-eac/cachyos-eac-ca.der; copy it to the ESP or a FAT USB
#     stick and APPEND it to the "db" in the firmware's Secure Boot key
#     management (append, not replace -- keep the Microsoft keys).
#
# Only CachyOS-signed modules load under this kernel: out-of-tree modules
# built by NixOS (VirtualBox, DKMS-style drivers) are disabled in the "eac"
# entry below. NVIDIA works, but with the 580 driver CachyOS ships signed.

let
  cachy = pkgs.cachyosKernels;
  esp = config.boot.loader.efi.efiSysMountPoint;
in
{
  # Exposes the flake's packages as pkgs.cachyosKernels.*. "pinned" uses the
  # exact nixpkgs the upstream binary cache was built from (cache hits).
  nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ];

  # Upstream binary cache (the input's own nixConfig is not applied to
  # inputs, so it must be declared here).
  nix.settings.substituters = [ "https://cache.lantian.pub/lantian" ];
  nix.settings.trusted-public-keys = [
    "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
  ];

  # The firmware boots systemd-boot first, for every entry, so the loader
  # itself must carry a signature the firmware trusts: replace the NixOS
  # build with CachyOS's signed copy after every bootloader install.
  boot.loader.systemd-boot.extraInstallCommands = ''
    for f in ${esp}/EFI/systemd/systemd-bootx64.efi ${esp}/EFI/BOOT/BOOTX64.EFI; do
      install -m644 ${cachy.systemd-boot-cachyos-signed}/systemd-bootx64.efi "$f"
    done
  '';

  environment.etc."cachyos-eac/cachyos-eac-ca.der".source =
    "${cachy.cachyos-eac-signing-key}/cachyos-eac-ca.der";

  # mokutil --sb-state: quick check that Secure Boot is really on.
  environment.systemPackages = [ pkgs.mokutil ];

  specialisation.eac.configuration = {
    system.nixos.tags = [ "eac" ];

    boot.kernelPackages = lib.mkForce cachy.linuxPackages-cachyos-eac;

    # Boot-chain hardening EAC checks for.
    boot.kernelParams = [ "lockdown=integrity" ];
    security.protectKernelImage = true; # disables kexec (and hibernation)

    # VirtualBox needs a kernel module built locally, which this kernel
    # refuses. The group is kept so users.nix's extraGroups stays valid.
    virtualisation.virtualbox.host.enable = lib.mkForce false;
    users.groups.vboxusers = { };
  };
}
