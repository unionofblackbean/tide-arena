# 潮汐乱斗更新流程

用户已要求每次完成本项目更新后提交到组织公开仓库 unionofblackbean/tide-arena 并上传 GitHub Release。除非用户另有指示，每次完成一轮实际修改时执行以下流程。

1. 检查 git status 和远端 main。只暂存本次相关内容，排除签名密钥、本机配置、原始个人资料、日志和未完成的并行改动。当前项目用 Arena 作为游戏工程根目录。
2. 完成对应功能验证。角色改动需要实际渲染并读取对比图，同步 Arena/actors 中的模型和 Characters/review 中的成品图。确认 git diff --cached --check 通过。
3. 在 main 上用明确的中文说明提交。运行 pwsh -File ./release.ps1。脚本从 HEAD 的干净快照测试和导出，推送 main 与版本标签，并将 Windows、Android、图鉴、服务端包和校验文件上传为公开 Release。默认递增补丁版本，必要时用 -Version vX.Y.Z 指定版本。
4. 核实仓库和 Release 地址、版本及附件，向用户提供链接。若发布中断，使用相同版本重试，勿强推、改写已发布标签或泄露凭据。

服务端（Server/）随每个版本一起进仓库和 Release 包，但真实域名只写在本机的 Server/deploy.env（已被 .gitignore 排除），代码、配置模板、文档与打包产物里一律使用 __DOMAIN__ 或 example.com 占位。提交前用 git grep 与 Release 正文各查一遍域名。

本机可用 git config --local godot.bin 设置编辑器路径，用 git config --local godot.profile 设置包含 Godot 目录的独立配置根路径。可改用 GODOT_BIN 和 GODOT_PROFILE 环境变量。签名应沿用前一版配置。
