# 00 号奶龙模型（现行）

00 号是《潮汐乱斗》的反击斗士「奶龙」，设计署名沿用「奶龙」。v0.1.4 起按原奶龙的辨识特征重做：保留名字与设计署名，造型为暖黄色圆头、绿色大眼、小弯嘴、浅奶油色分层肚皮、短腿和小尾巴；去掉容易看成小熊的两侧圆耳与头顶圆珠。v0.1.5 进一步把手和身体拆开：手臂从肩根向外弧形伸出，肘腕外移到圆身体两侧，手掌独立成团并与身体保留清楚空隙；2D 选人卡同步换成同画风的扁平透明立绘。技能仍是奶拳（普攻）、奶蛋（E）和完美格挡（Q）。

模型、贴图、分件与头像全部由本项目脚本生成，不使用现成模型或外部贴图：

- 建模脚本：`Characters/teamA/00/build_nailong.py`（Blender 4.5 无界面可重建）。
- 模型分件沿用 `Head`、`Body`、`ArmL`、`ArmR`、`LegL`、`LegR`、`Weapon`、`WeaponL`、`WeaponSkill`，由 `Arena/actors/puppets.gd` 驱动。待机与行走双手空着；普攻显右奶拳 `Weapon`，E 显右手奶蛋 `WeaponSkill`，Q 显双拳套 `Weapon` 与 `WeaponL`，结束后收回。
- `00.glb` 共 14,856 个三角面（9 个网格件：Head 1320、Body 1432、ArmL/ArmR 各 1648、LegL/LegR 各 992、Weapon/WeaponL 各 2908、WeaponSkill 1008），内嵌 1024 × 1024 sRGB 底色贴图；Godot 导入时抽出 `Arena/actors/00_Nailong_BaseColor.png` 及 `.import`，运行时走 `PAINT` 着色器的贴图分支。成品图与对比图在 `Characters/review/00_sheet.png`、`00_45.png`、`00_front.png`、`00_diff.png`、`props/nailong_states.png`。
- 选人卡与顶栏头像是与 17–20 号同画风的扁平透明立绘（粗黑描边、平涂、暖黄圆头绿眼）：`Characters/teamA/00/Nailong_Portrait.png`，游戏内用 `Arena/art/nailong.png`，图鉴 00 号左栏按既有规则保留历史原画。
- 三处 GLB 必须保持同一哈希：构建产物 `Build/NailongV2/00.glb`、游戏 `Arena/actors/00.glb`、图鉴 `Characters/export/00.glb`（当前 SHA-256 均为 `3a589e6964091c831d3493f417d7790f180cce5ee20c145af891f895d165acaa`，451,960 字节）。

重建并在游戏与图鉴中同步：

```powershell
& $env:BLENDER_BIN --background --python-exit-code 1 --python Characters/teamA/00/build_nailong.py -- Build/NailongV2
Copy-Item Build/NailongV2/00.glb Arena/actors/00.glb -Force
Copy-Item Build/NailongV2/00.glb Characters/export/00.glb -Force
& $env:GODOT_BIN --headless --path Arena --import
```

历史资料：原「潮团」备用造型与 `build_chaotuan.py` 仍保留在本目录，见 `chaotuan.md`。