#!/usr/bin/env bash
# Cài thêm phần mềm IT cho MDcore IT (Debian 12).
# Dùng:  bash mdcore-it-apps.sh          (hiện menu)
#        bash mdcore-it-apps.sh 1 3      (cài thẳng nhóm 1 và 3)
#        (không kèm số và có giao diện đồ họa thì mở cửa sổ cài đặt)
#        DRYRUN=1 bash mdcore-it-apps.sh 1   (chỉ mô phỏng, không cài)
set -uo pipefail

NAMES=(
  "Phân tích mạng"
  "Quản trị từ xa"
  "Giám sát hệ thống"
  "Cứu hộ và sao lưu"
  "Kiểm tra bảo mật"
  "Lập trình và script"
  "Docker (cần thêm dung lượng)"
  "Máy chủ web và CSDL (mở cổng mạng)"
  "Văn phòng: Word, Excel, PowerPoint (LibreOffice)"
)
PKGS=(
  "wireshark iftop nload nethogs arp-scan fping socat"
  "remmina remmina-plugin-rdp remmina-plugin-vnc sshfs ansible"
  "btop iotop sysstat lm-sensors"
  "clonezilla partclone foremost rclone"
  "lynis ufw fail2ban clamav"
  "build-essential python3-pip python3-venv shellcheck jq vim"
  "docker.io docker-compose"
  "nginx mariadb-server"
  "libreoffice-writer libreoffice-calc libreoffice-impress libreoffice-gtk3 libreoffice-l10n-vi fonts-liberation evince"
)

ID=""; PRETTY_NAME=""
[[ -r /etc/os-release ]] && . /etc/os-release
if [[ $PRETTY_NAME != *MDcore* ]]; then
  echo "File này dành cho MDcore IT. Máy đang chạy: ${PRETTY_NAME:-không rõ}" >&2
  [[ ${DRYRUN:-0} == 1 ]] || exit 1
fi

SUDO=(sudo); [[ $EUID -eq 0 ]] && SUDO=()

# ---------- Phần chạy bằng quyền root cho cửa sổ cài đặt ----------
if [[ ${1:-} == --root ]]; then
  shift
  [[ $EUID -eq 0 ]] || exit 1
  export DEBIAN_FRONTEND=noninteractive
  apt-get update && apt-get -y install "$@"
  exit
fi

# ---------- Cửa sổ cài đặt ----------
T="MDcore IT Setup"
# zenity không nhận tiếng Việt nếu máy chưa đặt bảng mã UTF-8
[[ $(locale charmap 2>/dev/null) == UTF-8 ]] || export LC_ALL=C.UTF-8
gui_setup() {
  local rows=() picked n p LIST=() LOG note="" rc
  zenity --question --title="$T" --width=420 --ok-label="Tiếp tục" --cancel-label="Thoát" \
    --text="<big><b>MDcore IT Setup</b></big>\n\nCài thêm bộ công cụ cho máy của bạn.\nCần kết nối mạng." || return 0
  for i in "${!NAMES[@]}"; do rows+=(FALSE $((i+1)) "${NAMES[$i]}"); done
  picked=$(zenity --list --checklist --title="$T" --width=560 --height=600 \
    --text="Chọn thành phần muốn cài:" --ok-label="Tiếp tục" --cancel-label="Thoát" \
    --column="Chọn" --column="Số" --column="Thành phần" --print-column=2 --separator=" " "${rows[@]}") || return 0
  for n in $picked; do read -ra p <<<"${PKGS[$((n-1))]}"; LIST+=("${p[@]}"); done
  if (( ${#LIST[@]} == 0 )); then zenity --info --title="$T" --text="Bạn chưa chọn gì."; return 0; fi
  [[ -d /run/live/medium ]] && note="\n\n<b>Đang chạy live:</b> phần mềm cài vào RAM và mất khi khởi động lại. Máy 2 GB chỉ nên cài ít."
  [[ " $picked " == *" 8 "* ]] && note+="\n\n<b>Máy chủ web</b> sẽ tự chạy và mở cổng mạng."
  zenity --question --title="$T" --width=480 --ok-label="Cài đặt" --cancel-label="Hủy" \
    --text="Sẽ cài:\n${LIST[*]}$note" || return 0
  LOG=$(mktemp /tmp/mdcore-setup.XXXXXX)
  pkexec bash "$(readlink -f "$0")" --root "${LIST[@]}" 2>&1 | tee "$LOG" |
    sed -u 's/^/# /' | zenity --progress --pulsate --auto-close --no-cancel --title="$T" --width=520 \
      --text="Đang cài đặt, vui lòng đợi..."
  rc=${PIPESTATUS[0]}
  if (( rc == 0 )); then
    zenity --info --title="$T" --width=380 --text="<b>Cài đặt hoàn tất.</b>"
  else
    zenity --error --title="$T" --width=520 --text="Cài đặt không thành công.\nXem chi tiết trong: $LOG"
  fi
}

if (( $# == 0 )) && [[ -n ${DISPLAY:-} && ${DRYRUN:-0} != 1 ]]; then
  if ! command -v zenity >/dev/null; then
    echo "Lần đầu chạy: cần cài 'zenity' để hiện cửa sổ (nhập mật khẩu sudo)."
    { "${SUDO[@]}" apt-get update && "${SUDO[@]}" apt-get install -y zenity; } ||
      echo "Không cài được zenity, chuyển sang menu chữ." >&2
  fi
  if command -v zenity >/dev/null; then gui_setup; exit; fi
fi

if (( $# == 0 )); then
  echo "===== MDcore IT: cài phần mềm ====="
  for i in "${!NAMES[@]}"; do
    printf ' %d) %s\n      %s\n' $((i+1)) "${NAMES[$i]}" "${PKGS[$i]}"
  done
  echo " 0) Thoát"
  read -rp "Chọn số (nhiều nhóm cách nhau bằng dấu cách): " -a CHOICE || exit 0
  set -- "${CHOICE[@]}"
fi

LIST=()
for n in "$@"; do
  [[ $n == 0 ]] && exit 0
  if [[ ! $n =~ ^[1-9]$ ]]; then echo "Bỏ qua lựa chọn sai: $n" >&2; continue; fi
  read -ra p <<<"${PKGS[$((n-1))]}"
  LIST+=("${p[@]}")
done
(( ${#LIST[@]} )) || { echo "Chưa chọn nhóm nào."; exit 1; }

if [[ ${DRYRUN:-0} == 1 ]]; then
  apt-get -s install "${LIST[@]}"
  exit
fi

if [[ -d /run/live/medium ]]; then
  echo
  echo "CẢNH BÁO: đang chạy live. Phần mềm cài vào RAM và mất khi khởi động lại."
  echo "Máy 2 GB chỉ nên cài một nhóm nhỏ."
fi
echo; echo "Sẽ cài: ${LIST[*]}"
read -rp "Tiếp tục? (c/K): " ok
[[ $ok == [cC] ]] || { echo "Đã hủy."; exit 0; }

"${SUDO[@]}" apt-get update || { echo "Không cập nhật được. Kiểm tra mạng (lệnh: nmtui)." >&2; exit 1; }
"${SUDO[@]}" apt-get install "${LIST[@]}" || { echo "Cài đặt không thành công, xem lỗi ở trên." >&2; exit 1; }
echo "XONG."
