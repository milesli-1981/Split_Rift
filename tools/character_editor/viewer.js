// Standalone projection of the same +Y-up, +Z-forward GLB used by the Godot adapter.
// Three.js is only loaded when the user actually chooses a custom model.
(() => {
  "use strict";
  let active;

  const limit=(x,lo,hi)=>Math.max(lo,Math.min(hi,x));
  function readMetadata(bytes) {
    const view=new DataView(bytes);
    const get=i=>view.getUint32(i,true);
    if(bytes.byteLength<28||get(0)!==0x46546c67||get(4)!==2||
       get(8)!==bytes.byteLength||get(16)!==0x4e4f534a||
       get(12)>4*1024*1024||get(12)>bytes.byteLength-28)
      throw Error("请使用 GLB 2.0 单文件模型");
    const bin=20+get(12);
    if(get(bin+4)!==0x004e4942||bin+8+get(bin)!==bytes.byteLength)
      throw Error("需要一段 JSON 和一段内嵌二进制数据");
    const json=JSON.parse(new TextDecoder().decode(new Uint8Array(bytes,20,get(12))), (key,value)=>{
      if(key==="uri")throw Error("模型不能引用外部文件，请把贴图和网格打包进 GLB");
      return value;
    });
    for(const image of json.images||[]) {
      if(!Number.isInteger(image.bufferView)||!["image/jpeg","image/png"].includes(image.mimeType))
        throw Error("请使用内嵌的 PNG 或 JPEG 贴图");
    }
    return (json.animations||[]).map((clip,i)=>clip.name||"动作 "+(i+1));
  }
  function release(gltf) {
    const resources=new Set();
    for(const scene of gltf.scenes)scene.traverse(node=>{
      if(node.skeleton)resources.add(node.skeleton);
      if(node.geometry)resources.add(node.geometry);
      if(!node.material)return;
      for(const material of [node.material].flat()) {
        resources.add(material);
        for(const v of Object.values(material))if(v?.isTexture)resources.add(v);
      }
    });
    for(const r of resources) {
      if(r.isTexture)r.image?.close?.();
      r.dispose();
    }
  }
  function dispose() {
    if(!active)return;
    const state=active;
    active=null;
    state.destroy?.();
    if(state.gltf)release(state.gltf);
  }
  function update(appearance,animSlot) {
    if(!active)return;
    active.appearance=appearance;
    if(animSlot)active.slot=animSlot;
    active.apply?.();
  }
  async function mount(container,blob,appearance) {
    dispose();
    if(!(blob instanceof Blob)||blob.size>24*1024*1024)throw Error("请选择不超过 24 MB 的 GLB 模型");
    const state=active={appearance,slot:"idle"};
    try {
      const bytes=await blob.arrayBuffer();
      if(active!==state)return;
      const names=readMetadata(bytes);
      const T=await import("./vendor/scene.js");
      if(active!==state)return;
      const manager=new T.LoadingManager();
      // GLTFLoader creates its own object URLs for embedded texture buffer views.
      manager.setURLModifier(url=>{
        if(!url.startsWith("blob:"))throw Error("模型含外链");
        return url;
      });
      const gltf=await new T.GLTFLoader(manager).parseAsync(bytes,"");
      if(active!==state){ release(gltf); return; }
      state.gltf=gltf;
      init(T,state,names,container);
    } catch(err) {
      if(active!==state)return;
      dispose();
      throw err;
    }
  }

  function init(T,state,names,container) {
    const {scene:body,animations}=state.gltf;
    const box=new T.Box3().setFromObject(body,true);
    const size=box.getSize(new T.Vector3());
    if(!Number.isFinite(size.length())||size.y<.000001)throw Error("模型没有有效的高度或可见网格");
    const canvas=document.createElement("canvas");
    canvas.setAttribute("aria-label","自定义模型。拖动旋转，双击恢复视角");
    Object.assign(canvas.style,{width:"100%",height:"100%",display:"block",touchAction:"none",cursor:"grab"});
    let renderer;
    try {
      renderer=new T.WebGLRenderer({canvas,alpha:true,antialias:true,preserveDrawingBuffer:true});
    } catch {
      throw Error("浏览器无法启用 WebGL 2，请在游戏试玩中查看模型");
    }
    const scene=new T.Scene(), camera=new T.PerspectiveCamera(24,1,.02,100);
    const pose=new T.Group(), centered=new T.Group();
    const mixer=new T.AnimationMixer(body);
    let pitch=.09,spin=0,drag=null,clip=null,frame=0,last=0;
    const observer=new ResizeObserver(resize);
    state.destroy=()=>{
      observer.disconnect();
      cancelAnimationFrame(frame);
      mixer.stopAllAction();
      mixer.uncacheRoot(body);
      canvas.remove();
      renderer.dispose();
      renderer.forceContextLoss();
    };
    container.append(canvas);
    renderer.setPixelRatio(Math.min(devicePixelRatio||1,2));
    scene.add(pose);
    pose.add(centered);
    centered.add(body);
    const unit=2.2/size.y;
    centered.position.copy(box.getCenter(new T.Vector3())).multiplyScalar(-unit);
    centered.scale.setScalar(unit);
    const light=(color,strength,x,y,z)=>{
      const sun=new T.DirectionalLight(color,strength);
      sun.position.set(x,y,z);
      scene.add(sun);
    };
    scene.add(new T.HemisphereLight(0xfff6eb,0xc7c5d0,1.6));
    light(0xffefda,2.1,-4,5,4);
    light(0xbbddff,.65,4,1,2);
    light(0xffebbd,2.9,1,3,-4);

    // Static poses draw once. Keep one RAF only while a clip is playing.
    function draw(t) {
      frame=0;
      if(active!==state)return;
      if(clip) {
        mixer.update(last?limit((t-last)*.001,0,.08):0);
        last=t;
        queue();
      }
      renderer.render(scene,camera);
    }
    function queue(){if(!frame)frame=requestAnimationFrame(draw);}
    function orbit() {
      const radius=Math.max(1.35,.58*unit*size.x/camera.aspect)/Math.tan(Math.PI/15);
      const d=radius*Math.cos(pitch);
      camera.position.set(d*Math.sin(spin),radius*Math.sin(pitch),d*Math.cos(spin));
      camera.lookAt(0,0,0);
      camera.far=radius+100;
      camera.updateProjectionMatrix();
      queue();
    }
    function resize() {
      const w=container.clientWidth,h=container.clientHeight;
      if(!w||!h)return;
      renderer.setSize(w,h,false);
      camera.aspect=w/h;
      orbit();
    }
    canvas.onpointerdown=e=>{
      if(e.button!==0||drag)return;
      drag={id:e.pointerId,x:e.clientX,y:e.clientY,pitch,spin};
      canvas.setPointerCapture(e.pointerId);
      canvas.style.cursor="grabbing";
    };
    canvas.onpointermove=e=>{
      if(e.pointerId!==drag?.id)return;
      pitch=limit(drag.pitch+(e.clientY-drag.y)*.008,-1.2,1.2);
      spin=drag.spin-(e.clientX-drag.x)*.011;
      orbit();
    };
    canvas.onlostpointercapture=()=>{drag=null;canvas.style.cursor="grab";};
    canvas.ondblclick=()=>{pitch=.09;spin=0;orbit();};
    state.apply=()=>{
      const a=state.appearance, mapping=a.animations||{};
      pose.scale.setScalar(a.scale??1);
      pose.rotation.y=(a.yaw||0)*Math.PI/180;
      pose.position.fromArray(a.offset||[0,0,0]);
      const next=animations[names.indexOf(mapping[state.slot]||mapping.idle)]||null;
      if(next!==clip) {
        mixer.stopAllAction();
        clip=next;
        last=0;
        if(clip)mixer.clipAction(clip).reset().play();
      }
      queue();
    };
    observer.observe(container);
    resize();
    state.apply();
  }
  window.riftViewer={mount,update,dispose};
})();
