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

split_row() {
  # Splits $1 on commas outside double quotes into the array "cells".
  # The input ($1) is the data row string
  # The output ($cells) is the clean, tokenized array of data cells
  local str="$1" # Take the data string as an argument
  local cell=""  # Variable to hold the current data cell
  local in_q=0   # The "in-quotes" flag; toggled on every " we find
  local ch i     # ch: current character, i: for loop index
  # Initialize the empty array cells to append data values to
  cells=()
  # Note: this must reset on every call to prevent accidentally piling up data

  # Iterate over the data string character by character
  for ((i = 0; i < ${#str}; i++)); do
    ch="${str:i:1}" # Current character
    if [[ $ch == '"' ]]; then
      # If the current character is a "
      ((in_q ^= 1)) # flip the in-quotes flag
      # Note: the " symbol itself isn't added to the value f the current cell
    elif [[ $ch == "," && $in_q -eq 0 ]]; then
      # When we find a comma outside of any ""
      cells+=("$cell") # Add the data cell we accumulated into the cells array
      cell=""          # reset the cell collector variable
    else
      cell+="$ch" # collect this character as part of the current data cell
    fi
  done

  # If the loop completes and the "in-quotes" flag is still ON
  # that means that the User entered an unclosed ", so raise an ERROR
  ((in_q)) && {
    echo "Error: unclosed quote." >&2 # Send this error message to STDERR
    return 1                          # Leave the function with status 1
  }

  # Append the last cell to the cells array (covers a trailing empty cell)
  cells+=("$cell")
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

  # IFS=, read -ra cells <<<"${row_string}," (WE REPLACED THIS - SEE BELOW)
  # (TO_DO TOP PRIORITY) WRITE A PARSER TO HANDLE COMMAS INSIDE STRINGS
  split_row "$row_string"
  declare -p cells

  # Verify that column count matches schema
  if ((${#cells[@]} != ${#col_types[@]})); then
    # Throw an error in case of a count mismatch
    echo "Error: Expected ${#col_types[@]} columns, but got ${#cells[@]}." >&2
    return 1
  fi

  local INT_PATTERN="^-?[0-9]+$"
  local STR_PATTERN="^[A-Za-z0-9 '.,-]+$"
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

    if [[ "$expected_type" == "string" ]]; then
      if [[ ! "$cell_content" =~ $STR_PATTERN ]]; then
        echo "Error (Col $((cell_idx + 1))): '$cell_content' is not a valid string." >&2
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
