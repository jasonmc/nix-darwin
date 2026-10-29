{ lib, starship }:

let
  preset = lib.importTOML "${starship.src}/docs/public/presets/toml/catppuccin-powerline.toml";
in
lib.recursiveUpdate (builtins.removeAttrs preset [ "bun" ]) {
  # Keep the existing layout, with an SSH hostname and without Bun.
  format = lib.replaceStrings [ "$username" "$bun" ] [ "$username$hostname" "" ] preset.format;

  username.show_always = false;
  hostname = {
    format = "[@$hostname ]($style)";
    ssh_only = true;
    style = "bg:red fg:crust";
  };

  env_var.NIX_SHELL_PACKAGES.format = "[$env_value](bold green)";
  right_format = "\${env_var.NIX_SHELL_PACKAGES}";

  time.disabled = true;
  cmd_duration.show_notifications = false;
}
