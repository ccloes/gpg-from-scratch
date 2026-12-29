#!/usr/bin/env bash
# Optional Quest 7 infrastructure: one shared S3 bucket + one tiny IAM user per student.
# Run with YOUR admin AWS credentials (profile/SSO), via admin/Makefile.
#   deaddrop-aws.sh bucket              create the bucket (static website for index.html, private drops, objects expire after 7 days)
#   deaddrop-aws.sh web [FILE]          upload the HTML page to the bucket's static website (default: scroll/write-to-the-guildmaster.html)
#   deaddrop-aws.sh policy              create/update the shared student policy (with a hard expiry)
#   deaddrop-aws.sh student NAME...     create IAM user(s) + access keys → admin/out/<name>.env
#   deaddrop-aws.sh audit               list what's in the bucket and who has access
#   deaddrop-aws.sh teardown            delete every student user, the policy, and the bucket (asks first)
#
# What students CAN do: list + read EVERYTHING in the bucket, write keys/<their-name>.pub.asc, write under drop/.
# That is deliberate: the bucket is "untrusted storage". Only encryption keeps the drops private.
set -euo pipefail
# Teaching aid: print main commands (aws) right before they run. Silence with: make TRACE=0 <target>
exec 3>&2
_echo_cmd() { if [ "${TRACE:-1}" = 1 ]; then { printf '  $'; printf ' %q' "$@"; printf '\n'; } >&3; fi; }
aws() { _echo_cmd aws "$@"; command aws "$@"; }
ADMIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$ADMIN/.." && pwd)"
say() { printf '%s\n' "$*"; }
die() { printf '❌ %s\n' "$*" >&2; exit 1; }
# shellcheck disable=SC1091
[ -f "$ADMIN/.env" ] && { set -a; . "$ADMIN/.env"; set +a; }
command -v aws >/dev/null || die "AWS CLI not installed"
BUCKET="${DEADDROP_BUCKET:?Set DEADDROP_BUCKET in admin/.env}"
REGION="${AWS_DEFAULT_REGION:-us-west-2}"
EXPIRES_HOURS="${EXPIRES_HOURS:-24}"
IAM_PATH="/gpglab/"
POLICY_NAME="gpglab-deaddrop-policy"
ACCOUNT="$(aws sts get-caller-identity --query Account --output text)"
POLICY_ARN="arn:aws:iam::$ACCOUNT:policy$IAM_PATH$POLICY_NAME"

expiry() { date -u -d "+$EXPIRES_HOURS hours" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -v "+${EXPIRES_HOURS}H" +%Y-%m-%dT%H:%M:%SZ; }
website_url() { printf 'https://%s.s3.%s.amazonaws.com/index.html\n' "$BUCKET" "$REGION"; }

policy_doc() {
  cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    { "Sid": "ListTheBucket", "Effect": "Allow", "Action": "s3:ListBucket", "Resource": "arn:aws:s3:::$BUCKET" },
    { "Sid": "ReadEverything", "Effect": "Allow", "Action": "s3:GetObject", "Resource": "arn:aws:s3:::$BUCKET/*" },
    { "Sid": "PublishOwnPublicKey", "Effect": "Allow", "Action": "s3:PutObject",
      "Resource": "arn:aws:s3:::$BUCKET/keys/\${aws:PrincipalTag/Student}.pub.asc" },
    { "Sid": "LeaveDrops", "Effect": "Allow", "Action": "s3:PutObject", "Resource": "arn:aws:s3:::$BUCKET/drop/*" },
    { "Sid": "HardExpiry", "Effect": "Deny", "Action": "*", "Resource": "*",
      "Condition": { "DateGreaterThan": { "aws:CurrentTime": "$(expiry)" } } }
  ]
}
EOF
}

cmd_bucket() {
  if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then say "🟢 Bucket $BUCKET exists"; else
    if [ "$REGION" = us-east-1 ]; then aws s3api create-bucket --bucket "$BUCKET" >/dev/null
    else aws s3api create-bucket --bucket "$BUCKET" --create-bucket-configuration LocationConstraint="$REGION" >/dev/null; fi
    say "🪣 Created s3://$BUCKET in $REGION"
  fi
  # Allow a bucket policy for public read of index.html only; keep ACLs blocked and keys/ + drop/ private.
  aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=false,RestrictPublicBuckets=false
  aws s3api put-bucket-website --bucket "$BUCKET" --website-configuration \
    '{"IndexDocument":{"Suffix":"index.html"}}'
  aws s3api put-bucket-policy --bucket "$BUCKET" --policy "$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [{
    "Sid": "PublicReadWebsite",
    "Effect": "Allow",
    "Principal": "*",
    "Action": "s3:GetObject",
    "Resource": "arn:aws:s3:::$BUCKET/index.html"
  }]
}
EOF
)"
  aws s3api put-bucket-tagging --bucket "$BUCKET" --tagging 'TagSet=[{Key=Lab,Value=gpg-lab}]'
  aws s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration \
    '{"Rules":[{"ID":"expire-drops","Status":"Enabled","Filter":{"Prefix":""},"Expiration":{"Days":7}}]}'
  say "🌐 Static website enabled (only index.html is public; keys/ and drop/ remain private): $(website_url)"
  [ -f "$ROOT/scroll/write-to-the-guildmaster.html" ] && cmd_web || true
}

cmd_web() {
  local html="${1:-$ROOT/scroll/write-to-the-guildmaster.html}"
  [ -f "$html" ] || die "$html not found. Run: make seal (or make page)"
  aws s3 cp "$html" "s3://$BUCKET/index.html" --content-type "text/html; charset=utf-8" >/dev/null
  say "🌐 Uploaded $(basename "$html") → $(website_url)"
}

cmd_policy() {
  doc="$(policy_doc)"
  if aws iam get-policy --policy-arn "$POLICY_ARN" >/dev/null 2>&1; then
    # Keep at most 5 versions: delete the oldest non-default one first.
    old="$(aws iam list-policy-versions --policy-arn "$POLICY_ARN" --query 'Versions[?IsDefaultVersion==`false`].VersionId' --output text | awk '{print $NF}')"
    [ "$(aws iam list-policy-versions --policy-arn "$POLICY_ARN" --query 'length(Versions)')" -ge 5 ] && [ -n "$old" ] &&
      aws iam delete-policy-version --policy-arn "$POLICY_ARN" --version-id "$old"
    aws iam create-policy-version --policy-arn "$POLICY_ARN" --policy-document "$doc" --set-as-default >/dev/null
    say "🔁 Updated $POLICY_NAME (expires $(expiry))"
  else
    aws iam create-policy --path "$IAM_PATH" --policy-name "$POLICY_NAME" --policy-document "$doc" >/dev/null
    say "📜 Created $POLICY_NAME (expires $(expiry))"
  fi
}

cmd_student() {
  [ $# -gt 0 ] || die "usage: deaddrop-aws.sh student NAME..."
  aws iam get-policy --policy-arn "$POLICY_ARN" >/dev/null 2>&1 || die "Create the policy first: make deaddrop-policy"
  mkdir -p "$ADMIN/out"; chmod 700 "$ADMIN/out"
  for s in "$@"; do
    [[ "$s" =~ ^[a-z][a-z0-9]{1,15}$ ]] || die "Bad student name '$s' (lowercase letters/digits, 2-16 chars)"
    user="gpglab-$s"
    if ! aws iam get-user --user-name "$user" >/dev/null 2>&1; then
      aws iam create-user --path "$IAM_PATH" --user-name "$user" --tags "Key=Student,Value=$s" "Key=Lab,Value=gpg-lab" >/dev/null
    fi
    aws iam attach-user-policy --user-name "$user" --policy-arn "$POLICY_ARN"
    read -r akid secret < <(aws iam create-access-key --user-name "$user" --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text)
    umask 077
    cat >"$ADMIN/out/$s.env" <<EOF
# Cipher Guild S3 Dead Drop keys for $s. SECRET: add these lines to your .env, then delete this file.
export AWS_ACCESS_KEY_ID=$akid
export AWS_SECRET_ACCESS_KEY=$secret
export AWS_DEFAULT_REGION=$REGION
export DEADDROP_BUCKET=$BUCKET
EOF
    say "👤 $user → admin/out/$s.env"
  done
}

cmd_audit() {
  say "🪣 s3://$BUCKET"; aws s3 ls "s3://$BUCKET" --recursive || true
  say "👥 Students:"; aws iam list-users --path-prefix "$IAM_PATH" --query 'Users[].UserName' --output text | tr '\t' '\n'
}

cmd_teardown() {
  read -r -p "Delete ALL gpglab students, the policy and s3://$BUCKET? Type yes: " ok; [ "$ok" = yes ] || die "Aborted"
  for user in $(aws iam list-users --path-prefix "$IAM_PATH" --query 'Users[].UserName' --output text); do
    for k in $(aws iam list-access-keys --user-name "$user" --query 'AccessKeyMetadata[].AccessKeyId' --output text); do
      aws iam delete-access-key --user-name "$user" --access-key-id "$k"; done
    aws iam detach-user-policy --user-name "$user" --policy-arn "$POLICY_ARN" 2>/dev/null || true
    aws iam delete-user --user-name "$user"; say "🗑️  $user"
  done
  if aws iam get-policy --policy-arn "$POLICY_ARN" >/dev/null 2>&1; then
    for v in $(aws iam list-policy-versions --policy-arn "$POLICY_ARN" --query 'Versions[?IsDefaultVersion==`false`].VersionId' --output text); do
      aws iam delete-policy-version --policy-arn "$POLICY_ARN" --version-id "$v"; done
    aws iam delete-policy --policy-arn "$POLICY_ARN"; say "🗑️  $POLICY_NAME"
  fi
  if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
    aws s3 rb "s3://$BUCKET" --force >/dev/null; say "🗑️  s3://$BUCKET"
  fi
  find "$ADMIN/out" -name '*.env' -type f -delete 2>/dev/null || true
  say "🧹 Dead Drop torn down."
}

c="${1:-}"; shift || true
case "$c" in
  bucket) cmd_bucket ;;
  web) cmd_web "$@" ;;
  policy) cmd_policy ;;
  student) cmd_student "$@" ;;
  audit) cmd_audit ;;
  teardown) cmd_teardown ;;
  *) die "usage: deaddrop-aws.sh bucket|web [FILE]|policy|student NAME...|audit|teardown" ;;
esac
