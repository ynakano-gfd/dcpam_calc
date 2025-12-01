#!/usr/bin/env ruby
# coding: utf-8
##auto_process.sh から呼び出されるテンプレート。

##TARGET_MONTH の数値に応じて、対象期間（月または年）のデータを読み込み、自動範囲調整（エラー回避）を行ってPDFを出力する。

require "numru/ggraph"
include NumRu

# ----------------------------------------------------------------------
# 1. 設定
# ----------------------------------------------------------------------
file_vars = [
  'AMFlondiv.nc', 'AMFlatdiv.nc', 'AMFsigdiv.nc',
  'AMFdivall.nc', 'Pgradient.nc', 'Corioli.nc'
]

styles = {
  'AMFlondiv' => { index: 17, type: 1 },
  'AMFlatdiv' => { index: 40, type: 1 },
  'AMFsigdiv' => { index: 20, type: 1 },
  'AMFdivall' => { index: 30, type: 1 },
  'Pgradient' => { index: 1, type: 1 },
  'Corioli'   => { index: 80, type: 1 }
}

target_sigma = 0.15

# ▼▼▼ sedで書き換える対象行 ▼▼▼
TARGET_MONTH = 1
# ▲▲▲▲▲▲▲▲▲▲▲▲▲▲▲▲▲▲▲▲▲

# --- 時間定義 ---
start_day = 3286
days_in_months = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
month_names = %w(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec)

# ----------------------------------------------------------------------
# 2. 期間計算 (年平均対応)
# ----------------------------------------------------------------------

if TARGET_MONTH == 13
  # --- 年平均 (Annual Mean) ---
  range = 3286..3650
  target_name = "Annual Mean"
  puts "--- Processing: Annual Mean (Yearly) ---"
  
elsif TARGET_MONTH >= 1 && TARGET_MONTH <= 12
  # --- 月平均 (Monthly Mean) ---
  days_before = days_in_months[0...(TARGET_MONTH - 1)].sum
  current_start = start_day + days_before
  current_end   = current_start + days_in_months[TARGET_MONTH - 1] - 0.01
  
  range = current_start..current_end
  target_name = month_names[TARGET_MONTH - 1]
  puts "--- Processing Month: #{TARGET_MONTH} (#{target_name}) ---"
  
else
  puts "Error: Invalid Month Number"
  exit
end

# ----------------------------------------------------------------------
# 3. データ処理
# ----------------------------------------------------------------------
processed_profiles = []

file_vars.each do |filename|
  var_name = File.basename(filename, ".*")
  begin
    gphys_in = GPhys::IO.open(filename, var_name)
    gphys_cut = gphys_in.cut('sig' => target_sigma).cut('time' => range)
    
    if gphys_cut.val.length > 0
      gphys_mean = gphys_cut.average('lon').average('time')
      gphys_mean.name = var_name
      if gphys_mean.max.val.finite?
        processed_profiles << gphys_mean
      end
    end
  rescue; end
end

if processed_profiles.empty?
  puts "  No Data. Skip."
  exit
end

# ----------------------------------------------------------------------
# 4. 安全装置: 描画範囲(min/max)の自動計算
# ----------------------------------------------------------------------
all_max = processed_profiles.map { |d| d.max.val.to_f }.max
all_min = processed_profiles.map { |d| d.min.val.to_f }.min
data_range = all_max - all_min

# 幅がほぼゼロなら強制的に広げる
if data_range.abs < 1.0e-9
  center = (all_max + all_min) / 2.0
  if center.abs < 1.0e-9
    plot_min, plot_max = -1.0e-5, 1.0e-5
  else
    plot_min = center * 0.9
    plot_max = center * 1.1
  end
else
  margin = data_range * 0.1
  plot_min = all_min - margin
  plot_max = all_max + margin
end

# ----------------------------------------------------------------------
# 5. 可視化
# ----------------------------------------------------------------------

# ファイル名の決定
if TARGET_MONTH == 13
  output_filename = "plot_ymean"  # 年平均用
else
  file_number = sprintf("%02d", TARGET_MONTH)
  output_filename = "plot_#{file_number}" # 月平均用
end

DCL.swpset('fname', output_filename)
DCL.gropn(2) 
DCL.uzfact(0.7)

# 1つ目
first_data = processed_profiles[0]
first_style = styles[first_data.name] || {index: 1, type: 1}

GGraph.line(
  first_data, true,
  title: "#{target_name}",
  min: plot_min, max: plot_max,
  index: first_style[:index], type: first_style[:type]
)

# 2つ目以降
processed_profiles[1..-1].each do |data|
  st = styles[data.name] || {index: 1, type: 1}
  GGraph.line(data, false, index: st[:index], type: st[:type])
end

# 凡例
lx = 0.82; ly = 0.52; dy = 0.04; len = 0.06
processed_profiles.each_with_index do |data, i|
  st = styles[data.name] || {index: 1, type: 1}
  cy = ly - (i * dy)
  DCL.sgplzv([lx, lx + len], [cy, cy], st[:type], st[:index])
  DCL.sgtxzv(lx + len + 0.01, cy, data.name, 0.018, 0, -1, 1)
end

DCL.grcls
puts "  -> Created: #{output_filename}.pdf"
