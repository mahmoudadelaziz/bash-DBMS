# Bash DBMS

A small file-based database management system (DBMS) written entirely in Bash. Databases are directories, tables are pairs of plain-text files, and everything is driven from interactive menus in the terminal.

**Authors:** Nour Ashour, Mahmoud Aziz

## Status

Work in progress. See [Feature Status](#feature-status) for what works today and what is still pending.

## Requirements

- Bash 4+
- Standard Unix tools: `awk`, `sed`, `tail`, `ls`, `mkdir`, `rm`

## Getting Started

```bash
git clone <repo-url>
cd <repo-folder>
chmod +x dbms.bash
./dbms.bash
```

Run it from the project root. The script locates the `lib/` folder relative to itself.

## How It Works

### Storage layout

```
project/
├── dbms.bash            # Entry point: main menu (databases)
├── lib/                 # Sourced function libraries
└── <name>-db/           # One directory per database
    ├── <table>.data     # Rows, one per line, comma-separated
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

Example row in `.data` (empty last field = NULL):

```
99,Mahmoud Adel,
```

### Code layers

| File | Layer | Purpose |
|------|-------|---------|
| `dbms.bash` | Entry | Main menu: list, create, connect to, drop databases |
| `lib/menus.sh` | 4 | Database menu (shown after connecting) |
| `lib/table_ops.sh` | 3 | Table operations (DDL) |
| `lib/row_ops.sh` | 3 | Row operations (DML): insert, and later select/update/delete |
| `lib/db_ops.sh` | 3 | Database operations (planned; currently in `dbms.bash`) |
| `lib/query.sh` | 2 | Row matching and output formatting |
| `lib/validation.sh` | 2 | Type and PK validation helpers |
| `lib/storage.sh` | 1 | Path, existence, and file helpers |
| `lib/common.sh` | 0 | Shared prompts, confirmation, error display |

Library files are **sourced**, not executed, so their functions share one shell with the main script.

## Usage

1. Start `./dbms.bash`.
2. Choose **Create a Database** (or **Connect to a Database**).
3. In the database menu, create a table by entering its name, then each column's name, type, and nullability, then the primary key.
4. Choose **Manipulate Data**, enter the table name, then **Insert** to add rows.

Insert example for the schema above:

```
>> 99,"Mahmoud Adel",
```

Type `.exit`, press Enter on an empty line, or press Ctrl+D to finish an insert session.

### Validation rules on insert

- Column count must match the schema.
- `int` columns accept integers only.
- `string` columns accept letters, digits, spaces, `'`, `.`, and `-`.
- Empty fields are NULL and allowed only in nullable columns.
- Primary key values must be unique.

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
| Alter table (add, drop, rename columns) | **Pending implementation** |
| Duplicate column name check on create | **Pending implementation** |
| Additional data types (e.g. date, float, boolean) | **Pending implementation** |

### Rows

| Feature | Status |
|---------|--------|
| Insert with type, NULL, and PK validation | Done |
| Select rows | **Pending implementation** |
| Select with filtering (e.g. `age > 20`) | **Pending implementation** |
| Update rows | **Pending implementation** |
| Delete rows | **Pending implementation** |
| Output formatting for query results | **Pending implementation** |

### Internals

| Feature | Status |
|---------|--------|
| Shared helpers in `common.sh`, `storage.sh`, `validation.sh` | **Pending implementation** |
| Commas inside string values | **Pending implementation** (currently rejected) |
| Explicit empty string vs NULL | **Pending implementation** |
| Concurrent-session locking | **Pending implementation** |
| Automated tests | **Pending implementation** |

## Known Limitations (Out of Project Scope)

- Table and database names must match `[A-Za-z_][A-Za-z0-9_]*`.
- No locking: two sessions writing the same table can both pass the PK check.
- Data is plain text with no transactions or recovery.