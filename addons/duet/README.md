# Duet 双人会话模块

适用于 Godot 4.5 的一台主机与一名来宾。整个目录可以复制到另一个项目的 `res://addons/duet/`。无需注册 Autoload，无需安装编辑器插件，也没有对 `rift/`、角色、场地和输入映射的引用。

## 选用哪些文件

| 文件 | 职责 |
| --- | --- |
| `transport.gd` | 有序文本传输的抽象接口 |
| `room.gd` | 版本与游戏标识校验、六位房间码、单席占用、心跳、离开与收发 |
| `browser_link.gd` | 在指定 IPv4 地址监听两个 TCP 端口，向浏览器提供白名单页面和 WebSocket |
| `browser.js` | 浏览器来宾的配对、心跳、重连和主动离开 |
| `qr.gd` | 离线生成配对二维码，V3-L 字节模式，最多 53 字节 |

## 在另一个项目开房

下面的脚本挂在场景的 Node 上。实际游戏可在点击“开房”时调用 `open_room()`，在退出房间时调用 `room.close()`。网页文件由调用方提供，浏览器适配器只接受显式登记的路径。

```gdscript
extends Node
const Room = preload("res://addons/duet/room.gd")
const Browser = preload("res://addons/duet/browser_link.gd")
const QR = preload("res://addons/duet/qr.gd")
var room = Room.new()

func _ready():
    room.joined.connect(func(): print("来宾已连接"))
    room.left.connect(func(): print("来宾离开，暂停或返回大厅"))
    room.packet.connect(_receive)

func open_room():
    var pages = {
        "/": ["text/html; charset=utf-8", FileAccess.get_file_as_bytes("res://web/index.html")],
        "/app.js": ["text/javascript", FileAccess.get_file_as_bytes("res://web/app.js")],
        "/duet.js": ["text/javascript", FileAccess.get_file_as_bytes("res://addons/duet/browser.js")]
    }
    var link = Browser.new(Browser.addresses()[0], 8787, pages)
    if room.host(link, "my-game/1") != OK:
        return
    var invite = link.url() + "#" + room.pin
    $QRCode.texture = ImageTexture.create_from_image(QR.image(invite))

func _process(_delta):
    room.poll()

func _receive(msg):
    if msg.op == "wave":
        room.send({"op":"reply", "text":"你好"})

func _exit_tree():
    room.close()
```

创建名为 `QRCode` 的 TextureRect 子节点。为测试方便可以显式绑定 `127.0.0.1`，此时只有本机能访问。给 `web/index.html` 加入外部脚本 `<script type="module" src="/app.js"></script>`，然后在 `web/app.js` 写入以下内容。

```js
import {Duet} from "./duet.js";
const guest = new Duet("my-game/1", status => {
  if (status === "online") guest.send({op:"wave"});
}, packet => console.log(packet));
guest.join(location.hash.slice(1));
```

导出时在 Godot 预设中加入脚本和资源。把 `addons/duet/browser.js,web/*.html,web/*.js` 加入非资源文件过滤器。使用“选定资源”模式时，还需显式勾选模块内使用的 .gd 脚本。请在离开项目根目录后测试发行包。

## 替换服务平台

新建适配器继承 `transport.gd`，由适配器持有平台 SDK 句柄和用户标识。将每个连接映射为进程内非负整数 ID，断线后分配新 ID。平台登录、好友邀请、匹配、可靠传输或中继由适配器及其大厅界面完成。将它注入 `Room.host(provider, game_id)`。只使用平台自己的客户端时，可省略浏览器服务和二维码。

| 方法 | 合约 |
| --- | --- |
| `open()` | 返回 Godot Error。需要平台异步授权时，先完成平台准备再打开会话 |
| `poll()` | 非阻塞，按接收顺序返回 `[peer_id, json_text]` 事件，断线用 `[peer_id, null]` |
| `send_text(id, text, discardable)` | 成功入队返回 true。只有可替代的完整状态可以在拥塞时丢弃 |
| `drop(id)` | 只关闭指定连接，保留主机与其他待配对连接 |
| `close()` | 清空连接和监听，包括开房失败后的部分资源。允许重复调用 |

来宾发送 `{"op":"join","v":1,"game":"my-game/1","pin":"012345"}`。收到 `welcome` 后可交换应用消息。拒绝原因由 `reject.reason` 返回。保留操作名为 `join`、`welcome`、`reject`、`ping`、`pong`、`leave`、`closed`。每条来宾上行最多 1,024 字节，入场后每秒最多 120 条。无消息 4.5 秒释放席位，浏览器每秒发心跳。每个应用自行校验消息字段、授权、局内序号与版本。

当前直连适配器面向可信局域网，HTTP 和 WS 明文传输。房间码用于配对，不提供账号身份或流量加密。禁止向它发送账号密码和平台密钥。公网版本应接入平台身份验证和受保护的传输。Steam、微信和公网匹配尚未实现。
