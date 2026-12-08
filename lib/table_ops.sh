#!/bin/bash
#Layer 3: create, list, manipualate, and drop tables
echo "====================================================="
echo "===============Hello from Table Ops=================="
echo "====================================================="

list_tables() {
  ls ".data$"
}

create_table() {
  ## TABLE CREATION
  read -p "Enter the table name: " table_name
  while [ -f "${table_name}.data" ]; do
    read -p "This table already exists. Please enter a different name: " table_name
  done
  touch "${table_name}.data" "${table_name}.metadata"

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

      read -p "This column name already exists. Please enter another one." col_name
    done

    read -p "Enter column data type (int, string): " col_dt
    while [ "$col_dt" != "int" -a "$col_dt" != "string" ]; do
      read -p "Please enter a valid data type (int, string): " col_dt
    done
    col_dtypes+=("$col_dt")

    read -p "Is your column nullable (Y/N)?: " is_null
    table_cols["$col_name"]="$is_null"
    col_nullable+=("$is_null")

    read -p "Do you want to enter another column? (Y/N): " proceed
  done

  ## PRIMARY KEY
  nn_cols=() ## Storing not null cols to verify
  for col in "${!table_cols[@]}"; do
    if [ "${table_cols[$col]}" = "N" ]; then
      nn_cols+=("$col")
    fi
  done
  while [ ${#nn_cols[@]} -eq 0 ]; do
    read -p "Please enter a nonnullable column to set as your primary key: " col_name
    col_names+=("$col_name")
    col_nullable+=("N")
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
  )" >>"$MAIN_DIRECTORY/$db_name/${table_name}.metadata"
  echo "$(
    IFS=,
    echo "${col_dtypes[*]}"
  )" >>"$MAIN_DIRECTORY/$db_name/${table_name}.metadata"
  echo "$(
    IFS=,
    echo "${col_nullable[*]}"
  )" >>"$MAIN_DIRECTORY/$db_name/${table_name}.metadata"
  echo "$primary_key,$pk_index" >>"$MAIN_DIRECTORY/$db_name/${table_name}.metadata"
}

rename_table() {
  ls .
  read -p "Which table would you like to rename? " table_name
  read -p "Please enter the new name: " new_name
  mv "$table_name" "${new_name}-db"
}

drop_table() {
  ls .
  read -p "Which table would you like to delete?" table_name
  rm "${table_name}.data" "${table_name}.metadata"
  # BACKLOG: Add logic to make this safer
}

# add_column() {

# }

# delete_column() {

# }

# BACKLOG: Add logic to edit table columns (add, drop, rename)
# NOTE: mind the data_type specification
