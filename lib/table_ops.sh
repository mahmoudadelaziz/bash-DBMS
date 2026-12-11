#!/bin/bash
#Layer 3: create, list, manipualate, and drop tables
echo "====================================================="
echo "===============Hello from Table Ops=================="
echo "====================================================="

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
  read -p "Enter the table name: " table_name || return 1
  while [[ ! $table_name =~ ^[A-Za-z_][A-Za-z0-9_]*$ || -f "${table_name}.data" ]]; do
    read -p "Invalid or already used. Please enter a different name: " table_name || return 1
  done

  ## COLUMN CREATION (data types and whether column is nullable)
  declare -A table_cols ## col_name: y/n
  col_names=()
  col_dtypes=()
  col_nullable=()

  proceed="Y"
  while [ "$proceed" = "Y" -o "$proceed" = "y" ]; do
    ## Steps for creating a single column (name, dt, nullable)
    read -p "Enter column name: " col_name || return 1
    while [[ ! $col_name =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; do
      read -p "Use letters, digits and _ only (not starting with a digit): " col_name || return 1
    done

    while true; do
      exists=false
      if [ -v "table_cols[$col_name]" ]; then
        exists=true
      fi

      if [ "$exists" = false ]; then
        col_names+=("$col_name")
        break
      fi

      read -p "This column name already exists. Please enter another one: " col_name || return 1
    done

    read -p "Enter column data type (int, string): " col_dt || return 1
    while [ "$col_dt" != "int" -a "$col_dt" != "string" ]; do
      read -p "Please enter a valid data type (int, string): " col_dt || return 1
    done
    col_dtypes+=("$col_dt")

    read -p "Is your column nullable (Y/N)?: " is_null || return 1
    if [[ $is_null == [Yy] ]]; then
      col_nullable+=(true)
      table_cols["$col_name"]=true
    else
      col_nullable+=(false)
      table_cols["$col_name"]=false
    fi

    read -p "Do you want to enter another column? (Y/N): " proceed || return 1
  done

  ## PRIMARY KEY
  nn_cols=() ## Storing not null cols to verify
  for col in "${!table_cols[@]}"; do
    if [ "${table_cols[$col]}" = "false" ]; then
      nn_cols+=("$col")
    fi
  done
  while [ ${#nn_cols[@]} -eq 0 ]; do
    read -p "Please enter a nonnullable column to set as your primary key: " col_name || return 1
    while [[ ! $col_name =~ ^[A-Za-z_][A-Za-z0-9_]*$ || -v "table_cols[$col_name]" ]]; do
      read -p "Invalid or already used name. Please enter another one: " col_name || return 1
    done
    read -p "Enter column data type (int, string): " col_dt || return 1
    while [ "$col_dt" != "int" -a "$col_dt" != "string" ]; do
      read -p "Please enter a valid data type (int, string): " col_dt || return 1
    done
    col_names+=("$col_name")
    col_nullable+=(false)
    col_dtypes+=("$col_dt")
    nn_cols+=("$col_name")
    primary_key="$col_name"
  done
  echo "Candidate Keys: "
  echo "${nn_cols[*]}"
  read -p "Which of the above columns would you like to set as your PK?: " primary_key || return 1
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
      read -p "The column name you entered is nullable or doesn't exist. Please enter one of the columns above: " primary_key || return 1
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

  local data_file="${table_name}.data"         # the table's rows file
  local metadata_file="${table_name}.metadata" # the table's schema file
  echo "$(
    IFS=,
    echo "${col_names[*]}"
  )" >>"$data_file"

  echo "$(
    IFS=,
    echo "${col_names[*]}"
  )" >>"$metadata_file"
  echo "$(
    IFS=,
    echo "${col_dtypes[*]}"
  )" >>"$metadata_file"
  echo "$(
    IFS=,
    echo "${col_nullable[*]}"
  )" >>"$metadata_file"
  echo "$primary_key,$pk_index" >>"$metadata_file"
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
  choose_table
  local new_name
  read -p "Please enter the new name: " new_name || return 0
  if [[ ! $new_name =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    echo "Bad table name: '$new_name'" >&2
    return 1
  fi
  if [[ -e "$new_name.data" ]]; then
    echo "A table named '$new_name' already exists." >&2
    return 1
  fi
  mv "$table_name.data" "$new_name.data" &&
    mv "$table_name.metadata" "$new_name.metadata"
}

drop_table() {
  choose_table
  local answer
  read -p "Permanently delete table '$table_name'? (y/N) " answer || return 0
  if [[ $answer != [Yy] ]]; then
    echo "Cancelled."
    return 0
  fi
  rm "$table_name.data" "$table_name.metadata"
  echo "Dropped table '$table_name'."
}

add_column() {
  choose_table
  get_and_print_cols
  read -p "Enter the name of the column you want to add: " col_name
  col_alr_exists

  read -p "Enter column data type (int, string): " col_dt
  while [ "$col_dt" != "int" -a "$col_dt" != "string" ]; do
    read -p "Please enter a valid data type (int, string): " col_dt
  done

  read -p "Is your column nullable (Y/N)?: " is_null
  table_cols["$col_name"]="$is_null"

  #APPEND TO FILE (row by row): $metadata_file
}

delete_column() {
  choose_table
  get_and_print_cols
  read -p "Enter the name of the column you want to delete: " col_name
  #col_doesnt_exist()
  read -p "Are you sure you want to delete this column? This can't be undone (y/N): " confirmation
  if [[ $confirmation == [Yy] ]]; then
    #delete column from metadata (name, dt, null)
    #delete column from data file
    echo "Column $col_name was successfully deleted."
  fi
}

rename_column() {
  choose_table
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

choose_table() {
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
    read -p "This table doesn't exist. Please enter one of the tables above: " table_name || return 1
  done
}

print_cols() {
  IFS=$'\n' echo "${fields[*]}"
}

get_and_print_cols() {
  local metadata_file="${table_name}.metadata"
  IFS=',' read -r -a fields < <(head -n 1 "$metadata_file")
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
