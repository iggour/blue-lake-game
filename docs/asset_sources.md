# 素材来源登记

每个进入游戏的素材一行。发布时据此标注 AI 与工具的使用情况；招到美术合作者后，据此决定哪些素材优先替换。

| 文件 | 来源 | 处理工具 | 用户参与 | AI 参与 | 备注 |
|---|---|---|---|---|---|
| `assets/style_sample/s05_normal.png` | 用户自拍 `art/raw/museum2/IMG_1897.JPG`（墙、地面、天花） | `tools/art/s05_style_sample.py`（OpenCV/Pillow：透视校正、去除两件展出作品、冷调降光、颗粒） | 取景拍摄；冷暖方案 B；选用 S05 墙面 | Claude 编写处理脚本与参数 | 原图中的两件艺术作品已移除，不进入游戏 |
| 同上，画中《窗》 | 程序绘制（尖拱形状参考 `art/raw/窗/IMG_1871.JPG`，未复制其玻璃图案或纹章） | 同一脚本（Kuwahara 油画化、笔触纹理） | 选定“哥特尖拱在冷白深处发暖光”的方向 | Claude 程序生成，非图像生成模型 | 占位品质，可由用户在 iPad 重绘替换 |
| `assets/style_sample/s05_normal_handle.png`, `s05_normal_open.png` | 程序绘制 | 同上 | — | Claude 程序生成 | 把手、打开状态 |
| `assets/style_sample/s05_bluelake*.png` | 由 IMG_1897 边缘提取 + 程序绘制粉笔线 + 代码文字 | 同上（Canny 边缘、粉笔颗粒） | 蓝湖层“蓝屏 + 白色粉笔/代码”的方向来自用户的海报构想 | Claude 程序生成；墙上代码文本由 Claude 撰写，台词取自游戏现有对白 | 关键物件建议之后由用户手绘粉笔线 |
| `assets/fonts/cjk_system.tres` | 不含字体文件：Godot SystemFont，按名字调用玩家电脑上的系统中文字体（苹方、冬青黑、微软雅黑、Noto/思源等） | — | 用户要求先解决缺字 | Claude 写的资源文件 | 临时；正式字体设计后替换。若改为随游戏分发的开源字体，需登记字体文件与许可（SIL OFL） |
| `assets/sfx/*.wav`（148 个文件） | 全部程序合成（噪声 + 正弦波，`tools/gen_sfx.py`），没有任何录音或第三方音效 | numpy，`tools/gen_sfx.py` | 清单与思路来自规划稿第 5 节（用户 11-11 定的“先挂基础动作、自己录、材质分开”） | Claude 编写合成脚本与每条声音的参数 | 占位品质。要替换：录一条同名文件覆盖即可，`scripts/sfx.gd` 的 `MANIFEST` 不用改（变体数变了才改） |
| `assets/fonts/candidates/LXGWWenKai-Regular.ttf`、`-Light.ttf` | 霞鹜文楷 v1.520（github.com/lxgw/LxgwWenKai），SIL OFL 1.1 | fontTools `pyftsubset`，子集到 `assets/fonts/subset_chars.txt` | 用户要求换字体 | Claude 选候选、做子集 | 随游戏分发需附 OFL 许可文本；现为“人说话”与 LAN 的字体 |
| `assets/fonts/candidates/NotoSerifCJKsc-Light.otf`、`-Regular.otf` | Noto Serif CJK（= 思源宋体）Serif2.003（github.com/notofonts/noto-cjk），SIL OFL 1.1 | 同上 | 同上 | 同上 | 现为旁白字体 |
| `assets/fonts/candidates/SourceHanSansSC-Regular.otf` | 思源黑体 2.004R（github.com/adobe-fonts/source-han-sans），SIL OFL 1.1 | 同上 | 同上 | 同上 | 候选 |
| `assets/fonts/candidates/LXGWNeoXiHei.ttf` | 霞鹜新晰黑 v1.123（github.com/lxgw/LxgwNeoXiHei），IPA Font License 1.0 | 同上 | 同上 | 同上 | 候选；分发需附 IPA 许可文本 |
| `assets/fonts/candidates/SmileySans-Oblique.ttf` | 得意黑 v2.0.1（github.com/atelier-anchor/smiley-sans），SIL OFL 1.1 | 同上 | 同上 | 同上 | 候选（标签 / 视力表类的字，不适合正文） |
| `assets/style_sample/` 下 19 张：`s01_game_room/door/sign/photo`、`s02_game_room/door_wood/door_rust`、`s04_game_room_cone/room_rod/curtain/apple_*`（4 张）、`s05_game_room/mural/plinth/bucket/bucket_over` | **图像生成模型** Google Gemini（Nano Banana，免费版，2026-12-03），原图在 `art/ai_gen/ch1/` | Claude 写的抠图 / 裁切 / 缩放脚本（Pillow + SciPy），按原文件名和原尺寸替换；被替换的旧图在 `art/ai_gen/ch1/_replaced_originals/` | 用户定风格（稚拙厚涂油画 / 童画）、逐张审过 | 提示词 Claude 写；画面由 Gemini 生成 | 发布时须标注 AI 生成。没换：`clocks`、`eye`（代码在上面画会动的钟 / 眼）、`twins_box`（代码在盒里另画苹果）、`bench`（实为修复台，生成的是长椅）、`map*`（用户 MRI）、`visitor`（人物） |
| `assets/hyper_photo/*.jpg`（brass、eyeball、sponge、spider、aperture、marble、fluor） | **图像生成模型**：前 5 张 Gemini（2026-12-03），marble、fluor 为 ChatGPT 图像生成（免费版，2026-12-04）；原图在 `art/ai_gen/ch1/hyper/` | `tools/art/vhs_filter.py`（老式录像带滤镜，Claude 编写） | 用户审图、要求加滤镜 | 提示词 Claude 写；画面由模型生成 | 超写实插帧。`hand`、`eyelid` 两张生成不合格，仍用代码画的占位。aperture 原图镜头圈上有相机品牌字样，已裁掉 |
| `assets/characters/*/`（10 个纸偶，152 个部件 PNG + `rig.json`） | **图像生成模型** Google Gemini（Nano Banana，免费版，2026-12-04），原图在 `art/ai_gen/characters/` | `tools/art/puppet/`（Claude 编写：抠底、按关节拆件、去白边、触手追骨架线），缩到原图 50% | 用户看过 8 张原图、定稿 | 提示词与关节坐标 Claude 写；画面由 Gemini 生成 | 发布时须标注 AI 生成。重新拆件：改 `rigs.py` 后跑 `cut.py`（会覆盖 `assets/characters/`） |
