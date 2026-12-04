#!/bin/bash
#Layer 3: insert, select, delete, update
echo "====================================================="
echo "================Hello from Row Ops==================="
echo "====================================================="
echo

tokenize_input_stmt() {
  # This function takes a DML statement from the user,
  # breaks it into check-able tokens by cleaning out
  # all the redundant whitespaces.
  local stmt="$1" # Take the statement as an argument
  # Clean out all the redundant spaces
  stmt=$(echo "$stmt" | sed -E "s/ +/ /g; s/ ?, ?/,/g")
  stmt=$(echo "$stmt" | sed -E "s/' +/'/g; s/ +'/'/g")
  stmt=$(echo "$stmt" | sed -E 's/" +/"/g; s/ +"/"/g')
  # Return the cleaned up input data string
  echo "$stmt"
}

parse_schema() {
  # This function parses the table schema (metadata file)
  # for validation purposes.

  # Take the name of the metadata file as an argument
  table_schema_file="$1"
  # Using a grouped read redirection
  # to read the four lines of the metadata file into variables
  {
    IFS=, read -ra col_names
    IFS=, read -ra col_types
    IFS=, read -ra col_isnullable
    IFS=, read -r table_pk table_pk_idx
  } <"$table_schema_file"
}

validate_row() {
  # The actual data input string entered by the User
  local row_string="$1"
  # Initialize an array to hold the tokens/cells of the data input string
  local cells=()

  # Split the comma-separated row into an array
  # Note: we appended the trailing comma to capture the last field
  # (if empty), to prevent validation bugs regarding trailing empty
  # fields.
  IFS=, read -ra cells <<<"${row_string},"

  # Verify that column count matches schema
  if ((${#cells[@]} != ${#col_types[@]})); then
    # Throw an error in case of a count mismatch
    echo "Error: Expected ${#col_types[@]} columns, but got ${#cells[@]}." >&2
    return 1
  fi

  local INT_PATTERN="^-?[0-9]+$"
  # (TO-DO) add patterns to validate other types

  # Loop over column indices
  for ((cell_idx = 0; cell_idx < ${#cells[@]}; cell_idx++)); do
    local cell_content="${cells[cell_idx]}"
    local expected_type="${col_types[cell_idx]}"
    local is_nullable="${col_isnullable[cell_idx]}"

    # If cell is empty, check if null is allowed for it
    if [[ -z "$cell_content" ]]; then
      if [[ "$is_nullable" == "false" ]]; then
        echo "Error (Col $((cell_idx + 1))): Cannot be null/empty." >&2
        return 1
      fi
      continue # Skip type check if cell is empty and nullable
    fi

    # Check data type
    if [[ "$expected_type" == "int" ]]; then
      if [[ ! "$cell_content" =~ $INT_PATTERN ]]; then
        echo "Error (Col $((cell_idx + 1))): '$cell_content' is not a valid integer." >&2
        return 1
      fi
    fi
  done

  return 0
}

manipualate_data() {
  read -rp "Which table would you like to manipulate the data? " table_name
  echo "========== Manipulating data of Table ${table_name} =========="
}

insert_data() {
  # This function starts an interactive session
  # during which the user can input data rows one by one
  read -rp "Which table would you like to enter data into? " table_name
  # Input checking
  while [ ! -f "$table_name" ]; do
    read -rp "Please enter a valid table name! Table name: " table_name
  done

  metadata_file_name="${table_name%.data}.metadata"
  parse_schema "${metadata_file_name}"
  echo "=== Inserting data into table ${table_name} ==="

  # Showing the table headers (column names, order, and data types)
  echo "Please enter the data row by row as follows: "
  echo "======================================"
  echo "Column names: ${col_names[*]}"
  echo "Column types: ${col_types[*]}"
  echo "Primary Key is ${table_pk} (column number ${table_pk_idx})"
  echo "======================================"
  echo
  echo "Press Enter to save this row and start entring the next."
  echo "Press Ctrl + C to exit."

  # Add a newline character if the file doesn't end with one
  if [ -n "$(tail -c1 "$table_name")" ]; then
    echo >>"$table_name"
  fi

  while true; do
    # Read the data row from the User
    read -rp ">> " data_row
    data_row=$(tokenize_input_stmt "$data_row")
    # Validate the data row token by token
    if ! validate_row "$data_row"; then
      continue
    fi
    # Insert the (validated) data row to the table
    echo "$data_row" >>"$table_name"
  done

  # (TO-DO) EXIT LOOP WHEN DATA ENTRY IS COMPLETE
}
