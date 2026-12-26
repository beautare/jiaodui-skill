# CLI 使用参考

所有脚本路径以实际 Skill 根目录为基准，不假设当前工作目录。

## 快速使用（CLI 脚本，无需安装 Python 包）

三系统脚本位于 `scripts/`（macOS / Linux 版依赖 `curl` + `python3`，仅用于组装/解析 JSON；Windows 版为纯 PowerShell）：

```bash
# macOS / Linux
bash scripts/jiaodui.sh "他慢慢的走了。"

# Windows PowerShell
scripts/jiaodui.ps1 "他慢慢的走了。"

# Windows cmd（包装入口，转发给 jiaodui.ps1）
scripts/jiaodui.cmd "他慢慢的走了。"
```

macOS / Linux 推荐显式使用 `bash`，无需脚本具有执行权限。以上相对路径示例在 Skill 根目录运行；从其他目录调用时使用实际安装位置的绝对路径，并给路径加引号。

部分下载或解压安装方式可能丢失脚本的执行权限。若直接运行 `scripts/jiaodui.sh` 报 `Permission denied`（退出码 126），此时 API 请求尚未发出；改用 `bash scripts/jiaodui.sh "他慢慢的走了。"`。也可对该脚本执行 `chmod u+x scripts/jiaodui.sh` 后直接运行，无需 `sudo` 或扩大其他文件的权限。

常用参数：

```bash
# macOS / Linux（jiaodui.sh）
jiaodui.sh -f draft.md              # 校对文件
jiaodui.sh -f draft.md --json       # 原始 JSON 输出
jiaodui.sh --text-model "文本"       # 用 jiaodui-text 返回可读报告
echo "文本" | jiaodui.sh            # stdin 管道
jiaodui.sh --key <key>              # 显式指定 Key
jiaodui.sh --url <url>              # 覆盖 API 端点

# Windows PowerShell（jiaodui.ps1，参数同义）
jiaodui.ps1 -File draft.md          # 校对文件
jiaodui.ps1 -File draft.md -Json    # 原始 JSON 输出
jiaodui.ps1 -TextModel "文本"        # 用 jiaodui-text 返回可读报告
"文本" | jiaodui.ps1                # PowerShell 对象管道
Get-Content draft.md -Encoding UTF8 | jiaodui.ps1   # 多行按换行拼回
jiaodui.ps1 -Key <key>              # 显式指定 Key
jiaodui.ps1 -Url <url>              # 覆盖 API 端点
```

输出示例：

```
发现 1 条：
  慢慢的走 → 慢慢地走
```

无差错时输出 `本次校对未发现差错。`。

Windows 输入编码：`-File` 按 UTF-8 读取；重定向 stdin（`< draft.md`、`echo … | jiaodui.cmd`）按 BOM / UTF-8 识别，不是合法 UTF-8 时按控制台代码页读取。Windows PowerShell 5.1 把中文管道给 `jiaodui.cmd` 或 `powershell.exe` 这类外部程序前会先按 `$OutputEncoding`（默认 ASCII）编码，中文会变成问号；请直接管道给 `jiaodui.ps1` 或用 `-File`。需要按 offset 回写文件时用 `-File`（对象管道会把换行统一成 LF）。

Key 读取顺序：`--key`（sh）/ `-Key`（ps1）参数 → `$JIAODUI_API_KEY` 环境变量 → `~/.config/jiaodui/.env`（Windows 为 `%USERPROFILE%\.config\jiaodui\.env`）→ 脚本目录向上查找 `.env`（兼容旧用法）。
没有 Key 请先免费注册：https://jd.glowjames.top/register（注册即得一个免费 Key）。



## 新版本提示

脚本版本落后时，校对结果照常写到 stdout，之后向 stderr 写一行提示（当前版本、新版本、更新说明地址）。提示不代表校对失败，脚本不会自行下载或更新。更新步骤见 https://jd.glowjames.top/install.md ；单独下载脚本的用户可重新下载。

## 调试

仅在排查响应问题时使用 `scripts/beautare_client.py`，支持 `--text` 和 `--stream`。不要开启会打印凭据或请求头的调试输出。
