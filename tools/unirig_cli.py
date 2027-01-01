"""Run a local ComfyUI-UniRig installation, without starting a web server."""
import argparse
import logging
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import types
from datetime import datetime


HERE = Path(__file__).resolve().parent


def tool_home():
    override = os.environ.get("UNIRIG_HOME")
    if override:
        return Path(override).expanduser().resolve()
    if (HERE / "ComfyUI-master").is_dir():
        return HERE
    return HERE.parents[1] / "ArtTools" / "UniRig"


def python_path():
    if os.environ.get("UNIRIG_PYTHON"):
        return Path(os.environ["UNIRIG_PYTHON"]).expanduser().resolve()
    base = Path(os.environ.get("COMFY_ENV_ROOT", Path.home() / "AppData/Local/Programs/comfy-env"))
    return base / "envs/unirig-main-nodes/.pixi/envs/default/python.exe"


def run(source=None, label=None):
    parser = argparse.ArgumentParser(description="用本机 UniRig 生成带骨骼和蒙皮的 FBX")
    parser.add_argument("mesh", nargs="?" if source else None, default=source, type=Path)
    parser.add_argument("--check", action="store_true", help="检查环境、模型和网格，不生成 FBX")
    parser.add_argument("--output-dir", type=Path, help="指定导出目录")
    args = parser.parse_args()
    mesh_path = args.mesh.expanduser().resolve()
    if not mesh_path.is_file():
        parser.error(f"找不到模型 {mesh_path}")
    home = tool_home()
    comfy = home / "ComfyUI-master"
    nodes = comfy / "custom_nodes/ComfyUI-UniRig-main/nodes"
    weights = comfy / "models/unirig"
    for file in [nodes / "auto_rig.py", weights / "skeleton.safetensors", weights / "skin.safetensors"]:
        if not file.is_file():
            parser.error(f"缺少 {file}，请检查 UNIRIG_HOME")
    python = python_path()
    if not python.is_file():
        parser.error(f"找不到 UniRig 推理环境 {python}，可用 UNIRIG_PYTHON 指定解释器")
    if Path(sys.executable).resolve() != python.resolve():
        env = os.environ.copy()
        paths = [python.parent, python.parent / "Library/bin", python.parent / "Scripts"]
        env["PATH"] = os.pathsep.join([*(str(p) for p in paths), env.get("PATH", "")])
        cmd = [str(python), "-B", "-X", "utf8", str(Path(sys.argv[0]).resolve()), *sys.argv[1:]]
        raise SystemExit(subprocess.call(cmd, env=env))

    # Give ComfyUI its own arguments and prevent implicit weight downloads.
    sys.argv = sys.argv[:1]
    os.environ.update(HF_HUB_OFFLINE="1", HF_HUB_DISABLE_TELEMETRY="1",
                      TRANSFORMERS_OFFLINE="1", KMP_DUPLICATE_LIB_OK="TRUE")
    logging.basicConfig(level=logging.WARNING)
    sys.path.insert(0, str(comfy))
    pkg = types.ModuleType("unirig_nodes")
    pkg.__path__ = [str(nodes)]
    sys.modules[pkg.__name__] = pkg
    import folder_paths
    import trimesh
    from safetensors import safe_open
    from unirig_nodes.load_model import UniRigLoadModel
    from unirig_nodes.auto_rig import UniRigAutoRig

    model = UniRigLoadModel.execute(precision="auto", attn_backend="sdpa")[0]
    for key, filename in [("skeleton_model", "skeleton.safetensors"), ("skinning_model", "skin.safetensors")]:
        path = Path(model[key]["checkpoint_path"]).resolve()
        if path != (weights / filename).resolve():
            raise RuntimeError(f"模型来自其他安装目录 {path}")
        with safe_open(str(path), framework="pt", device="cpu") as file:
            if not file.keys():
                raise RuntimeError(f"空模型 {path}")
            print(path, len(file.keys()), "tensors", flush=True)
    mesh = trimesh.load_scene(mesh_path).to_mesh()
    if not len(mesh.faces):
        parser.error("输入模型没有网格面")
    print(mesh_path, len(mesh.faces), "faces", flush=True)
    if args.check:
        return
    output = (args.output_dir or comfy / "output").expanduser().resolve()
    output.mkdir(parents=True, exist_ok=True)
    folder_paths.set_output_directory(str(output))
    base = label if source and mesh_path == source.resolve() else mesh_path.stem
    # Keep the original trials and every subsequent export intact.
    name = base + "_" + datetime.now().strftime("%Y%m%d_%H%M%S_%f")
    with tempfile.TemporaryDirectory(prefix="unirig-") as work:
        folder_paths.set_temp_directory(work)
        result = UniRigAutoRig.execute(mesh, model, skeleton_template="articulationxl", fbx_name=name)
        fbx = output / result[0]
        if not fbx.is_file() or not fbx.stat().st_size:
            raise RuntimeError(f"未生成 FBX {fbx}")
        print(fbx, flush=True)


if __name__ == "__main__":
    run()
