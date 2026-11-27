# Container Dependency Audit

R・Python の研究コードを動かすコンテナを作り、入っているパッケージを確認するプロジェクトです。同梱の見本で試せるのはコンテナの作成と監査です。実データの解析には、研究用のスクリプトと設定を用意します。

| やりたいこと | 開く手順 |
|---|---|
| 見本でコンテナを作る | [R の手順](docker_container_audit_r/README.md#本番の手順) · [Python の手順](docker_container_audit_python/README.md#本番の手順) |
| 自分の研究に必要なパッケージを入れる | [研究用の設定を作る](#研究用の設定を作る) |
| 作ったコンテナで実データを解析する | [実データを解析する](#実データを解析する) |

## 本番の手順

Mac で Docker Desktop を起動します。ターミナルで `docker info` を実行し、Server の情報が表示されたら、上の表から使う言語の手順を開きます。Git とネットワーク接続も必要です。

1. **依存関係を決める。** 第 1 段階の報告書で `confirm` が `PASS` になったら、確定記録のパスを対象の `config.yaml` に書きます。
2. **Dockerfile を作る。** 第 2 段階の報告書で、ビルド用ファイルと SHA-256 が表示されることを確認します。
3. **イメージを作って監査する。** 第 3 段階の報告書で、実行する予定の工程が `PASS` か確認します。報告書は各工程の結果を確認しながら 1 本ずつ描画します。

## 研究用の設定を作る

### 1. 見本の設定をコピーする

使う言語のフォルダ（`docker_container_audit_r/` または `docker_container_audit_python/`）で実行します。次は R の例です。Python なら先頭の 2 行を `EXAMPLE=example-python` と `PROJECT=study-python` に変えます。

```sh
EXAMPLE=example-r
PROJECT=study-r
mkdir "projects/$PROJECT" &&
  cp -R "projects/$EXAMPLE/config.yaml" "projects/$EXAMPLE/request" "projects/$PROJECT/"
```

すでに同じ名前のフォルダがある場合は、新しい名前を選びます。名前には小文字の英数字・ハイフン・下線を使い、先頭は英数字にします。

### 2. 名前とパッケージを書き換える

コピーした `projects/study-r/config.yaml` で、次の項目を書き換えます。Python の例では `study-r` を `study-python` に置き換えます。コピー元にあるほかの項目は残します。

```yaml
project: study-r
experiment_name: study-r
seed: 1
platform: linux/arm64
discovery:
  apt_snapshot: ""
  review_notes: ""
image:
  dependency_lock: ""
  compare_to: ""
  image: ""
  build: true
  audit: true
  save: true
  sif: true
```

使うパッケージは、コピー先の `request/` で指定します。書き方と必須の指定は言語ごとの説明を確認してください。 [R の依存関係の指定](docker_container_audit_r/README.md#依存関係の指定) · [Python の依存関係の指定](docker_container_audit_python/README.md#依存関係の指定)

`image.image` が空欄ならイメージ名は `study-r:local` や `study-python:local` になります。`platform` は作成するイメージのアーキテクチャで、対応する値は `linux/arm64` と `linux/amd64` です。実行先が x86-64 の Linux なら `linux/amd64` を選び、`request/base.txt` の固定ベースもそのアーキテクチャに対応させます。検査用イメージを動かす `tools/runner.sh` は、別途 `linux/arm64` に固定されています。

`discovery.apt_snapshot` を空欄にすると調査時点の UTC を使います。前回と同じ時点を指定する場合は、第 1 段階の `dockerfile-inputs` 表にある `apt_snapshot` をコピーします。形式は `YYYYMMDDTHHMMSSZ` です。

### 3. 研究名で 3 段階を実行する

言語ごとの手順を開き、コマンドの先頭で指定する `PROJECT` を `study-r` または `study-python` に変えます。第 1 段階で依存関係が確定したら、報告書に出た確定記録のパスをコピー先の `config.yaml` に書いてから、第 2・第 3 段階へ進みます。 [R の手順](docker_container_audit_r/README.md#本番の手順) · [Python の手順](docker_container_audit_python/README.md#本番の手順)

`request/` の依存指定を変更したら、第 1 段階からやり直し、`image.dependency_lock` を新しい確定記録に切り替えます。

### 依存の調査で要確認が出たとき

1. 第 1 段階の HTML の `dependency-review` 表、または同じ実行 ID の `outputs/tables/<ID>/dependency-review.csv` を開きます。`confirm` が `FAIL` や `NOT_RUN` のときは、先に `steps.csv` の `detail` を読みます。
2. 依存指定を見直すか、根拠を付けられる項目は `item`・`detail`・`reason` の 3 列をこの順に並べた TSV に書きます。`item` と `detail` は確認表の値を使い、`reason` に判断の根拠を書きます。Python で wheel が見つからない項目は、要件か対象プラットフォームを見直します。
3. TSV を例として `projects/study-r/review-notes.tsv` に置く場合、`config.yaml` の `discovery.review_notes` に `"projects/study-r/review-notes.tsv"` と書きます。言語フォルダを起点としたパスです。第 1 段階を再実行し、`confirm` が `PASS` になった実行の確定記録を使います。

### 既存イメージの監査と保存の設定

既存イメージを監査するときは、設定の `image.image` に Docker 上のイメージ名を書き、`image.build: false` と `image.audit: true` を設定して第 3 段階を実行します。`image.dependency_lock` と `projects/<名前>/dockerfile/Dockerfile` も必要です。既存イメージにビルド時の導入記録がない場合、配布物の SHA-256 照合は `REVIEW` になります。

保存条件を変えるときは `config.yaml` の `image` を編集します。`image.save: false` で `.tar` と SIF を省略できます。`.tar` だけ必要なら `image.save: true` と `image.sif: false` にします。`.tar` の保存にはイメージ監査の `PASS` または `REVIEW` が必要です。

## 結果の確認

実行後に表示される `outputs/reports/<ID>/` の HTML を開きます。第 1・第 3 段階では「工程ごとの判定」を見て、予定した工程が `PASS` かを確かめます。HTML が生成されても、工程の判定が `REVIEW` や `FAIL` になることがあります。予定外の `NOT_RUN` も含め、理由は判定表の `detail` やログで確認できます。

以下のパスは、使った言語のフォルダからの相対パスです。`<ID>` には報告書の実行 ID が入ります。

| 知りたいこと | 開くファイル・フォルダ |
|---|---|
| 依存関係が確定したか | `outputs/evidence/<ID>/confirm/`。第 2・第 3 段階でも使うため一式を保管します。 |
| 第 2 段階で何を生成したか | `outputs/evidence/<第2段階のID>/dockerfile/`。ファイル一式を実行ごとに保存し、HTML にパスと SHA-256 を載せます。次のビルドに使う作業フォルダは `projects/<名前>/dockerfile/` です。 |
| 第 3 段階のビルドで何を使ったか | `outputs/evidence/<第3段階のID>/build/inputs.tsv` に使ったファイルのパスと SHA-256、同じフォルダの `parameters.json` の `dockerfile_run_id` に対応する第 2 段階の実行 ID が入ります。 |
| 各工程の判定とその理由 | `outputs/tables/<ID>/steps.csv`（第 1・第 3 段階）と `outputs/evidence/<ID>/<工程>/` のログ。 |
| 報告書の入力と設定を確認する | `outputs/repro/<ID>/<ID>_run.json` の `inputs` にファイル名と SHA-256、同じフォルダの `<ID>.config.yaml` に使った設定が記録されます。第 3 段階の `inputs` には作業フォルダの Dockerfile 一式が載ります。実際のビルド入力は上の `build/inputs.tsv` で確認します。 |
| どのイメージを持ち出せるか | `outputs/images/<ID>/`。第 3 段階の監査結果と保存設定に応じて、Docker の `.tar` と Apptainer の `.sif` ができます。 |

第 3 段階は、同じプロジェクトと確定記録で、作業フォルダとファイル一式が一致する第 2 段階の保存済みファイルを使います。たとえば手編集やファイルの追加で一致する記録がない場合は、作業フォルダでビルドし、`dockerfile_run_id` は `null` になります。

### 監査結果の比較

同じ言語・プラットフォームでイメージを監査した第 3 段階の実行 ID を `config.yaml` の `image.compare_to` に指定し、第 3 段階を再実行します。比較元の実行の `outputs/tables/<ID>/` と `outputs/evidence/<ID>/audit/` を残し、新しい報告書の比較表で追加・削除・版の違いを確認します。

### Docker の保存ファイルと Apptainer の SIF

第 3 段階の `save` が `PASS` なら `.tar`、`sif` が `PASS` なら `.sif` が `outputs/images/<第3段階の実行ID>/` にあります。ハッシュは報告書の `image-files` 表で確認できます。SIF の監査では、SIF から取り出したファイルシステムを Docker イメージに読み戻して依存を照合します。

別の環境に `.tar` を移したら、Docker を起動して実際のファイルパスを渡します。表示されたイメージ名を解析コマンドの `IMAGE` に使います。

```bash
docker image load -i '/absolute/path/to/study-r_local_arm64.tar'
```

Apptainer では `.sif` のパスを直接指定します。

## 実データを解析する

### 入力と設定を用意する

1. 研究用スクリプト `analysis.R` または `analysis.py` と、設定ファイル `analysis-real.yaml` を研究プロジェクトのルートに置きます。入出力を先に確かめる場合は、言語ごとの README の「CSV で入出力を確かめる」を使えます。 [R の例](docker_container_audit_r/README.md#csv-で入出力を確かめる) · [Python の例](docker_container_audit_python/README.md#csv-で入出力を確かめる)
2. 実データは研究で定めた保管先に置きます。たとえば保管先に `study.csv` がある場合、以下のコマンドでコンテナに渡すと `/data/study.csv` として読めます。
3. CSV を読むスクリプトであれば、設定ファイルに次のように書けます。スクリプトが受け付ける形式・必須列・文字コードを確認してください。

```yaml
experiment_name: study-analysis
seed: 42
data:
  mode: real
  input: /data/study.csv
```

`data.input` にはコンテナ内のパスを書きます。スクリプトはコマンドの最初の引数から設定ファイルを読み、その `data.input` の値を使って入力を開きます。スクリプトに入力先が固定されている場合は、ファイルを開く箇所で設定の値を読むようにします。見本データでも試す場合は、見本用と実データ用の設定を分け、コマンドで渡す設定ファイル名を切り替えます。

`data.mode` は実行記録に残す区分です。実データに切り替えるときは、スクリプトが読むパスも確認します。

### コンテナから解析を実行する

**Docker** の例は言語ごとの README にあります。研究プロジェクトをコンテナ内の `/work` にマウントするため、スクリプトが `/work` の下に書いた結果はホストにも残ります。 [R の解析コマンド](docker_container_audit_r/README.md#研究データを解析する) · [Python の解析コマンド](docker_container_audit_python/README.md#研究データを解析する)

**Apptainer** は SIF のアーキテクチャに対応する Linux で使います。実行先で `uname -m` を実行し、`aarch64` なら ARM64、`x86_64` なら AMD64 の SIF を選びます。Linux 側で研究プロジェクトのルートに移動し、入力データと SIF の絶対パスを設定します。

```bash
REAL_DATA_DIR=/absolute/path/to/research-data
SIF=/absolute/path/to/study-r.sif

apptainer exec --bind "$PWD:/work" --bind "$REAL_DATA_DIR:/data:ro" \
  --pwd /work "$SIF" Rscript analysis.R analysis-real.yaml
```

Python では同じ研究プロジェクトのルートで、Python 用の SIF を指定します。

```bash
REAL_DATA_DIR=/absolute/path/to/research-data
SIF=/absolute/path/to/study-python.sif

apptainer exec --bind "$PWD:/work" --bind "$REAL_DATA_DIR:/data:ro" \
  --pwd /work "$SIF" /opt/python/bin/python analysis.py analysis-real.yaml
```

Open OnDemand（OOD）では、ジョブの実行スクリプトで先に `cd /absolute/path/to/research-project` を実行し、その後に対応する Apptainer コマンドを実行します。パスと `apptainer` コマンドが計算ノードから利用でき、利用先がユーザーによるバインドを許可していることを確認します。ジョブ設定は利用先に合わせて用意します。

### 解析結果と使用したデータを確認する

研究用スクリプトで出力先を決めます。記録機能を使う場合は、言語別の README の手順に沿って記録用ファイルを研究プロジェクトに配置し、コンテナ内の `/work` を起点にします。 [R の記録例](docker_container_audit_r/README.md#csv-で入出力を確かめる) · [Python の記録例](docker_container_audit_python/README.md#csv-で入出力を確かめる)

- R の `repro_run()`、または Python の `repro.run()` の `inputs` に、解析で実際に開くデータファイルを渡します。結果を `outputs/tables/<ID>/` などに書き、ファイルを `artifacts` に登録してから `repro_finish()` または `repro.finish()` を呼びます。途中の例外は `repro_fail()` または `repro.fail()` で記録してからエラーとして返します。
- ホストの研究プロジェクトで `outputs/repro/<ID>/<ID>_run.json` を開き、`status: success` と `artifacts` に載った出力ファイルを確認します。`status: failed` なら `error` を読みます。`running` のままなら、実行中か、記録を閉じる前に中断したかを実行ログで確認します。
- `inputs` で、実際に渡したデータのパスと SHA-256 を確認します。この例では、コンテナの `/data/study.csv` が R の記録では `/data/study.csv`、Python の記録では `/work` からの相対パス `../data/study.csv` と表示されます。SHA-256 が `null` なら、設定のパスとコンテナ内からの読み込みを確認します。

## ブラウザで使う（ローカル専用）

以下は、同じ Mac のブラウザから RStudio と JupyterLab を開く例です。パスワードやトークンを使わないため、接続先を `127.0.0.1` に限定します。実データを使うときは、上の解析コマンドと同様にデータと出力先をマウントします。

**RStudio Server** は次のコマンドで起動し、ブラウザで `http://127.0.0.1:8787/` を開きます。

```bash
docker run --rm -it \
  -p 127.0.0.1:8787:8787 \
  -e DISABLE_AUTH=true \
  example-r:local
```

**JupyterLab** は次のコマンドで起動し、ブラウザで `http://127.0.0.1:8888/lab` を開きます。

```bash
docker run --rm -it \
  -p 127.0.0.1:8888:8888 \
  -w /root \
  example-python:local \
  jupyter lab --ip=0.0.0.0 --port=8888 --no-browser --allow-root \
    --IdentityProvider.token='' \
    --PasswordIdentityProvider.hashed_password='' \
    --PasswordIdentityProvider.password_required=False
```

どちらもコンテナの停止時に `--rm` でコンテナ内のファイルが削除されます。残したいファイルは停止前にダウンロードしてください。

## ライセンスと引用

- コードは [MIT](https://opensource.org/license/mit)（`LICENSE`）です。
- この環境を引用するときは、`CITATION.cff` の情報を使ってください。作者への問い合わせ先も、`CITATION.cff` にあります。

## AI の使用

コードと文書は、AI のコーディング支援を道具として使って書いた。Anthropic の [Claude Opus 5.5](https://www.anthropic.com/claude/opus)（[Claude Code](https://code.claude.com/docs/en/overview) で使った）とOpenAI の [GPT-6.2 Sol](https://developers.openai.com/api/docs/models/gpt-6.2-sol)（[Codex](https://openai.com/codex/) で使った）で開発した。
