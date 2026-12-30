{
  lib,
  pkgs,
  ...
}:
{
  programs.nvf.settings.vim = {
    lsp = {
      enable = true;
      inlayHints.enable = true;
      formatOnSave = true;

      servers.nib = {
        enable = true;
        cmd = [
          (lib.getExe pkgs.nib)
          "lsp"
        ];
        filetypes = [ "nix" ];
        root_markers = [
          ".nib.toml"
          ".nib"
          "flake.nix"
          ".git"
        ];
      };

      mappings = {
        goToDefinition = "gd";
        goToDeclaration = "gD";
        goToType = "gy";
        listReferences = "gr";
        listImplementations = "gI";
        hover = "K";
        signatureHelp = "gK";
        renameSymbol = "<leader>cr";
        codeAction = "<leader>ca";
        listDocumentSymbols = "gO";
        openDiagnosticFloat = "<leader>cd";
        nextDiagnostic = "]d";
        previousDiagnostic = "[d";
        format = "<leader>cf";
        toggleFormatOnSave = "<leader>uf";
      };
    };

    languages = {
      enableFormat = true;
      enableTreesitter = true;

      nix = {
        enable = true;
        lsp.enable = false;
        format.type = [ "nixfmt" ];
      };
      bash.enable = true;
      lua.enable = true;
      python.enable = true;
      markdown = {
        enable = true;
        extensions.render-markdown-nvim.enable = true;
      };
    };
  };
}
