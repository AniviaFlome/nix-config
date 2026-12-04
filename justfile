[doc('List just options')]
default:
  @just --list

[doc('Generate age keys')]
age-gen:
  mkdir -p ~/.config/sops/age && \
    nix shell nixpkgs#age -c age-keygen -o ~/.config/sops/age/keys.txt

[doc('Check for errors in the flake')]
check:
  nix flake check

[doc('Clean up disk space')]
garbage OPTIONS:
  nh clean {{OPTIONS}}

[doc('Build normal iso')]
iso-normal:
  nix build .#nixosConfigurations.liveiso.config.system.build.isoImage

[doc('Build minimal iso')]
iso-minimal:
  nix build .#nixosConfigurations.liveiso-minimal.config.system.build.isoImage

[doc('Check for errors in the configuration')]
lint:
  nix shell nixpkgs#statix nixpkgs#deadnix -c statix check; deadnix

[doc('Update sops-nix keys')]
rekey:
  for file in $(ls sops/*.yaml); do \
    sops updatekeys -y $file; \
  done && \
    (pre-commit run --all-files || true) && \
    git add -u && (git commit -m "chore: rekey" || true) && git push

[doc('Sync configuration with remote')]
sync USER HOST PATH:
  rsync -av --filter=':- .gitignore' -e "ssh -l {{USER}} -oport=22" . {{USER}}@{{HOST}}:{{PATH}}/nix-config

[doc('Check percentage of nixpkgs cached')]
weather HOST:
  nix shell nixpkgs#nix-weather -c nix-weather --name {{HOST}} --config {{justfile_directory()}}

[doc('Check for available tack pin updates')]
look *ARGS:
  tack look {{ARGS}}

[doc('Update tack pins')]
update *ARGS:
  tack update {{ARGS}}
