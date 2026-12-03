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
  stmt=$(echo "$stmt" | sed -E "s/ +/ /g; s/^ | $//g; s/ ?, ?/,/g")
  stmt=$(echo "$stmt" | sed -E "s/' +/'/g; s/ +'/'/g")
  stmt=$(echo "$stmt" | sed -E 's/" +/"/g; s/ +"/"/g')
  # Return the cleaned up input data string
  echo "$stmt"
}

parse_schema() {
  table_schema_file="$1"
  {
    IFS=, read -ra col_names
    IFS=, read -ra col_types
    IFS=, read -ra col_isnullable
    IFS=, read -r _ table_pk_idx
  } <"$1"
}

validate_cell() {
  local cell_content=$1 # take the data cell as an argument
  local cell_idx=$2     # take the cell's schema idx as an argument

  if [[ "${col_types[cell_idx]}" == "int" ]]; then
    # validate that the cell contains an int type
    INT_PATTERN="^[0-9]+$"
    if [[ ! "$cell_content" =~ $INT_PATTERN ]]; then
      echo "Error: '$cell_content' is not a valid integer." >&2
    fi
  fi
}

validate_row() {
  local row_string="$1"
  local cells=()

  # Split the comma-separated row into an array
  IFS=, read -ra cells <<<"$row_string"

  # Verify that column count matches schema
  if ((${#cells[@]} != ${#col_types[@]})); then
    # Throw an error
    echo "Error: Expected ${#col_types[@]} columns, but got ${#cells[@]}." >&2
    return 1
  fi

  local INT_PATTERN="^-?[0-9]+$"

  # Loop over column indices (0, 1, 2, ...)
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
  read -p "Which table would you like to manipulate the data? " table_name
  echo "========== Manipulating data of Table ${table_name} =========="
}

insert_data() {
  # This function starts an interactive session
  # during which the user can input data rows one by one
  read -p "Which table would you like to enter data into? " table_name
  # Input checking
  while [ ! -f "$table_name" ]; do
    read -p "Please enter a valid table name! Table name: " table_name
  done

  metadata_file_name="${table_name%.data}.metadata"
  parse_schema "${metadata_file_name}"
  echo "=== Inserting data into table ${table_name} ==="

  # Showing the table headers (column names, order, and data types)
  echo "Please enter the data row by row as follows: "
  echo "======================================"
  echo "Column names: ${col_names[*]}"
  echo "Column types: ${col_types[*]}"
  echo "Primary Key is field number ${table_pk_idx}"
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
    IFS=, read -rp ">> " data_row
    data_row=$(tokenize_input_stmt "$data_row")
    # Validate the data row token by token
    if ! validate_row "$data_row"; then
      continue
    fi
    # Insert the (validated) data row to the table
    tokenize_input_stmt "$data_row" >>"$table_name"
  done

  # (TO-DO) FAIL EARLY WHEN INVALID INPUT IS GIVEN
  # EXIT LOOP WHEN DATA ENTRY IS COMPLETE
}
