{
  config,
  lib,
  pkgs,
  ...
}:
{
  commands = {
    i-have-adhd = builtins.readFile "${pkgs.i-have-adhd}/share/opencode-commands/i-have-adhd.md";
    idea-gen = builtins.readFile ./prompts/idea-gen.md;
    repo-analysis = builtins.readFile ./prompts/repo-analysis.md;
  };
  skills = {
    agent-workspace-linux = "${pkgs.agent-workspace-linux}/share/skills/agent-workspace-linux/agent-workspace-linux";
    skill-creator = "${pkgs.anthropic-skills}/share/skills/skill-creator";
    canvas-design = "${pkgs.anthropic-skills}/share/skills/canvas-design";
    docx = "${pkgs.anthropic-skills}/share/skills/docx";
    pdf = "${pkgs.anthropic-skills}/share/skills/pdf";
    pptx = "${pkgs.anthropic-skills}/share/skills/pptx";
    context7-cli = "${pkgs.ctx7}/share/skills/ctx7/context7-cli";
    i-have-adhd = "${pkgs.i-have-adhd}/share/skills/i-have-adhd";
    herdr = lib.mkIf config.programs.herdr.enable "${pkgs.herdr}/share/skills/herdr/herdr";
    scoped-commits = ./skills/scoped-commits;
    semver = ./skills/semver;
  };

  agents = ./agents;
  context = ./context.md;
}
