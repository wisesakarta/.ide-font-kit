# IDE Font Kit

One home-level font kit for VS Code-family editors and Codex webviews.

## Documentation

- `docs/font-kit-language`: full language-style reference
- `docs/font-kit-operational-guide`: operational guide for humans and agents
- `docs/AGENTS.md`: short operational guide for agents

## Files

- `font-config.json`: source of truth for UI and code font families
- `out/customAgentFont.css`: generated workbench CSS
- `out/fixAgentFont.js`: generated workbench JS
- `scripts/sync-font-kit.ps1`: regenerates assets and patches supported hosts
- `scripts/apply-font-kit.cmd`: Windows shortcut for the PowerShell script

## Usage

Regenerate with the current config:

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1"
```

Change the fonts and apply in one run:

```powershell
powershell -ExecutionPolicy Bypass -File "$HOME\.ide-font-kit\scripts\sync-font-kit.ps1" `
  -UiFontFamily "example.ttf" `
  -CodeFontFamily "example.ttf"
```

## What it does

- Updates `customAgentFont.css` and `fixAgentFont.js`
- Points supported VS Code-family settings to the home-level files
- Refreshes inline workbench injections when present
- Patches installed Codex extension webviews to load a stable `font-webview.css`

## Current host coverage

- Visual Studio Code
- Antigravity
