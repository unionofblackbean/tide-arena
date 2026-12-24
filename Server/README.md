# 潮汐乱斗对局服务端

大厅通过 TAL v1 在 TCP 8080 上创建与查找房间。独立服使用 ENet UDP 同步选角、对战和结算。玩家在客户端的「联机服务器」填写运维提供的大厅地址，再创建房间或用六位房间码加入。结算后可回到原房间继续组队。

## Windows

把发布的 TideArena.exe 放在 Server 目录旁边，运行 start-windows.bat。源码部署可以在仓库根目录用 git 本地配置 godot.bin 指定编辑器。

## Linux

将同版本 Godot Linux 导出包安装到 /opt/tide-arena，或用 ./deploy.sh 传入 Linux 导出包的 ZIP 路径。需要更换端口或路径时，把 deploy.env.example 复制为本机 deploy.env 并修改。运维域名留在本机 deploy.env。

开放大厅 TCP 8080 和游戏 UDP 27700–27731。云主机需要在安全组同步开放相应端口。服务由 systemd 运行。

用 python3 lobby_server.py --probe 127.0.0.1 8080 检查大厅。使用 TideArena.exe -- --lobby 127.0.0.1:8080 可临时连接本地大厅。ROOM_IDLE 默认为 900 秒，独立服连续空房到时退出，大厅回收房间码。

## TAL v1 消息

每条 TCP 连接处理一次请求。四字节头为 ASCII TAL 加版本字节 01，紧跟一个操作字节。01 创建房间，02 查询房间并附六位大写十六进制房间码，03 健康检查。

回复固定 13 字节，依次为原四字节头、一个状态字节、六字节房间码和两个大端字节的 UDP 端口。状态 00 成功、01 房间不存在、02 无法分配房间、03 请求无效。健康检查和错误回复的房间字段置零。
