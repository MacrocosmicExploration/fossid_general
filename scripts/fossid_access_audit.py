#!/usr/bin/env python3
"""Read-only FossID access-review evidence report. Python 3.6+; MariaDB CLI."""
import argparse
import collections
import datetime
import json
import os
from pathlib import Path
import stat
import subprocess
import sys

SQL = """
START TRANSACTION READ ONLY;
SELECT JSON_OBJECT('kind','meta','database',DATABASE(),'now',NOW(),
 'session_time_zone',@@session.time_zone,'system_time_zone',@@system_time_zone,
 'earliest',MIN(l.date),'latest',MAX(l.date),'events',COUNT(*)) FROM log l;
SELECT JSON_OBJECT('kind','user','id',u.id,'username',u.username,
 'name',u.name,'surname',u.surname,'is_deleted',u.is_deleted,
 'created',u.created,'last_event',a.last_event,'events',COALESCE(a.events,0),
 'age_days',TIMESTAMPDIFF(DAY,a.last_event,NOW()))
FROM users u LEFT JOIN
 (SELECT user_id,MAX(date) last_event,COUNT(*) events FROM log GROUP BY user_id) a
 ON a.user_id=u.id ORDER BY u.id;
SELECT JSON_OBJECT('kind','role','user_id',user_id,'id',role_id) FROM user_roles;
SELECT JSON_OBJECT('kind','permission','user_id',user_id,'id',permission_id)
 FROM user_permissions;
SELECT JSON_OBJECT('kind','action','action',action,'events',COUNT(*),
 'earliest',MIN(date),'latest',MAX(date)) FROM log GROUP BY action;
COMMIT;
"""

def category(user, days):
    # No event type has yet been verified as a successful user action.
    if user['is_deleted'] not in (0, '0'):
        return 'ACCOUNT FLAG REVIEW'
    age = user['age_days']
    if age is None:
        return 'NO LOG EVIDENCE'
    if age < 0:
        return 'TIMESTAMP REVIEW'
    if age >= days:
        return 'STALE LOG EVIDENCE'
    return 'RECENT LOG EVIDENCE'

def clean(value):
    # Keep each account on one plain-text line, including unusual display names.
    return ' '.join(str(value if value is not None else '-').split())

def build_report(records, days):
    meta = [r for r in records if r['kind'] == 'meta']
    if len(meta) != 1:
        raise ValueError('Expected exactly one database metadata record')
    meta = meta[0]
    users = [r for r in records if r['kind'] == 'user']
    roles, permissions = collections.defaultdict(set), collections.defaultdict(set)
    for r in records:
        if r['kind'] == 'role':
            roles[r['user_id']].add(r['id'])
        elif r['kind'] == 'permission':
            permissions[r['user_id']].add(r['id'])
    counts = collections.Counter(category(u, days) for u in users)
    order = ['STALE LOG EVIDENCE', 'NO LOG EVIDENCE', 'TIMESTAMP REVIEW',
             'ACCOUNT FLAG REVIEW', 'RECENT LOG EVIDENCE']
    lines = ['FossID access review — discussion draft',
             'Database time: {} | Review threshold: {} days'.format(meta['now'], days),
             'Accounts: {} | {}'.format(len(users), ' | '.join(
                 '{}: {}'.format(k, counts[k]) for k in order)),
             'Retained log range: {} through {} ({} events)'.format(
                 meta['earliest'], meta['latest'], meta['events']),
             'DB time zone: {} (system: {})'.format(
                 meta['session_time_zone'], meta['system_time_zone']), '',
             'Evidence limits: all event types included; actor identity, successful',
             'authentication, logging coverage and timestamp convention need validation.',
             'Recent evidence does not prove access is appropriate. Missing/old evidence',
             'does not prove inactivity. No accounts have been changed.',
             'Role IDs and direct permission IDs are assignments, not effective access.',
             'Directory eligibility, inherited permissions and exceptions are not evaluated.',
             'The 90-day setting is a review choice, not the CIS 45-day benchmark.'
             if days == 90 else 'Apply approved policy; this is not a compliance verdict.', '']
    for status in order:
        lines.append('{} ({})'.format(status, counts[status]))
        for u in sorted((u for u in users if category(u, days) == status),
                        key=lambda u: str(u['username']).lower()):
            rid = ','.join(str(x) for x in sorted(roles[u['id']])) or 'none recorded'
            pid = ','.join(str(x) for x in sorted(permissions[u['id']])) or 'none recorded'
            name = ' '.join(clean(u.get(x)) for x in ('name', 'surname'))
            lines.append('- {} ({}) | ID {} | last event: {} | days: {} | events: {} | '
                         'roles: {} | direct permissions: {} | is_deleted: {} | created: {}'.format(
                             clean(u['username']), name, u['id'], clean(u['last_event']),
                             clean(u['age_days']), u['events'], rid, pid,
                             clean(u['is_deleted']), clean(u['created'])))
        lines.append('')
    lines += ['Review decisions: retain / reduce permissions / remove FossID access /',
              'time-limited exception / investigate. Record owner, reason, approver and date.',
              'Check service/API accounts, new accounts and approved leave before removal.',
              'Confirm the correct application/directory control; do not disable a corporate',
              'identity solely because FossID access is no longer needed.', '']
    return '\n'.join(lines)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--database', required=True)
    parser.add_argument('--user', help='Issued database username; password prompted')
    parser.add_argument('--host', default='localhost')
    parser.add_argument('--defaults-file', help='Protected MariaDB client file for unattended runs')
    parser.add_argument('--days', type=int, default=90)
    parser.add_argument('--out-dir', default='reports')
    args = parser.parse_args()
    if args.days <= 0:
        parser.error('--days must be positive')
    if bool(args.user) == bool(args.defaults_file):
        parser.error('Use either --user or --defaults-file')
    cmd = ['mariadb']
    if args.defaults_file:
        config = Path(args.defaults_file).expanduser().resolve()
        info = config.stat()
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            parser.error('Client file must be owned by you and accessible only to you (chmod 600)')
        cmd.append('--defaults-file=' + str(config))
    else:
        cmd += ['--no-defaults', '--host=' + args.host, '--user=' + args.user, '--password']
    cmd += ['--database=' + args.database, '--batch', '--raw', '--skip-column-names',
            '--default-character-set=utf8mb4', '--connect-timeout=15']
    # No shell, passwords in arguments, or database mutations.
    proc = subprocess.run(cmd, input=SQL, stdout=subprocess.PIPE,
                          universal_newlines=True, timeout=300)
    if proc.returncode:
        raise RuntimeError('Database query failed; no report generated')
    records = [json.loads(line) for line in proc.stdout.splitlines() if line.strip()]
    report = build_report(records, args.days)
    os.umask(0o077)
    root = Path(args.out_dir).expanduser()
    root.mkdir(parents=True, exist_ok=True)
    stamp = datetime.datetime.utcnow().strftime('%Y%m%dT%H%M%S%fZ')
    run = root / ('audit-' + stamp)
    run.mkdir(mode=0o700)
    (run / 'teams-summary.txt').write_text(report, encoding='utf-8')
    (run / 'evidence.json').write_text(json.dumps(records, indent=2), encoding='utf-8')
    print('Report: ' + str((run / 'teams-summary.txt').resolve()))
    print('Evidence: ' + str((run / 'evidence.json').resolve()))

if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as exc:
        print('Audit failed: ' + str(exc), file=sys.stderr)
        sys.exit(1)
