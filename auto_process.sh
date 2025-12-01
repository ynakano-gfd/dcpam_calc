#!/bin/bash

###指定した複数のディレクトリを巡回し、1月〜12月＋年平均（計13枚）の図を作成する。
###template_plot.rb の月指定部分を書き換えて実行し、作成されたPDFを高解像度JPGに変換・回転・移動・保存する。

# ==============================================================================
# 設定
# ==============================================================================

# 1. 解析対象のディレクトリリスト
dirs=(
  "/WORK04/ynakano/ape0"
  "/WORK04/ynakano/ape90"
  "/WORK06/ynakano/ape23"
  "/WORK08/ynakano/ape40"
  "/WORK08/ynakano/ape50"
  "/WORK08/ynakano/ape60"
  "/WORK06/ynakano/E0"
  "/WORK06/ynakano/E23"
  "/WORK06/ynakano/E54"
  "/WORK06/ynakano/E85"
  "/WORK06/ynakano/Mari0"
  "/WORK06/ynakano/Mari23"
  "/WORK06/ynakano/Mari54"
  "/WORK06/ynakano/Mari85"
)

# 2. テンプレートRubyスクリプトのパス
SCRIPT_DIR=$(pwd)
TEMPLATE_FILE="${SCRIPT_DIR}/template_plot.rb"

# 3. 画像保存先
OUTPUT_BASE_DIR="$HOME/AMFFigs/AMgraph_sig015"

# 4. 画像変換設定
DENSITY="300"
QUALITY="100"

# ==============================================================================
# 処理開始
# ==============================================================================

if [ ! -f "$TEMPLATE_FILE" ]; then
    echo "エラー: テンプレートファイル ($TEMPLATE_FILE) が見つかりません。"
    exit 1
fi

echo "--- 全自動処理を開始します (解像度: ${DENSITY}dpi) ---"

for target_dir in "${dirs[@]}"; do
    echo "=================================================="
    echo "Target Directory: $target_dir"

    if [ ! -d "$target_dir" ]; then
        echo "  スキップ: ディレクトリが存在しません"
        continue
    fi

    exp_name=$(basename "$target_dir")
    save_dir="${OUTPUT_BASE_DIR}/${exp_name}"
    mkdir -p "$save_dir"
    echo "  Output Directory: $save_dir"

    cd "$target_dir" || exit

    # --------------------------------------------------
    # 1月〜12月 + 年平均(13) のループ処理
    # --------------------------------------------------
    for m in {1..13}; do
        
        # --- ファイル名の決定ロジック ---
        if [ $m -eq 13 ]; then
            # 年平均の場合
            pdf_file="plot_ymean.pdf"
            jpg_name="${exp_name}_plot_ymean.jpg"
        else
            # 月平均の場合
            fmt_month=$(printf "%02d" $m)
            pdf_file="plot_${fmt_month}.pdf"
            jpg_name="${exp_name}_plot${fmt_month}.jpg"
        fi

        # 実行用Ruby作成
        temp_rb="run_temp_${exp_name}.rb"
        sed "s/TARGET_MONTH = 1/TARGET_MONTH = $m/" "$TEMPLATE_FILE" > "$temp_rb"
        chmod +x "$temp_rb"

        # Ruby実行
        ./"$temp_rb" > /dev/null

        # 変換処理
        if [ -f "$pdf_file" ]; then
            convert -density "$DENSITY" "$pdf_file" -alpha remove -rotate 90 -quality "$QUALITY" "$jpg_name"
            
            mv "$jpg_name" "$save_dir/"
            echo "    -> Generated: $jpg_name"
            rm "$pdf_file"
        else
            echo "    警告: $pdf_file が生成されませんでした (m=$m)"
        fi

        rm "$temp_rb"
    done

    echo "  完了: $exp_name"
done

echo "=================================================="
echo "全ての処理が完了しました。"
