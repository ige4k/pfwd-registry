# pfwd-registry

Local port-forward registry for RPC endpoints and other loopback services. Keep every tunnel in one JSON file, reject duplicate names and ports, and check what is already claimed before starting another process.

## Quick start

```sh
git clone https://github.com/ige4k/pfwd-registry.git
cd pfwd-registry
export PFWD_REGISTRY="$PWD/registry.json"
bin/pfwd add eth-local 8545 127.0.0.1:8545 "execution node"
bin/pfwd add eth-ws 8546 127.0.0.1:8546 "websocket endpoint"
bin/pfwd list
```

```text
NAME       PORT  TARGET            NOTE
eth-local  8545  127.0.0.1:8545   execution node
eth-ws     8546  127.0.0.1:8546   websocket endpoint
```

## Commands

- `add <name> <port> <target> [note]` - register a forward.
- `list` - print the registry table.
- `check <port>` - report the owner or confirm the port is free.
- `remove <name>` - drop one entry.
- `path` - print the active registry path.

Exit codes: `0` success, `1` conflict or missing entry, `2` usage error.

## How it works

The CLI loads the registry into bash arrays, validates names, ports, targets, and notes, then rewrites the full JSON array through a temporary file. Writes are small and atomic enough for a personal registry; there is no daemon and no lock file.

Port conflicts are checked before a write. A failed `check` exits with status 1, which makes it usable in shell conditionals.

## Configuration

`PFWD_REGISTRY` sets the registry path. The default is `$XDG_CONFIG_HOME/pfwd/registry.json`, falling back to `~/.config/pfwd/registry.json`.

Names use lowercase letters, digits, and hyphens, starting with a letter. Ports must be 1-65535. Targets use host:port characters only. Notes are optional and capped at 80 characters.

## Examples

Check a free port:

```sh
bin/pfwd check 9000
```

```text
port 9000 is free
```

Try to claim a taken port:

```sh
bin/pfwd check 8545
```

```text
port 8545 is registered to eth-local
```

Remove an entry:

```sh
bin/pfwd remove eth-ws
```

## Project layout

```text
bin/pfwd              command entry point
lib/pfwd_core.sh      registry validation and JSON writes
registry.example.json sample registry
tests/run.sh          command-level checks
```

## Development

Run the syntax checks and the test script:

```sh
bash -n bin/pfwd lib/pfwd_core.sh tests/run.sh
shellcheck -S error bin/pfwd lib/pfwd_core.sh tests/run.sh
tests/run.sh
```

## Limitations

This tracks intended forwards only. It does not start, stop, or verify processes, and it does not lock the registry against concurrent writers. Edit the JSON by hand if you need to repair an entry.

## License

MIT. See `LICENSE`.
