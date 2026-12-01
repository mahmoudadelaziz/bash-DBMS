#!/bin/bash
#Layer 3: insert, select, delete, update
echo "====================================================="
echo "================Hello from Row Ops==================="
echo "====================================================="
echo

manipualate_data() {
  read -p "Which table would you like to manipulate the data? " table_name
  echo "========== Manipulating data of Table ${table_name} =========="
}

insert_data() {
  read -p "Which table would you like to enter data into? " table_name
  # Input checking
  while [ ! -f "$table_name" ]; do
    read -p "Please enter a valid table name! Table name: " table_name
  done

  echo "=== Inserting data into table ${table_name} ==="
  # Showing the table headers (column names, order, and data types)
  IFS=, col_names=("$(sed -n "1p" table.metadata)")
  IFS=, col_types=("$(sed -n "2p" table.metadata)")
  IFS=, col_isnullable=("$(sed -n "3p" table.metadata)")
  table_pk="$(sed -n "4p" table.metadata)"

  echo "Please enter the data row by row as follows: "
  echo "======================================"
  echo "Column names: ${col_names[*]}"
  echo "Column types: ${col_types[*]}"
  echo "Primary Key (can't be null or duplicate): ${table_pk}"
  echo "======================================"
  echo
  echo "Press Enter to save this row and start entring the next."
  echo "Press Ctrl + C to exit."
  # (TO-DO) Add logic to go back to the main menu after exiting

  while true; do
    # Read the data row from the User
    IFS=, read -p ">> " data_row
    # (TO-DO) Validate the data row

    # Insert the (validated) data row to the table
    echo "$data_row" >>table.data
  done

  # FAIL EARLY WHEN INVALID INPUT IS GIVEN
  # EXIT LOOP WHEN DATA ENTRY IS COMPLETE
}
