#!/bin/bash
# ============================================================================
# 監視スクリプト: Azure Container Apps 可用性モニター
# ============================================================================
#
# このスクリプトは、Container Apps のリビジョンモード動作を観測するために
# 一定間隔で HTTP リクエストを送信し、レスポンスを記録します。
#
# 使用例:
#   ./scripts/monitor-app.sh --url https://sample-app.japaneast.azurecontainerapps.io
#   ./scripts/monitor-app.sh --url https://sample-app.japaneast.azurecontainerapps.io --interval 2 --format json
#
# ============================================================================

set -euo pipefail

# ============================================================================
# デフォルト値
# ============================================================================
URL=""
INTERVAL=1
FORMAT="text"  # text または json
OUTPUT=""
NO_SUMMARY=false

# 統計情報
TOTAL_REQUESTS=0
SUCCESS_REQUESTS=0
FAILED_REQUESTS=0
TOTAL_RESPONSE_TIME=0
# ホスト名カウント用（macOS bash 3.2 互換のため連想配列を使用しない）
HOSTNAMES=""
HOSTNAME_COUNTS_DATA=""

# ============================================================================
# ヘルプメッセージ
# ============================================================================
show_help() {
    cat << EOF
使用方法: $(basename "$0") [オプション]

Azure Container Apps の可用性を監視し、リビジョン情報を記録します。

必須オプション:
  --url <URL>           監視対象のエンドポイント URL

オプション:
  --interval <秒>       リクエスト間隔（デフォルト: 1 秒）
  --format <形式>       出力形式: text または json（デフォルト: text）
  --output <ファイル>   結果を保存するファイル
  --no-summary          終了時のサマリー表示を抑制
  --help                このヘルプを表示

使用例:
  $(basename "$0") --url https://sample-app.japaneast.azurecontainerapps.io
  $(basename "$0") --url https://sample-app.japaneast.azurecontainerapps.io --interval 2
  $(basename "$0") --url https://sample-app.japaneast.azurecontainerapps.io --format json --output results.json

EOF
}

# ============================================================================
# 引数解析
# ============================================================================
parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --url)
                URL="$2"
                shift 2
                ;;
            --interval)
                INTERVAL="$2"
                shift 2
                ;;
            --format)
                FORMAT="$2"
                shift 2
                ;;
            --output)
                OUTPUT="$2"
                shift 2
                ;;
            --no-summary)
                NO_SUMMARY=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                echo "エラー: 不明なオプション: $1" >&2
                show_help
                exit 1
                ;;
        esac
    done

    # 必須パラメータのチェック
    if [[ -z "$URL" ]]; then
        echo "エラー: --url オプションは必須です" >&2
        show_help
        exit 1
    fi

    # FORMAT のバリデーション
    if [[ "$FORMAT" != "text" && "$FORMAT" != "json" ]]; then
        echo "エラー: --format は 'text' または 'json' を指定してください" >&2
        exit 1
    fi
}

# ============================================================================
# 出力関数
# ============================================================================
output_line() {
    local line="$1"
    echo "$line"
    if [[ -n "$OUTPUT" ]]; then
        echo "$line" >> "$OUTPUT"
    fi
}

# ============================================================================
# リクエスト送信
# ============================================================================
send_request() {
    local timestamp
    local response_time
    local http_code
    local body
    local hostname
    local curl_output

    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    # curl でリクエスト送信
    # -s: サイレント、-w: 書式指定（time_totalとhttp_codeを取得）
    # --retry: リトライ回数、--retry-delay: リトライ間隔
    # --retry-connrefused: 接続拒否時もリトライ、--retry-all-errors: 全エラーでリトライ
    curl_output=$(curl -s -w "\n%{time_total}\n%{http_code}" \
        --connect-timeout 5 \
        --max-time 10 \
        --retry 2 \
        --retry-delay 1 \
        --retry-connrefused \
        --retry-all-errors \
        "$URL" 2>/dev/null) || {
        curl_output=""
        http_code="000"
        response_time=0
    }

    # レスポンスを分割（最後から2行目がtime_total、最後の行がHTTPステータスコード）
    if [[ -n "$curl_output" ]]; then
        http_code=$(echo "$curl_output" | tail -n1)
        local time_total
        time_total=$(echo "$curl_output" | tail -n2 | head -n1)
        body=$(echo "$curl_output" | sed '$d' | sed '$d')
        # time_total は秒単位（小数）なので、ミリ秒に変換
        response_time=$(echo "$time_total" | awk '{printf "%.0f", $1 * 1000}')
    else
        http_code="000"
        body=""
        response_time=0
    fi

    # ホスト名を抽出
    if [[ -n "$body" ]] && command -v jq &> /dev/null; then
        hostname=$(echo "$body" | jq -r '.hostname // "unknown"' 2>/dev/null) || hostname="unknown"
        version=$(echo "$body" | jq -r '.version // "unknown"' 2>/dev/null) || version="unknown"
    else
        hostname="unknown"
        version="unknown"
    fi

    # 統計更新
    ((TOTAL_REQUESTS++)) || true
    TOTAL_RESPONSE_TIME=$((TOTAL_RESPONSE_TIME + response_time))

    if [[ "$http_code" == "200" ]]; then
        ((SUCCESS_REQUESTS++)) || true
        # ホスト名カウント更新（連想配列を使わない方法）
        update_hostname_count "$hostname"
    else
        ((FAILED_REQUESTS++)) || true
    fi

    # 出力
    if [[ "$FORMAT" == "json" ]]; then
        local json_line
        json_line=$(jq -n \
            --arg ts "$timestamp" \
            --arg status "$http_code" \
            --arg rt "${response_time}ms" \
            --arg hn "$hostname" \
            --arg ver "$version" \
            '{timestamp: $ts, status: $status, response_time: $rt, hostname: $hn, version: $ver}')
        output_line "$json_line"
    else
        output_line "$timestamp | $http_code | ${response_time}ms | $hostname | v$version"
    fi
}

# ============================================================================
# ホスト名カウント関数（macOS bash 3.2 互換）
# ============================================================================
update_hostname_count() {
    local hostname="$1"
    local found=false
    local new_data=""

    # 既存のホスト名を検索してカウント更新
    while IFS='|' read -r h c; do
        if [[ -z "$h" ]]; then continue; fi
        if [[ "$h" == "$hostname" ]]; then
            new_data="${new_data}${h}|$((c + 1))"$'\n'
            found=true
        else
            new_data="${new_data}${h}|${c}"$'\n'
        fi
    done <<< "$HOSTNAME_COUNTS_DATA"

    # 新しいホスト名の場合は追加
    if [[ "$found" == false ]]; then
        new_data="${new_data}${hostname}|1"$'\n'
    fi

    HOSTNAME_COUNTS_DATA="$new_data"
}

get_hostname_count() {
    local hostname="$1"
    while IFS='|' read -r h c; do
        if [[ "$h" == "$hostname" ]]; then
            echo "$c"
            return
        fi
    done <<< "$HOSTNAME_COUNTS_DATA"
    echo "0"
}

# ============================================================================
# サマリー表示
# ============================================================================
show_summary() {
    if [[ "$NO_SUMMARY" == true ]]; then
        return
    fi

    local avg_response_time=0
    if [[ $TOTAL_REQUESTS -gt 0 ]]; then
        avg_response_time=$((TOTAL_RESPONSE_TIME / TOTAL_REQUESTS))
    fi

    local success_rate=0
    if [[ $TOTAL_REQUESTS -gt 0 ]]; then
        success_rate=$(echo "scale=1; $SUCCESS_REQUESTS * 100 / $TOTAL_REQUESTS" | bc)
    fi

    echo ""
    echo "--- Summary ---"
    echo "Total requests: $TOTAL_REQUESTS"
    echo "Success rate: ${success_rate}% ($SUCCESS_REQUESTS/$TOTAL_REQUESTS)"
    echo "Avg response time: ${avg_response_time}ms"
    echo "Hostname distribution:"

    # ホスト名分布を表示（連想配列を使わない方法）
    while IFS='|' read -r hostname count; do
        if [[ -z "$hostname" ]]; then continue; fi
        local percentage
        percentage=$(echo "scale=1; $count * 100 / $TOTAL_REQUESTS" | bc)
        echo "  $hostname: $count (${percentage}%)"
    done <<< "$HOSTNAME_COUNTS_DATA"
}

# ============================================================================
# シグナルハンドラ
# ============================================================================
cleanup() {
    echo ""
    echo "監視を終了します..."
    show_summary
    exit 0
}

# ============================================================================
# メイン処理
# ============================================================================
main() {
    parse_args "$@"

    # jq の存在確認
    if ! command -v jq &> /dev/null; then
        echo "警告: jq がインストールされていません。ホスト名の抽出が制限されます。" >&2
    fi

    # bc の存在確認
    if ! command -v bc &> /dev/null; then
        echo "エラー: bc がインストールされていません。サマリー計算に必要です。" >&2
        exit 1
    fi

    # 出力ファイルの初期化
    if [[ -n "$OUTPUT" ]]; then
        : > "$OUTPUT"
    fi

    # シグナルハンドラの設定
    trap cleanup SIGINT SIGTERM

    echo "監視を開始します: $URL"
    echo "間隔: ${INTERVAL}秒"
    echo "Ctrl+C で終了"
    echo ""

    # ヘッダー出力（テキスト形式のみ）
    if [[ "$FORMAT" == "text" ]]; then
        output_line "タイムスタンプ          | ステータス | 応答時間 | ホスト名                              | バージョン"
        output_line "------------------------|------------|----------|---------------------------------------|------------"
    fi

    # メインループ
    while true; do
        send_request
        sleep "$INTERVAL"
    done
}

# スクリプトが直接実行された場合のみ main を呼び出す
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
