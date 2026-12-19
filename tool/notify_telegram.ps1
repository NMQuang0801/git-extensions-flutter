# BOUNDARY: Telegram notify after Windows CI build. Secrets from env only.
$ErrorActionPreference = 'Stop'

if (-not $env:TELEGRAM_BOT_TOKEN -or -not $env:TELEGRAM_CHAT_ID) {
  Write-Host 'Skip Telegram notify: TELEGRAM_BOT_TOKEN / TELEGRAM_CHAT_ID not set'
  exit 0
}

$platform = if ($env:PLATFORM) { $env:PLATFORM } else { 'unknown' }
$status = if ($env:STATUS) { $env:STATUS } else { 'unknown' }
$sha = if ($env:GITHUB_SHA) { $env:GITHUB_SHA.Substring(0, [Math]::Min(7, $env:GITHUB_SHA.Length)) } else { '' }

$text = @"
Git Extensions Flutter — $platform build: $status
Repo: $($env:GITHUB_REPOSITORY)
Ref: $($env:GITHUB_REF_NAME) ($sha)
Run: $($env:RUN_URL)
Download: $($env:DOWNLOAD_URL)
"@

$msgUri = "https://api.telegram.org/bot$($env:TELEGRAM_BOT_TOKEN)/sendMessage"
Invoke-RestMethod -Method Post -Uri $msgUri -Body @{
  chat_id = $env:TELEGRAM_CHAT_ID
  text = $text
  disable_web_page_preview = 'false'
} | Out-Null

if ($status -eq 'success' -and $env:FILE_PATH -and (Test-Path $env:FILE_PATH)) {
  $docUri = "https://api.telegram.org/bot$($env:TELEGRAM_BOT_TOKEN)/sendDocument"
  $form = @{
    chat_id = $env:TELEGRAM_CHAT_ID
    document = Get-Item $env:FILE_PATH
    caption = "$platform build file"
  }
  Invoke-RestMethod -Method Post -Uri $docUri -Form $form | Out-Null
}

Write-Host "Telegram notify done ($platform / $status)"
