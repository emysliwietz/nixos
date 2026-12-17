{ config, pkgs, ... }:

{
  # The Quadro P500 (Pascal) can't runtime-suspend under the NVIDIA driver
  # ("Runtime D3: Not supported"), so it stayed powered on all the time. Instead,
  # keep every driver off it and remove it from the PCI bus at boot: its root
  # port (00:1c.0) then runtime-suspends and cuts the card's power via ACPI (D3cold).
  # To use the GPU again, rename this file to nvidia-off.nix.disabled and
  # nvidia.nix.disabled back to nvidia.nix.
  boot.blacklistedKernelModules = [ "nouveau" ];

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{power/control}="auto", ATTR{remove}="1"
  '';
}
