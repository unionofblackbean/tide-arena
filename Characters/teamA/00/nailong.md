# 00 号奶龙模型（历史资料）

> 本文件记录上一版奶龙模型（`build_nailong.py` 已移除）。00 号现行模型为原创海港幼龙「潮团」，见 `Characters/teamA/00/chaotuan.md` 与 `Characters/teamA/00/build_chaotuan.py`；游戏与图鉴已全部替换为潮团，设计署名仍为奶龙。

奶龙形象参考第七印象的基础 3D 三视图。按照正面、侧面和背面的比例重建圆头、浅色腹部、短爪、三枚背棘和上翘尾巴。复用潮汐乱斗的冷蓝描边和分层光照。在游戏镜头下略放大眼睛和瞳孔高光。手持道具依据项目里的奶拳、奶蛋和完美格挡绘制。

参考出处 [奶龙形象与三视图](https://www.yiyebang.com/index/demand_detail/id/47680.html)。网格、底色贴图和道具均由本项目的 Blender 脚本重新制作。

- 以站姿脚底为原点，Blender 为 +Z 向上、−Y 朝前，模型高度为 76 游戏单位。GLB 为 +Y 向上、+Z 朝前。
- `Head`、`Body`、`ArmL`、`ArmR`、`LegL`、`LegR` 由游戏运行时分件驱动。`Weapon` 是右拳套，`WeaponL` 是左拳套，`WeaponSkill` 是右手奶蛋。待机与行走为双手空手，普攻显右拳套，E 显奶蛋，Q 显双拳套。
- GLB 共 12,520 个三角面，使用一张嵌入的 1024 × 1024 sRGB 底色贴图。Blender 回读验证了九个分件、脚底高度、三角面数及贴图。

在仓库根目录用 Blender 4.5 重建模型、可编辑工程、贴图和预览。

```powershell
& $env:BLENDER_BIN --background --python-exit-code 1 --python Characters/teamA/00/build_nailong.py -- Build/Nailong
```
