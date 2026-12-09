#!/bin/bash
#Layer 3: insert, select, delete, update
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
      3) echo "Update: not implemented yet" ;;
      4) echo "Delete: not implemented yet" ;;
      5) return 0 ;;
      *) echo "Invalid choice." >&2 ;;
    esac
  done
}

parse_schema() {
  # This function parses the table schema (metadata file)
  # for validation purposes.

  # Reset previously-set values
  col_names=()
  col_types=()
  col_isnullable=()
  table_pk=""
  table_pk_idx=0

  # Take the name of the metadata file as an argument
  local table_schema_file="$1"
  # Using a grouped read redirection
  # to read the four lines of the metadata file into variables
  {
    IFS=, read -ra col_names
    IFS=, read -ra col_types
    IFS=, read -ra col_isnullable
    IFS=, read -r table_pk table_pk_idx
  } <"$table_schema_file"

  if [[ ${col_isnullable[table_pk_idx]} != false ]]; then
    echo "Error: PK column must be non-nullable." >&2
    return 1
  fi

  if ((${#col_names[@]} == 0 || ${#col_types[@]} == 0)) || [[ -z $table_pk ]]; then
    echo "Error: metadata file '$table_schema_file' is empty or malformed." >&2
    return 1
  fi
}

insert_data() {
  # This function starts an interactive session
  # during which the user can input data rows one by one

  echo "=== Inserting data into table ${table_name} ==="
  # Showing the table headers (column names, order, and data types)
  echo "Please enter the data row by row as follows: "
  echo "======================================"
  echo "Column names: ${col_names[*]}"
  echo "Column types: ${col_types[*]}"
  echo "Primary Key is ${table_pk} (column number ${table_pk_idx+ 1})"
  echo "======================================"
  echo
  echo "Press Enter to save this row and start entering the next."
  echo "Enter '.exit', an empty line, or Ctrl + D to finish."

  # Add a newline character if the file doesn't end with one
  if [ -n "$(tail -c1 "$data_file")" ]; then
    echo >>"$data_file"
  fi

  # A variable to keep track of how many rows were inserted
  local inserted_count=0
  # A variable to keep the current data row entered
  local data_row=""
  while true; do
    # Read the data row from the User
    # Exit the data insert session when the user wants to
    read -rp ">> " data_row || break
    [[ -z $data_row || $data_row == ".exit" ]] && break

    # Remove redundant whitespaces
    data_row=$(tokenize_input_stmt "$data_row")

    # Validate the data row cell by cell
    if ! validate_row "$data_row"; then
      continue
    fi

    # PK Uniqueness check
    local pk_value="${cells[table_pk_idx]}"
    if pk_exists "$data_file" $((table_pk_idx + 1)) "$pk_value"; then
      echo "Error: a row with PK ${table_pk}=${pk_value} already exists." >&2
      continue
    fi

    # Insert the (validated) data row cells to the table
    (
      IFS=,
      echo "${cells[*]}"
    ) >>"$data_file"
    # Increment the inserted_count
    ((inserted_count++))
  done
  # Display the data insert summary
  echo
  echo "Inserted ${inserted_count} row(s)."
  echo "Going back to Database Menu..."
  echo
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

tokenize_input_stmt() {
  # cleans out all redundant whitespaces from a string.
  # Input: string, Output: string
  # Clean out all the redundant spaces
  echo "$1" |
    sed -E 's/" +/"/g; s/ +"/"/g; s/ +/ /g; s/ ?, ?/,/g'
}

validate_row() {
  # The actual data input string entered by the User
  local row_string="$1"

  split_row "$row_string" || return 1
  declare -p cells

  # Verify that column count matches schema
  if ((${#cells[@]} != ${#col_types[@]})); then
    # Throw an error in case of a count mismatch
    echo "Error: Expected ${#col_types[@]} columns, but got ${#cells[@]}." >&2
    return 1
  fi

  local INT_PATTERN="^(0|-?[1-9][0-9]*)$"
  local STR_PATTERN="^[A-Za-z0-9 '.-]+$"
  # (TO-DO) add patterns to validate other types

  # Loop over column indices
  local cell_idx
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

pk_exists() {
  # Check if the PK entered is already taken
  # Usage: pk_exists <data_file> <pk_column_number (1-indexed)> <value>

  local file="$1" col="$2" value="$3"

  # awk reads the file line by line and splits each line into fields.
  awk -F, -v col="$col" -v val="$value" '

    # if we found a match, flag it
    $col == val { found = 1 }

    # After the last line, exit 0 (success) if a match was found
    # exit 1 otherwise.
    END         { exit !found }

  ' "$file"
}
