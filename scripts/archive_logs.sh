#!/usr/bin/env bash
# Archive rotated service logs to S3. Deletes local files only after the upload is verified.
set -euo pipefail

main() {
  : "${S3_BUCKET:?set S3_BUCKET}"
  : "${AWS_REGION:?set AWS_REGION}"
  local log_root="${LOG_ROOT:-/var/log/services}"
  local days="${RETENTION_DAYS:-7}"
  local dry_run="${DRY_RUN:-true}"
  local work_root="${WORK_DIR:-/var/tmp}"
  local host stamp svc_dir svc work list archive key local_size remote_size failed=0
  host="$(hostname -s)"
  stamp="$(date -u +%Y%m%dT%H%M%SZ)"

  # Only one run per host at a time
  exec 9>"$work_root/log-archive.lock"
  flock -n 9 || { echo "Another run is active"; return 1; }

  work="$(mktemp -d "$work_root/log-archive.XXXXXX")"
  trap "rm -rf -- '$work'" EXIT

  for svc_dir in "$log_root"/*/; do
    [ -d "$svc_dir" ] || continue
    svc="$(basename "$svc_dir")"
    list="$work/$svc.list"

    # Rotated files only (app.log-20261213, app.log.1.gz); never the live app.log
    ( cd "$svc_dir" && find . -type f \( -name '*.log-*' -o -name '*.log.*' \) \
        -mtime +"$((days - 1))" -print0 ) > "$list"
    [ -s "$list" ] || { echo "[$svc] nothing to archive"; continue; }

    echo "[$svc] $(tr -cd '\0' < "$list" | wc -c) file(s) older than $days day(s)"
    if [ "$dry_run" != "false" ]; then
      tr '\0' '\n' < "$list"
      continue
    fi

    archive="$work/${svc}_${host}_${stamp}.tar.gz"
    key="logs/$svc/$host/$(date -u +%Y/%m/%d)/$(basename "$archive")"

    if tar -C "$svc_dir" --null -T "$list" -czf "$archive" \
       && gzip -t "$archive" \
       && local_size="$(stat -c %s "$archive")" \
       && aws s3 cp "$archive" "s3://$S3_BUCKET/$key" --region "$AWS_REGION" \
            --checksum-algorithm SHA256 --only-show-errors \
       && remote_size="$(aws s3api head-object --bucket "$S3_BUCKET" --key "$key" \
            --region "$AWS_REGION" --query ContentLength --output text)" \
       && [ "$local_size" = "$remote_size" ]; then
      ( cd "$svc_dir" && xargs -0 rm -f -- < "$list" )
      echo "[$svc] uploaded s3://$S3_BUCKET/$key ($local_size bytes), local files removed"
    else
      echo "[$svc] FAILED, local files kept" >&2
      failed=1
    fi
    rm -f -- "$archive"
  done
  return "$failed"
}

main "$@"; exit
