# MJ 纵向滚动场景提示词 v2

此前提示词用于独立环境概念图，容易生成四周围合的中心空地；本版用于连续向下滚动的背景切片。

## 共同要求

- 世界环境沿画面纵轴延续，上下都没有场景终点。
- 景物主要从左右画外伸入，纵向错落，不沿四条边围一圈；上下边也不排出封口的一行树或建筑。
- 可穿过画面的低对比空域上下贯通，但不画出实体道路、桥梁或两条平行整齐的侧墙。
- 固定相机、光照与物体尺度，没有地平线、远处汇聚点或上下尺度渐变。
- 上下端使用相近的底色、物体密度和光照，降低拼接难度。提示词不能保证真正像素无缝，需实际堆叠检查并处理接缝。
- 不把 tile 参数当作纵向构图修复工具；先解决纵向连续性，再解决边缘对接。

## 1. 修仙门派

Continuous vertical-scrolling background slice for a top-down aerial action game, a cropped section of an endless Chinese immortal mountain environment continuing beyond the top and bottom edges. Fixed steep overhead orthographic camera, uniform object scale and lighting throughout. Scattered jade-green roof fragments, ivory floating rock spires and ancient pines enter from the left and right sides at staggered heights, loosely and asymmetrically distributed, leaving calm low-contrast blue-gray aerial space running continuously from top to bottom. Similar scenery density and background color near the top and bottom, no terminal landmark. Stylized 3D Chinese folklore animation, broad sculpted forms, soft beveled edges, matte materials, dusty teal, warm cream and antique gold. Avoid enclosed clearing, circular arrangement, border frame, arena, vanishing point, horizon, road, bridge, characters, projectiles, UI and text. Do not place a row of scenery across the top or bottom.

## 2. 生命禁区

Continuous vertical-scrolling background slice for a top-down aerial action game, a cropped section of an endless Chinese fantasy forbidden wilderness extending beyond both top and bottom. Fixed steep overhead orthographic camera, constant scale and diffuse lighting. A few petrified root fragments, bone-white stone arches and dark jade rocks enter from the left and right at irregular staggered heights, separated by desaturated sage-gray atmospheric depth. Quiet low-contrast aerial space remains continuous from top to bottom, with similar density and colors at both ends. Giant simplified sculpted shapes, softly beveled edges, matte surfaces, weathered ivory, dusty olive and charcoal, sparse muted amber accents. No closed clearing, circular composition, framing border, arena, horizontal row blocking either end, vanishing point, horizon, road, bridge, characters, projectiles, UI or text.

## 3. 鬼宅

Continuous vertical-scrolling background slice for a top-down aerial action game, a cropped section of an endless haunted Chinese rooftop district seen far below the flying player. Fixed steep overhead orthographic camera, constant architecture scale and night lighting. Scattered crooked roof corners, paper-window fragments and occasional faded lanterns enter from the left and right sides at irregular vertical intervals. Rooftops do not connect into walls or form a closed courtyard. Muted indigo-gray air extends uninterrupted through the top and bottom, with similar scenery density and background colors at both ends. Stylized sculpted 3D Chinese folklore animation, soft beveled forms, matte painted materials, charcoal, dusty blue-violet and restrained amber window light. No circular arrangement, closed courtyard, arena, decorative frame, top or bottom scenery barrier, horizon, road, bridge, characters, projectiles, UI or text.

## 4. 地狱

Continuous vertical-scrolling background slice for a top-down aerial action game, a cropped section of an endless Chinese underworld abyss continuing beyond both vertical ends. Fixed steep overhead orthographic camera, consistent scale and light. Sparse basalt pillar fragments, broken bronze architecture and suspended chain segments appear far below, entering asymmetrically from the left and right at staggered heights. Small muted lava patches remain near lateral edges. Low-contrast charcoal-purple air continues from top to bottom, with matching overall color and scenery density near both ends. Broad sculpted masses, soft beveled edges, matte surfaces, restrained bronze and orange accents. No central river, closed pit rim, circular arena, perimeter border, top or bottom wall, vanishing point, horizon, road, bridge, characters, projectiles, UI or text.

## 5. 竹海：针对当前参考图的修正版

Continuous vertical-scrolling background slice for a top-down aerial action game, a cropped section of an endless Chinese fantasy bamboo sea continuing beyond the top and bottom edges. Fixed steep overhead orthographic camera, uniform canopy scale and soft lighting across the whole image. Rounded jade and sage-green bamboo crowns and a few ivory limestone spires enter mainly from the left and right sides at irregular staggered heights, with asymmetric gaps. Calm blue-green aerial haze runs continuously from top to bottom, with similar scenery density and base color near both ends. Broad sculpted canopy masses, softly beveled shapes, matte painted surfaces, warm cream accents, stylized 3D Chinese folklore animation. No enclosed clearing, circular grove, ring of trees, border frame, arena, central pond, horizontal row of trees across the top or bottom, horizon, vanishing point, road, bridge, shrine focal point, characters, projectiles, UI or text.

## 6. 仙宫遗迹

Continuous vertical-scrolling background slice for a top-down aerial action game, a cropped section of endless celestial ruins extending beyond both top and bottom edges. Fixed steep overhead orthographic camera, uniform scale and afternoon lighting. Sparse broken ivory columns, jade roof fragments and bronze celestial instrument pieces float far below, entering from left and right at irregular staggered heights. Broad low-contrast blue-gray aerial space remains continuous through both vertical edges, with similar colors and scenery density at both ends. Stylized sculpted 3D Chinese fantasy animation, soft beveled edges, matte stone and metal, dusty turquoise, tea-stained ivory and antique gold. No central landmark, circular arrangement, enclosed courtyard, perimeter frame, top or bottom scenery barrier, horizon, vanishing point, glowing portal, road, bridge, characters, projectiles, UI or text.

## 检查与使用

把同一张图沿纵向排成三张，检查：接缝处底色与景物能否衔接，整体是否反复出现一个大空洞，镜头滚动时是否有明显的尺寸或光照跳变。图的上下看似相似，不等于已经无缝。

更灵活的资产方案：低对比雾底循环；树冠、石峰、屋顶等作为独立贴图沿纵向错落排列；较近云层少量视差滚动。这样不必依赖一张复杂图同时满足构图、无缝和低重复感。仍需在实际战斗镜头验证遮挡与对比度。
