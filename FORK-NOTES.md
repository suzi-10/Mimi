# Mimi fork notes — Audio 3.1

This repository is an **unofficial fork** of [yuxino/mimi](https://github.com/yuxino/mimi).
It exists for one reason: to build an Android APK whose Alibaba Cloud real-time speech
recognition model is `qwen-audio-3.1-asr-flash-streaming` instead of
`qwen-audio-3.0-asr-flash-streaming`.

本仓库是 [yuxino/mimi](https://github.com/yuxino/mimi) 的**非官方 fork**，只为打一个把阿里云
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

## 怎么构建 / How the APK was built

- GitHub Actions，沿用上游自己的 `.github/workflows/android.yml`，`workflow_dispatch`
  触发并勾选 `packages: true`。
- 产物：`app-debug.apk` —— **debug 签名**，含 `arm64-v8a / armeabi-v7a / x86_64 / x86`
  四个 ABI 的 `libmimi_android_jni.so`，未 strip 符号，约 78 MB。
- 同一份源码的 `assembleRelease` 未签名产物只有约 12 MB，体积差异完全来自 debug 构建
  不做裁剪、四个 ABI 全量打包；功能上没有区别。
- 已核对四个 ABI 的原生库中都只含 `qwen-audio-3.1-asr-flash-streaming`，不含 `3.0`。

## 安装注意 / Install notes

- debug 签名与官方 release 签名不同，**必须先卸载官方 Mimi 才能安装**本包。
- 卸载会清掉 App 内保存的配置与 API Key（阿里云业务空间 ID、API Key、翻译服务 Key 等），
  安装后需要重新填写。除此之外，改动不涉及账号、凭据或用户数据。
- 想保留原有配置，只能由持有官方签名私钥的人重签，本仓库做不到。

## 免责 / Disclaimer

Provided **as is**, without warranty of any kind, under the upstream MIT license.
Use at your own risk; 仅用于个人测试与验证，请勿当作官方版本分发。
