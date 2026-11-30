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

Python 版と PowerShell 版は同じ `.outline-map.json` 形式を使うので、同じフォルダを Windows・Linux・macOS のどこからでも同期できます。

## 事前準備（共通）

### API キー

Outline の「設定 → API & Apps」でキーを作成します。**スコープ（Scopes）は空欄**にしてください。スコープを指定すると、範囲外の機能の MCP ツールが Claude Code から見えなくなります。

キーはインストーラーの実行中に入力します（画面には表示されません）。

### Claude Code（任意）

MCP 接続と Skill を使う場合は、先に Claude Code をインストールしておいてください。同期コマンド（outline-sync）だけなら不要です。

## Windows

### 必要なもの

* PowerShell（Windows 標準の 5.1 で可。PowerShell 7 でも動きます）
* Git
* **Python は不要**です

### インストール

コマンドプロンプトまたは PowerShell で実行します。

```powershell
git clone https://github.com/crowdy/claude-outline-repo.git
cd claude-outline-repo
powershell -ExecutionPolicy Bypass -File .\install.ps1 -OutlineUrl https://docs.example.com -RegisterMcp
```

インストーラーは次のことを行います。

1. `bin\*.ps1` と `bin\*.cmd` を `%USERPROFILE%\.local\bin` にコピーし、ユーザーの PATH に追加する
2. Outline の URL を `%USERPROFILE%\.config\outline\url` に保存する
3. API キーを入力させ、`%USERPROFILE%\.config\outline\api-key` に保存する（本人だけが読めるよう権限を設定）
4. Skill を `%USERPROFILE%\.claude\skills\outline-sync` にコピーする
5. `-RegisterMcp` を付けた場合、Claude Code に Outline の MCP サーバーを登録する

| オプション | 内容 |
|---|---|
| `-OutlineUrl <URL>` | Outline の URL（省略すると入力を求められる。保存済みならそれを使う） |
| `-RegisterMcp` | Claude Code に MCP サーバーを登録する |
| `-SkipSkill` | Skill をコピーしない |

**PATH の変更は新しいターミナルから有効になります。** インストール後はターミナルを開き直してください。

MCP サーバーがすでに登録済みの場合は `MCP server outline already exists` と表示されますが、そのまま使えます。

### 使い方

```powershell
outline-sync .\examples\sample-collection --dry-run   # 何も送らずに確認
outline-sync C:\path\to\my-book --dry-run
outline-sync C:\path\to\my-book
outline-sync C:\path\to\my-book --force
```

`outline-sync` は `outline-sync.cmd` が PowerShell 版を呼び出します。コマンドプロンプトと PowerShell のどちらからでも使えます。

### 更新

```powershell
cd claude-outline-repo
git pull
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

URL と API キーは保存済みのものがそのまま使われます。

## Linux / macOS

### 必要なもの

* Python 3.8 以上（標準ライブラリのみ使用。追加のパッケージは不要）
* Git

**macOS の場合**：Python 3 は標準では入っていません。ターミナルで `python3 --version` を実行すると開発者ツールのインストールを求められるので、それに従ってください（`xcode-select --install` でも可）。Homebrew の Python（`brew install python`）でも動きます。

### インストール

```sh
git clone https://github.com/crowdy/claude-outline-repo.git
cd claude-outline-repo
./install.sh --url https://docs.example.com --register-mcp
```

インストーラーは次のことを行います。

1. `bin/*.py` を `~/.local/bin` に拡張子なしでコピーする（`outline-sync`、`outline-mcp-headers`）
2. Outline の URL を `~/.config/outline/url` に保存する
3. API キーを入力させ、`~/.config/outline/api-key` に保存する（権限 600）
4. Skill を `~/.claude/skills/outline-sync` にコピーする
5. `--register-mcp` を付けた場合、Claude Code に Outline の MCP サーバーを登録する

| オプション | 内容 |
|---|---|
| `--url <URL>` | Outline の URL（省略すると入力を求められる。保存済みならそれを使う） |
| `--register-mcp` | Claude Code に MCP サーバーを登録する |
| `--skip-skill` | Skill をコピーしない |

`~/.local/bin` が PATH に入っていない場合は、インストーラーが NOTE を表示します。シェルの設定ファイル（macOS は `~/.zshrc`、Linux は `~/.bashrc` など）に次の行を追加し、ターミナルを開き直してください。

```sh
export PATH="$HOME/.local/bin:$PATH"
```

MCP サーバーがすでに登録済みの場合、インストーラーは MCP 登録の手前までを済ませてエラーで止まります。それ以外のインストールは完了しているので、問題ありません。

### 使い方

```sh
outline-sync ./examples/sample-collection --dry-run   # 何も送らずに確認
outline-sync ~/my-book --dry-run
outline-sync ~/my-book
outline-sync ~/my-book --force
```

### 更新

```sh
cd claude-outline-repo
git pull
./install.sh
```

URL と API キーは保存済みのものがそのまま使われます。

## 原稿フォルダの作り方（共通）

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
* 既存のコレクションに同期したい場合は、`.collection.json` に `"id"` を書いておきます。`"id"` がなければ `"name"` で新しいコレクションが作られます

## outline-sync の動き（共通）

| オプション | 内容 |
|---|---|
| （なし） | 作成・更新・並べ替え |
| `--dry-run` | 何が起きるかを表示するだけ（何も送らない） |
| `--force` | Outline 上で編集された文書も上書きする |

* 内容が変わっていないファイルは送りません
* 最後の同期のあとに Outline 上で編集された文書は、上書きせずにスキップします（`--force` で上書き）
* ローカルで削除したファイルは `[orphan]` として報告するだけで、Outline の文書は削除しません
* 同期の状態は原稿フォルダの `.outline-map.json` に保存されます。消すと、次の同期ですべて新しい文書として作られます

実行結果の例：

```
[create]    01-intro.md
[update]    02-next.md
done: created 1, updated 1, unchanged 5, skipped 0, moved 0
```

## Claude Code から使う（共通）

Skill をインストールしておけば、Claude Code に「この原稿を Outline にアップして」と頼むだけで、dry-run → 同期の順で実行してくれます。

MCP を登録しておけば、Outline 上の文書の検索・閲覧・コメントなども Claude Code から行えます。

## 設定

| 項目 | 優先順位 |
|---|---|
| Outline の URL | 環境変数 `OUTLINE_URL` → `~/.config/outline/url` |
| API キー | 環境変数 `OUTLINE_API_KEY_FILE` が指すファイル → `~/.config/outline/api-key` |

Windows では `~` は `%USERPROFILE%` です。

## 注意

* 同期は「ローカル → Outline」の一方向です。Outline からローカルへの取り込み（outline-pull）は今後追加予定です
* Windows 版（インストーラーと PowerShell 版ツール）は、PowerShell 5.1 と 7 での利用を想定しています

## ライセンス

MIT
