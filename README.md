# claude-outline

Claude Code と [Outline](https://www.getoutline.com/)（セルフホスト可能なWiki/ドキュメントツール）で、長い原稿を書くためのツール集です。

**原稿の正はローカルのMarkdownファイル**にし、Outlineへの反映はスクリプトで行います。AIにMCPで直接書き込ませる方法に比べて、反映・修正・並べ替えにトークンを使いません。

背景と運用の考え方は、note の記事で解説しています。

* note：Claude Code × Outlineで本を書く ― 200章の原稿で学んだ「ローカルファイル優先」運用術（公開予定）

## 含まれるもの

| ファイル | 内容 |
|---|---|
| `bin/outline-sync.py` | ローカルのフォルダを Outline のコレクションに反映する（作成・更新・並べ替え） |
| `bin/outline-mcp-headers.py` | Claude Code の MCP 接続用に、APIキーから認証ヘッダーを出力する |
| `bin/outline-sync.ps1` / `bin/outline-mcp-headers.ps1` | 上記の PowerShell 版（Windows 用。Python 不要） |
| `bin/*.cmd` | Windows 用の起動ファイル（PowerShell 版を呼び出す） |
| `skills/outline-sync/SKILL.md` | Claude Code 用の Skill（「Outlineにアップして」で outline-sync を使う） |
| `install.ps1` / `install.sh` | インストーラー（Windows / Linux・macOS） |
| `examples/sample-collection/` | フォルダ構成のサンプル |

必要なもの：

* Windows：PowerShell（Windows 標準の 5.1 で可。Python は不要）
* Linux・macOS：Python 3.8 以上（標準ライブラリのみ使用）
* 共通：Outline の API キー、Claude Code（MCP・Skill を使う場合）

Python 版と PowerShell 版は同じ `.outline-map.json` 形式を使うので、同じフォルダを Windows と Linux の両方から同期できます。

## インストール

### Windows

```powershell
git clone https://github.com/crowdy/claude-outline-repo.git
cd claude-outline-repo
powershell -ExecutionPolicy Bypass -File .\install.ps1 -OutlineUrl https://docs.example.com -RegisterMcp
```

インストーラーは次のことを行います。

1. `bin\*` を `%USERPROFILE%\.local\bin` にコピーし、ユーザーの PATH に追加する（新しいターミナルから有効）
2. Outline の URL を `%USERPROFILE%\.config\outline\url` に保存する
3. API キーを入力させ、`%USERPROFILE%\.config\outline\api-key` に保存する（本人だけが読めるよう権限を設定）
4. Skill を `%USERPROFILE%\.claude\skills\outline-sync` にコピーする
5. `-RegisterMcp` を付けた場合、Claude Code に Outline の MCP サーバーを登録する

### Linux / macOS

```sh
git clone https://github.com/crowdy/claude-outline-repo.git
cd claude-outline-repo
./install.sh --url https://docs.example.com --register-mcp
```

`~/.local/bin` に拡張子なしでコピーされます（`outline-sync`、`outline-mcp-headers`）。

### API キーについて

Outline の「設定 → API & Apps」でキーを作成します。**スコープ（Scopes）は空欄**にしてください。スコープを指定すると、範囲外の機能の MCP ツールが Claude Code から見えなくなります。

## 使い方

### フォルダ構成

```
my-book/
├── .collection.json        {"name": "コレクション名"}（初回の同期後に id が追記される）
├── 01-intro.md             1行目が「# タイトル」、2行目以降が本文
├── 01-intro/               01-intro.md の子ドキュメント
│   └── 01-detail.md
└── 02-next.md
```

* ファイル名の順番が、Outline での並び順になります（`01-`、`02-` …）
* 同じ名前のフォルダに入れたファイルが、子ドキュメントになります
* 同期済みのファイルの名前は変えないでください。ファイルのパスで文書を管理しているため、名前を変えると新しい文書として作られます

### コマンド

```sh
outline-sync my-book --dry-run   # 何が起きるかを表示するだけ（何も送らない）
outline-sync my-book             # 作成・更新・並べ替え
outline-sync my-book --force     # Outline 上で編集された文書も上書きする
```

* 内容が変わっていないファイルは送りません
* 最後の同期のあとに Outline 上で編集された文書は、上書きせずにスキップします（`--force` で上書き）
* ローカルで削除したファイルは報告するだけで、Outline の文書は削除しません

### Claude Code から使う

Skill をインストールしておけば、Claude Code に「この原稿を Outline にアップして」と頼むだけで、dry-run → 同期の順で実行してくれます。

## 設定

| 項目 | 優先順位 |
|---|---|
| Outline の URL | 環境変数 `OUTLINE_URL` → `~/.config/outline/url` |
| API キー | 環境変数 `OUTLINE_API_KEY_FILE` が指すファイル → `~/.config/outline/api-key` |

## 注意

* 同期は「ローカル → Outline」の一方向です。Outline からローカルへの取り込み（outline-pull）は今後追加予定です
* Windows 版（インストーラーと PowerShell 版ツール）は、PowerShell 5.1 と 7 での利用を想定しています

## ライセンス

MIT
