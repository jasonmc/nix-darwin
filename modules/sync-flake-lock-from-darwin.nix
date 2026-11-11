{ inputs }:

let
  selfPath = inputs.self.outPath or (builtins.toString inputs.self);

  mkPackage =
    pkgs:
    let
      jq = pkgs.jq;
      scriptText = ''
        set -euo pipefail

        TARGET_DIR="''${1:-.}"

        if [ ! -f "$TARGET_DIR/flake.lock" ]; then
          echo "error: $TARGET_DIR/flake.lock not found" >&2
          echo "       run 'nix flake lock' there once first" >&2
          exit 1
        fi

        tmp="$TARGET_DIR/flake.lock.tmp"
        target_lock="$TARGET_DIR/flake.lock"
        central_lock="${selfPath}/flake.lock"

        # Compare the requested source, not the pinned revision we want to sync.
        if ! ${jq}/bin/jq -e \
          --slurpfile central "$central_lock" \
          '.nodes[.nodes[.root].inputs.nixpkgs].original as $target
           | $central[0] as $host
           | $host.nodes[$host.nodes[$host.root].inputs.nixpkgs].original as $source
           | ($target | type) == "object"
             and ($source | type) == "object"
             and $target == $source' \
          "$target_lock" > /dev/null; then
          echo "error: $target_lock nixpkgs source differs from the host (or is missing)" >&2
          echo "       use the same nixpkgs source and branch as $central_lock" >&2
          exit 1
        fi

        ${jq}/bin/jq \
          --slurpfile central "$central_lock" \
          '.nodes[.nodes[.root].inputs.nixpkgs] =
             ($central[0] as $host | $host.nodes[$host.nodes[$host.root].inputs.nixpkgs])' \
          "$target_lock" > "$tmp"

        mv "$tmp" "$TARGET_DIR/flake.lock"

        echo "Updated $TARGET_DIR/flake.lock nixpkgs from nix-darwin flake.lock"
      '';
    in
    pkgs.writeShellApplication {
      name = "sync-flake-lock-from-darwin";
      text = scriptText;
    };

  overlay = final: prev: { syncFlakeLockFromDarwin = mkPackage final; };
in
{
  inherit mkPackage overlay;
}
