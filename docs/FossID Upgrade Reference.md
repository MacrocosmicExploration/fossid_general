# FossID Upgrade Reference

Updated: 2026-12-10

## Purpose and current status

Reference commands for connecting to the database and investigating user activity after a FossID upgrade. This is an investigation reference, not an upgrade execution procedure.

The reviewed Workbench 26.2 schema contains `log`, `users`, and `sessions`. A dedicated last-login column was not visible in the reviewed `users` schema. The two activity queries below have been prepared against those observed columns; their results and successful-login semantics are still pending verification.

Keep subsequent commands for this investigation in this file, with execution context and interpretation notes. Mark unverified queries clearly and update the status as results are confirmed.

This public reference contains generic commands only. Keep credentials, internal addresses, usernames, employee information, and actual query results in the work environment.

## 1. Connect to MariaDB

Run in the Linux SSH shell. Replace the uppercase placeholders with the issued database username and configured database name.

```bash
mariadb -h localhost -u "YOUR_DB_USERNAME" -p --database="YOUR_DB_NAME"
```

Enter the password at the prompt, not in the command. Database credentials may differ from SSH, directory, and FossID website credentials.

If the intended connection uses local TCP, use the configured port (3306 below is the default):

```bash
mariadb --protocol=TCP -h 127.0.0.1 -P 3306 -u "YOUR_DB_USERNAME" -p --database="YOUR_DB_NAME"
```

On Linux, `localhost` normally uses a Unix socket. TCP and socket connections may match different account host/authentication rules. Error 1045 means authentication was rejected by a responding database service; it does not mean the database is offline. “Using password: YES” only confirms that a password was supplied.

## 2. Confirm the selected database and time settings

Run all remaining commands inside the MariaDB prompt. They are read-only SELECT queries.

```sql
SELECT DATABASE() AS database_name,
       VERSION() AS database_version;

SELECT @@session.time_zone AS session_time_zone,
       @@global.time_zone AS global_time_zone,
       @@system_time_zone AS system_time_zone,
       NOW() AS database_now,
       UTC_TIMESTAMP() AS utc_now;
```

Confirm the database matches the intended environment. A DATETIME value does not itself identify its time zone; verify the application's timestamp convention before calculating inactivity.

## 3. Identify the event types and retained history

```sql
SELECT
    `action`,
    COUNT(*) AS event_count,
    MIN(`date`) AS earliest_recorded,
    MAX(`date`) AS latest_recorded
FROM `log`
GROUP BY `action`
ORDER BY latest_recorded DESC;
```

This returns the actual action names and the observed date range for each. An action that resembles “login” must be verified to represent successful authentication rather than an attempt, failure, or another authentication event. MIN/MAX dates do not establish uninterrupted log coverage.

## 4. Latest retained log entry linked to every user

```sql
SELECT
    u.id AS user_id,
    u.username,
    u.name,
    u.surname,
    u.is_deleted,
    a.last_log_entry,
    COALESCE(a.event_count, 0) AS event_count
FROM users AS u
LEFT JOIN (
    SELECT
        user_id,
        MAX(`date`) AS last_log_entry,
        COUNT(*) AS event_count
    FROM `log`
    GROUP BY user_id
) AS a ON a.user_id = u.id
ORDER BY a.last_log_entry DESC, u.username;
```

Interpretation:

- `last_log_entry` is the latest retained event associated with the user's ID. It is not yet a verified last successful login or complete last-activity measure.
- Confirm that `log.user_id` identifies the actor rather than the target of an action.
- NULL means no matching retained log entry. It does not prove the user never used FossID.
- `is_deleted` is returned as the raw application flag. Verify its operational meaning before translating it into an access status.
- All users are retained in this result, including those with no matching events.
- Passwords, API keys, and session data are intentionally not selected. The output still contains employee information and belongs in the work environment.

## 5. Requirements before using results for an access review

1. Verify the meaning of relevant action values and the user ID association.
2. Confirm retention, collection coverage, and timestamp time zone.
3. Distinguish interactive login from API activity and other authenticated activity.
4. Reconcile application records with the current directory access-group inventory.
5. Apply the organization's inactivity policy and approved exceptions.

Do not use `users.updated`, password-update dates, or session expiry as substitutes for last successful login without verifying their update logic. Session records may expire or be removed; they are not automatically a durable audit history.

## Next step

Review the event-type query output, identify any confirmed successful-login actions, and add a precisely filtered per-user query here. No successful-login action string has been confirmed yet.

## Recover from an unfinished query

At a `'>` prompt, the client is waiting for a closing single quote. Enter the following exactly and press Enter to close the quote and clear the input without executing it:

```text
'\c
```

At a normal continuation prompt (`->`), use `\c` alone. Once the normal MariaDB prompt returns, paste the corrected query below. Single quotes delimit string values, not table or column names. This version uses qualified identifiers and needs no quotes:

```sql
SELECT
    l.action,
    COUNT(*) AS event_count,
    MIN(l.date) AS earliest_recorded,
    MAX(l.date) AS latest_recorded
FROM log AS l
GROUP BY l.action
ORDER BY latest_recorded DESC;
```

To leave the client after clearing the input, enter `exit;`. Reconnect from the Linux shell using the command in section 1. You do not need to disconnect just to restart a query.

Reference: [MariaDB client commands](https://mariadb.com/docs/server/clients-and-utilities/mariadb-client/mariadb-command-line-client).

## Server-side access-review script (90-day review threshold)

Script: [fossid_access_audit.py](../scripts/fossid_access_audit.py).

Status: report classification tested using synthetic records; live execution and event semantics remain to be validated on the FossID server. Requires Python 3.6+ and the MariaDB client. No third-party Python packages are needed.

The script uses the observed users, log, user_roles and user_permissions columns. It queries in a read-only transaction and never changes accounts. Prefer a dedicated SELECT-only reporting database account.

### Install and run manually first

Download scripts/fossid_access_audit.py from this repository to your work computer. From PowerShell, upload it using your actual SSH username and server address:

```powershell
scp .\fossid_access_audit.py YOUR_SSH_USER@YOUR_SERVER:~/
```

Exit MariaDB with `exit;` first. Run the following in the Linux SSH shell:

```bash
python3 --version
mkdir -p ~/fossid-audit
chmod 700 ~/fossid-audit
mv ~/fossid_access_audit.py ~/fossid-audit/
cd ~/fossid-audit
python3 fossid_access_audit.py --database YOUR_DB_NAME --user YOUR_DB_USERNAME --days 90
```

Enter the database password at the prompt. The script prints exact paths for a new report directory on each successful run. Read the displayed teams-summary.txt path using `cat`, then copy the text into Teams. Use `less` instead for a long report; press `q` to leave the viewer.

Each run produces:
- teams-summary.txt: plain-text discussion summary with counts and every account's assignments and log evidence.
- evidence.json: selected user fields, raw role/direct-permission IDs, event-type counts and log range. No passwords, API keys, session data, log descriptions or comments are selected.

Reports contain employee information. Keep them inside the work environment; do not upload them to this public repository. Run directories are private to the executing Linux user. Retain reports according to organizational policy.

### What the classifications mean

| Classification | Meaning | Review action |
| --- | --- | --- |
| RECENT LOG EVIDENCE | Latest linked event is less than 90 days old | Confirm continued need and least privilege |
| STALE LOG EVIDENCE | Latest linked event is at least 90 days old | Review for removal/reduction after validating inactivity |
| NO LOG EVIDENCE | No dated matching retained event | Investigate coverage, new account and service/API use |
| TIMESTAMP REVIEW | Computed age is negative | Check timestamp convention and data quality |
| ACCOUNT FLAG REVIEW | is_deleted is nonzero or unknown | Verify actual account status and directory eligibility |

Age uses database NOW() against log.date. Verify that these share a timestamp convention before using a borderline result. The event range does not prove uninterrupted retention. Queries can scan the full log table; validate first-run duration before scheduling.

This report does not equate all log entries with successful user activity, does not certify compliance, and does not calculate effective permissions. Role inheritance, group/project/scan access, directory membership and account exceptions need separate validation. Unmapped role IDs must not be interpreted as administrator/non-administrator access.

The user selected 90 days for this initial review. [CIS Controls v8.1 safeguards 5.1 and 5.3](https://cas.docs.cisecurity.org/en/latest/source/Controls5/) call for account inventory/review and use 45 days for dormant-account handling where supported. A 90-day report is not evidence of meeting that 45-day benchmark. Use TEL's approved policy for actual access changes.

### Resolve role names and event semantics next

Inside MariaDB, run:

```sql
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND (TABLE_NAME LIKE '%role%' OR TABLE_NAME LIKE '%permission%')
ORDER BY TABLE_NAME, ORDINAL_POSITION;

SELECT l.action, COUNT(*) AS event_count,
       MIN(l.date) AS earliest_recorded, MAX(l.date) AS latest_recorded
FROM log AS l
GROUP BY l.action
ORDER BY latest_recorded DESC;
```

Use the schema results to identify role/permission labels and inheritance tables before extending the script. Verify user_id identifies the actor and identify which action types reflect authenticated activity. Reconcile the existing directory access-group inventory with application accounts, including directory members with no application record. Decide whether legitimate API activity counts for service-account reviews.

### Optional unattended operation, after validating the first report

Have IT supply a SELECT-only reporting account and provision a dedicated MariaDB client option file owned by the run account with mode 600. Do not commit that file. Example structure (replace placeholders locally):

```ini
[client]
host=localhost
user=YOUR_REPORTING_DB_USERNAME
password="YOUR_REPORTING_DB_PASSWORD"
```

Use normal MariaDB option-file quoting/escaping for the actual password; do not paste credentials into shell commands or source code. For TCP/TLS deployments, have IT configure the appropriate transport/certificate options.

The script accepts an absolute option-file path for unattended execution:

```bash
python3 ~/fossid-audit/fossid_access_audit.py --defaults-file /ABSOLUTE/PATH/audit-client.cnf --database YOUR_DB_NAME --days 90 --out-dir /ABSOLUTE/PATH/reports
```

Once this succeeds and the evidence is validated, IT can schedule the same command weekly using the server's approved scheduling mechanism and monitor nonzero exit status. Do not automatically send Teams messages or remove access. The report supports a human decision with an owner, reason, approval and review/exception-expiry date.

For removal decisions, distinguish FossID application access from the person's broader corporate identity. Confirm how application flags and directory groups affect new logins, existing sessions and API access before changing permissions.
