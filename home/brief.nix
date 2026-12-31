# Daily-brief helpers.
#   brief-browser  reads the Proton inbox list and LinkedIn notifications from a dedicated Firefox profile
#                  (~/.local/share/brief-firefox). One-time: `brief-browser login`.
{ pkgs, ... }:
let
  py = pkgs.python3.withPackages (ps: [ ps.playwright ]);
  brief-browser = pkgs.writeShellScriptBin "brief-browser" ''
    export PLAYWRIGHT_BROWSERS_PATH=${pkgs.playwright-driver.browsers}
    export PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS=true
    exec ${py}/bin/python3 ${./brief/brief_browser.py} "$@"
  '';
in
{
  home.packages = [ brief-browser ];
}
