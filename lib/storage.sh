#!/bin/bash
#Layer 1: paths, exists checks, metadata and data-file helpers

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
