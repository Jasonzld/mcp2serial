# 贡献指南

感谢您对 MCP2Serial 项目的关注！我们欢迎所有形式的贡献。

## 贡献方式

### 报告问题

如果您发现了 bug 或有功能建议，请：

1. 检查 [Issues](https://github.com/mcp2everything/mcp2serial/issues) 是否已有相同问题
2. 如果没有，创建新 Issue，包含：
   - 清晰的标题和描述
   - 复现步骤
   - 预期行为和实际行为
   - 环境信息（操作系统、Rust/Python 版本等）
   - 相关日志和错误信息

### 提交代码

#### 开发环境设置

**Rust 版本开发**:
```bash
# 安装 Rust
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh

# 克隆仓库
git clone https://github.com/mcp2everything/mcp2serial.git
cd mcp2serial

# 安装开发工具
rustup component add rustfmt clippy

# 构建
cargo build

# 运行测试
cargo test

# 检查代码
cargo clippy
cargo fmt --check
```

**Python 版本开发**:
```bash
# 创建虚拟环境
python3 -m venv venv
source venv/bin/activate  # Linux/macOS
# 或 venv\Scripts\activate  # Windows

# 安装依赖
pip install -e ".[dev]"

# 运行测试
pytest tests/
```

#### 代码规范

**Rust**:
- 遵循标准 Rust 编码风格
- 使用 `cargo fmt` 格式化代码
- 使用 `cargo clippy` 检查代码质量
- 添加适当的文档注释（`///`）
- 为公开 API 编写文档

**Python**:
- 遵循 PEP 8 风格指南
- 使用 type hints
- 编写 docstrings
- 最大行长度 100 字符

#### 提交规范

遵循 [Conventional Commits](https://www.conventionalcommits.org/) 规范：

```
<type>(<scope>): <subject>

<body>

<footer>
```

**类型 (type)**:
- `feat`: 新功能
- `fix`: Bug 修复
- `docs`: 文档更新
- `style`: 代码格式（不影响功能）
- `refactor`: 重构
- `perf`: 性能优化
- `test`: 测试相关
- `chore`: 构建/工具相关

**示例**:
```
feat(serial): add support for custom baud rates

- Allow users to specify any baud rate
- Add validation for common baud rates
- Update configuration schema

Closes #123
```

#### Pull Request 流程

1. **Fork 仓库并创建分支**:
   ```bash
   git checkout -b feature/my-new-feature
   ```

2. **进行更改**:
   - 保持提交粒度合理
   - 编写清晰的提交信息
   - 添加或更新测试
   - 更新相关文档

3. **测试更改**:
   ```bash
   # Rust
   cargo test
   cargo clippy
   cargo fmt

   # Python
   pytest tests/
   ```

4. **提交 Pull Request**:
   - 清晰描述更改内容
   - 链接相关 Issue
   - 确保 CI 通过
   - 等待代码审查

### 改进文档

文档改进同样重要！可以：

- 修正拼写和语法错误
- 改进现有文档的清晰度
- 添加使用示例
- 翻译文档

### 测试

#### 运行测试

**Rust**:
```bash
# 运行所有测试
cargo test

# 运行特定测试
cargo test test_name

# 详细输出
cargo test -- --nocapture

# 集成测试
cargo test --test integration_tests
```

**Python**:
```bash
# 运行所有测试
pytest tests/

# 运行特定测试
pytest tests/test_serial.py

# 带覆盖率
pytest --cov=mcp2serial tests/
```

#### 编写测试

**Rust 示例**:
```rust
#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_config_load() {
        let config = Config::load("config.yaml").unwrap();
        assert_eq!(config.serial.baud_rate, 115200);
    }
}
```

**Python 示例**:
```python
def test_serial_connection():
    """Test serial port connection."""
    conn = SerialConnection()
    result = conn.connect()
    assert result is True
```

### 性能优化

如果您的贡献涉及性能优化：

1. **运行基准测试**:
   ```bash
   ./scripts/run_all_benchmarks.sh
   ```

2. **记录性能数据**:
   - 优化前的指标
   - 优化后的指标
   - 改进百分比

3. **在 PR 中说明**:
   - 优化的具体内容
   - 性能改进数据
   - 可能的权衡

### 添加新功能

在添加重要新功能前，建议：

1. 创建 Issue 讨论设计
2. 等待维护者反馈
3. 达成共识后再开始实现

这样可以避免不必要的工作。

## 代码审查

### 作为提交者

- 耐心等待审查
- 积极回应审查意见
- 不要把审查意见当作批评
- 准备好进行多轮修改

### 作为审查者

- 保持友好和建设性
- 关注代码质量而非个人
- 提供具体的改进建议
- 认可好的做法

## 发布流程

（仅限维护者）

### 版本号规范

遵循 [语义化版本](https://semver.org/):

- **主版本** (MAJOR): 不兼容的 API 变更
- **次版本** (MINOR): 向后兼容的功能新增
- **修订版本** (PATCH): 向后兼容的问题修正

### 发布步骤

1. **更新版本号**:
   ```bash
   # Rust
   # 编辑 Cargo.toml
   version = "0.3.0"

   # Python
   # 编辑 pyproject.toml
   version = "0.1.4"
   ```

2. **更新 CHANGELOG**:
   ```markdown
   ## [0.3.0] - 2024-XX-XX

   ### Added
   - New feature X
   - New feature Y

   ### Changed
   - Improved performance of Z

   ### Fixed
   - Fixed bug in A
   ```

3. **创建 Git 标签**:
   ```bash
   git tag -a v0.3.0 -m "Release version 0.3.0"
   git push origin v0.3.0
   ```

4. **发布**:
   ```bash
   # Rust (crates.io)
   cargo publish

   # Python (PyPI)
   python -m build
   twine upload dist/*
   ```

## 社区准则

### 我们的承诺

为了营造一个开放和友好的环境，我们承诺：

- 使用包容的语言
- 尊重不同的观点和经验
- 接受建设性批评
- 关注对社区最有利的事情
- 对其他社区成员表现出同理心

### 不可接受的行为

- 使用性化的语言或图像
- 人身攻击或政治攻击
- 公开或私下骚扰
- 未经许可发布他人的私人信息
- 其他不道德或不专业的行为

## 提问和讨论

- **一般问题**: 使用 [Discussions](https://github.com/mcp2everything/mcp2serial/discussions)
- **Bug 报告**: 使用 [Issues](https://github.com/mcp2everything/mcp2serial/issues)
- **功能请求**: 使用 [Issues](https://github.com/mcp2everything/mcp2serial/issues) 并打上 `enhancement` 标签

## 认可贡献者

我们使用 [all-contributors](https://allcontributors.org/) 规范来认可所有贡献者，包括：

- 💻 代码
- 📖 文档
- 🐛 Bug 报告
- 💡 想法和建议
- 🤔 回答问题
- ⚠️ 测试
- 🌍 翻译

## 许可证

通过向本项目贡献代码，您同意您的贡献将在 MIT 许可证下发布。

## 联系方式

- **项目主页**: https://github.com/mcp2everything/mcp2serial
- **问题追踪**: https://github.com/mcp2everything/mcp2serial/issues
- **讨论区**: https://github.com/mcp2everything/mcp2serial/discussions

---

再次感谢您的贡献！🎉
