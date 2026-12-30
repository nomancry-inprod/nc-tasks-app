# AGENTS.md - nc-tasks-app

## Purpose

Starter template combining a Nomancry (`nc`) typed API and WASM validator module with a React 19 + TypeScript frontend scaffold.

## Key Files

- `nc.toml`: package manifest and capability policy (`IO`, `Clock`, `Net.Listen`).
- `src/main.nc`: typed route definitions (currently stubbed/static responses; `main()` exits `0` without listening on `:3000`).
- `src/validators.nc`: zero-capability validator logic for `wasm32-browser`.
- `web/`: React 19 + Vite + TypeScript frontend scaffold (`package.json`, `index.html`, `src/`).

## Conventions

- Verify backend code with `nc check --manifest nc.toml` against `nc v0.0.41`.
- Keep capability denials (`Proc`, `FS.Write`, `FFI`, `Net.Http`, `Net.Https`) intact unless the task requires changing them.
- Keep `README.md` honest about stubbed handlers and missing frontend config files (`tsconfig.json`, `vite.config.*`, `package-lock.json`).
- Use `nc`, `nomancry-inprod`, and `.nc` naming consistently.
