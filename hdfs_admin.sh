#!/usr/bin/env bash
set -euo pipefail
HDFS_BASE="${HDFS_BASE:-/user/hadoop}"
: "${HADOOP_HOME:=$(dirname "$(dirname "$(command -v hdfs)")")}"

need() { command -v "$1" >/dev/null 2>&1 || { echo "Thiếu lệnh: $1" >&2; exit 1; }; }
need hdfs; need hadoop

usage() {
cat <<EOF
Cú pháp: $0 <group> <action> [args...]

Ví dụ:
  ./hdfs_admin.sh dir create input
  ./hdfs_admin.sh file put iris.csv
  ./hdfs_admin.sh file cat iris.csv
  ./hdfs_admin.sh file get iris.csv ./download
EOF
}

to_hdfs_path() {
  local p="${1:-}"
  [[ -z "$p" ]] && { echo ""; return; }
  if [[ "$p" == rel:* ]]; then
    echo "$HDFS_BASE/${p#rel:}"
  elif [[ "$p" = /* ]]; then
    echo "$p"
  else
    echo "$HDFS_BASE/$p"
  fi
}

resolve_file_path() {
  local f="${1:?Cần tên file hoặc đường dẫn}"
  if [[ "$f" == */* || "$f" == rel:* || "$f" == /* ]]; then
    to_hdfs_path "$f"
  else
    echo "$HDFS_BASE/input/$f"
  fi
}

dir_create() { hdfs dfs -mkdir -p "$(to_hdfs_path "${1:-$HDFS_BASE}")"; }
dir_list()   { hdfs dfs -ls -h "$(to_hdfs_path "${1:-$HDFS_BASE}")" || true; }
dir_rm()     { hdfs dfs -rm -r -f "$(to_hdfs_path "${1:?Cần path}")"; }
dir_mv()     { hdfs dfs -mv "$(to_hdfs_path "${1:?Cần src}")" "$(to_hdfs_path "${2:?Cần dst}")"; }

file_put() {
  local src="${1:?Cần localfile}"; local dst_rel="${2:-input}"
  [[ -f "$src" ]] || { echo "Không thấy file local: $src" >&2; exit 1; }
  local dst; dst="$(to_hdfs_path "$dst_rel")"
  echo "Upload $src → $dst/"
  hdfs dfs -mkdir -p "$dst"
  hdfs dfs -put -f "$src" "$dst/"
  hdfs dfs -ls "$dst"
}

file_get() {
  local in="${1:?Cần tên file hoặc đường dẫn}"; local out="${2:-.}"
  local hp; hp="$(resolve_file_path "$in")"
  echo "Download $hp → $out/"
  mkdir -p "$out"
  hdfs dfs -get -f "$hp" "$out"/
}

file_cat() {
  local in="${1:?Cần tên file hoặc đường dẫn}"
  local hp; hp="$(resolve_file_path "$in")"
  echo "Hiển thị nội dung $hp"
  hdfs dfs -cat "$hp"
}

file_head() {
  local in="${1:?Cần tên file hoặc đường dẫn}"; local n="${2:-10}"
  local hp; hp="$(resolve_file_path "$in")"
  echo "Hiển thị $n dòng đầu của $hp"
  hdfs dfs -cat "$hp" | head -n "$n"
}

file_rm() {
  local in="${1:?Cần tên file hoặc đường dẫn}"
  local hp; hp="$(resolve_file_path "$in")"
  echo "Xoá $hp"
  hdfs dfs -rm -f "$hp"
}

group="${1:-}"; action="${2:-}"
shift $(( $#>0 ? 1 : 0 ))
shift $(( $#>0 ? 1 : 0 )) || true

case "$group:$action" in
  dir:create) dir_create "${1:-}";;
  dir:list)   dir_list   "${1:-}";;
  dir:rm)     dir_rm     "${1:-}";;
  dir:mv)     dir_mv     "${1:-}" "${2:-}";;

  file:put)   file_put   "${1:-}" "${2:-}";;
  file:get)   file_get   "${1:-}" "${2:-}";;
  file:cat)   file_cat   "${1:-}";;
  file:head)  file_head  "${1:-}" "${2:-}";;
  file:rm)    file_rm    "${1:-}";;

  *) usage;;
esac
