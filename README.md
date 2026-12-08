# pi-web-ui-nix

**English** | [简体中文](README.zh-CN.md)

Nix packaging and NixOS / nix-darwin / home-manager modules for
[pi-web](packages/pi-web) — a Next.js web UI for the
[pi coding agent](https://github.com/badlogic/pi-mono).

The repository (and the flake input) is still named `pi-web-ui-nix`; that name
is kept so existing configurations keep working.

- Upstream: [agegr/pi-web](https://github.com/agegr/pi-web)
- Default port: `30141`
- Build route: npm (`buildNpmPackage` + `fetchNpmDeps`), upstream lockfile used
  as-is, no vendored lock
- Runtime state: only the pi agent dir (`~/.pi/agent`, `PI_CODING_AGENT_DIR`);
  no separate data dir
- Package output: `packages.<system>.pi-web` (also `.default`)

Supported systems: `x86_64-linux`, `aarch64-linux`, `aarch64-darwin`.

## Flake outputs

- `packages.<system>.pi-web` and `.default` (= `pi-web`)
- `overlays.default` (adds `pi-web`)
- `nixosModules.{pi-web,all,default}`, and the same under `homeManagerModules`
  and `darwinModules`; `all` is a compatibility alias for `pi-web`, and
  `default` points at pi-web
- `apps.<system>.update-dev-private-narHash`
- `devShells.<system>.default` (nodejs 22 + nixfmt-rfc-style)
- `checks`: `home-manager` (all systems); `nixos-test` (Linux); `darwin`
  (darwin)

## Usage

Add the flake to your inputs:

```nix
{
  inputs.pi-web-ui-nix.url = "github:Sion10032/pi-web-ui-nix";
  # or, while developing locally:
  # inputs.pi-web-ui-nix.url = "path:/absolute/path/to/pi-web-ui-nix";
}
```

NixOS:

```nix
{
  inputs.pi-web-ui-nix.url = "github:Sion10032/pi-web-ui-nix";

  outputs = { self, nixpkgs, pi-web-ui-nix }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        pi-web-ui-nix.nixosModules.pi-web
        {
          services.pi-web = {
            enable = true;
            user = "sion";
          };
        }
      ];
    };
  };
}
```

Same shape elsewhere: `nix-darwin` uses `darwinModules.pi-web` (plus `user`),
home-manager uses `homeManagerModules.pi-web` (no `user`, runs as the current
user).

Full module options, usage examples and upgrade/troubleshooting notes live in
the package README:

- [packages/pi-web/README.md](packages/pi-web/README.md)

## Running directly

```console
$ nix run github:Sion10032/pi-web-ui-nix -- --version
```

## Development

Enter the dev shell (nodejs 22 + nixfmt-rfc-style):

```console
$ nix develop
```

The flake's `checks` reference `home-manager` and `nix-darwin` inputs that are
**not** part of the public flake's own `inputs` — they live in
`dev/private/flake.nix`, a private dev flake loaded at evaluation time via
`loadPrivateFlake` (see `flake.nix`). This keeps the public input graph
minimal: users pulling `github:Sion10032/pi-web-ui-nix` do not fetch or evaluate
the test-only inputs, while `nix flake check` still exercises the modules
against real home-manager / nix-darwin. The same pattern is used by
[sops-nix](https://github.com/Mic92/sops-nix) (see its `dev/private`).

Because `builtins.getFlake` on a `path:` source requires a pinned content
hash, the private flake's path is locked via `dev/private.narHash`. After
editing `dev/private/flake.nix` or its lockfile, refresh the pin:

```console
$ nix run .#update-dev-private-narHash
```

## Upgrading

The package is bumped automatically:
[`dev/pi-web/upgrade.sh`](dev/pi-web/upgrade.sh) is driven by
[`.github/workflows/update-pi-web.yml`](.github/workflows/update-pi-web.yml)
nightly at 04:00 UTC, and the workflow opens a PR.

The script detects the newest upstream tag, rewrites the version, iterates the
fixed-output hashes until the build passes, then self-checks with
`nix run`/`nix flake check`. Details, including how to repair a half-finished
upgrade by hand:

- [pi-web upgrade flow](packages/pi-web/README.md#upgrading-to-a-new-upstream-version)

## CI

`.github/workflows/ci.yml` runs `nix flake check -L` on `ubuntu-24.04` and
`macos-15` for every push to `main` and every PR: the NixOS VM test runs on
Linux, the darwin toplevel build and the home-manager activation check run on
their respective systems. The update workflow only builds and self-checks its
package, leaving the full check to the PR.

## License

[MIT](LICENSE)