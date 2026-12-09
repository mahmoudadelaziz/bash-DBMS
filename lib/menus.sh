#!/bin/bash
#Layer 4: main menu and database menu
echo "====================================================="
# shellcheck disable=SC2154 # db_name is assigned in the dbms.bash
echo "=====You've successfully connected to ${db_name}!====="
echo "====================================================="

operation_choices=("Create Table" "Manipulate Table" "Manipulte Data" "List Tables" "Back to Main Menu")

current_table_count=$(ls . | wc -l)
if [ "$current_table_count" -eq 0 ]; then
  # If new DB, start creating tables
  echo "Let's proceed to set up your Database."
  source "$MAIN_DIRECTORY"/lib/table_ops.sh
  create_table
fi

# Table operations
echo "Which of the following operations would you like to perform?"

# Commented out because
# Some operations are DDL: table_ops file
# Some operations are DDL: table_ops file

source "$MAIN_DIRECTORY"/lib/table_ops.sh

# Modify the select menu prompt
PS3="#(DB-Connected:${db_name}) >> "
select item in "${operation_choices[@]}"; do
  case $item in
    "${operation_choices[0]}")
      create_table
      ;;
    "${operation_choices[1]}")
      # Perform DML operations (TO-DO)
      manipualate_table
      ;;
    "${operation_choices[2]}")
      # Perform DML operations
      # For now, only insert as a placeholder
      . "$MAIN_DIRECTORY"/lib/row_ops.sh
      manipulate_data
      ;;
    "${operation_choices[3]}")
      # List table names
      echo "${db_name} has the following tables:"
      find "./*.data" | sed -e "s/.data// ; s/ /\n/"
      echo
      ;;
    "${operation_choices[4]}")
      . "$MAIN_DIRECTORY"/dbms.bash
      break
      ;;
    *)
      echo "Invalid option! Please try again!"
      ;;
  esac
  # Reset REPLY to force re-print the menu on the next iteration
  REPLY=""
done
