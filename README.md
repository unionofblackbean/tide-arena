# 潮汐乱斗 · Tide Arena

Godot 4.7.2 制作的 3v3 联机对战小游戏。22 名可选角色，单局 180 秒，击杀总数高的队伍获胜。支持单人试玩、机器人补位和多人联机。

[下载最新版](https://github.com/unionofblackbean/tide-arena/releases/latest) · [角色、设计者与技能](角色与数值.md) · [动作一览](Characters/review/states.png)

![暮潮港对局](Characters/review/battle_07.png)

## 开始游戏

- Windows x64 下载 `TideArena.exe`，直接启动。
- Android ARM64 下载 `TideArena.apk`。当前为调试签名测试版，包名为 `org.tidearena.characters0016`，可与早期原型并存。
- 离线角色图鉴下载 `TideArena-Models.zip`。完整解压后打开 `gallery.html`，可切换五视图、普攻和轮廓差异，查看 21 名角色并取用 GLB。

选择快速试玩即可与机器人对战。多人联机时，全员使用同一版游戏，在主菜单的「联机服务器」填写同一个大厅地址。地址只保存在本机。主菜单点「创建房间」会进入房间并显示 6 位房间码，其他玩家点「加入房间」输入房间码进入。玩家可调整红蓝席位，由房主决定是否开启 AI 补位。房主点「开始对战」后全员统一选角，锁定后开局。

| 操作 | 电脑 | 手机 |
|---|---|---|
| 移动 | WASD | 左侧摇杆 |
| 瞄准和普攻 | 鼠标指向并按左键 | 右侧普攻键 |
| 技能 | E、Q | 右侧技能键 |

## 工程

用 Godot 4.7.2 标准版导入 [Arena/project.godot](Arena/project.godot)，按 F5 运行。游戏使用 Compatibility 渲染器。构建需安装相同版本的导出模板。Android 还需在编辑器中设置 JDK 17、Android SDK 和本地调试签名。

```sh
godot --headless --path Arena --import
godot --headless --path Arena --script checks.gd
godot --headless --path Arena --script ../QA/duo_checks.gd
```

[角色网格](Arena/actors) 配合 [游戏着色器与分件动作](Arena/actors/puppets.gd) 实现描边、光照和战斗姿势。奶龙和 17–20 号以选人卡为基准重建，见[五人对照图](Characters/review/cards.png)及 [Blender 构建脚本](Characters/teamE/cards/build.py)。其余模型的构建脚本位于 Characters/teamA 至 teamD。角色侧背面根据正面图推定。

![重制角色](Characters/review/roster.png)

## 发布

维护者使用 PowerShell 7、Git、GitHub CLI 和本地 Godot 导出环境。按 [项目更新流程](AGENTS.md) 从已提交的源码构建、测试和发布。二进制包、个人路径、签名材料与临时工程不进入版本库。
