{ config, pkgs, ... }:

let
  maxAgeDays = 14;
  keepLast = 3;
in
{
  # Weekly: delete profile generations older than 14 days, but always keep the
  # newest 3 (and the current one), then garbage-collect the store.
  # nix.gc can only do "older than", not "keep the last N", hence this service.
  # Run it now with: sudo systemctl start nix-gc-generations
  systemd.services.nix-gc-generations = {
    description = "Delete old Nix profile generations and collect garbage";
    startAt = "weekly";
    path = [ config.nix.package pkgs.coreutils pkgs.findutils pkgs.gnused ];
    serviceConfig.Type = "oneshot";
    script = ''
      cutoff=$(date -d '${toString maxAgeDays} days ago' +%s)
      system_changed=0

      for profile in $(find /nix/var/nix/profiles -type l ! -name '*-link'); do
        current=$(readlink "$profile" | sed -E 's/.*-([0-9]+)-link$/\1/')
        old=()
        n=0
        # newest generation first
        for id in $(ls -d "$profile"-*-link 2>/dev/null | sed -E 's/.*-([0-9]+)-link$/\1/' | sort -rn); do
          n=$((n + 1))
          if [ "$n" -gt ${toString keepLast} ] && [ "$id" != "$current" ] \
             && [ "$(stat -c %Y "$profile-$id-link")" -lt "$cutoff" ]; then
            old+=("$id")
          fi
        done
        if [ ''${#old[@]} -gt 0 ]; then
          echo "$profile: deleting generations ''${old[*]}"
          nix-env -p "$profile" --delete-generations "''${old[@]}"
          if [ "$profile" = /nix/var/nix/profiles/system ]; then
            system_changed=1
          fi
        fi
      done

      # Drop boot menu entries whose system generation was just deleted
      if [ "$system_changed" = 1 ]; then
        /nix/var/nix/profiles/system/bin/switch-to-configuration boot
      fi

      nix-store --gc
    '';
  };
  systemd.timers.nix-gc-generations.timerConfig.Persistent = true;

  # Hard-link identical files in the store
  nix.optimise.automatic = true;
}
