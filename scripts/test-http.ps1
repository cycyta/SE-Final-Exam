param(
    [string]$BaseUrl = "http://127.0.0.1:3035"
)

$BaseUrl = $BaseUrl.TrimEnd('/')
$script:Failures = 0

function Invoke-TestRequest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Url,

        [hashtable]$Headers = @{}
    )

    $request = [System.Net.HttpWebRequest]::Create($Url)
    $request.Method = "GET"
    $request.Timeout = 10000
    $request.ReadWriteTimeout = 10000
    $request.AllowAutoRedirect = $true

    foreach ($name in $Headers.Keys) {
        if ($name -eq "HX-Request") {
            $request.Headers.Add("HX-Request", [string]$Headers[$name])
        }
    }

    $statusCode = 0
    $response = $null

    try {
        $response = $request.GetResponse()
        $statusCode = [int]([System.Net.HttpWebResponse]$response).StatusCode
    }
    catch [System.Net.WebException] {
        $webResponse = $_.Exception.Response
        if ($null -ne $webResponse) {
            $statusCode = [int]([System.Net.HttpWebResponse]$webResponse).StatusCode
            $response = $webResponse
        }
        else {
            throw
        }
    }

    $bytes = New-Object byte[] 0
    $text = ""

    if ($null -ne $response) {
        $stream = $response.GetResponseStream()
        if ($null -ne $stream) {
            $memory = New-Object System.IO.MemoryStream
            $buffer = New-Object byte[] 8192

            while (($count = $stream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $memory.Write($buffer, 0, $count)
            }

            $bytes = $memory.ToArray()
            $text = [System.Text.Encoding]::UTF8.GetString($bytes)

            $memory.Dispose()
            $stream.Dispose()
        }
        $response.Dispose()
    }

    return [PSCustomObject]@{
        StatusCode = $statusCode
        Content = $text
        Bytes = $bytes
    }
}

function Assert-True {
    param(
        [Parameter(Mandatory = $true)]
        [bool]$Condition,

        [Parameter(Mandatory = $true)]
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

function Test-Case {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Name,

        [Parameter(Mandatory = $true)]
        [ScriptBlock]$Case
    )

    try {
        & $Case
        Write-Host ("PASS: {0}" -f $Name)
    }
    catch {
        $script:Failures++
        Write-Host ("FAIL: {0} - {1}" -f $Name, $_.Exception.Message)
    }
}

function Get-Matches {
    param(
        [string]$Text,
        [string]$Pattern
    )

    return [regex]::Matches($Text, $Pattern)
}

Test-Case "Health endpoint content" {
    $response = Invoke-TestRequest -Url "$BaseUrl/health"
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"

    $health = $response.Content | ConvertFrom-Json
    Assert-True ($health.status -eq "ok") "Expected status ok, got $($health.status)"
    Assert-True ([int]$health.rankings -eq 9000) "Expected exactly 9000 rankings, got $($health.rankings)"
}

Test-Case "Homepage content" {
    $response = Invoke-TestRequest -Url "$BaseUrl/"
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("Supercomputer overview")) "Homepage overview heading is missing"
    Assert-True ($response.Content.Contains("Dataset summary")) "Homepage dataset summary is missing"
    Assert-True ($response.Content.Contains("hx-get=`"/overview/metrics`"")) "Homepage HTMX refresh control is missing"
}

Test-Case "Homepage overview HTMX partial" {
    $response = Invoke-TestRequest -Url "$BaseUrl/overview/metrics" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("overview-metrics")) "Overview metrics partial marker is missing"
    Assert-True ($response.Content.Contains("9,000")) "Homepage overview does not contain 9,000 rankings"
}

Test-Case "Average Rmax route and content" {
    $response = Invoke-TestRequest -Url "$BaseUrl/average-rmax?list=60&sort=desc"
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("<h1>Average Rmax</h1>")) "Average Rmax heading is missing"
    Assert-True ($response.Content.Contains("Average Rmax (TFlop/s)")) "Average Rmax table is missing"
    Assert-True ($response.Content.Contains("500 ranking records")) "List 60 does not contain the expected 500 ranking records"
}

Test-Case "Average Rmax HTMX partial" {
    $response = Invoke-TestRequest -Url "$BaseUrl/average-rmax?list=60&sort=desc" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("id=`"average-rmax-results`"")) "Average Rmax partial is missing"
    Assert-True ($response.Content.Contains("data-ranking-count=`"500`"")) "Average Rmax ranking count is not 500"
}

Test-Case "Segment counts route and content" {
    $response = Invoke-TestRequest -Url "$BaseUrl/segment-counts?list=60"
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("<h1>Supercomputers by Segment</h1>")) "Segment counts heading is missing"
    Assert-True ($response.Content.Contains("500 supercomputers across")) "List 60 segment total is not 500"
}

Test-Case "Segment counts HTMX totals" {
    $response = Invoke-TestRequest -Url "$BaseUrl/segment-counts?list=60" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("data-ranking-count=`"500`"")) "Segment ranking count is not 500"
    Assert-True ($response.Content.Contains("data-segment-count=`"6`"")) "Expected 6 canonical segment categories"

    $rows = Get-Matches $response.Content 'data-computer-count="([0-9]+)"'
    Assert-True ($rows.Count -eq 6) "Expected 6 segment result rows, got $($rows.Count)"

    $sum = 0
    foreach ($row in $rows) {
        $sum += [int]$row.Groups[1].Value
    }
    Assert-True ($sum -eq 500) "Segment counts sum to $sum, expected 500"
}

Test-Case "Historical rank route content" {
    $response = Invoke-TestRequest -Url "$BaseUrl/rank-history"
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("<h1>Historical Supercomputer Ranks</h1>")) "Rank history heading is missing"

    $systemMatch = [regex]::Match($response.Content, 'data-system-id="([1-9][0-9]*)"')
    Assert-True ($systemMatch.Success) "No representative selected system ID was found"

    $script:RepresentativeSystemId = $systemMatch.Groups[1].Value
}

Test-Case "Historical rank HTMX chronology" {
    Assert-True (-not [string]::IsNullOrEmpty($script:RepresentativeSystemId)) "Representative system ID was not captured"

    $response = Invoke-TestRequest -Url "$BaseUrl/rank-history?system=$($script:RepresentativeSystemId)" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("id=`"rank-history-results`"")) "Rank history partial is missing"
    Assert-True ($response.Content.Contains("data-publication-count=`"18`"")) "Expected 18 historical publication entries"

    $rankedMatch = [regex]::Match($response.Content, 'data-ranked-count="([0-9]+)"')
    $notRankedMatch = [regex]::Match($response.Content, 'data-not-ranked-count="([0-9]+)"')
    Assert-True ($rankedMatch.Success -and $notRankedMatch.Success) "Ranked and not-ranked counts are missing"

    $ranked = [int]$rankedMatch.Groups[1].Value
    $notRanked = [int]$notRankedMatch.Groups[1].Value
    Assert-True (($ranked + $notRanked) -eq 18) "Ranked and not-ranked counts do not total 18"

    $historyRows = Get-Matches $response.Content 'data-list-id="[0-9]+"'
    Assert-True ($historyRows.Count -eq 18) "Expected 18 chronological history rows, got $($historyRows.Count)"
}

Test-Case "Country and site route content" {
    $response = Invoke-TestRequest -Url "$BaseUrl/country-sites?list=60"
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("<h1>Supercomputers by Country and Site</h1>")) "Country and site heading is missing"
    Assert-True ($response.Content.Contains("data-ranking-count=")) "Country and site ranking count is missing"
}

Test-Case "Country and site HTMX totals" {
    $initial = Invoke-TestRequest -Url "$BaseUrl/country-sites?list=60"
    $countryMatch = [regex]::Match($initial.Content, 'data-country-id="([1-9][0-9]*)"')
    Assert-True ($countryMatch.Success) "No representative country ID was found"

    $countryId = $countryMatch.Groups[1].Value
    $response = Invoke-TestRequest -Url "$BaseUrl/country-sites?list=60&country=$countryId" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("id=`"country-sites-results`"")) "Country and site partial is missing"

    $totalMatch = [regex]::Match($response.Content, 'data-ranking-count="([0-9]+)"')
    $siteCountMatch = [regex]::Match($response.Content, 'data-site-count="([0-9]+)"')
    Assert-True ($totalMatch.Success -and $siteCountMatch.Success) "Country ranking or site count is missing"

    $total = [int]$totalMatch.Groups[1].Value
    $siteCount = [int]$siteCountMatch.Groups[1].Value
    $rows = Get-Matches $response.Content 'data-computer-count="([0-9]+)"'

    Assert-True ($rows.Count -eq $siteCount) "Displayed site count $siteCount differs from $($rows.Count) site rows"

    $sum = 0
    foreach ($row in $rows) {
        $sum += [int]$row.Groups[1].Value
    }
    Assert-True ($sum -eq $total) "Site counts sum to $sum, but country total is $total"
}

Test-Case "Rank range normal route content" {
    $response = Invoke-TestRequest -Url "$BaseUrl/rank-range?list=60&min=1&max=10"
    Assert-True -Condition ($response.StatusCode -eq 200) -Message "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True -Condition ($response.Content.Contains("<h1>Supercomputer Rank Range</h1>")) -Message "Rank range heading is missing"
    Assert-True -Condition ($response.Content.Contains("Ranks 1 to 10")) -Message "Rank range 1-10 result heading is missing"
    Assert-True -Condition ($response.Content.Contains("10 supercomputers within the selected rank range")) -Message "Rank range 1-10 did not return 10 results"
}

Test-Case "Rank range HTMX 1 to 10" {
    $response = Invoke-TestRequest -Url "$BaseUrl/rank-range?list=60&min=1&max=10" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("data-result-count=`"10`"")) "Expected 10 supercomputers in rank range"

    $rows = Get-Matches $response.Content 'data-rank="[0-9]+"'
    Assert-True ($rows.Count -eq 10) "Expected 10 rank rows, got $($rows.Count)"

    $ranks = @()
    foreach ($row in $rows) {
        $match = [regex]::Match($row.Value, 'data-rank="([0-9]+)"')
        $ranks += [int]$match.Groups[1].Value
    }
    Assert-True ($ranks[0] -eq 1 -and $ranks[-1] -eq 10) "Rank range rows are not ordered from 1 through 10"
}

Test-Case "Rank range boundary rank 1" {
    $response = Invoke-TestRequest -Url "$BaseUrl/rank-range?list=60&min=1&max=1" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("data-result-count=`"1`"")) "Boundary rank 1 must return exactly 1 result"
    Assert-True ($response.Content.Contains("data-rank=`"1`"")) "Boundary rank row 1 is missing"
}

Test-Case "Rank range boundary rank 500" {
    $response = Invoke-TestRequest -Url "$BaseUrl/rank-range?list=60&min=500&max=500" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("data-result-count=`"1`"")) "Boundary rank 500 must return exactly 1 result"
    Assert-True ($response.Content.Contains("data-rank=`"500`"")) "Boundary rank row 500 is missing"
}

Test-Case "Rank range reversed range invalid" {
    $response = Invoke-TestRequest -Url "$BaseUrl/rank-range?list=60&min=10&max=1" -Headers @{ "HX-Request" = "true" }
    Assert-True ($response.StatusCode -eq 400) "Expected HTTP 400, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("Starting rank must not exceed ending rank")) "Reversed-range message is missing"
}

Test-Case "Rank range out-of-bounds and invalid-list inputs" {
    $below = Invoke-TestRequest -Url "$BaseUrl/rank-range?list=60&min=0&max=10" -Headers @{ "HX-Request" = "true" }
    Assert-True ($below.StatusCode -eq 400) "Rank 0 must return HTTP 400, got $($below.StatusCode)"

    $above = Invoke-TestRequest -Url "$BaseUrl/rank-range?list=60&min=1&max=501" -Headers @{ "HX-Request" = "true" }
    Assert-True ($above.StatusCode -eq 400) "Rank 501 must return HTTP 400, got $($above.StatusCode)"

    $invalidList = Invoke-TestRequest -Url "$BaseUrl/rank-range?list=1&min=1&max=10" -Headers @{ "HX-Request" = "true" }
    Assert-True ($invalidList.StatusCode -eq 400) "Publication list 1 must be rejected with HTTP 400, got $($invalidList.StatusCode)"
}

Test-Case "Performance trends route content" {
    $response = Invoke-TestRequest -Url "$BaseUrl/performance-trends"
    Assert-True ($response.StatusCode -eq 200) "Expected HTTP 200, got $($response.StatusCode)"
    Assert-True ($response.Content.Contains("<h1>Historical Performance Trends</h1>")) "Performance trends heading is missing"
    Assert-True ($response.Content.Contains("Maximum Rmax")) "Maximum Rmax metric is missing"
    Assert-True ($response.Content.Contains("Average Rmax")) "Average Rmax metric is missing"
    Assert-True ($response.Content.Contains("Total Rmax")) "Total Rmax metric is missing"
}

Test-Case "Performance trends HTMX metrics and 18-list totals" {
    foreach ($metric in @("max", "avg", "total")) {
        $response = Invoke-TestRequest -Url "$BaseUrl/performance-trends?metric=$metric" -Headers @{ "HX-Request" = "true" }
        Assert-True ($response.StatusCode -eq 200) "Metric $metric returned HTTP $($response.StatusCode)"
        Assert-True ($response.Content.Contains("data-metric=`"$metric`"")) "Metric $metric partial is missing"
        Assert-True ($response.Content.Contains("data-publication-count=`"18`"")) "Metric $metric did not report 18 publication lists"
        Assert-True ($response.Content.Contains("data-ranking-count=`"9000`"")) "Metric $metric did not report 9000 ranking records"

        $chartRows = Get-Matches $response.Content 'data-chart-list-id="[0-9]+"'
        $tableRows = Get-Matches $response.Content 'data-list-id="[0-9]+"'
        Assert-True ($chartRows.Count -eq 18) "Metric $metric has $($chartRows.Count) chart rows, expected 18"
        Assert-True ($tableRows.Count -eq 18) "Metric $metric has $($tableRows.Count) table rows, expected 18"
    }
}

Test-Case "Invalid application inputs" {
    $invalidMetric = Invoke-TestRequest -Url "$BaseUrl/performance-trends?metric=unknown"
    Assert-True ($invalidMetric.StatusCode -eq 400) "Invalid metric must return HTTP 400, got $($invalidMetric.StatusCode)"

    $invalidSegment = Invoke-TestRequest -Url "$BaseUrl/segment-counts?list=1"
    Assert-True ($invalidSegment.StatusCode -eq 400) "Invalid segment publication list must return HTTP 400, got $($invalidSegment.StatusCode)"

    $invalidAverageSort = Invoke-TestRequest -Url "$BaseUrl/average-rmax?list=60&sort=random"
    Assert-True ($invalidAverageSort.StatusCode -eq 400) "Invalid Average Rmax sort must return HTTP 400, got $($invalidAverageSort.StatusCode)"

    $invalidCountry = Invoke-TestRequest -Url "$BaseUrl/country-sites?list=60&country=999999"
    Assert-True ($invalidCountry.StatusCode -eq 400) "Invalid country ID must return HTTP 400, got $($invalidCountry.StatusCode)"

    $invalidSystem = Invoke-TestRequest -Url "$BaseUrl/rank-history?system=999999"
    Assert-True ($invalidSystem.StatusCode -eq 400) "Invalid system ID must return HTTP 400, got $($invalidSystem.StatusCode)"
}

Test-Case "CSS asset" {
    $response = Invoke-TestRequest -Url "$BaseUrl/assets/styles.css"
    Assert-True ($response.StatusCode -eq 200) "CSS asset returned HTTP $($response.StatusCode)"
    Assert-True ($response.Content.Length -gt 100) "CSS asset is unexpectedly empty"
}

Test-Case "HTMX asset" {
    $response = Invoke-TestRequest -Url "$BaseUrl/assets/htmx.min.js"
    Assert-True ($response.StatusCode -eq 200) "HTMX asset returned HTTP $($response.StatusCode)"
    Assert-True ($response.Content.Length -gt 100) "HTMX asset is unexpectedly empty"
}

Test-Case "Favicon asset" {
    $response = Invoke-TestRequest -Url "$BaseUrl/assets/favicon.png"
    Assert-True ($response.StatusCode -eq 200) "Favicon asset returned HTTP $($response.StatusCode)"
    Assert-True ($response.Bytes.Length -gt 10) "Favicon asset is unexpectedly empty"
}

Write-Host ""
if ($script:Failures -gt 0) {
    Write-Host ("RESULT: FAIL ({0} failing test(s))" -f $script:Failures)
    exit 1
}

Write-Host "RESULT: PASS (all tests passed)"
exit 0
