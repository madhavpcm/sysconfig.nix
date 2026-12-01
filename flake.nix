{
  description = "sysconfig.nix configuration by madhavpcm";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.05";
    # The next two are for pinning to stable vs unstable regardless of what the above is set to
    # This is particularly useful when an upcoming stable release is in beta because you can effectively
    # keep 'nixpkgs-stable' set to stable for critical packages while setting 'nixpkgs' to the beta branch to
    # get a jump start on deprecation changes.
    # See also 'stable-packages' and 'unstable-packages' overlays at 'overlays/default.nix"
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    hardware.url = "github:nixos/nixos-hardware";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Declarative vms using libvirt
    nixvirt = {
      url = "https://flakehub.com/f/AshleyYakeley/NixVirt/*.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    llama-cpp = {
      url = "github:ggml-org/llama.cpp";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hf-nix = {
      url = "github:huggingface/hf-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    antigravity-nix = {
      url = "github:jacopone/antigravity-nix/v1.21.9-4905428782546944";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # vim4LMFQR!
    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
      #url = "github:nix-community/nixvim";
      #inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Pre-commit
    pre-commit-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Theming
    stylix = {
      url = "github:danth/stylix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rose-pine-hyprcursor = {
      url = "github:ndom91/rose-pine-hyprcursor";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Fonts
    apple-fonts = {
      url = "github:Lyndeno/apple-fonts.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-secrets = {
      url =
        "git+ssh://git@github.com/madhavpcm/nix-sops.git?ref=main&shallow=1";
      flake = false;
    };

  };

  outputs = { self, nixpkgs, nixpkgs-stable, nixpkgs-unstable, home-manager
    , sops-nix, ... }@inputs:
    let
      inherit (self) outputs;

      # Extend lib file for custom parsing
      lib = nixpkgs.lib.extend
        (self: super: { custom = import ./lib { inherit (nixpkgs) lib; }; });
      customLib = import ./lib { inherit (nixpkgs) lib; };

      # Architectures
      forAllSystems = nixpkgs.lib.genAttrs [ "x86_64-linux" ];

      # All users are discovered automatically from the top-level directories
      # of home/. Each directory is one user.
      homeUsers = let entries = builtins.readDir ./home;
      in builtins.filter (name: entries.${name} == "directory")
      (builtins.attrNames entries);

      # Users that provide a per-host configuration for the given host
      # (home/<user>/<host>.nix)
      usersForHost = host:
        builtins.filter
        (user: builtins.pathExists (./home + "/${user}/${host}.nix")) homeUsers;

      # helper: pick pkgs for a given system
      pkgsFor = system: {
        default = import nixpkgs {
          inherit system;
          overlays = [ self.overlays.default ];
          config.allowUnfree = true;
        };
        stable = import nixpkgs-stable {
          inherit system;
          overlays = [ self.overlays.default ];
          config.allowUnfree = true;
        };
        unstable = import nixpkgs-unstable {
          inherit system;
          overlays = [ self.overlays.default ];
          config.allowUnfree = true;
        };
      };
    in {
      # Overlays: modifications/overrides to upstream packages
      overlays = import ./overlays { inherit inputs; };

      ## Packages: expose packages externally
      #packages = forAllSystems (system:
      #  let
      #    pkgs = import nixpkgs {
      #      inherit system;
      #      overlays = [ self.overlays.default ];
      #    };
      #  in nixpkgs.lib.packagesFromDirectoryRecursive {
      #    callPackage = nixpkgs.lib.callPackageWith pkgs;
      #    directory = ./pkgs/common;
      #  });

      # Formatter: nix fmt
      formatter = forAllSystems
        (system: nixpkgs.legacyPackages.${system}.nixfmt-rfc-style);

      # Hosts: configurations to be applied for each machine host.
      # Each host also attaches home-manager for every discovered user that
      # has a config for it, so a single `nixos-rebuild switch --flake .#<host>`
      # builds the host config AND switches home-manager for all users.
      nixosConfigurations = builtins.listToAttrs (map (host: {
        name = host;
        value = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs outputs lib;
            isDarwin = false;
          };
          modules = [
            ./hosts/nixos/${host}
            ({ config, ... }: {
              # Home-manager special args shared by all users (was previously
              # passed via home-manager.lib.homeManagerConfiguration)
              home-manager.extraSpecialArgs = {
                inherit inputs;
                hostSpec = config.hostSpec;
                nixosUsers = config.users.users;
                antigravity = inputs.antigravity-nix.packages.x86_64-linux;
              };
              # Attach each user's home config. home/<user>/<host>.nix is the
              # user's per-host configuration.
              home-manager.users = builtins.listToAttrs (map (user: {
                name = user;
                value.imports =
                  [ ./home/${user}/${host}.nix ./modules/common/host-spec.nix ];
              }) (usersForHost host));
            })
          ];
        };
      }) (builtins.attrNames (builtins.readDir ./hosts/nixos)));

      # DevShell: Custom shell for bootstrapping on new hosts, modifying nix-config, and secrets management
      devShells = forAllSystems (system:
        import ./shell.nix {
          pkgs = nixpkgs.legacyPackages.${system};
          checks = self.checks.${system};
        });

    };
}
