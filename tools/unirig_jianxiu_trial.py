from pathlib import Path
import sys, types, logging, os
root=Path(__file__).resolve().parents[1]
comfy=root/'tools/ComfyUI-master'
sys.path.insert(0,str(comfy))
node=comfy/'custom_nodes/ComfyUI-UniRig-main/nodes'
pkg=types.ModuleType('unirig_nodes')
pkg.__path__=[str(node)]
sys.modules[pkg.__name__]=pkg
os.environ['KMP_DUPLICATE_LIB_OK']='TRUE'
logging.basicConfig(level=logging.INFO)
import torch,trimesh
from unirig_nodes.load_model import UniRigLoadModel
from unirig_nodes.auto_rig import UniRigAutoRig
mesh=trimesh.load_scene(root/'resources/老剑修.glb').to_mesh()
model=UniRigLoadModel.execute(precision='auto',attn_backend='sdpa')[0]
print(UniRigAutoRig.execute(mesh,model,skeleton_template='articulationxl',fbx_name='LaoJianXiu_UniRig')[0],flush=True)
