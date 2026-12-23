# Docker Sandboxes 操作ガイド

初めて使う場合は、[初回セットアップ](sandbox/README.md) で `sbx` のインストール、`bin/setup-host` の実行、認証、sandbox の作成を済ませてください。

[起動](#起動する) · [コマンド実行](#sandbox-に入ってコマンドを実行する) · [開発サーバー](#開発サーバーを確認する) · [ファイル転送](#ファイルをコピーする) · [終了](#作業を終える) · [Git](#コミットを確認してプッシュする) · [作業先の変更](#共有フォルダを切り替える) · [トラブル対処](#困ったとき) · [早見表](#コマンド早見表)

## 起動する

**ホスト（Mac のターミナル）** で、このリポジトリのルートから次のディレクトリに移動します。

```sh
cd sandbox
```

以降、`bin/sandbox` で始まるコマンドはすべてここで実行します。作業に合わせて **どれか 1 つ** を選んでください。

| やりたいこと | ホストで実行するコマンド |
|---|---|
| Claude Code を起動する | `bin/sandbox claude` |
| Claude Code で前回の会話を続ける | `bin/sandbox claude --continue` |
| Codex を起動する | `bin/sandbox codex` |
| シェルで自分でコマンドを実行する | `bin/sandbox` |

停止中の sandbox は数秒で自動起動します。Claude Code と Codex は同じ sandbox で、個別の承認を省略するモードで動きます。切り替えるときは、先に使っていた方を終了してください。

起動直前に、選んだエージェントを最新版に更新します（数秒〜数十秒）。オフラインなどで更新を省く場合は、次のように起動します。

```sh
SANDBOX_NO_UPDATE=1 bin/sandbox claude
```

### 起動後の作業場所

Claude Code や Codex の画面、または `agent@devbox:...$` と表示されるシェルが **sandbox 内** です。エージェントを起動したら、その画面で作業を指示します。

[環境設定](sandbox/sbxenv.yaml) の `workspace:` で指定したフォルダは、ホストと sandbox の両方から同じパスで開けます。**編集や削除はホストにも反映されます。** 付属の作業用フォルダは `workspace/` です。実際の共有先はホストで `bin/sandbox doctor` を実行し、「マウント(現在)」で確認できます。

## sandbox に入ってコマンドを実行する

サーバーに SSH で入るのと同じ感覚で、sandbox に入ってからコマンドを実行します。

### 1. sandbox に入る

**ホスト** の `sandbox/` で実行します。

```sh
bin/sandbox
```

プロンプトが `agent@devbox:...$` に変われば、sandbox の中に入っています。

### 2. コマンドを実行する

ここからは前置きなしで、普段のターミナルと同じようにコマンドを打てます。

```sh
pwd
ls
git status
npm install
```

### 3. sandbox から出る

```sh
exit
```

ホストのターミナルに戻ります。

> Claude Code や Codex を使っている間も、**ホストの別ターミナル** で `bin/sandbox` を実行すれば、同じ sandbox にもう 1 つ入れます。

## 開発サーバーを確認する

1. **sandbox 内** で、待受アドレスを `0.0.0.0`、ポートを `8000` または `3000` にしてサーバーを起動します。次は Python でポート `8000` を使う例です。

   ```sh
   python3 -m http.server 8000 --bind 0.0.0.0
   ```

2. **ホストのブラウザ** で、起動したポートに合わせて [localhost:8000](http://localhost:8000/) または [localhost:3000](http://localhost:3000/) を開きます。

**ブラウザで確認している間は、セッションを 1 つ以上開いたままにしてください。** Claude Code、Codex、シェルをすべて閉じると、しばらくして sandbox と開発サーバーが停止します。

- 別のポートを使う場合は、ホストの別ターミナルで `bin/sandbox port 5173` のように公開します。
- 待受アドレスとポートのルールは、付属の [CLAUDE.md](workspace/CLAUDE.md) と [AGENTS.md](workspace/AGENTS.md) に記載しています。

## ファイルをコピーする

共有フォルダ内のファイルはそのまま使えます。共有範囲外のファイルを受け渡すときだけ、**ホスト** で `bin/sandbox cp` を使います。sandbox 側のパスは、絶対パスの先頭に `:` を付けます。

| 転送方向 | コマンド例 |
|---|---|
| ホスト → sandbox の `/tmp/` | `bin/sandbox cp ~/Downloads/data.csv :/tmp/` |
| sandbox → ホストの現在のディレクトリ | `bin/sandbox cp :/tmp/result.log ./` |

## 作業を終える

| 終了するもの | 操作する場所 | 操作 |
|---|---|---|
| Claude Code | sandbox 内 | `/exit` または Ctrl+C を 2 回 |
| Codex | sandbox 内 | Ctrl+C |
| シェル | sandbox 内 | `exit` |
| sandbox をすぐに停止（任意） | ホスト | `bin/sandbox stop` |

すべてのセッションを閉じると、しばらくして自動で停止します。停止後も会話履歴、ログイン状態、sandbox 内の Docker イメージは残ります。次回は `bin/sandbox claude` などで再開できます。

## コミットを確認してプッシュする

エージェントに任せるのはコミットまでです。**プッシュはホストで自分で行います。**

ホストで、共有している Git リポジトリに移動します。次は `workspace/` が独立した Git リポジトリの場合に、`sandbox/` から移動する例です。別のフォルダを共有している場合は、実際のパスに置き換えてください。

```sh
cd ../workspace
git log --oneline -5
```

直近のコミットを確認したら、同じディレクトリで実行します。

```sh
git push
```

## 共有フォルダを切り替える

ホストで設定を変更し、sandbox を作り直します。**設定ファイルを編集しただけでは、警告が表示され、以前のフォルダで起動します。**

### 1. 共有先を指定する

ホストのエディタで [sandbox/sbxenv.yaml](sandbox/sbxenv.yaml) を開き、`workspace:` を変更します。

```yaml
workspace: "/Users/admin/Desktop/develop/other-project"
```

- 同時に指定できるフォルダは 1 つです。絶対パスか `sandbox/` からの相対パスを使います。`~` は使えません。
- `sandbox/` を含むフォルダ（親ディレクトリなど）、ホームディレクトリ全体、`/` は指定できません。
- 付属の `CLAUDE.md` と `AGENTS.md` は `workspace/` にあります。必要に応じて切り替え先にコピーしてください。

### 2. 再作成して共有先を確認する

> **再作成すると、sandbox 内の会話履歴とログイン状態が消えます。** ホストの共有フォルダにあるファイルは残ります。

ホストの `sandbox/` で次のコマンドを順に実行します。再作成の前に確認が表示されます。

```sh
bin/sandbox rebuild
bin/sandbox doctor
```

「マウント(現在)」に新しいパスが表示されれば、切り替えは完了です。kit の更新などは [設定を変えるとき](sandbox/README.md#設定を変えるとき-ホスト) を参照してください。

## 困ったとき

まず **ホストの `sandbox/`** で次のコマンドを実行し、`sbx` のバージョン、sandbox の状態、ポート、認証設定を確認します。

```sh
bin/sandbox doctor
```

| 症状 | 確認・対処 |
|---|---|
| `localhost:8000` が開けない | sandbox 内のサーバーが `0.0.0.0` で待ち受けているか、セッションをすべて閉じていないか確認します。 |
| Claude Code に `Not logged in` と表示される | sandbox 内の Claude Code で `/login` を実行します。 |
| Codex に `Not logged in` と表示される | 下の手順でホストからログインします。 |
| Codex の「Sign in with ChatGPT」で `127.0.0.1 接続が拒否されました` と表示される | sandbox 内からはこの方式でログインできません。下の手順を使います。 |
| 外部サイトに接続できない | ホストで `sbx policy log` を実行し、ネットワークポリシーによるブロックを確認します。 |
| その他の動作がおかしい | ホストで `bin/sandbox rebuild` を実行して再作成します。下の注意を確認してください。 |

### Codex にホストからログインする

> **ここでも `rebuild` によって会話履歴とログイン状態が消えます。** 共有フォルダのファイルは残ります。

1. ホストで `sbx secret set openai --oauth` を実行します。
2. ホストのブラウザでログインを完了します。
3. ホストで `bin/sandbox rebuild` を実行します。

## コマンド早見表

すべてホストの `sandbox/` で実行します。

| 目的 | コマンド |
|---|---|
| Claude Code を起動 | `bin/sandbox claude` |
| Codex を起動 | `bin/sandbox codex` |
| シェルに入る | `bin/sandbox` |
| ポート N をホストに公開 | `bin/sandbox port <N>` |
| ファイルをコピー（sandbox 側は `:/path`） | `bin/sandbox cp <SRC> <DST>` |
| 状態を確認 | `bin/sandbox doctor` |
| 設定の適用内容を確認（変更なし） | `bin/sandbox plan` |
| 停止（会話履歴を保持） | `bin/sandbox stop` |
| 再作成（確認あり・会話履歴を削除） | `bin/sandbox rebuild` |
| 共有フォルダを切り替え | `sbxenv.yaml` の `workspace:` を編集して `bin/sandbox rebuild` |
