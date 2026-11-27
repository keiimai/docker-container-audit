# Python の実行手順

このページの上半分で Python のコンテナを作ります。コンテナができたら、[研究データを解析する](#研究データを解析する) に進めます。

## 本番の手順

### 準備

Docker Desktop を起動し、リポジトリの最上位から次を実行します。そのあとのコマンドも、同じターミナルの `docker_container_audit_python/` で順に実行します。

```sh
cd docker_container_audit_python
PROJECT=example-python
docker info
bash tools/runner.sh build
```

`PROJECT` は使う設定フォルダの名前です。最初は見本の `example-python` のまま進めます。研究用の設定を用意したら、`PROJECT=study-python` のように変更します。検査用イメージをビルドするのは初回と定義を変えたときです。 [研究用の設定の作り方](../README.md#研究用の設定を作る)

### 依存関係の指定

見本で試す場合は現在の `request/` を使います。研究用にコピーした場合は `projects/$PROJECT/request/` の指定を確認します。

- `request/requirements.txt` に解析で使う要件を 1 行ずつ書きます。`matplotlib` や `numpy>=2` の形式を使えます。pip のオプション、直接 URL、別ファイルの読み込みは使えません。対象プラットフォーム用の wheel が必要です。
- Ubuntu パッケージは `request/ubuntu-packages.txt` に 1 行 1 パッケージで書きます。見本のベースには Python が入っていないため `python3` を残します。見本の `pyodbc` を使う場合は、その共有ライブラリを提供する `libodbc2` も残します。
- 固定ベースを変えるときは `request/base.txt` の `BASE_IMAGE` に、対象アーキテクチャの `ubuntu:24.04@sha256:<ダイジェスト>` を指定します。書式は [見本の base.txt](projects/example-python/request/base.txt) で確認できます。

### 1. 入れるパッケージを確定する

```sh
bash tools/runner.sh render notebooks/python-dependency-discovery.qmd "project:$PROJECT"
```

コマンドの最後に表示される `outputs/reports/<ID>/` の HTML を開き、「工程ごとの判定」の `confirm` を見ます。`PASS` になったら、`dockerfile-inputs` 表の `dependency_lock` をコピーします。`REVIEW` や `FAIL` の場合は先に報告書の `detail` を確認してください。 [要確認項目への対応](../README.md#依存の調査で要確認が出たとき)

`projects/$PROJECT/config.yaml` の `image` にある `dependency_lock` だけを、コピーしたパスに書き換えます。見本では [`projects/example-python/config.yaml`](projects/example-python/config.yaml) を開きます。下の `<ID>` には、コピーした値に含まれる第 1 段階の実行 ID が入ります。

```yaml
image:
  dependency_lock: "outputs/evidence/<ID>/confirm/dependency-lock.tsv"
```

### 2. Dockerfile を作る

```sh
bash tools/runner.sh render notebooks/python-dockerfile-generate.qmd "project:$PROJECT"
```

報告書の「生成したファイル」で、`Dockerfile`、`ubuntu-pins.txt`、`pylock.toml` と SHA-256 を確認します。実行ごとの保存先は `outputs/evidence/<第2段階の実行ID>/dockerfile/` です。同じ一式は `projects/$PROJECT/dockerfile/` にも配置されます。

内容が異なる同名ファイルがあると、生成は停止します。既存ファイルを今回の確定記録に合わせて置き換える場合は、同じ `config.yaml` に次を追加して、第 2 段階をやり直します。

```yaml
dockerfile:
  replace: true
```

置き換えが済んだら `replace` を `false` に戻します。次回も内容が異なるファイルがあれば確認してから置き換えられます。

### 3. イメージを作って監査する

```sh
bash tools/runner.sh render notebooks/python-image-build.qmd "project:$PROJECT"
```

報告書の「工程ごとの判定」で、実行する予定だった工程が `PASS` か確認します。Python のパッケージの版・導入に使った wheel の記録、Ubuntu のパッケージの版、共有ライブラリなどを確認します。見本の設定では `build`、`audit`、`save`、`audit-archive`、`sif`、`audit-sif` を実行します。設定で省いた工程は `NOT_RUN` と表示されます。 [報告書・監査結果の保存先](../README.md#結果の確認)

`image.image` が空欄なら、イメージ名は `example-python:local` のように `<プロジェクト名>:local` です。イメージ名を明示した場合はその値を次の `IMAGE` に使います。`save` が `PASS` なら `.tar`、`sif` が `PASS` なら `.sif` を `outputs/images/<第3段階の実行ID>/` で確認できます。

## 研究データを解析する

1. 研究コードを置いたフォルダに移動します。この例では `analysis.py` と `analysis-real.yaml` を使います。 [設定ファイルの書き方](../README.md#入力と設定を用意する)
2. 下の `IMAGE` を第 3 段階で作ったイメージ名に、`REAL_DATA_DIR` を実データが入っているフォルダの絶対パスに変えて実行します。`study.csv` というファイルなら、設定には `/data/study.csv` と書きます。

```bash
IMAGE=study-python:local
REAL_DATA_DIR=/absolute/path/to/research-data

docker run --rm \
  --mount "type=bind,source=$PWD,target=/work" \
  --mount "type=bind,source=$REAL_DATA_DIR,target=/data,readonly" \
  --workdir /work \
  "$IMAGE" python analysis.py analysis-real.yaml
```

`/work` の下に書いた結果は、ホストの研究プロジェクトにも残ります。 [Apptainer の実行例](../README.md#コンテナから解析を実行する) · [解析結果と使用したデータの確認方法](../README.md#解析結果と使用したデータを確認する)

### CSV で入出力を確かめる

ヘッダー付き UTF-8 CSV を読み、行数と列数を `summary.csv` に記録する例です。解析スクリプトを用意する前に、入力が読めて結果がホストに残ることを確認できます。

1. 研究プロジェクトのルートで記録用ファイルを準備します。`src/repro.py` が既にあれば、そのファイルを使います。イメージで記録機能を使うには `numpy`、`PyYAML`、`threadpoolctl` が必要です。入っていなければ研究用の依存指定に追加し、第 1〜第 3 段階を実行します。

```bash
AUDIT_DIR=/absolute/path/to/docker_container_audit
mkdir -p src
if [ ! -e src/repro.py ]; then
  cp "$AUDIT_DIR/docker_container_audit_python/src/repro.py" src/repro.py
fi
```

2. 下のコードを研究プロジェクトのルートの `analysis.py` に保存します。既に研究スクリプトがあれば、入出力の確認用に別の研究プロジェクトでこの例を試せます。

```python
import csv
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "src"))
import repro

config_file = Path(sys.argv[1])
config = repro.config_load(config_file)
input_file = Path(config["data"]["input"])
state = repro.run(config, inputs=[Path(__file__), config_file, input_file])

try:
    with input_file.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.reader(stream)
        header = next(reader)
        rows = sum(1 for row in reader if row)
    output = Path("outputs/tables") / state.run_id / "summary.csv"
    output.parent.mkdir(parents=True, exist_ok=True)
    repro.write_csv([{"rows": rows, "columns": len(header)}], output)
    state.artifacts = [output]
    repro.finish(state)
except Exception as error:
    repro.fail(state, error)
    raise
```

3. 研究プロジェクトのルートに [設定例](../README.md#入力と設定を用意する) の `analysis-real.yaml` を作ります。見本データで試す場合は、次を同じフォルダで実行し、設定の `data.mode` を `synthetic` にします。`data.input` は `/data/study.csv` です。

```bash
mkdir input-check-data &&
  printf 'id,value\n1,10\n2,20\n' > input-check-data/study.csv
```

4. 上の Docker コマンドを実行します。見本データで試すなら `REAL_DATA_DIR="$PWD/input-check-data"` とし、`IMAGE` には実際に作ったイメージ名を使います。
5. ホストの `outputs/tables/<ID>/summary.csv` を開きます。上の見本ならデータ行 2 行、列 2 列です。同じ ID の `outputs/repro/<ID>/<ID>_run.json` で、`status`、入力の SHA-256、出力のパスを確認します。

研究の最終解析で乱数やスレッド数を固定する方法は、記録機能の説明を確認してください。 [再現性の記録](docs/REPRODUCIBILITY.md#4-注意)

## テスト

`bash tools/run-tests.sh` で動作を確認できます。Docker 結合テストは、`AUDIT_TEST_PYTHON_IMAGE` と `AUDIT_TEST_PYTHON_LOCK` にイメージ名と確定記録のパスを指定すると実行します。
