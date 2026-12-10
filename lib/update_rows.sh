#!/bin/bash
# Layer 3: UPDATE logic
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
