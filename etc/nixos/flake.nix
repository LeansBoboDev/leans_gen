{
  description = "leansgen NixOS";

  # Every external dependency of the system lives here. Exact versions are
  # pinned in flake.lock; update them with `nix flake update` (all inputs) or
  # `nix flake update <input>` (just one), run in /etc/nixos.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # Fortnite / Easy Anti-Cheat Linux v2: CachyOS's signed EAC kernel and
    # bootloader, used by fortnite-eac.nix. `release` = what upstream's CI
    # has already built into its binary cache. Do NOT make its nixpkgs
    # follow ours: upstream says patches and kernel versions can mismatch.
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
  };

  outputs = { nixpkgs, home-manager, ... }@inputs: {
    # The attribute name must match networking.hostName: a plain
    # `nixos-rebuild switch` picks /etc/nixos/flake.nix#<hostname>.
    nixosConfigurations.leansgen = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      # Makes `inputs` available as a module argument (used by kde.nix).
      specialArgs = { inherit inputs; };
      modules = [
        ./configuration.nix
        home-manager.nixosModules.home-manager
        # Extra "eac" boot entry for Fortnite. Remove this line to drop it.
        ./fortnite-eac.nix

        {
          nix.settings.experimental-features = [ "nix-command" "flakes" ];
          # Point <nixpkgs> and `nix shell nixpkgs#...` at the same pinned
          # nixpkgs the system is built from (packages.sh relies on <nixpkgs>).
          nix.registry.nixpkgs.flake = inputs.nixpkgs;
          nix.nixPath = [ "nixpkgs=${inputs.nixpkgs}" ];
        }
      ];
    };
  };
}
