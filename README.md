# CC Guard

macOS 菜单栏程序。当前公网 IPv4 不在白名单里，或系统时区、语言对应的地区不在地区白名单里时，自动关闭 Claude 桌面版和命令行里的 Claude Code。不处理 Cursor。

![菜单](docs/screenshots/0-menu.png)

## 功能

- 菜单栏显示可用、不可用或检查中。没有窗口时不占 Dock。
- 不可用时自动关闭 Claude 桌面版和 Claude Code。
- 可用需要同时通过三项：公网地址在 IP 白名单；系统时区对应的地区在地区白名单；第一种系统语言里的地区也在地区白名单。后两项可在设置里关闭。
- 添加 IP 时会查询所属地区。地区不在白名单或在黑名单里，这个地址加不进去。
- 地区黑名单只能查看，并附带原因。原因来自 [claude-ip-guard](https://github.com/cso1z/claude-ip-guard) 的禁止国家列表。

## 界面

| 状态 | IP 白名单 |
| --- | --- |
| ![状态](docs/screenshots/1-status.png) | ![IP](docs/screenshots/2-ip.png) |

| 地区白名单 | 设置 |
| --- | --- |
| ![地区](docs/screenshots/3-regions.png) | ![设置](docs/screenshots/4-settings.png) |

![关于](docs/screenshots/5-about.png)

## 要求

- macOS 14 或更高
- Xcode（自己编译时）

## 安装

**用源码**

1. 打开 `CC-Guard.xcodeproj`
2. 选择方案 **CC Guard**，点运行
3. 编译完成后会安装到 `/Applications/CC Guard.app` 并启动

**用现成的 app**

把 `CC Guard.app` 放到「应用程序」再打开。第一次打开时 IP 白名单是空的，到「IP白名单」把当前网络 IP 加进去。

## 原理

- 公网地址只查 `https://ifconfig.me`（IPv4）。
- 网络切换时立刻检查。Claude 在运行时每 2 秒查一次，没在运行时每 20 秒查一次。
- 一次查询最多等 4 秒，6 秒还没有结果就停。查不到地址时状态为检查中，不关闭 Claude。
- 添加 IP 时先问 ipinfo.io 这个地址属于哪个地区，问不到再问 ip-api.com。
- 登录后是否自动启动、是否检查时区和语言，都在「设置」里。

用户数据写在本机：

- `~/.config/claude-ip-allow/allowed-ips`
- `~/.config/claude-ip-allow/allowed-regions`
- `~/Library/Logs/CompanyIpGuard.log`

工程里不带 IP 名单。每台电脑的出口地址不同，需要自己加。

## 风险

- 从切换网络到查出新地址，中间最多大约 6 秒。这几秒里已经发出去的内容收不回来。
- 查不到地址时不会关 Claude，会继续用上次的结果。
- ipinfo.io 返回的地区可能和 Anthropic 的判定不一致。
- 官方不支持的地区，即使地址在白名单里，账号仍可能受限。

## 参考

- [cso1z/claude-ip-guard](https://github.com/cso1z/claude-ip-guard)
- [ivblz/ClaudeGuard](https://github.com/ivblz/ClaudeGuard)
