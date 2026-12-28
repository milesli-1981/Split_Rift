# 角色 3D 资产参考图提示词 v1

用途：先生成一致的角色参考图，再交给 Tripo 做带贴图模型。当前优先级为剑修、女鬼、符师。御兽师、炼器师、琴修仍是候选；阵师已取消，体修暂缓。本文不改动游戏角色配置。

## 共同制作规则

游戏美术方向为明亮、圆润的动画 3D，修仙题材，角色始终在空中作战。**建模参考图使用站直的 A-pose，飞行动作用后续绑定和动画完成。**人物本体与飞行载体、武器、伞、符笔分别建模，避免自动绑定时粘成一团。概念图中的场景、弹幕、发光与云雾不能进入人物本体参考图。

Tripo 的角色工作流建议清楚无遮挡的 T-pose，绑定文档接受 T-pose 或 A-pose；多视图要求同一姿势、比例、光照和设计。先做一张正面主图，定稿后以它为身份参考，生成正面、侧面、背面三张相同 A-pose 的单人图；不要把不同候选造型混成一组。见文末来源。

### 共同基础提示词（英文，可直接复制）

```text
Original playable character asset for a mobile top-down xianxia flying shooter, premium stylized 3D animation game aesthetic. Rounded sculpted forms, bold readable silhouette, broad clean color blocks, matte hand-painted materials, simplified costume folds, minimal fine patterns. Full body, centered, upright symmetrical A-pose with both arms gently away from torso, hands and all fingers visible and separated, legs separated, unobstructed front view, neutral expression. Same consistent character identity for a front/side/back turnaround. Soft even studio lighting, plain neutral light gray background, no floor shadow, no environment. Designed to remain readable at small mobile-game size. Separate character body only: no weapon, mount, cloud, umbrella, floating accessory, spell effect or projectile attached to the body.
```

### 共同排除词

```text
No action pose, no flying pose in the modeling sheet, no dramatic perspective, no three-quarter camera, no cropped feet, no hidden hands, no crossed arms, no joined sleeves and torso, no long cloth covering legs or fingers, no extra limbs, no elaborate filigree, no realistic skin pores, no photoreal cloth texture, no dense jewelry, no glow, no smoke, no particle effects, no text, no logo, no scene background.
```

### 多视图续图提示词

先固定主图，再分别生成侧面与背面，不重新设计人物。

```text
Use the supplied approved front-view character as the exact identity and design reference. Produce the SAME character in a strict orthographic [LEFT SIDE / BACK] view, same upright A-pose, same scale and body proportions, same costume, hair, colors, ornaments and lighting. Full body centered on the same neutral light gray background. Do not invent new accessories or alter the outfit. Keep hands, elbows, legs and silhouette visible. This is one view in a consistent game-character modeling turnaround, not a new illustration.
```

## 优先角色

将以下角色段落接在共同基础提示词之后，再附共同排除词。前后侧图沿用对应主图。

### 1. 剑修（已在 Demo 中有原型）

```text
Young adult sword cultivator, calm and precise. White robe with large clean turquoise panels and a small deep-navy waist section; compact sleeves that leave wrists and hands visible; long black hair tied in a high practical knot, one short flowing ribbon. Slim athletic proportions with slightly enlarged hands and shoulders for readable animation. A simple cyan sword motif on the back of the robe, no elaborate embroidery. Main silhouette: narrow upright head-and-hair shape, two distinct white sleeves, turquoise lower-robe points. The flying sword is a separate asset and must not appear in this character image.
```

单独飞剑资产图：

```text
Single original flying sword game prop, full object centered, clean side profile and top view variants. Long broad turquoise blade with a simple gold guard and dark navy grip, stylized rounded 3D animation materials, bold silhouette readable beneath a small flying character. Plain gray studio background, no wielder, no glow trail, no platform, no text.
```

### 2. 女鬼（已在 Demo 中有原型）

```text
Original female ghost cultivator, elegant and unsettling but approachable in a stylized mobile game. Main costume in deep charcoal and vermilion red, pale face, long black hair gathered so the face and shoulders remain visible from above. Short layered trailing cloth panels with clear gaps between arms, torso and legs; compact cuffs so the hand holding an umbrella can be animated. Silhouette: pointed dark hair crown, broad red shoulder-to-sleeve shape, two distinct tapering crimson cloth tails. Restrained turquoise spectral accent on one small ornament only. The paper parasol and blood-red cloud are separate assets and must not appear in this character image.
```

单独纸伞资产图：

```text
Single original xianxia paper parasol game prop, visibly round crimson canopy with eight broad simplified ribs and charcoal handle, slightly scalloped edge, matte stylized 3D animation look. Full object centered, top view and side view variants, neutral gray studio background. Large unmistakable circular silhouette at mobile scale. No ghost character, no blood cloud, no spell effects, no text.
```

单独血云资产图：

```text
Single compact blood-red flying cloud mount for one character, layered rounded crimson vapor lobes with a dark burgundy underside, broad simple shape visible from a high top-down game camera. No sword shape, no pointed blade, no character, no umbrella, no thick opaque fog hiding the rider. Neutral studio background, full object visible, matte stylized 3D animation game asset.
```

### 3. 符师（优先制作的新角色）

```text
Original talisman master for an aerial shooter, attentive and quick-handed. Strong mustard-gold and midnight-blue color blocks, asymmetrical short shoulder mantle, compact cuffs leaving both wrists and every finger fully visible. A small flat rectangular talisman case attached at the waist, but no loose paper covering the hands. Medium-length dark hair under a simple squared headpiece. Slightly enlarged hands for clear drawing animation. Main silhouette: squared headpiece, short broad mantle, narrow lower robe. No brush, loose talisman paper, floating rune or cloud attached to the body; those are separate assets.
```

单独符笔与符纸资产图：

```text
Two separate original game props shown clearly apart on neutral gray: one short dark-wood talisman brush with a gold ferrule and clean pointed tip; one thick rectangular warm-yellow paper talisman with a simple blank central area for a rune to be animated later. Matte stylized 3D animation look, oversized readable shapes, no hand, no glowing magic, no written text, no background scene.
```

符师飞行载体可复用通用淡金云；血云只属于女鬼。符文笔画与释放效果在 Blender/Godot 中制作，不作为 Tripo 的人物模型生成目标。

## 后续候选（先做轮廓与玩法确认，再花 Tripo 积分）

- **御兽师**：以翠绿与暖橘为主，大而清楚的肩背兽笼或驭兽环轮廓；小灵兽单独建模。避免与符师的纸符形状重合。
- **炼器师**：以铜金与靛蓝为主，背后可见的方形机关匣；机关投放物单独建模。避免角色本体布满细小齿轮。
- **琴修**：以紫蓝与象牙白为主，琴作为独立横向法器；角色手部必须完整可见以便做拨弦动作。避免琴与身体粘连。

## 交付验收

1. 先检查正面、侧面、背面是否真是同一个角色，衣服结构与配色一致。
2. 纯黑剪影下，剑修、女鬼、符师在目标俯视角和游戏实际尺寸仍可区分。
3. 角色的肩、肘、腕、手指、髋能清楚分开；女鬼持伞、符师画符的手能摆到需要的位置。
4. 道具与飞行载体是独立文件，可在 Blender 中分别调整、换装与动画。
5. 在 Tripo 提交前核对当次的实际积分扣费；绑定、贴图与其他处理可能单独计费。至少保留 800 积分给星际争霸视频。

## 官方依据

- [Tripo Game Assets](https://www.tripo3d.ai/product-doc/workflows/game-assets)
- [Tripo Multi-View to 3D](https://www.tripo3d.ai/product-doc/model-generation/multi-view-to-3d)
- [Tripo Rigging & Animation](https://www.tripo3d.ai/product-doc/module-post-processing/rigging-animation)
