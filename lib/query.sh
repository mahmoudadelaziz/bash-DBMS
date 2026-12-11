#!/bin/bash
#Layer 2: match_rows, format_output

# (Disable this warning for this script)
# shellcheck disable=SC2154
# NOTE: This file relies on globals set by select_table / parse_schema
# in row_ops.sh: col_names, col_types, data_file, table_name

get_column_number() {
  # Prints the 1-indexed column number of a column name (the number awk uses).
  # Usage: get_column_number <column_name>
  # Returns 1 (and prints nothing) if the column does not exist.
  local name="$1" i
  for i in "${!col_names[@]}"; do
    if [[ ${col_names[i]} == "$name" ]]; then
      echo $((i + 1))
      return 0
    fi
  done
  return 1
}

validate_filter() {
  # Checks that an operator and a value make sense for a column's type.
  # Usage: validate_filter <column> <type> <op> <value>
  # Prints an error and returns 1 if they don't.
  local column="$1" type="$2" op="$3" value="$4"

  case "$type" in
    int)
      case "$op" in
        '=' | '!=' | '<' | '<=' | '>' | '>=') ;;
        *)
          echo "Error: operator '$op' is not valid for int column '$column'." >&2
          return 1
          ;;
      esac
      if [[ ! $value =~ ^-?[0-9]+$ ]]; then
        echo "Error: '$value' is not a valid integer." >&2
        return 1
      fi
      ;;
    string)
      case "$op" in
        '=' | '!=') ;;
        'LIKE')
          # Try the pattern against an empty string. We don't care about the
          # result, only whether bash could compile it: [[ =~ ]] returns 2
          # when the regex itself is broken.
          [[ "" =~ $value ]]
          if (($? == 2)); then
            echo "Error: '$value' is not a valid regular expression." >&2
            return 1
          fi
          ;;
        *)
          echo "Error: operator '$op' is not valid for string column '$column'." >&2
          return 1
          ;;
      esac
      ;;
    *)
      echo "Error: unknown type '$type' for column '$column'." >&2
      return 1
      ;;
  esac
}

match_rows() {
  # Filters the rows of the currently loaded table (the WHERE logic).
  # Usage: match_rows <column> <op> <value> [rows|numbers|others]

  # Operators:
  #   int columns:    =  !=  <  <=  >  >=
  #   string columns: =  !=  LIKE

  # LIKE takes an extended regex

  # Output mode (default: rows):
  #   rows     print every matching row (as for SELECT)
  #   numbers  print the line number of every matching row (for UPDATE)
  #   others   print every row that does NOT match (for DELETE: keep these)

  # The column "*" matches every row
  # (the operator and value are ignored).

  # NULL (empty) fields never match a condition, as in SQL.

  local all=0             # 1 when the column is "*" (every row), 0 for a normal filter
  local column_name="$1"  # Name of the column to filter by
  local op="${2^^}"       # filtering operator
  local value="$3"        # RHS value to filter against
  local mode="${4:-rows}" # Filtering mode

  # Make sure there is a table to search
  if ((${#col_names[@]} == 0)) || [[ ! -f "$data_file" ]]; then
    echo "Error: no table is loaded." >&2
    return 1
  fi

  # Look up the column and its type
  # (the column "*" means every row, so it needs no lookup)
  local col_num # hold the 1-indexed col_number for AWK
  local type    # corresponding column data type
  if [[ $column_name == "*" ]]; then
    all=1
    col_num=1 # awk expects a number
  else
    col_num=$(get_column_number "$column_name") || {
      echo "Error: no such column '$column_name' in table '$table_name'." >&2
      return 1
    }
    type="${col_types[col_num - 1]}"
  fi

  # Check the mode, then the operator and value
  case "$mode" in
    rows | numbers | others) ;;
    *)
      echo "Error: unknown output mode '$mode'." >&2
      return 1
      ;;
  esac
  if ((all == 0)); then
    validate_filter "$column_name" "$type" "$op" "$value" || return 1
  fi

  # We use awk to do the filtering
  awk -F, -v val="$value" \
    -v col="$col_num" -v op="$op" -v type="$type" \
    -v mode="$mode" \
    -v all="$all" \
    '
    # Compare a and b using the operator.
    function compare(a, b) {
      if (op == "=")  return a == b
      if (op == "!=") return a != b
      if (op == "<")  return a <  b
      if (op == "<=") return a <= b
      if (op == ">")  return a >  b
      return a >= b
    }

    # Skip the header line (line 1 of the .data file)
    NR == 1 { next }

    # Skip blank lines
    $0 == "" { next }

    # Decide whether this row matches: matched is 1 (yes) or 0 (no)
    {
      field = $col
      # "*" matches every row
	  if (all)                 matched = 1
	  # NULL never matches
      else if (field == "")    matched = 0
	  # val is a regex
      else if (op == "LIKE")   matched = (field ~ val)
	  # compare as numbers
	  else if (type == "int")  matched = compare(field + 0, val + 0)
      # compare as text
	  else                     matched = compare(field "", val "")
    }

    # Print according to the requested mode
    mode == "rows"    && matched  { print }
    mode == "numbers" && matched  { print NR }
    mode == "others"  && !matched { print }
  ' "$data_file"
}

select_data() {
  # Prompts for columns and an optional filter, fetches matching rows via
  # match_rows, projects requested columns, and formats the result.

  # Read requested columns into an array
  local -a requested_cols=()
  read -ra requested_cols -p "Enter columns to display (or * for all): "

  if ((${#requested_cols[@]} == 0)); then
    echo "Error: you must enter at least one column or '*'." >&2
    return 1
  fi

  # Validate columns and collect their 1-based positions
  local -a col_indices=()
  local select_all=0
  local col idx

  if [[ ${#requested_cols[@]} -eq 1 && ${requested_cols[0]} == "*" ]]; then
    select_all=1
  else
    for col in "${requested_cols[@]}"; do
      if [[ $col == "*" ]]; then
        echo "Error: cannot mix '*' with specific column names." >&2
        return 1
      fi
      idx=$(get_column_number "$col") || {
        echo "Error: no such column '$col' in table '$table_name'." >&2
        return 1
      }
      col_indices+=("$idx")
    done
  fi

  # Ask whether to filter and run match_rows
  local filter
  read -rp "Do you want to filter data (Y/N): " filter

  local raw_rows
  if [[ $filter == [Yy] ]]; then
    local cond_col cond_op cond_val
    read -rp "Enter filter column: " cond_col
    read -rp "Enter operator (=, !=, <, <=, >, >=, LIKE): " cond_op
    read -rp "Enter value: " cond_val
    raw_rows=$(match_rows "$cond_col" "$cond_op" "$cond_val" rows) || return 1
  else
    raw_rows=$(match_rows "*" "" "" rows) || return 1
  fi

  # 5. Project requested columns and build header
  local header out_rows

  if ((select_all == 1)); then
    local IFS=','
    header="${col_names[*]}"
    out_rows="$raw_rows"
  else
    header=""
    local i
    for ((i = 0; i < ${#col_indices[@]}; i++)); do
      idx=$((col_indices[i] - 1))
      if ((i > 0)); then
        header+=","
      fi
      header+="${col_names[idx]}"
    done

    if [[ -z "$raw_rows" ]]; then
      out_rows=""
    else
      local cols_csv
      cols_csv=$(
        IFS=','
        echo "${col_indices[*]}"
      )
      out_rows=$(awk -F, -v cols="$cols_csv" '
        BEGIN {
          n = split(cols, idx_arr, ",")
        }
        $0 != "" {
          out = ""
          for (i = 1; i <= n; i++) {
            c = idx_arr[i] + 0
            out = (i == 1 ? $c : out "," $c)
          }
          print out
        }
      ' <<<"$raw_rows")
    fi
  fi

  # 6. Format and display
  format_output "$header" "$out_rows"
}

format_output() {
  # Prints a header row and aligned data lines from a delimited stream/string.
  # Usage: format_output "<header_line>" "<rows_text>"
  local header="$1"
  local rows="$2"

  if [[ -z "$rows" ]]; then
    echo "No matching rows found."
    return 0
  fi

  {
    printf '%s\n' "$header"
    printf '%s\n' "$rows"
  } | column -t -s ','
}
