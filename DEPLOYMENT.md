# MCP2Serial Rust 版本部署指南

完整的生产环境部署指南

## 目录

- [快速开始](#快速开始)
- [构建指南](#构建指南)
- [多平台部署](#多平台部署)
- [Claude Desktop 集成](#claude-desktop-集成)
- [配置最佳实践](#配置最佳实践)
- [生产环境优化](#生产环境优化)
- [监控和日志](#监控和日志)
- [故障排查](#故障排查)
- [升级指南](#升级指南)

---

## 快速开始

### 前置要求

- Rust 1.75+ (推荐使用最新稳定版)
- 对于 Linux: 可选的 `libudev-dev` 和 `pkg-config`

### 5 分钟快速部署

```bash
# 1. 克隆仓库
git clone https://github.com/mcp2everything/mcp2serial.git
cd mcp2serial

# 2. 构建 release 版本
cargo build --release

# 3. 测试运行
./target/release/mcp2serial-rs --version

# 4. 复制到系统路径（可选）
sudo cp target/release/mcp2serial-rs /usr/local/bin/

# 5. 验证安装
mcp2serial-rs --help
```

---

## 构建指南

### 标准构建

```bash
# Debug 构建（快速编译，包含调试信息）
cargo build

# Release 构建（优化性能，生产环境使用）
cargo build --release

# 查看构建产物
ls -lh target/release/mcp2serial-rs
```

### 优化构建

#### 启用 CPU 特定优化

```bash
# 针对当前 CPU 优化（最佳性能，但不可移植）
RUSTFLAGS="-C target-cpu=native" cargo build --release

# 针对现代 x86_64 CPU 优化
RUSTFLAGS="-C target-cpu=x86-64-v3" cargo build --release
```

#### Profile-Guided Optimization (PGO)

```bash
# 步骤 1: 构建带 profiling 的版本
RUSTFLAGS="-Cprofile-generate=/tmp/pgo-data" cargo build --release

# 步骤 2: 运行程序收集 profile 数据
./target/release/mcp2serial-rs --config default &
PID=$!
# 运行一些典型操作...
sleep 10
kill $PID

# 步骤 3: 合并 profile 数据
llvm-profdata merge -o /tmp/pgo-data/merged.profdata /tmp/pgo-data

# 步骤 4: 使用 profile 数据重新构建
RUSTFLAGS="-Cprofile-use=/tmp/pgo-data/merged.profdata -Cllvm-args=-pgo-warn-missing-function" \
    cargo build --release
```

#### 最小二进制体积

```bash
# 编辑 Cargo.toml，添加或修改 [profile.release]
[profile.release]
opt-level = "z"      # 优化体积
lto = true
codegen-units = 1
strip = true
panic = "abort"      # 移除 panic unwinding
```

```bash
# 使用 UPX 进一步压缩
cargo build --release
upx --best --lzma target/release/mcp2serial-rs
```

### 验证构建

```bash
# 检查二进制信息
file target/release/mcp2serial-rs

# 查看依赖的动态库
ldd target/release/mcp2serial-rs  # Linux
otool -L target/release/mcp2serial-rs  # macOS

# 测试运行
./target/release/mcp2serial-rs --version

# 运行集成测试
cargo test --release
```

---

## 多平台部署

### Linux 部署

#### Ubuntu/Debian

```bash
# 安装构建依赖（可选）
sudo apt-get update
sudo apt-get install -y build-essential pkg-config

# 构建
cargo build --release

# 安装到系统
sudo install -m 755 target/release/mcp2serial-rs /usr/local/bin/

# 添加用户到 dialout 组（串口访问权限）
sudo usermod -a -G dialout $USER
# 重新登录使权限生效

# 创建配置目录
sudo mkdir -p /etc/mcp2serial
sudo cp config.yaml /etc/mcp2serial/

# 验证
mcp2serial-rs --version
```

#### 创建 systemd 服务

```bash
# 创建服务文件
sudo tee /etc/systemd/system/mcp2serial.service > /dev/null <<EOF
[Unit]
Description=MCP2Serial Service
After=network.target

[Service]
Type=simple
User=mcp2serial
Group=dialout
ExecStart=/usr/local/bin/mcp2serial-rs --config default
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal
Environment="RUST_LOG=info"

[Install]
WantedBy=multi-user.target
EOF

# 创建服务用户
sudo useradd -r -s /bin/false -G dialout mcp2serial

# 启用并启动服务
sudo systemctl daemon-reload
sudo systemctl enable mcp2serial
sudo systemctl start mcp2serial

# 查看状态
sudo systemctl status mcp2serial

# 查看日志
sudo journalctl -u mcp2serial -f
```

#### Red Hat/CentOS/Fedora

```bash
# 安装依赖
sudo dnf install -y gcc pkg-config

# 其余步骤与 Ubuntu 相同
```

### macOS 部署

#### 通过 Homebrew（推荐）

```bash
# 安装 Rust（如果还没有）
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh

# 构建
cargo build --release

# 安装到用户 bin 目录
mkdir -p ~/bin
cp target/release/mcp2serial-rs ~/bin/
# 确保 ~/bin 在 PATH 中
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc

# 创建配置目录
mkdir -p ~/.mcp2serial
cp config.yaml ~/.mcp2serial/
```

#### 创建 launchd 服务

```bash
# 创建 plist 文件
cat > ~/Library/LaunchAgents/com.mcp2serial.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.mcp2serial</string>
    <key>ProgramArguments</key>
    <array>
        <string>$HOME/bin/mcp2serial-rs</string>
        <string>--config</string>
        <string>default</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>$HOME/Library/Logs/mcp2serial.log</string>
    <key>StandardErrorPath</key>
    <string>$HOME/Library/Logs/mcp2serial.error.log</string>
    <key>EnvironmentVariables</key>
    <dict>
        <key>RUST_LOG</key>
        <string>info</string>
    </dict>
</dict>
</plist>
EOF

# 加载服务
launchctl load ~/Library/LaunchAgents/com.mcp2serial.plist

# 查看状态
launchctl list | grep mcp2serial
```

### Windows 部署

#### PowerShell 脚本安装

```powershell
# 安装 Rust（如果还没有）
# 从 https://rustup.rs 下载并安装

# 构建
cargo build --release

# 创建安装目录
$InstallDir = "$env:LOCALAPPDATA\mcp2serial"
New-Item -ItemType Directory -Force -Path $InstallDir

# 复制二进制文件
Copy-Item target\release\mcp2serial-rs.exe $InstallDir\

# 添加到 PATH
$Path = [Environment]::GetEnvironmentVariable("Path", "User")
if ($Path -notlike "*$InstallDir*") {
    [Environment]::SetEnvironmentVariable(
        "Path",
        "$Path;$InstallDir",
        "User"
    )
}

# 创建配置目录
$ConfigDir = "$env:APPDATA\mcp2serial"
New-Item -ItemType Directory -Force -Path $ConfigDir
Copy-Item config.yaml $ConfigDir\

# 验证
mcp2serial-rs --version
```

#### 创建 Windows 服务

```powershell
# 使用 NSSM (Non-Sucking Service Manager)
# 下载: https://nssm.cc/download

# 安装服务
nssm install mcp2serial "$InstallDir\mcp2serial-rs.exe"
nssm set mcp2serial AppParameters "--config default"
nssm set mcp2serial AppDirectory "$ConfigDir"
nssm set mcp2serial AppEnvironmentExtra "RUST_LOG=info"
nssm set mcp2serial DisplayName "MCP2Serial Service"
nssm set mcp2serial Description "High-performance MCP Serial Service"
nssm set mcp2serial Start SERVICE_AUTO_START

# 启动服务
nssm start mcp2serial

# 查看状态
nssm status mcp2serial
```

### Docker 部署

#### Dockerfile

```dockerfile
# 多阶段构建
FROM rust:1.75-slim as builder

WORKDIR /app

# 安装依赖
RUN apt-get update && \
    apt-get install -y pkg-config && \
    rm -rf /var/lib/apt/lists/*

# 复制源码
COPY Cargo.toml Cargo.lock ./
COPY src ./src

# 构建 release 版本
RUN cargo build --release

# 运行时镜像
FROM debian:bookworm-slim

# 安装运行时依赖
RUN apt-get update && \
    apt-get install -y ca-certificates && \
    rm -rf /var/lib/apt/lists/*

# 复制二进制文件
COPY --from=builder /app/target/release/mcp2serial-rs /usr/local/bin/

# 创建非 root 用户
RUN useradd -r -s /bin/false mcp2serial

# 创建配置目录
RUN mkdir -p /etc/mcp2serial && \
    chown mcp2serial:mcp2serial /etc/mcp2serial

USER mcp2serial

# 暴露配置卷
VOLUME ["/etc/mcp2serial"]

ENTRYPOINT ["/usr/local/bin/mcp2serial-rs"]
CMD ["--config", "default"]
```

#### 构建和运行

```bash
# 构建镜像
docker build -t mcp2serial-rs:latest .

# 运行容器
docker run -d \
    --name mcp2serial \
    --device=/dev/ttyUSB0 \
    -v $(pwd)/config.yaml:/etc/mcp2serial/config.yaml:ro \
    -e RUST_LOG=info \
    mcp2serial-rs:latest

# 查看日志
docker logs -f mcp2serial
```

#### Docker Compose

```yaml
# docker-compose.yml
version: '3.8'

services:
  mcp2serial:
    image: mcp2serial-rs:latest
    build: .
    container_name: mcp2serial
    devices:
      - /dev/ttyUSB0:/dev/ttyUSB0
    volumes:
      - ./config.yaml:/etc/mcp2serial/config.yaml:ro
    environment:
      - RUST_LOG=info
    restart: unless-stopped
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"
```

---

## Claude Desktop 集成

### 配置文件位置

| 操作系统 | 配置文件路径 |
|---------|-------------|
| macOS | `~/Library/Application Support/Claude/claude_desktop_config.json` |
| Windows | `%APPDATA%\Claude\claude_desktop_config.json` |
| Linux | `~/.config/Claude/claude_desktop_config.json` |

### 基本配置

```json
{
  "mcpServers": {
    "mcp2serial": {
      "command": "/usr/local/bin/mcp2serial-rs",
      "args": ["--config", "default"],
      "env": {
        "RUST_LOG": "info"
      }
    }
  }
}
```

### 多配置示例

```json
{
  "mcpServers": {
    "mcp2serial-pico": {
      "command": "/usr/local/bin/mcp2serial-rs",
      "args": ["--config", "Pico"],
      "env": {
        "RUST_LOG": "info"
      }
    },
    "mcp2serial-arduino": {
      "command": "/usr/local/bin/mcp2serial-rs",
      "args": ["--config", "Arduino"],
      "env": {
        "RUST_LOG": "debug"
      }
    }
  }
}
```

### Windows 路径配置

```json
{
  "mcpServers": {
    "mcp2serial": {
      "command": "C:\\Users\\YourName\\AppData\\Local\\mcp2serial\\mcp2serial-rs.exe",
      "args": ["--config", "default"],
      "env": {
        "RUST_LOG": "info"
      }
    }
  }
}
```

### 验证配置

```bash
# 1. 重启 Claude Desktop

# 2. 在 Claude 中测试
# 输入: "列出可用的工具"
# 应该能看到配置的串口命令

# 3. 测试命令执行
# 输入: "设置 PWM 为 50"
```

---

## 配置最佳实践

### 推荐的目录结构

```
Linux/macOS:
/etc/mcp2serial/              # 系统级配置
├── config.yaml               # 默认配置
├── pico_config.yaml          # Pico 专用配置
└── arduino_config.yaml       # Arduino 专用配置

~/.mcp2serial/                # 用户级配置（优先级更高）
└── custom_config.yaml        # 自定义配置

Windows:
%PROGRAMDATA%\mcp2serial\     # 系统级配置
%APPDATA%\mcp2serial\         # 用户级配置
```

### 配置文件模板

#### 生产环境配置

```yaml
serial:
  port: "/dev/ttyUSB0"        # 明确指定端口
  baud_rate: 115200
  timeout: 2.0                # 增加超时时间
  read_timeout: 2.0
  response_start_string: "OK"

commands:
  # 只包含必要的命令
  set_pwm:
    command: "PWM {frequency}"
    need_parse: false
    prompts:
      - "设置 PWM 频率为 {frequency}"

  get_status:
    command: "STATUS"
    need_parse: true
    prompts:
      - "查询设备状态"
```

#### 开发环境配置

```yaml
serial:
  port: "LOOP_BACK"           # 使用虚拟模式
  baud_rate: 115200
  timeout: 1.0
  read_timeout: 1.0
  response_start_string: "OK"

commands:
  # 包含测试命令
  test_echo:
    command: "ECHO {message}"
    need_parse: true
    prompts:
      - "测试回显: {message}"
```

### 安全配置

```yaml
# 限制命令权限
serial:
  port: "/dev/ttyUSB0"
  baud_rate: 115200
  timeout: 1.0
  read_timeout: 1.0
  response_start_string: "OK"

commands:
  # 只暴露安全的读取命令
  read_sensor:
    command: "READ_SENSOR {id}"
    need_parse: true
    prompts:
      - "读取传感器 {id} 的数据"

  # 不包含危险的写入/配置命令
```

---

## 生产环境优化

### 性能调优

#### 1. 系统级优化

```bash
# Linux: 调整串口参数
sudo stty -F /dev/ttyUSB0 115200 cs8 -cstopb -parenb

# 增加串口缓冲区
echo 4096 | sudo tee /sys/class/tty/ttyUSB0/rx_buf_size

# 禁用 USB autosuspend
echo -1 | sudo tee /sys/bus/usb/devices/*/power/autosuspend
```

#### 2. CPU 亲和性

```bash
# 绑定到特定 CPU 核心
taskset -c 0 /usr/local/bin/mcp2serial-rs --config production
```

#### 3. 进程优先级

```bash
# 提高进程优先级
nice -n -10 /usr/local/bin/mcp2serial-rs --config production

# 或在 systemd 服务中
[Service]
Nice=-10
IOSchedulingClass=realtime
IOSchedulingPriority=0
```

### 资源限制

#### systemd 资源控制

```ini
[Service]
# 内存限制
MemoryMax=100M
MemoryHigh=80M

# CPU 限制
CPUQuota=50%

# 文件描述符限制
LimitNOFILE=1024

# 进程数限制
TasksMax=10
```

### 高可用配置

#### 1. 自动重启策略

```ini
[Service]
Restart=always
RestartSec=5
StartLimitInterval=300
StartLimitBurst=5
```

#### 2. 健康检查

```bash
#!/bin/bash
# healthcheck.sh

# 检查进程是否运行
if ! pgrep -x "mcp2serial-rs" > /dev/null; then
    echo "Process not running"
    exit 1
fi

# 检查串口是否可访问
if [ ! -c /dev/ttyUSB0 ]; then
    echo "Serial port not accessible"
    exit 1
fi

# 检查内存使用
MEM_MB=$(pmap $(pgrep mcp2serial-rs) | tail -1 | awk '{print $2}' | sed 's/K//')
if [ $MEM_MB -gt 102400 ]; then  # 100MB
    echo "Memory usage too high: ${MEM_MB}KB"
    exit 1
fi

echo "Health check passed"
exit 0
```

#### 3. 监控脚本

```bash
#!/bin/bash
# monitor.sh

while true; do
    if ! ./healthcheck.sh; then
        echo "Health check failed, restarting service..."
        systemctl restart mcp2serial

        # 发送告警
        curl -X POST https://your-webhook-url \
            -H 'Content-Type: application/json' \
            -d '{"message":"MCP2Serial service restarted"}'
    fi
    sleep 60
done
```

---

## 监控和日志

### 日志配置

#### 1. 日志级别

```bash
# 环境变量控制
export RUST_LOG=debug          # 详细调试信息
export RUST_LOG=info           # 一般信息（推荐）
export RUST_LOG=warn           # 警告和错误
export RUST_LOG=error          # 仅错误

# 模块级别控制
export RUST_LOG=mcp2serial_rs=debug,serialport=info
```

#### 2. 日志格式

```bash
# JSON 格式日志（便于解析）
export RUST_LOG_FORMAT=json

# 紧凑格式
export RUST_LOG_FORMAT=compact

# 完整格式（默认）
export RUST_LOG_FORMAT=full
```

#### 3. 日志轮转

```bash
# 使用 logrotate
sudo tee /etc/logrotate.d/mcp2serial > /dev/null <<EOF
/var/log/mcp2serial/*.log {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    create 0640 mcp2serial mcp2serial
    sharedscripts
    postrotate
        systemctl reload mcp2serial > /dev/null 2>&1 || true
    endscript
}
EOF
```

### 性能监控

#### 1. Prometheus 集成

```rust
// 在 Cargo.toml 中添加
// prometheus = "0.13"

// 在代码中添加 metrics
use prometheus::{Encoder, TextEncoder, Counter, Histogram};

lazy_static! {
    static ref COMMANDS_TOTAL: Counter =
        Counter::new("commands_total", "Total commands").unwrap();
    static ref COMMAND_DURATION: Histogram =
        Histogram::new("command_duration_seconds", "Command duration").unwrap();
}
```

#### 2. 系统指标收集

```bash
#!/bin/bash
# metrics.sh

while true; do
    PID=$(pgrep mcp2serial-rs)

    # CPU 使用率
    CPU=$(ps -p $PID -o %cpu | tail -1)

    # 内存使用
    MEM=$(ps -p $PID -o rss | tail -1)

    # 线程数
    THREADS=$(ps -p $PID -o nlwp | tail -1)

    # 文件描述符
    FDS=$(ls /proc/$PID/fd | wc -l)

    echo "$(date),CPU:${CPU}%,MEM:${MEM}KB,THREADS:${THREADS},FDS:${FDS}" \
        >> /var/log/mcp2serial/metrics.csv

    sleep 60
done
```

---

## 故障排查

### 常见问题

#### 1. 串口访问被拒绝

**症状**: `Permission denied` 错误

**解决方案**:
```bash
# Linux: 添加用户到 dialout 组
sudo usermod -a -G dialout $USER
newgrp dialout  # 立即生效，无需重新登录

# 或临时使用 sudo
sudo /usr/local/bin/mcp2serial-rs

# 检查串口权限
ls -l /dev/ttyUSB0
# 应该显示 crw-rw---- root dialout
```

#### 2. 串口设备未找到

**症状**: `No serial ports available`

**解决方案**:
```bash
# 列出所有串口设备
ls -l /dev/tty*

# 检查 USB 串口
lsusb
dmesg | grep tty

# 手动指定端口
mcp2serial-rs --config <(echo "serial:\n  port: /dev/ttyACM0")
```

#### 3. 配置文件未找到

**症状**: `No valid config file found`

**解决方案**:
```bash
# 检查配置文件位置
find ~ /etc -name "*config.yaml" 2>/dev/null

# 使用绝对路径
mcp2serial-rs --config /path/to/config.yaml

# 创建默认配置
mkdir -p ~/.mcp2serial
cat > ~/.mcp2serial/config.yaml <<EOF
serial:
  port: "LOOP_BACK"
  baud_rate: 115200
  timeout: 1.0
  read_timeout: 1.0
  response_start_string: "OK"
commands: {}
EOF
```

#### 4. Claude Desktop 无法连接

**症状**: MCP 服务器无响应

**解决方案**:
```bash
# 1. 检查二进制文件权限
chmod +x /usr/local/bin/mcp2serial-rs

# 2. 测试命令行启动
/usr/local/bin/mcp2serial-rs --config default

# 3. 检查 Claude Desktop 日志
# macOS
tail -f ~/Library/Logs/Claude/mcp-server-*.log

# Windows
type %APPDATA%\Claude\logs\mcp-server-*.log

# 4. 验证 JSON 配置格式
cat ~/Library/Application\ Support/Claude/claude_desktop_config.json | jq .
```

### 调试技巧

#### 1. 启用详细日志

```bash
RUST_LOG=debug RUST_BACKTRACE=1 mcp2serial-rs --config default 2>&1 | tee debug.log
```

#### 2. 串口监控

```bash
# 监控串口通信
sudo cat /dev/ttyUSB0 | hexdump -C

# 或使用 minicom
sudo minicom -D /dev/ttyUSB0 -b 115200
```

#### 3. strace 追踪

```bash
# Linux: 追踪系统调用
strace -f -e trace=open,openat,read,write -o trace.log \
    mcp2serial-rs --config default
```

#### 4. 性能分析

```bash
# 使用 perf 分析性能
perf record -g ./target/release/mcp2serial-rs --config default
perf report

# 火焰图
perf script | stackcollapse-perf.pl | flamegraph.pl > flamegraph.svg
```

---

## 升级指南

### 从 Python 版本升级

#### 1. 准备工作

```bash
# 备份现有配置
cp ~/.mcp2serial/config.yaml ~/.mcp2serial/config.yaml.backup

# 记录当前 Python 版本的配置路径
python3 -c "import mcp2serial; print(mcp2serial.__file__)"
```

#### 2. 安装 Rust 版本

```bash
# 构建 Rust 版本
cd mcp2serial
cargo build --release

# 测试配置兼容性
./target/release/mcp2serial-rs --config ~/.mcp2serial/config.yaml
```

#### 3. 更新 Claude Desktop 配置

```bash
# 备份配置
cp ~/Library/Application\ Support/Claude/claude_desktop_config.json \
   ~/Library/Application\ Support/Claude/claude_desktop_config.json.backup

# 编辑配置，将 python -m mcp2serial 替换为 mcp2serial-rs
```

#### 4. 验证和测试

```bash
# 1. 重启 Claude Desktop

# 2. 测试基本功能

# 3. 对比性能
time python3 -m mcp2serial --config test  # 旧版本
time mcp2serial-rs --config test          # 新版本
```

### 版本升级流程

```bash
# 1. 停止运行中的服务
sudo systemctl stop mcp2serial

# 2. 备份当前二进制文件
sudo cp /usr/local/bin/mcp2serial-rs /usr/local/bin/mcp2serial-rs.old

# 3. 拉取最新代码
git pull origin main

# 4. 构建新版本
cargo build --release

# 5. 安装新版本
sudo cp target/release/mcp2serial-rs /usr/local/bin/

# 6. 验证版本
mcp2serial-rs --version

# 7. 重启服务
sudo systemctl start mcp2serial

# 8. 检查日志
sudo journalctl -u mcp2serial -f

# 9. 如果有问题，回滚
# sudo cp /usr/local/bin/mcp2serial-rs.old /usr/local/bin/mcp2serial-rs
# sudo systemctl restart mcp2serial
```

---

## 安全建议

### 1. 最小权限原则

```bash
# 创建专用用户
sudo useradd -r -s /bin/false -G dialout mcp2serial

# 设置文件权限
sudo chown mcp2serial:mcp2serial /usr/local/bin/mcp2serial-rs
sudo chmod 750 /usr/local/bin/mcp2serial-rs

# 配置文件权限
sudo chown mcp2serial:mcp2serial /etc/mcp2serial/config.yaml
sudo chmod 640 /etc/mcp2serial/config.yaml
```

### 2. SELinux/AppArmor 配置

```bash
# SELinux 策略（CentOS/RHEL）
sudo semanage fcontext -a -t bin_t /usr/local/bin/mcp2serial-rs
sudo restorecon -v /usr/local/bin/mcp2serial-rs

# AppArmor 配置（Ubuntu）
# 创建 /etc/apparmor.d/usr.local.bin.mcp2serial-rs
```

### 3. 网络隔离

如果通过网络暴露服务，使用防火墙限制访问：

```bash
# 只允许本地访问
sudo ufw deny from any to any port 9000
sudo ufw allow from 127.0.0.1 to any port 9000
```

---

## 支持和贡献

- **问题反馈**: https://github.com/mcp2everything/mcp2serial/issues
- **文档**: https://github.com/mcp2everything/mcp2serial/tree/main/docs
- **社区**: https://github.com/mcp2everything/mcp2serial/discussions

## 许可证

MIT License - 详见 LICENSE 文件

---

**部署完成后的检查清单**:

- [ ] 二进制文件可执行且有正确权限
- [ ] 配置文件在正确位置且格式正确
- [ ] 串口设备可访问（如使用真实硬件）
- [ ] 服务自动启动配置（如需要）
- [ ] 日志系统正常工作
- [ ] Claude Desktop 集成测试通过
- [ ] 性能监控配置（生产环境）
- [ ] 备份和恢复流程已文档化
