{ pkgs ? import <nixpkgs> { } }:

pkgs.mkShell {
  packages = with pkgs; [
    nasm
    binutils # ld.gold
    python3 # validator.py
  ];
}
