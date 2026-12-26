{ config, lib, pkgs, ... }:
let
  inherit (lib) mkIf mkOption types;

  cfg = config.programs.gazelle;

  validTopLevels = [ "colors" "styles" ];
  validColors = [ "black" "red" "green" "yellow" "blue" "magenta" "cyan" "white" ];
  validColorGroups = {
    primary = [ "foreground" "background" ];
    normal  = validColors;
    bright  = validColors;
  };
  validStyles = [
    "dialog_border"
    "dialog_width"
    "dialog_padding"
    "section_border"
    "section_margin"
    "section_padding"
    "section_title_padding"
    "info_section_height"
    "input_height"
    "button_min_width"
    "cursor_opacity"
    "hover_opacity"
    "title_text_style"
    "section_title_text_style"
  ];
  borderStyles = [
    "ascii" "blank" "dashed" "double" "heavy" "hidden" "hkey" "inner"
    "none" "outer" "panel" "round" "solid" "tall" "thick" "vkey" "wide"
  ];

  isHex = v: builtins.isString v && builtins.match "^(#|0x)[0-9A-Fa-f]{6}$" v != null;

  # Flatten errors into a list of strings for clean assertions
  unknownTopLevel = builtins.filter (k: !builtins.elem k validTopLevels) (builtins.attrNames cfg.userTheme);

  colorErrors = lib.flatten (lib.mapAttrsToList (group: attrs:
    if !(validColorGroups ? ${group}) then
      [ "Unknown colors group: '${group}'" ]
    else
      lib.mapAttrsToList (k: v:
        if !builtins.elem k validColorGroups.${group} then
          "Unknown color key: 'colors.${group}.${k}'"
        else if !isHex v then
          "Invalid hex color for 'colors.${group}.${k}': '${toString v}'"
        else
          null
      ) attrs
  ) (cfg.userTheme.colors or { }));

  styleErrors = lib.mapAttrsToList (k: v:
    if !builtins.elem k validStyles then
      "Unknown style key: 'styles.${k}'"
    else if (lib.hasSuffix "_border" k) && !builtins.elem v borderStyles then
      "Invalid border style for 'styles.${k}': '${toString v}'"
    else
      null
  ) (cfg.userTheme.styles or { });

  allErrors =
    (map (k: "Unknown top-level key in userTheme: '${k}'") unknownTopLevel)
    ++ (builtins.filter (x: x != null) (colorErrors ++ styleErrors));
in
{
  options.programs.gazelle = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Enable gazelle configuration";
    };

    settings = mkOption {
      type = types.attrsOf types.str;
      default = {
        theme = if cfg.userTheme != { } then "user-theme" else "auto";
      };
      description = "Gazelle settings (will be written to ~/.config/gazelle/config.json)";
    };

    userTheme = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      example = {
        colors = {
          primary = {
            foreground = "#FFFFFF";
            background = "#000000";
          };
        };
      };
      description = "Gazelle theme (will be written to ~/.config/gazelle/theme.toml)";
    };
  };

  config = mkIf cfg.enable {
    assertions = [{
      assertion = allErrors == [ ];
      message = ''
        Invalid programs.gazelle.userTheme configuration:
        ${lib.concatMapStringsSep "\n" (e: "  - ${e}") allErrors}
      '';
    }];

    home.file = {
      ".config/gazelle/config.json".text = builtins.toJSON cfg.settings;
      ".config/gazelle/theme.toml" = mkIf (cfg.userTheme != { }) {
        source = (pkgs.formats.toml { }).generate "gazelle-theme.toml" cfg.userTheme;
      };
    };
  };
}
