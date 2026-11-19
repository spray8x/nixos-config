{ ... }:
let
  p = import ./palette.nix;
  r = p.raw;
in
{
  programs.fish = {
    enable = true;
    shellAbbrs = {
      v = "nvim";
      g = "git";
      gs = "git status";
      ga = "git add";
      gc = "git commit";
      gp = "git push";
      gl = "git pull";
      lg = "lazygit";
      d = "docker";
      dc = "docker compose";
      k = "kubectl";
      nrs = "sudo nixos-rebuild switch --flake ~/nixos-config#nixos";
    };
    interactiveShellInit = ''
      set -g fish_greeting

      # syntax colours (deep tier of the palette)
      set -g fish_color_normal ${r.text}
      set -g fish_color_command ${r.purple}
      set -g fish_color_keyword ${r.magenta}
      set -g fish_color_quote ${r.green}
      set -g fish_color_redirection ${r.blue}
      set -g fish_color_end ${r.orange}
      set -g fish_color_error ${r.red}
      set -g fish_color_param ${r.text}
      set -g fish_color_option ${r.cyan}
      set -g fish_color_comment ${r.muted}
      set -g fish_color_operator ${r.pink}
      set -g fish_color_escape ${r.pink}
      set -g fish_color_autosuggestion ${r.muted}
      set -g fish_color_valid_path --underline
      set -g fish_color_selection --background=${r.surface}
      set -g fish_color_search_match --background=${r.surface}
      set -g fish_color_cwd ${r.purple}
      set -g fish_color_user ${r.pink}
      set -g fish_color_host ${r.blue}

      # completion pager
      set -g fish_pager_color_progress ${r.muted}
      set -g fish_pager_color_prefix ${r.pink}
      set -g fish_pager_color_completion ${r.text}
      set -g fish_pager_color_description ${r.muted}
      set -g fish_pager_color_selected_background --background=${r.surface}
    '';
  };

  programs.starship = {
    enable = true;
    settings = {
      add_newline = false;
      palette = "pastel";
      format = "$directory$git_branch$git_status$nix_shell$golang$python$zig$cmd_duration$line_break$character";

      palettes.pastel = {
        pink = p.pink;
        purple = p.purple;
        blue = p.blue;
        green = p.green;
        orange = p.orange;
        red = p.red;
        muted = p.muted;
      };

      character = {
        success_symbol = "[❯](bold pink)";
        error_symbol = "[❯](bold red)";
        vimcmd_symbol = "[❮](bold green)";
      };
      directory = {
        style = "bold purple";
        truncation_length = 3;
        truncation_symbol = "…/";
        read_only = " ro";
      };
      git_branch = {
        symbol = " ";
        style = "bold pink";
        format = "[$symbol$branch]($style) ";
      };
      git_status = {
        style = "orange";
        format = "([$all_status$ahead_behind]($style) )";
      };
      nix_shell = {
        symbol = "nix ";
        style = "blue";
        format = "[$symbol$state]($style) ";
      };
      golang = {
        symbol = "go ";
        style = "blue";
        format = "[$symbol($version )]($style)";
      };
      python = {
        symbol = "py ";
        style = "green";
        format = "[$symbol($version )]($style)";
      };
      zig = {
        symbol = "zig ";
        style = "orange";
        format = "[$symbol($version )]($style)";
      };
      cmd_duration = {
        min_time = 2000;
        style = "muted";
        format = "[took $duration]($style) ";
      };
    };
  };

  programs.fzf = {
    enable = true;
    defaultOptions = [
      "--height=40%"
      "--layout=reverse"
      "--border=rounded"
      "--prompt='❯ '"
    ];
    colors = {
      bg = "-1";
      "bg+" = p.surface;
      fg = p.text;
      "fg+" = p.text;
      hl = p.pink;
      "hl+" = p.pink;
      info = p.purple;
      prompt = p.magenta;
      pointer = p.pink;
      marker = p.green;
      spinner = p.purple;
      header = p.muted;
      border = p.overlay;
    };
  };

  programs.zoxide.enable = true;

  programs.eza = {
    enable = true;
    icons = "auto";
    git = true;
    extraOptions = [ "--group-directories-first" ];
  };

  # `ansi` makes bat follow the terminal palette above, so it is pastel automatically.
  programs.bat = {
    enable = true;
    config = {
      theme = "ansi";
      style = "numbers,changes";
    };
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
}
