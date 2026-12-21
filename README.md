# Ping & TPS Tablist

A server-only native Horizon mod that adds live server TPS and player ping to the Tab list.

- **Tab-list footer (per player):** `TPS: 20.0 | Ping: 20ms` — each player sees their own ping.
- **Tab-list entries:** `name | 20ms` for every player.
- **Shown name:** the player's nickname if set, otherwise their account name.
- **Unavailable latency:** shown as `--` (including `0ms` before the first keep-alive answer).
- Refreshes every 20 server ticks (~1 second).
- No commands, config, storage, packets, or client mod. The vanilla right-side ping UI is left unchanged.

## Requirements

- **Horizon server:** `nightly-2026-12-20-c666da0` (`c666da0ce8ba97d5542e9d321d40f9df10455e29`), game `26.4.1`.
- The exact build is pinned in `horizon-mod.toml` under `[native]`.
- This is a **server-side mod** built into the server's standalone engine export. It is not installed by copying an `.hmod` into `mods/`.
- An existing server folder containing `server.toml`, with `horizon-server` available on `PATH`.
- To build: Git, Rust 1.95+, and `cargo-horizon-mod`.

## Quick start (Ubuntu / Linux server)

Run these commands in a normal Ubuntu terminal (not inside the Minecraft server console).

### 1. Install Git and clone the repository

```bash
apt-get update && apt-get install -y git
cd ~
git clone https://github.com/milanalfandiismail/horizon-ping-tps.git
cd ~/horizon-ping-tps
chmod +x install-mod.sh
```

If the repository is already cloned, update it instead:

```bash
cd ~/horizon-ping-tps
git pull --ff-only
```

### 2. Make sure the build and server commands are available

```bash
export PATH="$HOME/.cargo/bin:$HOME/.local/bin:$PATH"
horizon-server --version
command -v cargo-horizon-mod
```

If `cargo horizon-mod` is not installed yet:

```bash
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
source "$HOME/.cargo/env"
cargo install --locked --git https://github.com/horizon-rust/horizon cargo-horizon-mod
```

### 3. Run the installer

```bash
./install-mod.sh --server-dir "/path/to/your-server" --restart
```

The installer can install missing apt build/runtime packages, download and SHA-256-verify `horizon-launcher 0.2.111`, install the pinned Horizon version, update `horizon-server`, reuse prepared game files (or run `horizon-launcher prepare --download`), build the standalone server export, set `engine.path`, and optionally restart. It does **not** install Git or Rust.

If your server already uses another native mod such as **SkinsRestorer**, keep it in the same export by passing its source folder with `--with-mod`. Do not omit this on a server that already uses SkinsRestorer, otherwise the new export will only contain Ping & TPS.

```bash
cd ~
git clone https://github.com/milanalfandiismail/horizon-skinsrestorer.git
cd ~/horizon-ping-tps
./install-mod.sh --server-dir "/path/to/your-server" \
  --with-mod "$HOME/horizon-skinsrestorer" \
  --restart
```

If the SkinsRestorer repository is already cloned, update it first:

```bash
git -C ~/horizon-skinsrestorer pull --ff-only
```

Useful options:

- `--fresh` — remove generated launcher/version/export state and set up from scratch while keeping the world, `server.toml`, and prepared `game-files`.
- `--rebuild` — rebuild even when the export engine already exists.
- `--no-bootstrap` — skip dependency/launcher/version/game-file installation.
- `--no-update-server` — do not update `horizon-server`.
- `--export-dir DIR` — choose the export folder (default `~/horizon-ping-tps-export-c666da0`).
- `--no-config` — only build the export.

The script points `engine.path` at the new export (default `~/horizon-ping-tps-export-c666da0/horizon-engine`). The previous export folder is left untouched for manual rollback. The server must use the exported engine for the mod to load.

## Quick start (Windows server)

Run these commands in PowerShell on the same Windows machine and architecture as the server:

```powershell
cd $HOME
git clone https://github.com/milanalfandiismail/horizon-ping-tps.git
cd horizon-ping-tps

.\install-mod.ps1 -ServerDir C:\servers\my-server -Restart
```

If the repository is already cloned, run `git pull --ff-only` in the repository folder first.

Keep another native server mod in the same export:

```powershell
git clone https://github.com/milanalfandiismail/horizon-skinsrestorer.git "$HOME\horizon-skinsrestorer"

.\install-mod.ps1 -ServerDir C:\servers\my-server `
  -WithMod "$HOME\horizon-skinsrestorer" `
  -Restart
```

`install-mod.bat` is a convenience wrapper for `install-mod.ps1`. The Windows script builds the export with `horizon-launcher.exe` and updates `horizon-server.exe`; it does not install the server/game files itself. `-Rebuild`, `-ExportDir`, `-NoConfig`, `-Launcher`, and `-HorizonServer` are also available.

## Build and tests

Requires Rust 1.95+ and `cargo-horizon-mod`:

```bash
cargo install --locked --git https://github.com/horizon-rust/horizon cargo-horizon-mod
cargo horizon-mod build
```

The build writes the portable package `target/horizon-mod/ping_tps.hmod` for sharing/testing. The dedicated server needs the standalone engine export below instead of copying that package into `mods/`. On Windows, the optional local-preview compile step may report missing Windows MSVC SDK assets; the `.hmod` is still produced.

Run the unit tests with:

```bash
cargo test --lib
```

Manual server export (Linux; use the Windows equivalent with `horizon-launcher.exe` / `horizon-engine.exe` on Windows):

```bash
horizon-launcher native-lock . --update-lock
horizon-launcher native-build . \
  --server-output "$HOME/horizon-ping-tps-export-c666da0" \
  --version nightly-2026-12-20-c666da0 \
  --trust-native-code
horizon-server --dir "/path/to/your-server" \
  config set "engine.path=$HOME/horizon-ping-tps-export-c666da0/horizon-engine"
horizon-server --dir "/path/to/your-server" restart
```

To manually combine multiple native mods, pass `native-build` a folder whose direct children are the mod source folders (each with `horizon-mod.toml` and `Cargo.toml`), and run `native-lock` once per mod folder first.

## Verify

- Footer shows `TPS: <tps> | Ping: <own ping>ms` and updates about once per second.
- Every Tab-list entry shows `<name> | <ping>ms`.
- With two players, each footer shows that viewer's own ping, while entry names show each player's ping.
- `/tick freeze` or `/tick rate 10` changes the displayed TPS; restore with `/tick rate 20` (or unfreeze).
- A player leaving and rejoining reappears with a refreshed entry.
- On first join or before latency is known, ping shows `--`.
