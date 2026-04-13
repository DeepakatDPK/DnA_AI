param(
    [ValidateSet("search", "fetch")]
    [string]$Action = "search",
    [string]$Query = "",
    [string]$Url = "",
    [int]$TopK = 5
)

function Normalize-SearchUrl {
    param(
        [string]$RawUrl
    )

    if ([string]::IsNullOrWhiteSpace($RawUrl)) {
        return ""
    }

    $url = $RawUrl.Trim()
    if ($url.StartsWith("//")) {
        $url = "https:" + $url
    }

    if ($url -match "duckduckgo.com/l/\?") {
        try {
            $uri = [System.Uri]$url
            $queryParts = $uri.Query.TrimStart("?") -split "&"
            foreach ($part in $queryParts) {
                $kv = $part -split "=", 2
                if ($kv.Count -eq 2 -and $kv[0] -eq "uddg") {
                    return [System.Uri]::UnescapeDataString($kv[1])
                }
            }
        } catch {
            return $url
        }
    }

    return $url
}

function Invoke-LightpandaFetch {
    param(
        [string]$TargetUrl
    )

    $lightpandaCommand = Get-Command lightpanda -ErrorAction SilentlyContinue
    if (-not $lightpandaCommand) {
        return $null
    }

    try {
        $output = & $lightpandaCommand.Source fetch --obey-robots --log-level error $TargetUrl 2>&1
        if ($LASTEXITCODE -eq 0 -and $output) {
            return ($output -join "`n")
        }
    } catch {
        return $null
    }

    return $null
}

switch ($Action) {
    "search" {
        if ([string]::IsNullOrWhiteSpace($Query)) {
            Write-Error "Search action requires -Query."
            exit 1
        }

        $encodedQuery = [System.Uri]::EscapeDataString($Query)
        $searchUrl = "https://duckduckgo.com/html/?q=$encodedQuery"

        try {
            $response = Invoke-WebRequest -Uri $searchUrl -UseBasicParsing -TimeoutSec 20
            $rows = @()
            $links = @($response.Links | Where-Object { $_.href -and $_.innerText -and $_.href -match '^https?://' } | Select-Object -First $TopK)
            foreach ($link in $links) {
                $normalizedUrl = Normalize-SearchUrl -RawUrl $link.href
                $rows += [PSCustomObject]@{
                    title = ($link.innerText -replace '\s+', ' ').Trim()
                    url = $normalizedUrl
                }
            }

            if (-not $rows -and $response.Content) {
                $content = [string]$response.Content
                $regex = '<a[^>]*class="[^"]*result__a[^"]*"[^>]*href="([^"]+)"[^>]*>(.*?)</a>'
                $matches = [regex]::Matches($content, $regex, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
                foreach ($m in $matches) {
                    if ($rows.Count -ge $TopK) {
                        break
                    }
                    $url = $m.Groups[1].Value
                    $url = Normalize-SearchUrl -RawUrl $url
                    $titleRaw = $m.Groups[2].Value
                    $titleClean = [System.Text.RegularExpressions.Regex]::Replace($titleRaw, "<.*?>", "")
                    $title = [System.Net.WebUtility]::HtmlDecode(($titleClean -replace '\s+', ' ').Trim())
                    if ([string]::IsNullOrWhiteSpace($title) -or [string]::IsNullOrWhiteSpace($url)) {
                        continue
                    }
                    $rows += [PSCustomObject]@{
                        title = $title
                        url = $url
                    }
                }
            }

            if (-not $rows) {
                $bingUrl = "https://www.bing.com/search?q=$encodedQuery"
                try {
                    $bingResponse = Invoke-WebRequest -Uri $bingUrl -UseBasicParsing -TimeoutSec 20
                    if ($bingResponse.Content) {
                        $bingContent = [string]$bingResponse.Content
                        $bingRegex = '<li class="b_algo".*?<h2><a href="([^"]+)"[^>]*>(.*?)</a>'
                        $bingMatches = [regex]::Matches($bingContent, $bingRegex, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
                        foreach ($m in $bingMatches) {
                            if ($rows.Count -ge $TopK) {
                                break
                            }
                            $url = Normalize-SearchUrl -RawUrl $m.Groups[1].Value
                            $titleRaw = $m.Groups[2].Value
                            $titleClean = [System.Text.RegularExpressions.Regex]::Replace($titleRaw, "<.*?>", "")
                            $title = [System.Net.WebUtility]::HtmlDecode(($titleClean -replace '\s+', ' ').Trim())
                            if ([string]::IsNullOrWhiteSpace($title) -or [string]::IsNullOrWhiteSpace($url)) {
                                continue
                            }
                            $rows += [PSCustomObject]@{
                                title = $title
                                url = $url
                            }
                        }
                    }
                } catch {
                    # ignore fallback failure and return what is available
                }
            }

            if (-not $rows) {
                $rows += [PSCustomObject]@{
                    title = "Search results page for: $Query"
                    url = $searchUrl
                }
            }

            $rows | ConvertTo-Json -Depth 5
        } catch {
            Write-Error "Search failed: $($_.Exception.Message)"
            exit 1
        }
        break
    }
    "fetch" {
        if ([string]::IsNullOrWhiteSpace($Url)) {
            Write-Error "Fetch action requires -Url."
            exit 1
        }

        $lightpandaContent = Invoke-LightpandaFetch -TargetUrl $Url
        if ($lightpandaContent) {
            [PSCustomObject]@{
                source = "lightpanda"
                url = $Url
                content = if ($lightpandaContent.Length -gt 5000) { $lightpandaContent.Substring(0, 5000) } else { $lightpandaContent }
            } | ConvertTo-Json -Depth 5
            break
        }

        try {
            $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 20
            $text = $response.Content
            if ($text.Length -gt 5000) {
                $text = $text.Substring(0, 5000)
            }

            [PSCustomObject]@{
                source = "invoke-webrequest"
                url = $Url
                content = $text
            } | ConvertTo-Json -Depth 5
        } catch {
            Write-Error "Fetch failed: $($_.Exception.Message)"
            exit 1
        }
        break
    }
}
