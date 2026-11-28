# Hyprvoice

Local dictation for Hyprland on Wayland: hold a key, speak, read the preview, and the text lands in the focused field. Streaming X-ASR recognition and offline refinement run on your machine, recordings are not uploaded, and your Fcitx pinyin input method stays exactly as it is. No discrete GPU is needed: recognition uses CPU int8 models, downloaded separately (~271 MB: 134 MB streaming + 136 MB offline + 0.6 MB Silero VAD). Releases are source-only — clone the release tag, run `bash scripts/install.sh`, run `bash scripts/fetch-models.sh` to download and check the models, then point `scripts/configure.py` at them. Project page: <https://hyprvoice.liufeng.me>. GPL-3.0.

以下各节为中文说明。

当前版本 **0.4.0**（2026-11-24）。更新内容及验证范围见 [版本说明](docs/release-notes.md)。

从应用启动器打开 HyprVoice，程序会留在系统托盘。重复打开会复用同一实例。托盘菜单可以切换极简或详细模式、打开设置和退出。F8 在程序运行后控制听写。

本版同时保留英文长录音尾句恢复与逐样本退化检查；实际收益与限制见 [验证记录](docs/late-tail-verification.md)。本轮安装与回退见 [交付记录](docs/result-review/installation.md)。
项目网站：<https://hyprvoice.liufeng.me>。运行 `hyprvoice --version` 查看程序版本；语音库与构建时不一致时，
这条命令会直接写出原因和“重新构建并安装”的修复方向，不必等到录音被拒绝才发现。
正式发布提供源码包和 SHA256 校验和。识别模型需另行下载。 [下载 0.4.0](https://github.com/mainliufeng/hyprvoice/releases/tag/v0.4.0)

独立的 Hyprland 语音输入工具。保留现有 Fcitx 拼音，用快捷键录音，通过悬浮条预览，最终粘贴到应用。
构建与运行不依赖 `voice-input`、Fcitx 开发库或 `vinput-registry`。本地模型文件可复用现有下载。旧项目移植的辅助代码已移除，独立实现范围见 [实现说明](docs/independent-implementation.md)。
本仓库原先位于 Mobius 单仓库的 `apps/hyprvoice/`，拆分时把该路径的提交历史一并迁移过来；GPL-3.0，见 [LICENSE](LICENSE) 与 [NOTICE](NOTICE)。

## 能力与边界

- 同一快捷键轻按切换录音、按住说话；停止、取消和原文提交。
- 固定 X-ASR 中英流式模型＋离线二次精修，热词、Silero VAD 无语音拒绝、长录音保护。
- 本地听写无需网络；可选 OpenAI 兼容接口提供纠错、整理和翻译。
- 默认极简模式直接输出一份本地识别结果。开启设置中的「详细模式」后，再使用 F9 口述修改、手动编辑或查看两次识别的差异。
- 录音异常后收尾已有有效音频，失败时保留最后预览；恢复结果标记可能不完整，等待确认。
- 详细模式下，实时与精修识别只有不同片段显示可点标记，可就地选择实际来源候选；文字处理差异单独查看。
- 默认自动提交普通听写。录音期间切换窗口则保留结果，返回原窗口手动提交。
- 非抢焦点的 GTK4 layer-shell 悬浮条；普通应用 Ctrl+C/V，配置中的终端 Ctrl+Shift+C/V。

实时文字显示在悬浮条，最终一次上屏。没有输入框内预编辑。可选的 [前文辅助](docs/context.md) 通过无障碍接口读取当前输入框的光标前文，覆盖范围取决于应用。
可核验的编辑器会检查同窗口控件、光标、选区和内容变化；无法提供编辑器信息的应用只核验原窗口，不能检测该窗口内光标或控件变化。如果录音时需要编辑，关闭 `auto_commit`，完成后明确选择插入位置。
语音修改始终需要确认，不会将修改要求当成正文输入。LLM 失败时普通听写保留识别文字，语音修改保留上一版正文。

剪贴板只处理 UTF-8 文本。默认将结果留在剪贴板；`clipboard_restore` 的延迟恢复是尽力而为，应用粘贴没有完成回执。
F9 仅修改本次结果，不读取应用选区作为修改对象。键盘输入、应用窗口和复制能力必须可用。
终端仍受原窗口与位置核验边界限制；输入命令前请检查正文。

## 构建

本机需要 C++20、CMake、GTK4、gtk4-layer-shell、PipeWire、AT-SPI、libcurl、sherpa-onnx C API、wl-clipboard、hyprctl。
Arch 可用对应软件包 `gtk4 gtk4-layer-shell pipewire at-spi2-core curl sherpa-onnx wl-clipboard cmake`。
JSON 依赖固定为 nlohmann/json 3.11.3 单文件版，随源码提供并保留 MIT 许可。

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j2
ctest --test-dir build --output-on-failure
```

系统升级 `sherpa-onnx` 后，用新版本源码重新构建、测试并更新已安装程序。跟踪主分支的 Git 检出可以 `git pull --ff-only`；固定版本标签和源码包请下载较新的正式源码并在新目录构建，不在原目录直接 pull。
安装后退出当前 HyprVoice，再从启动器打开。使用 systemd 托管时，重新加载用户单元后重启 `hyprvoice.service`。`hyprvoice --version` 在语音库不一致时会直接写明要重新构建。只重建旧检出会漏掉
已合入的修复。程序会在传入模型配置前核对构建时与运行时的语音库版本；
版本变化时拒绝加载并提示重新构建，避免 C API 结构布局变化被误报成模型不可用。
本机 2.0.0 升级后的修复与安装核验见 [2026-10-31 修复记录](docs/local-model-repair-20261031.md)。

## 配置真实模型

只支持以下两套 transducer 文件名，其他模型不能直接替换。模型来自 [X-ASR](https://github.com/Gilgamesh-J/X-ASR) 的 sherpa-onnx 导出（Apache-2.0），更多模型见 [sherpa-onnx 模型文档](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/index.html)。模型文件不在源码包或 Release 里，`scripts/configure.py` 会逐个核对文件名，缺文件直接报 `missing model file`，不会写出半份配置。
下载量可以预期：流式 int8 归档 134 MB、离线 int8 归档 136 MB、`silero_vad.onnx` 0.6 MB，合计约 271 MB（sherpa-onnx 发布页，2026-11-26 核对）。识别使用 CPU 版 sherpa-onnx 与 int8 模型，构建依赖里没有 CUDA 或显卡驱动；实际速度取决于 CPU。
最省事的做法是在仓库根目录运行 `bash scripts/fetch-models.sh`：默认下载到 `~/.local/share/hyprvoice/models`，解压并核对每个必需文件；装了 `python-sentencepiece` 时顺带生成 `bpe.vocab`，最后打印下一步的 `configure.py` 命令。可重复运行，已下载的归档与已解压的目录会跳过；缺 `sentencepiece` 时以退出码 2 停下并给出安装命令，装好后重跑即可补齐词表。要换目录或用自己的模型副本时用下面的手动步骤，也可以把目录作为第一个参数传给脚本。
先确认自己的模型目录和 Silero VAD 文件；可保留已下载的模型，也可复制到 `~/.local/share/hyprvoice/` 后使用。
不跑脚本时，直接从 sherpa-onnx 发布页下载这两套模型和 VAD（2026-11-27 核对，返回体积与上面一致；解压出的目录名等于归档名去掉 `.tar.bz2`）：

```bash
M=https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models
mkdir -p ~/.local/share/hyprvoice/models
cd ~/.local/share/hyprvoice/models
curl -LO "$M/sherpa-onnx-x-asr-960ms-streaming-zipformer-transducer-zh-en-punct-int8-2026-06-05.tar.bz2"
curl -LO "$M/sherpa-onnx-x-asr-zipformer-transducer-zh-en-punct-int8-2026-06-03.tar.bz2"
tar xf sherpa-onnx-x-asr-960ms-streaming-zipformer-transducer-zh-en-punct-int8-2026-06-05.tar.bz2
tar xf sherpa-onnx-x-asr-zipformer-transducer-zh-en-punct-int8-2026-06-03.tar.bz2
curl -LO "$M/silero_vad.onnx"
```

```bash
python3 scripts/configure.py \
  --streaming ~/.local/share/hyprvoice/models/sherpa-onnx-x-asr-960ms-streaming-zipformer-transducer-zh-en-punct-int8-2026-06-05 \
  --offline ~/.local/share/hyprvoice/models/sherpa-onnx-x-asr-zipformer-transducer-zh-en-punct-int8-2026-06-03 \
  --vad ~/.local/share/hyprvoice/models/silero_vad.onnx
build/hyprvoice doctor
build/hyprvoice serve
```

两个归档只含 `bpe.model`，`configure.py` 还要求同目录的 `bpe.vocab`；缺它会报 `missing model file`。`scripts/fetch-models.sh` 在装了 SentencePiece 绑定时会自动生成；手动下载时用 SentencePiece 从 `bpe.model` 生成（Arch 包 `python-sentencepiece`），命令见项目站安装区「配置识别模型」一节：<https://hyprvoice.liufeng.me/#setup>。

已有热词文件时可选 `--hotwords ~/.config/hyprvoice/hotwords.txt`。每行一个词，可写 `Hyprland:5.0`；UTF-8，支持 `#` 注释。配置存在时脚本拒绝覆盖。
`hyprvoice init` 仅生成默认配置，不下载或伪造模型；使用前必须核对里面的实际路径。
`HYPRVOICE_CONFIG=/绝对路径/config.json` 可以隔离配置和测试。

### 文本处理（可选）

在配置里填 `llm` 段。`model` 留空就等于没有配置文本处理，需要时会提示“文本处理模型未配置”，不会静默跳过。

| 字段 | 说明 |
|---|---|
| `base_url` | OpenAI 兼容根地址；程序自己拼 `/chat/completions`，不要把这段路径写进去 |
| `model` | 模型名；留空即未配置 |
| `api_key_env` | 从哪个环境变量读密钥，默认 `HYPRVOICE_API_KEY`；密钥不要写进 `config.json` |
| `timeout_seconds` | 1..60，默认 15；接口慢的服务商可以调大 |
| `allow_http` | 默认 false，只接受 HTTPS；只有可信的本地服务才设 true |

密钥可以写在与 `config.json` 同目录的 `llm.env`（默认 `~/.config/hyprvoice/llm.env`，权限 600），格式为 `HYPRVOICE_API_KEY=你的密钥`。程序优先使用启动时继承的变量，否则只从该文件读取所配置的密钥，不执行 shell 语句。由 systemd 托管时，默认路径下的文件也由服务加载，修改后需重启服务。

常用地址：DeepSeek `https://api.deepseek.com/v1`、OpenAI `https://api.openai.com/v1`、本地 Ollama `http://127.0.0.1:11434/v1`（同时设 `allow_http: true`）。换服务商只改 `base_url` 和 `model`。

场景提示词位于 `prompts`，**键名就是场景名**；自己加一个键（例如 `polish`）后 `hyprvoice scene polish` 就能用。`scene` 是运行时状态，`hyprvoice scene` 不写回配置，重启服务回到配置里的值（`backend` 相反，切换成功后会保存）。

极简模式（`detailed_review=false`，旧配置缺省也是此模式）不使用文字场景、前文辅助或大模型。双识别时优先使用通过覆盖检查的离线精修；本次离线解码失败或裁掉太多字则保留流式结果。位置不安全、录音中断、语音检测未确认等情况仍不自动粘贴。切回详细模式（`detailed_review=true`）后继续使用原有场景、前文和编辑设置。详细模式内默认 `scene=raw`、`context.enabled=false`，普通听写不调用大模型。启用纠错／整理／翻译或指令模式会发送本次转录与选中文字；启用前文辅助还会发送当前输入框光标前最多 1024 个字符（可设置 1..2048）。不再缓存不同窗口的最近提交记录，不发送录音。转录和前文不写入持久日志；本地 CLI `status` 会返回本次转录与实际使用的前文，回到待机时清除前文。文本处理失败保留识别原文并等待用户确认，不自动插入失败后的替代结果。

## 日常运行

本机已按用户要求安装，当前状态和快捷键见 [安装记录](docs/installation.md)。下面是其他机器的通用安装步骤。

```bash
bash scripts/install.sh
```

配置本地模型后，从应用启动器打开 **HyprVoice**。HyprVoice 会留在系统托盘，重复打开仍使用同一实例。托盘菜单可切换极简／详细模式、打开现有设置窗口或退出；没有托盘组件时可运行 `hyprvoice settings` 和 `hyprvoice quit`。

安装脚本写入程序、应用启动器和可选的 systemd 用户服务，不启用自启，也不修改 Fcitx 或 Hyprland。脚本先打印本次构建的源码提交；检出落后于上次 fetch 记录的 `origin/main` 时会提示先 `git fetch && git pull --ff-only`（源码包没有 `.git`，显示 commit unknown），装完再打印 `hyprvoice --version` 的实际输出。
程序装到 `~/.local/bin`，而 Arch 默认 PATH（`/etc/profile` 只追加 `/usr/local/bin`）不含这个目录：新开终端里 `hyprvoice` 报 command not found 时，把 `export PATH="$HOME/.local/bin:$PATH"` 写进 shell 配置，或在当前会话先执行一次。安装脚本在 PATH 里找不到该目录时会自己提示这一行。

需要登录后自动常驻时，使用 `graphical-session.target` 管理会话的桌面可在会话内导入环境并启用服务。

```bash
systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE DISPLAY
systemctl --user daemon-reload
systemctl --user enable --now hyprvoice.service
```

会话启动时应先导入对应的 Wayland 和 Hyprland 环境。未使用这个 systemd 目标的会话可以在合成器启动项中运行 `~/.local/bin/hyprvoice serve`（hyprlang 中为 `exec-once = ~/.local/bin/hyprvoice serve`）。Cornice Shell-only 可直接使用应用启动器和其托盘组件，登录自启同样可交由当前 Wayland 会话。选择一种自启方式。退出托盘会结束当前实例，启用自启的实例会在下次登录时重新启动。

从旧版升级时，手动运行的旧实例应在替换程序前用旧版 `hyprvoice quit` 退出，安装后再从启动器打开。由用户服务运行的旧实例应在安装后执行 `systemctl --user daemon-reload` 和 `systemctl --user restart hyprvoice.service`。旧实例仍在运行时，新版 F8 保持无动作。曾自己配置 `hyprvoice.socket` 的用户可用 `systemctl --user disable --now hyprvoice.socket` 停用该单元；热键中如果写了启动服务的命令，请换成下方示例。

Lua 配置使用 `config/hyprvoice.lua` 的绑定；仍使用 hyprlang 时参考 `config/hyprvoice.conf`。二者选一，根据自己的配置合并。示例按用户安装路径 `~/.local/bin/hyprvoice` 配置，使用其他安装路径时改为相应的命令。
[Hyprland 官方绑定文档](https://wiki.hypr.land/Configuring/Basics/Binds/)。
快捷键在 Hyprland 中配置，每条绑定调用一条 CLI 命令，所以可以更换按键。“轻按切换＋按住说话”由同一个键的 `press` 和 `release` 配合完成。F8 仅控制已运行的 HyprVoice；启动前或退出后按 F8 没有动作。两个示例文件等价，改完执行 `hyprctl reload` 即可。
悬浮窗使用“录音快捷键／指令快捷键”的通用动作提示，不自动读取外部绑定或假定实际按键是 F8/F9。自定义场景在悬浮窗中直接显示 `prompts` 的键名，内置场景仍显示中文标签；场景名须非空，提示词须为字符串。

| 按键示例 | 动作 |
|---|---|
| F8 | 轻按开始／结束，按住说话后松开结束 |
| F9 | 对当前待确认正文口述修改要求，松开处理（无需应用选区） |
| Super+Alt+Enter | 提交处理结果 |
| Super+Alt+O | 提交识别原文 |
| Super+Alt+Escape | 取消当前会话 |
| Super+Alt+1 / 2 / 3 / 4 | 原文／纠错／整理／英文翻译 |

文字处理失败后可以点击“再试一次”或运行 `hyprvoice retry`，无需重新录音。普通听写重试复用原转录、场景及已读取前文，失败保留识别文字；当前正文的语音修改重试复用原正文和修改要求，失败保留当前正文，绝不把修改要求输入到应用。重试结果始终等待用户确认。修改录音中取消只退出修改，保留正文；明确放弃整轮使用 `discard`。详见 [语音修改契约](docs/voice-revision/contract.md)。

语音结果界面操作见 [结果界面](docs/result-input-flow.md)，Chromium 网页输入支持见 [浏览器输入](docs/browser-input.md)。同窗口控件、光标、选区和内容保护，以及 CLI 位置确认协议见 [目标保护说明](docs/target-protection.md)。默认纠错／整理的保真边界与合成用例见 [策略验证](docs/fidelity-verification.md)。

CLI 同样支持 `start stop toggle press release command command-release revise undo-revision edit-result discard cancel retry commit raw review confirm TOKEN copy status scene NAME backend fun|x-asr quit`。空闲时用 `hyprvoice settings` 打开轻量设置窗口，用 `hyprvoice diagnose` 做不录音、不联网的本地诊断；详见 [设置与诊断](docs/settings-and-diagnostics.md)。更新前保留当前程序和配置，切换及回退步骤见 [迭代切换方案](docs/iteration-installation-rollback-plan.md)。
运行 `doctor` 后还应核对麦克风静音状态；程序不自动取消你的麦克风静音，也不修改默认音频设备。

替换旧语音工具时停用旧 Vinput 插件和旧语音后台，保留 Fcitx 拼音。验证新工具在你的日常应用中可用后再切换，避免两套快捷键同时录音。

## 模块

`src/app.*` 为会话与悬浮界面；`audio.*` 获取 PipeWire 音频；`asr.*` 连接模型，`speech.*` 检测人声并规划长录音任务，`transcript_text.*` 拼接识别文字；
`rewrite.*` 为文本处理；`desktop.*` 为 Hyprland 窗口与剪贴板上屏；`config.*` 和 `process.*` 为配置与进程调用。
常驻程序通过同用户 Unix socket 接收控制命令。没有自定义输入法协议、插件加载框架、模型市场、数据库或跨桌面适配。

## 验证

```bash
hyprvoice transcribe /绝对路径/mono-16khz.wav
hyprvoice replay /绝对路径/manifest.jsonl > results.jsonl
```

重放清单每行包含 `id` 和 `audio`（或 `wav`）；相对音频路径相对于清单所在目录。读取失败输出 `error` 并最终返回非零。
`transcribe` 和 `replay` 调用正式识别代码，不录音、不上屏、不调用 LLM。现有语音测试清单可以直接重放。
本应用自带独立评分器与公开测试清单，录音准备及许可见 [测试集说明](tests/fixtures/README.md)。
具体实际结果和未验证范围见 [验收记录](docs/verification.md)。

本机与 Qwen3-ASR 0.6B/1.7B、Fun-ASR-Nano 的真实对比，以及 ASR＋DeepSeek 工作流的分开评分见 [2026-10-04 笔记本测评](docs/benchmark-20261004.md)。采样、前文条件与复现方式见 [benchmark 协议](docs/benchmark-protocol.md)。

新版悬浮窗的文字、布局、长文本滚动和真实按钮验收见 [界面精修记录](docs/ui-refresh.md)。

连续录音、弱音首尾被精修裁掉，以及语音检测误判后清空预览的问题与实测见 [丢段修复记录](docs/continuous-recording-fix.md)。若显示“语音检测未确认讲话”，已有长句会保留供确认，自动插入暂停；可点击“插入文字”或取消。

## 可选 Fun-ASR-Nano 后端

`./scripts/install.sh --with-fun` 额外编译 CPU worker 并安装经过 SHA256 验证的模型。普通安装不下载 Fun；首次 Fun 安装约需 1.3 GB 模型空间。默认仍为 X-ASR。

服务运行时执行 `hyprvoice backend fun`，等 `hyprvoice status` 显示 `phase: idle`、`backend: fun` 后即可使用原来的 F8/F9。切回执行 `hyprvoice backend x-asr`。模型加载成功后保存选择，下次启动仍使用所选后端；失败保留之前的后端。录音或存在待确认结果时拒绝切换。`hyprvoice doctor` 只检查当前所选后端需要的资产。可调项：`fun.threads`（1..64，解码线程）和 `fun.timeout_seconds`（5..600，默认 120，不含首次加载）。

Fun 使用独立 FSMN VAD，结束录音后识别完整语音段；录音时显示时长和音量，**不提供逐字预览**。最终预览、输入框前文、DeepSeek、取消和上屏继续走同一链路。后端失败时显示错误并保留输入框内容，不自动换模型或插入文字。具体安装、参数和真实验收见 [Fun 后端说明](docs/fun-backend.md)。

## Cornice Agent 桌面

Cornice 多 seat 特性分支的 F8 输入路由、只读边界及隔离验证见
[多 seat 语音输入](docs/cornice-seats.md)。

当前结果语音修改的状态/UI接口与待确认边界见 [语音修改契约](docs/voice-revision/contract.md)。
识别保留、来源候选、编辑草稿与本轮验收边界见 [结果检查](docs/result-review.md)。
