# Docker Sandboxes で Claude Code と Codex を使う

Claude Code または Codex に、コマンド実行やファイル編集を個別の承認なしで任せるためのローカル開発環境です。[Docker Sandboxes](https://docs.docker.com/ai/sandboxes/) が作る小さな仮想マシン（microVM）でエージェントを動かし、開発対象のフォルダだけを共有します。

普段のエディタでコードを開いたまま、エージェントに修正やテストを任せられます。**指定したプロジェクトはホストと直接共有するため、エージェントが編集・削除したファイルは手元でも変わります。**

[初回セットアップ](sandbox/README.md) · [操作ガイド](USAGE.md) · [環境設定](sandbox/sbxenv.yaml)

## どこで何が動くのか

青い外枠がホスト（開発用 PC）、緑の点線内がホスト上で動く仮想マシン（microVM）です。Claude Code と Codex は VM 内で動きます。

[![ホストの sandbox/ で設定を管理し、VM「devbox」内の Claude Code または Codex が codex-api-server/ を直接読み書きする。VM 専用の Docker Engine で必要に応じてコンテナを起動できる。ポート 8000 と 3000 はホストから VM 内の同じ番号に転送される。](docs/images/sandbox-infra.png)](docs/images/sandbox-infra.png)

図の黄色いフォルダは、同じディレクトリをホスト側と VM 側から見たものです。`sandbox/` はマウント範囲の外にあり、起動スクリプトや環境設定はホスト側で管理します。

紫の枠は **VM 専用の Docker Engine** です。Claude Code と Codex はどちらも、共有フォルダの編集や `docker compose up` の実行ができます。Web API・DB・Redis は起動例で、sandbox の起動時に自動で立ち上がる設定はありません。

[設定ファイル・起動コマンド・データの保存場所を詳しく見る（構成図）](docs/images/sandbox-architecture.svg)

1. **初回作成** — [bin/sandbox](sandbox/bin/sandbox) が `sbx env create` で [sbxenv.yaml](sandbox/sbxenv.yaml) を適用します。`sbx/shell` に Claude Code と Codex の両方を追加し、作業フォルダと公開ポートを決めます。
2. **起動・接続** — 既存の VM があれば作成をスキップします。選んだエージェントの更新を試み、`sbx run --name devbox` で同じ VM 内に起動します。
3. **開発・確認** — エージェントが共有フォルダのコードを編集します。VM 内で開発サーバーを `0.0.0.0:8000` で起動すれば、ホストから [localhost:8000](http://localhost:8000/) で確認できます。

## 最初に確認すること

**`devbox` は sandbox の名前です。** 実際にどのフォルダを共有するかは、[sbxenv.yaml](sandbox/sbxenv.yaml) の `workspace` で決まります。

現在の設定は、このリポジトリの外にある `codex-api-server/` を絶対パスで指定しています。別の PC で使う場合は、初回作成前に自分のプロジェクトのパスに変更してください。付属の `workspace/` で試す場合は、次のように指定します。

```yaml
workspace: ../workspace
```

すでに sandbox がある場合、設定を書き換えても、再作成するまでは以前のフォルダで起動します。下の `doctor` で「マウント(現在)」と「マウント(sbxenv.yaml)」を確認できます。

## 起動と終了

初回は [セットアップ手順](sandbox/README.md) に沿って、`sbx` のインストール、ホストの設定、認証、sandbox の作成を行います。作成時には適用内容の確認があります。

セットアップ後は、ホストでこのリポジトリのルートから次のように操作します。

```sh
cd sandbox
bin/sandbox doctor    # 状態と共有フォルダを確認
```

作業に合わせて次のうち 1 つを実行します。停止中の sandbox は自動で起動します。

| やりたいこと | ホストで実行するコマンド |
|---|---|
| Claude Code を使う | `bin/sandbox claude` |
| Codex を使う | `bin/sandbox codex` |
| 自分でシェルを操作する | `bin/sandbox shell` |
| 作業を終えてすぐに停止する | `bin/sandbox stop` |

Claude Code と Codex は同じ sandbox を使います。切り替えるときは、先に使っていた方を終了してください。

> **停止と再作成の違い**
>
> `stop` では会話履歴やログイン状態が残ります。共有フォルダの切り替えに使う `rebuild` では、会話履歴、ログイン状態、sandbox 内の Docker イメージ、共有フォルダ外のファイルが消えます。ホストの共有フォルダには、それまでの変更が残ります。

## ファイルの役割

| ファイル | 用途 |
|---|---|
| [sandbox/sbxenv.yaml](sandbox/sbxenv.yaml) | 共有フォルダ、CPU、メモリ、公開ポート、エージェントの構成を指定 |
| [sandbox/bin/sandbox](sandbox/bin/sandbox) | ホストから sandbox を作成・起動・停止し、エージェントを起動前に更新 |
| [sandbox/bin/setup-host](sandbox/bin/setup-host) | ホスト全体の `sbx` 設定を変更。SSH エージェント転送やテレメトリなどを無効化 |
| [workspace/AGENTS.md](workspace/AGENTS.md)・[CLAUDE.md](workspace/CLAUDE.md) | ポート、Python の依存管理（uv）、Git の push を人が行う運用などを記したひな形 |

別のフォルダを共有するときは、必要に応じてそのフォルダにもエージェント向けのルールを置いてください。詳しい手順は [共有フォルダの切り替えと日常操作](USAGE.md) にまとめています。
