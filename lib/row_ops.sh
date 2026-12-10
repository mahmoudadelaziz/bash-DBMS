#!/bin/bash
# Layer 3: DML menu
# select table, dispatch INSERT/UPDATE/DELETE

# shellcheck disable=SC1091
source "$MAIN_DIRECTORY"/lib/query.sh
source "$MAIN_DIRECTORY"/lib/delete_rows.sh
source "$MAIN_DIRECTORY"/lib/storage.sh
source "$MAIN_DIRECTORY"/lib/validation.sh
source "$MAIN_DIRECTORY"/lib/insert_rows.sh
source "$MAIN_DIRECTORY"/lib/update_rows.sh

echo "====================================================="
# shellcheck disable=SC2154
# The DB name was already assigned in the caller
echo "===Performing DML Operations on Database ${db_name}==="
echo "====================================================="
echo

select_table() {
  # Pick the table on which to operate
  local name
  read -rp "Which table would you like to manipulate the data? " name

  if [[ ! $name =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    echo "Bad table name: '$name'" >&2
    return 1
  fi

  if [[ ! -f "$name.data" || ! -f "$name.metadata" ]]; then
    echo "No such table: '$name'" >&2
    return 1
  fi

  table_name="$name"
  # shellcheck disable=SC2034
  # silenced the warning because it's already used in other files
  data_file="$name.data"
  meta_file="$name.metadata"
  parse_schema "$meta_file"
}

manipulate_data() {
  # Having picked the table on which to operate,
  # dispatch to DML operations
  select_table || return 1
  echo "========== Manipulating data of Table ${table_name} =========="

  local choice
  while true; do
    echo "1) Insert  2) Select  3) Update  4) Delete  5) Back"
    read -rp "Choice: " choice || return 0
    case "$choice" in
      1) insert_data ;;
      2) echo "Select: not implemented yet" ;;
      3) update_data ;;
      4) delete_data ;;
      5) return 0 ;;
      *) echo "Invalid choice." >&2 ;;
    esac
  done
}
