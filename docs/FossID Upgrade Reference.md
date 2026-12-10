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
