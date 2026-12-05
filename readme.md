# UPDATE SYSTEM
sudo nix-collect-garbage -d
sudo nix-channel --update
sudo nixos-rebuild switch