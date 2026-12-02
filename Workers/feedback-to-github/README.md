# Feedback-to-GitHub-Issue Relay (Cloudflare Worker)

用于让「日照金山」桌面小部件在应用内**一键直接提交 GitHub Issue**（无需用户跳转浏览器、无需用户登录 GitHub，也不会在 `.app` 客户端中泄露任何 GitHub Token）。

Cloudflare Workers 免费额度为 **100,000 次请求/天**，完全零成本。

## 3 步部署（约 2 分钟）

### 1. 创建一个仅限本仓库 Issues 权限的 Fine-grained Token
打开 <https://github.com/settings/personal-access-tokens/new>：
- **Repository access**：仅选 `Only select repositories` → `jacolee17/GoldenMountainToken`
- **Repository permissions**：仅开启 `Issues: Read and write`（其他权限全部保持 No access）
- 生成后复制 `github_pat_...`

### 2. 部署 Worker 并写入 Secret
```bash
cd Workers/feedback-to-github
npx wrangler login
npx wrangler secret put GITHUB_TOKEN   # 粘贴上面的 github_pat_...
npx wrangler deploy
```

部署完成后会得到一个 URL，例如：
`https://gmt-feedback-to-github.<your-subdomain>.workers.dev`

### 3. 编译或打包时注入该 URL
```bash
GMT_FEEDBACK_ENDPOINT="https://gmt-feedback-to-github.<your-subdomain>.workers.dev" bash Scripts/package_release.sh
```

之后所有用户点击「提交反馈」都会在 1 秒内直接创建 GitHub Issue 到 `jacolee17/GoldenMountainToken`。
