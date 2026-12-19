![GitHub Release](https://img.shields.io/github/v/release/dariogriffo/maki-debian)
![GitHub Release Date](https://img.shields.io/github/release-date/dariogriffo/maki-debian)

<img src="maki-logo.png" alt="maki" width="152" align="right">

# maki for Debian and Ubuntu

This repository contains build scripts that produce **unofficial** Debian and
Ubuntu packages (`.deb`) of the latest [maki](https://github.com/tontinton/maki)
release, hosted at [deb.griffo.io](https://deb.griffo.io).

maki is an AI coding agent for the terminal: a native Rust TUI with
immediate startup, 60 FPS rendering and low memory use, extendable with
neovim-like Lua plugins. It works with Anthropic, OpenAI, Google, xAI,
Mistral, DeepSeek, OpenRouter, GitHub Copilot, Ollama, llama.cpp and any
OpenAI- or Anthropic-compatible endpoint, and also runs non-interactively
(`maki -p`), as an ACP server (`maki acp`) and with MCP servers.

Supported suites: Debian **bookworm, trixie, forky, sid** and Ubuntu **jammy,
noble, questing, resolute, stonking**. Architectures: **amd64 and arm64** (a
Raspberry Pi 4/5 on a 64-bit OS takes arm64). Other architectures are not
built.

## How it is built

- **Compiled from upstream's tagged source**, not repackaged: upstream's
  release binaries have a self-updater (`maki update` downloads
  `maki.sh/install.sh` and overwrites the binary with `sudo`, and the TUI
  tells you to run it when a new version is out). This package is built
  with upstream's own switch for distribution packages,
  `MAKI_DISABLE_UPDATE`, so `maki update`, `maki rollback` and the startup
  version check are gone. **Updates come through apt.**
- **Upstream's release profile** (`release-lto`: fat LTO, one codegen unit),
  with the current stable Rust, as upstream's release CI does. The toolchain
  is pinned per source package: the orig tarball carries the Rust release
  manifest (`channel-rust-<ver>.toml` + `.asc`), checked against the Rust
  release signing key in `debian/upstream/signing-key.asc`, and rustc, cargo
  and rust-std are checked against the SHA-256 it records
  (`debian/fetch-component`). Crates are fetched with `cargo --locked`.
- **One binary per architecture for every suite.** It is compiled in
  `ubuntu:jammy`, the oldest glibc (2.35) and libstdc++ of the nine suites;
  it links only glibc, libgcc and libstdc++. arm64 is compiled on a native arm64 runner and launched
  on jammy, bookworm, resolute and sid before release.
- **Depends:** `git` (maki's tools and status line use it). **Recommends:**
  `xdg-utils`, to open the browser for OAuth logins (`maki auth login`).
  Upstream ships no man page or shell completions.

## Install / Update

### The Debian way (apt)

```sh
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://deb.griffo.io/EA0F721D231FDD3A0A17B9AC7808B4DD62C41256.asc | sudo gpg --dearmor --yes -o /etc/apt/keyrings/deb.griffo.io.gpg
echo "deb [signed-by=/etc/apt/keyrings/deb.griffo.io.gpg] https://deb.griffo.io/apt $(lsb_release -sc 2>/dev/null) main" | sudo tee /etc/apt/sources.list.d/deb.griffo.io.list
sudo apt update
sudo apt install maki
```

Then set an API key for one of the
[providers](https://github.com/tontinton/maki#supported-providers) (for
example `export ANTHROPIC_API_KEY=...`) and run `maki` in your project.

### Manual installation

1. Download the `.deb` for your architecture from the
   [Releases](https://github.com/dariogriffo/maki-debian/releases) page.
2. Install it:

```sh
sudo apt install ./maki_*.deb
```

## Building locally

Requires Docker, `dpkg-dev`, `gpg` and `gpgv`. maki is compiled natively, so
build each architecture on a host of that architecture:

```sh
./build_src.sh    0.8.0 1       # -> *.dsc / *.orig.tar.gz / *.debian.tar.xz
./build_debian.sh 0.8.0 1 all   # -> ./out/*.deb for this host's arch (from out/src)
```

## How releases work

A scheduled workflow (`check-upstream.yml`) compares the latest maki release
with the latest release published here and dispatches `release.yml`. That
validates the upstream licence (MIT), builds the source package, compiles
both architectures from it, runs the arm64 package on a native arm64 runner
and publishes a GitHub Release tagged `<version>+<build>`.

## Disclaimer

- This is an unofficial community packaging project, not affiliated with
  the maki project. For maki itself, see
  [tontinton/maki](https://github.com/tontinton/maki).
- This repo is not for maki bug reports, only for the Debian packaging.
- Inspired by the packaging approach of
  [neovim-debian](https://github.com/dariogriffo/neovim-debian).
