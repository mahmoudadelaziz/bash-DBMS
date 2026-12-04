#!/bin/bash
#Layer 3: create, list, manipualate, and drop tables
echo "====================================================="
echo "===============Hello from Table Ops=================="
echo "====================================================="

list_tables() {
  ls ".data$"
}

create_table() {
  ## (TO-DO) Check if column name exists (in column name entry + pk entry)
  ## (TO-DO) Handle user exiting function after appending cols to metadata but before choosing a PK
  ## (TO-DO) Check user entered at least one non-nullable col
  ## (TO-DO) PK validation:

  ## Creating table files; Verifying that table doesn't already exist
  read -p "Enter the table name(s): " table_name

  ## Doesn't work
  while [ -f "{$table_name}.data" ]; do
    read -p "This table already exists. Please enter a different name: " table_name
  done

  touch "${table_name}.data" "${table_name}.metadata"

  ## Creating columns; Checking if column name exists; Setting data types and whether column is nullable
  declare -A table_cols ## col_name: n/nn

  proceed="Y"
  while [ "$proceed" = "Y" -o "$proceed" = "y" ]; do ## This loop is responsible for repeating the steps for creating a single column (name, dt, nullable)
    read -p "Enter column name: " col_name

    while true; do
      exists=false
      if [ -v "table_cols["$col_name"]" ]; then
        exists=true
        break
      fi

      if [ "$exists" = false ]; then
        break
      fi

      read -p "This column name already exists. Please enter another one." col_name
    done

    read -p "Enter column data type (int, string): " col_dt
    while [ "$col_dt" != "int" -a "$col_dt" != "string" ]; do
      read -p "Please enter a valide data type (int, string): " col_dt
    done

    read -p "Is your column nullable (Y/N)?: " is_null
    table_cols["$col_name"]="$is_null"

    read -p "Do you want to enter another column? (Y/N):" proceed
  done

  ## Displaying created cols so user can pick PK
  nn_cols=() ## Storing not null cols to verify
  for col in "${!table_cols[@]}"; do
    if [ "${table_cols[$col]}" = "N" ]; then
      echo "$col"
      nn_cols+=("item")
    fi
  done
  read -p "Which of the following columns would you like to set as your PK?: " primary_key
  matched=false
  while true; do
    for col in "${nn_cols[@]}"; do
      if [ primary_key = col ]; then
        matched=true
        break
      fi
    done
    if [ "$matched" = false ]; then
      echo "${nn_cols[@]}"
      read -p "The column name you entered is nullable or doesn't exist. Please enter one of the columns above the list: " primary_key
    else
      break
    fi
  done

  ## append to metadata
  ## echo "${primary_key}," >>"$MAIN_DIRECTORY/{db_name}/{table_name}.metadata"
}

rename_table() {
  read -p "Which table would you like to rename? " table_name
  read -p "Please enter the new name: " new_name
  mv "$table_name" "${new_name}-db"
}

drop_table() {
  read -p "Which table would you like to delete?" table_name
  rm "${table_name}.data" "${table_name}.metadata"
  # BACKLOG: Add logic to make this safer
}

# BACKLOG: Add logic to edit table columns (add, drop, rename)
# NOTE: mind the data_type specification
