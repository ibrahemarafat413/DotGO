# Serves the built Dot Go web app on http://localhost:5050 and opens it in Chrome.
$root = Join-Path $PSScriptRoot 'web_build'
$port = 5050
$types = @{ '.html'='text/html'; '.js'='application/javascript'; '.mjs'='application/javascript'; '.json'='application/json';
  '.wasm'='application/wasm'; '.png'='image/png'; '.jpg'='image/jpeg'; '.svg'='image/svg+xml'; '.ico'='image/x-icon';
  '.otf'='font/otf'; '.ttf'='font/ttf'; '.css'='text/css'; '.bin'='application/octet-stream'; '.frag'='application/octet-stream'; '.symbols'='text/plain' }
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")
$listener.Start()
Write-Host "Dot Go is running at http://localhost:$port  (keep this window open; close it to stop)"
Start-Process "chrome.exe" "http://localhost:$port" -ErrorAction SilentlyContinue
if (-not $?) { Start-Process "http://localhost:$port" }
while ($listener.IsListening) {
  $ctx = $listener.GetContext()
  try {
    $rel = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath).TrimStart('/')
    if ($rel -eq '') { $rel = 'index.html' }
    $path = [IO.Path]::GetFullPath((Join-Path $root $rel))
    if (-not $path.StartsWith($root) -or -not (Test-Path $path -PathType Leaf)) { $path = Join-Path $root 'index.html' }
    $bytes = [IO.File]::ReadAllBytes($path)
    $ext = [IO.Path]::GetExtension($path).ToLower()
    $ctx.Response.ContentType = if ($types.ContainsKey($ext)) { $types[$ext] } else { 'application/octet-stream' }
    $ctx.Response.Headers.Add('Cache-Control', 'no-cache')
    $ctx.Response.ContentLength64 = $bytes.Length
    $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
  } catch { Write-Host $_ } finally { $ctx.Response.Close() }
}
