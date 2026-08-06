# Runs the pre-registration app on Chrome with the loopback exclusions the
# Flutter tool needs when an HTTP proxy is configured.
#
# NOTE: keep this file ASCII-only. Windows PowerShell 5.1 reads a BOM-less
# script as ANSI, so a UTF-8 em dash decodes to three characters, one of which
# is a smart quote that the parser treats as a string delimiter.
#
# Why this exists
# ---------------
# "flutter run -d chrome" drives the browser over Chrome's DevTools endpoint on
# 127.0.0.1. Dart's HttpClient honours HTTP_PROXY / HTTPS_PROXY from the
# environment, so with a proxy set and no exclusion list that loopback request
# goes to the remote proxy, which answers 502 (or hangs). The symptoms are:
#
#   Unable to connect to Chrome debug port: 54129
#   502 Bad Gateway
#
# ...or the run sitting on "Waiting for connection from debug service on
# Chrome..." until it times out, with the page loading every module but
# rendering blank. In a DDC debug build the injected dwds client only calls
# $dartRunMain() once the debug handshake completes, so main() never runs.
#
# NO_PROXY fixes it, and is set persistently at the user level. But environment
# variables are inherited from the parent process rather than re-read from the
# registry, so a terminal or IDE started before that value existed will never
# see it. Rather than depending on everyone remembering to open a fresh
# terminal, this script sets the exclusions for its own process.
#
# Usage:  powershell -File tool/run-web.ps1 [-Port 50037]

param(
    [int]$Port = 50037
)

$ErrorActionPreference = 'Stop'

# Loopback must never be proxied. 10.0.2.2 is the Android emulator's alias for
# the host machine and is excluded for the same reason.
$exclusions = 'localhost,127.0.0.1,::1,0.0.0.0,10.0.2.2,*.local'
$env:NO_PROXY = $exclusions
$env:no_proxy = $exclusions

if ($env:HTTP_PROXY -or $env:HTTPS_PROXY) {
    Write-Host 'proxy detected - excluding loopback via NO_PROXY' -ForegroundColor DarkGray
}

# Run from the package root regardless of where the script was invoked from.
Set-Location (Join-Path $PSScriptRoot '..')

Write-Host ('starting on http://localhost:{0}' -f $Port) -ForegroundColor Cyan
flutter run -d chrome --web-port $Port @args
