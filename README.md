# Bash DBMS

A small file-based database management system (DBMS) written entirely in Bash. Databases are directories, tables are pairs of plain-text files, and everything is driven from interactive menus in the terminal.

**Authors:** Nour Ashour, Mahmoud Aziz

## Status

Work in progress. Databases, tables, and row insert/update/delete work. Selecting rows is the main missing piece. See [Feature Status](#feature-status) for details.

## Requirements

- Bash 4.4+
- Standard Unix tools: `awk`, `sed`, `head`, `tail`, `wc`, `ls`, `mkdir`, `mktemp`, `mv`, `rm`

## Getting Started

```bash
git clone <repo-url>
cd <repo-folder>
chmod +x dbms.bash
./dbms.bash
```

Run it from the project root. The script treats the current directory as the project root: it finds `lib/` there and creates databases there.

## How It Works

### Storage layout

```
project/
├── dbms.bash            # Entry point: main menu (databases)
├── lib/                 # Sourced function libraries
├── tests/               # Test scripts
└── <name>-db/           # One directory per database
    ├── <table>.data     # Header line, then rows (one per line, comma-separated)
    └── <table>.metadata # Table schema (4 lines)
```

### Metadata format

Each table has a four-line `.metadata` file:

```
id,name,age        <- column names
int,string,int     <- column types
false,false,true   <- nullable? (per column)
id,0               <- primary key column name, 0-based index
```

### Data format

The first line of `.data` is the header (the column names). Every following line is one row. An empty field is NULL.

```
id,name,age
1,Mahmoud Adel,30
99,Mahmoud Adel,
```

The last row above has a NULL `age`. The header line is never matched, updated, or deleted.

### Code layers

| File                    | Layer | Purpose                                                                  |
| ----------------------- | ----- | ------------------------------------------------------------------------ |
| `dbms.bash`             | Entry | Main menu: list, create, connect to, drop databases                      |
| `lib/menus.sh`          | 4     | Database menu (shown after connecting)                                   |
| `lib/table_ops.sh`      | 3     | Table operations (DDL)                                                   |
| `lib/row_ops.sh`        | 3     | Data menu: pick a table, then insert / select / update / delete          |
| `lib/insert_rows.sh`    | 3     | `INSERT` logic (`insert_data`)                                           |
| `lib/update_rows.sh`    | 3     | `UPDATE` logic (`update_data`, `update_rows`)                            |
| `lib/delete_rows.sh`    | 3     | `DELETE` logic (`delete_data`, `delete_rows`)                            |
| `lib/db_ops.sh`         | 3     | Database operations (planned; currently in `dbms.bash`)                  |
| `lib/query.sh`          | 2     | Row filtering: `get_column_number`, `validate_filter`, `match_rows`      |
| `lib/validation.sh`     | 2     | Row splitting, type/NULL/PK validation (`validate_row`, `pk_exists`)     |
| `lib/storage.sh`        | 1     | Schema loading from `.metadata` (`parse_schema`)                         |
| `lib/common.sh`         | 0     | Shared helpers (placeholder, currently empty)                            |

Library files are **sourced**, not executed, so their functions share one shell with the main script. Each `*_data` function handles the prompts; the matching `*_rows` function does the work on the file.

## Usage

1. Start `./dbms.bash`.
2. Choose **Create a Database** (or **Connect to a Database**).
3. In the database menu, create a table by entering its name, then each column's name, type, and nullability, then the primary key.
4. Choose **Manipulate Data**, enter the table name, then pick **Insert**, **Update**, or **Delete**.

### Insert

Insert example for the schema above:

```
>> 99,"Mahmoud Adel",
```

Type `.exit`, press Enter on an empty line, or press Ctrl+D to finish an insert session.

### Update

You are asked for:

1. **Column to change** and the **new value** (leave the value empty to set NULL).
2. A **WHERE** condition: column, operator, value.

You are told how many rows match and must confirm (`y`) before anything is written. Only one column is changed per update, and the update is all-or-nothing: if any row would be invalid, no row is changed.

The new value can be a plain value, or an expression based on the row's current value:

```
Column to change: age
New value (leave empty for NULL): age + 1   <- each matching row's age goes up by one
```

- Operators: `+`, `-`, `*`, `/` (one operation, `int` columns only, whole-number division).
- Each row is computed from its own current value.
- A NULL cell stays NULL.
- Dividing by zero is refused and nothing is changed.
- The primary key column can only be updated when exactly one row matches.

### Delete

You are asked for a WHERE condition (column, operator, value). The matching rows are shown, and you must confirm with `y` before they are permanently deleted. The default answer is No.

### Filters (WHERE)

| Column type | Operators                                                      |
| ----------- | -------------------------------------------------------------- |
| `int`       | `=`  `!=`  `<`  `<=`  `>`  `>=`                               |
| `string`    | `=`  `!=`  `LIKE` (unanchored extended regex, e.g. `^Mah`)    |

- Entering `*` as the WHERE column matches **every row** (the operator and value prompts are skipped). It works at the WHERE prompt only, not at "Column to change".
- NULL cells never match any condition.
- The header line is never matched.

### Validation rules

Applied on insert and update:

- Column count must match the schema.
- `int` columns accept whole numbers only, with no leading zeros (`0`, `7`, `-12`; not `007`).
- `string` columns accept letters, digits, spaces, `'`, `.`, and `-`.
- Commas and backslashes are rejected in values.
- Empty fields are NULL and allowed only in nullable columns.
- Primary key values must be unique.
- `*` is reserved and should not be used as a column name.

## Testing

The scripts in `tests/` cover filtering (`match_rows`), UPDATE, UPDATE expressions, and DELETE. Run them from the project root, for example:

```bash
bash tests/<test-file>.sh
```

If a test reports that a function (e.g. `update_rows`) is not defined, check that the test sets `MAIN_DIRECTORY` to the project root before sourcing the libraries.

## Feature Status

### Databases

| Feature | Status |
|---------|--------|
| Create database | Done |
| List databases | Done |
| Connect to database | Done |
| Drop database | Done |
| Move database code into `lib/db_ops.sh` | Pending |

### Tables

| Feature | Status |
|---------|--------|
| Create table (with schema) | Done |
| List tables | Done |
| Drop table | Done |
| Rename table | Implemented, not yet in the menu |
| Duplicate column name check on create | **Pending implementation** |
| Additional data types (e.g. date, float, boolean) | **Pending implementation** |

### Rows

| Feature | Status |
|---------|--------|
| Insert with type, NULL, and PK validation | Done |
| Update rows with a WHERE filter | Done |
| Update from the current value (`age + 1`) | Done |
| Delete rows with a WHERE filter | Done |
| `*` wildcard (all rows) in WHERE | Done |
| Row filtering (`=`, `!=`, `<`, `<=`, `>`, `>=`, `LIKE`) | Done (used by update/delete) |
| Select rows | **Pending implementation** |
| Output formatting for query results | **Pending implementation** |

### Internals

| Feature                                                          | Status                     |
| ---------------------------------------------------------------- | -------------------------- |
| Shared helpers in `storage.sh`, `validation.sh`, `query.sh`      | Done                       |
| Row logic split into one file per operation                      | Done                       |
| Atomic writes (temp file, then `mv`) for update and delete       | Done                       |
| Automated tests for filtering, update, and delete                | Done                       |
| Commas inside string values                                      | Done (rejected altogether) |
| Shared prompts and error display in `common.sh`                  | Pending                    |

## Known Limitations (Out of Project Scope)

- Table and database names must match `[A-Za-z_][A-Za-z0-9_]*`.
- No locking: two sessions writing the same table can both pass the PK check.
- Data is plain text with no transactions or recovery.
- Update expressions support a single operation on an `int` column (no chaining, no other columns).
- One column can be updated per operation.