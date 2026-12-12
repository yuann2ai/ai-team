#!/usr/bin/env python3
"""Rotate the active Orca Antigravity account when usage meets a threshold (macOS port).

Reads `orca account list --json`. If the active Antigravity account's max usage
(weekly and buckets) is >= --threshold, switches to the lowest-usage account
below the threshold and verifies the switch.

Exit codes: 0 ok/switched/dry-run, 1 error, 2 no candidate account.
Log line format matches the Windows original (agy-account-rotate.ps1).
"""
import argparse
import datetime
import json
import os
import subprocess
import sys

DEFAULT_ORCA = "/Applications/Orca.app/Contents/Resources/bin/orca"
DEFAULT_LOG = os.path.expanduser("~/Library/Application Support/agy-rotate/rotate.log")


def orca_cli():
    return os.environ.get("ORCA_CLI_COMMAND") or DEFAULT_ORCA


def write_log(path, threshold, active_email, usage_text, decision, detail=""):
    ts = datetime.datetime.now().astimezone().isoformat(timespec="seconds")
    email = active_email or "unknown"
    line = f"{ts} | active={email} | usage={usage_text} | threshold={threshold:g}% | decision={decision}"
    if detail:
        line += f" | detail={detail}"
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "a", encoding="utf-8") as f:
        f.write(line + "\n")
    print(line)
    return line


def run_orca_json(args):
    proc = subprocess.run([orca_cli(), *args], capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError(f"orca exited {proc.returncode} for: {' '.join(args)}")
    text = proc.stdout.strip()
    if not text:
        raise RuntimeError(f"orca returned empty output for: {' '.join(args)}")
    payload = json.loads(text)
    if payload.get("ok") is not True:
        raise RuntimeError(f"orca ok != true for: {' '.join(args)}")
    return payload


def max_used_percent(rate_limits):
    if not rate_limits:
        return None
    values = []
    weekly = (rate_limits.get("weekly") or {}).get("usedPercent")
    if isinstance(weekly, (int, float)):
        values.append(float(weekly))
    for bucket in rate_limits.get("buckets") or []:
        pct = (bucket or {}).get("usedPercent")
        if isinstance(pct, (int, float)):
            values.append(float(pct))
    return max(values) if values else None


def find_active(accounts, active_id):
    if active_id:
        for entry in accounts:
            if entry.get("accountId") == active_id:
                return entry
    for entry in accounts:
        if entry.get("active") is True:
            return entry
    return None


def best_candidate(accounts, active_id, limit):
    best = None
    for entry in accounts:
        acct_id = entry.get("accountId")
        if not acct_id or acct_id == active_id:
            continue
        usage = max_used_percent(entry.get("rateLimits"))
        if usage is None or usage >= limit:
            continue
        if best is None or usage < best["usage"]:
            best = {
                "account_id": acct_id,
                "email": entry.get("email") or "unknown",
                "usage": usage,
            }
    return best


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--threshold", type=float, default=80.0, help="switch when active usage >= this (0-100)")
    parser.add_argument("--dry-run", action="store_true", help="log what would happen, do not switch")
    parser.add_argument("--log-path", default=DEFAULT_LOG)
    parser.add_argument("--input-json", help="read account list from a file instead of running orca (testing)")
    args = parser.parse_args()
    threshold = args.threshold
    log = args.log_path

    try:
        if args.input_json:
            with open(args.input_json, encoding="utf-8") as f:
                listing = json.load(f)
        else:
            listing = run_orca_json(["account", "list", "--json"])
    except Exception:
        write_log(log, threshold, "unknown", "unknown", "error", "account list failed")
        return 1

    result = listing.get("result") or {}
    ag = result.get("antigravity") or {}
    accounts = ((result.get("rateLimits") or {}).get("antigravityAccounts")) or []
    if not ag or not accounts:
        write_log(log, threshold, "unknown", "unknown", "error", "antigravity account data missing")
        return 1

    active_id = ag.get("activeAccountId") or ""
    active = find_active(accounts, active_id)
    if active is None:
        write_log(log, threshold, "unknown", "unknown", "error", "active account not found")
        return 1
    if not active_id:
        active_id = active.get("accountId") or ""

    active_email = active.get("email") or ((ag.get("currentAccount") or {}).get("email")) or "unknown"
    usage = max_used_percent(active.get("rateLimits"))
    if usage is None:
        write_log(log, threshold, active_email, "null", "error", "active account usage unavailable")
        return 1

    usage_text = f"{usage:g}%"
    if usage < threshold:
        write_log(log, threshold, active_email, usage_text, "ok", "below threshold")
        return 0

    candidate = best_candidate(accounts, active_id, threshold)
    if candidate is None:
        write_log(log, threshold, active_email, usage_text, "no-candidate", "모든 계정이 임계값 이상")
        print(f"경고: 모든 계정이 임계값 이상 (active={active_email}, usage={usage_text}). 전환하지 않습니다.", file=sys.stderr)
        return 2

    if args.dry_run:
        detail = f"would switch to {candidate['email']} ({candidate['usage']:g}%)"
        print(f"[DRY-RUN] Active account {active_email} ({usage_text}) >= {threshold:g}%. Would select {candidate['email']} ({candidate['usage']:g}%).")
        write_log(log, threshold, active_email, usage_text, "dry-run", detail)
        return 0

    try:
        run_orca_json(["account", "select", "--agent", "antigravity", "--account", candidate["account_id"], "--json"])
        verify = run_orca_json(["account", "list", "--json"])
    except Exception:
        write_log(log, threshold, active_email, usage_text, "error", "account select or verification failed")
        return 1

    new_active = (((verify.get("result") or {}).get("antigravity")) or {}).get("activeAccountId") or ""
    if new_active != candidate["account_id"]:
        write_log(log, threshold, active_email, usage_text, "error",
                  f"verification mismatch: active did not change to {candidate['email']}")
        return 1

    write_log(log, threshold, active_email, usage_text, "switch",
              f"switched to {candidate['email']} ({candidate['usage']:g}%)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
