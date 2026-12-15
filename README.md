# /vg/station

/vg/station is a [Space Station 13](https://spacestation13.com) codebase built on [BYOND](https://www.byond.com).

[Website](https://ss13.moe) · [Code](https://github.com/vgstation-coders/vgstation13) · [Contributing](CONTRIBUTING.md) · [Codebase structure](codebase_structure.md)

**Discord:** we don't post the invite link here because spambots kept using it. Get one in game, it should be in the Message of the Day when you first connect.

---

## Getting the code

If you want to contribute, fork the repository on GitHub and clone your fork:

```bash
git clone https://github.com/<your-username>/vgstation13.git
cd vgstation13
git remote add upstream https://github.com/vgstation-coders/vgstation13.git
```

### Development

The main branch is **`Bleeding-Edge`**, that's what ends up deployed on the main server.
Read [CONTRIBUTING.md](CONTRIBUTING.md) before you open a pull request.

## Building

You'll need [BYOND](https://www.byond.com/download/); [`dependencies.sh`](dependencies.sh) lists the version CI uses. Use the build script, which compiles the DM code, tgui, and everything else the game needs:

| Platform | How to build |
|---|---|
| Windows | Double-click `BUILD.cmd`, or run `tools\build\build.bat` |
| Linux | Run `tools/build/build`. Install Node.js first. |
| VS Code | `Ctrl+Shift+B` to build, `F5` to build and run with the debugger |

More details are in [tools/build/README.md](tools/build/README.md).

On Linux you also need a `librust_g.so` built for your system: see [rust-g](https://github.com/tgstation/rust-g).

### Picking a map

The default map is Box (`tgstation.dm`). To compile a different one, uncomment its `MAP_OVERRIDE` line in [`__DEFINES/__compile_options.dm`](__DEFINES/__compile_options.dm). That file also has developer toggles such as `DEVELOPER_MODE` and unit tests.

## Running a server

1. Build the game (see above) to get `vgstation13.dmb`.
2. Copy everything from `config-example/` into `config/`.
3. (Optional) Edit `config/config.txt` to your liking.
4. Open Dream Daemon, select `vgstation13.dmb`, set the port to match your config, set Security to **Trusted**, and press **GO**.

Player preferences are stored in SQLite (`players2.sqlite`). If the file doesn't exist, the server creates it from `players2_empty.sqlite`.

### MySQL (optional)

Stats tracking, the library, and some other features need a MySQL or MariaDB server. Put the connection details in `config/dbconfig.txt`. Create the database and a user with the right permissions yourself; the server sets up the schema when it starts. On Linux, put `libmysql.so` next to `vgstation13.dmb`.

## License

All code after [commit 661340b00fe](https://github.com/vgstation-coders/vgstation13/commit/661340b00feabe33e5a1ac54573074fd1de344ea) (merged 2024-09-13) is licensed under the [GNU AGPL v3](https://www.gnu.org/licenses/agpl-3.0.html). Code before that commit is licensed under the [GNU GPL v3](https://www.gnu.org/licenses/gpl-3.0.html), and so are tools, unless their own README says otherwise. See [LICENSE](LICENSE) and [GPLv3.txt](GPLv3.txt).

- TGUI and the tgstation-server DMAPI: MIT.
- Goonchat: [CC BY-NC-SA 3.0](https://creativecommons.org/licenses/by-nc-sa/3.0/us/).
- Assets (icons, sounds, etc.): [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/us/), unless specified otherwise.
