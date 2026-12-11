#!/bin/bash
#Layer 3: create, list, manipualate, and drop tables
echo "====================================================="
echo "===============Hello from Table Ops=================="
echo "====================================================="

###########PATHS###########

list_tables() {
  echo
  echo "Available Tables: "
  shopt -s nullglob
  tables=(./*.data)

  if ((${#tables[@]})); then
    for t in "${tables[@]}"; do
      name="${t##*/}"      # Strips the path (./)
      echo "${name%.data}" # Strips the .data extension
      echo
    done
  else
    echo "No tables available"
  fi
}

create_table() {
  ## TABLE CREATION
  read -p "Enter the table name: " table_name
  while [ -f "${table_name}.data" ]; do
    read -p "This table already exists. Please enter a different name: " table_name
  done
  touch "${table_name}.data" "${table_name}.metadata"

  METADATA_FILE="$MAIN_DIRECTORY/$db_name/${table_name}.metadata"
  DATA_FILE="$MAIN_DIRECTORY/$db_name/${table_name}.data"

  ## COLUMN CREATION (data types and whether column is nullable)
  declare -A table_cols ## col_name: y/n
  col_names=()
  col_dtypes=()
  col_nullable=()

  proceed="Y"
  while [ "$proceed" = "Y" -o "$proceed" = "y" ]; do ## Steps for creating a single column (name, dt, nullable)
    read -p "Enter column name: " col_name

    while true; do
      exists=false
      if [ -v "table_cols["$col_name"]" ]; then
        exists=true
      fi

      if [ "$exists" = false ]; then
        col_names+=("$col_name")
        break
      fi

      read -p "This column name already exists. Please enter another one: " col_name
    done

    read -p "Enter column data type (int, string): " col_dt
    while [ "$col_dt" != "int" -a "$col_dt" != "string" ]; do
      read -p "Please enter a valid data type (int, string): " col_dt
    done
    col_dtypes+=("$col_dt")

    read -p "Is your column nullable (true/false)?: " is_null
    table_cols["$col_name"]="$is_null"
    col_nullable+=("$is_null")

    read -p "Do you want to enter another column? (Y/N): " proceed
  done

  ## PRIMARY KEY
  nn_cols=() ## Storing not null cols to verify
  for col in "${!table_cols[@]}"; do
    if [ "${table_cols[$col]}" = "false" ]; then
      nn_cols+=("$col")
    fi
  done
  while [ ${#nn_cols[@]} -eq 0 ]; do
    read -p "Please enter a nonnullable column to set as your primary key: " col_name
    col_names+=("$col_name")
    col_nullable+=("false")
    nn_cols+=("$col_name")
    read -p "Enter column data type (int, string): " col_dt
    col_dtypes+=("$col_dt")
    primary_key="$col_name"
  done
  echo "Candidate Keys: "
  echo "${nn_cols[*]}"
  read -p "Which of the above columns would you like to set as your PK?: " primary_key
  matched=false
  while true; do
    for col in "${nn_cols[@]}"; do
      if [ "$primary_key" = "$col" ]; then
        matched=true
        break
      fi
    done
    if [ "$matched" = false ]; then
      echo "${nn_cols[@]}"
      read -p "The column name you entered is nullable or doesn't exist. Please enter one of the columns above: " primary_key
    else
      break
    fi
  done

  pk_index=-1
  for i in "${!col_names[@]}"; do
    if [[ "${col_names[$i]}" = "$primary_key" ]]; then
      pk_index=$i
      break
    fi
  done

  echo "$(
    IFS=,
    echo "${col_names[*]}"
  )" >>$METADATA_FILE

  echo "$(
    IFS=,
    echo "${col_names[*]}"
  )" >>$DATA_FILE
  echo "$(
    IFS=,
    echo "${col_dtypes[*]}"
  )" >>$METADATA_FILE
  echo "$(
    IFS=,
    echo "${col_nullable[*]}"
  )" >>$METADATA_FILE
  echo "$primary_key,$pk_index" >>$METADATA_FILE
}

manipulate_table() {
  echo "========== Manipulating Table ${table_name} =========="

  local choice
  while true; do
    echo "1) Rename Table  2) Drop Table  3) Back"
    read -rp "Choice: " choice || return 0
    case "$choice" in
      1) rename_table ;;
      2) drop_table ;;
      3) return 0 ;;
      *) echo "Invalid choice." >&2 ;;
    esac
  done
}

rename_table() {
  verify_table
  read -p "Please enter the new name: " new_name
  mv "${table_name}.data" "${new_name}.data"
  mv "${table_name}.metadata" "${new_name}.metadata"
  echo "Table \"$table_name\" renamed to \"$new_name\""
}

drop_table() {
  verify_table
  rm "${table_name}.data" "${table_name}.metadata"
  echo "$table_name succesfully deleted."
  list_tables
  # BACKLOG: Add logic to make this safer
}

add_column() {
  verify_table
  get_and_print_cols
  read -p "Enter the name of the column you want to add: " col_name
  col_alr_exists

  read -p "Enter column data type (int, string): " col_dt
  while [ "$col_dt" != "int" -a "$col_dt" != "string" ]; do
    read -p "Please enter a valid data type (int, string): " col_dt
  done

  read -p "Is your column nullable (Y/N)?: " is_null
  table_cols["$col_name"]="$is_null"

  #APPEND TO FILE (row by row): $METADATA_FILE
}

delete_column() {
  verify_table
  get_and_print_cols
  read -p "Enter the name of the column you want to delete: " col_name
  #col_doesnt_exist()
  read -p "Are you sure you want to delete this column? This action can't be undone (Y/N): " confirmation
  if [ confirmation = "Y" ]; then
    echo
    #delete column from metadata (name, dt, null)
    #delete column from data file
  fi
  echo "Column $col_name was successfully deleted."
}

rename_column() {
  verify_table
  get_and_print_cols
  read -p "Enter the column you want to rename: " col_name
  #col_doesnt_exist()
  read -p "Enter the new column name: " new_col_name
  col_alr_exists
  #change column name in metadata file (col_name)
  #change column name in data file
  echo "Column \"$col_name\" updates to \"$new_col_name\""
}

###########UTILS

verify_table() {
  list_tables
  for table in *.data; do
    name=${table%.data}
    echo "$name"
  done
  read -p "Enter the table name: " table_name
  while [ ! -f "${table_name}.data" ]; do
    for table in *.data; do
      name=${table%.data}
      echo "$name"
    done
    read -p "This table doesn't exist. Please enter one of the tables above: " table_name
  done
}

print_cols() {
  IFS=$'\n' echo "${fields[*]}"
}

get_and_print_cols() {
  IFS=',' read -r -a fields < <(head -n 1 $METADATA_FILE)
  print_cols
}

find_col() {
  for field in "${fields[@]}"; do
    if [ "$col_name" = "$field" ]; then
      exists=true
      break
    fi
  done
}

col_alr_exists() {
  while true; do
    exists=false
    find_col # loops over colnames & sets exists = true if it's found
    if [ "$exists" = true ]; then
      read -p "This column already exists. Please enter a new name: " col_name
      exists=false
    else
      break
    fi
  done
}

col_doesnt_exist() {
  while true; do
    exists=false
    find_col
    if [ "$exists" = false ]; then
      read -p "This column doesn't exist. Please enter one of the above columns: " col_name
    else
      break
    fi
  done

}

# NOTE: mind the data_type specification
