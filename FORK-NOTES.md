# Mimi fork notes — Audio 3.1

This repository is an **unofficial fork** of [yuxino/mimi](https://github.com/yuxino/mimi).
It exists for one reason: to publish an Android APK whose Alibaba Cloud real-time speech
recognition model is `qwen-audio-3.1-asr-flash-streaming` instead of
`qwen-audio-3.0-asr-flash-streaming`.

本仓库是 [yuxino/mimi](https://github.com/yuxino/mimi) 的**非官方 fork**，只为发布一个把阿里云
实时语音识别模型从 `qwen-audio-3.0-asr-flash-streaming` 升级到 `qwen-audio-3.1-asr-flash-streaming`
的安卓安装包。

## 出处 / Origin

- Upstream: <https://github.com/yuxino/mimi>
- Base revision: `b7afc0aff115e0109eeac00a6fd4047038e51925` — "release: prepare Mimi 1.7.15"
- License: MIT © 2026 yuxino. The original `LICENSE` file is kept unchanged; see [LICENSE](LICENSE).
- This fork is **not affiliated with or endorsed by** the upstream author.
  非官方修改版，不代表原作者，也不要把它当官方发布。

## 改了什么 / What changed

App/`shared` 源码 4 个文件、9 插入 8 删除 —— 只有模型标识和引用它的字符串/断言：

| 文件 | 改动 |
| --- | --- |
| `shared/mimi-runtime/src/core/protocols/recognition/audio3.rs` | `MODEL` 常量 `3.0` → `3.1`；文档注释一处；2 处测试断言 |
| `shared/mimi-runtime/src/core/services/configuration/tests.rs` | 2 处断言 |
| `android/app/src/main/java/app/yuxino/mimi/android/services/presentation/RuntimeModelNames.kt` | 新增显示名映射 `"qwen-audio-3.1-asr-flash-streaming" -> "Audio 3.1"` |
| `android/app/src/test/java/app/yuxino/mimi/android/provider/runtime/NativeRuntimeJniTest.kt` | 2 处断言 |

协议与端点**未改动**：仍然连接 `wss://dashscope.aliyuncs.com/api-ws/v1/inference`，
`task_group=audio`、`task=asr`，只替换 `model` 字段。没有新增依赖、没有新增网络目标、
没有触碰录制、字幕状态、凭据存储等任何业务逻辑。

构建侧只动了 CI（App 源码与 `shared/` 逻辑之外的打包方式）：

- `.github/workflows/android.yml`：`assembleDebug`/`assembleRelease` 之后多跑一步
  `scripts/android/build-slim-apk.sh debug arm64-v8a`，把 debug APK 里用不上的 ABI 原生库
  摘掉、重新 16 KB 对齐、用 runner 上 Gradle 自己的 debug keystore 重新签名
  （签名必须重签，否则改包会破坏原有签名）。
- `.github/workflows/publish-apks.yml`：把两个安装包作为 Release 附件发布
  （GitHub 的 release 上传只能在 runner 上做，本地网络到 `uploads.github.com` 不通）。

## 下载哪个 / Which APK

**两个包都是 debug 变体，包名都是 `app.yuxino.mimi.android.dev`，因此两个都能和手机上的
官方 Mimi 并存**（并排装，不用卸载、不用重填 API Key）。区别只有体积和 ABI：

| 附件 | 大小 | 打包的 ABI | 适合 |
| --- | --- | --- | --- |
| `mimi-1.7.15-audio3.1-arm64-debug.apk` | 32.8 MB | 仅 `arm64-v8a` | **绝大多数手机，推荐**。省掉两个模拟器 ABI 和 32 位 ARM |
| `mimi-1.7.15-audio3.1-allabi-debug.apk` | 78.6 MB | 四个 ABI 全量 | 模拟器（x86/x86_64）或很老的 32 位手机 |

怎么选：

- **手机装，先顶着用、等上游把 3.0 换成 3.1** → 下那个 32.8 MB 的 `arm64-debug`。
  它和官方版并存，安装后桌面会多一个 Mimi（dev），官方版和配置都还在。
- 只有在模拟器里跑、或者手机是 32 位 ARM（2017 年前的老机器）才需要 78.6 MB 的全 ABI 包。
- 两个包都带调试日志，跑起来比官方 release 版稍慢一点点，功能一致。

想保留官方包名下的安装、又用上 3.1，只能由持有官方签名私钥的人重签，本仓库做不到；
本仓库不提供与官方包名相同的包，就是为了让你们不用卸载、不丢配置。

## 怎么构建 / How these APKs were built

- GitHub Actions，沿用上游自己的 `.github/workflows/android.yml`，`workflow_dispatch`
  触发并勾选 `packages: true`；`scripts/android/` 下的 `strip-abis.py` 与
  `build-slim-apk.sh` 是唯一新增的构建脚本。
- `allabi-debug`：`assembleDebug` 原样产物，四个 ABI
  （`arm64-v8a / armeabi-v7a / x86_64 / x86`）的 `libmimi_android_jni.so` 全量、未 strip 符号。
- `arm64-debug`：同一个 debug APK，删掉 `arm64-v8a` 之外的三份原生库后 16 KB 对齐、
  用 runner 上的 Gradle debug keystore 重签；打包后会断言「只剩一个 ABI」。
- 已核对原生库内容：两个包保留的 ABI 中都只含 `qwen-audio-3.1-asr-flash-streaming`，
  不含 `3.0`。

## 安装注意 / Install notes

- 两个包都不是官方签名，所以都**无法覆盖安装官方版**；能并存是因为包名不同
  （`.dev` 后缀），不是覆盖。
- 因为应用 ID 与官方版不同，**配置与 API Key 需要在新装的那个 App 里重新填一次**
  （阿里云业务空间 ID、API Key、翻译服务 Key 等）；官方版里原有的配置不受影响。
- 卸载 `dev` 版不会影响官方版；卸载官方版才会清掉它自己的配置。

## 免责 / Disclaimer

Provided **as is**, without warranty of any kind, under the upstream MIT license.
Use at your own risk; 仅用于个人测试与验证，请勿当作官方版本分发。
