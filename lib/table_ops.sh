#!/bin/bash
#Layer 3: create, list, manipualate, and drop tables
echo "====================================================="
echo "===============Hello from Table Ops=================="
echo "====================================================="

list_tables() {
  ls ".data$"
}

create_table() {
  read -p "Enter the table name(s): " table_name
  touch "${table_name}".data "${table_name}".metadata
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
