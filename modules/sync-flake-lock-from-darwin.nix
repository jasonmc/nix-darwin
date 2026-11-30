{ inputs }:

let
  selfPath = inputs.self.outPath or (builtins.toString inputs.self);
  centralLock = builtins.fromJSON (builtins.readFile "${selfPath}/flake.lock");
  hostNode = centralLock.nodes.${centralLock.nodes.${centralLock.root}.inputs.nixpkgs};
  hostOrig = hostNode.original;
  hostDesc =
    assert hostOrig.type == "github" && hostOrig ? ref;
    "github:${hostOrig.owner}/${hostOrig.repo}/${hostOrig.ref}";

  mkPackage =
    pkgs:
    pkgs.writeShellApplication {
      name = "sync-flake-lock-from-darwin";
      runtimeInputs = [ pkgs.jq ];
      text = ''
        migrate=0
        target_dir=""
        for arg in "$@"; do
          case "$arg" in
            -m|--migrate) migrate=1 ;;
            -h|--help) echo "usage: sync-flake-lock-from-darwin [-m|--migrate] [TARGET_DIR]"; exit 0 ;;
            -*) echo "error: unknown option: $arg" >&2; exit 2 ;;
            *)
              [ -z "$target_dir" ] || { echo "error: unexpected argument: $arg" >&2; exit 2; }
              target_dir="$arg"
              ;;
          esac
        done

        target_dir="''${target_dir:-.}"
        target_lock="$target_dir/flake.lock"
        target_flake="$target_dir/flake.nix"
        host_desc=${pkgs.lib.escapeShellArg hostDesc}
        host_orig=${pkgs.lib.escapeShellArg (builtins.toJSON hostOrig)}
        host_node=${pkgs.lib.escapeShellArg (builtins.toJSON hostNode)}

        if [ ! -f "$target_lock" ]; then
          echo "error: $target_lock not found (run 'nix flake lock' there once first)" >&2
          exit 1
        fi

        read -r status target_desc < <(
          jq -r --argjson host "$host_orig" '
            .nodes[.root].inputs.nixpkgs as $k
            | if ($k | type) != "string" or (.nodes[$k].original | type) != "object" then
                "missing -"
              else
                .nodes[$k].original as $t
                | (if $t.type == "github" then
                     "github:\($t.owner)/\($t.repo)" + (if $t.ref then "/\($t.ref)" else "" end)
                   else ($t | tojson) end) as $desc
                | if $t == $host then "same \($desc)"
                  elif $t.type == "github"
                       and ($t.owner | ascii_downcase) == ($host.owner | ascii_downcase)
                       and ($t.repo | ascii_downcase) == ($host.repo | ascii_downcase)
                  then "migratable \($desc)"
                  else "incompatible \($desc)"
                  end
              end
          ' "$target_lock"
        )

        case "$status" in
          same) ;;
          missing)
            echo "error: $target_lock is missing a direct nixpkgs input node" >&2
            exit 1
            ;;
          migratable)
            if [ "$migrate" -ne 1 ]; then
              echo "error: $target_lock nixpkgs source ($target_desc) differs from host ($host_desc)" >&2
              echo "       re-run with --migrate to also update $target_flake" >&2
              exit 1
            fi
            [ -f "$target_flake" ] || { echo "error: $target_flake not found" >&2; exit 1; }
            old="\"$target_desc\""
            new="\"$host_desc\""
            count="$(jq -Rs --arg old "$old" 'split($old) | length - 1' "$target_flake")"
            if [ "$count" -ne 1 ]; then
              echo "error: expected $old exactly once in $target_flake (found $count)" >&2
              exit 1
            fi
            jq -Rsj --arg old "$old" --arg new "$new" 'split($old) | join($new)' \
              "$target_flake" > "$target_flake.tmp"
            mv "$target_flake.tmp" "$target_flake"
            ;;
          *)
            echo "error: $target_lock nixpkgs source ($target_desc) is incompatible with host ($host_desc)" >&2
            exit 1
            ;;
        esac

        jq --argjson node "$host_node" '.nodes[.nodes[.root].inputs.nixpkgs] = $node' \
          "$target_lock" > "$target_lock.tmp"
        mv "$target_lock.tmp" "$target_lock"

        if [ "$status" = "migratable" ]; then
          echo "Updated $target_flake ($target_desc -> $host_desc) and $target_lock from nix-darwin"
        else
          echo "Updated $target_lock nixpkgs from nix-darwin flake.lock"
        fi
      '';
    };

  overlay = final: prev: { syncFlakeLockFromDarwin = mkPackage final; };
in
{
  inherit mkPackage overlay;
}
