# Docker Sandboxes セットアップ・設定ガイド

`sandbox/` には、Docker Sandboxes の環境定義と操作スクリプトが入っています。ホスト上に 1 台の microVM（以下、sandbox）を作り、Claude Code と Codex のどちらか一方を、個別の承認を省略するモードで起動します。

[全体構成](../README.md) · [初回セットアップ](#初回セットアップ) · [操作一覧](#操作一覧) · [共有フォルダの変更](#共有フォルダの変更) · [環境設定](#設定を変えるとき-ホスト) · [自動更新](#エージェントの自動更新) · [トラブル対処](#トラブル対処)

セットアップ済みの方は [操作ガイド](../USAGE.md) から日常の手順を確認できます。

## セットアップの前に

| 必要なもの | 確認事項 |
|---|---|
| 開発用 PC | macOS（Apple Silicon）で検証済み。Linux 用の Bash スクリプトと Windows 用の PowerShell スクリプトは未検証です。 |
| `sbx` CLI | **v0.51.0 以上が必須**です。検証には v0.57.0 を使用しました。旧版の `sbx cp` に関する注意点は CVE-2026-103916 を参照してください。 |
| アカウント | Docker アカウントと、使うエージェントのサブスクリプションまたは API キーを用意します。 |

### コマンドを実行する場所

**`sbx` と `bin/sandbox` はすべてホストで実行します。** sandbox 内にはどちらのコマンドもありません。

| 場所 | 画面の見分け方 | ホストに戻る操作 |
|---|---|---|
| ホスト | Mac のターミナル（例 `admin@MacBook-Air ~ %`） | — |
| sandbox 内のシェル | `agent@devbox:...$` | `exit` |
| sandbox 内の Claude Code | Claude Code の画面 | `/exit` または Ctrl+C を 2 回 |
| sandbox 内の Codex | Codex の画面 | Ctrl+C |

### 共有するフォルダを確認する

[環境定義ファイル](sbxenv.yaml) の **`workspace:` が、エージェントに読み書きを許可するフォルダ**です。現在の設定は `codex-api-server/` を絶対パスで指定しています。初回作成前に、自分が作業するフォルダを指しているか確認してください。

付属の `workspace/` を使う場合は、次のように 2 つのフォルダを同じ親ディレクトリに置き、`workspace: ../workspace` を指定します。親ディレクトリの場所は任意です。

```text
docker_sandboxes/
├── workspace/             # 共有するワークスペースの例
│   ├── CLAUDE.md          # Claude Code 向けの開発ルール
│   └── AGENTS.md          # Codex 向けの開発ルール
└── sandbox/               # ホスト側で管理する設定とスクリプト
    ├── sbxenv.yaml        # sandbox の環境定義
    ├── bin/sandbox        # Bash 版の操作スクリプト
    ├── bin/sandbox.ps1    # PowerShell 版の操作スクリプト
    ├── bin/setup-host     # ホストの初期設定
    └── README.md          # このガイド
```

`sandbox/` は共有範囲の外に置きます。これにより、sandbox 内のエージェントから設定やスクリプトを書き換えられないようにしています。別のフォルダを使う場合は [共有先の指定方法](#共有先の指定方法) を参照してください。

## 初回セットアップ

### 1. sbx をインストールして Docker にログインする

ホストのターミナルで実行します。インストール方法の詳細は [Docker の公式手順](https://docs.docker.com/sandboxes-cli/install/) を参照してください。

```sh
brew install --cask docker/tap/sbx
sbx version
```

バージョンが **v0.51.0 以上**であることを確認し、次のコマンドで開くブラウザから Docker にサインインします。

```sh
sbx login
```

### 2. ホストの初期設定を行う

> **この設定はホスト上のすべての sandbox に適用されます。** デーモンの再起動が必要になる場合があるため、先にほかの sandbox を停止してください。

ホストでリポジトリのルートから実行します。以降のホスト側の操作は `sandbox/` で行います。

```sh
cd sandbox
bin/setup-host
```

実行予定のコマンドが表示されます。内容を確認し、適用する場合は `y` を入力します（既定は `N`）。設定済みの項目はスキップされるので、再実行できます。

| 変更内容 | 実行されるコマンド |
|---|---|
| SSH エージェント転送を無効化 | `sbx settings set ssh.agentForwardingEnabled false` |
| テレメトリを無効化 | `sbx settings set telemetry.disabled true` |
| 診断バンドルの自動送信を無効化（値は文字列の `"no"`） | `sbx settings set diagnostics.autoUpload no` |
| ネットワークポリシーが未初期化の場合のみ Balanced を適用 | `sbx policy init balanced` |
| SSH 転送またはテレメトリを変更した場合のみデーモンを再起動 | `sbx daemon restart` |

### 3. 認証方法を選ぶ

使うエージェントに合わせて、次のうち 1 つ以上を選びます。標準の認証方法はサブスクリプションです。

| エージェント | 認証方法 | sandbox の作成前にホストで行う操作 |
|---|---|---|
| Claude Code | Claude サブスクリプション | 事前操作は不要です。作成後に手順 5 でログインします。 |
| Codex | ChatGPT サブスクリプション | `sbx secret set openai --oauth` を実行し、ホストのブラウザでログインします。 |
| Claude Code | API キー | `sbx secret set anthropic` を実行し、キーを入力します。 |
| Codex | API キー | `sbx secret set openai` を実行し、キーを入力します。 |

**API キーはプロンプトまたは標準入力から渡してください。** `--token` で渡すとシェルの履歴に残ります。

Codex の ChatGPT 認証はホストで行います。作成前に済ませれば、認証のための再作成は不要です。すでに作成した場合は [Codex の再認証](#codex-の再認証) を参照してください。

### 4. sandbox を作成する

ホストで次のコマンドを実行します。

```sh
bin/sandbox shell
```

1. 初回は `sbx env create` が実行されます。sandbox 名、kit、共有フォルダ、ポートを確認し、`Approve this plan? (y/N)` に `y` と入力します。
2. Anthropic や OpenAI の認証情報を sandbox で使う許可（binding）を求められたら、利用するサービスの連携を承認します。承認しないと、ホストに登録した secret が反映されません。
3. 初回はイメージの取得に 1〜2 分かかります。`agent@devbox:...$` が表示されたら作成完了です。`exit` でホストに戻ります。

### 5. エージェントを起動して認証を確認する

ホストで使いたい方を起動します。両方を使う場合は、一方を終了してからもう一方を起動してください。

| ホストで実行 | 起動後の確認 |
|---|---|
| `bin/sandbox claude` | Claude サブスクリプションを使う場合は、Claude Code の画面で `/login` を入力し、ホストのブラウザでログインします。 |
| `bin/sandbox codex` | 手順 3 で ChatGPT 認証を済ませた場合は、ログイン済みで起動します。 |

ホストで `bin/sandbox doctor` を実行すると、secret の値を表示せずに設定状況を確認できます。binding を承認し忘れた場合は、[再作成時の注意](#再作成時の注意) を確認してから `bin/sandbox rebuild` を実行し、連携を承認してください。

## 操作一覧

ホストの `sandbox/` で実行します。`claude`、`codex`、`shell` の起動後は、その画面が sandbox 内に切り替わります。

| 目的 | コマンド |
|---|---|
| シェルに入る | `bin/sandbox` または `bin/sandbox shell` |
| Claude Code を更新して起動 | `bin/sandbox claude` |
| 前回の会話を再開（引数はそのまま Claude Code に渡す） | `bin/sandbox claude --continue` |
| Codex を更新して起動 | `bin/sandbox codex` |
| バージョン・状態・ポート・認証を確認 | `bin/sandbox doctor` |
| 設定の適用内容を確認（変更なし） | `bin/sandbox plan` |
| ポート 5173 をホストの `127.0.0.1:5173` に公開 | `bin/sandbox port 5173` |
| ホストから sandbox にコピー | `bin/sandbox cp ./data.csv :/tmp/` |
| sandbox からホストにコピー | `bin/sandbox cp :/tmp/out.log ./` |
| 状態を残して停止し、次回起動時に再開 | `bin/sandbox stop` |
| 確認後に削除して再作成 | `bin/sandbox rebuild` |

コピー先やコピー元が sandbox 内の場合は、絶対パスの先頭に `:` を付けます。操作スクリプトを PATH に追加する場合は、`sandbox/` で `ln -s "$PWD/bin/sandbox" ~/.local/bin/sandbox` を実行します。

ラッパーは Claude Code に `--dangerously-skip-permissions`、Codex に `--dangerously-bypass-approvals-and-sandbox` を渡します。隔離は Docker Sandboxes が担います。

### 開発サーバーを確認する

1. **sandbox 内** のシェルでサーバーを起動します。ホストから接続できるよう、待受アドレスは `0.0.0.0` にします。`127.0.0.1` ではホストから接続できません。

   ```sh
   python3 -m http.server 8000 --bind 0.0.0.0
   ```

2. **ホスト** のブラウザで [localhost:8000](http://localhost:8000/) を開くか、別のターミナルで次を実行します。

   ```sh
   curl http://localhost:8000/
   ```

ポート `8000` と `3000` は作成時に公開されます。ほかのポートはホストで `bin/sandbox port <N>` を実行して追加します。すべてのセッションを閉じると、しばらくして sandbox が停止し、公開ポートにも接続できなくなります。

## 共有フォルダの変更

### 共有先の指定方法

ホストで [sbxenv.yaml](sbxenv.yaml) を開き、`workspace:` を 1 行だけ指定します。

```yaml
workspace: ../workspace
# workspace: "/Users/admin/Desktop/develop/other-project"
```

- **パス** — 絶対パス、または `sbxenv.yaml` のあるディレクトリからの相対パスを使います。`~` は使えません。スペースや日本語を含む場合は `"..."` で囲みます。
- **共有範囲** — 共有できるのは 1 フォルダです。direct モードでマウントされ、ホストと sandbox の両方から同じ絶対パスで読み書きできます（例 `/Users/<you>/.../docker_sandboxes/workspace`）。
- **指定できない場所** — `bin/sandbox` は `sandbox/` 自身、その配下、それを含む親ディレクトリ、ホームディレクトリ全体、`/` を拒否します。
- **開発ルール** — 付属の [CLAUDE.md](../workspace/CLAUDE.md) と [AGENTS.md](../workspace/AGENTS.md) は `workspace/` にあります。待受アドレス `0.0.0.0`、ポート、uv の使用、push 禁止のルールを引き継ぐ場合は、共有先にもコピーしてください。

### 再作成時の注意

**共有先は sandbox の作成時に決まります。** 設定を書き換えただけで `bin/sandbox claude` などを実行すると、警告が表示され、変更前のフォルダで起動します。

| 操作 | 共有フォルダのファイル | sandbox 内の会話履歴・ログイン状態・Docker イメージ |
|---|---|---|
| `stop`（停止） | 残る | 残る |
| `rebuild`（再作成） | 残る | **消える** |

ホストで次の順に実行します。

1. `bin/sandbox plan` で `WORKSPACES` に新しいパスが表示されることを確認します。この時点では変更されません。
2. `bin/sandbox rebuild` で内容を確認し、sandbox を作り直します。
3. `bin/sandbox doctor` で「マウント(現在)」と「マウント(sbxenv.yaml)」が新しいパスで一致すれば完了です。

## 設定を変えるとき [ホスト]

`sbxenv.yaml` はホスト側で編集します。sandbox 内からは見えません。kit のバージョン、CPU、メモリ、ポートなどを変更したら、`bin/sandbox plan` で差分を確認し、[再作成時の注意](#再作成時の注意) を読んでから `bin/sandbox rebuild` で反映します。

| 項目 | 設定と変更方法 |
|---|---|
| sandbox 名 | `devbox` |
| 基本環境（workload） | `sbx/shell` に Python、uv、Docker、Compose が含まれます。この構成では組み込み名 `agent: shell` で指定し、作成時点の `latest` を使います。 |
| エージェント（mixin） | `kits:` に `sbx/claude-mixin` と `sbx/codex-mixin` を指定します。タグは初期バージョンなので、通常は変更不要です。 |
| CPU・メモリ | `sandboxOptions` の `cpus: 4`、`memory: 8g` |
| sandbox 内の Docker 容量 | 既定は `20g`。ラッパーが作成時に環境変数 `DOCKER_SANDBOXES_DOCKER_SIZE` で渡します。 |
| 公開ポート | `ports:` で `8000` と `3000` をホストの `127.0.0.1` の同じ番号に公開します。 |

## エージェントの自動更新

起動するエージェントだけを、起動直前に sandbox 内で更新します。

| ホストでの操作 | sandbox 内での更新 |
|---|---|
| `bin/sandbox claude` | `claude update` |
| `bin/sandbox codex` | `codex update` |
| `bin/sandbox shell` | 更新なし |
| `SANDBOX_NO_UPDATE=1 bin/sandbox claude` | 今回だけ更新をスキップ（オフライン時など） |

更新時の表示例です。

```text
claude を最新に更新しています…
  → 2.1.353 (Claude Code)
```

- 最新版なら数秒で終わります。新版がある場合はダウンロード時間が加わります（Codex で約 20 秒の例あり）。
- ネットワーク障害などで更新に失敗すると、警告を表示し、現在のバージョンで起動します。
- 再作成直後は `kits:` のタグ（例 `sbx/claude-mixin:2.1.353`）のバージョンに戻り、次回の起動時に最新版へ更新します。
- Claude Code のバックグラウンド更新は mixin が無効化しています。更新は起動直前の 1 回だけです。

## トラブル対処

まずホストで `bin/sandbox doctor` を実行します。**再作成すると sandbox 内の会話履歴とログイン状態が消えます。** [再作成時の注意](#再作成時の注意) も確認してください。

### 作成・起動

| 症状 | ホストでの対処 |
|---|---|
| `warning: sbx vX は v0.51.0 未満です` | `brew upgrade --cask sbx` で更新します。 |
| `Approve this plan? (y/N)` で止まる | 正常な確認画面です。内容を確認して `y` を入力します。 |
| `sbx env run` で `resolve kits: ... pass the workload and the kit together` | sbx v0.57.0 で確認された挙動です。既存環境には `sbx run --name` を使う `bin/sandbox` で接続します。 |
| sandbox 内の Docker が容量不足 | `DOCKER_SANDBOXES_DOCKER_SIZE=40g bin/sandbox rebuild` で容量を増やして再作成します。 |
| その他の動作がおかしい | `bin/sandbox rebuild` で作り直します。 |

### ポート・ネットワーク

| 症状 | 確認・対処 |
|---|---|
| ホストから `localhost:8000` に接続できない | sandbox 内の待受アドレスが `0.0.0.0` か確認します。ホストで `bin/sandbox doctor` を実行し、公開ポートと稼働状態を確認します。 |
| ホストのポート 8000 または 3000 が使用中で作成に失敗する | ホストで `lsof -nP -iTCP:8000 -sTCP:LISTEN` を実行し、該当プロセスを確認して停止します。3000 の場合は番号を置き換えます。 |
| 外部サイトに接続できない | ホストで `sbx policy log` を実行し、Balanced ポリシーによる拒否を確認します。必要なら `sbx policy allow network <host>` で許可します。**ホスト全体に適用されます。** |

### 認証

| 症状 | 確認・対処 |
|---|---|
| Claude Code で `Not logged in · run /login` | sandbox 内の Claude Code で `/login` を実行します。API キーの場合はホストで `sbx secret set anthropic` を実行し、`bin/sandbox rebuild` で再作成します。 |
| Codex で `Not logged in` | ChatGPT は下の手順で再認証します。API キーの場合はホストで `sbx secret set openai` を実行し、`bin/sandbox rebuild` で再作成します。 |
| ホストに secret があるのに反映されない | 作成時に binding を承認しなかった可能性があります。ホストで `bin/sandbox rebuild` を実行し、連携を承認します。 |

### Codex の再認証

sandbox 内の Codex で「Sign in with ChatGPT」を選ぶと、ブラウザでログインした後に `127.0.0.1 接続が拒否されました`（`ERR_CONNECTION_REFUSED`）と表示されます。戻り先の `http://127.0.0.1:1455/...` を待ち受けているのは sandbox 内の Codex で、ホストのブラウザから接続できないためです。

作成済みの sandbox では、次の手順でログインできることを確認しています。すべて **ホストの `sandbox/`** で実行します。

1. `sbx secret set openai --oauth` を実行し、ホストのブラウザで ChatGPT にログインします。
2. `bin/sandbox rebuild` を実行します。適用内容を確認して `y` を入力し、OpenAI の認証情報の連携（binding）を承認します。**sandbox 内の会話履歴は消えます。**
3. `bin/sandbox codex` を実行し、ログイン済みで起動することを確認します。

トークンはホストの `sbx` が管理し、sandbox 内には保存されません。以後の再作成で ChatGPT にログインし直す必要はありません。
