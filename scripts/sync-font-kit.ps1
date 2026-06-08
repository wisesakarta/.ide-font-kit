$workspaceRoot = Split-Path -Parent $PSScriptRoot
$configPath = Join-Path $workspaceRoot "font-config.json"
$config = Get-Content $configPath | ConvertFrom-Json

function Convert-FontToken {
    param([string]$Token)

    $trimmed = ""
    if (-not [string]::IsNullOrWhiteSpace($Token)) {
        $trimmed = $Token.Trim()
    }
    if ([string]::IsNullOrWhiteSpace($trimmed)) { return $null }

    $genericFamilies = @(
        "serif", "sans-serif", "monospace", "cursive", "fantasy",
        "system-ui", "ui-sans-serif", "ui-serif", "ui-monospace",
        "math", "emoji", "fangsong"
    )
    if ($genericFamilies -contains $trimmed.ToLowerInvariant()) {
        return $trimmed.ToLowerInvariant()
    }

    $escaped = $trimmed.Replace("'", "\'")
    return "'$escaped'"
}

function New-FontStack {
    param(
        [string]$Primary,
        [object[]]$Fallbacks
    )

    $ordered = New-Object System.Collections.Generic.List[string]
    foreach ($entry in @($Primary) + @($Fallbacks)) {
        if ($null -eq $entry) { continue }
        $value = [string]$entry
        if ([string]::IsNullOrWhiteSpace($value)) { continue }
        $token = $value.Trim()
        if (-not $ordered.Contains($token)) {
            $ordered.Add($token)
        }
    }

    $converted = foreach ($token in $ordered) {
        Convert-FontToken -Token $token
    }
    return ($converted | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join ", "
}

function Write-FileUtf8NoBom {
    param(
        [string]$Path,
        [string]$Content
    )

    $directory = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($directory) -and -not (Test-Path $directory)) {
        New-Item -Path $directory -ItemType Directory -Force | Out-Null
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Write-FileIfChanged {
    param(
        [string]$Path,
        [string]$Content,
        [switch]$CreateBackup
    )

    $current = $null
    if (Test-Path $Path) {
        $current = Get-Content -LiteralPath $Path -Raw
    }

    if ($current -eq $Content) { return $false }

    if ($CreateBackup -and (Test-Path $Path)) {
        Copy-Item -LiteralPath $Path -Destination "$Path.bak-font-kit" -Force
    }

    Write-FileUtf8NoBom -Path $Path -Content $Content
    return $true
}

function Set-JsonProperty {
    param(
        [psobject]$Object,
        [string]$Name,
        $Value
    )

    $prop = $Object.PSObject.Properties[$Name]
    if ($null -ne $prop) {
        $prop.Value = $Value
    } else {
        $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value
    }
}

function Sync-SettingsFile {
    param(
        [string]$SettingsPath,
        [string]$UiStack,
        [string]$CodeStack,
        [string]$CssImportUri
    )

    if (-not (Test-Path $SettingsPath)) {
        return [PSCustomObject]@{
            Path      = $SettingsPath
            Attempted = $false
            Changed   = $false
            Error     = $null
        }
    }

    $raw = Get-Content -LiteralPath $SettingsPath -Raw
    try {
        $settings = if ([string]::IsNullOrWhiteSpace($raw)) { [pscustomobject]@{} } else { $raw | ConvertFrom-Json -ErrorAction Stop }
    } catch {
        return [PSCustomObject]@{
            Path      = $SettingsPath
            Attempted = $true
            Changed   = $false
            Error     = "Invalid JSON: $($_.Exception.Message)"
        }
    }

    Set-JsonProperty -Object $settings -Name "vscode_custom_css.imports" -Value @($CssImportUri)
    Set-JsonProperty -Object $settings -Name "vscode_custom_css.policy" -Value $true

    Set-JsonProperty -Object $settings -Name "editor.fontFamily" -Value $CodeStack
    Set-JsonProperty -Object $settings -Name "chat.editor.fontFamily" -Value $CodeStack
    Set-JsonProperty -Object $settings -Name "editor.inlineSuggest.fontFamily" -Value $CodeStack
    Set-JsonProperty -Object $settings -Name "editor.codeLensFontFamily" -Value $CodeStack
    Set-JsonProperty -Object $settings -Name "terminal.integrated.fontFamily" -Value $CodeStack
    Set-JsonProperty -Object $settings -Name "markdown.preview.fontFamily" -Value $UiStack

    $json = $settings | ConvertTo-Json -Depth 100
    $changed = Write-FileIfChanged -Path $SettingsPath -Content $json -CreateBackup

    return [PSCustomObject]@{
        Path      = $SettingsPath
        Attempted = $true
        Changed   = $changed
        Error     = $null
    }
}

$uiStack = New-FontStack -Primary $config.ui.fontFamily -Fallbacks $config.ui.fallbacks
$codeStack = New-FontStack -Primary $config.code.fontFamily -Fallbacks $config.code.fallbacks
$iconStack = "codicon, 'Material Symbols Outlined', 'Material Symbols Rounded', 'Material Symbols Sharp', 'Material Icons', 'Material Icons Outlined', 'octicons', 'Segoe MDL2 Assets', sans-serif"



$fusionCss = @"
@font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Regular'), local('ArbeitPro-Regular'); font-weight: normal; }
@font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Bold'), local('ArbeitPro-Bold'); font-weight: bold; }
@font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Book'), local('ArbeitTechnik-Book'); font-weight: normal; }
@font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Bold'), local('ArbeitTechnik-Bold'); font-weight: bold; }

:root {
    --ide-ui-font: $uiStack;
    --ide-code-font: $codeStack;
    --ide-icon-font: $iconStack;
    --vscode-font-family: var(--ide-ui-font);
    --vscode-editor-font-family: var(--ide-code-font);
    --vscode-chat-font-family: var(--ide-ui-font);
}

/* Base UI Font */
html, body, .windows, .mac, .linux, .monaco-workbench, .part, .title, .label, .name, .description, .monaco-list-row, .monaco-button, .monaco-inputbox, .monaco-count-badge, .git-decoration, .label-name, .label-description, select, textarea, input, button, .font-sans, p, h1, h2, h3, h4, h5, h6, li, a {
    font-family: var(--ide-ui-font) !important;
}

/* PROTECT ICONS - Ensure icons stay on icon stack */
[class*='codicon'], [class*='material-'], [class*='icon'], .g-icon, .material-icons, i, .symbol, .mic, .antigravity-icon {
    font-family: var(--ide-icon-font) !important;
    font-feature-settings: 'liga' 1 !important;
    font-variant-ligatures: discretionary-ligatures !important;
}

/* Editor/Terminal Surfaces */
.monaco-editor-contents, .monaco-editor *, .xterm, .xterm *, code, pre, .mono, .font-mono {
    font-family: var(--ide-code-font) !important;
}
"@

$shadowJs = @'
(function () {
    const STYLE_ID = "codex-triple-fusion";
    const UI_STACK = "__UI_STACK__";
    const CODE_STACK = "__CODE_STACK__";
    const ICON_STACK = "__ICON_STACK__";

    const CSS = `
        @font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Regular'), local('ArbeitPro-Regular'); font-weight: normal; }
        @font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Bold'), local('ArbeitPro-Bold'); font-weight: bold; }
        @font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Book'), local('ArbeitTechnik-Book'); font-weight: normal; }
        @font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Bold'), local('ArbeitTechnik-Bold'); font-weight: bold; }



        :host, :root {
            --ide-ui-font: ${UI_STACK};
            --ide-code-font: ${CODE_STACK};
            --ide-icon-font: ${ICON_STACK};
            --vscode-font-family: var(--ide-ui-font);
            --vscode-editor-font-family: var(--ide-code-font);
            --vscode-chat-font-family: var(--ide-ui-font);
        }

        /* Base UI Font */
        html, body, .windows, .mac, .linux, .monaco-workbench, :host, .part, .title, .label, .name, .description, .monaco-list-row, .monaco-button, .monaco-inputbox, .monaco-count-badge, .git-decoration, .label-name, .label-description, select, textarea, input, button, .font-sans, p, h1, h2, h3, h4, h5, h6, li, a {
            font-family: var(--ide-ui-font) !important;
        }

        /* ICON ARMOR - protect all icon elements including pseudo-elements */
        [class*="codicon"], [class*="codicon"]::before, [class*="codicon"]::after,
        [class*="material-"], [class*="material-"]::before, [class*="material-"]::after,
        [class*="icon"], [class*="icon"]::before, [class*="icon"]::after,
        .codicon, .codicon::before, .codicon::after,
        .g-icon, .mic, i, .symbol,
        .antigravity-icon, .antigravity-icon::before, .antigravity-icon::after,
        .monaco-icon-label::before,
        [style*="Material Icons"], [style*="Material Symbols"] {
            font-family: var(--ide-icon-font) !important;
            font-feature-settings: "liga" 1 !important;
            font-variant-ligatures: discretionary-ligatures !important;
            font-style: normal !important;
        }

        /* CODE SURFACES */
        .monaco-editor, .monaco-editor *, .xterm, .xterm *, code, pre, .mono, .font-mono {
            font-family: var(--ide-code-font) !important;
        }
    `;

    const inject = (root) => {
        if (!root || (root.getElementById && root.getElementById(STYLE_ID))) return;
        const style = document.createElement("style");
        style.id = STYLE_ID; style.textContent = CSS;
        (root.head || root).appendChild(style);
    };

    const patchAttachShadow = () => {
        const orig = Element.prototype.attachShadow;
        if (typeof orig !== 'function') return;
        Element.prototype.attachShadow = function(i) {
            const s = orig.call(this, i);
            setTimeout(() => { inject(s); }, 50);
            return s;
        };
    };
    inject(document.head);
    patchAttachShadow();

    // Periodic sweep for dynamic shadow roots
    setInterval(() => {
        document.querySelectorAll("*").forEach(el => {
            if (el.shadowRoot) inject(el.shadowRoot);
        });
    }, 2000);
})();
'@.Replace("__UI_STACK__", $uiStack).Replace("__CODE_STACK__", $codeStack).Replace("__ICON_STACK__", $iconStack)

$codexWebviewCss = @"
@font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Regular'), local('ArbeitPro-Regular'); font-weight: normal; }
@font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Bold'), local('ArbeitPro-Bold'); font-weight: bold; }
@font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Book'), local('ArbeitTechnik-Book'); font-weight: normal; }
@font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Bold'), local('ArbeitTechnik-Bold'); font-weight: bold; }



:root {
    --ide-ui-font: $uiStack;
    --ide-code-font: $codeStack;
    --vscode-font-family: var(--ide-ui-font);
    --vscode-chat-font-family: var(--ide-ui-font);
    --vscode-editor-font-family: var(--ide-code-font);
    --font-mono: var(--ide-code-font);
}

html, body, #root, button, input, textarea, select, [contenteditable='true'], p, h1, h2, h3, h4, h5, h6, li, a, .font-sans {
    font-family: var(--ide-ui-font) !important;
}

code, pre, kbd, samp, .cm-editor, .cm-editor *, .monaco-editor, .monaco-editor *, .xterm, .xterm *, .font-mono, [class*='code'], [class*='mono'] {
    font-family: var(--ide-code-font) !important;
}

.codicon, .codicon::before, .codicon::after,
.material-icons, .material-icons::before, .material-icons::after,
[class*='material-symbol'], [class*='material-symbol']::before, [class*='material-symbol']::after {
    font-family: $iconStack !important;
}
"@

$claudeWebviewCss = @"
@font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Regular'), local('ArbeitPro-Regular'); font-weight: normal; }
@font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Bold'), local('ArbeitPro-Bold'); font-weight: bold; }
@font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Book'), local('ArbeitTechnik-Book'); font-weight: normal; }
@font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Bold'), local('ArbeitTechnik-Bold'); font-weight: bold; }



:root {
    --ide-ui-font: $uiStack;
    --ide-code-font: $codeStack;
    --vscode-font-family: var(--ide-ui-font);
    --vscode-chat-font-family: var(--ide-ui-font);
    --vscode-editor-font-family: var(--ide-code-font);
    --app-monospace-font-family: var(--ide-code-font);
}

html, body, #root, button, input, textarea, select, p, h1, h2, h3, h4, h5, h6, li, a, .font-sans {
    font-family: var(--ide-ui-font) !important;
}

code, pre, kbd, samp, .cm-editor, .cm-editor *, .monaco-editor, .monaco-editor *, .xterm, .xterm *, [class*='code'], [class*='mono'] {
    font-family: var(--ide-code-font) !important;
}
"@

$antigravityWebviewCss = @"
@font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Regular'), local('ArbeitPro-Regular'); font-weight: normal; }
@font-face { font-family: 'ArbeitPro'; src: local('ArbeitPro-Bold'), local('ArbeitPro-Bold'); font-weight: bold; }
@font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Book'), local('ArbeitTechnik-Book'); font-weight: normal; }
@font-face { font-family: 'ArbeitTechnik'; src: local('ArbeitTechnik-Bold'), local('ArbeitTechnik-Bold'); font-weight: bold; }



:root {
    --ide-ui-font: $uiStack;
    --ide-code-font: $codeStack;
    --vscode-font-family: var(--ide-ui-font);
    --vscode-chat-font-family: var(--ide-ui-font);
    --vscode-editor-font-family: var(--ide-code-font);
}

html, body, #react-app, button, input, textarea, select, p, h1, h2, h3, h4, h5, h6, li, a, .font-sans {
    font-family: var(--ide-ui-font) !important;
}

button, input, textarea, select, .font-sans {
    font-family: var(--ide-ui-font);
}

code, pre, kbd, samp, .cm-editor, .cm-editor *, .monaco-editor, .monaco-editor *, .xterm, .xterm *, .font-mono, [class*='code'], [class*='mono'] {
    font-family: var(--ide-code-font) !important;
}

.codicon, .codicon::before, .codicon::after,
.material-icons, .material-icons::before, .material-icons::after,
[class*='material-symbol'], [class*='material-symbol']::before, [class*='material-symbol']::after {
    font-family: $iconStack !important;
}
"@

# --- HELPER FUNCTIONS ---
function Sync-CoreCssPatch {
    param([string]$CssPath, [string]$Styles)
    if (!(Test-Path $CssPath)) { return $false }
    $content = Get-Content $CssPath -Raw
    $start = "/* IDE-FONT-KIT-START */"
    $end = "/* IDE-FONT-KIT-END */"
    $pattern = [regex]::Escape($start) + "(?s:.*?)" + [regex]::Escape($end)
    $newBlock = "$start`n$Styles`n$end"
    if ($content -match $pattern) {
        $content = [regex]::Replace($content, $pattern, $newBlock)
    } else {
        $content += "`n$newBlock"
    }
    Set-Content $CssPath $content -NoNewline
    return $true
}

function Find-WorkbenchHtml {
    param([string]$InstallRoot)
    $paths = @(
        "resources\app\out\vs\code\electron-sandbox\workbench\workbench.html",
        "resources\app\out\vs\code\electron-sandbox\workbench\workbench-jetski-agent.html",
        "resources\app\out\vs\code\electron-browser\workbench\workbench.html",
        "resources\app\out\vs\code\electron-browser\workbench\workbench-jetski-agent.html",
        "resources\app\out\vs\code\browser\workbench\workbench.html"
    )
    $found = @()
    foreach ($p in $paths) {
        $full = Join-Path $InstallRoot $p
        if (Test-Path $full) { $found += $full }
    }
    return $found
}

function Resolve-InstallRoot {
    param([string]$BaseRoot)

    if (-not (Test-Path $BaseRoot)) { return $null }

    $directRoot = Join-Path $BaseRoot "resources\app"
    if (Test-Path $directRoot) {
        return $BaseRoot
    }

    $candidate = Get-ChildItem -Path $BaseRoot -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName "resources\app") } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1

    if ($candidate) {
        return $candidate.FullName
    }

    return $null
}

function Sync-WorkbenchHtmlPatch {
    param([string]$HtmlPath, [string]$JsContent)
    $content = Get-Content $HtmlPath -Raw
    # Relax CSP (Robust multiline support)
    $content = [regex]::Replace($content, '(?i)(script-src[^;]+?)(;)', {
        param($m)
        if ($m.Groups[1].Value -notmatch "'unsafe-inline'") { return "$($m.Groups[1].Value) 'unsafe-inline'$($m.Groups[2].Value)" }
        return $m.Value
    })
    $content = [regex]::Replace($content, '(?i)(style-src[^;]+?)(;)', {
        param($m)
        if ($m.Groups[1].Value -notmatch "'unsafe-inline'") { return "$($m.Groups[1].Value) 'unsafe-inline'$($m.Groups[2].Value)" }
        return $m.Value
    })
    
    # Remove old IDE-JS-START/IDE-JS-END block if present (legacy manual injection)
    $oldStart = "<!-- !! IDE-JS-START !! -->"
    $oldEnd = "<!-- !! IDE-JS-END !! -->"
    $oldPattern = [regex]::Escape($oldStart) + "(?s:.*?)" + [regex]::Escape($oldEnd)
    if ($content -match $oldPattern) {
        $content = [regex]::Replace($content, $oldPattern, "")
        Write-Host "    Removed legacy IDE-JS-START block" -ForegroundColor Yellow
    }

    # Remove inline block injected by vscode-custom-css extension to avoid stale font overrides
    $legacyCustomCssPattern = "<!-- !! VSCODE-CUSTOM-CSS-START !! -->(?s:.*?)<!-- !! VSCODE-CUSTOM-CSS-END !! -->"
    if ($content -match $legacyCustomCssPattern) {
        $content = [regex]::Replace($content, $legacyCustomCssPattern, "")
        Write-Host "    Removed legacy VSCODE-CUSTOM-CSS block" -ForegroundColor Yellow
    }

    # Remove legacy statusbar indicator script from vscode-custom-css extension
    $legacyIndicatorPattern = "<script>/\* eslint-env browser \*/(?s:.*?)be5invis\.vscode-custom-css(?s:.*?)</script>"
    if ($content -match $legacyIndicatorPattern) {
        $content = [regex]::Replace($content, $legacyIndicatorPattern, "")
        Write-Host "    Removed legacy vscode-custom-css indicator script" -ForegroundColor Yellow
    }
    
    # Also remove any bare <script> block with codex-triple-fusion that isn't wrapped in markers
    $barePattern = '<script>\(function \(\) \{\s*const STYLE_ID = "codex-triple-fusion"(?s:.*?)</script>'
    if ($content -match $barePattern) {
        $content = [regex]::Replace($content, $barePattern, "")
        Write-Host "    Removed bare codex-triple-fusion script" -ForegroundColor Yellow
    }
    
    $start = "<!-- IDE-FONT-KIT-START -->"
    $end = "<!-- IDE-FONT-KIT-END -->"
    $pattern = [regex]::Escape($start) + "(?s:.*?)" + [regex]::Escape($end)
    $newBlock = "$start`n<script>$JsContent</script>`n$end"
    if ($content -match $pattern) {
        $content = [regex]::Replace($content, $pattern, $newBlock)
    } else {
        # Insert right after <head> to ensure earliest possible injection
        $content = $content -replace "(<head>)", "`$1`n$newBlock"
    }
    Set-Content $HtmlPath $content -NoNewline
    return $true
}

function Sync-CssBlockPatch {
    param(
        [string]$CssPath,
        [string]$Styles,
        [string]$MarkerName
    )

    if (!(Test-Path $CssPath)) { return $false }

    $content = Get-Content $CssPath -Raw
    $start = "/* IDE-FONT-KIT-$MarkerName-START */"
    $end = "/* IDE-FONT-KIT-$MarkerName-END */"
    $pattern = [regex]::Escape($start) + "(?s:.*?)" + [regex]::Escape($end)
    $newBlock = "$start`n$Styles`n$end"

    if ($content -match $pattern) {
        $content = [regex]::Replace($content, $pattern, $newBlock)
    } else {
        $content += "`n`n$newBlock"
    }

    Set-Content $CssPath $content -NoNewline
    return $true
}

function Sync-WebviewHtmlStylePatch {
    param(
        [string]$HtmlPath,
        [string]$Styles,
        [string]$MarkerName
    )

    if (!(Test-Path $HtmlPath)) { return $false }

    $content = Get-Content $HtmlPath -Raw
    $start = "<!-- IDE-FONT-KIT-$MarkerName-START -->"
    $end = "<!-- IDE-FONT-KIT-$MarkerName-END -->"
    $pattern = [regex]::Escape($start) + "(?s:.*?)" + [regex]::Escape($end)
    $newBlock = "$start`n<style>`n$Styles`n</style>`n$end"

    if ($content -match $pattern) {
        $content = [regex]::Replace($content, $pattern, $newBlock)
    } elseif ($content -match "(?i)<head>") {
        $content = $content -replace "(?i)<head>", "<head>`n$newBlock"
    } elseif ($content -match "(?i)</head>") {
        $content = $content -replace "(?i)</head>", "$newBlock`n</head>"
    } elseif ($content -match "(?i)<html>") {
        $content = $content -replace "(?i)<html>", "<html>`n<head>`n$newBlock`n</head>"
    } else {
        $content = "$newBlock`n$content"
    }

    Set-Content $HtmlPath $content -NoNewline
    return $true
}

function Find-ExtensionRoots {
    param(
        [string[]]$ExtensionRoots,
        [string[]]$NamePatterns
    )

    $seen = @{}
    $results = New-Object System.Collections.Generic.List[string]

    foreach ($root in $ExtensionRoots) {
        if ([string]::IsNullOrWhiteSpace($root) -or !(Test-Path $root)) { continue }

        foreach ($pattern in $NamePatterns) {
            Get-ChildItem -Path $root -Directory -Filter $pattern -ErrorAction SilentlyContinue |
                Sort-Object LastWriteTime -Descending |
                ForEach-Object {
                    $key = $_.FullName.ToLowerInvariant()
                    if (-not $seen.ContainsKey($key)) {
                        $seen[$key] = $true
                        $results.Add($_.FullName)
                    }
                }
        }
    }

    return $results
}

function Sync-CodexWebview {
    param(
        [string]$ExtensionRoot,
        [string]$Styles
    )

    $webviewDir = Join-Path $ExtensionRoot "webview"
    $htmlPath = Join-Path $webviewDir "index.html"
    if (!(Test-Path $htmlPath)) { return $false }

    $cssPath = Join-Path $webviewDir "font-webview.css"
    Set-Content $cssPath $Styles -NoNewline
    $linked = Sync-WebviewHtmlStylePatch -HtmlPath $htmlPath -Styles $Styles -MarkerName "CODEX"
    return $linked
}

function Sync-ClaudeWebview {
    param(
        [string]$ExtensionRoot,
        [string]$Styles
    )

    $cssPath = Join-Path $ExtensionRoot "webview\index.css"
    return (Sync-CssBlockPatch -CssPath $cssPath -Styles $Styles -MarkerName "CLAUDE")
}

function Sync-AntigravityAgentPanel {
    param(
        [string]$InstallRoot,
        [string]$Styles
    )

    $htmlPath = Join-Path $InstallRoot "resources\app\extensions\antigravity\cascade-panel.html"
    if (!(Test-Path $htmlPath)) { return $false }

    $cssPath = Join-Path $InstallRoot "resources\app\extensions\antigravity\font-agent.css"
    Set-Content $cssPath $Styles -NoNewline
    $linked = Sync-WebviewHtmlStylePatch -HtmlPath $htmlPath -Styles $Styles -MarkerName "ANTIGRAVITY"
    return $linked
}

# --- EXECUTION ---
$outDir = Join-Path $workspaceRoot "out"
if (-not (Test-Path $outDir)) { New-Item -Path $outDir -ItemType Directory -Force | Out-Null }
$generatedCssPath = Join-Path $outDir "custom-ide-font.css"
$generatedJsPath = Join-Path $outDir "fix-ide-font.js"

$generatedCss = "/* Generated by IDE Font Kit. Do not edit manually. */`n$fusionCss"
$generatedJs = "/* Generated by IDE Font Kit. Do not edit manually. */`n$shadowJs"

$generatedCssChanged = Write-FileIfChanged -Path $generatedCssPath -Content $generatedCss
$generatedJsChanged = Write-FileIfChanged -Path $generatedJsPath -Content $generatedJs
Write-Host "Generated outputs: custom-ide-font.css=$generatedCssChanged, fix-ide-font.js=$generatedJsChanged" -ForegroundColor Cyan

$cssImportUri = ([System.Uri]::new($generatedCssPath)).AbsoluteUri
$settingsCandidates = @(
    "$HOME\AppData\Roaming\Code\User\settings.json",
    "$HOME\AppData\Roaming\Code - Insiders\User\settings.json",
    "$HOME\AppData\Roaming\Cursor\User\settings.json",
    "$HOME\AppData\Roaming\Antigravity IDE\User\settings.json",
    "$HOME\.cursor\User\settings.json",
    "$HOME\.antigravity\User\settings.json"
)

$settingsSynced = @()
foreach ($settingsPath in $settingsCandidates) {
    $settingsResult = Sync-SettingsFile -SettingsPath $settingsPath -UiStack $uiStack -CodeStack $codeStack -CssImportUri $cssImportUri
    if (-not $settingsResult.Attempted) { continue }
    $settingsSynced += $settingsResult
    if ([string]::IsNullOrWhiteSpace($settingsResult.Error)) {
        Write-Host "  [Settings] $settingsPath => changed=$($settingsResult.Changed)"
    } else {
        Write-Host "  [Settings] $settingsPath => ERROR: $($settingsResult.Error)" -ForegroundColor Red
    }
}
if ($settingsSynced.Count -eq 0) {
    Write-Host "  [Settings] No compatible settings.json found" -ForegroundColor Yellow
}

$targets = @(
    @{ Name = "Antigravity"; Root = Resolve-InstallRoot -BaseRoot "$env:LOCALAPPDATA\Programs\Antigravity IDE" },
    @{ Name = "VS Code"; Root = Resolve-InstallRoot -BaseRoot "C:\Users\farha\AppData\Local\Programs\Microsoft VS Code" }
) | Where-Object { -not [string]::IsNullOrWhiteSpace($_.Root) }

$cssPaths = @(
    "resources\app\out\vs\workbench\workbench.desktop.main.css",
    "resources\app\out\jetskiMain.tailwind.css"
)

foreach ($target in $targets) {
    Write-Host "Syncing $($target.Name) at $($target.Root)..." -ForegroundColor Cyan
    $results = @()
    foreach ($rel in $cssPaths) {
        $p = Join-Path $target.Root $rel
        if (Test-Path $p) {
            $res = Sync-CoreCssPatch -CssPath $p -Styles $fusionCss
            $results += "$rel=$res"
        }
    }

    $htmlPaths = Find-WorkbenchHtml -InstallRoot $target.Root
    if ($htmlPaths.Count -gt 0) {
        foreach ($htmlPath in $htmlPaths) {
            $h = Sync-WorkbenchHtmlPatch -HtmlPath $htmlPath -JsContent $shadowJs
            Write-Host "  [$($target.Name)] CSS=[$($results -join ', ')] HTML=$h ($($htmlPath | Split-Path -Leaf))"
        }
    } else {
        Write-Host "  [$($target.Name)] HTML NOT FOUND" -ForegroundColor Yellow
    }

    if ($target.Name -eq "Antigravity") {
        $agRes = Sync-AntigravityAgentPanel -InstallRoot $target.Root -Styles $antigravityWebviewCss
        if ($agRes) {
            Write-Host "  [Antigravity] Agent Panel (cascade-panel.html) patched successfully"
        } else {
            Write-Host "  [Antigravity] Agent Panel (cascade-panel.html) not found or skipped" -ForegroundColor Yellow
        }
    }
}

$extensionRoots = @(
    "$HOME\.vscode\extensions",
    "$HOME\.cursor\extensions",
    "$HOME\.antigravity\extensions"
)

$codexExtensions = Find-ExtensionRoots -ExtensionRoots $extensionRoots -NamePatterns @("openai.chatgpt-*")
if ($codexExtensions.Count -eq 0) {
    Write-Host "  [Codex Webview] No openai.chatgpt-* extension found" -ForegroundColor Yellow
} else {
    foreach ($ext in $codexExtensions) {
        $res = Sync-CodexWebview -ExtensionRoot $ext -Styles $codexWebviewCss
        Write-Host "  [Codex Webview] $([System.IO.Path]::GetFileName($ext)) => $res"
    }
}

$claudeExtensions = Find-ExtensionRoots -ExtensionRoots $extensionRoots -NamePatterns @("anthropic.claude-code-*")
if ($claudeExtensions.Count -eq 0) {
    Write-Host "  [Claude Webview] No anthropic.claude-code-* extension found" -ForegroundColor Yellow
} else {
    foreach ($ext in $claudeExtensions) {
        $res = Sync-ClaudeWebview -ExtensionRoot $ext -Styles $claudeWebviewCss
        Write-Host "  [Claude Webview] $([System.IO.Path]::GetFileName($ext)) => $res"
    }
}
