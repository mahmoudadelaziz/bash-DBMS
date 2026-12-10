#!/bin/bash
# Layer 3: INSERT logic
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
