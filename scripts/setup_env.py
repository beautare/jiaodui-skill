import argparse
import getpass
import os
import platform
import sys
import tempfile

def main():
    parser = argparse.ArgumentParser(description="Save JIAODUI_API_KEY to ~/.config/jiaodui/.env")
    parser.add_argument("--key", help="The API key to set")
    args = parser.parse_args()

    key = (args.key or "").strip()
    if not key:
        try:
            key = getpass.getpass("Enter your JIAODUI_API_KEY (hidden): ").strip()
        except (KeyboardInterrupt, EOFError):
            print("\nCancelled.")
            sys.exit(1)

    if not key:
        print("Error: Key cannot be empty.", file=sys.stderr)
        sys.exit(1)

    try:
        # 写到 Skill 目录之外：重新安装或覆盖 Skill 目录时 Key 不会丢。
        config_dir = os.path.join(os.path.expanduser("~"), ".config", "jiaodui")
        os.makedirs(config_dir, mode=0o700, exist_ok=True)
        os.chmod(config_dir, 0o700)
        # 用户若把 .env 做成软链接，写到链接目标而不是替换链接本身。
        env_path = os.path.realpath(os.path.join(config_dir, ".env"))

        lines = []
        if os.path.exists(env_path):
            try:
                with open(env_path, "r", encoding="utf-8-sig") as f:
                    lines = f.readlines()
            except UnicodeDecodeError:
                try:
                    with open(env_path, "r", encoding="utf-16") as f:
                        lines = f.readlines()
                except UnicodeDecodeError:
                    with open(env_path, "r", encoding="utf-8", errors="replace") as f:
                        lines = f.readlines()
        
        # 去掉所有旧条目后追加，避免重复行让不同脚本读到不同的 Key。
        lines = [line for line in lines if not line.strip().startswith("JIAODUI_API_KEY=")]
        if lines and not lines[-1].endswith("\n"):
            lines[-1] += "\n"
        lines.append(f"JIAODUI_API_KEY={key}\n")

        # mkstemp 以 0600 创建；写完再原子替换，避免出现权限宽松或半截的文件。
        fd, tmp_path = tempfile.mkstemp(dir=os.path.dirname(env_path), prefix=".env.")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.writelines(lines)
            os.replace(tmp_path, env_path)
        finally:
            if os.path.exists(tmp_path):
                os.unlink(tmp_path)
        print(f"Successfully updated key in: {env_path}")
    except Exception as e:
        print(f"Warning: Failed to update .env file: {e}", file=sys.stderr)
        sys.exit(1)

    # 2. 打印持久化指引（不自动改 shell profile，由用户手动执行）。
    print("校对脚本会自动读取该文件，无需另设环境变量。")
    print("本地 MCP 只读环境变量，仅在使用它时按下面的说明设置。")
    system = platform.system()
    if system == "Windows":
        print("如需当前 PowerShell 会话生效，请手动执行：")
        print('  $env:JIAODUI_API_KEY = "<your_api_key>"')
        print("如需永久生效，请手动设置用户环境变量 JIAODUI_API_KEY（设置 → 系统 → 高级系统设置 → 环境变量）。")
    elif system in ["Linux", "Darwin"]:
        shell = os.environ.get("SHELL", "")
        profile = ".bashrc"
        if "zsh" in shell:
            profile = ".zshrc"
        profile_path = os.path.expanduser(f"~/{profile}")
        print('如需当前 shell 生效：export JIAODUI_API_KEY="<your_api_key>"')
        print(f"如需永久生效，请把上一行手动追加到 {profile_path} 后 source。")
    else:
        print(f"Unsupported OS: {system}. Please configure JIAODUI_API_KEY manually.", file=sys.stderr)

if __name__ == "__main__":
    main()
