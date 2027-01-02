{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-25.11";
    talhelper.url = "github:budimanjojo/talhelper?ref=v3.0.38";
  };

  outputs = {
    nixpkgs,
    talhelper,
    ...
  }: let
    system = "x86_64-linux";
    pkgs = import nixpkgs {inherit system;};
  in {
    packages.${system}.check-helm-values = pkgs.writeShellApplication {
      name = "check-helm-values";
      runtimeInputs = [pkgs.kubernetes-helm (pkgs.python3.withPackages (python: [python.pyyaml]))];
      text = ''python3 ${./scripts/check-helm-values.py} "$@"'';
    };

    devShells.${system}.default = pkgs.mkShellNoCC {
      packages = with pkgs; [
        pre-commit # Framework for managing and maintaining multi-language pre-commit hooks
        age # Modern encryption tool with small explicit keys
        cloudflared # Cloudflare Tunnel daemon, Cloudflare Access toolkit, and DNS-over-HTTPS client
        direnv # Shell extension that manages your environment
        fluxcd # Open and extensible continuous delivery solution for Kubernetes
        go-task # Task runner / simpler Make alternative written in Go
        yq-go # Portable command-line YAML processor
        kubernetes-helm # Package manager for kubernetes
        helmfile # Declarative spec for deploying Helm charts
        jq # Lightweight and flexible command-line JSON processor
        kubeconform # FAST Kubernetes manifests validator, with support for Custom Resources!
        kubectl # Kubernetes CLI
        kubecolor # Colorizes kubectl output
        kustomize # Customization of kubernetes YAML configurations
        moreutils # Growing collection of the unix tools that nobody thought to write long ago when unix was young
        sops # Simple and flexible tool for managing secrets
        stern # Multi pod and container log tailing for Kubernetes
        talhelper.packages.x86_64-linux.default # A helper tool to help creating Talos cluster in your GitOps repository.
        talosctl # CLI for out-of-band management of Kubernetes nodes created by Talos
        kubectl-cnpg # Plugin for kubectl to manage a CloudNativePG cluster in Kubernetes
      ];
    };
  };
}
