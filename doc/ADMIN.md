### Where are the files?

| What | Where |
|---|---|
| Configuration (`prod.ini`, with its secrets) | `__DATA_DIR__/conf/` |
| Logs of Carbure | `__DATA_DIR__/logs/` (kept 90 days by default) |
| woob: bank modules and the credentials of your banks (encrypted) | `__DATA_DIR__/woob/` |
| Key that encrypts those credentials | `/etc/__APP__/secret_key` |
| Sources and the virtualenv of woob | `__INSTALL_DIR__/` |

Most settings are changed in the portal, **Administration → Settings**: no need to edit `prod.ini`. The YunoHost backups include the data directory and the database (not the backups made with `--core-only`: back up `__DATA_DIR__` yourself then).

The credentials of your banks are encrypted with a key kept outside the data directory, in `/etc/__APP__/secret_key` (Carbure 1.14 or later): a copy of `__DATA_DIR__` alone holds no usable credential. The key is saved in the settings of the app, so a YunoHost backup holds it with the data and restores both: keep your backups in a safe place. Without the key, the credentials of each bank must be entered again (the accounts and transactions are kept).

### Synchronization

`/etc/cron.d/__APP__` synchronizes every account once a day, at __SYNC_HOUR__:__SYNC_MINUTE__, through `__INSTALL_DIR__/ynh-sync.sh`. A bank asking for a validation on the phone (strong authentication) is synchronized from the portal.

When the synchronization fails, update the bank modules from the **Accounts** page; the upgrades of the package update them too.

### Upgrades

An upgrade applies the migrations of the database (`tools/migrate.php`), updates the bank modules, and rebuilds woob when its version changes. YunoHost backs Carbure up before it. Read the [release notes](https://github.com/carbure-org/Carbure/releases) of Carbure before a major upgrade.

More: [documentation of Carbure](https://carbure.org/).
