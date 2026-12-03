# سرور ساده محلی برای تست برنامه روی همین کامپیوتر
# اجرا:  powershell -ExecutionPolicy Bypass -File .\serve.ps1
# سپس در مرورگر:  http://localhost:8080
#
# نکته: دوربین فقط روی HTTPS یا localhost کار می‌کند.
# برای تست روی گوشی، برنامه را روی GitHub Pages منتشر کنید.

param(
    [int]$Port = 8080
)

$root = (Resolve-Path $PSScriptRoot).Path.TrimEnd('\')

$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $Port)

try {
    $listener.Start()
} catch {
    Write-Host "امکان شروع سرور روی پورت $Port وجود ندارد: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

$mimeTypes = @{
    '.html'        = 'text/html; charset=utf-8'
    '.htm'         = 'text/html; charset=utf-8'
    '.js'          = 'application/javascript; charset=utf-8'
    '.css'         = 'text/css; charset=utf-8'
    '.json'        = 'application/json; charset=utf-8'
    '.webmanifest' = 'application/manifest+json; charset=utf-8'
    '.png'         = 'image/png'
    '.jpg'         = 'image/jpeg'
    '.jpeg'        = 'image/jpeg'
    '.svg'         = 'image/svg+xml'
    '.ico'         = 'image/x-icon'
    '.map'         = 'application/json; charset=utf-8'
    '.xlsx'        = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
}

Write-Host ""
Write-Host "  سرور انبارگردانی جزیره روشن شد" -ForegroundColor Green
Write-Host "  http://localhost:$Port" -ForegroundColor Cyan
Write-Host "  برای خروج: Ctrl+C" -ForegroundColor DarkGray
Write-Host ""

while ($true) {
    $client = $null

    try {
        $client = $listener.AcceptTcpClient()
        $stream = $client.GetStream()
        $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::ASCII, $false, 8192, $true)

        $requestLine = $reader.ReadLine()

        # خواندن و دور ریختن هدرها
        while ($true) {
            $line = $reader.ReadLine()
            if ($null -eq $line -or $line -eq '') { break }
        }

        if ([string]::IsNullOrWhiteSpace($requestLine)) { continue }

        $parts = $requestLine.Split(' ')
        $method = $parts[0]
        $rawPath = if ($parts.Length -gt 1) { $parts[1] } else { '/' }

        if ($method -ne 'GET' -and $method -ne 'HEAD') {
            $body = [System.Text.Encoding]::UTF8.GetBytes('Method Not Allowed')
            $header = "HTTP/1.1 405 Method Not Allowed`r`nContent-Type: text/plain; charset=utf-8`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n"
            $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
            $stream.Write($headerBytes, 0, $headerBytes.Length)
            $stream.Write($body, 0, $body.Length)
            continue
        }

        $pathOnly = $rawPath.Split('?')[0]
        $pathOnly = [System.Uri]::UnescapeDataString($pathOnly).Replace('/', '\').TrimStart('\')

        if ([string]::IsNullOrWhiteSpace($pathOnly)) {
            $pathOnly = 'index.html'
        }

        $candidate = [System.IO.Path]::GetFullPath((Join-Path $root $pathOnly))

        if (-not $candidate.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
            $candidate = $null
        }

        if ($null -eq $candidate -or -not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            $candidate = Join-Path $root 'index.html'
        }

        $bytes = [System.IO.File]::ReadAllBytes($candidate)
        $extension = [System.IO.Path]::GetExtension($candidate).ToLowerInvariant()
        $mimeType = if ($mimeTypes.ContainsKey($extension)) { $mimeTypes[$extension] } else { 'application/octet-stream' }

        $header = "HTTP/1.1 200 OK`r`nContent-Type: $mimeType`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`nCache-Control: no-store`r`n`r`n"
        $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($header)

        $stream.Write($headerBytes, 0, $headerBytes.Length)
        if ($method -eq 'GET') {
            $stream.Write($bytes, 0, $bytes.Length)
        }

        Write-Host ("  {0}  {1}" -f $method, $rawPath) -ForegroundColor DarkGray
    } catch {
        # اتصال ناموفق یا قطع شده — ادامه می‌دهیم
    } finally {
        if ($client) { $client.Close() }
    }
}
