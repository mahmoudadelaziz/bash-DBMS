#!/bin/bash
#Layer 3: insert, select, delete, update

# shellcheck disable=SC1091
source "$MAIN_DIRECTORY"/lib/query.sh
# shellcheck disable=SC1091
source "$MAIN_DIRECTORY"/lib/delete_rows.sh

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
      3) update_data ;;
      4) delete_data ;;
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
    # Skip the header line
    NR == 1 { next }

    # if we found a match, flag it
    $col == val { found = 1 }

    # After the last line, exit 0 (success) if a match was found
    # exit 1 otherwise.
    END         { exit !found }

  ' "$file"
}

# ============================= ============ =============================
# ============================= UPDATE LOGIC =============================
# ============================= ============ =============================

update_rows() {
  # Changes one column on every row that matches a filter.
  # Usage: update_rows <set_column> <new_value> <where_column> <op> <where_value>

  # Every changed row must pass validate_row, otherwise the
  # table is left exactly as it was.

  # Returns 0 on success, 1 on any error.

  # Grab the arguments to do the actual updating
  local set_col="$1"   # the column to update
  local new_value="$2" # the new value to update the column to
  # The WHERE clause part
  local where_col="$3" # the column to filter on
  local where_op="$4"  # the filtering operator
  local where_val="$5" # the value to look for in filtering

  # Scratch variables, kept local so they don't leak into the rest of the program
  local set_idx
  local n

  # An array for line numbers of target rows
  local -a matched_lines
  # An array holding every line of the table
  local -a all_lines
  # An associative array: is_target[7] exists when line 7 has to be changed
  local -A is_target=()

  # Ask get_column_number for the position of the column we are changing
  set_idx=$(get_column_number "$set_col") || {
    # The column doesn't exist, so tell the user which one and which table
    echo "Error: no such column '$set_col' in table '$table_name'." >&2
    # Give up with a failure status
    return 1
  } # end of the "no such column" handler
  # Because get_column_number counts from 1:
  set_idx=$((set_idx - 1))

  # ========== Detect an expression like 'age + 1' ==========
  # If new_value looks like "<this column> <+ - * /> <whole number>",
  # remember the operator and the number here.
  # Otherwise, expr_op stays empty and new_value is used as a plain value.

  # Does the text start with the column name we are updating?
  local expr_rest # what is left of new_value after the column name
  if [[ ${col_types[set_idx]} == "int" && $new_value == "$set_col"* ]]; then
    # Turn the expr "age + 5" -> "+5"
    expr_rest="${new_value#"$set_col"}" # trim away the column name
    expr_rest="${expr_rest// /}"        # remove all spaces

    local expr_op=""      # one of + - * /  (empty = plain value)
    local expr_operand="" # the number on the right side of the operator
    # The first character must be an operator: "+5"
    if [[ ${expr_rest:0:1} == [-+*/] ]]; then
      expr_op="${expr_rest:0:1}"    # grab the operator (first character '+')
      expr_operand="${expr_rest:1}" # and everything after it (the RHS operand)
      # The rest must be a whole number (same rule validate_row uses for ints),

      # If the second operand is not strictly an integer, then reset
      # (NOT an expression)
      # And move on with a "solid fill" update
      if [[ ! $expr_operand =~ ^(0|-?[1-9][0-9]*)$ ]]; then
        expr_op=""
      fi
    fi
  fi

  # Only continue if it really is an update expression
  if [[ -n $expr_op ]]; then
    # Edge case: Refuse division by zero
    if [[ $expr_op == "/" ]] && ((expr_operand == 0)); then
      echo "ERROR: CANNOT DIVIDE BY ZERO." >&2
      return 1
    fi
  fi

  # Ask match_rows for the line numbers of the rows that match the filter
  mapfile -t matched_lines < <(match_rows "$where_col" "$where_op" "$where_val" numbers)
  # mapfile can't see whether match_rows failed, so ask wait for its exit status
  wait $! || return 1 # match_rows prints its own error message

  if ((${#matched_lines[@]} == 0)); then
    # If no matches, no change is needed!
    echo "No rows matched, nothing was changed."
    return 0
  fi

  # Go through each matching line number
  for n in "${matched_lines[@]}"; do
    # Remember that this line number has to be changed
    is_target[$n]=1 # This will later allow for O(1) membership checks
  done

  # Check whether we are changing the primary key on more than one row
  if ((set_idx == table_pk_idx && ${#matched_lines[@]} > 1)); then
    # If we allow this, several rows would end up with the same key, so refuse
    echo "Error: ${#matched_lines[@]} rows match, but the primary key '${table_pk}'" \
      "must stay unique. Narrow the filter down to one row." >&2
    return 1
  fi

  # Without a temp file we can't continue safely
  # Create an empty temporary file next to the table
  local tmp # temp file name
  tmp=$(mktemp "${data_file}.XXXXXX") || {
    echo "Error: could not create a temporary file." >&2
    # Give up with a failure status
    return 1
  }

  # Load the whole table into an array, one element per line
  mapfile -t all_lines <"$data_file"

  # Go through all data row lines one by one (the array starts at 0, file lines start at 1)
  local i       # loop iterator
  local line_no # line number iterator
  local line    # Placeholder for the updated line
  for ((i = 0; i < ${#all_lines[@]}; i++)); do
    line="${all_lines[i]}"
    # We are now on the next line of the file
    line_no=$((i + 1))

    # If this line is one of the target rows,
    if [[ ${is_target[$line_no]} == 1 ]]; then
      # split the stored line into its cells (to fill the global "cells" array)
      split_row "$line" || {
        # Splitting failed, so throw the temp file away
        rm -f "$tmp"
        return 1
      } # end of the "split failed" handler

      # Now the "cells" array represents one of the target rows

      # ======= Calculate this row's new value based on its current value =======
      local expr_current # the current cell value of one row, as a number
      if [[ -n $expr_op ]]; then
        # Only runs for update expressions such as "age + 1"
        # new_value is overwritten for each row
        expr_current="${cells[set_idx]}"
        if [[ -z $expr_current ]]; then
          # An empty (NULL) cell stays NULL
          new_value=""
        else
          if [[ ! $expr_current =~ ^(0|-?[1-9][0-9]*)$ ]]; then
            echo "Error: '$expr_current' is not a valid integer, so it can't be used in a calculation." >&2
            rm -f "$tmp"
            return 1
          fi
          # Do the math according to the operator
          case $expr_op in
            "+") new_value=$((expr_current + expr_operand)) ;;
            "-") new_value=$((expr_current - expr_operand)) ;;
            "*") new_value=$((expr_current * expr_operand)) ;;
            "/") new_value=$((expr_current / expr_operand)) ;;
          esac
        fi
      fi

      # Check whether we are changing the primary key, and to a different value than before
      if ((set_idx == table_pk_idx)) &&
        [[ $new_value != "${cells[set_idx]}" ]] &&
        # and whether another row already uses that new key
        pk_exists "$data_file" $((table_pk_idx + 1)) "$new_value"; then
        # Tell the user which key is already taken
        echo "Error: a row with PK ${table_pk}=${new_value} already exists." >&2
        rm -f "$tmp" # Throw the temp file away
        return 1
      fi

      # The ACTUAL updating starts...
      # Put the new value into the column we are changing
      cells[set_idx]="$new_value"
      # Rebuild the row line after the value is updated
      line="${cells[0]}" # starting with the first cell
      local c            # position in the cells array
      for ((c = 1; c < ${#cells[@]}; c++)); do
        line+=",${cells[c]}" # append the cells one by one
      done

      # Run the new line through the same checks as an insert
      if ! validate_row "$line" >/dev/null; then
        # The whole update is aborted
        echo "Update cancelled. No rows were changed." >&2
        # Throw the temp file away
        rm -f "$tmp"
        # Give up with a failure status
        return 1
      fi

    fi # end of the "is this one of the target rows?" check

    # Write the line (changed or not) to the temp file
    printf '%s\n' "$line"
  done >"$tmp" # all the lines (updated or not) are written to the temp file

  # Every row passed, so replace the real table with the temp file
  if ! mv "$tmp" "$data_file"; then
    # The move failed, so throw the temp file away
    rm -f "$tmp"
    # Tell the user the changes were not saved
    echo "Error: could not save the changes." >&2
    # Give up with a failure status
    return 1
  fi # end of the "move failed" check
  # Report how many rows were changed
  echo "Updated ${#matched_lines[@]} row(s)."
} # end of update_rows

update_data() {
  # Asks the user what to UPDATE and on which rows,
  # shows the affected rows,
  # and asks for a final yes before touching anything.

  echo "=== Updating rows in table ${table_name} ==="
  echo "Column names: ${col_names[*]}"
  echo "Column types: ${col_types[*]}"
  echo "Operators:    int columns:    =  !=  <  <=  >  >="
  echo "              string columns: =  !=  LIKE  (LIKE takes a regular expression)"
  echo "New value can also be an expression such as: age + 1  (int columns only; + - * /)"
  echo "Use * as the column name to match every row."
  echo "Leave the column name empty (or press Ctrl + D) to cancel."
  echo

  # --- What to change -------------------------------------------------------
  # Ask which column to change;
  # or exit (cancel) quietly if no input is given Ctrl + D
  local set_col
  read -rp "Colunm to change: " set_col || return 0
  # An empty answer also cancels quietly
  [[ -z $set_col ]] && return 0

  # Check that the column exists (and discard the position it prints - not needed here)
  # Fail the operation early instead of failing it after the user enters all inputs
  get_column_number "$set_col" >/dev/null || {
    echo "Error: no such column '$set_col'." >&2
    return 1
  }

  local new_value # stores the new_value we want to update the cell(s) to
  # Ask for the new value; an empty answer means NULL, Ctrl + D cancels
  read -rp "New value (leave empty for NULL): " new_value || return 0
  # Remove any double quotes the user typed (they aren't needed, since commas aren't allowed anyway)
  new_value="${new_value//\"/}"

  # --- Which rows -----------------------------------------------------------
  local where_col # store the column to filter on
  read -rp "Change the rows WHERE column: " where_col || return 0
  # An empty answer also cancels quietly
  [[ -z $where_col ]] && return 0

  local where_op  # store the filter's operator (such as LIKE or '=')
  local where_val # store the value to compare against
  # The column "*" matches every row,
  # so there is no operator or value to ask for
  if [[ $where_col != "*" ]]; then
    # Read the operator and RHS value only if column is not *
    read -rp "Operator: " where_op || return 0
    read -rp "Value: " where_val || return 0
  fi

  # --- Show what is about to happen, then confirm ---------------------------

  # Collect the rows that match the filter, so we can show them first
  local preview
  preview=$(match_rows "$where_col" "$where_op" "$where_val") || return 1

  # Check whether the filter matched nothing
  if [[ -z $preview ]]; then
    echo "No rows match this filter. Nothing to change!"
    return 0
  fi

  # Count the matching rows (one per line of the preview)
  local count
  count=$(wc -l <<<"$preview")

  # PREVIEW
  echo
  echo "These ${count} row(s) will change:"
  echo "$preview"
  echo

  # Ask for confirmation: showing NULL when the new value is empty; Ctrl + D cancels
  local answer # Store the user's answer whether to confirm or cancel the UPDATE operation
  read -rp "Set ${set_col} to '${new_value:-NULL}' on ${count} row(s)? (y/N) " answer || return 0
  # Anything other than y or Y is a NO
  if [[ $answer != [Yy] ]]; then
    echo "Cancelled."
    return 0
  fi

  # Let update_rows do the actual updating to the table
  update_rows "$set_col" "$new_value" "$where_col" "$where_op" "$where_val"
} # end of the update_data function
