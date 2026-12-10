#!/bin/bash
# Layer 3: DELETE logic

# shellcheck disable=SC2154
# This script to be sourced by lib/row_ops.sh, and relies on:
#   - match_rows                 (lib/query.sh)
#   - the globals set by select_table / parse_schema (in lib/row_ops.sh):
#       table_name, data_file, col_names, col_types

delete_rows() {
  # Removes every row that matches a filter.
  # Usage: delete_rows <where_column> <op> <where_value>
  # Examples:
  #   delete_rows age '<' 18
  #   delete_rows name LIKE "^Mo"

  # The table file is only replaced at the very end, so if anything goes
  # wrong on the way, the table is left exactly as is

  # Returns 0 on success, 1 on any error.

  # Grab the arguments (only the WHERE clause is needed)
  local where_col="$1" # the column to filter on
  local where_op="$2"  # the filtering operator
  local where_val="$3" # the value to look for in filtering

  # Which rows match (and therefore prepared to be deleted)?
  local matched # the rows we are going to delete
  matched=$(match_rows "$where_col" "$where_op" "$where_val" numbers) || return 1
  if [[ -z $matched ]]; then
    # If no matches, there is nothing to delete
    echo "No rows matched, nothing was deleted."
    return 0
  fi

  # Which rows stay?
  # The "others" mode gives us exactly the rows that did NOT match.
  local kept # the rows we keep
  kept=$(match_rows "$where_col" "$where_op" "$where_val" others)

  # We never edit the table file in place: we write the new table
  # to a temp file, and swap it in once everything went fine
  local tmp # temp file name
  tmp=$(mktemp "${data_file}.XXXXXX") || {
    echo "Error: could not create a temporary file." >&2
    return 1
  }

  {
    # The header line comes first, as it is
    head -n 1 "$data_file"
    # then the rows we keep (nothing, if every row was deleted)
    if [[ -n $kept ]]; then
      echo "$kept"
    fi
  } >"$tmp"

  # Replace the real table with the temp file
  mv "$tmp" "$data_file" || {
    # If the move failed, throw the temp file away
    rm -f "$tmp"
    echo "Error: could not save the changes." >&2
    return 1
  }

  # Report how many rows were deleted (one line number per deleted row)
  echo "Deleted $(wc -l <<<"$matched") row(s)."
}

delete_data() {
  # Asks the user which rows to DELETE,
  # shows them a preview of the change,
  # and asks for confirmation before touching anything.

  echo "=== Deleting rows from table ${table_name} ==="
  echo "Column names: ${col_names[*]}"
  echo "Column types: ${col_types[*]}"
  echo "Operators:    int columns:    =  !=  <  <=  >  >="
  echo "              string columns: =  !=  LIKE  (LIKE takes a regular expression)"
  echo "Use * as the column name to match every row."
  echo "Leave the column name empty (or press Ctrl + D) to cancel."
  echo

  # --- Which rows -----------------------------------------------------------
  # Ask for the column to filter on; an empty answer or Ctrl + D cancels quietly
  local where_col
  read -rp "Delete the rows WHERE column: " where_col || return 0
  [[ -z $where_col ]] && return 0

  local where_op  # store the filter's operator (such as LIKE or '=')
  local where_val # store the value to compare against
  # The column "*" matches every row,
  # so there is no operator or value to ask for
  if [[ $where_col != "*" ]]; then
    read -rp "Operator: " where_op || return 0
    read -rp "Value: " where_val || return 0
  fi

  # --- Show what is about to happen, then confirm ---------------------------

  # Collect the rows that match the filter, so we can show them first
  local preview
  preview=$(match_rows "$where_col" "$where_op" "$where_val") || return 1

  # Check whether the filter matched nothing
  if [[ -z $preview ]]; then
    echo "No rows match this filter. Nothing to delete!"
    return 0
  fi

  # Count the matching rows (one per line of the preview)
  local count
  count=$(wc -l <<<"$preview")

  # PREVIEW
  echo
  echo "These ${count} row(s) will be deleted:"
  echo "$preview"
  echo

  # Deleting can't be undone, so make the default answer a NO
  local answer
  read -rp "Permanently delete ${count} row(s)? (y/N) " answer || return 0
  # Anything other than y or Y is a NO
  if [[ $answer != [Yy] ]]; then
    echo "Cancelled."
    return 0
  fi

  # Let delete_rows do the actual deleting
  delete_rows "$where_col" "$where_op" "$where_val"
} # end of the delete_data function
