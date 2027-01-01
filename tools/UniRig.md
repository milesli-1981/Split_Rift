# 角色试绑

本机的独立工具目录是 `C:\projects\ArtTools\UniRig`。可将 GLB 拖到目录中的「自动绑骨.cmd」。输出在该目录的 `ComfyUI-master\output` 下，按时间命名。两个原始 FBX 也保留在项目的 `assets\animation_work\UniRig` 下，该目录只在本机保存。

从游戏工程根目录检查符师和剑修的输入与权重时运行以下命令。去掉 `--check` 即可生成新的 FBX。

```powershell
python tools/unirig_trial.py --check
python tools/unirig_jianxiu_trial.py --check
```

在其他电脑上可设置 `UNIRIG_HOME` 指向含有 `ComfyUI-master` 的目录，并用 `UNIRIG_PYTHON` 指定已装好 UniRig 节点依赖的 Python 解释器。默认推理环境为用户目录下的 `AppData\Local\Programs\comfy-env\envs\unirig-main-nodes\.pixi\envs\default`。Godot 的游戏运行和导出均不依赖这个工具目录。
