# cpp-project-kit

Shared build setup for C++20 / Qt 6 projects on Windows, Linux and Raspberry Pi: CMake
modules, presets, cross-compile toolchains, debugger helpers, formatter settings and rules for
coding agents. A project adds it as a git submodule at `kit/` and pins it to one commit.

## Contents

```
cmake/            CMake modules (proj_* functions), templates, scripts
cmake/toolchains/ PreferClang, Raspberry Pi 2-5 cross builds
presets/          configure, build, test and workflow presets
debugging/        readable Qt types in lldb, gdb and Visual Studio (natvis)
agents/Common.md  shared rules for coding agents
docs/clangd/      clangd user config examples
LICENSES/         LGPL/GPL texts, installed with apps that ship Qt
.clang-format     clang-format 23, 4 spaces, 100 columns
.editorconfig
```

## Use it in a project

```sh
git submodule add https://github.com/Rowanion/cpp-project-kit.git kit
cp kit/.clang-format kit/.editorconfig .
```

- Root `CMakeLists.txt`: `list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/kit/cmake")`,
  then `include()` the modules you need.
- `CMakePresets.json`: `{ "version": 6, "include": ["kit/presets/Presets.json"] }`, plus the
  project's own presets.
- `CLAUDE.md` / `AGENTS.md`: point to `kit/agents/Common.md`.

## Working with the submodule

- Clone: `git clone --recursive <url>`, or `git submodule update --init` after a plain clone.
- Let `git pull` update `kit/` too, once per machine: `git config --global submodule.recurse true`.
- Update a project to the newest kit: `git submodule update --remote kit`, build and test,
  then commit the changed `kit` pointer.
- Change the kit from inside a project: `kit/` is on a detached HEAD, so first
  `git -C kit switch -c <branch>`, commit and push there, open a pull request here, and
  commit the new pointer in the project after it is merged.
- Push over SSH while cloning over HTTPS, once per machine:
  `git config --global url."git@github.com:".pushInsteadOf "https://github.com/"`.

## License

MIT, see `LICENSE`. `LICENSES/` holds the LGPL/GPL texts that apps shipping Qt must include;
they are not the license of this repo.
