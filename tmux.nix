{
  config,
  lib,
  pkgs,
}:

{
  enable = true;
  terminal = "tmux-256color";
  shell = lib.getExe pkgs.fish;
  keyMode = "emacs";
  mouse = true;
  focusEvents = true;
  baseIndex = 1;
  historyLimit = 50000;
  escapeTime = 50;
  clock24 = true;
  plugins = [
    {
      plugin = pkgs.tmuxPlugins.catppuccin;
      extraConfig = ''
        set -g @catppuccin_flavor 'mocha'
        set -g @catppuccin_window_status_style 'rounded'
        set -g @catppuccin_window_text ' #W'
        set -g @catppuccin_window_current_text ' #W#{?window_zoomed_flag, [Z],}'
        set -g @catppuccin_host_text ' #h'
        set -g @catppuccin_date_time_text ' %a %d %b %H:%M'
      '';
    }
    {
      plugin = pkgs.tmuxPlugins.tmux-fzf;
      extraConfig = ''
        TMUX_FZF_OPTIONS="-p -w 80% -h 70% -m"
      '';
    }
  ];

  # Navigation inspired by https://github.com/gpakosz/.tmux.
  extraConfig = ''
    set -g renumber-windows on
    set -g display-time 2000
    set -g status-interval 5
    set -g set-titles on
    set -g set-titles-string '#S · #W'
    set -as terminal-features ',xterm-ghostty:RGB:clipboard,wezterm:RGB:clipboard,xterm-256color:RGB:clipboard'
    set -s set-clipboard on

    # Keep the current directory for new windows and both split styles.
    bind c new-window -c '#{pane_current_path}'
    bind '"' split-window -v -c '#{pane_current_path}'
    bind % split-window -h -c '#{pane_current_path}'
    bind - split-window -v -c '#{pane_current_path}'
    bind | split-window -h -c '#{pane_current_path}'
    bind -r H resize-pane -L 5
    bind -r J resize-pane -D 5
    bind -r K resize-pane -U 5
    bind -r L resize-pane -R 5
    bind m set -g mouse \; display-message 'Mouse: #{?mouse,on,off}'
    bind r source-file '${config.xdg.configHome}/tmux/tmux.conf' \; display-message 'tmux configuration reloaded'

    # Emacs-style selection: C-Space to start, M-w or Enter to copy.
    bind -T copy-mode M-w send -X copy-pipe-and-cancel
    bind -T copy-mode Enter send -X copy-pipe-and-cancel
    bind -T copy-mode MouseDragEnd1Pane send -X copy-pipe-and-cancel

    set -g status-left-length 40
    set -g status-right-length 80
    set -g status-left '#{E:@catppuccin_status_session}'
    set -g status-right '#{E:@catppuccin_status_host}#{E:@catppuccin_status_date_time}'
  ''
  + lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
    set -s copy-command '/usr/bin/pbcopy'
  '';
}
