#!/usr/bin/env bash
# 用語集をプロンプトに差し込んで翻訳する（LLM系エンジン: ollama / openai 等でのみ有効）
#   bash scripts/translate_with_glossary.sh <PDF> <出力ディレクトリ> [用語集ファイル]
# 用語集ファイルは templates/03-用語集.md の形（Markdown の表）。
#   「## 訳さない語」の表の1列目       → 原文のまま残す語
#   「## 訳語を固定する語」の表の1・2列目 → 原語 -> 訳語
#   「例）」で始まる行・見出し行・空の行は読みません。
# 差し込む内容だけを見るとき: DRY_RUN=1 bash scripts/translate_with_glossary.sh x.pdf out
set -euo pipefail
PDF="${1:?PDFを指定してください}"
OUT="${2:?出力ディレクトリを指定してください}"
GLOSSARY="${3:-templates/03-用語集.md}"
PDF2ZH="${PDF2ZH:-.venv/bin/pdf2zh}"
SERVICE="${SERVICE:-ollama}"

[ -f "$GLOSSARY" ] || { echo "用語集がありません: $GLOSSARY"; exit 1; }

# 表の行から列を取り出す。節（## 見出し）で読み分ける
rows() {  # $1 = 節の見出し, $2 = 何列目まで使うか(1 or 2)
  awk -v sec="$1" -v ncol="$2" '
    /^## / { insec = (index($0, sec) > 0); next }
    insec && /^\|/ {
      n = split($0, c, "|")
      a = c[2]; b = c[3]
      gsub(/^[ \t]+|[ \t]+$/, "", a); gsub(/^[ \t]+|[ \t]+$/, "", b)
      if (a == "" || a == "原語" || a ~ /^例）/ || a ~ /^-+$/) next
      if (ncol == 1) print a
      else if (b != "") print a " -> " b
    }' "$GLOSSARY"
}

keep=$(rows "訳さない語" 1 | head -40)
fixed=$(rows "訳語を固定する語" 2 | head -40)
nkeep=$(printf '%s\n' "$keep" | grep -c . || true)
nfixed=$(printf '%s\n' "$fixed" | grep -c . || true)

PROMPT_FILE="$(mktemp)"
trap 'rm -f "$PROMPT_FILE"' EXIT
{
  echo 'You are a professional translator. Translate the following text from ${lang_in} to ${lang_out}.'
  echo 'Keep all formula markers, numbers, and citation brackets exactly as they are.'
  if [ "$nkeep" -gt 0 ]; then
    echo 'Do not translate these terms. Keep them exactly as written in the source:'
    printf '%s\n' "$keep"
  fi
  if [ "$nfixed" -gt 0 ]; then
    echo 'Use these fixed translations for the listed terms:'
    printf '%s\n' "$fixed"
  fi
  echo 'Output only the translation.'
  echo
  echo '${text}'
} > "$PROMPT_FILE"

echo "用語集: 訳さない語 $nkeep 件・訳語を固定する語 $nfixed 件を適用します"
if [ "${DRY_RUN:-0}" = "1" ]; then
  cat "$PROMPT_FILE"; exit 0
fi
mkdir -p "$OUT"
"$PDF2ZH" "$PDF" -li en -lo ja -s "$SERVICE" --prompt "$PROMPT_FILE" -o "$OUT"
