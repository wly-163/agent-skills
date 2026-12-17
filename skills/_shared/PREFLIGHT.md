# Shared Environment Pre-flight

执行前按顺序检查环境，首个失败即停下帮用户修复。

- **Node.js >= 18** — `node -v`；未安装请从 https://nodejs.org/ 安装 LTS。
- **npx 可用** — `npx --version`。
- **fast-nexus / gitnexus** — 运行 `fast-nexus --version` 与 `gitnexus --version`，缺失时按官方包说明安装：

```bash
npm install -g fast-nexus gitnexus
```

> 若组织有内网 npm 镜像，请使用自己的镜像源；仓库不包含任何内部镜像地址。
