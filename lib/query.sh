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

  # NULL (empty) fields never match a condition, as in SQL.

  local column_name="$1" op="${2^^}" value="$3" mode="${4:-rows}"
  local col_num type

  # Make sure there is a table to search
  if ((${#col_names[@]} == 0)) || [[ ! -f "$data_file" ]]; then
    echo "Error: no table is loaded." >&2
    return 1
  fi

  # Look up the column and its type
  col_num=$(get_column_number "$column_name") || {
    echo "Error: no such column '$column_name' in table '$table_name'." >&2
    return 1
  }
  type="${col_types[col_num - 1]}"

  # Check the mode, then the operator and value
  case "$mode" in
    rows | numbers | others) ;;
    *)
      echo "Error: unknown output mode '$mode'." >&2
      return 1
      ;;
  esac
  validate_filter "$column_name" "$type" "$op" "$value" || return 1

  # We use awk to do the filtering
  awk -F, -v val="$value" \
    -v col="$col_num" -v op="$op" -v type="$type" \
    -v mode="$mode" '

    # Compare a and b using the operator. (bash has already checked that the
    # operator is valid for this column type.)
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
      if (field == "")         matched = 0                            # NULL never matches
      else if (op == "LIKE")   matched = (field ~ val)                # val is a regex
      else if (type == "int")  matched = compare(field + 0, val + 0)  # compare as numbers
      else                     matched = compare(field "", val "")    # compare as text
    }

    # Print according to the requested mode
    mode == "rows"    && matched  { print }
    mode == "numbers" && matched  { print NR }
    mode == "others"  && !matched { print }
  ' "$data_file"
}
