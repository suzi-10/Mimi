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

4 files, 9 insertions, 8 deletions — only the model identifier and the strings/tests that
reference it:

| 文件 | 改动 |
| --- | --- |
| `shared/mimi-runtime/src/core/protocols/recognition/audio3.rs` | `MODEL` 常量 `3.0` → `3.1`；文档注释一处；2 处测试断言 |
| `shared/mimi-runtime/src/core/services/configuration/tests.rs` | 2 处断言 |
| `android/app/src/main/java/app/yuxino/mimi/android/services/presentation/RuntimeModelNames.kt` | 新增显示名映射 `"qwen-audio-3.1-asr-flash-streaming" -> "Audio 3.1"` |
| `android/app/src/test/java/app/yuxino/mimi/android/provider/runtime/NativeRuntimeJniTest.kt` | 2 处断言 |

协议与端点**未改动**：仍然连接 `wss://dashscope.aliyuncs.com/api-ws/v1/inference`，
`task_group=audio`、`task=asr`，只替换 `model` 字段。没有新增依赖、没有新增网络目标、
没有触碰录制、字幕状态、凭据存储等任何业务逻辑。

构建配置只动了 CI：`.github/workflows/android.yml` 增加一步，把 release 包里的
`x86`/`x86_64` 两个模拟器 ABI 摘掉、重新 16 KB 对齐、用 CI 调试密钥签名；
`.github/workflows/publish-apks.yml` 负责把两个安装包作为 Release 附件发布
（上传必须在 GitHub 的 runner 上做）。App 源码与 `shared/` 逻辑未改。

## 下载哪个 / Which APK

两个包功能一样（都是 1.7.15 + Audio 3.1），区别只在**包名和签名**，也就是能不能和
手机上已有的官方 Mimi 共存：

| 附件 | 大小 | 包名 | 签名 | 能跟官方版共存吗 |
| --- | --- | --- | --- | --- |
| `mimi-1.7.15-audio3.1-coexist-debug.apk` | ≈78 MB | `app.yuxino.mimi.android.dev` | CI debug key | **能**。和官方版是两个独立 App，可以并排装，不用卸载、不用重填 API Key |
| `mimi-1.7.15-audio3.1-slim-arm.apk` | ≈13 MB | `app.yuxino.mimi.android` | CI debug key | **不能**。包名与官方版相同，必须先卸载官方 Mimi 才能装 |

怎么选：

- **只想先顶着用、等上游把 3.0 换成 3.1** → 用 `coexist-debug` 那个 78 MB 的。
  它带 `.dev` 包名后缀，跟官方版并存，装完桌面会多一个 Mimi（dev）。代价是体积大、
  带调试日志，跑起来比 release 版稍慢一点点。
- **就是要一个干净的正式包，不介意重新填一次配置** → 用 `slim-arm` 那个 13 MB 的。
  它是 release 变体（R8 压缩、符号已 strip、只保留 `arm64-v8a` + `armeabi-v7a`），
  和官方 GitHub Release 里的构建类型一致，只是签名不同，所以**不能覆盖安装**。

两边都会：卸载/覆盖不了时 Android 会直接报「应用未安装」，这说明你装的是包名冲突的那个。

## 怎么构建 / How these APKs were built

- GitHub Actions，沿用上游自己的 `.github/workflows/android.yml`，`workflow_dispatch`
  触发并勾选 `packages: true`。
- `coexist-debug`：`assembleDebug` 原样产物，四个 ABI
  （`arm64-v8a / armeabi-v7a / x86_64 / x86`）的 `libmimi_android_jni.so` 全量、未 strip 符号。
- `slim-arm`：`assembleRelease` 的未签名产物（约 26 MB，四个 ABI）去掉 `x86`、`x86_64`
  后重新对齐并用 runner 上的 debug keystore 签名。体积差异来自 release 的裁剪与
  去掉两个模拟器 ABI，不涉及任何功能。
- 已核对原生库内容：两个包保留的 ABI 中都只含 `qwen-audio-3.1-asr-flash-streaming`，
  不含 `3.0`。

## 安装注意 / Install notes

- 两个包都是 CI 调试密钥签名，都不是官方 Mimi 的签名，所以都**无法覆盖安装官方版**。
  包名不同的 `coexist-debug` 之所以能装，是因为它是另一个 App，不是覆盖。
- 卸载官方 Mimi 会清掉 App 内保存的配置与 API Key（阿里云业务空间 ID、API Key、
  翻译服务 Key 等），装完需要重新填写；`coexist-debug` 不用走这一步，但它是全新安装，
  配置同样要填一次。
- 想保留原有安装与配置、又用上 3.1，只能由持有官方签名私钥的人重签，本仓库做不到。

## 免责 / Disclaimer

Provided **as is**, without warranty of any kind, under the upstream MIT license.
Use at your own risk; 仅用于个人测试与验证，请勿当作官方版本分发。
