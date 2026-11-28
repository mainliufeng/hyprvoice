#!/usr/bin/env bash
# 下载 hyprvoice 需要的三个模型文件，解压并核对必需文件。
# 不改配置；成功后会打印下一步要执行的 scripts/configure.py 命令。
#
# 用法：bash scripts/fetch-models.sh [目标目录]
# 默认目标目录 ${XDG_DATA_HOME:-$HOME/.local/share}/hyprvoice/models。
# 可重复运行：已下载的归档不再重下，已解压的目录不再解开。
set -euo pipefail

origin="${HYPRVOICE_MODEL_ORIGIN:-https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models}"
dest="${1:-${XDG_DATA_HOME:-$HOME/.local/share}/hyprvoice/models}"

streaming="sherpa-onnx-x-asr-960ms-streaming-zipformer-transducer-zh-en-punct-int8-2026-06-05"
offline="sherpa-onnx-x-asr-zipformer-transducer-zh-en-punct-int8-2026-06-03"
vad="silero_vad.onnx"

streaming_files=(encoder.int8.onnx decoder.onnx joiner.int8.onnx tokens.txt bpe.model)
offline_files=(encoder-epoch-99-avg-1.int8.onnx decoder-epoch-99-avg-1.onnx joiner-epoch-99-avg-1.int8.onnx tokens.txt bpe.model)

app_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

mkdir -p "$dest"
cd "$dest"

fetch() {
  local name="$1"
  if [[ -s $name ]]; then
    printf 'fetch-models: 已有 %s，跳过下载\n' "$name"
    return
  fi
  printf 'fetch-models: 下载 %s\n' "$name"
  # -f 让 404 直接失败，避免把错误页当成模型留在磁盘上；
  # 传输中断时 curl 返回非零，文件会是残缺的，下面的 tar 或体积核对会拦下来。
  curl -fL --retry 2 --retry-delay 2 -o "$name.part" "$origin/$name"
  mv "$name.part" "$name"
}

fetch "$streaming.tar.bz2"
fetch "$offline.tar.bz2"
fetch "$vad"

for name in "$streaming" "$offline"; do
  if [[ -d $name ]]; then
    printf 'fetch-models: 已有解压目录 %s，跳过解压\n' "$name"
    continue
  fi
  printf 'fetch-models: 解压 %s.tar.bz2\n' "$name"
  tar xf "$name.tar.bz2"
done

missing=0
check_files() {
  local dir="$1"
  shift
  for file in "$@"; do
    if [[ ! -f $dir/$file ]]; then
      printf 'fetch-models: 缺少 %s/%s（归档可能不完整，删掉对应 .tar.bz2 与目录后重跑）\n' "$dir" "$file" >&2
      missing=1
    fi
  done
}
check_files "$streaming" "${streaming_files[@]}"
check_files "$offline" "${offline_files[@]}"

vocab_blocked=0
# 两个归档只带 bpe.model；configure.py 要求同目录的 bpe.vocab。
if python3 -c 'import sentencepiece' >/dev/null 2>&1; then
  for name in "$streaming" "$offline"; do
    [[ -f $name/bpe.vocab ]] && continue
    printf 'fetch-models: 生成 %s/bpe.vocab\n' "$name"
    ( cd "$name" && python3 - <<'PY'
from sentencepiece import SentencePieceProcessor

model = SentencePieceProcessor(model_file="bpe.model")
with open("bpe.vocab", "x", encoding="utf-8") as vocab:
    for index in range(model.get_piece_size()):
        vocab.write(f"{model.id_to_piece(index)}\t{model.get_score(index):.9g}\n")
PY
    )
  done
else
  for name in "$streaming" "$offline"; do
    [[ -f $name/bpe.vocab ]] || vocab_blocked=1
  done
fi

if [[ $missing -ne 0 ]]; then
  printf 'fetch-models: 模型文件不完整，未完成。\n' >&2
  exit 1
fi

if [[ $vocab_blocked -ne 0 ]]; then
  cat >&2 <<EOF
fetch-models: 模型已下载，但缺少 bpe.vocab（归档里没有这个词表），脚本无法生成。
  安装 SentencePiece 的 Python 绑定后重跑本脚本即可，已下载的文件不会重复下载：
    Arch: sudo pacman -S python-sentencepiece
    其他: python3 -m pip install sentencepiece
EOF
  exit 2
fi

cat <<EOF
fetch-models: 模型已就绪：$dest

下一步（在 hyprvoice 仓库根目录执行，然后按提示从应用启动器打开 HyprVoice）：
  python3 scripts/configure.py \\
    --streaming $dest/$streaming \\
    --offline $dest/$offline \\
    --vad $dest/$vad
  hyprvoice doctor
EOF
