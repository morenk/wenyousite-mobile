[CmdletBinding()]
param(
  [string]$BackendPath = '..\references\wenyousite-backend',
  [string]$Remote = 'origin',
  [string]$Branch = 'dev',
  [string]$Revision,
  [switch]$SkipFetch
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($env:OS -ne 'Windows_NT') {
  throw 'Mobile contract sync is only supported on Windows.'
}

$backend = (Resolve-Path -LiteralPath $BackendPath).Path
$mobile = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$contractDirectory = Join-Path $mobile 'contracts'
$utf8WithoutBom = [System.Text.UTF8Encoding]::new($false)

function Invoke-BackendGit {
  param([string[]]$GitArguments)

  $output = @(& git -C $backend @GitArguments)
  if ($LASTEXITCODE -ne 0) {
    throw "Backend reference git command failed: git $($GitArguments -join ' ')"
  }
  return $output
}

function Export-BackendBlob {
  param(
    [string]$Source,
    [string]$Destination,
    [string]$SourceRevision = $revision,
    [string]$ExpectedSha256
  )

  $gitCommand = (Get-Command git.exe -ErrorAction Stop).Source
  $startInfo = New-Object System.Diagnostics.ProcessStartInfo
  $startInfo.FileName = $gitCommand
  $startInfo.Arguments = "-C `"$backend`" show `"$SourceRevision`:$Source`""
  $startInfo.UseShellExecute = $false
  $startInfo.CreateNoWindow = $true
  $startInfo.RedirectStandardOutput = $true
  $startInfo.RedirectStandardError = $true

  $process = New-Object System.Diagnostics.Process
  $process.StartInfo = $startInfo
  if (-not $process.Start()) {
    throw "Cannot start git while exporting $Source."
  }
  $bytes = New-Object System.IO.MemoryStream
  try {
    $process.StandardOutput.BaseStream.CopyTo($bytes)
    $errorOutput = $process.StandardError.ReadToEnd()
    $process.WaitForExit()
    if ($process.ExitCode -ne 0) {
      throw "Cannot export $Source from backend commit $SourceRevision. $errorOutput"
    }
    if ($ExpectedSha256) {
      $hasher = [System.Security.Cryptography.SHA256]::Create()
      try {
        $actualHash = [BitConverter]::ToString($hasher.ComputeHash($bytes.ToArray())).Replace('-', '').ToLowerInvariant()
      } finally { $hasher.Dispose() }
      if ($actualHash -ne $ExpectedSha256) {
        throw "Pinned editor list contract SHA-256 mismatch at $SourceRevision."
      }
    }
    [System.IO.File]::WriteAllBytes($Destination, $bytes.ToArray())
  } finally {
    $bytes.Dispose()
    $process.Dispose()
  }
}

if (-not $SkipFetch) {
  Write-Host "Fetching committed backend contract source: $Remote/$Branch"
  Invoke-BackendGit @('fetch', '--quiet', $Remote, $Branch) | Out-Null
}

$contractRef = "$Remote/$Branch"
$selectedRef = $contractRef
if (-not [string]::IsNullOrWhiteSpace($Revision)) {
  if ($Revision -notmatch '^[0-9a-fA-F]{40}$') {
    throw 'Revision must be a full 40-character commit SHA.'
  }
  $selectedRef = $Revision
}
$revisionOutput = @(Invoke-BackendGit @(
  'rev-parse',
  '--verify',
  "$selectedRef^{commit}"
))
$revision = $revisionOutput[-1].Trim()
if ($revision -notmatch '^[0-9a-f]{40}$') {
  throw "Cannot resolve $contractRef to a full backend commit."
}
& git -C $backend merge-base --is-ancestor $revision $contractRef
if ($LASTEXITCODE -ne 0) {
  throw "Selected revision must be an ancestor of $contractRef."
}

# 只保留已经被 Mobile PR15 消费的这一份独立契约，不支持任意来源覆盖。
$editorListSource = Get-Content -LiteralPath (Join-Path $contractDirectory 'markdown-editor-list-v1-source.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ($editorListSource.schemaVersion -ne 1 -or
    $editorListSource.file -ne 'markdown-editor-list-v1-fixtures.json' -or
    $editorListSource.backendRevision -notmatch '^[0-9a-f]{40}$' -or
    $editorListSource.sha256 -notmatch '^[0-9a-f]{64}$') {
  throw 'Invalid pinned editor list contract source manifest.'
}
$editorListRevision = [string]$editorListSource.backendRevision
Invoke-BackendGit @('cat-file', '-e', "$editorListRevision`:$('contracts/' + $editorListSource.file)") | Out-Null

$inlineSource = Get-Content -LiteralPath (Join-Path $contractDirectory 'markdown-inline-combinations-v1-source.json') -Raw -Encoding UTF8 | ConvertFrom-Json
if ($inlineSource.schemaVersion -ne 1 -or $inlineSource.backendRevision -notmatch '^[0-9a-f]{40}$') {
  throw 'Invalid pinned inline combination contract source manifest.'
}
$inlineFiles = @('markdown-inline-combinations-v1-fixtures.json', 'markdown-inline-combinations-v1.schema.json')
foreach ($inlineFile in $inlineFiles) {
  if ($inlineSource.files.$inlineFile -notmatch '^[0-9a-f]{64}$') { throw 'Invalid inline contract SHA-256.' }
}

$backendContractPaths = @(Invoke-BackendGit @(
  'ls-tree',
  '-r',
  '--name-only',
  $revision,
  '--',
  'contracts',
  'docs/android-direct-download.md'
))

function Resolve-UniqueBackendContract {
  param(
    [string]$Pattern,
    [string]$Description
  )

  $matches = @($backendContractPaths | Where-Object { $_ -match $Pattern })
  if ($matches.Count -ne 1) {
    throw "Expected exactly one $Description contract at $revision, found $($matches.Count)."
  }
  return $matches[0]
}

$markdownNodesSource = Resolve-UniqueBackendContract `
  '^contracts/markdown-v[0-9]+-nodes-fixtures\.json$' `
  'Markdown nodes'
$markdownVersionMatch = [regex]::Match(
  $markdownNodesSource,
  '^contracts/markdown-v([0-9]+)-nodes-fixtures\.json$'
)
if (-not $markdownVersionMatch.Success) {
  throw "Cannot read the Markdown version from $markdownNodesSource."
}
$markdownFixtureSource =
  "contracts/markdown-v$($markdownVersionMatch.Groups[1].Value)-fixtures.json"
if ($markdownFixtureSource -notin $backendContractPaths) {
  throw "The active Markdown content contract is missing: $markdownFixtureSource"
}
$markdownEditorSource = Resolve-UniqueBackendContract `
  '^contracts/markdown-editor-roundtrip-v[0-9]+-fixtures\.json$' `
  'Markdown editor round-trip'
$editorClipboardSource = Resolve-UniqueBackendContract `
  '^contracts/editor-clipboard-v[0-9]+-fixtures\.json$' `
  'editor clipboard'
$threadCategorySource = Resolve-UniqueBackendContract `
  '^contracts/thread-category-v[0-9]+-fixtures\.json$' `
  'thread category'

$contractFiles = @(
  @{ Source = 'contracts/admin-font-management-v1-fixtures.json'; Destination = 'admin-font-management-v1-fixtures.json' },
  @{ Source = 'docs/admin-font-management.md'; Destination = 'admin-font-management.md' },
  @{ Source = 'docs/dynamic-text-fonts.md'; Destination = 'dynamic-text-fonts.md' },
  @{ Source = 'contracts/markdown-text-font-v2.schema.json'; Destination = 'markdown-text-font-v2.schema.json' },
  @{ Source = 'contracts/markdown-text-font-v2-fixtures.json'; Destination = 'markdown-text-font-v2-fixtures.json' },
  @{ Source = 'contracts/thread-font-dynamic-v2-fixtures.json'; Destination = 'thread-font-dynamic-v2-fixtures.json' },
  @{ Source = 'contracts/thread-font-manifest-v2.schema.json'; Destination = 'thread-font-manifest-v2.schema.json' },
  @{ Source = 'contracts/thread-font-runtime-policy-v3.json'; Destination = 'thread-font-runtime-policy-v3.json' },
  @{ Source = 'contracts/thread-font-runtime-policy-v3.schema.json'; Destination = 'thread-font-runtime-policy-v3.schema.json' },
  @{ Source = 'contracts/thread-font-v1-import-map.json'; Destination = 'thread-font-v1-import-map.json' },
  @{ Source = 'contracts/thread-font-runtime-policy-v2.json'; Destination = 'thread-font-runtime-policy-v2.json' },
  @{ Source = 'contracts/thread-font-runtime-policy-v2.schema.json'; Destination = 'thread-font-runtime-policy-v2.schema.json' },
  @{ Source = 'contracts/thread-font-runtime-policy-v2-fixtures.json'; Destination = 'thread-font-runtime-policy-v2-fixtures.json' },
  @{ Source = 'docs/thread-font-runtime-policy.md'; Destination = 'thread-font-runtime-policy.md' },
  @{ Source = 'contracts/markdown-text-font-v1.schema.json'; Destination = 'markdown-text-font-v1.schema.json' },
  @{ Source = 'contracts/markdown-text-font-v1-fixtures.json'; Destination = 'markdown-text-font-v1-fixtures.json' },
  @{ Source = 'contracts/thread-font-catalog-v1.json'; Destination = 'thread-font-catalog-v1.json' },
  @{ Source = 'contracts/thread-font-catalog-v1.schema.json'; Destination = 'thread-font-catalog-v1.schema.json' },
  @{ Source = 'contracts/thread-font-sources-v1.json'; Destination = 'thread-font-sources-v1.json' },
  @{ Source = 'contracts/thread-font-sources-v1.schema.json'; Destination = 'thread-font-sources-v1.schema.json' },
  @{ Source = 'contracts/thread-font-manifest-v1.json'; Destination = 'thread-font-manifest-v1.json' },
  @{ Source = 'contracts/thread-font-manifest-v1.schema.json'; Destination = 'thread-font-manifest-v1.schema.json' },
  @{ Source = 'contracts/archive/thread-font-xiaocheng-lafeng-v1.json'; Destination = 'archive/thread-font-xiaocheng-lafeng-v1.json' },
  @{ Source = 'docs/markdown-text-font-v1.md'; Destination = 'markdown-text-font-v1.md' },
  @{ Source = 'docs/thread-font-assets.md'; Destination = 'thread-font-assets.md' },
  @{ Source = 'contracts/gallery-image-occurrences.json'; Destination = 'gallery-image-occurrences.json' },
  @{ Source = 'contracts/openapi.json'; Destination = 'openapi.json' },
  @{ Source = $markdownFixtureSource; Destination = (Split-Path -Leaf $markdownFixtureSource) },
  @{ Source = $markdownNodesSource; Destination = (Split-Path -Leaf $markdownNodesSource) },
  @{ Source = $markdownEditorSource; Destination = (Split-Path -Leaf $markdownEditorSource) },
  @{ Source = 'contracts/markdown-inline-combinations-v1-fixtures.json'; Destination = 'markdown-inline-combinations-v1-fixtures.json' },
  @{ Source = 'contracts/markdown-inline-combinations-v1.schema.json'; Destination = 'markdown-inline-combinations-v1.schema.json' },
  @{ Source = $editorClipboardSource; Destination = (Split-Path -Leaf $editorClipboardSource) },
  @{ Source = 'contracts/markdown-text-color-v1-fixtures.json'; Destination = 'markdown-text-color-v1-fixtures.json' },
  @{ Source = 'contracts/markdown-text-color-v1.schema.json'; Destination = 'markdown-text-color-v1.schema.json' },
  @{ Source = 'docs/markdown-text-color-v1.md'; Destination = 'markdown-text-color-v1.md' },
  @{ Source = 'contracts/markdown-v5-image-alignment-fixtures.json'; Destination = 'markdown-v5-image-alignment-fixtures.json' },
  @{ Source = 'contracts/markdown-v6-role-mentions-fixtures.json'; Destination = 'markdown-v6-role-mentions-fixtures.json' },
  @{ Source = 'contracts/markdown-text-color-v1-fixtures.json'; Destination = 'markdown-text-color-v1-fixtures.json' },
  @{ Source = 'contracts/markdown-text-color-v1.schema.json'; Destination = 'markdown-text-color-v1.schema.json' },
  @{ Source = 'docs/markdown-text-color-v1.md'; Destination = 'markdown-text-color-v1.md' },
  @{ Source = 'docs/markdown-v6-role-mentions.md'; Destination = 'markdown-v6-role-mentions.md' },
  @{ Source = 'contracts/markdown-editor-newline-v1-fixtures.json'; Destination = 'markdown-editor-newline-v1-fixtures.json' },
  @{ Source = 'contracts/rich-text-behavior-v1-fixtures.json'; Destination = 'rich-text-behavior-v1-fixtures.json' },
  @{ Source = 'contracts/rich-text-behavior-v1.schema.json'; Destination = 'rich-text-behavior-v1.schema.json' },
  @{ Source = 'contracts/rich-text-behavior-results-v1.schema.json'; Destination = 'rich-text-behavior-results-v1.schema.json' },
  @{ Source = 'contracts/markdown-editor-list-v1-fixtures.json'; Destination = 'markdown-editor-list-v1-fixtures.json' },
  @{ Source = 'contracts/markdown-block-boundary-v1-fixtures.json'; Destination = 'markdown-block-boundary-v1-fixtures.json' },
  @{ Source = 'contracts/mobile-push-v1-fixtures.json'; Destination = 'mobile-push-v1-fixtures.json' },
  @{ Source = 'contracts/mobile-push-v1.schema.json'; Destination = 'mobile-push-v1.schema.json' },
  @{ Source = 'contracts/mobile-v1-golden-fixtures.json'; Destination = 'mobile-v1-golden-fixtures.json' },
  @{ Source = 'contracts/mobile-v1-operation-coverage.json'; Destination = 'mobile-v1-operation-coverage.json' },
  @{ Source = $threadCategorySource; Destination = (Split-Path -Leaf $threadCategorySource) },
  @{ Source = 'contracts/thread-cover-media-v1-fixtures.json'; Destination = 'thread-cover-media-v1-fixtures.json' },
  @{ Source = 'contracts/media-display-v1-fixtures.json'; Destination = 'media-display-v1-fixtures.json' },
  @{ Source = 'contracts/fixtures/media-display/duplicate-frames.gif'; Destination = 'fixtures/media-display/duplicate-frames.gif' },
  @{ Source = 'contracts/fixtures/media-display/duplicate-frames.webp'; Destination = 'fixtures/media-display/duplicate-frames.webp' },
  @{ Source = 'contracts/fixtures/media-display/manifest.json'; Destination = 'fixtures/media-display/manifest.json' },
  @{ Source = 'contracts/internal-reference-v1-fixtures.json'; Destination = 'internal-reference-v1-fixtures.json' },
  @{ Source = 'contracts/discussion-navigation.v1.json'; Destination = 'discussion-navigation.v1.json' },
  @{ Source = 'docs/discussion-navigation.md'; Destination = 'discussion-navigation.md' },
  @{ Source = 'contracts/thread-identity.v1.fixtures.json'; Destination = 'thread-identity.v1.fixtures.json' },
  @{ Source = 'docs/thread-identity.md'; Destination = 'thread-identity.md' },
  @{ Source = 'contracts/rp-identity-profile-post.v1.fixtures.json'; Destination = 'rp-identity-profile-post.v1.fixtures.json' },
  @{ Source = 'docs/rp-identity-profile-post.md'; Destination = 'rp-identity-profile-post.md' },
  @{ Source = 'contracts/CHANGELOG.md'; Destination = 'CHANGELOG.md' },
  @{ Source = 'docs/mobile-client-guide.md'; Destination = 'mobile-client-guide.md' },
  @{ Source = 'docs/deprecation-register.md'; Destination = 'deprecation-register.md' },
  @{ Source = 'docs/mobile-release-operations.md'; Destination = 'mobile-release-operations.md' },
  @{ Source = 'docs/app-download-gateway.md'; Destination = 'app-download-gateway.md' },
  @{ Source = 'docs/media-display.md'; Destination = 'media-display.md' }
  @{ Source = 'contracts/markdown-audio-v1-fixtures.json'; Destination = 'markdown-audio-v1-fixtures.json' },
  @{ Source = 'contracts/markdown-audio-v1.schema.json'; Destination = 'markdown-audio-v1.schema.json' },
  @{ Source = 'docs/audio-upload.md'; Destination = 'audio-upload.md' }
)

# 旧部署没有直连和 HTML 导出切片，保留候选说明与样例，不改变实际 OpenAPI。
if ($backendContractPaths -contains 'docs/android-direct-download.md') {
  $contractFiles += @{ Source = 'docs/android-direct-download.md'; Destination = 'android-direct-download.md' }
}
if ($backendContractPaths -contains 'contracts/thread-export-v1-fixtures.json') {
  $contractFiles += @(
    @{ Source = 'contracts/thread-export-v1-fixtures.json'; Destination = 'thread-export-v1-fixtures.json' },
    @{ Source = 'docs/thread-export.md'; Destination = 'thread-export.md' }
  )
}

New-Item -ItemType Directory -Force -Path $contractDirectory | Out-Null
$desiredMarkdownFiles = @(
  Split-Path -Leaf $markdownFixtureSource
  Split-Path -Leaf $markdownNodesSource
  Split-Path -Leaf $markdownEditorSource
)
Get-ChildItem -LiteralPath $contractDirectory -File |
  Where-Object {
    $_.Name -match '^markdown-(?:v[0-9]+(?:-nodes)?|editor-roundtrip-v[0-9]+)-fixtures\.json$' -and
    $_.Name -notin $desiredMarkdownFiles
  } |
  Remove-Item -Force
$desiredThreadCategoryFile = Split-Path -Leaf $threadCategorySource
Get-ChildItem -LiteralPath $contractDirectory -File |
  Where-Object {
    $_.Name -match '^editor-clipboard-v[0-9]+-fixtures\.json$' -and
    $_.Name -ne (Split-Path -Leaf $editorClipboardSource)
  } |
  Remove-Item -Force
Get-ChildItem -LiteralPath $contractDirectory -File |
  Where-Object {
    $_.Name -match '^thread-category-v[0-9]+-fixtures\.json$' -and
    $_.Name -ne $desiredThreadCategoryFile
  } |
  Remove-Item -Force
foreach ($contractFile in $contractFiles) {
  $source = [string]$contractFile.Source
  $destination = Join-Path $contractDirectory ([string]$contractFile.Destination)
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destination) | Out-Null
  if ($source -eq 'contracts/markdown-editor-list-v1-fixtures.json') {
    Export-BackendBlob $source $destination $editorListRevision ([string]$editorListSource.sha256)
  } elseif ([string]$contractFile.Destination -in $inlineFiles) {
    Export-BackendBlob $source $destination ([string]$inlineSource.backendRevision) ([string]$inlineSource.files.($contractFile.Destination))
  } else {
    Export-BackendBlob $source $destination
  }
}

Push-Location $mobile
try {
  & dart run 'tool/normalize_synced_contract.dart' 'contracts/openapi.json'
  if ($LASTEXITCODE -ne 0) {
    throw "OpenAPI contract normalization failed with exit code $LASTEXITCODE"
  }
} finally {
  Pop-Location
}

$openApi = Get-Content `
  -LiteralPath (Join-Path $contractDirectory 'openapi.json') `
  -Encoding UTF8 -Raw | ConvertFrom-Json
$contractVersion = [string]$openApi.info.version
if ($contractVersion -notmatch '^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$') {
  throw 'Cannot read the API contract version from contracts/openapi.json.'
}
$markdownFixture = Get-Content `
  -LiteralPath (Join-Path $contractDirectory (Split-Path -Leaf $markdownFixtureSource)) `
  -Encoding UTF8 `
  -Raw |
  ConvertFrom-Json
$markdownNodes = Get-Content `
  -LiteralPath (Join-Path $contractDirectory (Split-Path -Leaf $markdownNodesSource)) `
  -Encoding UTF8 `
  -Raw |
  ConvertFrom-Json
$markdownEditor = Get-Content `
  -LiteralPath (Join-Path $contractDirectory (Split-Path -Leaf $markdownEditorSource)) `
  -Encoding UTF8 `
  -Raw |
  ConvertFrom-Json
$markdownContractVersion = [int]$markdownNodes.markdownContractVersion
if ($markdownContractVersion -lt 1 -or
    [int]$markdownFixture.version -ne $markdownContractVersion -or
    [int]$markdownEditor.markdownContractVersion -ne $markdownContractVersion) {
  throw 'Synced Markdown contracts disagree about markdownContractVersion.'
}
$metadata = @(
  "backendRevision=$revision"
  "contractVersion=$contractVersion"
  "markdownContractVersion=$markdownContractVersion"
  'internalReferenceContractVersion=1'
) -join "`n"
[System.IO.File]::WriteAllText(
  (Join-Path $contractDirectory 'backend-contract.properties'),
  "$metadata`n",
  $utf8WithoutBom
)

Write-Host "Synced backend contract $contractVersion from committed $contractRef ($revision)"
Write-Host "Retained editor list fixture from $editorListRevision; SHA-256 $($editorListSource.sha256)"
