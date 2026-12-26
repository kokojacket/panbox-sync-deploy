# Changelog

## [Unreleased] - 2026-12-26

### Security
- `docker-compose.yml`：PanBox Sync 不再直接挂载 `docker.sock`。原先只要程序被攻破，攻击者就能通过它拿到整台服务器的 root 权限。现改由新增的 `docker-proxy` 容器（`wollomatic/socket-proxy`，只读、无特权、不通外网）代为转发，只放行“查看 / 启动 / 重启” SmartDNS 与外置 OpenList 两个指定容器，创建容器、进入容器执行命令等请求一律拒绝。设置页的重启与清理 DNS 缓存功能照常使用，需要搭配同期发布的 PanBox Sync 镜像。
- `docker-compose.yml`：内置 OpenList 的 5244 端口默认只允许宿主机本机访问。`OPENLIST_PORT` 现在可以带上地址：`127.0.0.1:5244` 仅本机，只写 `5244` 则对外开放。PanBox Sync 自身使用 OpenList 不受影响。
- `panbox-sync.sh`：全新安装默认关闭 OpenList 外部访问；更新已有安装时保持原来的访问范围并给出提醒，避免正在直接使用 OpenList / WebDAV 的用户突然断开。新增菜单 8，可随时开启或关闭。

### Changed
- `panbox-sync.sh`：更新时先拉取 `docker-proxy` 镜像再停止旧服务，拉取失败不影响正在运行的服务。
- `panbox-sync.sh`：脚本版本更新为 `2026.12.26.1`。

## [Unreleased] - 2026-11-07

### Fixed
- `docker-compose.yml`：PanBox Sync 容器在 SmartDNS（`172.28.0.53`）之后增加 `223.5.5.5`、`119.29.29.29` 两个备用 DNS。此前 SmartDNS 是容器唯一的 DNS，它被停止、崩溃或配置缺少上游时，内置 OpenList 的网盘传输、License 校验和版本检查会全部解析失败；现在 SmartDNS 正常时仍优先使用它，加速与分流不受影响，它不可用时改用备用 DNS（解析会变慢，但不会断网）。执行一次更新即可拿到新的 Compose 配置。
- `panbox-sync.sh`：脚本版本更新为 `2026.11.07.1`，同步本次 Compose 配置调整。

## [Unreleased] - 2026-09-07

### Changed
- PanBox Sync 1.0.7 镜像启动时将内置 OpenList 缺失或为 `0` 的 `min_free_memory` 设置为 `-1`，默认使用磁盘缓存以降低大文件上传的内存占用；已有非零自定义值保留，配置文件采用原子替换。
- `panbox-sync.sh`：脚本版本更新为 `2026.09.07.1`，同步本次镜像默认配置调整的部署说明。
- `docker-compose.yml`：健康检查同时探测 PanBox Sync 后端与内置 OpenList，配合入口监督避免 OpenList 进程退出后容器仍显示健康。
- `docker-compose.yml`：生产容器显式设置 `DEBUG=false` 与 `SQL_ECHO=false`，避免扫描任务持续输出逐条 SQL 日志。
- `docker-compose.yml`：为 PanBox Sync 与 SmartDNS 容器启用 Docker 原生 `json-file` 轮转，单文件 10 MiB、保留 3 份，避免容器日志无限增长。
- `panbox-sync.sh`：更新时先下载并校验最新 Compose 配置，再停止旧服务；随后强制重建容器，确保日志驱动配置实际写入新容器并由 Docker 回收旧容器日志。
- `panbox-sync.sh`：新增“增加空间”菜单项，可输入宿主机路径并自动创建 `<路径>/panbox-sync-disk`，挂载到容器内 `/data/disks/disk-N`。
- `panbox-sync.sh`：新增本地 `docker-compose.extra.yml` override 机制，并统一 Compose 调用入口，确保安装、更新、重启、停止、卸载与额外空间重建都会保留本地挂载。
- `docker-compose.yml`：显式声明 `PANBOX_SYNC_EXTRA_DOWNLOAD_ROOT=/data/disks`，与脚本新增空间的容器内受控挂载路径保持一致。
- `panbox-sync.sh`：更新首次生成的 SmartDNS 默认配置，启用控制台日志、TCP 53 监听、持久缓存、IPv6 查询抑制与网盘域名测速规则。
- `docker-compose.yml`：SmartDNS 服务改用镜像默认启动入口，将配置文件只读挂载到 `/etc/smartdns/smartdns.conf`，并声明容器内 `53/udp` 与 `53/tcp`。
- `docker-compose.yml`：挂载 `data/smartdns/log` 到 SmartDNS 容器日志目录，便于在宿主机查看 `smartdns.log`。
- `panbox-sync.sh`：SmartDNS 默认配置改为仅监听 IPv4，并为旧版自动生成配置移除 IPv6 通配监听，降低容器启动兼容性问题。
- `panbox-sync.sh`：创建数据目录时自动生成缺失的 `data/smartdns/smartdns.conf`，避免 SmartDNS 因配置文件不存在启动失败。
- `docker-compose.yml`：修复 SmartDNS 容器启动命令，显式执行 `smartdns`，避免 Docker 将 `-f` 误识别为可执行文件导致更新失败。
- `panbox-sync.sh`：新增启动时强制自更新流程，从远端下载最新脚本、校验语法、备份旧脚本并自动重启；检查或更新失败时停止执行，避免继续使用过期脚本。
- `docker-compose.yml`：新增 `smartdns` 服务与固定桥接网络，PanBox Sync 容器默认使用 SmartDNS 解析并挂载统一数据目录。
- `docker-compose.yml`：补充 `SMARTDNS_CONTAINER_NAME` 环境变量与 Docker socket 说明，支持后端管理 SmartDNS 容器配置。
- `panbox-sync.sh`：新增“应用网络优化（BBR / FQ / TCP Fast Open）”菜单项，可写入并应用常用 sysctl 网络参数。
- `panbox-sync.sh`：初次安装流程增加推荐网络优化确认，默认应用 BBR / FQ / TCP Fast Open，用户可输入 `n` 跳过。
- `panbox-sync.sh`：新增“卸载 PanBox Sync”菜单项，支持二次确认后停止并删除 Compose 资源、清理镜像，并移除 `/opt/panbox-sync` 下全部本地配置与数据目录。
- `panbox-sync.sh`：Docker / Compose 运行时检查改为在安装、更新、重启、停止时按需执行，避免仅做卸载时被全局环境检查提前拦截。
- `panbox-sync.sh`：主菜单同步扩展为 `0-6` 选项范围，并补充卸载与网络优化入口提示。

## [Unreleased] - 2026-02-13
