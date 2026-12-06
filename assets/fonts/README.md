# 字体（候选，2026-11-16）

都是 SIL Open Font License 1.1 的开源字体，可以随游戏分发、可以做子集。这里的文件已经做过子集：
只保留 `subset_chars.txt` 里的字（第一章剧本和代码里用到的 885 个汉字 + GB2312 一级常用字 3755 个 + 标点 + ASCII），
每个 2–4 MB。剧本里以后出现子集外的生僻字，会自动退到 `cjk_system.tres`（玩家电脑的系统字体），显示不会变方框。
要补字：把字加进 `subset_chars.txt`，重新用 fontTools 子集（`pyftsubset 原字体 --text-file=subset_chars.txt --output-file=... --layout-features='*' --no-hinting --desubroutinize`）。原字体不进仓库。

| 代号 | 文件 | 字体 | 来源 / 许可 |
|---|---|---|---|
| A | LXGWWenKai-Regular.ttf | 霞鹜文楷 Regular | github.com/lxgw/LxgwWenKai v1.520，OFL 1.1 |
| B | LXGWWenKai-Light.ttf | 霞鹜文楷 Light | 同上 |
| C | NotoSerifCJKsc-Light.otf | 思源宋体 / Noto Serif CJK SC Light | github.com/notofonts/noto-cjk Serif2.003，OFL 1.1 |
| D | NotoSerifCJKsc-Regular.otf | 思源宋体 Regular | 同上 |
| E | SourceHanSansSC-Regular.otf | 思源黑体 Regular | github.com/adobe-fonts/source-han-sans 2.004R，OFL 1.1 |
| F | LXGWNeoXiHei.ttf | 霞鹜新晰黑 | github.com/lxgw/LxgwNeoXiHei v1.123，IPA Font License 1.0（允许分发，需随附许可文本）|
| G | SmileySans-Oblique.ttf | 得意黑 | github.com/atelier-anchor/smiley-sans v2.0.1，OFL 1.1 |

对照图：`docs/design/字体候选对照.png`。

## 现在的分配（`scripts/main.gd` 顶部 `FONT_*` 常量，改路径即可换）

按规划稿 7.3 的“四种声音”：
- 旁白（暖灰）→ C 思源宋体 Light（展签上的细宋体）
- 人说话（格雷汉、保安、修复师、清洁工、菜单、所有 UI）→ A 霞鹜文楷 Regular
- LAN → 先用 A，蓝色；粉笔颗粒和断口要做 shader，等正式字体一起做
- 展品开口（维纳斯、少年、骷髅、少女）→ 暂时和人一样；各自的刻字 / 题签 / 涂鸦等美术阶段再做

`cjk_system.tres` 仍留着，只作兜底（子集外的字）。
