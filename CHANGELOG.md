# 更新日志

版本号同时写在 `SKILL.md`（`metadata.version`）、`scripts/jiaodui.sh` 和 `scripts/jiaodui.ps1`。

## 1.1.0

- Key 改存到 `~/.config/jiaodui/.env`（Windows 为用户主目录下同样的相对路径），重装或覆盖 Skill 目录不再丢 Key。读取顺序：`--key` / `-Key` → `$JIAODUI_API_KEY` → 该文件 → 脚本目录向上查找 `.env`。
- **更新前**：Key 只在 Skill 目录 `.env` 里时，先按 <https://jd.glowjames.top/install.md> 迁移。
- CLI 带版本号；发现新版本时在校对结果之后向 stderr 提示，不自行更新。
- `SKILL.md` 增加新版本转告规则。
- 修复 Windows：缺 Key、文件不存在时 `jiaodui.ps1` 的退出码应为 2（此前为 1）；经 `jiaodui.cmd` 调用时不再多出“不是内部或外部命令”的报错。
- 修复 `jiaodui.ps1` 不接受 PowerShell 对象管道（`"文本" | .\jiaodui.ps1`、`Get-Content … |`）；重定向 stdin 的 UTF-8 内容在中文系统上不再读成乱码。
