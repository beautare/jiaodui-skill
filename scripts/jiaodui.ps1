<#
// jiaodui.ps1 — 校对助手 CLI（Windows PowerShell 5.1+）
// 调用 OpenAI 兼容接口 https://jd.glowjames.top/v1/chat/completions
//
//   .\jiaodui.ps1 "他慢慢的走了。"
//   .\jiaodui.ps1 -File draft.md
//   "文本" | .\jiaodui.ps1
//   Get-Content draft.md -Encoding UTF8 | .\jiaodui.ps1
//   .\jiaodui.ps1 -File draft.md -Json
//   .\jiaodui.ps1 -TextModel "他慢慢的走了。"
//
// Key 读取顺序：-Key 参数 → $env:JIAODUI_API_KEY 环境变量 → 用户主目录 .config\jiaodui\.env → 脚本目录向上查找 .env。
// 重定向的 stdin（< 文件、其他程序的管道）按 BOM / UTF-8 识别，不是合法 UTF-8 时按控制台代码页读取。
// 没有 Key 请先免费注册：https://jd.glowjames.top/register
#>
[CmdletBinding()]
param(
  [Parameter(Position = 0, ValueFromPipeline = $true)][string]$Text = "",
  [Parameter()][string]$File = "",
  [Parameter()][switch]$Json,
  [Parameter()][switch]$TextModel,
  [Parameter()][string]$Model = "jiaodui",
  [Parameter()][string]$Key = "",
  [Parameter()][string]$Url = "https://jd.glowjames.top/v1/chat/completions"
)

# 对象管道逐项进入 process，全部收齐后在 end 里拼接处理。end 块内不缩进（here-string 结束符须顶格）。
# 不要在本脚本里使用自动变量 input：powershell -File 一旦发现脚本引用它，就会抢先读走重定向的 stdin。
begin {
  $pipedLines = New-Object 'System.Collections.Generic.List[string]'
}

process {
  if ($MyInvocation.ExpectingInput) { $pipedLines.Add($Text) }
}

end {

$ErrorActionPreference = "Stop"
$ScriptVersion = "1.1.0"

function Show-Usage {
  @"
用法：
  .\jiaodui.ps1 "要校对的中文文本"
  .\jiaodui.ps1 -File draft.md [-Json] [-TextModel]
  "文本" | .\jiaodui.ps1
  Get-Content draft.md -Encoding UTF8 | .\jiaodui.ps1

选项：
  -File FILE   校对文件内容
  -Json        输出原始 JSON（默认输出可读报告）
  -TextModel   使用 jiaodui-text 模型（可读文本报告）
  -Model NAME  指定模型（jiaodui / jiaodui-text / jiaodui-json）
  -Key KEY     显式指定 API key（默认读环境变量 / .env）
  -Url URL     覆盖 API 端点

Key 读取顺序：-Key → `$env:JIAODUI_API_KEY → 用户主目录 .config\jiaodui\.env → 脚本目录向上查找 .env。
免费注册拿 Key：https://jd.glowjames.top/register
"@
}

function Read-EnvFileKey([string]$Path, [string]$Name) {
  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return "" }
  foreach ($line in (Get-Content -LiteralPath $Path)) {
    $t = $line.Trim()
    if ($t.StartsWith($Name + "=")) {
      $v = $t.Substring($Name.Length + 1).Trim().Trim('"').Trim("'")
      if ($v) { return $v }
    }
  }
  return ""
}

function Get-DotEnvKey([string]$Name) {
  # 用户配置目录优先（与 setup_env.py 写入位置一致），其次兼容旧的向上查找。
  $userHome = if ($env:USERPROFILE) { $env:USERPROFILE } else { $HOME }
  if ($userHome) {
    $userEnv = Join-Path (Join-Path (Join-Path $userHome ".config") "jiaodui") ".env"
    $v = Read-EnvFileKey $userEnv $Name
    if ($v) { return $v }
  }
  $d = $PSScriptRoot
  while ($d) {
    $v = Read-EnvFileKey (Join-Path $d ".env") $Name
    if ($v) { return $v }
    $parent = Split-Path $d -Parent
    if ((-not $parent) -or ($parent -eq $d)) { break }
    $d = $parent
  }
  return ""
}

# 本脚本开了 ErrorActionPreference = "Stop"，用 Write-Error 报错会当场终止、退出码恒为 1，
# 后面的 exit 执行不到。报错统一走这里：写 stderr，并按指定的退出码退出。
function Stop-WithError([string]$Message, [int]$Code) {
  [Console]::Error.WriteLine("jiaodui.ps1: $Message")
  exit $Code
}

# 读重定向的 stdin。[Console]::In 按控制台代码页解码，会把 UTF-8 内容读成乱码（中文系统是 936），
# 所以读原始字节：有 BOM 按 BOM，否则先按严格 UTF-8，不合法再按控制台代码页。
# 代价：极短且无标点的代码页文本可能恰好是合法 UTF-8 而被误认。
function Read-RedirectedStdin {
  $buffer = New-Object System.IO.MemoryStream
  [Console]::OpenStandardInput().CopyTo($buffer)
  $bytes = $buffer.ToArray()
  if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
    return [System.Text.Encoding]::UTF8.GetString($bytes, 3, $bytes.Length - 3)
  }
  if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
    return [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
  }
  if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
    return [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
  }
  try { return (New-Object System.Text.UTF8Encoding($false, $true)).GetString($bytes) }
  catch { return [Console]::InputEncoding.GetString($bytes) }
}

# ---- 输入：文件 > 对象管道 / 参数 > 重定向 stdin ----
if ($pipedLines.Count -gt 0) {
  # 多行按换行拼回；全是空行视为没有输入。
  $Text = $pipedLines -join "`n"
  if (-not $Text.Trim()) { $Text = "" }
}
if ($File) {
  if (-not (Test-Path $File -PathType Leaf)) { Stop-WithError "文件不存在：$File" 2 }
  $Text = Get-Content $File -Raw -Encoding UTF8
}
# PipelinePosition > 1 表示前面接了对象管道（哪怕是空的），不再去读 stdin。
elseif ((-not $Text) -and ($MyInvocation.PipelinePosition -le 1) -and [Console]::IsInputRedirected) {
  $Text = Read-RedirectedStdin
}
if (-not $Text) { Show-Usage; exit 2 }

# ---- key：参数 > 环境变量 > 用户配置目录 > 向上查找 .env ----
if (-not $Key) { $Key = $env:JIAODUI_API_KEY }
if (-not $Key) { $Key = Get-DotEnvKey "JIAODUI_API_KEY" }
if (-not $Key) {
  Stop-WithError '未找到 JIAODUI_API_KEY。请先免费注册拿 Key（https://jd.glowjames.top/register），再设置环境变量：$env:JIAODUI_API_KEY = "你的 Key"；或本次显式传入：.\jiaodui.ps1 -Key <key> "文本"' 2
}

if ($TextModel) { $Model = "jiaodui-text" }

$body = @{
  model    = $Model
  messages = @(@{ role = "user"; content = $Text })
  stream   = $false
} | ConvertTo-Json -Depth 5 -Compress

try {
  $resp = Invoke-RestMethod -Method Post -Uri $Url `
    -Headers @{ Authorization = "Bearer $Key" } -UserAgent "jiaodui.ps1/$ScriptVersion" `
    -ContentType "application/json; charset=utf-8" -Body $body -TimeoutSec 60
}
catch {
  $code = 0
  try { $code = [int]$_.Exception.Response.StatusCode.value__ } catch { }
  if ($code -eq 401) { Stop-WithError "Key 无效或已过期（HTTP 401）。请去个人中心重新生成：https://jd.glowjames.top/portal" 1 }
  if ($code -eq 403) { Stop-WithError "该账号需先完成邮箱验证后才能使用 Key（HTTP 403）。请登录个人中心查收验证邮件或重发验证：https://jd.glowjames.top/portal" 1 }
  if ($code -eq 429) { Stop-WithError "触发限流（每 Key 每 2 秒 1 次），请按 Retry-After 退避后重试（HTTP 429）。" 1 }
  Stop-WithError ("请求失败（HTTP {0}）：{1}" -f $code, $_.Exception.Message) 1
}

function Stop-InvalidResponse([string]$Reason) {
  [Console]::Error.WriteLine("jiaodui.ps1: 响应格式异常（${Reason}），校对未完成，不代表文本没有差错。")
  exit 1
}

# 新版本提示：只认 x.y.z，文案固定写在本脚本里，只写 stderr；任何异常都不影响校对结果。
function Show-UpdateNotice {
  try {
    $latest = $resp.client_update.latest
    if (($latest -is [string]) -and ($latest -cmatch '\A[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}\z') -and ([version]$latest -gt [version]$ScriptVersion)) {
      [Console]::Error.WriteLine("jiaodui.ps1: 有新版本 ${latest}（当前 ${ScriptVersion}）。更新方法见 https://jd.glowjames.top/install.md ；单独下载脚本的用户可重新下载。")
    }
  } catch { }
}

$content = $null
try { $content = $resp.choices[0].message.content } catch { }
if (($content -isnot [string]) -or (-not $content.Trim())) { Stop-InvalidResponse "缺少校对结果" }

# jiaodui-text 返回可读报告，原样输出；其他模型必须是结构化 JSON。
if ($Model -eq "jiaodui-text") {
  $content
  Show-UpdateNotice
  exit 0
}

$r = $null
try { $r = $content | ConvertFrom-Json } catch { Stop-InvalidResponse "校对结果不是有效 JSON" }
$valid = ($r -is [System.Management.Automation.PSCustomObject]) -and
  ($r.items -is [array]) -and
  (($r.total -is [int]) -or ($r.total -is [long])) -and
  ($r.total -eq $r.items.Count)
if (-not $valid) { Stop-InvalidResponse "total 或 items 缺失或不一致" }
foreach ($it in $r.items) {
  if (($it.wrong -isnot [string]) -or ($it.suggestion -isnot [string])) { Stop-InvalidResponse "建议条目不完整" }
}

if ($Json) {
  $r | ConvertTo-Json -Depth 10
  Show-UpdateNotice
  exit 0
}

if ($r.items.Count -eq 0) { "本次校对未发现差错。"; Show-UpdateNotice; exit 0 }

"发现 $($r.total) 条："
foreach ($it in $r.items) {
  "  $($it.wrong) → $($it.suggestion)"
}
if ($r.truncated -eq $true) {
  "命中条数过多，仅列出前 $($r.total) 条；请检查文本是否异常，或分段后再校对。"
}
Show-UpdateNotice

}
