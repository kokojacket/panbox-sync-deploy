#!/usr/bin/env bash

# 内置 OpenList 端口的访问范围：新安装仅本机，更新保持原样，用户的选择不被覆盖。

set -euo pipefail

repo_dir="$(cd "$(dirname "$0")/.." && pwd)"
test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

export PANBOX_SYNC_TEST_MODE=1
export INSTALL_DIR="$test_root/install"
mkdir -p "$INSTALL_DIR"
source "$repo_dir/panbox-sync.sh"

env_file="$INSTALL_DIR/.env"
compose_file="$INSTALL_DIR/docker-compose.yml"

# macOS 自带的 bash 3.2 里，[[ ]] 失败不会触发 set -e，所以断言都要显式退出
fail() {
    echo "FAILED: $1" >&2
    exit 1
}
assert_contains() {
    [[ "$1" == *"$2"* ]] || fail "输出缺少「$2」：$1"
}
assert_env() {
    diff -u <(printf '%s\n' "$@") "$env_file" || fail ".env 内容不符"
}
assert_publish() {
    [ "$(get_openlist_publish)" = "$1" ] || fail "应为 $1，实际 $(get_openlist_publish)"
}

old_ports='      - "${OPENLIST_PORT:-5244}:5244"'
use_old_compose() { printf 'ports:\n%s\n' "$old_ports" > "$compose_file"; }
use_new_compose() { cp "$repo_dir/docker-compose.yml" "$compose_file"; }

# 新安装：真实安装流程写出的 .env 只允许本机访问
(
    require_docker_runtime() { :; }
    ensure_data_directories() { :; }
    detect_docker_gid() { DOCKER_GID=988; }
    prompt_network_sysctl_optimizations() { :; }
    find_available_port() { echo 8001; }
    find_available_openlist_port() { echo 5245; }
    download_latest_compose_config() { use_new_compose; }
    docker() { :; }
    run_compose() { :; }
    sleep() { :; }
    get_public_ipv4() { echo 无法获取; }
    get_public_ipv6() { echo 无法获取; }
    get_local_ipv4() { echo 无法获取; }
    rm -f "$env_file" "$compose_file"
    output="$(install_panbox 2>&1)" || fail "安装流程失败：$output"
    assert_contains "$output" "仅本机可访问"
)
grep -qx 'OPENLIST_PORT=127.0.0.1:5245' "$env_file" || fail "新安装应仅本机可访问"
grep -qx 'BACKEND_PORT=8001' "$env_file" || fail "PanBox 端口不应受影响"

# 更新：已有设置一律不动。只写端口时 Docker 同时监听 IPv4 与 IPv6，和旧版完全一致
for value in 5244 15244 127.0.0.1:5244 172.18.0.1:5244; do
    printf 'BACKEND_PORT=8000\nOPENLIST_PORT=%s\n' "$value" > "$env_file"
    keep_existing_openlist_exposure
    assert_env "BACKEND_PORT=8000" "OPENLIST_PORT=$value"
done

# 更新：没有写过或写成空值的旧安装，旧版默认对外开放，要显式保留；末行没有换行也不能连在一起
printf 'BACKEND_PORT=8000\nTZ=Asia/Shanghai' > "$env_file"
keep_existing_openlist_exposure
assert_env "BACKEND_PORT=8000" "TZ=Asia/Shanghai" "OPENLIST_PORT=5244"
printf 'OPENLIST_PORT=\nTZ=Asia/Shanghai\n' > "$env_file"
keep_existing_openlist_exposure
assert_env "OPENLIST_PORT=5244" "TZ=Asia/Shanghai"

# 提示必须与实际监听范围一致
printf 'OPENLIST_PORT=5244\n' > "$env_file"
assert_contains "$(show_openlist_exposure)" "正在对外开放"
printf 'OPENLIST_PORT=0.0.0.0:5244\n' > "$env_file"
assert_contains "$(show_openlist_exposure)" "正在对外开放"
printf 'OPENLIST_PORT=127.0.0.1:5244\n' > "$env_file"
assert_contains "$(show_openlist_exposure)" "仅本机可访问"
printf 'OPENLIST_PORT="172.18.0.1:5244"\n' > "$env_file"
assert_contains "$(show_openlist_exposure)" "只能通过 172.18.0.1 访问"

# 没有写端口时以部署文件的默认值为准：旧版默认对外开放，新版默认仅本机
printf 'BACKEND_PORT=8000\n' > "$env_file"
use_old_compose
assert_publish "5244"
use_new_compose
assert_publish "127.0.0.1:5244"

# 切换只改这一行，端口号保留
printf 'BACKEND_PORT=8000\nOPENLIST_PORT=15244\nTZ=Asia/Shanghai\n' > "$env_file"
set_openlist_publish "127.0.0.1:15244"
assert_env "BACKEND_PORT=8000" "OPENLIST_PORT=127.0.0.1:15244" "TZ=Asia/Shanghai"
[ "$(ls -A "$INSTALL_DIR" | sort | tr '\n' ' ')" = ".env docker-compose.yml " ] || fail "留下了多余文件"

# 部署文件默认仅本机，且只有 docker-proxy 能接触 docker.sock
compose="$repo_dir/docker-compose.yml"
grep -qF -- '- "${OPENLIST_PORT:-127.0.0.1:5244}:5244"' "$compose" || fail "Compose 默认绑定不对"
[ "$(grep -cE '^[[:space:]]*-[[:space:]].*docker\.sock' "$compose")" = "1" ] || fail "docker.sock 只能挂载一次"
grep -q -- '- /var/run/docker.sock:/var/run/docker.sock:ro' "$compose" || fail "docker.sock 必须只读"

echo "ok"
