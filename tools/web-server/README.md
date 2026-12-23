# 缚风行 Web 构建与部署

在仓库根目录打开 Windows PowerShell 5.1 或 PowerShell 7，准备 Godot 4.8 stable Standard 控制台程序。下面的路径按本机示例填写，输出目录需为空或尚未创建。

```powershell
$G = (Resolve-Path ../../Gogot/Godot_v4.8-stable_win64_console.exe).Path
./tools/build-web.ps1 -Godot $G -Destination work/webbuild/release
& ./work/webbuild/release/local/FufengXing.exe --no-browser
```

浏览器访问 <http://127.0.0.1:18756/>。省略 `--no-browser` 可自动打开浏览器。关闭启动窗口或按 Ctrl+C 退出。端口被占用时启动器报错退出，可用 `--port 18757` 指定端口，或用 `--port 0` 临时分配端口。换端口会切换存档所用的浏览器源。

## 构建选项

- `-SiteOnly` 只输出静态站。完整构建使用 Windows 的 .NET Framework 4.x C# 编译器生成本机启动器，游玩时无需 Godot、Node.js 或 Python。
- 为减小字体体积，可在构建机准备 Python 3.11+、Windows 的 `py` 和 fontTools。下面的命令将依赖限制在工程临时目录，构建脚本也会识别现有的 Python 包。找不到工具时保留完整字体。检测到工具但字体校验失败时停止构建。

  ```powershell
  py -3 -m pip install --target work/webbuild/lib fonttools==4.69.1
  ./tools/build-web.ps1 -Godot $G -FontToolsPath work/webbuild/lib -Destination work/webbuild/small
  ```
- 首次构建优先使用 `work/webbuild/web_nothreads_release.zip` 或 Godot 已安装的同名模板。两者皆无时，脚本用 `curl.exe` 下载 [Godot 官方 4.8 stable Standard 模板包](https://downloads.godotengine.org/?version=4.8&flavor=stable&slug=export_templates.tpz&platform=templates) 中的对应字节段。网络不支持 Range 时，可从同一包提取 `templates/web_nothreads_release.zip` 放入上述工程缓存。脚本会校验模板 SHA-256。

  ```text
  db4f4b1b66353f7e33e0f190dc2e608e50970a1995e8ad9628e8d2852e57105a
  ```

## 两种交付目录

1. 将 `site/` 内的全部文件原样上传到静态服务器，可放在根目录或子目录。以带结尾斜线的 URL 或 `index.html` 打开。对外部署使用 HTTPS。保留 `art/`、`licenses/` 和所有分块。更新时整套替换，避免缓存旧的 HTML 或 JS。服务器按正常类型返回 HTML、CSS、JS、图片和字体，`.bin` 可用 `application/octet-stream`。请勿把 `engine-*.bin` 标记为 HTTP gzip 编码，浏览器脚本会解压并提供 `application/wasm`。无需 COOP、COEP 或服务端代码。
2. 将 `local/` 单独压缩供 Windows 玩家下载，解压后双击 `FufengXing.exe`。程序只监听本机 IPv4 回环地址，提供构建时记录的文件，只读取 `site/`。不要单独替换本机包的网页目录，启动器内嵌的文件清单需要和网站版本相符。

使用支持 WebGL 2、WebAssembly、DecompressionStream 的现代浏览器。直接使用 `file://` 无法加载。存档随浏览器和站点源保存，清除站点数据会丢失进度。

## 构建细节与复核

脚本重新复制源项目到 `work/webbuild/` 下的独立目录，跳过 `.godot/`，保留原 Windows 预设和游戏资源。它使用单线程 Web Release，排除测试资源和三个已停用的旧音轨。字体子集按源码和场景中的字符生成，子集保留原版权和许可信息。舞台背景导入后，脚本逐像素核对 WebP 与 Godot 纹理，像素相同才用原 WebP 替换重复编码的数据。未能匹配的纹理会沿用 Godot 导入结果。

构建脚本校验 Godot 原版加载器后，在输出的 `index.js` 里接入 `parts.js`。引擎使用单个 gzip 文件，资源包按 10 MiB 分块，三路下载写入同一缓冲区，进度按分块字节汇总。HTTPS 或回环地址下校验每块的 SHA-256。下载失败最多再试两次。脚本限制每个成品文件不超过 16 MiB。直接从编辑器导出 Web 预设会跳过这些步骤和网页资源复制，交付请使用构建脚本。

验收时在无缓存浏览器确认加载进度、中文标题、开局和背景、声音、刷新后的存档恢复，再将站点放到子目录验证相对路径。升级引擎时需核对官方模板、加载器接口和 GST2 纹理结构。
