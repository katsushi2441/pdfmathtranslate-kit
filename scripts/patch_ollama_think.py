#!/usr/bin/env python3
"""pdf2zh の Ollama 翻訳に think=False を渡す（思考型モデル対策）。

gemma4 のような思考型モデルは、指定が無いと隠れた推論トークンを生成して
num_predict を食い潰し、遅くなる・応答が空になることがある。
pdf2zh 1.9.11 の OllamaTranslator は think を渡さないので、ここで足す。

  python3 scripts/patch_ollama_think.py .venv
  python3 scripts/patch_ollama_think.py <translator.py のパス>

venv のフォルダを渡すと、中の lib/python3.*/site-packages/pdf2zh/translator.py を探す
（Python の版でフォルダ名が変わるため。3.10 なら python3.10、3.12 なら python3.12）。
"""
import glob, os, sys, shutil

arg = sys.argv[1] if len(sys.argv) > 1 else ".venv"
if os.path.isdir(arg):
    found = sorted(glob.glob(os.path.join(arg, "lib", "python3*", "site-packages", "pdf2zh", "translator.py")))
    if len(found) != 1:
        print(f"NG: {arg} の中に pdf2zh/translator.py が {len(found)} 個あります（1個のはず）: {found}")
        sys.exit(1)
    path = found[0]
else:
    path = arg

src = open(path, encoding="utf-8").read()
if "think=False" in src:
    print("already patched:", path); sys.exit(0)
old = """        response = self.client.chat(
            model=self.model,
            messages=self.prompt(text, self.prompt_template),
            options=self.options,
        )"""
new = """        response = self.client.chat(
            model=self.model,
            messages=self.prompt(text, self.prompt_template),
            options=self.options,
            think=False,  # 思考型モデル(gemma4等)の隠れ推論を止める
        )"""
if old not in src:
    print("NG: 対象コードが見つかりません（pdf2zhのバージョン差）"); sys.exit(1)
shutil.copy(path, path + ".bak")
open(path, "w", encoding="utf-8").write(src.replace(old, new))
print("patched:", path, "(backup: .bak)")
