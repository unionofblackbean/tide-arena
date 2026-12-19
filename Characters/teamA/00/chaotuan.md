# 00 号潮团模型（历史备用方案）

> v0.1.4 起 00 号游戏内、图鉴与选人卡恢复为重建的「奶龙」（见 `nailong.md` 与 `build_nailong.py`），设计署名仍为「奶龙」。本文件与 `build_chaotuan.py` 作为本轮保留的可重建备用造型资料继续维护，`Arena` 与图鉴当前不加载此 GLB。该建模脚本位于被 `.gitignore` 忽略的路径，提交时仅显式强制暂存本脚本及对应说明文件。

潮团是《潮汐乱斗》00 号曾用的原创海港幼龙备用形象，角色定位「反击斗士」的技能与数值不变。造型为青绿色鳞皮、奶油色腹甲、珊瑚色鳃鳍与背棘、红色腰带与金扣、短爪和粗尾，右手配拳套 `Weapon`、左手配拳套 `WeaponL`、奶蛋 `WeaponSkill`。

模型完全由本项目的 Blender 脚本生成：顶点网格、分件、1024 × 1024 sRGB 底色贴图 `Chaotuan_BaseColor.png` 与预览图都写在 `build_chaotuan.py` 里，不使用外部模型、贴图或扫图数据。旧奶龙初版资料（`nailong.md` 与 `Characters/ref/00.png` 旧原画参考）仅作历史对照；现行奶龙重建见对应文档。

- 以站姿脚底为原点，Blender 为 +Z 向上、−Y 朝前，模型高度 79 游戏单位。GLB 为 +Y 向上、+Z 朝前。
- 分件节点：`Head`、`Body`、`ArmL`、`ArmR`、`LegL`、`LegR`、`Weapon`、`WeaponL`、`WeaponSkill`，共 9 件。空手时的指爪属于手臂网格；`Weapon` 是右拳套（普攻与 Q），`WeaponL` 是左拳套（仅 Q），`WeaponSkill` 是奶蛋（仅 E，跟右手）。
- 肩部运动轴约 `Vector3(±16, 35, 0)`；`Arena/actors/puppets.gd` 按 `h==0` 使用该肩轴，其余角色沿用旧肩位。
- 共 22,996 个三角面，内嵌一张 1024 × 1024 底色贴图。Blender 回读验证了九个分件、脚底高度、三角面数与贴图；`validation.json` 记录同样数据。
- 运行时 Godot 从 GLB 抽取贴图为 `Arena/actors/00_Chaotuan_BaseColor.png`（与其 `.import` 一并入库）。`PAINT` 着色器以 `source.albedo_texture` 乘到底色并纳入材质缓存键，继续走原有描边、显形、受击闪白与无贴图角色渲染路径。
- 成品同步记录（当前为历史备用造型，不覆盖现行奶龙资产）：`Build/Chaotuan/00.glb`（构建输出）、`Characters/export/00.glb`（离线图鉴备用）、`Arena/art/chaotuan.png`（294 × 373 透明立绘备用）。

在仓库根目录用 Blender 4.5 重建模型、可编辑工程、独立贴图与校验文件：

```powershell
& $env:BLENDER_BIN --background --python-exit-code 1 --python Characters/teamA/00/build_chaotuan.py -- Build/Chaotuan
```

输出目录 `Build/Chaotuan/` 包含 `00.glb`、`Chaotuan.blend`、`Chaotuan_BaseColor.png`、`validation.json` 与 `build.log`。更新游戏与图鉴时把同一份 `00.glb` 拷到 `Arena/actors/00.glb` 与 `Characters/export/00.glb`，再运行 `Godot --headless --path Arena --import` 重新抽取贴图。