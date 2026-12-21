# Shared agent rules (cpp-project-kit)

Rules for every project that has cpp-project-kit as the submodule `kit/`. The project's own
`AGENTS.md` describes the project; where the two differ, the project's `AGENTS.md` wins.

## Build, test, check

- Configure, build and test: `cmake --workflow --preset linux-debug`
  (Windows: `windows-ninja-debug` from a Developer PowerShell, or `windows-debug`).
- If `CMakeUserPresets.json` exists, it has this machine's build folders: list presets with
  `cmake --list-presets all` and prefer the user's. Never edit or commit that file.
- One test: `ctest --preset linux-debug -R "<test name>"`.
- Memory errors and undefined behaviour: `cmake --workflow --preset linux-asan`.
- Before saying "done": it builds without warnings (CI treats warnings as errors), all tests
  pass, and every C/C++ file you changed is formatted: `clang-format -i <files>` (version 23).

## Code rules

- C++20, 4 spaces, 100 columns. clang-format decides the formatting, not you.
- Qt includes without module prefix: `<QWidget>`, not `<QtWidgets/QWidget>`.
- Forms (`.ui`): forward-declare `Ui::X` in the header, hold it as `std::unique_ptr<Ui::X>`,
  include `ui_X.h` only in the `.cpp`, define the destructor there.
- Give widgets in `.ui` files meaningful object names; tests find them by name.
- New files start with the two-line SPDX header; copy it from a neighbouring file in the same
  repo (files in `kit/` carry the kit's copyright holder).
- CMake: sources via `proj_add_sources`, Qt via `proj_link_qt` (one call makes a Qt target;
  `PUBLIC` when its headers use Qt types), third-party code by one of the three ways in
  `kit/cmake/Dependencies.cmake`. Ask before adding a dependency.
- Comments say *why*, not *what*: ownership and lifetime, threads, workarounds (with a link
  to the bug), surprising API behaviour. No comments that repeat the code, no section
  banners, no change history; git has that. Keep comments next to code you change correct.

## Git and pull requests

- One task, one branch, one pull request into `main`. Specs are GitHub issues.
- Commit subjects start with a tag: `[Added]`, `[Modified]`, `[Fixed]`, `[Removed]`,
  `[Moved]`; the body says why. Formatting-only changes go in their own `[Formatted]` commit,
  listed in `.git-blame-ignore-revs`.
- Do not commit to `main`, push, open or merge pull requests unless asked. A human merges,
  always with a merge commit (no squash, no rebase).
- Treat every repo as public: no tokens, passwords, local paths, machine or user names.
- Leave alone unless asked: `CMakeUserPresets.json`, build folders, `.vscode/settings.json`.

## Changing the kit

`kit/` is shared by several projects and is a public repo.

- Change it only when the task needs it, and keep it project-neutral: no project names,
  everything named `proj_` / `PROJ_`.
- `kit/` is checked out on a detached HEAD. Before changing it: `git -C kit switch -c
  <branch>`. Commit and open the pull request in cpp-project-kit first; commit the new `kit`
  pointer in the project only once that kit commit is pushed.
- Kit commits use the author's GitHub noreply address: check `git -C kit config user.email`
  before the first commit.
- `.clang-format` and `.editorconfig` in the project root are copies of the kit's files (the
  tools only look in the project's folders). Change the kit's file, then copy it; CI fails
  when they differ.
