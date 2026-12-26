@echo off
rem jiaodui.cmd - proofreading CLI wrapper for Windows cmd.
rem Forwards all arguments to jiaodui.ps1; see the header of that file for usage.
rem Keep this file ASCII-only with CRLF line endings, or cmd.exe misparses it.
rem Key order: -Key, %%JIAODUI_API_KEY%%, %%USERPROFILE%%\.config\jiaodui\.env, then .env searched upward.
rem Free API key: https://jd.glowjames.top/register
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0jiaodui.ps1" %*
