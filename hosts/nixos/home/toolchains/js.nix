{ pkgs, ... }:
{
  programs.bun = {
    enable = true;
    enableGitIntegration = false; # Only needed for old file format
  };

  programs.helix = {
    extraPackages = [
      pkgs.typescript-language-server
      pkgs.superhtml
    ];

    languages.language = [
      {
        name = "html";
        language-servers = [
          "superhtml"
        ];
      }
      {
        name = "typescript";
        language-servers = [
          "typescript-language-server"
        ];
      }
    ];
  };
}
