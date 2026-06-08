# IDE Font Kit Language Reference

IDE Font Kit is a declarative font orchestration layer for VS Code-family editors and Codex webviews.

Its design goal is simple:

- one source of truth,
- one sync command,
- zero project-local coupling,
- predictable host patching,
- repeatable changes for humans and agents.

This document treats the toolkit as if it were a small language with a grammar, a runtime, and host adapters.

## 1. Philosophy

IDE Font Kit exists to solve four problems:

1. Fonts must not depend on arbitrary project folders.
2. A font change must propagate from one place.
3. Workbench UI and Codex webviews must be handled as separate rendering targets.
4. Future agents must have a stable operational contract.

The system therefore lives in the home directory:

`C:\Users\farha\.ide-font-kit`

Nothing in the active workspace is authoritative for font behavior.

## 2. Lexicon

The language uses a few fixed terms:

- **UI font**: the proportional or primary interface font used for workbench chrome and non-code UI text.
- **Code font**: the monospace or code-oriented font used for editors, terminals, composer inputs, and code blocks.
- **Host**: an editor shell such as VS Code, Cursor, or Antigravity.
- **Workbench**: the outer Electron shell HTML used by a host.
- **Webview**: an isolated browser document rendered inside a host, such as the Codex extension UI.
- **Adapter**: the logic that knows how to write settings or patch a host.
- **Generated file**: an output emitted by the sync script. Generated files are disposable.
- **Source of truth**: the minimal set of files that define behavior. In this system that is `font-config.json` and `sync-font-kit.ps1`.

## 3. Grammar

The configuration language is JSON.

### 3.1 Abstract grammar

```text
FontConfig ::= {
  "version": Integer,
  "ui": FontSlot,
  "code": FontSlot
}

FontSlot ::= {
  "fontFamily": String,
  "fallbacks": String[]
}
```

### 3.2 Concrete example

```json
{
  "version": 1,
  "ui": {
    "fontFamily": "iA Writer Quattro S",
    "fallbacks": ["Segoe UI", "sans-serif"]
  },
  "code": {
    "fontFamily": "iA Writer Mono S",
    "fallbacks": ["Roobert Mono TRIAL", "Consolas", "Courier New", "monospace"]
  }
}
```

### 3.3 Semantics

- `version` identifies the config schema revision.
- `ui.fontFamily` is the primary UI family.
- `ui.fallbacks` are appended in order after normalization.
- `code.fontFamily` is the primary code family.
- `code.fallbacks` are appended in order after normalization.

Normalization rules:

1. empty values are removed,
2. surrounding whitespace is trimmed,
3. duplicate tokens are removed while preserving first appearance,
4. generic CSS families remain unquoted,
5. named families are quoted in generated CSS stacks.

## 4. Runtime Model

The runtime is the script:

`C:\Users\farha\.ide-font-kit\sync-font-kit.ps1`

It performs the following pipeline:

1. load `font-config.json`,
2. merge missing values with defaults,
3. optionally apply CLI overrides,
4. normalize font stacks,
5. emit generated workbench assets,
6. update host settings,
7. patch host workbench HTML where available,
8. patch Codex webviews where available,
9. preserve rollbacks via `*.bak-font-kit` backups,
10. print a host summary.

## 5. Generated Artifacts

The current generated files are:

- `customAgentFont.css`
- `fixAgentFont.js`

These are consumed by VS Code-family hosts through `vscode_custom_css.imports`.

The current generated webview artifact is:

- `font-webview.css`

This is copied into each detected Codex extension webview directory and linked from `webview/index.html`.

Generated files are not the source of truth. If a generated file is edited manually, the next sync may overwrite it.

## 6. Host Adapters

IDE Font Kit uses three adapter classes.

### 6.1 Settings adapter

The settings adapter writes the following keys when a compatible settings file exists:

- `vscode_custom_css.imports`
- `vscode_custom_css.policy`
- `editor.fontFamily`
- `chat.editor.fontFamily`
- `editor.inlineSuggest.fontFamily`
- `editor.codeLensFontFamily`
- `terminal.integrated.fontFamily`
- `markdown.preview.fontFamily`

This makes the config useful even before direct HTML patching is considered.

### 6.2 Workbench adapter

The workbench adapter finds a host `workbench.html` and injects the generated CSS and JS payload.

It supports two modes:

- replacing an existing `vscode-custom-css` block if present,
- inserting an `IDE-FONT-KIT-WORKBENCH` block if no such block exists.

This gives the toolkit a path forward even when host state is inconsistent.

### 6.3 Codex webview adapter

The Codex adapter scans extension roots for:

`openai.chatgpt-*`

When found, it:

1. writes `font-webview.css` into the extension webview directory,
2. patches `webview/index.html`,
3. injects a stable stylesheet link with `IDE-FONT-KIT-CODEX` markers.

This adapter exists because the workbench and the Codex panel are different documents.

## 7. Current Host Contract

The current implementation is designed for:

- Visual Studio Code
- Cursor settings
- Antigravity

Current machine-specific notes:

- VS Code is fully active and patched.
- Antigravity is patched at the host level.
- Cursor settings are prepared, but no active install/workbench was detected during the last sync.
- OpenCode roaming data exists on this machine, but no compatible adapter is currently wired.

## 8. Commands

### 8.1 Sync without changing the config

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\sync-font-kit.ps1"
```

### 8.2 Change the primary fonts and sync

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\sync-font-kit.ps1" `
  -UiFontFamily "Chroma" `
  -CodeFontFamily "Chroma Mono"
```

### 8.3 Replace UI fallbacks

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\sync-font-kit.ps1" `
  -UiFallbacks "Segoe UI","sans-serif"
```

### 8.4 Replace code fallbacks

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\sync-font-kit.ps1" `
  -CodeFallbacks "Roobert Mono TRIAL","Consolas","Courier New","monospace"
```

### 8.5 Windows shortcut

```bat
C:\Users\farha\.ide-font-kit\apply-font-kit.cmd
```

## 9. State and Rollback

The toolkit creates backups using:

`*.bak-font-kit`

Backup policy:

- settings files are backed up before rewrite,
- host HTML files are backed up before patch,
- webview `index.html` is backed up before patch.

Rollback policy:

1. restore the relevant `*.bak-font-kit` file,
2. rerun the sync script if needed,
3. restart the host fully.

## 10. Reload Semantics

Not all reloads are equal.

- Workbench-only changes often respond to `Reload Window`.
- Codex webview asset changes are more reliable after a full app restart.

If the Codex panel ignores a new font even after a sync, the correct first action is:

1. quit the host fully,
2. relaunch it,
3. reopen the Codex panel.

## 11. Troubleshooting

### Problem: editor font changed, Codex panel did not

Cause:

- the workbench adapter succeeded,
- the webview adapter did not, or the host is still caching the old webview session.

Check:

- `webview/index.html` contains `IDE-FONT-KIT-CODEX`,
- `webview/font-webview.css` exists,
- the host was fully restarted.

### Problem: font is installed, but still not rendered

Cause:

- the configured family name does not match the system family name,
- or the host falls through to a fallback.

Action:

- verify the exact installed font family name,
- update `font-config.json`,
- rerun sync.

### Problem: a host shows settings changes but no visual effect

Cause:

- the host install was not found,
- the workbench path changed,
- or the host is not actually VS Code-family compatible.

Action:

- inspect the host install root,
- add or fix an adapter in `sync-font-kit.ps1`.

### Problem: an extension update removed the Codex font patch

Cause:

- the extension directory version changed.

Action:

- rerun `sync-font-kit.ps1`.

## 12. Extension Protocol for Agents

When an agent touches this system, the workflow is:

1. read this file,
2. read `AGENTS.md`,
3. treat `font-config.json` and `sync-font-kit.ps1` as authoritative,
4. avoid direct edits to generated files unless debugging,
5. rerun the sync script after any change,
6. verify at least one settings file, one workbench HTML, and one Codex webview patch when available.

Preferred order of modification:

1. change `font-config.json` for ordinary font changes,
2. change `sync-font-kit.ps1` for runtime or host-adapter changes,
3. do not start from generated outputs.

## 13. Stability Rules

These rules define the intended permanence of each file:

- `font-config.json`: stable and user-editable
- `sync-font-kit.ps1`: stable runtime and adapter logic
- `customAgentFont.css`: generated
- `fixAgentFont.js`: generated
- `font-webview.css`: generated per extension webview
- patched `workbench.html`: host state, not source state
- patched `webview/index.html`: host state, not source state

## 14. Minimal Mental Model

If you remember only one thing, remember this:

> Change the config, run the sync, restart the host.

That is the whole language in one sentence.
